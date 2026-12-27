extends Control
## The Codex's little robot head (scripts/ui/codex.gd), floating at the top-left of the screen in a soft glow (no
## window: the user's 2026-11-14 direction). The glow breathes slowly and brightens while it talks.
## The head is Quaternius's robot head recoloured orange (tools/import/import_codex_head.gd), rendered in its own small
## 3D world. Its brows move with its mood (MOODS), which changes with every speech bubble; it blinks now and then,
## and bobs while it talks. Whenever it shows, a tap (or click) on it asks it a question (signal tapped).

signal tapped

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const DIR := "res://assets/ui/codex/"
## Its size, in UI units (taller than the 80-unit touch minimum, so the whole glow is the tap target).
const BOX := Vector2(124, 112)
const MARGIN := Vector2(16, 12)
## How far the glow reaches past the head's box.
const GLOW_PAD := 40.0
## A mood's brows: lift (up, in head widths) and tilt (radians; more raises the inner ends), for each brow
## [left, right] (the head's own left and right).
const MOODS := {
	"neutral": [[0.0, 0.0], [0.0, 0.0]],
	"happy": [[0.016, 0.12], [0.016, 0.12]],
	"excited": [[0.03, 0.05], [0.03, 0.05]],
	"proud": [[0.004, -0.18], [0.004, -0.18]],
	"curious": [[0.035, 0.22], [-0.012, -0.12]],
	"worried": [[0.012, 0.45], [0.012, 0.45]],
	"surprised": [[0.042, 0.1], [0.042, 0.1]],
	"determined": [[-0.02, -0.42], [-0.02, -0.42]],
	"sad": [[-0.016, 0.38], [-0.016, 0.38]],
}
## How open its eyes are in a mood (1 when not listed): droopy when sad, wide when excited or surprised.
const EYES := {"sad": 0.62, "excited": 1.12, "surprised": 1.2}

var mood := "neutral"
## A reaction to the battle (react): its mood for a few seconds, then back to `mood`; a bounce while celebrating.
var _react_mood := ""
var _react_left := 0.0
var _bounce_left := 0.0
var _eye_open := 1.0
var talking := false
## Whether a tap asks a question (codex.gd: always, except while its question list is up).
var tappable := false

var _view: SubViewport
var _pivot: Node3D
var _eyes: MeshInstance3D
var _brows: Array = []
var _brow_home: Array = []
var _cur := [[0.0, 0.0], [0.0, 0.0]]
var _t := 0.0
var _blink_in := 2.5
var _blink := 0.0
## The glow behind the head. It's a separate node (codex.gd keeps it in the menu layer, under the Codex's speech
## bubble, so it never washes over the words), kept in place round the head every frame.
var glow: TextureRect
var _hint: Label
var _gem := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	# a soft round glow behind the head
	glow = TextureRect.new()
	glow.texture = _glow_texture()
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := SubViewportContainer.new()
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(box)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	box.add_child(_view)
	_build_scene()
	# (no tag on its corner, the user's 2026-11-15 direction: the Codex says so itself when you get it, codex_db.gd
	# "codex"; the hidden tag is kept so nothing else needs to change)
	_hint = UIKit.label("", 18, Color.WHITE)
	_hint.add_theme_font_override("font", UIKit.font_bold())
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot := Panel.new()
	dot.add_theme_stylebox_override("panel", UIKit.chip(UIKit.ACCENT, Color(0, 0, 0, 0), 14.0, Vector4.ZERO))
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.size = Vector2(56, 28)
	dot.position = BOX - Vector2(58, 30)
	dot.add_child(_hint)
	_hint.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dot)
	_hint.set_meta("dot", dot)
	_layout()
	get_viewport().size_changed.connect(_layout)


func _build_scene() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#f0e8df")
	e.ambient_light_energy = 0.4
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	_view.add_child(env)
	var key := DirectionalLight3D.new()
	key.light_color = Color("#fff3e2")
	key.light_energy = 0.85
	key.rotation_degrees = Vector3(-35, 30, 0)
	_view.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("#bcd6ff")
	rim.light_energy = 0.45
	rim.rotation_degrees = Vector3(-10, 200, 0)
	_view.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 26.0
	cam.position = Vector3(0, 0.06, 2.2)
	cam.rotation_degrees = Vector3(-2, 0, 0)
	_view.add_child(cam)
	_pivot = Node3D.new()
	_pivot.rotation_degrees = Vector3(6, -6, 0)
	_view.add_child(_pivot)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/ui/codex_head.gdshader")
	mat.set_shader_parameter("paint", _paint())
	var head := MeshInstance3D.new()
	head.mesh = load(DIR + "codex_head.res")
	head.material_override = mat
	_pivot.add_child(head)
	_eyes = MeshInstance3D.new()
	_eyes.mesh = load(DIR + "codex_eyes.res")
	_eyes.material_override = mat
	_pivot.add_child(_eyes)
	for n in ["codex_brow_l.res", "codex_brow_r.res"]:
		var brow := MeshInstance3D.new()
		brow.mesh = load(DIR + n)
		brow.material_override = mat
		var home: Vector3 = brow.mesh.get_meta("pivot", Vector3.ZERO)
		brow.position = home
		_pivot.add_child(brow)
		_brows.append(brow)
		_brow_home.append(home)


