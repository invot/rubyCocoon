extends Control
## Rubia in the journal and flight picker. All coordinates refer to the unscaled print.
signal focused(area: String)
signal activated(town: String)
signal scroll_info(direction: int)

const WorldDB = preload("res://scripts/data/world_db.gd")
const Chart = preload("res://scripts/ui/rubia_chart.gd")
const STICKER = preload("res://scripts/ui/rubia_sticker.gdshader")

var here := ""
var zoom := 1.0
var _selected := ""
var _lit := ""
var _scale := 1.0
var _pan := Vector2.ZERO
var _offset := Vector2.ZERO
var _frame := Rect2()
var _sticker := TextureRect.new()
var _dragging := false
var _pressed := false
var _start := Vector2.ZERO
var _pointer := -2
static var _masks := {}


func setup(map_id: String, room := "") -> Control:
	here = map_id.get_slice("#", 0)
	if room != "":
		for id in Chart.TEMPLES:
			var temple: Dictionary = WorldDB.TEMPLES[Chart.TEMPLES[id]]
			if room in temple.get("rooms", [temple.room]):
				here = id
				break
	_selected = here if WorldDB.MAP_POS.has(here) else "caccoon"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	custom_minimum_size = Vector2(240, 160)
	_sticker.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sticker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sticker.material = ShaderMaterial.new()
	_sticker.material.shader = STICKER
	add_child(_sticker)
	_highlight(_selected)
	mouse_exited.connect(_restore_selection)
	return self


func town() -> String:
	return _lit


static func area_name(id: String) -> String:
	if Chart.TEMPLES.has(id):
		return WorldDB.TEMPLES[Chart.TEMPLES[id]]["name"]
	return Chart.FEATURES.get(id, WorldDB.map_name(id))


func _process(_delta: float) -> void:
	# The book unfolds and the touch clusters can move or disappear during play.
	var frame := Rect2(Vector2.ZERO, size)
	if is_instance_valid(UI.controls) and UI.is_touch():
		var screen := get_global_rect()
		for group in UI.controls.CLUSTERS:
			var zone: Rect2 = UI.controls.cluster_zone(group, UI.controls.TOUCH_SLOP + UI.controls.NO_TAP_MARGIN)
			if not zone.intersects(screen):
				continue
			if "start" in group:
				frame.size.y = minf(frame.size.y, zone.position.y - screen.position.y)
			elif "left" in group:
				frame.position.x = maxf(frame.position.x, zone.end.x - screen.position.x + 4.0)
			else:
				frame.size.x = minf(frame.size.x, zone.position.x - screen.position.x - 4.0)
		frame.size.x -= frame.position.x
	if _frame != frame:
		_frame = frame
		_layout()


func _layout() -> void:
	var base := Chart.CHART.get_size()
	var fit := (_frame.size - Vector2(6, 6)).max(Vector2.ONE) / base
	_scale = minf(fit.x, fit.y) * zoom
	var slack := (base * _scale - _frame.size).max(Vector2.ZERO) * 0.5
	_pan = _pan.clamp(-slack, slack)
	_offset = _frame.get_center() - base * _scale * 0.5 + _pan
	_position_sticker()
	queue_redraw()


func _to_screen(p: Vector2) -> Vector2:
	return _offset + p * _scale


func _draw() -> void:
	var rect := Rect2(_offset, Chart.CHART.get_size() * _scale)
	draw_rect(rect.grow(3), Color("bd9e5d"))
	draw_rect(rect.grow(2), Color("402b1d"))
	draw_texture_rect(Chart.CHART, rect, false)
	draw_texture_rect(Chart.WALKWAY, rect, false)
	draw_texture_rect(Chart.TRAILS, rect, false)


func _position_sticker() -> void:
	var sticker: Dictionary = Chart.STICKERS[_lit]
	_sticker.position = _to_screen(sticker.origin)
	_sticker.size = _sticker.texture.get_size() * _scale
	_sticker.material.set_shader_parameter("paper_scale", _scale)


func _highlight(id: String) -> void:
	if id == _lit or id.is_empty():
		return
	_lit = id
	_sticker.texture = Chart.STICKERS[id].image
	var temple: Dictionary = WorldDB.TEMPLES.get(Chart.TEMPLES.get(id, ""), {})
	_sticker.material.set_shader_parameter("ink", Color(temple.get("glow", "#ffba29")))
	_position_sticker()
	focused.emit(id)


# Moving across other stickers to reach Fly here must not change the chosen destination.
func _restore_selection() -> void:
	if not _pressed:
		_highlight(_selected)


