extends Control
## Rubia in the journal and flight picker. All coordinates refer to the unscaled print.
signal focused(area: String)
signal activated(town: String)
signal scroll_info(direction: int)

const WorldDB = preload("res://scripts/data/world_db.gd")
const Chart = preload("res://scripts/ui/rubia_chart.gd")
const STICKER = preload("res://scripts/ui/rubia_sticker.gdshader")
const FOG = preload("res://scripts/ui/map_fog.gdshader")

## How much the highlighted sticker grows, and the most that may be in chart pixels, so long roads don't drift.
const GROW := 0.15
const GROW_MAX := 36.0
const GROW_TIME := 0.22
const SHRINK_TIME := 0.16

var here := ""
var zoom := 1.0
var _selected := ""
var _lit := ""
var _scale := 1.0
var _pan := Vector2.ZERO
var _offset := Vector2.ZERO
var _frame := Rect2()
## area id -> its sticker: the highlighted one, plus any still settling back onto the sheet
var _stickers := {}
var _chart := TextureRect.new()
var _fog: Texture2D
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
	_fog = _fog_sheet()
	_chart.texture = Chart.CHART
	_chart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chart.material = ShaderMaterial.new()
	_chart.material.shader = FOG
	_chart.material.set_shader_parameter("walkway", Chart.WALKWAY)
	_chart.material.set_shader_parameter("trails", Chart.TRAILS)
	_chart.material.set_shader_parameter("fog", _fog)
	add_child(_chart)
	_highlight(_selected)
	mouse_exited.connect(_restore_selection)
	return self


func _ready() -> void:
	# The opening selection springs up as the page appears.
	if _stickers.has(_lit):
		_raise(_lit, 1.0)


func is_explored(id: String) -> bool:
	return id == here or GameState.has_explored(id)


## A single alpha mask keeps overlapping areas from fading twice. Cut explored places back out
## so an unexplored road never fades a known town. Landmarks, then roads, then towns and temples.
func _fog_sheet() -> Texture2D:
	var base := Vector2i(Chart.CHART.get_size())
	var sheet := Image.create_empty(base.x, base.y, false, Image.FORMAT_RGBA8)
	var layers := [[], [], []]
	for id in Chart.STICKERS:
		layers[0 if Chart.FEATURES.has(id) else (1 if WorldDB.ROUTES.has(id) else 2)].append(id)
	for layer in layers:
		for hidden in [false, true]:
			for id in layer:
				if is_explored(id) == hidden or (not hidden and Chart.FEATURES.has(id)):
					continue
				var art: Image = Chart.STICKERS[id].image.get_image()
				if art.is_compressed():
					art.decompress()
				art.clear_mipmaps()
				art.convert(Image.FORMAT_RGBA8)
				var region := Rect2i(Vector2i.ZERO, art.get_size())
				var at := Vector2i(Chart.STICKERS[id].origin)
				if hidden:
					sheet.blend_rect(art, region, at)
				else:
					var clear := Image.create_empty(region.size.x, region.size.y, false, Image.FORMAT_RGBA8)
					sheet.blit_rect_mask(clear, art, region, at)
	sheet.generate_mipmaps()
	return ImageTexture.create_from_image(sheet)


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
	_chart.position = _offset
	_chart.size = base * _scale
	for id in _stickers:
		_position_sticker(id)
	queue_redraw()


func _to_screen(p: Vector2) -> Vector2:
	return _offset + p * _scale


func _draw() -> void:
	var rect := Rect2(_offset, Chart.CHART.get_size() * _scale)
	# Leave the middle clear so the journal paper shows through the faded print.
	draw_rect(rect.grow(2.5), Color("bd9e5d"), false, 1.0)
	draw_rect(rect.grow(1.0), Color("402b1d"), false, 2.0)


func _position_sticker(id: String) -> void:
	var cut: Dictionary = Chart.STICKERS[id]
	var node: TextureRect = _stickers[id]
	var art: Vector2 = node.texture.get_size()
	node.position = _to_screen(cut.origin)
	node.size = art * _scale
	# Grow from the middle, leaning inward where that would carry it off the sheet.
	var grow := _grow(art)
	var room: Vector2 = Chart.CHART.get_size() - cut.origin - art
	var pivot := Vector2(
		clampf(art.x * 0.5, art.x - maxf(room.x, 0.0) / grow, maxf(cut.origin.x, 0.0) / grow),
		clampf(art.y * 0.5, art.y - maxf(room.y, 0.0) / grow, maxf(cut.origin.y, 0.0) / grow))
	node.pivot_offset = pivot * _scale
	node.material.set_shader_parameter("paper_scale", _scale)


static func _grow(art: Vector2) -> float:
	return minf(GROW, GROW_MAX / maxf(art.x, art.y))


func _make_sticker(id: String) -> void:
	var cut: Dictionary = Chart.STICKERS[id]
	var node := TextureRect.new()
	node.texture = cut.image
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.material = ShaderMaterial.new()
	node.material.shader = STICKER
	var temple: Dictionary = WorldDB.TEMPLES.get(Chart.TEMPLES.get(id, ""), {})
	node.material.set_shader_parameter("ink", Color(temple.get("glow", "#ffba29")))
	if not is_explored(id):
		node.material.set_shader_parameter("fog", _fog)
		node.material.set_shader_parameter("fog_origin", cut.origin / Chart.CHART.get_size())
		node.material.set_shader_parameter("fog_span", cut.image.get_size() / Chart.CHART.get_size())
	add_child(node)
	_stickers[id] = node
	_set_lift(0.0, id)
	_position_sticker(id)


func _set_lift(value: float, id: String) -> void:
	var node: TextureRect = _stickers[id]
	node.set_meta("lift", value)
	node.scale = Vector2.ONE * (1.0 + _grow(node.texture.get_size()) * value)
	node.material.set_shader_parameter("lift", value)


## Springs a sticker up (to 1) or settles it back onto the sheet (to 0), from wherever it is now.
func _raise(id: String, to: float) -> void:
	var node: TextureRect = _stickers[id]
	if node.has_meta("tween"):
		node.get_meta("tween").kill()
	var tween := node.create_tween()
	node.set_meta("tween", tween)
	var step := tween.tween_method(_set_lift.bind(id), float(node.get_meta("lift")), to, GROW_TIME if to > 0.0 else SHRINK_TIME)
	step.set_trans(Tween.TRANS_BACK if to > 0.0 else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if to == 0.0:
		tween.tween_callback(func() -> void:
			_stickers.erase(id)
			node.queue_free())


func _highlight(id: String) -> void:
	if id.is_empty():
		id = _selected
	if id == _lit:
		return
	if _stickers.has(_lit):
		_raise(_lit, 0.0)
	_lit = id
	if not _stickers.has(id):
		_make_sticker(id)
	move_child(_stickers[id], -1)
	if is_inside_tree():
		_raise(id, 1.0)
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