## The glow: bluish white at the middle, fading softly to nothing at the edge.
func _glow_texture() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 0.78, 1.0])
	g.colors = PackedColorArray([Color(0.94, 0.99, 1.0, 0.6), Color(0.8, 0.93, 1.0, 0.5), Color(0.58, 0.82, 1.0, 0.22), Color(0.5, 0.76, 1.0, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 128
	t.height = 128
	return t


## The painted wash: light at the top of each part, falling softly to shade at the bottom.
func _paint() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1.06, 1.06, 1.06))
	g.set_color(1, Color(0.8, 0.82, 0.86))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 8
	t.height = 64
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(0, 1)
	return t


func _layout() -> void:
	size = BOX
	if _flying:
		return
	var safe := UIKit.safe_rect(self)
	position = safe.position + MARGIN


## How big it grows at the middle of the screen for its hello (swirl_in).
const BIG := 2.0
## Flying in or out of its corner (swirl_in / fly_home): the corner layout leaves it be.
var _flying := false
## An extra turn of the head itself while it swirls (radians).
var _spin := 0.0


## When Mae hands it over (codex.gd receive): it swirls up from the bottom of the screen into the middle, spinning
## and growing, to introduce itself there.
func swirl_in() -> void:
	_flying = true
	size = BOX
	pivot_offset = BOX / 2.0
	visible = true
	var safe := UIKit.safe_rect(self)
	var centre := Vector2(safe.get_center().x, safe.position.y + safe.size.y * 0.3)
	var tw := create_tween()
	tw.tween_method(_swirl.bind(centre), 0.0, 1.0, 1.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished
	_spin = 0.0


func _swirl(t: float, centre: Vector2) -> void:
	# a spiral that winds in to the middle, up from below
	var ang := PI * 0.5 + t * TAU * 2.0
	var r := (1.0 - t) * 300.0
	var sc := lerpf(0.12, BIG, t)
	scale = Vector2(sc, sc)
	position = centre + Vector2(cos(ang), sin(ang)) * r - BOX / 2.0
	modulate.a = minf(1.0, t * 4.0)
	_spin = (1.0 - t) * TAU * 3.0


## Back to its corner, shrinking to its usual size, after its hello.
func fly_home() -> void:
	var safe := UIKit.safe_rect(self)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "position", safe.position + MARGIN + (BOX * 0.0), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	_flying = false
	_layout()


func set_mood(m: String) -> void:
	mood = m if MOODS.has(m) else "neutral"


## A quick reaction to something in battle (codex.gd react): `m` for `secs`, hopping up and down if `bounce`.
func react(m: String, secs := 2.5, bounce := false) -> void:
	_react_mood = m if MOODS.has(m) else "neutral"
	_react_left = secs
	_bounce_left = secs if bounce else 0.0


func _process(delta: float) -> void:
	_t += delta
	_react_left = maxf(0.0, _react_left - delta)
	_bounce_left = maxf(0.0, _bounce_left - delta)
	var face := _react_mood if _react_left > 0.0 and not talking else mood
	var want: Array = MOODS[face]
	for k in 2:
		for j in 2:
			_cur[k][j] = lerpf(_cur[k][j], float(want[k][j]), minf(1.0, delta * 12.0))
		var brow: MeshInstance3D = _brows[k]
		var bob := sin(_t * 18.0 + k) * 0.006 if talking else 0.0
		brow.position = _brow_home[k] + Vector3(0, float(_cur[k][0]) + bob, 0)
		# the head's left brow is at +x: a positive tilt raises its inner (-x) end
		brow.rotation.z = -float(_cur[k][1]) if k == 0 else float(_cur[k][1])
	# a bob and a little sway while talking, a slow drift otherwise
	var nod := sin(_t * 9.0) * 3.0 if talking else sin(_t * 1.3) * 1.2
	_pivot.rotation_degrees = Vector3(6 + nod, -6 + sin(_t * 0.7) * 3.0, sin(_t * 1.1) * 1.5)
	_pivot.rotation.y += _spin
	# celebrating: little hops, a happy wiggle at each one; a sad head sinks a little
	var hop := absf(sin(_t * 11.0)) * 0.09 * minf(1.0, _bounce_left * 2.0) if _bounce_left > 0.0 else 0.0
	var sink := -0.03 if face == "sad" else 0.0
	_pivot.position.y = lerpf(_pivot.position.y, hop + sink, minf(1.0, delta * 20.0))
	if _bounce_left > 0.0:
		_pivot.rotation_degrees.z += sin(_t * 11.0) * 6.0
	# the glow breathes, and brightens while it talks
	glow.visible = is_visible_in_tree()
	# (round what's drawn, which grows with its scale while it says hello)
	var box := get_global_rect()
	var pad := Vector2(GLOW_PAD, GLOW_PAD) * scale
	glow.global_position = box.position - pad
	glow.size = box.size + pad * 2.0
	glow.modulate.a = lerpf(glow.modulate.a, (0.85 if talking or _bounce_left > 0.0 else 0.7) + sin(_t * 2.0) * 0.06, minf(1.0, delta * 6.0))
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink = 0.14
		_blink_in = randf_range(2.0, 5.0)
	_blink = maxf(0.0, _blink - delta)
	_eye_open = lerpf(_eye_open, float(EYES.get(face, 1.0)), minf(1.0, delta * 10.0))
	_eyes.scale.y = 0.12 if _blink > 0.0 else _eye_open
	var dot: Control = _hint.get_meta("dot")
	dot.visible = false
	if _gem != UIKit.accent_name:
		_gem = UIKit.accent_name
		dot.add_theme_stylebox_override("panel", UIKit.chip(UIKit.ACCENT, Color(0, 0, 0, 0), 14.0, Vector4.ZERO))


func _exit_tree() -> void:
	if is_instance_valid(glow):
		glow.queue_free()


func _gui_input(ev: InputEvent) -> void:
	if ev.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var click: bool = ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT
	var tap: bool = ev is InputEventScreenTouch and ev.pressed and ev.index == 0
	if click or tap:
		accept_event()
		if tappable:
			tapped.emit()
