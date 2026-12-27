extends "res://scripts/main_harness.gd"



func _ready() -> void:
	GameState.main = self
	add_child(load("res://scripts/core/web_fullscreen.gd").new())
	# the same colour as the boot splash, wherever nothing is drawn yet
	RenderingServer.set_default_clear_color(SPLASH_COLOR)
	if Prefs.is_mobile():
		# a steady 60 fps: chasing a 120-144 Hz screen makes uneven frames and heats the phone until it throttles
		Engine.max_fps = 60
	view = SubViewport.new()
	view.handle_input_locally = false
	view.audio_listener_enable_3d = false
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_3d = Viewport.MSAA_2X
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	add_child(view)
	screen = TextureRect.new()
	screen.texture = view.get_texture()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_SCALE
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen)
	get_window().size_changed.connect(_fit_view)
	Prefs.changed.connect(_fit_view)
	_parse_test_args()
	_size_headless_test_window()
	_fit_view()
	if _test.has("window_title"):
		get_window().title = String(_test["window_title"])
	if _test.has("scene"):
		_run_test.call_deferred()
	else:
		_title.call_deferred()


func _exit_tree() -> void:
	if _loaded_scripts.has(WORLD_PATH):
		_loaded_scripts[WORLD_PATH].clear_scenery_cache()
	if world != null and is_instance_valid(world) and not world.is_inside_tree():
		world.free()


## Taps (and mouse clicks) on the world walk the player there; see world.gd tap_at().
func _input(ev: InputEvent) -> void:
	if _title_intro_input(ev):
		return
	# The film renders inside the 3D SubViewport; keyboard/controller input arrives at the main window.
	if is_instance_valid(_cinematic):
		_cinematic.handle_input(ev)


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch and ev.pressed and world != null and not in_battle and not _transitioning and not world.demo:
		if UI.touch_blocks(ev.position) or not UI.stack.is_empty():
			return
		world.tap_at(to_view(ev.position))


## Resolution is a 3D height, independent of window size; wide phones gain width, preserving the camera's aspect.
func _fit_view() -> void:
	var win := get_window().size
	if win.y < 1:
		return
	view.size = Prefs.render_size(win)
	screen.texture_filter = Prefs.render_filter(win)
	if Prefs.render_sharpen(win):
		if screen.material == null:
			screen.material = ShaderMaterial.new()
			screen.material.shader = RESOLVE_SHARPEN
	else:
		screen.material = null


## A point on the screen (in UI units) -> the same point in the 3D view.
func to_view(p: Vector2) -> Vector2:
	return p * Vector2(view.size) / get_viewport().get_visible_rect().size


func _process(_delta: float) -> void:
	if _title_skip_held and _title_touches.is_empty() and not Input.is_action_pressed("ui_accept") and not Input.is_action_pressed("interact") and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_title_skip_held = false
	if not _pending_goto.is_empty() and not _transitioning and not in_battle:
		if world == null or (not world.busy and not UI.busy()):
			var g := _pending_goto
			_pending_goto = {}
			_do_goto(g["map"], g["spawn"], g.get("face", Vector2i.ZERO), g.get("fade", 0.25), g.get("swirl", false))