func _at(pos: Vector2, touch := false) -> String:
	if not _frame.has_point(pos):
		return ""
	var p := (pos - _offset) / _scale
	var best := ""
	var score := INF
	for id in Chart.STICKERS:
		var route := WorldDB.ROUTES.has(id)
		var cut: Dictionary = Chart.STICKERS[id]
		var image: Texture2D = cut.image
		var local: Vector2 = p - cut.origin
		var inside := _opaque(image, local)
		var dist := p.distance_to(WorldDB.MAP_POS[id])
		if not inside and (not touch or dist * _scale > 22.0):
			continue
		var rank := dist / image.get_size().length()
		if route:
			# Prefer the dotted ink where a trail sticker meets the town it serves.
			rank += -2.0 if _near_trail(p) else 0.3
		elif Chart.FEATURES.has(id):
			rank += 3.0
		if not inside:
			rank += 5.0
		if rank < score:
			score = rank
			best = id
	return best


# Reuse the PNG silhouettes across visits to the journal and flight picker.
static func _opaque(texture: Texture2D, point: Vector2) -> bool:
	if not Rect2(Vector2.ZERO, texture.get_size()).has_point(point):
		return false
	if not _masks.has(texture):
		var mask := BitMap.new()
		mask.create_from_image_alpha(texture.get_image())
		_masks[texture] = mask
	return _masks[texture].get_bitv(Vector2i(point))


func _near_trail(p: Vector2) -> bool:
	for delta in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		if _opaque(Chart.TRAILS, p + 4.0 * delta):
			return true
	return false


func set_zoom(value: float, anchor := Vector2.INF) -> void:
	if anchor == Vector2.INF:
		anchor = _frame.get_center()
	var next := clampf(value, 1.0, 5.0)
	_pan = (anchor - _frame.get_center()) * (1.0 - next / zoom) + _pan * (next / zoom)
	zoom = next
	_layout()


func _pick(id: String) -> void:
	if id == "":
		return
	if id != _selected:
		Sfx.play("blip")
	_selected = id
	_highlight(id)


func cycle(direction: int) -> void:
	grab_focus()
	var order := WorldDB.MAP_POS.keys()
	var id: String = order[posmod(order.find(_lit) + direction, order.size())]
	_pick(id)
	if zoom > 1.0:
		_pan = (Chart.CHART.get_size() * 0.5 - WorldDB.MAP_POS[id]) * _scale
		_layout()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton or ev is InputEventMouseMotion:
		if ev.device == InputEvent.DEVICE_ID_EMULATION:
			return
	if ev is InputEventMouseButton:
		if ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			set_zoom(zoom * (1.35 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.35), ev.position)
			_highlight(_at(ev.position))
			accept_event()
			return
		if ev.button_index != MOUSE_BUTTON_LEFT:
			return
	if ev is InputEventScreenTouch or ev is InputEventMouseButton:
		var pointer: int = ev.index if ev is InputEventScreenTouch else -1
		if ev.pressed and not _pressed:
			_pointer = pointer
			_pressed = true
			_dragging = false
			_start = ev.position
			grab_focus()
		elif not ev.pressed and _pressed and pointer == _pointer:
			_pressed = false
			if not _dragging:
				var id := _at(ev.position, ev is InputEventScreenTouch)
				_pick(id)
				if WorldDB.is_town(id):
					activated.emit(id)
		accept_event()
		return
	if ev is InputEventMouseMotion or ev is InputEventScreenDrag:
		if _pressed and zoom > 1.0 and (ev is InputEventMouseMotion or ev.index == _pointer):
			if _dragging or _start.distance_to(ev.position) > 5.0:
				_dragging = true
				_pan += ev.relative
				_highlight(_selected)
				_layout()
		elif ev is InputEventMouseMotion and not _pressed:
			_highlight(_at(ev.position))
		return
	if not ev.is_pressed():
		return
	if ev.is_action_pressed("ui_left", true) or ev.is_action_pressed("ui_right", true):
		cycle(-1 if ev.is_action_pressed("ui_left", true) else 1)
		accept_event()
	elif ev.is_action_pressed("ui_up", true) or ev.is_action_pressed("ui_down", true):
		scroll_info.emit(-1 if ev.is_action_pressed("ui_up", true) else 1)
		accept_event()
	elif ev.is_action_pressed("ui_accept"):
		accept_event()
		_pick(_lit)
		if WorldDB.is_town(_lit):
			activated.emit(_lit)
