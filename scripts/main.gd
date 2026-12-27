extends Node
## Game root: owns the 3D view, the title screen, map transitions and battles.

## The world and battle scripts (with everything they preload) are the slowest part of starting up, so they aren't
## preloaded: the title screen appears first and loads them in the background (see _title_backdrop).
const WORLD_PATH := "res://scripts/world/world.gd"
const BuildEdition = preload("res://scripts/core/build_edition.gd")
const DesertCrossing = preload("res://scripts/world/desert_crossing.gd")
const AirTemple = preload("res://scripts/world/air_temple.gd")
const BATTLE_PATH := "res://scripts/battle/battle.gd"
const PANEL_PATH := "res://scripts/battle/command_panel.gd"
## Resources the world's scripts preload that have to be loaded on the main thread (see _title_backdrop).
const THREAD_SHY := ["res://scripts/gfx/terrain.gdshader", "res://scripts/gfx/water.gdshader"]
## project.godot's boot splash colour
const SPLASH_COLOR := Color(0.012, 0.016, 0.098)
const WorldDB = preload("res://scripts/data/world_db.gd")
const ItemDB = preload("res://scripts/data/item_db.gd")
const Beasts = preload("res://scripts/core/beasts.gd")
const UIKit = preload("res://scripts/ui/ui_kit.gd")
const PixelArt = preload("res://scripts/gfx/pixel_art.gd")
const ActionIcons = preload("res://scripts/battle/action_icons.gd")
const Elements = preload("res://scripts/data/elements.gd")
const Fishing = preload("res://scripts/world/fishing.gd")
const MapLoader = preload("res://scripts/world/map_loader.gd")
const SurfaceFinish = preload("res://scripts/gfx/surface_finish.gd")
const ShaderPrecompile = preload("res://scripts/gfx/shader_precompile.gd")
const RESOLVE_SHARPEN = preload("res://scripts/gfx/resolve_sharpen.gdshader")
const TidePuzzles = preload("res://scripts/data/tide_puzzles.gd")
const Phone = preload("res://scripts/world/phone.gd")
const MapGen = preload("res://scripts/world/map_gen.gd")
const Elev = preload("res://scripts/world/elevation.gd")
const RaceDB = preload("res://scripts/data/race_db.gd")
const Ring = preload("res://scripts/core/ring.gd")
const HouseModels = preload("res://scripts/gfx/house_models.gd")

## The 3D scene uses the chosen resolution and quality; the UI is drawn on top at full resolution.
## Shows the 3D view, filling the window.
var screen: TextureRect
var view: SubViewport
var world = null
var in_battle := false
var _pending_goto: Dictionary = {}
var _transitioning := false
var _title_nodes: Array = []
var _title_intro: Node3D
var _title_skip_held := false
var _title_touches := {}
var _test := {}
## Opt-in performance harness diagnostics, empty in ordinary play.
var cost_load_phases := {}
var cost_continuous_black_ms := 0.0
var _cost_load_clock := 0
var autoplay := false
var _cinematic: Node3D
var _loaded_scripts := {}
var _loading_layer: CanvasLayer
var _loading_screen: Control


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


# ================================================================ title
## Consume the whole skip gesture, including its release, echoes and emulated mouse events.
func _title_intro_input(ev: InputEvent) -> bool:
	if not is_instance_valid(_title_intro) and not _title_skip_held:
		return false
	var skip := false
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_title_touches[ev.index] = true
		else:
			_title_touches.erase(ev.index)
		skip = ev.pressed
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		skip = ev.pressed
	elif ev.is_action("ui_accept") or ev.is_action("interact"):
		skip = ev.is_pressed() and not ev.is_echo()
	else:
		return false
	get_viewport().set_input_as_handled()
	if skip and is_instance_valid(_title_intro):
		_title_skip_held = true
		_title_intro.skip_ascent()
	return true


func _title() -> void:
	UI.allow_pause = false
	UI.controls.set_title_mode(false)
	UI.controls.show_title_legend(true)
	_clear_title_world()
	Sfx.music("title")
	Sfx.ambience("")
	var stage = load("res://scripts/ui/art_title.gd").new()
	_title_nodes = [stage]
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	screen.hide()
	UI.root.add_child(stage)
	UI.root.move_child(stage, 0)
	_title_backdrop()
	await get_tree().process_frame
	if _test.get("title_precompile", "1") == "1":
		precompile_shaders()
	while true:
		var items := []
		# (--saves=0: a test run shows the title as a first launch would)
		if GameState.has_save() and _test.get("saves", "1") == "1":
			items.append("Continue")
			items.append("Load Game")
		items.append("New Game")
		items.append("Settings")
		if not Prefs.is_mobile() and not OS.has_feature("web"):
			items.append("Quit")
		# one gem button low on the screen, clear of the art's subject, with the other choices beside it
		var c := 0
		if UI.auto:
			c = await UI.choose("", items, {"cancel": false})
		else:
			var carousel = load("res://scripts/ui/title_carousel.gd").new().setup(items)
			UI.push(carousel)
			c = int(await carousel.done)
		var pick: String = items[c]
		# whatever was picked, stop compiling ahead: the rest compiles behind the next fade as before
		if is_instance_valid(_precompiler):
			_precompiler.cancel()
		if pick == "Quit":
			get_tree().quit()
			return
		var load_slot := -1
		if pick == "Continue":
			load_slot = GameState.latest_slot()
		elif pick == "Load Game":
			stage.logo.visible = false
			load_slot = await slot_manager()
			stage.logo.visible = true
		if load_slot >= 0 and GameState.slot_damaged(load_slot):
			UI.toast("That save file is damaged, so it can't be loaded.")
		elif load_slot >= 0 and GameState.slot_outdated(load_slot):
			UI.toast("That save is from before the new beasts, so it can't be loaded. Start a new game!")
		elif load_slot >= 0 and GameState.load_game(load_slot):
			# the same swirl as New Game's winds in over the title, and the journey loads under it
			await UI.enter_swirl()
			_clear_title()
			UI.allow_pause = true
			var spawn = GameState.pos if GameState.pos.x >= 0 else "center"
			_pending_goto = {"map": GameState.map_id, "spawn": spawn, "swirl": true}
			return
		if pick == "Settings":
			stage.logo.visible = false
			var settings = load("res://scripts/ui/title_settings.gd").new()
			UI.push(settings)
			await settings.done
			stage.logo.visible = true
			continue
		if pick == "New Game":
			# who you are: a name, a body and your colours
			stage.logo.visible = false
			Sfx.music("creator")
			var made = await UI.make_hero()
			stage.logo.visible = true
			if made == null:
				Sfx.music("title")
				continue
			GameState.new_game(made["name"], made["look"])
			_clear_title()
			await _begin_adventure()
			return


## Only New Game plays the prologue; loading a save keeps its normal map transition.
func _opening(at := 0.0, hold := false) -> Node3D:
	_transitioning = true
	UI.allow_pause = false
	UI.controls.set_title_mode(true)
	if is_instance_valid(world):
		view.remove_child(world)
		world.queue_free()
		world = null
	screen.modulate.a = 1.0
	var film = load("res://scripts/story/opening.gd").new()
	_cinematic = film
	view.add_child(film)
	film.start(at, hold)
	return film


## A map built as a film set (the prologue's spring scenes): the real place, with nobody playing in it. The film
## drives its camera and decides who stands where; the world only keeps its water and scenery moving.
## bare: the room alone, nobody and nothing to pick up in it (the character creator's bedroom: see world.gd bare);
## without: furniture kinds left out of it (the creator stands its own mirror where it wants it).
func build_set(id: String, parent: Node, bare := false, without: Array = []) -> Node3D:
	for sh in THREAD_SHY:
		load(sh)
	var script := await wait_for_script(WORLD_PATH)
	# (whoever asked for the set may have closed while its script loaded: the creator shut straight away)
	if not is_instance_valid(parent):
		return null
	var set_world: Node3D = script.new()
	set_world.demo = true
	set_world.cam_free = true
	set_world.bare = bare
	set_world.set_without = without
	# (a set goes up behind a swirl or a film that keeps moving: it gives way after each step of its room, not 50 ms)
	set_world._build_slice_us = 8000
	parent.add_child(set_world)
	await set_world.build(id, true)
	set_world.set_process(true)
	return set_world


## The merge altar's film. Returns once it has ended, so the new beast's reveal screen follows straight after.
## Loaded on demand so its models do not delay the title screen.
func trigger_merge_cinematic(first: Dictionary, second: Dictionary, merged: Dictionary) -> void:
	if UI.auto:
		UI.auto_log.append("[cinematic] merge %s" % merged.name)
		await get_tree().process_frame
		return
	await UI.play_film(load("res://scenes/MergeCinematic.tscn").instantiate().setup(first, second, merged))


func _begin_adventure() -> void:
	var film = _opening()
	await film.finished
	await _finish_opening(film)


func _finish_opening(film: Node3D) -> void:
	await UI.fade_out(0.0)
	var fade := film.create_tween()
	fade.tween_property(film.shade, "color", Color(0.025, 0.03, 0.06, 1), 0.2)
	await fade.finished
	film.queue_free()
	_cinematic = null
	await get_tree().process_frame
	GameState.set_flag("opening_seen")
	UI.controls.set_title_mode(false)
	UI.allow_pause = true
	var home := MapLoader.interior_of("caccoon", "home")
	# The first morning starts up in your own bedroom, where the film leaves you; Mom is downstairs.
	await _do_goto(MapLoader.wake_room(home) if home != "" else "caccoon", "wake" if home != "" else "start")


## From the Start book: back to the title screen.
func back_to_title() -> void:
	await UI.fade_out(0.3)
	UI.clear_all()
	_pending_goto = {}
	await get_tree().process_frame
	_title()
	await UI.fade_in(0.3)


func _clear_title() -> void:
	_hide_slot_preview()
	UI.controls.show_title_legend(false)
	UI.controls.set_title_mode(false)
	for n in _title_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_title_nodes = []
	_creator_assets = []
	screen.show()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS


# ================================================================ maps
## Put away the world before starting the title tableau.
func _clear_title_world() -> void:
	if is_instance_valid(world):
		if world.get_parent():
			world.get_parent().remove_child(world)
		world.queue_free()
		world = null


## After the first title draw, load world, battle, creator and book scripts in the background.
func _title_backdrop() -> void:
	# Headless verification has no render signal. The real title gets a complete draw before work starts.
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw
	# shaders can't be loaded off the main thread: load the ones the world's scripts preload first
	for sh in THREAD_SHY:
		load(sh)
	_preload_creator_assets()
	# Retrieve each completed request as well: leaving requests unclaimed retains resources until exit.
	for path in [WORLD_PATH, "res://scripts/ui/hero_maker.gd", BATTLE_PATH, Menus.BOOK_PATH]:
		await wait_for_script(path)
	# The hero's model, once, just after the scripts are in: its first build cuts and dyes the kit's parts
	# (about 45 ms cold, then a fraction of one), on an idle menu frame rather than in New Game's swirl.
	await get_tree().create_timer(0.3).timeout
	if not _title_nodes.is_empty() and UI.stack.size() <= 1 and _test.get("creator_preload", "1") == "1":
		var rig: Node3D = load("res://scripts/gfx/voxel_person.gd").build({})
		rig.free()


## The files New Game's creator reads (its bedroom's furniture, window garden and textures, the hero's parts), listed by
## tools/bake_creator_preload.gd. Loaded in the background while the title waits and held until the title goes, so the
## room goes up behind the swirl without stopping it to read each one from disk (120-250 ms frames on a cold desktop).
## Not on the web: its single-threaded build would read them on the title's own frames.
const CREATOR_PRELOAD := "res://assets/loading/creator_preload.json"
var _creator_assets: Array = []


func _preload_creator_assets() -> void:
	# (--creator_preload=0 measures without it: tools/debug/first_walk.gd)
	if OS.has_feature("web") or not FileAccess.file_exists(CREATOR_PRELOAD) or _test.get("creator_preload", "1") == "0":
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(CREATOR_PRELOAD))
	var pending := []
	for f in (parsed.get("files", []) if parsed is Dictionary else []):
		if not ResourceLoader.has_cached(f) and ResourceLoader.exists(f) and ResourceLoader.load_threaded_request(f) == OK:
			pending.append(f)
	for f in pending:
		while ResourceLoader.load_threaded_get_status(f) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		# (claimed either way: an unclaimed request keeps its resource until exit)
		var got = ResourceLoader.load_threaded_get(f)
		if got != null:
			_creator_assets.append(got)


## Compatibility only: compile the maps' shaders while the title menu waits (shader_precompile.gd). Returns its stats,
## or an empty dictionary when there is nothing to do.
var _precompiler: Node = null


func precompile_shaders() -> Dictionary:
	if not ShaderPrecompile.wanted() or is_instance_valid(_precompiler):
		return {}
	_precompiler = ShaderPrecompile.new()
	_precompiler.name = "ShaderPrecompile"
	add_child(_precompiler)
	var stats: Dictionary = await _precompiler.run(view)
	print("Shader precompile: ", stats)
	_precompiler.queue_free()
	_precompiler = null
	return stats


## A script loaded in the background (see _title_backdrop), or loaded now if it wasn't asked for or isn't done yet.
var _battle_warm := false


func loaded_script(path: String) -> GDScript:
	if _loaded_scripts.has(path):
		return _loaded_scripts[path]
	if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		var got = ResourceLoader.load_threaded_get(path)
		# (a background load that failed: load it here instead of leaving nothing to build with)
		if got is GDScript:
			_loaded_scripts[path] = got
			return got
	var script: GDScript = load(path)
	_loaded_scripts[path] = script
	return script


## A threaded get blocks if called too soon. Yield until it finishes so loading keeps drawing and accepting input.
func wait_for_script(path: String) -> GDScript:
	if _loaded_scripts.has(path):
		return _loaded_scripts[path]
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(path)
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	return loaded_script(path)


func _load_world(id: String, spawn, demo := false, face := Vector2i.ZERO) -> void:
	if world != null:
		world.keep_shaders()
		world.retain_scenery()
		if world.get_parent():
			world.get_parent().remove_child(world)
		world.queue_free()
		world = null
	_cost_load_lap("teardown")
	# These shader dependencies must be created on the main thread before requesting the world script.
	for sh in THREAD_SHY:
		load(sh)
	var script := await wait_for_script(WORLD_PATH)
	_cost_load_lap("shader dependencies and world script wait")
	world = script.new()
	world.build_progress.connect(func(value: float):
		if is_instance_valid(_loading_screen):
			_loading_screen.set_progress(0.16 + value * 0.5))
	world.demo = demo
	world.cost_warmup_shared = _test.get("diagnose", "0") == "1" and _test.get("warmup_shared", "0") == "1"
	view.add_child(world)
	await world.build(id, true)
	_cost_load_lap("world build")
	# Every surface textured before the first draw: on Compatibility, drawing a material before it is finished compiles
	# a shader of its own that is thrown away again (surface_finish.gd).
	SurfaceFinish.apply(world)
	_cost_load_lap("explicit surface finish")
	if demo:
		world.player.visible = false
	else:
		world.spawn_at(spawn, face)
		await world._spawn_wilds()
		_cost_load_lap("spawn and wilds")
		# the first battle's ring, ready before anyone meets a beast (behind this load's fade)
		if not _battle_warm:
			_battle_warm = true
			var battle_script := await wait_for_script(BATTLE_PATH)
			battle_script.prewarm()
		_cost_load_lap("first battle prewarm")
		await Sfx.prewarm_field()
		_cost_load_lap("field audio prewarm")
	# Prepare the arrival view behind the fade.
	if not demo and not world.interior:
		await world.prepare_arrival_view()
	_cost_load_lap("arrival preparation and warmup setup")
	world.set_process(true)
	_cost_load_lap("enable world processing")


func _cost_load_lap(label: String) -> void:
	var stages := {"teardown": 0.08, "shader dependencies and world script wait": 0.16,
		"world build": 0.68, "explicit surface finish": 0.72, "spawn and wilds": 0.78,
		"first battle prewarm": 0.83, "field audio prewarm": 0.87,
		"arrival preparation and warmup setup": 0.94, "enable world processing": 0.96,
		"arrival state and audio selection": 1.0}
	if is_instance_valid(_loading_screen) and stages.has(label):
		_loading_screen.set_progress(stages[label])
	if _cost_load_clock == 0:
		return
	var now := Time.get_ticks_usec()
	cost_load_phases[label] = (now - _cost_load_clock) / 1000.0
	_cost_load_clock = now


## A room's map data: the one standing there if it's that room, without parsing its whole town again.
func _room_map(id: String) -> Dictionary:
	if world != null and is_instance_valid(world) and world.map_id == id:
		return world.map
	return MapLoader.load_map(id, GameState.flags)


func music_for(id: String) -> String:
	if MapLoader.is_interior(id):
		var m := _room_map(id)
		if m.get("room_key", "") in ["saloon", "saloon_stage"]:
			return "saloon_free" if GameState.flag("band_freed") else "saloon_contract"
		return String(WorldDB.ROOM_MUSIC.get(m.get("building", {}).get("shop", ""), "shop"))
	if WorldDB.MAP_MUSIC.has(id):
		return WorldDB.MAP_MUSIC[id]
	return String(WorldDB.biome_of(id).get("music", "coast"))


func ambience_for(id: String) -> String:
	if MapLoader.is_interior(id):
		var m := _room_map(id)
		return String(WorldDB.ROOM_AMBIENCE.get(m.get("building", {}).get("shop", ""), ""))
	if WorldDB.MAP_AMBIENCE.has(id):
		return String(WorldDB.MAP_AMBIENCE[id])
	return String(WorldDB.BIOME_AMBIENCE.get(WorldDB.biome_of(id)["id"], ""))


## Queue a transition; it runs as soon as the current interaction finishes. fade: how long the screen takes to go dark
## (and at least that long to come back; longer for the stairs, so you see yourself on them).
func goto_map(id: String, spawn = "start", face := Vector2i.ZERO, fade := 0.25) -> void:
	if not BuildEdition.allows_map(id):
		UI.toast("Continue exploring the demo. The road beyond Dustwell opens in the full game.")
		return
	_pending_goto = {"map": id, "spawn": spawn, "face": face, "fade": fade}
	if world != null:
		world.frozen = true


func reload_map() -> void:
	if world == null:
		return
	GameState.facing = world.facing
	goto_map(world.map_id, world.player_pos)


## True while a map change is queued or running: a scene can hand its stand-in props to the reload it asked for.
func map_change_pending() -> bool:
	return _transitioning or not _pending_goto.is_empty()


## swirl: arriving from the title (Continue, Load Game) with UI.enter_swirl already covering the screen: no fade, the
## bar along the bottom says "Entering Rubisa" over the swirl, and the swirl winds out to show the map.
func _do_goto(id: String, spawn, face := Vector2i.ZERO, fade := 0.25, swirl := false) -> void:
	if not BuildEdition.allows_map(id):
		return
	_transitioning = true
	UI.controls.release_touch_inputs()
	# (where we came from: a building's name shows on walking in from outside, not between its rooms)
	var came_from := GameState.map_id
	if not swirl:
		await UI.fade_out(fade)
	var was_pause_allowed := UI.allow_pause
	UI.allow_pause = false
	# Artwork covers the hidden world while construction yields. Rooms retain their short door fades.
	var spiral: bool = typeof(spawn) == TYPE_STRING and spawn == "from_spiral"
	if swirl or (not spiral and not MapLoader.is_interior(id) and (id != came_from or world == null)):
		_loading_layer = CanvasLayer.new()
		_loading_layer.layer = 30
		add_child(_loading_layer)
		_loading_screen = UI.swirl_cover() if swirl else load("res://scripts/ui/loading_screen.gd").new()
		if not swirl:
			_loading_screen.map_id = id
		_loading_layer.add_child(_loading_screen)
		if not swirl:
			_loading_screen.destination.text = WorldDB.map_name(id)
		await get_tree().process_frame
	var black_began := Time.get_ticks_usec() if _test.get("load_phases", "0") == "1" else 0
	# Nothing's on view: drawing a half-built map each frame would only slow the building of it.
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _test.get("load_phases", "0") == "1":
		cost_load_phases = {}
		_cost_load_clock = Time.get_ticks_usec()
	Story.riverboat_shore(id, spawn)
	# Remember which end of Scaraba Desert the hero entered.
	DesertCrossing.arrive(id, spawn)
	await _load_world(id, spawn, false, face)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# Draw the finished map while it's still dark, so any first-draw hitch doesn't cut into the fade (a long frame's
	# delta would jump the tween); the second frame is the one that pays for that delta.
	await get_tree().process_frame
	_cost_load_lap("first process-frame await after enabling viewport")
	await get_tree().process_frame
	_cost_load_lap("second process-frame await")
	GameState.map_id = id
	GameState.visit(id)
	GameState.pos = world.player_pos
	Sfx.music(music_for(id))
	Sfx.ambience(ambience_for(id))
	_cost_load_lap("arrival state and audio selection")
	_cost_load_clock = 0
	if black_began > 0:
		cost_continuous_black_ms = (Time.get_ticks_usec() - black_began) / 1000.0
	if swirl:
		_loading_screen.set_progress(1.0)
		await get_tree().process_frame
		await UI.leave_swirl(_loading_screen)
	elif is_instance_valid(_loading_screen):
		_loading_screen.set_progress(1.0)
		await get_tree().process_frame
		var reveal := create_tween()
		reveal.tween_property(_loading_screen, "modulate:a", 0.0, maxf(0.3, fade))
	if spiral:
		world.begin_spiral_arrival()
	if not swirl:
		await UI.fade_in(maxf(0.3, fade))
	UI.controls.release_touch_inputs()
	if is_instance_valid(_loading_layer):
		_loading_layer.queue_free()
	_loading_layer = null
	_loading_screen = null
	UI.allow_pause = was_pause_allowed
	var sub := ""
	var title := WorldDB.map_name(id)
	if MapLoader.is_interior(id):
		title = world.map["name"]
		# (inside, the second line is just the town or road the building stands in)
		sub = WorldDB.map_name(MapLoader.parent_of(id))
	elif WorldDB.is_town(id):
		sub = WorldDB.TOWNS[id]["size"].capitalize()
	elif WorldDB.ROUTES.has(id):
		var lv: Array = WorldDB.ROUTES[id]["lv"]
		sub = "Wild beasts Lv %d-%d" % [lv[0], lv[1]]
	# Every building, homes included, shows its name on walking in from outside (not on going through to another of
	# its rooms, nor up and down its stairs); outdoors, a place shows its name except on a reload where you stand.
	var interior := MapLoader.is_interior(id)
	var same_building := interior and MapLoader.is_interior(came_from) and came_from.get_slice("@", 0) == id.get_slice("@", 0)
	var room_to_room := interior and (str(spawn).begins_with("from_") or same_building)
	if not spiral and (typeof(spawn) != TYPE_VECTOR2I or interior) and not room_to_room:
		# (no icon: a faint picture of the place, or a building's pattern in its own colours, fills the bar)
		UI.place_name(title, sub, String(world.map["building"].get("shop", "")) if interior else "")
	_transitioning = false
	await Story.on_map_enter(world)
	DesertCrossing.show_arrival_note()


## Saves into the game's own slot, or the first empty one on its first save, with a snapshot of the world without any
## UI. A journey has just the one slot, so there's no slot to pick: if all ten are full, the save made longest ago is
## written over, once you've said yes.
func save_now() -> bool:
	if world != null:
		GameState.pos = world.player_pos
		GameState.facing = world.facing
		GameState.map_id = world.map_id
	var slot := GameState.current_slot
	if slot < 0:
		slot = GameState.first_free_slot()
	if slot < 0:
		slot = GameState.oldest_slot()
		var old := GameState.slot_info(slot)
		if slot < 0 or not await UI.ask("Dad's notebook is full. Write over your oldest saved journey, %s's (%s)?"
				% [old.get("name", "?"), GameState.time_text(float(old.get("play_time", 0.0)))]):
			return false
	return GameState.save_game(slot, snapshot())


## Saves and shows the "Game saved!" card.
func save_with_card() -> bool:
	var ok: bool = await save_now()
	if ok:
		Sfx.play("levelup")
		await UI.show_save_card(GameState.current_slot)
	else:
		Sfx.play("error")
		UI.toast("The game was not saved.")
	return ok


## The 3D view only (no HUD or menus), shrunk to a thumbnail.
func snapshot() -> Image:
	if view == null or DisplayServer.get_name() == "headless":
		return null
	var img := view.get_texture().get_image()
	if img == null or img.is_empty():
		return null
	var w := 384
	img.resize(w, maxi(1, int(w * float(img.get_height()) / float(img.get_width()))), Image.INTERPOLATE_BILINEAR)
	return img


# ================================================================ save slots
## The saved games are an open book, like the Start book (list_menu.gd book_page): the list on the left page and the
## selected save's snapshot and details on the right one, which _show_slot_preview fills.
var _slot_preview: Control = null


## Picks one of the ten slots: the list on the left page, the selected save's snapshot and details on the right, and
## "A: Select" / "B: Cancel" hanging under the book's middle. Returns -1 if cancelled.
func pick_slot(title: String, only_filled := false, preview := true, start := 0) -> int:
	var items := _slot_items(only_filled)
	if preview:
		# (the right-hand page already says where and when)
		for it in items:
			it.erase("desc")
	var opts := _slot_menu_opts({"width": 420, "rows": 10, "start": start}, preview)
	if preview:
		_show_slot_preview(start)
		opts["on_focus"] = func(k): _show_slot_preview(k)
	var c: int = await UI.choose(title, items, opts)
	_hide_slot_preview()
	return c


## The ten slots as menu rows: name and play time, with where and when in the description.
func _slot_items(only_filled: bool) -> Array:
	var items := []
	for i in GameState.SLOT_COUNT:
		var info := GameState.slot_info(i)
		if info.is_empty():
			items.append({"text": "Slot %d" % (i + 1), "right": "empty", "disabled": only_filled, "desc": "An empty slot."})
		else:
			items.append({"text": "Slot %d   %s" % [i + 1, info["name"]], "right": GameState.time_text(info["play_time"]),
				"desc": "%s  ·  saved %s
%s" % [info["place"], info["date"], ", ".join((info["party"] as Array).slice(0, 3)) if not (info["party"] as Array).is_empty() else "No beasts yet"]})
	return items


## The saved-games menus: one book in the middle, its right page the slot preview (with `page`), and the A/B buttons
## hanging under it.
func _slot_menu_opts(extra: Dictionary, page := true) -> Dictionary:
	var opts := {"anchor": "center", "keep_anchor": true, "ab_buttons": true}
	if page:
		_hide_slot_preview()
		var vb := VBoxContainer.new()
		vb.name = "SlotPage"
		vb.add_theme_constant_override("separation", 6)
		vb.custom_minimum_size.x = 456
		opts["book_page"] = vb
		_slot_preview = vb
	opts.merge(extra, true)
	return opts


## Fills the book's right page with slot `i`'s snapshot and details (a page of its own, off screen, when no book is
## open, as the save test does).
func _show_slot_preview(i: int) -> void:
	if UI.auto:
		return
	if _slot_preview == null or not is_instance_valid(_slot_preview):
		_slot_menu_opts({})
	var vb := _slot_preview
	for child in vb.get_children():
		vb.remove_child(child)
		child.queue_free()
	var info := GameState.slot_info(i)
	vb.add_child(UIKit.header("Slot %d" % (i + 1), UIKit.HEAD))
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UIKit.box("slot", Vector4(4, 4, 4, 4)))
	vb.add_child(frame)
	var tr := TextureRect.new()
	tr.name = "Snapshot"
	tr.custom_minimum_size = Vector2(448, 252)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture = GameState.slot_texture(i)
	frame.add_child(tr)
	if tr.texture == null:
		var missing := UIKit.label("An empty slot." if info.is_empty() else "No screenshot for this save yet.", 20, UIKit.DIM)
		missing.name = "MissingSnapshot"
		missing.set_anchors_preset(Control.PRESET_FULL_RECT)
		missing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		missing.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		missing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tr.add_child(missing)
	if info.is_empty():
		vb.add_child(UIKit.label("An empty slot.", 24, UIKit.DIM))
	else:
		for line in ["%s  ·  %s" % [info["name"], info["place"]],
				"Play time %s   ·   saved %s" % [GameState.time_text(info["play_time"]), info["date"]],
				", ".join((info["party"] as Array).slice(0, 6)) if not (info["party"] as Array).is_empty() else "No beasts yet"]:
			var label := UIKit.label(line, 20, UIKit.INK)
			label.custom_minimum_size.x = 448
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(label)


## Forgets the right-hand page (the book frees it as it closes; one never put in a book is freed here).
func _hide_slot_preview() -> void:
	if _slot_preview != null and is_instance_valid(_slot_preview) and _slot_preview.get_parent() == null:
		_slot_preview.queue_free()
	_slot_preview = null


## The title screen's slot manager: load, copy or delete saves. Returns the slot to load, or -1.
func slot_manager() -> int:
	var last := maxi(0, GameState.latest_slot())
	while true:
		if not GameState.has_save():
			return -1
		var c := await pick_slot("Saved games", true, true, last)
		if c < 0:
			return -1
		last = c
		var actions := _slot_menu_opts({"width": 420})
		_show_slot_preview(c)
		var a: int = await UI.choose("Slot %d" % (c + 1), [
			{"text": "Load", "desc": "Continue this journey."},
			{"text": "Copy", "desc": "Copy this save into another slot."},
			{"text": "Delete", "desc": "Erase this save for good."}], actions)
		_hide_slot_preview()
		match a:
			0:
				return c
			1:
				var to := await pick_slot("Copy slot %d to..." % (c + 1))
				if to >= 0 and to != c:
					if GameState.slot_exists(to) and not await UI.ask("Slot %d already has a save. Overwrite it?" % (to + 1)):
						continue
					if GameState.copy_slot(c, to):
						Sfx.play("confirm")
						UI.toast("Copied slot %d to slot %d." % [c + 1, to + 1])
						last = to
			2:
				if await UI.ask("Delete the save in slot %d? This can't be undone." % (c + 1)):
					GameState.delete_slot(c)
					Sfx.play("back")
					UI.toast("Slot %d deleted." % (c + 1))
	return -1


# ================================================================ battles
## Wild battles open with a spiral: green when you sneak up on a beast, blue face to face, red when it ambushes you.
## Trainer battles swirl in a deep, dark purple.
const SPIRAL_COLORS := {"sneak": Color("#3fbf5a"), "wild": Color("#3f8fe0"), "ambush": Color("#d83a3a"), "trainer": Color("#3b1768")}


func start_battle(cfg: Dictionary) -> String:
	# one battle at a time: a trainer who spots you on the very step a wild beast reaches you mustn't start a second
	# one under the first one's swirl (taking the map away twice left the swirl stuck over the screen)
	if in_battle:
		return "run"
	in_battle = true
	UI.controls.release_touch_inputs()
	GameState.wild_grace_left = 0.0
	GameState.wild_grace_pulse = false
	if autoplay:
		cfg["autoplay"] = true
	Sfx.battle_start()
	if not _test.is_empty():
		print("[battle] intro=", cfg.get("intro", "trainer"), " ambush=", cfg.get("ambush", ""), " foes=", cfg["foes"].map(func(f): return "%s L%d" % [f.nickname, f.level]))
	# Valkoog's inner ways (WP6): every battle in them is fought with the twins beside you and the Air Shield up, and a
	# loss resets the room
	var room_key := ""
	if is_instance_valid(world) and world.get("map") is Dictionary:
		room_key = String(world.map.get("room_key", ""))
	if AirTemple.in_temple(room_key):
		AirTemple.decorate_battle(cfg)
	var trainer_spiral: bool = not bool(cfg.get("wild", false))
	var spiral: bool = trainer_spiral or SPIRAL_COLORS.has(String(cfg.get("intro", "")))
	if spiral:
		await UI.spiral_in(SPIRAL_COLORS["trainer" if trainer_spiral else String(cfg["intro"])], 0.8)
	else:
		await UI.flash(Color.WHITE, 2)
		await UI.fade_out(0.2)
	var t0 := Time.get_ticks_msec()
	if world.get_parent() == view:
		view.remove_child(world)
	var battle_script := await wait_for_script(BATTLE_PATH)
	var b = battle_script.new()
	cfg["map"] = GameState.map_id
	b.setup(cfg)
	b.reward_film_started.connect(func():
		# Keep the reward coroutine alive, but retire its scenery before the first film opens. The films' quiet stage
		# stays up between them (and under the messages and menus that follow), so rewards run straight from one to
		# the next; the world fades in once the battle is over.
		UI.hold_reward_stage()
		b.hide()
		b.hud.hide()
		b.reparent(self)
		view.add_child(world)
		world.cam.current = true
	)
	view.add_child(b)
	if not _test.is_empty():
		print("[battle] built in %d ms" % (Time.get_ticks_msec() - t0))
	if spiral:
		# Draw the built battle under the opaque pattern before opening the centre.
		if not UI.auto and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
		await UI.spiral_out(0.6)
	else:
		await UI.fade_in(0.25)
	var result: String = await b.finished
	var returned_during_rewards: bool = world.get_parent() == view
	var held_stage := UI.reward_stage_held()
	if not returned_during_rewards or held_stage:
		await UI.fade_out(0.3)
	UI.release_reward_stage()
	b.get_parent().remove_child(b)
	b.queue_free()
	if not returned_during_rewards:
		view.add_child(world)
	world.cam.current = true
	world.refresh_locks()
	Sfx.music(music_for(world.map_id))
	GameState.recharge_shield()
	if result == "lose":
		GameState.heal_party()
		if bool(cfg.get("retry_room", false)):
			# a Valkoog room's retry (WP5): the room resets where you stand, the Air Shield gathers again, and the
			# escort isn't punished for the fall (no gold lost, no walk back from a Beast Center)
			GameState.refill_air_shield()
			UI.toast("The room resets. The Air Shield gathers again.")
		else:
			GameState.gold = int(GameState.gold * 0.5)
			var town := WorldDB.nearest_center(world.map_id, GameState.visited)
			GameState.last_center = town
			goto_map(town, "center")
			UI.toast("You lost half your gold...", "coin")
	if not returned_during_rewards or held_stage or result == "lose":
		await UI.fade_in(0.3)
	# Keep detection blocked through the fade, then grant the full field-control window only to wild battles.
	if cfg.get("wild", false):
		GameState.wild_grace_left = GameState.WILD_BATTLE_GRACE
		GameState.wild_grace_pulse = result == "win"
	UI.controls.release_touch_inputs()
	in_battle = false
	return result


# ================================================================ test / screenshot harness
## Usage: godot --path . -- --scene=world:caccoon --shot=C:/tmp/a.png --wait=3
func _parse_test_args() -> void:
	if OS.has_feature("demo"):
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			_test[kv[0]] = kv[1]


## Headless DisplayServer starts with a dummy 64x64 window, even with --resolution.
## Set Window.size explicitly so GUI touch clipping uses the intended test viewport.
func _size_headless_test_window() -> void:
	if DisplayServer.get_name() != "headless" or not _test.has("scene"):
		return
	var resolution := Vector2i(
		int(ProjectSettings.get_setting("display/window/size/viewport_width", 1280)),
		int(ProjectSettings.get_setting("display/window/size/viewport_height", 720)))
	var args := OS.get_cmdline_args()
	for i in range(args.size() - 1):
		if args[i] != "--resolution":
			continue
		var dimensions := args[i + 1].split("x")
		if dimensions.size() == 2 and dimensions[0].is_valid_int() and dimensions[1].is_valid_int():
			var requested := Vector2i(int(dimensions[0]), int(dimensions[1]))
			if requested.x > 0 and requested.y > 0:
				resolution = requested
	get_window().size = resolution


func _run_test() -> void:
	var scene: String = _test["scene"]
	if scene == "desktop-audit":
		await load("res://tools/debug/desktop_audit.gd").new().run(self, _test)
		get_tree().quit()
		return
	var wait := float(_test.get("wait", "3"))
	if _test.has("render_height") or _test.has("graphics_quality"):
		Prefs.render_height = int(_test.get("render_height", str(Prefs.render_height)))
		Prefs.graphics_quality = String(_test.get("graphics_quality", Prefs.graphics_quality))
		Prefs.apply()
	if _test.has("gem"):
		# try a gem for this run only (the player's saved settings are left alone)
		UIKit.set_accent(String(_test.get("gem", UIKit.accent_name)))
		UI.root.theme = UIKit.make_theme()
		UI.controls.refresh()
	GameState.new_game("Tester")
	if scene == "item-icons":
		await load("res://tools/debug/item_icons.gd").new().run(self, _test)
		if _test.get("quit", "1") == "1":
			get_tree().quit()
		return
	if scene == "controllers":
		await load("res://tools/debug/controllers.gd").new().run(self, _test)
		if _test.get("quit", "1") == "1":
			get_tree().quit()
		return
	if scene == "sky-courier":
		await load("res://tools/debug/sky_courier.gd").new().run(self, _test)
		if _test.get("quit", "1") == "1":
			get_tree().quit()
		return
	if scene == "bag-limit" or scene == "bag-actions" or scene == "loading-art" or scene == "item-chests" or scene == "dungeon-export":
		await load("res://tools/debug/%s.gd" % scene.replace("-", "_")).new().run(self, _test)
		if _test.get("quit", "1") == "1":
			get_tree().quit()
		return
	if scene == "video-settings":
		await load("res://tools/debug/video_settings.gd").new().run(self, _test)
		if _test.get("quit", "1") == "1":
			get_tree().quit()
		return
	if scene == "speech":
		await load("res://tools/debug/speech.gd").new().run(self, _test)
		if _test.get("quit", "1") == "1":
			get_tree().quit()
		return
	if scene == "trailer":
		await load("res://tools/debug/trailer.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "growth":
		await load("res://tools/debug/beast_growth.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "wardrobe":
		await load("res://tools/debug/wardrobe_mirror.gd").new().run(self, _test)
		if _test.get("quit", "1") == "1":
			get_tree().quit()
		return
	if scene == "creator":
		await load("res://tools/debug/hero_maker.gd").new().run(self, _test)
		if _test.get("quit", "1") == "1":
			get_tree().quit()
		return
	if scene == "name-easter-eggs":
		await load("res://tools/debug/name_easter_eggs.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "stalls":
		await load("res://tools/debug/performance.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "first-walk":
		await load("res://tools/debug/first_walk.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "field-perf":
		await load("res://tools/debug/field_performance.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "vo-renderer":
		print("VO RENDERER ", JSON.stringify({"platform": OS.get_name(), "renderer": RenderingServer.get_current_rendering_method(),
			"driver": RenderingServer.get_current_rendering_driver_name(), "gpu": RenderingServer.get_video_adapter_name(),
			"mobile_feature": OS.has_feature("mobile"), "web_feature": OS.has_feature("web"),
			"compatibility_build": OS.has_feature("compatibility_build"), "shader_cache": ProjectSettings.get_setting_with_override("rendering/shader_compiler/shader_cache/enabled")}))
		get_tree().quit()
		return
	if scene in ["vo-perf", "vo-lighting", "vo-scenery", "vo-mesh-merger", "vo-alpha", "vo-budget"]:
		var audit_path: String = {"vo-perf": "vo_perf", "vo-lighting": "vo_lighting", "vo-scenery": "vo_scenery", "vo-mesh-merger": "vo_mesh_merger", "vo-alpha": "vo_alpha", "vo-budget": "vo_budget"}[scene]
		var audit_script = load("res://tools/debug/" + audit_path + ".gd")
		if audit_script == null or not audit_script.can_instantiate():
			push_error("Cannot instantiate diagnostic: " + audit_path)
			get_tree().quit(1)
			return
		var audit = audit_script.new()
		await audit.run(self, _test)
		get_tree().quit(0 if audit.bad == 0 else 1)
		return
	if scene == "shader-kinds":
		await load("res://tools/debug/shader_kinds.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "bake-meshes":
		await load("res://tools/bake_meshes.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "map-files":
		await load("res://tools/debug/map_files.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "bake-creator-preload":
		await load("res://tools/bake_creator_preload.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "bake-ground":
		await load("res://tools/bake_ground.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "texture-audit":
		await load("res://tools/debug/texture_audit.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "shader-manifest":
		await load("res://tools/debug/shader_manifest.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "build-profile":
		await load("res://tools/debug/build_profile.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "polish":
		await load("res://tools/debug/polish.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "transitions":
		await load("res://tools/debug/transitions.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "desert-layout":
		await load("res://tools/debug/desert_layout.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "scaraba-town":
		await load("res://tools/debug/scaraba_town.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "scaraba-route":
		await load("res://tools/debug/scaraba_route.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "mesa-trail":
		var issues: int = await load("res://tools/debug/mesa_trail.gd").new().run(self, _test)
		get_tree().quit(1 if issues else 0)
		return
	if scene == "scaraba-return":
		await load("res://tools/debug/scaraba_return.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "riposo":
		await load("res://tools/debug/riposo_valley.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "shellhaven-marina":
		await load("res://tools/debug/shellhaven_marina.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "island-towns":
		await load("res://tools/debug/island_towns.gd").new().run(self, _test)
		if _test.get("quit", "1") == "1":
			get_tree().quit()
		return
	if scene == "island-story":
		await load("res://tools/debug/island_story.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "dustwell":
		await load("res://tools/debug/dustwell.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "well":
		await load("res://tools/debug/well.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "gravenmoor":
		await load("res://tools/debug/gravenmoor.gd").new().run(self, _test)
		if _test.get("quit", "1") == "1":
			get_tree().quit()
		return
	if scene == "waterfront":
		await load("res://tools/debug/waterfront.gd").new().run(self, _test)
		if _test.get("quit", "1") == "1":
			get_tree().quit()
		return
	if scene == "door-voices":
		await load("res://tools/debug/door_voices.gd").new().run(self, _test)
		if _test.get("quit", "1") == "1":
			get_tree().quit()
		return
	if scene == "fences":
		await load("res://tools/debug/fences.gd").new().run(self, _test)
		if _test.get("quit", "1") == "1":
			get_tree().quit()
		return
	if scene == "switch-props":
		await load("res://tools/debug/switch_props.gd").new().run(self, _test)
		if _test.get("quit", "1") == "1":
			get_tree().quit()
		return
	if scene == "cocoon":
		await load("res://tools/debug/cocoon.gd").new().run(self, _test)
		if _test.get("quit", "1") == "1":
			get_tree().quit()
		return
	if scene == "journal":
		await load("res://tools/debug/journal.gd").new().run(self, _test)
		if _test.get("quit", "1") == "1":
			get_tree().quit()
		return
	if scene == "ducks":
		await load("res://tools/debug/ducks.gd").new().run(self, _test)
		if _test.get("quit", "1") == "1":
			get_tree().quit()
		return
	if scene == "jail":
		await load("res://tools/debug/jail.gd").new().run(self, _test)
		if _test.get("quit", "1") == "1":
			get_tree().quit()
		return
	if scene == "intro":
		await _opening_test()
		if _test.get("quit", "1") == "1":
			get_tree().quit()
		return
	if scene == "story-revision":
		await load("res://tools/debug/story_revision.gd").new().run(self, _test)
		get_tree().quit()
		return
	if scene == "tidewater-arrival":
		await load("res://tools/debug/tidewater_arrival.gd").new().run(self, _test)
		if _test.get("quit", "1") == "1":
			get_tree().quit()
		return
	if _test.has("shield"):
		# --shield=2/4: shield points left / in all
		GameState.max_shield = int(String(_test["shield"]).get_slice("/", 1))
		GameState.shield = int(String(_test["shield"]).get_slice("/", 0))
	GameState.set_flag("intro_done")
	GameState.set_flag("got_egg")
	GameState.set_flag("has_starter")
	GameState.set_flag("tutorial_done")
	GameState.set_flag("flute_lesson_done")
	# Existing previews start after the new lessons. --scene=mechanic-lessons resets each flag it exercises.
	GameState.set_flag("well_restored")
	GameState.set_flag("ring_rotation_taught")
	GameState.set_flag("lesson_summon")
	# the Codex, with everything already explained (--codex=topic: that one is new, so the Codex chimes in about it)
	GameState.set_flag("has_codex")
	for topic in preload("res://scripts/data/codex_db.gd").TOPICS:
		GameState.set_flag("codex_seen_" + String(topic), String(topic) != String(_test.get("codex", "")))
	# --flags=a+b: extra story flags for any scene (--flags=codex_off: the Codex's tips switched off)
	if _test.has("flags"):
		for f in String(_test["flags"]).split("+"):
			GameState.set_flag(f)
	GameState.gear["flute"] = "reed_flute"
	GameState.set_flag("reed_flute")
	GameState.learn_song("weaken")
	# a Pricklet, a Clawlet and a Grubbit: fire, water and earth (none of Cocoon Cove's dino line, for --scene=mascot)
	for r in [3, 24, 12]:
		var b := Beasts.create(r, 12)
		GameState.add_beast(b)
	if scene.begins_with("world:"):
		var id := scene.substr(6)
		var sp = _test.get("spawn", "start")
		if "," in String(sp):
			sp = Vector2i(int(String(sp).get_slice(",", 0)), int(String(sp).get_slice(",", 1)))
		if _test.has("flags"):
			for f in String(_test["flags"]).split("+"):
				GameState.set_flag(f)
		await _do_goto(id, sp)
		if _test.has("overview"):
			# look down on the whole map from high above its south edge (--overview=1, or =height); --focus=x,y looks at
			# that tile instead, from `height` above and south of it
			while not is_instance_valid(world) or world.cam == null:
				await get_tree().process_frame
			world.cam_free = true
			var mw: float = world.map["w"]
			var mh: float = world.map["h"]
			var hgt := maxf(float(_test["overview"]), 1.0) if float(_test["overview"]) > 1.0 else maxf(mw, mh) * 0.75
			var at := Vector2(mw / 2.0, mh * 0.45)
			var back := mh * 0.55 + hgt * 0.45
			if _test.has("focus"):
				at = Vector2(float(String(_test["focus"]).get_slice(",", 0)), float(String(_test["focus"]).get_slice(",", 1)))
				back = hgt * 0.8
			world.cam.position = Vector3(at.x, hgt, at.y + back)
			world.cam.look_at(Vector3(at.x, 0, at.y), Vector3.UP)
		await get_tree().create_timer(wait).timeout
	elif scene == "battle":
		await _do_goto("route3", "south")
		await get_tree().create_timer(1.0).timeout
		var foes := [Beasts.create(27, 10), Beasts.create(30, 11), Beasts.create(9, 12, true)]
		# --foes=78,30,81: these races instead (at --foe_level, default 10)
		if _test.has("foes"):
			foes = Array(String(_test["foes"]).split(",")).map(func(r: String): return Beasts.create(int(r), int(_test.get("foe_level", "10"))))
		if _test.get("kind", "") == "fishing":
			# a beast reeled in: the dock and the water
			start_battle({"wild": true, "foes": [Beasts.create(27, 8)], "seed": 5, "fishing": true})
		elif _test.get("kind", "") == "robots":
			foes = [Beasts.create(44, 12), Beasts.create(45, 12), Beasts.create(46, 12)]
			start_battle({"wild": false, "foes": foes, "seed": 5, "trainer": {"name": "Gearheart", "cls": "CEO", "look": {"skin": "#e8c0a0", "hair": "#d8d8e0", "shirt": "#1a1a22", "pants": "#1a1a22", "hat": "#2a2a2a", "outfit": "coat"}}})
		else:
			start_battle({"wild": true, "foes": foes, "seed": 5})
		# (--keys: pressed once the command panel is up, as for --scene=ring)
		await _battle_keys()
		# --codex_tap=1: a real screen tap on the Codex's head once --keys are in (while choosing, or with keys that
		# start the round, during its actions); --codex_tap_at=seconds waits first
		if _test.get("codex_tap", "") == "1":
			await _wait(float(_test.get("codex_tap_at", "0")))
			var h = preload("res://scripts/ui/codex.gd").head
			if is_instance_valid(h) and h.is_visible_in_tree():
				var at: Vector2 = h.get_global_rect().get_center()
				for down in [true, false]:
					var t := InputEventScreenTouch.new()
					t.index = 0
					t.position = at
					t.pressed = down
					Input.parse_input_event(t)
					await get_tree().process_frame
				print("codex tap at ", at, "  paused ", get_tree().paused, "  top ", UI.stack.back() if not UI.stack.is_empty() else null)
			else:
				print("codex tap: head not showing")
			await _wait(float(_test.get("shot_after", "1.5")))
			print("after tap: paused ", get_tree().paused, "  top ", UI.stack.back() if not UI.stack.is_empty() else null)
			if _test.has("shot"):
				_save_shot(String(_test["shot"]))
		# --notes=foes|foe|allies: a song's notes flying from your flute to them (take the --shot at --wait 0.5)
		if _test.has("notes"):
			await get_tree().create_timer(2.5).timeout
			for c in view.get_children():
				if c.has_method("_song_fx"):
					# (as in a real song, the command panel and its tip are out of the way)
					c._show_option({}, {})
					if not UI.stack.is_empty():
						UI.stack.back().visible = false
					var to: Array = c._alive(c.ally_slots) if _test["notes"] == "allies" else c._alive(c.foe_slots)
					if _test["notes"] == "foe":
						to = to.slice(0, 1)
					c._song_fx(c.PLAYER_POS, to, true)
		await get_tree().create_timer(wait).timeout
	elif scene == "summon":
		# a summon's whole show on a wild trio, called on the first round (--el=fire|water|air|earth|ghost; take the
		# --shot at --wait seconds: about 4 is its arrival, 7 its attack)
		var el := String(_test.get("el", "fire"))
		GameState.summons = [el]
		GameState.max_shield = 2
		GameState.shield = 2
		await _do_goto(String(_test.get("map", "route3")), "south")
		await get_tree().create_timer(1.0).timeout
		var sfoes := [Beasts.create(27, 14), Beasts.create(30, 15), Beasts.create(9, 14)]
		start_battle({"wild": true, "foes": sfoes, "seed": 5, "autoplay": true, "auto_summon": el})
		await get_tree().create_timer(wait).timeout
		print("summon %s: foes' HP %s, shield %d" % [el, sfoes.map(func(f): return "%d/%d" % [f.hp, f.max_hp()]), GameState.shield])
	elif scene == "guardian":
		await _guardian_test(String(_test.get("temple", "water")))
	elif scene == "tides-walk":
		await _tides_walk_test()
	elif scene == "tides-panel":
		# the Temple of Tides' sealed wave panel in the drained hall's west wall, the hero beside it (--shot=...)
		UI.auto = true
		for f in ["ritual_done", "tides_falls_solved", "tides_maze_solved"]:
			GameState.set_flag(f)
		await _go("reef")
		await _wait(1.0)
		var hall := String(_bld("temple")["interior"])
		await _go(hall, "entry")
		await _settle(hall)
		await _walk_test([Vector2i(2, 10)])
		world.facing = Vector2i(-1, 0)
		await _wait(float(_test.get("wait", "1.5")))
		# (the panel stays a locked doorway in the wall, not floor under its anchor)
		print("tides-panel: panel tile is %s" % ("a wall doorway" if MapGen.get_t(world.map, 0, 10) == MapGen.LOCKED else "NOT a wall doorway"))
		if _test.has("shot"):
			_save_shot(String(_test["shot"]))
			await _wait(0.5)
		if _test.has("shot2"):
			# a closer look straight at the panel
			world.cam_free = true
			var pc := Vector3(0.5, -0.6, 10.5)
			world.cam.position = pc + Vector3(4.0, 0.9, 1.6)
			world.cam.look_at(pc)
			await _wait(0.3)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			_save_shot(String(_test["shot2"]))
			await _wait(0.5)
	elif scene == "ring":
		# a trainer battle on the ring, driven by key presses once the command panel is up:
		#   --keys=a,r,a,d,u,b...  (a = A, b = B, l / r = left / right, u / d = up / down), --kind=wild for wild beasts
		await _do_goto("route3", "south")
		await _wait(1.0)
		var flv := int(_test.get("foe_level", "10"))
		# --down=1: your first beast has fainted (its tile crossed out)
		if _test.get("down", "0") == "1" and GameState.party.size() > 1:
			GameState.party[1].hp = 0
		# water beasts (the worm, earth and water, too)
		var team := [Beasts.create(27, flv), Beasts.create(24, flv + 1), Beasts.create(21, flv), Beasts.create(27, flv - 1), Beasts.create(24, flv)]
		if _test.get("kind", "") == "wild":
			start_battle({"wild": true, "foes": [Beasts.create(27, 10), Beasts.create(30, 11)], "seed": 5})
		else:
			start_battle({"wild": false, "foes": team, "seed": 5, "trainer": {"name": "Marina", "cls": "Swimmer", "shield": int(_test.get("foe_shield", "1")),
				"look": {"skin": "#e0b090", "hair": "#2a4a8a", "shirt": "#3a8ac8", "pants": "#1a2a4a"}}})
		await _battle_keys()
		await _wait(wait)
	elif scene == "defeat":
		# a foe vanishing in a puff of smoke, with a damage number on its partner (--at = seconds after the puff);
		# --trainer=foe|ally|robot: a trainer beaten instead, dropping to one knee (a robot powering down)
		await _do_goto("route3", "south")
		await _wait(1.0)
		var beaten := String(_test.get("trainer", ""))
		if beaten == "":
			start_battle({"wild": true, "foes": [Beasts.create(27, 10), Beasts.create(30, 11)], "seed": 5})
		else:
			var tr := {"name": "Marina", "cls": "Swimmer", "shield": 0, "look": {"skin": "#e0b090", "hair": "#2a4a8a", "shirt": "#3a8ac8", "pants": "#1a2a4a"}}
			var bfoes := [Beasts.create(27, 10), Beasts.create(30, 11)]
			if beaten == "robot":
				tr = {"name": "Unit 301", "cls": "Gearheart Sentry", "shield": 0, "robot_body": RaceDB.ROBOT_MODELS[RaceDB.ROBOTS[0]]}
			elif beaten == "beaver":
				# a well beaver (Story.WELL_BEAVERS) with its two Quillets, both knocked out before it drops
				tr = {"name": "Nub", "cls": "Beaver", "shield": 0, "look": {"critter": "beaver"}, "claws": true}
				bfoes = [Beasts.create(12, 12), Beasts.create(17, 12)]
			start_battle({"wild": false, "foes": bfoes, "seed": 5, "trainer": tr})
		await _wait(2.5)
		var bt: Node = null
		for c in view.get_children():
			if c.get_script() == load(BATTLE_PATH):
				bt = c
		if beaten == "beaver" and _test.has("claw"):
			# --claw=bite|slash|earth: the beaver's own attack on one of your beasts (once they're out), shot --at seconds in
			for i in 600:
				if bt._alive(bt.ally_slots).all(func(x): return bt.nodes.has(x)) and not bt._alive(bt.ally_slots).is_empty():
					break
				await get_tree().process_frame
			await _wait(0.5)
			bt._do_rival_claws({"attack": String(_test["claw"])})
			await _wait(float(_test.get("at", "1.5")))
			if _test.has("shot"):
				_save_shot(String(_test["shot"]))
			get_tree().quit()
			return
		if beaten != "":
			GameState.shield = 0
			if beaten == "beaver":
				for f in bt.foe_slots:
					if f != null:
						f.hp = 0
				await bt._handle_faints()
			bt._strike(null, "ally" if beaten == "ally" else "foe")
			await _wait(float(_test.get("at", "1.5")))
			if _test.has("shot"):
				_save_shot(String(_test["shot"]))
			get_tree().quit()
			return
		bt._caption("Pricklet gained 27 XP. Grubbit grew to Lv 13!")
		bt.foe_slots[0].hp = 0
		bt._handle_faints()
		bt._float_text(bt.foe_slots[1], "-27", Color("#ffe060"))
		await _wait(float(_test.get("at", "0.2")))
	elif scene == "flute":
		await _do_goto("route1", "south")
		await get_tree().create_timer(1.0).timeout
		var fo := {}
		if _test.has("level"):
			fo["level"] = int(_test["level"])
		# --mode=learn (it plays first) or demo; --lesson=1: a teacher's lesson, played by Mom
		fo["mode"] = String(_test.get("mode", "play"))
		if _test.get("lesson", "0") == "1":
			fo["lesson"] = true
			fo["performer"] = "Mom"
		# --goal=0.9: a learn-mode bar to pass (with --outcome, shows "Not quite...")
		if _test.has("goal"):
			fo["goal"] = {"accuracy": float(_test["goal"])}
		# --base=1: a battle performance (only the original melody, whatever --level says)
		if _test.get("base", "0") == "1":
			fo["base"] = true
		UI.flute_ex(_test.get("song", "shanty"), "Test", fo)
		if _test.has("play"):
			await get_tree().create_timer(0.3).timeout
			var g = UI.stack.back()
			g._end_listen()
			for i in int(_test["play"]):
				g.phase = "play"
				for btn in g.melody[i]:
					g._press(int(btn))
				await get_tree().create_timer(0.3).timeout
			if _test.has("slip"):
				g._slip(0)
		# --outcome=zone0..zone3 (finished in that timer colour, --slips=N wrong notes), time or misses (failed), or demo
		# (someone else's song ends): jumps straight to the result card
		if _test.has("outcome"):
			await get_tree().create_timer(0.3).timeout
			var g = UI.stack.back()
			var o := String(_test["outcome"])
			g.mistakes = int(_test.get("slips", "0"))
			if o == "time" or o == "misses":
				g.pos = mini(2, g.melody.size() - 1)
				if o == "misses":
					g.mistakes = g.LIVES
				g._fail(o)
			elif o == "demo":
				g._end_listen()
			else:
				g.pos = g.melody.size()
				g.zone = int(o.trim_prefix("zone"))
				g.phase = "result"
		await get_tree().create_timer(wait).timeout
	elif scene == "sim":
		Engine.time_scale = 40.0
		await _do_goto("route5", "south")
		await get_tree().create_timer(1.0).timeout
		var tally := {}
		for i in int(_test.get("n", "6")):
			GameState.heal_party()
			var foes2 := []
			for k in randi_range(1, 3):
				foes2.append(Beasts.create(RaceDB.random_race(), randi_range(9, 14), randf() < 0.3))
			var r: String = await start_battle({"wild": i % 2 == 0, "foes": foes2, "autoplay": true, "trainer": {"name": "Sim", "cls": "Bot"}})
			tally[r] = tally.get(r, 0) + 1
			print("battle ", i, ": ", r, "  party lv ", GameState.party.map(func(x): return x.level))
		print("SIM RESULTS ", tally)
		# merge checks: final forms at their level limit (Lv 40 at rank 1), a fire one and an air one
		var a := Beasts.create(0, 40)
		var b2 := Beasts.create(30, 40)
		var m := Beasts.merge(a, b2, true)
		print("merge: ", m.nickname, " rank ", m.rank, " lv ", m.level, " el ", m.element_text(), " moves ", m.moves, " genes ", m.genes)
		var g := Beasts.create(6, 40, true)
		print("ghost merge allowed? ", Beasts.can_merge(m, g, false), " | ", Beasts.can_merge(a, g, true))
		Engine.time_scale = 1.0
	elif scene == "flow":
		await _flow_test()
	elif scene == "dialog":
		await _do_goto("caccoon", "start")
		await get_tree().create_timer(1.5).timeout
		UI.say(["Ah, Tester! There you are. Today you become a beast trainer. Every trainer needs a partner, and I have four young beasts here."], "Elder Rowan")
		await get_tree().create_timer(wait).timeout
	elif scene == "arena-entry":
		await _arena_entry_test()
		await get_tree().create_timer(wait).timeout
	elif scene == "island-updates":
		await load("res://tools/debug/island_updates.gd").new().run(self, _test)
	elif scene == "egg-sale-hud":
		await load("res://tools/debug/egg_sale_hud.gd").new().run(self, _test)
	elif scene == "arena-ladder":
		await load("res://tools/debug/arena_ladder.gd").new().run(self, _test)
	elif scene == "mobile-menus":
		await load("res://tools/debug/mobile_menus.gd").new().run(self, _test)
		await _wait(wait)
	elif scene == "ring-start":
		await load("res://tools/debug/ring_start.gd").new().run(self, _test)
	elif scene == "kennel":
		await load("res://tools/debug/kennel.gd").new().run(self, _test)
	elif scene == "robe-options":
		await load("res://tools/debug/robe_options.gd").new().run(self, _test)
	elif scene == "mage-preview":
		await load("res://tools/debug/mage_preview.gd").new().run(self, _test)
	elif scene == "action-icons":
		await load("res://tools/debug/action_icons.gd").new().run(self, _test)
	elif scene == "egg-sales":
		# Real sale menus, seeded with demo eggs; no player saves are loaded or written.
		var town := String(_test.get("buyer", ""))
		var place := "caccoon" if town == "" else town
		for lesson in Story.ARENA_LESSONS:
			GameState.set_flag("lesson_" + String(lesson["lesson"]))
		UI.auto = true
		await _go(MapLoader.interior_of(place, "center" if town == "" else "arena"), "entry")
		await _wait(1.0)
		UI.auto = false
		GameState.eggs = []
		for race in [0, 24, 12, 30, 39]:
			GameState.add_egg(race)
		GameState.add_egg(0, true)
		Places.sell_eggs(town)
		await get_tree().create_timer(wait).timeout
	elif scene == "rescue":
		await _rescue_test()
	elif scene == "center":
		await _do_goto("caccoon", "center")
		await get_tree().create_timer(1.5).timeout
		Places.storage()
		await get_tree().create_timer(0.3).timeout
		Menus.pick_beast("Withdraw which beast?", GameState.party)
		await get_tree().create_timer(wait).timeout
	elif scene == "input":
		await _do_goto("caccoon", "start")
		await _wait(1.5)
		var start_pos: Vector2i = world.player_pos
		Input.action_press("move_right")
		await _wait(0.6)
		Input.action_release("move_right")
		await _wait(0.4)
		print("walked from ", start_pos, " to ", world.player_pos)
		_press("menu")
		await _wait(0.3)
		print("menu open: ", UI.stack.size())
		_press("ui_down")
		await _wait(0.15)
		_press("ui_down")
		await _wait(0.15)
		_press("ui_accept")
		await _wait(0.4)
		print("after accept stack: ", UI.stack.size(), " top title: ", UI.stack.back().title if UI.stack.size() > 0 and "title" in UI.stack.back() else "?")
		_press("ui_cancel")
		await _wait(0.3)
		_press("ui_cancel")
		await _wait(0.3)
		_press("ui_cancel")
		await _wait(0.3)
		print("menus closed: ", UI.stack.size() == 0)
		_press("pause")
		await _wait(0.3)
		print("paused: ", get_tree().paused, " overlay: ", UI.stack.size())
		_press("pause")
		await _wait(0.3)
		print("unpaused: ", not get_tree().paused)
		_press("interact")
		await _wait(0.3)
		print("interact ok, stack: ", UI.stack.size())
		while UI.stack.size() > 0:
			_press("ui_accept")
			await _wait(0.2)
		Input.action_press("move_up")
		await _wait(0.8)
		Input.action_release("move_up")
		await _wait(0.3)
		print("walked to ", world.player_pos)
	elif scene == "doors":
		await _do_goto("caccoon", "center")
		await _wait(1.5)
		print("outside at ", world.player_pos, " facing ", world.facing, " map ", world.map_id)
		Input.action_press("move_up")
		await _wait(0.3)
		Input.action_release("move_up")
		await _wait(1.5)
		print("after walking into door: map ", world.map_id, " at ", world.player_pos, " npcs ", world.npcs.size())
		# up to the nurse's counter
		Input.action_press("move_up")
		await _wait(2.0)
		Input.action_release("move_up")
		await _wait(0.4)
		_press("interact")
		await _wait(0.6)
		print("talk to nurse at ", world.player_pos, " -> stack ", UI.stack.size(), " top ", UI.stack.back().title if UI.stack.size() > 0 and "title" in UI.stack.back() else "")
		while UI.stack.size() > 0:
			_press("ui_cancel")
			await _wait(0.25)
		Input.action_press("move_down")
		await _wait(2.6)
		Input.action_release("move_down")
		await _wait(1.5)
		print("after leaving: map ", world.map_id, " at ", world.player_pos, " facing ", world.facing)
	elif scene == "phone-save":
		await _go(MapLoader.interior_of("caccoon", "home"), "entry")
		await _wait(0.6)
		await load("res://tools/debug/phone_save.gd").new().run(self)
	elif scene == "phone":
		# the first morning: going to leave home rings the phone, and you can't go until you've answered; Dad's call
		# saves the game; a payphone takes 5 coins, and without them there's no call
		UI.auto = true
		var bad := 0
		_test["save_dir"] = "res://build/phone_test_saves/"
		for i in GameState.SLOT_COUNT:
			GameState.delete_slot(i)
		var home := MapLoader.interior_of("caccoon", "home")
		await _do_goto(home, "entry")
		await _wait(1.0)
		# A call keeps the close-up through menu closures, then releases it on hangup.
		await world.begin_phone_call()
		bad += int(not world.phone_call_active or not is_instance_valid(world.phone_receiver))
		world.menu_shot_end()
		await _wait(0.7)
		bad += int(not world._shot_on or world._shot_w < 0.99)
		bad += int(world.shot_subject != world.phone_receiver)
		var phone_screen: Vector2 = world.cam.unproject_position(world.phone_receiver.global_position)
		var screen: Vector2 = world.get_viewport().get_visible_rect().size
		bad += int(phone_screen.distance_to(screen / 2.0) > 2.0)
		var bubble := UI.DialogBox.new()
		bubble.setup(["Hello from the receiver."], "Dad", null, world.phone_receiver)
		UI.push(bubble)
		await _wait(0.1)
		bad += int(not bubble._project_head())
		var projected: Vector2 = world.cam.unproject_position(world.phone_receiver.global_position) * bubble.get_viewport_rect().size / screen
		bad += int(bubble._head_screen.distance_to(projected) > 2.0)
		UI.pop(bubble)
		await world.end_phone_call()
		bad += int(world.phone_call_active or world.phone_receiver != null or world._shot_on)
		UI.auto_answers = [-1]
		await Phone.call_home(world)
		bad += int(world.phone_call_active or world.shot_subject != null)
		var out := {}
		for t in world.map["exits"]:
			if world.map["exits"][t]["to"] == "caccoon":
				out = world.map["exits"][t]
		var left: bool = await Story.can_use_exit(world, out)
		var ringing: bool = world.get_node_or_null("Ringer") != null
		print("leave before the call: ", left, "  ringing: ", ringing)
		bad += int(left) + int(not ringing)
		UI.auto_answers = [0, 0]
		await Phone.call_home(world)
		var saved := GameState.current_slot >= 0 and GameState.has_save()
		left = await Story.can_use_exit(world, out)
		print("after Dad's call: called_dad ", GameState.flag("called_dad"), "  saved ", saved, "  slot ", GameState.current_slot, "  leave ", left)
		bad += int(not GameState.flag("called_dad")) + int(not saved) + int(not left)
		await _do_goto("caccoon", "start")
		await _wait(1.0)
		print("payphone at ", world.map.get("payphone", "none"))
		bad += int(not world.map.has("payphone"))
		GameState.gold = 3
		var before := GameState.gold
		await Phone.call_home(world, Phone.FEE)
		print("broke: gold ", before, " -> ", GameState.gold)
		bad += int(GameState.gold != before)
		GameState.gold = 20
		UI.auto_answers = [0, 0, 0]
		await Phone.call_home(world, Phone.FEE)
		print("paid: gold 20 -> ", GameState.gold)
		bad += int(GameState.gold != 20 - Phone.FEE)
		print("log: ", UI.auto_log.slice(maxi(0, UI.auto_log.size() - 6)))
		# Declining Dad's save leaves the existing journey untouched, then still asks whether to continue.
		var save_before := FileAccess.get_file_as_bytes(GameState.slot_path(GameState.current_slot))
		UI.auto_log.clear()
		UI.auto_answers = [0, 1, 0]
		await Phone.call_home(world)
		bad += int(FileAccess.get_file_as_bytes(GameState.slot_path(GameState.current_slot)) != save_before)
		bad += int(not "Dad: Would you like me to save your journey?" in UI.auto_log)
		bad += int(not "Dad: Do you want to continue playing?" in UI.auto_log)
		# away from home you can call Mom instead (the payphone still takes its coins): a tip, and nothing is saved
		GameState.gold = 20
		UI.auto_log.clear()
		UI.auto_answers = [1]
		await Phone.call_home(world, Phone.FEE)
		var mom_log := " | ".join(UI.auto_log)
		print("Mom from the payphone: gold 20 -> ", GameState.gold, "  ", mom_log)
		bad += int(GameState.gold != 20 - Phone.FEE) + int(not "Mom: " in mom_log) + int("wrote it all down" in mom_log)
		var tips := []
		for i in 3:
			tips.append(" ".join(Phone.mom_tip()))
		print("Mom's tips take turns: ", tips)
		bad += int(tips[0] == tips[1] or tips[1] == tips[2] or tips[0] == "")
		# what she makes of your beasts' levels: none before you have a beast; else next to the Isle Trail's (Lv 4-7)
		GameState.party = []
		bad += int(not Phone.level_advice(world).is_empty())
		await _do_goto("route2", "west")
		await _wait(1.0)
		GameState.party = [Beasts.create(24, 1)]
		for spec in [[1, "far too strong"], [3, "a little strong"], [6, "just right"], [12, "stronger than you need"]]:
			GameState.party[0].level = spec[0]
			var advice := " ".join(Phone.level_advice(world))
			print("Lv %d on %s: %s" % [spec[0], world.map_id, advice])
			bad += int(not String(spec[1]) in advice or not "Isle Trail are Lv 4 to 7" in advice)
		# in a town, with no wild beasts about: the arena master you're to face next (Marina, Lv 9-10)
		await _do_goto("caccoon", "start")
		await _wait(1.0)
		for f in ["got_egg", "has_starter", "tutorial_done"]:
			GameState.set_flag(f)
		GameState.gear["flute"] = "reed_flute"
		GameState.learn_song("weaken")
		var town_advice := " ".join(Phone.level_advice(world))
		print("next goal ", Story.next_goal(), " in town: ", town_advice)
		bad += int(not "Tide Captain Marina's beasts are Lv 9 to 10" in town_advice)
		# Every phone, including home, offers the company; at home it's second, since Mom's in the room and can't be
		# called there (away it's third, after Dad and Mom).
		await _do_goto(home, "entry")
		await _wait(1.0)
		# before a SkyTower employee gives you the number, there's only Dad to call from home
		GameState.flags.erase(Phone.SKYTOWER_FLAG)
		GameState.courier_request = {}
		UI.auto_log.clear()
		UI.auto_answers = [1]
		await Phone.call_home(world)
		print("no number yet: ", UI.auto_log)
		bad += int(UI.auto_log.size() != 1 or not GameState.courier_request.is_empty())
		# Skykeeper Aria gives you the number the first time you talk to her, and explains the couriers
		UI.auto_log.clear()
		UI.auto_answers = [2]
		await Places.skytower_desk()
		print("Aria, first time: ", UI.auto_log)
		bad += int(not GameState.flag(Phone.SKYTOWER_FLAG)) + int(not "take our number" in " ".join(UI.auto_log))
		UI.auto_log.clear()
		UI.auto_answers = [2]
		await Places.skytower_desk()
		bad += int("take our number" in " ".join(UI.auto_log))
		UI.auto_log.clear()
		UI.auto_answers = [1, 0]
		var call_gold := GameState.gold
		await Phone.call_home(world)
		print("at home: ", UI.auto_log)
		bad += int(not "Who will you call" in " ".join(UI.auto_log))
		bad += int(GameState.courier_request.get("service", -1) != 0 or GameState.gold != call_gold)
		GameState.courier_request = {}
		print("Mom callable at home: ", not Phone._at_home(world))
		bad += int(not Phone._at_home(world))
		print("PHONE TEST DONE: %d problem(s)" % bad)
		UI.auto = false
	elif scene == "doorway":
		await _doorway_test()
	elif scene == "call":
		# calling Dad, for a screenshot: from the phone at home, the town square's payphone (--where=payphone) or a
		# Beast Center's (--where=center, in --town), standing at --stand=x,y facing --face=dx,dy (by the phone if not
		# given); A is pressed --presses times (4: past "Dad", Yes and the dialling, to Dad's first line; the call
		# never gets as far as saving). Dad says --name (the game's default). --who=mom calls Mom instead (away from
		# home), with the story up to Bellerive's arena, a beast of --level for her advice and her --tip'th tip
		var where := String(_test.get("where", "home"))
		var pay := where == "payphone"
		var town := String(_test.get("town", "caccoon"))
		await _go(town if pay else MapLoader.interior_of(town, "center" if where == "center" else "home"), "start" if pay else "entry")
		await _wait(1.0)
		GameState.gold = 20
		GameState.player_name = String(_test.get("name", "Andrew"))
		if _test.get("who", "dad") == "mom":
			for flag in ["got_egg", "has_starter", "tutorial_done", "called_dad"]:
				GameState.set_flag(flag)
			GameState.gear["flute"] = "reed_flute"
			GameState.learn_song("weaken")
			GameState.party = [Beasts.create(24, int(_test.get("level", "6")))]
			if _test.has("tip"):
				Phone._tip_turn = int(_test["tip"])
		var by := Vector2i(10, 3)
		var toward := Vector2i(1, 0)
		var phones: Array = world.map.get("furniture", {}).keys().filter(func(t): return world.map["furniture"][t] == "phone")
		if world.map.has("counter_phone"):
			phones.append(world.map["counter_phone"])
		for t in phones:
			for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if world._walkable(t + d):
					by = t + d
					toward = -d
					break
		var st := String(_test.get("stand", "14,10" if pay else "%d,%d" % [by.x, by.y])).split(",")
		var fc := String(_test.get("face", "0,-1" if pay else "%d,%d" % [toward.x, toward.y])).split(",")
		var at := Vector2i(int(st[0]), int(st[1]))
		var f := Vector2i(int(fc[0]), int(fc[1]))
		world.player_pos = at
		world.player.position = world.tile_pos(at)
		world.facing = f
		load("res://scripts/gfx/voxel_person.gd").face(world.player, f)
		Phone.call_home(world, Phone.FEE if pay else 0)
		# Dad comes first, then (away from home) Mom, then SkyTower Inc
		if _test.get("who", "dad") == "mom" and not Phone._at_home(world):
			while UI.stack.is_empty():
				await _wait(0.1)
			await _wait(0.4)
			await _press("ui_down")
		for i in int(_test.get("presses", "4")):
			await _wait(0.7)
			await _press("ui_accept")
		await _wait(wait)
	elif scene == "talk-menu":
		# the menu shot (world.gd menu_shot_begin), for a screenshot: talk to the keeper of --town's --place (a
		# building's shop kind, "center" by default; --place=outside: the first person in the town), from the side
		# --side=dx,dy of them (0,1: south, across a counter if there's one), and A is pressed until a menu is up
		var town := String(_test.get("town", "caccoon"))
		var place := String(_test.get("place", "center"))
		await _go(town if place == "outside" else MapLoader.interior_of(town, place), "start" if place == "outside" else "entry")
		await _wait(1.0)
		var side_s := String(_test.get("side", "0,1")).split(",")
		var side := Vector2i(int(side_s[0]), int(side_s[1]))
		var placed := false
		for p in world.npcs:
			if placed or not is_instance_valid(world.npcs[p].get("node")):
				continue
			for k in [1, 2]:
				var stand: Vector2i = p + side * k
				if world._walkable(stand) and (k == 1 or world._counter_like(p + side)):
					world.player_pos = stand
					world.player.position = world.tile_pos(stand)
					world.facing = -side
					load("res://scripts/gfx/voxel_person.gd").face(world.player, -side)
					placed = true
					break
		print("talk-menu placed: ", placed, " at ", world.player_pos)
		world._interact()
		for i in 12:
			await _wait(0.6)
			if not UI.stack.is_empty() and UI.stack.back() is UI.ListMenu:
				break
			await _press("ui_accept")
		await _wait(wait)
	elif scene == "knock":
		# locked doors: you knock and someone shouts through it; the cathedral opens once its guard is beaten
		UI.auto = true
		for spec in [["tidewater", "house"], ["gravenmoor", "cathedral"]]:
			await _do_goto(spec[0], "start")
			await _wait(1.0)
			for b in world.map["buildings"]:
				if b["shop"] != spec[1]:
					continue
				print("%s %s door %s locked=%s" % [spec[0], b["shop"], b["door"], b.get("locked", false)])
				if b.get("locked", false):
					await world._enter_building(b)
					print("  knock -> ", UI.auto_log, "  still on ", world.map_id)
					UI.auto_log.clear()
			if spec[1] == "cathedral":
				GameState.set_flag("tr_gravenmoor_gate")
				world.refresh_locks()
				for b in world.map["buildings"]:
					if b["shop"] == "cathedral":
						print("  after the guard falls: locked=%s" % b.get("locked", false))
		UI.auto = false
	elif scene == "skytower":
		# into the Sky Tower, a word at the ticket desk, up the stairs to the roof and away on the Tempestrix
		UI.auto = true
		GameState.visited = ["caccoon", "tidewater"]
		GameState.gold = 500
		await _do_goto("tidewater", "skytower")
		await _wait(1.0)
		await world._enter_building(world.doors[world.player_pos + Vector2i(0, -1)])
		await _wait(1.2)
		print("inside: ", world.map_id, " at ", world.player_pos)
		for p in world.npcs:
			if world.npcs[p].get("kind", "") == "keeper":
				await Story.talk(world, world.npcs[p])
		print("  desk -> ", UI.auto_log)
		UI.auto_log.clear()
		var stairs: Vector2i = world.map["exits"].keys().filter(func(t): return "@2" in String(world.map["exits"][t]["to"]))[0]
		var lobby: String = world.map_id
		var roof: String = world.map["exits"][stairs]["to"]
		# The front door is a visible hinged side-wall door, usable in both directions.
		var front: Vector2i = world.map["front_doors"][0]
		var outside: String = world.map["parent"]
		world.player_pos = front + Vector2i(-1, 0)
		world.player.position = world.tile_pos(world.player_pos)
		world._step(Vector2i(1, 0), false)
		await _wait(2.0)
		assert(world.map_id == outside, "Sky Tower front door must exit to town")
		await world._enter_building(world.doors[world.player_pos + Vector2i(0, -1)])
		await _wait(1.2)
		assert(world.map_id == lobby, "Sky Tower front door must allow re-entry")
		print("SKY TOWER DOOR DONE: exit, re-entry")
		var foot: Vector2i = world.stair_ways[stairs][0]
		world.player_pos = foot
		world.player.position = world.tile_pos(foot)
		world._step(stairs - foot, false)
		await _wait(2.0)
		assert(world.map_id == roof, "Sky Tower stairs must reach the roof")
		print("upstairs: ", world.map_id, " at ", world.player_pos, " npcs ", world.npcs.values().map(func(n): return n.get("name", "")))
		# Walk down through the shared stairwell, then back up before taking the flight.
		var down: Vector2i = world.stair_ways.keys().filter(func(t): return not world.stair_ways[t].is_empty())[0]
		var landing: Vector2i = world.stair_ways[down][0]
		world.player_pos = landing
		world.player.position = world.tile_pos(landing)
		world._step(down - landing, false)
		await _wait(2.0)
		assert(world.map_id == lobby and world.player_pos == foot, "Sky Tower descent must return to the foot of the stairs")
		world._step(stairs - foot, false)
		await _wait(2.0)
		assert(world.map_id == roof, "Sky Tower stairs must remain usable after descending")
		print("SKY TOWER STAIRS DONE: ascent, descent, ascent")
		UI.auto_answers = [0]
		for p in world.npcs:
			if world.npcs[p].get("id", "") == "thunderhawk":
				await Story.talk(world, world.npcs[p])
		await _wait(2.0)
		print("  bird -> ", UI.auto_log, "  now at ", world.map_id, " gold ", GameState.gold)
		UI.auto = false
	elif scene == "worldmap":
		GameState.set_flag("world_map")
		GameState.visited = ["caccoon", "tidewater", "shellhaven", "kelpwick", "dustwell"]
		GameState.crests = ["Wave Crest", "Coral Crest"]
		await _do_goto("route3", "south")
		await _wait(1.5)
		Menus.world_map()
		await _wait(wait)
	elif scene.begins_with("beasts:"):
		await _beast_gallery(int(scene.substr(7)))
		await _wait(wait)
	elif scene.begins_with("styles:"):
		await _style_gallery(scene.substr(7))
		await _wait(wait)
	elif scene.begins_with("gallery:"):
		var parts := scene.split(":")
		await _gallery(parts[1], int(parts[2]) if parts.size() > 2 else 0)
		await _wait(wait)
	elif scene.begins_with("book"):
		await _do_goto(_test.get("map", "tidewater"), "center")
		await _wait(1.5)
		GameState.gold = 4321
		GameState.max_shield = 2
		GameState.shield = 2
		GameState.shards = 3
		GameState.crests = ["Wave Crest", "Coral Crest", "Spur Crest"]
		GameState.learn_song("jig")
		GameState.learn_song("lullaby")
		GameState.add_egg(27)
		for id in ["potion", "fire_bomb", "haste_tonic", "power_collar", "sheet_hymn", "silver_flute"]:
			GameState.add_item(id, 2)
		var m := Beasts.merge(Beasts.create(0, 40), Beasts.create(30, 40))
		m.level = 44
		GameState.beast_slots = 4
		GameState.add_beast(m)
		for i in 10:
			GameState.seen[str(i * 3)] = true
		GameState.set_flag("world_map", _test.get("no_map", "0") != "1")
		# --flyer=1: an air beast strong enough to carry you (the Map page's Fly); --visited=a,b: the towns you've been to
		if _test.get("flyer", "0") == "1":
			GameState.beast_slots += 1
			GameState.add_beast(Beasts.create(32, 42))
		if _test.has("visited"):
			GameState.visited = Array(String(_test["visited"]).split(","))
		Menus.pause_menu(world, scene.get_slice(":", 1))
		await _wait(0.6)
		for i in int(_test.get("downs", "0")):
			_press("ui_down")
			await _wait(0.12)
		# --next=N: the first scroll rail's down arrow pressed N times (scroll_rail.gd)
		for i in int(_test.get("next", "0")):
			for rail in get_tree().root.find_children("*", "VBoxContainer", true, false):
				if rail.get_script() != null and String(rail.get_script().resource_path).ends_with("scroll_rail.gd") and rail.active:
					rail.step(1)
					break
			await _wait(0.4)
		if _test.has("flip"):
			# --flip=sapphire: Settings > Gem changed with the book open (not saved)
			await _wait(1.0)
			Prefs.accent = String(_test["flip"])
			Prefs.changed.emit()
		await _wait(wait)
	elif scene == "diagonal-input":
		await load("res://tools/debug/diagonal_input.gd").new().run(self, _test)
	elif scene == "diagonal":
		await load("res://tools/debug/diagonal.gd").new().run(self, _test)
	elif scene == "walk4":
		# four-way walking on the grid (--touch adds the d-pad): two keys at once, a change of way mid-step, the
		# gamepad's d-pad and stick, B to run, tap to walk and a porch's raised deck; every stop must be on a tile centre
		await _walk4_test()
		await _wait(wait)
	elif scene == "coaches":
		# the teachers stop you: a new trainer walks the Coastal Path to Bellerive and into its arena talking to no one,
		# and every teacher must spot them and give their lesson
		await _coaches_test()
	elif scene == "mascot":
		# each town's mascot and its signature move: the move's rules, then teaching it (Lv 39: not yet; Lv 40: yes),
		# another race, and a merge. With --plaque (rendered): reads the statue's plaque on screen instead.
		if _test.has("plaque"):
			await _do_goto("caccoon", Vector2i(17, 12), Vector2i(0, -1))
			await _wait(1.5)
			world._interact()
			for i in int(_test.get("pages", "2")):
				await _wait(0.8)
				_press("ui_accept")
			await _wait(wait)
		else:
			await _mascot_test()
	elif scene == "flutelesson":
		# the first lone wild beast after Uncle Rafe's lesson: Weaken, then beating it for its egg (played by the autoplay)
		GameState.set_flag("flute_lesson_done", false)
		# a new trainer's: just the starter caught so far
		GameState.caught = {}
		await _do_goto("route1", "west")
		await _wait(1.5)
		UI.auto = true
		UI.auto_flute = [{"acc": 0.8, "mistakes": 0}]
		var before := GameState.party.size() + GameState.storage.size()
		var eggs_before := GameState.eggs.size()
		var res: String = await Story.wild_battle(world, [Beasts.create(27, 3)], "wild")
		print("flute lesson: result ", res, "  done ", GameState.flag("flute_lesson_done"), "  beasts before ", before, " after ", GameState.party.size() + GameState.storage.size(),
			"  eggs before ", eggs_before, " after ", GameState.eggs.size())
		for l in UI.auto_log:
			if l.begins_with("[menu]") or l.begins_with("[cinematic]"):
				print("   ", l)
	elif scene == "tutorial":
		# the starter-egg state: one fresh Lv1 hatchling, no lessons yet and no Codex; --lesson=attack|defend|potions|sling
		# (--egg=race: the hatchling's race, e.g. 12 for an earth one)
		GameState.party = [Beasts.create(int(_test.get("egg", "0")), 1)]
		GameState.fix_ring()
		GameState.ring_side = maxi(0, Ring.best_side(GameState.ring()))
		GameState.set_flag("has_codex", false)
		GameState.party[0].heal_full()
		GameState.gear["flute"] = ""
		GameState.set_flag("tutorial_done", false)
		var spot := _teacher_spot(String(_test.get("lesson", "attack")))
		# (Youngster Kit and the arena's coaches stop you as you come in, so their lessons begin by themselves)
		UI.auto = _test.get("auto", "0") == "1"
		await _do_goto(spot[0], spot[1])
		await _wait(1.5)
		var teacher := _lesson_trainer(String(_test.get("lesson", "attack")))
		var begun: bool = world.busy or in_battle
		if UI.auto:
			while world.busy or in_battle:
				await _wait(0.2)
			if not begun:
				await Story.talk(world, teacher)
			print("lesson result: won=", GameState.flag(teacher.get("flag", "")), " level=", GameState.party[0].level, " hp=", GameState.party[0].hp, "/", GameState.party[0].max_hp())
			for l in UI.auto_log:
				if l.begins_with("[menu]"):
					print("   ", l)
		else:
			if not begun:
				Story.talk(world, teacher)
			await _battle_keys()
			await _wait(wait)
			for i in int(_test.get("presses", "6")):
				await _wait(0.7)
				_press("ui_accept")
			await _wait(wait)
	elif scene == "battlecmd":
		# the command panel played with keys and a touch A (--stop=trainer|target|all|move: stop there for a screenshot)
		await _battlecmd_test()
		await _wait(wait)
	elif scene == "prompt-icons":
		# Kenney's input prompts: the title's keyboard strip with keys held, or (--touch) the pad's held d-pad arm
		await load("res://tools/debug/prompt_icons.gd").new().run(self)
	elif scene == "loading":
		# the loading screen between maps, held part-way (--progress=0.4, --shot=, --wait=)
		var shown: Control = load("res://scripts/ui/loading_screen.gd").new()
		shown.map_id = String(_test.get("map", "caccoon"))
		var layer := CanvasLayer.new()
		layer.layer = 30
		add_child(layer)
		layer.add_child(shown)
		shown.destination.text = WorldDB.map_name(shown.map_id)
		shown.set_progress(float(_test.get("progress", "0.4")))
		await get_tree().create_timer(wait).timeout
		if _test.has("shot"):
			_save_shot(String(_test["shot"]))
	elif scene == "top-bar":
		# the top bar's notices outside battle: pickups merging, gold, a place name, a long line (--shots=)
		await load("res://tools/debug/top_bar_notices.gd").new().run(self)
	elif scene == "battle-focus":
		await load("res://tools/debug/battle_focus.gd").new().run(self)
	elif scene == "battle-stage":
		await load("res://tools/debug/battle_stage.gd").new().run(self)
	elif scene == "battle-redirect":
		# actions aimed at a foe that has fallen are passed on to the next one, then the trainer (--shots=)
		await load("res://tools/debug/battle_redirect.gd").new().run(self)
	elif scene == "battle-poses":
		# the beasts' battle poses through the battle camera: a cast's cuts, Defend and a block, hits, a heal, a faint
		await load("res://tools/debug/battle_poses.gd").new().run(self)
	elif scene == "guest-battle":
		# Tam and Saffi as guest combatants, the Air Shield's gauge and warning, the 1 HP guard and a retry room's
		# refill (--shots= takes the debug battle's screenshots)
		await load("res://tools/debug/guest_battle.gd").new().run(self, _test)
	elif scene == "valkoog":
		# the air temple end to end: the wind puzzles to the keepers and to the dragon, the summit and its guardian, the
		# released wind, the conduit's rubbing (--valkoog_shots= takes the floors' screenshots)
		await load("res://tools/debug/valkoog.gd").new().run(self, _test)
	elif scene == "dungeon-stairs":
		# every multi-floor dungeon's stairs walked both ways (--stairs_shots= takes each room's stairs)
		await load("res://tools/debug/dungeon_stairs.gd").new().run(self, _test)
	elif scene == "church-after":
		# the Dustwell church and undercroft: Grubb's key, the beavers, Hoss's confession, the strongbox and the reunion
		# (--church_shots= takes the door, the nave, the cellar, the gallery, the trainers and the reunion)
		await load("res://tools/debug/church_after.gd").new().run(self, _test)
	elif scene == "scaraba-after":
		# after Valkoog: the road ambush, Grubb's report, the searched cistern, the gate wagon both ways (--after_shots=
		# takes the ambush, the wagon, the landing and the cistern)
		await load("res://tools/debug/after_valkoog.gd").new().run(self, _test)
	elif scene == "ringedit":
		# arranging your beasts: the ring editor's rules, then tapping its cells (--shot: with a beast picked up)
		await _ringedit_test()
		await _wait(wait)
	elif scene == "lessons":
		# every guided battle played by a button masher: one thing to pick on every bar and in every menu, your beasts
		# never down, and every lesson won
		await _lessons_test()
	elif scene == "newbeasts":
		# the new beasts side by side: a column per line, its stages down it (--lines=dino,owl,..., --stages=1,3,
		# --anim=idle|walk|lie|attack (--at: a screenshot that long into the first attack), --ghost=1, --view=three|
		# side|front, --yaw, --zoom, --centre (raise the view's centre); --merge=dino_3+owl_3,... (--seeds=1,2,3): a
		# row per pair, with their merges)
		await _newbeasts_test()
		await _wait(wait)
	elif scene == "capture":
		UI.auto = true
		GameState.songs = []
		GameState.gear["flute"] = ""
		GameState.set_flag("reed_flute", false)
		GameState.party = [Beasts.create(0, 2)]
		await _do_goto("tidewater", "west")
		await _wait(0.5)
		var arena := _bld("arena")
		print("arena without a flute -> allowed: ", await Story.can_enter(world, arena))
		UI.auto_flute = [{"acc": 0.0, "mistakes": 3, "failed": "misses"}]
		UI.auto_answers = [1]
		print("uncle: fail Weaken and give up -> done: ", await Story.uncle_lessons(), "  flute ", GameState.has_flute(), "  songs ", GameState.songs)
		print("uncle again, pass -> done: ", await Story.uncle_lessons(), "  songs ", GameState.songs)
		print("arena with a flute -> allowed: ", await Story.can_enter(world, arena))
		# beasts only come from eggs: no song is left that wins one over, and old saves drop theirs
		print("Capture I learnable: ", GameState.learn_song("capture1"), "  Requiem learnable: ", GameState.learn_song("requiem"), "  songs ", GameState.songs)
		print("egg chance, no gear: %.2f" % GameState.egg_chance())
		GameState.gear["head"] = "explorer_hat"
		GameState.gear["flute"] = "jade_flute"
		print("egg chance, Explorer Hat and Jade Flute: %.2f" % GameState.egg_chance())
	elif scene == "building-fade":
		await load("res://tools/debug/building_fade.gd").new().run(self, _test)
	elif scene == "kelpwick-tower":
		await load("res://tools/debug/kelpwick_tower.gd").new().run(self, _test)
	elif scene == "exteriors":
		await load("res://tools/debug/exteriors.gd").new().run(self, _test)
	elif scene == "coastal-path":
		await load("res://tools/debug/coastal_path.gd").new().run(self, _test)
	elif scene == "teacher-gates":
		await load("res://tools/debug/teacher_gates.gd").new().run(self, _test)
	elif scene == "wild-grace":
		await load("res://tools/debug/wild_grace.gd").new().run(self, _test)
	elif scene == "beast-turn":
		await load("res://tools/debug/beast_turn.gd").new().run(self, _test)
	elif scene == "wilds":
		autoplay = true
		UI.auto = true
		await _do_goto("route1", "west")
		await _wait(2.0)
		print("wild beasts on route1: ", world.wilds.size(), " target ", world._wild_target, " ", world.wilds.map(func(w): return "%s x%d L%d %s" % [w["beasts"][0].nickname, w["beasts"].size(), w["beasts"][0].level, w["pos"]]))
		# 1. creep up behind one and walk into it
		var w0: Dictionary = world.wilds[0]
		w0["state"] = "stunned"
		w0["t"] = 99.0
		# (beasts face any of the eight ways; you only bump into one head on)
		w0["facing"] = Vector2i(1, 0)
		world._face_wild(w0, true)
		var behind: Vector2i = w0["pos"] - w0["facing"]
		world.player_pos = behind
		world.player.position = world.tile_pos(behind)
		world._step(w0["facing"], false)
		await _wait(1.0)
		while in_battle:
			await _wait(0.3)
		await _wait(1.2)
		print("after the sneak attack: ", world.wilds.size(), " wild beasts left, the one you beat is gone: ", not world.wilds.has(w0))
		# 2. a strong beast spots you and comes running
		for b in GameState.party:
			b.level = 1
		GameState.heal_party()
		var w1: Dictionary = world.wilds[0]
		w1["state"] = "wander"
		var front: Vector2i = w1["pos"] + w1["facing"] * 3
		if world._wild_free(front, w1):
			world.player_pos = front
			world.player.position = world.tile_pos(front)
			world.facing = w1["facing"]
			for i in 40:
				await _wait(0.1)
				if in_battle or String(w1["state"]) != "wander":
					break
			print("strong beast state after seeing you: ", w1["state"], " mark '", w1["mark"].text, "' visible ", w1["mark"].visible)
			for i in 60:
				await _wait(0.1)
				if in_battle:
					break
			while in_battle:
				await _wait(0.3)
		else:
			print("(no room in front of beast 2)")
		# 3. a weak beast flees (back on the route first: the last fight may have sent you to a Beast Center)
		GameState.heal_party()
		await _do_goto("route1", "west")
		await _wait(2.0)
		for b in GameState.party:
			b.level = 30
		var w2: Dictionary = world.wilds[0] if not world.wilds.is_empty() else {}
		if not w2.is_empty():
			w2["state"] = "wander"
			var fr: Vector2i = w2["pos"] + w2["facing"] * 2
			if world._wild_free(fr, w2):
				world.player_pos = fr
				world.player.position = world.tile_pos(fr)
				for i in 15:
					await _wait(0.1)
				print("weak beast state: ", w2["state"], " mark '", w2["mark"].text, "' colour ", w2["mark"].modulate.to_html(false), " moved to ", w2["pos"])
	elif scene == "marks":
		await _do_goto("route1", "west")
		await _wait(2.0)
		var near: Array = world.wilds.duplicate()
		near.sort_custom(func(a, b): return Vector2(a["pos"] - world.player_pos).length() < Vector2(b["pos"] - world.player_pos).length())
		var labels := [["!", world.MARK_SPOTTED], ["!", world.MARK_SCARED], ["?", world.MARK_LOST]]
		for i in mini(3, near.size()):
			near[i]["state"] = "stunned"
			near[i]["t"] = 99.0
			world._set_mark(near[i], labels[i][0], labels[i][1])
		var p0: Vector2i = near[0]["pos"] + Vector2i(0, 2)
		if world._wild_free(p0, {}):
			world.player_pos = p0
			world.player.position = world.tile_pos(p0)
		await _wait(wait)
	elif scene == "interiors":
		await load("res://tools/debug/interiors.gd").new().run(self, _test)
	elif scene == "shelf-doors":
		await load("res://tools/debug/shelf_doors.gd").new().run(self, _test)
	elif scene == "shop-paths":
		load("res://tools/debug/shop_paths.gd").new().run(self, _test)
	elif scene == "counter-phones":
		await load("res://tools/debug/counter_phones.gd").new().run(self, _test)
	elif scene == "maps":
		# every town and route, and every floor of every building, built in turn (a missing model or texture prints
		# an error, which tools/run_tests.sh counts as a failure)
		UI.auto = true
		Engine.time_scale = 8.0
		var built := 0
		var porches := 0
		for id in WorldDB.TOWNS.keys() + WorldDB.ROUTES.keys():
			await _load_world(id, "start")
			world.frozen = true
			await get_tree().process_frame
			built += 1
			porches += _porches_out(world)
			for b in world.map.get("buildings", []):
				for f in range(1, MapLoader.room_set(b).size() + 1):
					await _load_world(MapLoader.floor_id(b["interior"], f), "entry")
					world.frozen = true
					await get_tree().process_frame
					built += 1
		Engine.time_scale = 1.0
		print("MAP TOUR DONE: %d maps built, %d porch(es) or front steps over the street" % [built, porches])
	elif scene == "perf":
		# what the GPU has to draw on a few typical maps (run with --rendering-method mobile to match phones)
		UI.auto = true
		for spot in String(_test.get("maps", "tidewater:20,13|route1:west|cogsworth:20,13|caccoon#0:entry")).split("|"):
			var id := spot.get_slice(":", 0)
			var sp = spot.get_slice(":", 1)
			if "," in String(sp):
				sp = Vector2i(int(String(sp).get_slice(",", 0)), int(String(sp).get_slice(",", 1)))
			await _go(id, sp)
			await _wait(2.0)
			var frames := 0
			var t0 := Time.get_ticks_usec()
			while frames < 60:
				await get_tree().process_frame
				frames += 1
			var ms := (Time.get_ticks_usec() - t0) / 1000.0 / frames
			var rs := RenderingServer
			print("[perf] %-12s objects %5d  draw calls %5d  primitives %8d  (%.1f ms/frame here)" % [id,
				rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
				rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), ms])
			if _test.get("detail", "0") == "1":
				_perf_breakdown(world)
	elif scene == "tapzone":
		# taps on or near the on-screen controls never walk you anywhere; taps on open ground do
		Prefs.touch_controls = "on"
		UI.controls.refresh()
		await _do_goto("caccoon", "start")
		await _wait(1.5)
		var oc = UI.controls
		var vp := get_viewport().get_visible_rect().size
		var spots := [["d-pad middle", oc._buttons["up"].position + Vector2(44, 132)],
			["d-pad corner", oc._buttons["up"].position + Vector2(-40, 30)],
			["just past the right arrow", oc._buttons["right"].position + Vector2(88 + 55, 44)],
			["between A and B", (oc._buttons["a"].position + oc._buttons["b"].position) / 2.0 + Vector2(52, 52)],
			["open ground", vp / 2.0 + Vector2(150, -90)]]
		for spot in spots:
			var from: Vector2i = world.player_pos
			var ev := InputEventScreenTouch.new()
			ev.pressed = true
			ev.position = spot[1]
			Input.parse_input_event(ev)
			var up := InputEventScreenTouch.new()
			up.position = spot[1]
			Input.parse_input_event(up)
			await _wait(1.4)
			print("tap %s at %s: covered %s, walked %s" % [spot[0], spot[1], oc.covers(spot[1]), world.player_pos != from])
	elif scene == "tap":
		await _do_goto("caccoon", "start")
		await _wait(1.5)
		var from: Vector2i = world.player_pos
		var dest: Vector2i = from + Vector2i(4, -2)
		world.tap_at(world.cam.unproject_position(world.tile_pos(dest)))
		await _wait(2.5)
		print("tap walk: ", from, " -> ", world.player_pos, " (wanted ", dest, ")")
		var back: Vector2i = from
		var sp: Vector2 = world.cam.unproject_position(world.tile_pos(back))
		world.tap_at(sp)
		world.tap_at(sp)
		await _wait(0.4)
		print("double tap runs: ", world.move_speed > 6.0, " speed ", snappedf(world.move_speed, 0.1))
		await _wait(2.0)
		var elder := _npc("elder")
		UI.auto = true
		world.tap_at(world.cam.unproject_position(world.tile_pos(elder["pos"])))
		for i in 40:
			await _wait(0.1)
			if UI.auto_log.size() > 0:
				break
		print("tapped the elder from afar -> walked next to him and talked: ", UI.auto_log.slice(0, 1), " at ", world.player_pos, " elder ", elder["pos"])
		UI.auto = false
		await _wait(0.5)
		var cb := _bld("center")
		var sp2: Vector2 = world.cam.unproject_position(world.tile_pos(Vector2i(int(cb["x"]) + 1, int(cb["y"]) + 1)) + Vector3(0, 1.0, 0))
		var tt: Vector2i = world._tile_under(sp2)
		print("building tap tile ", tt, " building ", world._building_at(tt).get("shop", "-"), " door ", cb["door"], " busy ", world.busy, " ui ", UI.busy(), " player ", world.player_pos)
		world.tap_at(sp2)
		await _wait(0.2)
		print("path ", world._path, " goal ", world._path_goal)
		for i in 60:
			await _wait(0.1)
			if world.map_id != "caccoon":
				break
		await _wait(1.0)
		print("tapped the Beast Center building -> now in ", world.map_id)
	elif scene == "weapon-walk":
		await load("res://tools/debug/weapon_walk.gd").new().run(self, _test)
	elif scene == "codex":
		# the Codex talking in the world (--mood=happy|worried|...: every bubble in that mood; --topic=id: that topic's
		# own moods), or --book=1: the Start book's Codex page
		await _do_goto("route1", "west")
		await _wait(1.5)
		if _test.get("book", "") == "1":
			Menus.pause_menu(world, "codex")
		elif _test.get("receive", "") == "1":
			# --receive=1: Mae hands it over, and it swirls up into the middle to say hello
			GameState.set_flag("has_codex", false)
			preload("res://scripts/ui/codex.gd").receive()
		else:
			var lines: Array = preload("res://scripts/data/codex_db.gd").TOPICS[String(_test.get("topic", "team"))]["lines"]
			if _test.has("mood"):
				lines = lines.map(func(l): return "[%s] %s" % [_test["mood"], preload("res://scripts/data/codex_db.gd").parse(String(l))[1]])
			preload("res://scripts/ui/codex.gd").say(lines)
		await _wait(wait)
	elif scene == "mechanic-lessons":
		await load("res://tools/debug/mechanic_lessons.gd").new().run(self, _test)
	elif scene == "lake-fill":
		await load("res://tools/debug/lake_fill.gd").new().run(self, _test)
	elif scene == "puzzles":
		UI.auto = true
		# route1: the washed-out footbridge, mended with the logs Youngster Kit hands over after his lesson
		await _go("route1", "west")
		await _wait(1.0)
		var bridge_at := Vector2i(-1, -1)
		for t in world.map["obstacles"]:
			if world.map["obstacles"][t]["kind"] == "broken_bridge" and bridge_at.x < 0:
				bridge_at = t
		var bridge_grp: Dictionary = world.map["obstacles"][bridge_at]
		await Story.field_move(world, bridge_grp)
		print("logs lying along the path: ", world.items.values().filter(func(it): return it["item"] == "bridge_log").size(),
			"  logs Kit would give: ", Story.logs_missing())
		# (an older save: two logs found along the path before Kit kept them)
		GameState.add_item("bridge_log", 2)
		UI.auto_answers = [0]
		await Story.field_move(world, bridge_grp)
		print("two logs placed: ", GameState.flags.get(bridge_grp["flag"] + "_logs", 0), "  fixed: ", GameState.flag(bridge_grp["flag"]),
			"  Kit makes up the rest: ", Story.logs_missing())
		Story._give({"bridge_log": 5})
		UI.auto_answers = [0]
		await Story.field_move(world, bridge_grp)
		print("bridge with five logs fixed: ", GameState.flag(bridge_grp["flag"]), "  tile now walkable: ", world._walkable(bridge_at),
			"  logs left over: ", GameState.item_count("bridge_log"))
		if _test.has("shot"):
			world.player_pos = bridge_at + Vector2i(-2, 0)
			world.player.position = world.tile_pos(world.player_pos)
			await _wait(1.0)
			_save_shot(String(_test["shot"]).replace(".png", "_bridge.png"))
		# route3: the cliff needs a beast with wings
		await _go("route3", "south")
		await _wait(1.0)
		var cliff: Dictionary = world.map["obstacles"][Vector2i(15, 21)]
		await Story.field_move(world, cliff)
		print("cliff without wings: ", GameState.flag(cliff["flag"]))
		# a Hootlet: the owls are flyers
		GameState.party.append(Beasts.create(30, 12))
		UI.auto_answers = [0]
		await Story.field_move(world, cliff)
		print("cliff with a Hootlet: ", GameState.flag(cliff["flag"]), "  rope walkable: ", world._walkable(Vector2i(15, 20)))
		# route8: slide the ice
		await _go("route8", "east")
		await _wait(1.0)
		await _solve_pushes([[Vector2i(37, 10), Vector2i(-1, 0)], [Vector2i(37, 11), Vector2i(0, 1)], [Vector2i(36, 11), Vector2i(-1, 0)], [Vector2i(36, 10), Vector2i(0, -1)]], Vector2i(40, 9))
		await _walk_test([world.map["anchors"]["puzzle_exit"]])
		print("frozen pond solved: ", GameState.flag("puzzle_route8"), "  player at ", world.player_pos)
		await _go("route8", "east")
		await _wait(1.0)
		print("route8 reloaded: blocks kept where you left them: ", world.pushables.keys())
		# route6: the checkpoint
		await _go("route6", "west")
		await _wait(1.0)
		await Story.talk(world, _npc("inspector"))
		print("checkpoint without a pass: open ", GameState.flag("mine_pass_ok"))
		GameState.add_item("miner_pass")
		await Story.talk(world, _npc("inspector"))
		print("checkpoint with the pass: open ", GameState.flag("mine_pass_ok"), "  inspector still there: ", not _npc("inspector").is_empty())
		# route9 / route10: the battle blockers
		autoplay = true
		for b in GameState.party:
			b.level = 80
			b.heal_full()
		await _go("route9", "north")
		await _wait(1.0)
		await Story.talk(world, _npc("warden"))
		print("warden beaten: ", GameState.flag("warden_beaten"))
		for b in GameState.party:
			b.heal_full()
		await _go("route10", "west")
		await _wait(1.0)
		await Story.talk(world, _npc("sentinel"))
		print("sentinel beaten: ", GameState.flag("sentinel_beaten"))
	elif scene == "heal":
		await _go("caccoon#0", "entry")
		await _wait(1.0)
		# in the healing machine's bay, to one side so it's in view
		var at := Vector2i(2, 2)
		if world.machines.has("healer"):
			var hp: Vector3 = world.machines["healer"]["node"].position
			at = Vector2i(int(hp.x) + 1, int(hp.z) + 1)
		world.player_pos = at
		world.player.position = world.tile_pos(at)
		world.facing = Vector2i(0, -1)
		load("res://scripts/gfx/voxel_person.gd").face(world.player, Vector2i(0, -1))
		if _test.get("what", "heal") == "hatch":
			world.play_hatch_fx()
		else:
			world.play_heal_fx(3)
		await _wait(wait)
	elif scene == "slots":
		await _do_goto("tidewater", "center")
		await _wait(1.5)
		GameState.play_time = 5025.0
		await save_now()
		GameState.copy_slot(GameState.current_slot, 3)
		await _load_world("caccoon", "start", true)
		slot_manager()
		await _wait(wait)
	elif scene == "spiral":
		await _do_goto("route1", "west")
		await _wait(1.5)
		var kind: String = _test.get("kind", "sneak")
		var primary: Color = SPIRAL_COLORS[kind]
		var secondary := Color.TRANSPARENT
		if _test.has("record"):
			await load("res://tools/debug/spiral_preview.gd").new().run(self, _test, primary, secondary)
		elif _test.has("progress") or _test.has("reveal"):
			await UI.spiral_in(primary, 0.01, secondary)
			UI.spiral_rect.material.set_shader_parameter("progress", float(_test.get("progress", "1")))
			UI.spiral_rect.material.set_shader_parameter("reveal", float(_test.get("reveal", "0")))
		else:
			UI.spiral_in(primary, 1.0, secondary)
		await _wait(wait)
	elif scene == "saveui":
		await _saveui_test()
		await _wait(wait)
	elif scene == "saves":
		for i in GameState.SLOT_COUNT:
			GameState.delete_slot(i)
		await _do_goto("tidewater", "center")
		await _wait(1.5)
		print("first save ok: ", await save_now(), " slot ", GameState.current_slot)
		GameState.play_time = 3725.0
		print("second save same slot: ", await save_now(), " slot ", GameState.current_slot, " info ", GameState.slot_info(GameState.current_slot))
		print("copy 0->4: ", GameState.copy_slot(0, 4), "  slot 5 exists ", GameState.slot_exists(4), " shot ", FileAccess.file_exists(GameState.slot_shot_path(4)))
		GameState.delete_slot(4)
		print("after delete slot 5 exists: ", GameState.slot_exists(4), "  latest ", GameState.latest_slot())
		GameState.new_game("Second")
		print("new game slot ", GameState.current_slot, " -> saves into ", GameState.first_free_slot())
		print("load slot 1: ", GameState.load_game(0), " name ", GameState.player_name, " time ", GameState.time_text())
		if _test.has("card"):
			UI.show_save_card(0)
			await _wait(wait)
	elif scene == "hero":
		await _hero_gallery()
		await _wait(wait)
	elif scene == "fishing":
		# Gil's fishing: --lesson=1 (default) his lesson off the shack's deck, 0 an ordinary cast at a ripple; A is pressed
		# --taps times a second once the float dips (--taps=0: never strike); --snap=secs saves a screenshot mid-cast;
		# --cast=x,y casts into that tile instead, from --at=x,y (on the deck: 4,37 and --cast=3,37 fishes side-on)
		autoplay = true
		# (Bellerive's first-visit welcome would stay up under the fishing)
		GameState.set_flag("seen_tidewater")
		var at: PackedStringArray = String(_test.get("at", "6,37")).split(",")
		await _do_goto("tidewater", Vector2i(int(at[0]), int(at[1])), Vector2i(0, 1))
		await _wait(1.5)
		# (after arriving, so the arrival doesn't start Gil's lesson by itself)
		GameState.set_flag("fisher_met")
		GameState.set_flag("got_rod")
		GameState.add_item("fishing_rod")
		var lesson: bool = _test.get("lesson", "1") == "1"
		if not lesson:
			GameState.set_flag("fish_lesson")
		if _test.has("bait"):
			GameState.add_item(String(_test["bait"]), 2)
			GameState.bait = String(_test["bait"])
		if _test.has("snap"):
			var snap_to := String(_test.get("shot", "C:/tmp/fish.png"))
			get_tree().create_timer(float(_test["snap"])).timeout.connect(func():
				_save_shot("%s_mid.%s" % [snap_to.get_basename(), snap_to.get_extension()]))
		var rate := float(_test.get("taps", "7"))
		var tapping := [true]
		if rate > 0.0:
			var tap_loop := func():
				while tapping[0]:
					# (A also moves the talk along; while the line just waits for a bite it does nothing). Reeling, it taps
					# like a player: only while the line's below the middle of the zone, at most `rate` times a second
					var g = UI.stack.back() if not UI.stack.is_empty() else null
					if g != null and g.get("phase") == "reel":
						var z: Vector2 = g._zone()
						if float(g.tension) < (z.x + z.y) / 2.0:
							await _press("ui_accept")
							await _wait(1.0 / rate)
						else:
							await _wait(0.03)
						continue
					if g != null:
						await _press("ui_accept")
					await _wait(1.0 / rate)
			tap_loop.call()
		world.busy = true
		if lesson:
			await Story.fish_lesson(world)
			print("fishing lesson done: ", GameState.flag("fish_lesson"))
		else:
			# --cast=x,y: the water tile to cast into (by default the ripple just south of the deck)
			var c: PackedStringArray = String(_test.get("cast", "6,38")).split(",")
			var into := Vector2i(int(c[0]), int(c[1]))
			print("fishing result: ", await Fishing.cast(world, into), "  bait left ", GameState.item_count(String(_test.get("bait", "worm_bait"))))
			print("in a rippling patch: ", world.map.get("fish_areas", {}).has(into))
		tapping[0] = false
		world.busy = false
		print("party: ", GameState.party.map(func(x): return "%s L%d" % [x.nickname, x.level]), "  caught ", GameState.caught.size())
		await _wait(wait)
	elif scene == "maker":
		# the character creator (its bedroom set); --picks=body:1,shirt:3,hat:2,tab:1,row:eyes,dye:top:#3a6ab8,open:hat
		# as if chosen (tab: the one open, 0 Self, 1 Hair, 2 Face, 3 Torso, 4 Legs; row: the one highlighted: tab, start or a
		# row's id; dye: a look key's colour; open: a row's grid of colours, left open), then --verify=1 checks the
		# tabs: what each shows, the keys and taps between them, the grid of colours
		var m: Control = load("res://scripts/ui/hero_maker.gd").new()
		UI.push(m)
		await _wait(2.5)
		for kv in String(_test.get("picks", "")).split(",", false):
			match kv.get_slice(":", 0):
				"row":
					m._go(kv.get_slice(":", 1), false)
				"tab":
					m._open_tab(int(kv.get_slice(":", 1)), false)
				"body":
					m._choose_body(int(kv.get_slice(":", 1)))
				"gender":
					m._choose_gender(int(kv.get_slice(":", 1)))
				"dye":
					m._set_dye(kv.get_slice(":", 1), kv.get_slice(":", 2))
				"open":
					m._open_colors(kv.get_slice(":", 1))
				_:
					m._choose(kv.get_slice(":", 0), int(kv.get_slice(":", 1)))
			await get_tree().process_frame
		if _test.get("verify", "0") == "1":
			await _maker_test(m)
		await _wait(wait)
	elif scene == "pause":
		await _do_goto("tidewater", "center")
		await _wait(1.5)
		UI.push(UI.PauseOverlay.new())
		await _wait(wait)
	elif scene == "title":
		if _test.get("fixture", "0") == "1":
			GameState.save_game(0)
		_title()
		if _test.get("verify", "0") == "1":
			await load("res://tools/debug/title_startup.gd").new().run(self)
		# --hold=1: pause the ascent for manual skip checks in a real window.
		if _test.get("hold", "0") == "1" and is_instance_valid(_title_intro):
			_title_intro.freeze(float(_test.get("at", "1.8")))
		# --keys: pressed once the menu is up (with a save, d,a opens Load Game; without, a opens the character creator)
		while UI.stack.is_empty():
			await get_tree().process_frame
		await _wait(0.2)
		# --idle=<s>: sit at the menu first, as a player would, while the title loads scripts in the background
		await _wait(float(_test.get("idle", "0")))
		await _test_keys()
		# --burst=build/shots/x/f: a numbered shot every --burst_every seconds (0.25) through the wait, to watch the
		# swirl into the creator or a loaded journey
		if _test.has("burst"):
			var every := float(_test.get("burst_every", "0.25"))
			var n := 0
			var until := Time.get_ticks_msec() + int(wait * 1000.0)
			while Time.get_ticks_msec() < until:
				await RenderingServer.frame_post_draw
				_save_shot("%s_%03d.png" % [String(_test["burst"]), n])
				n += 1
				await get_tree().create_timer(every).timeout
		else:
			await get_tree().create_timer(wait).timeout
	elif scene == "view":
		await _do_goto("caccoon", "start")
		await get_tree().create_timer(1.0).timeout
		# a Pyrosaur and a Tempestrix, final forms at their level limit
		var c := Beasts.merge(Beasts.create(0, 40), Beasts.create(30, 40), true)
		UI.show_beast(c, "A new beast is born!")
		await get_tree().create_timer(wait).timeout
	if _test.has("shot"):
		_save_shot(String(_test["shot"]))
	if _test.get("quit", "1") == "1":
		get_tree().quit()


## Save browser regression / preview: real snapshots and fresh saves, including replacement, navigation and paging.
## --scene=saveui --touch --slot=9 --shot=... shows the last page. --slot=8 shows a save without a legacy thumbnail.
func _saveui_test() -> void:
	var bad := 0
	Prefs.touch_controls = "auto"
	UI.controls.set_title_mode(true)
	UI.allow_pause = false
	UI.auto = true
	for i in GameState.SLOT_COUNT:
		GameState.delete_slot(i)
	await _go("caccoon", "start")
	await _wait(0.5)
	bad += _saveui_check(await save_now(), "first save succeeds")
	var original: Texture2D = GameState.slot_texture(0)
	await _go("tidewater", "center")
	await _wait(0.5)
	GameState.play_time = 3725.0
	bad += _saveui_check(await save_now(), "replacement save succeeds")
	if DisplayServer.get_name() != "headless":
		var latest := GameState.slot_texture(0)
		bad += _saveui_check(latest != null and original != null, "saves persist game screenshots")
		if latest != null and original != null:
			bad += _saveui_check(latest.get_image().get_data() != original.get_image().get_data(), "replacement updates the screenshot")
			var expected := snapshot()
			bad += _saveui_check(latest.get_image().get_data() == expected.get_data(), "thumbnail matches the latest save's world")
	bad += _saveui_check(GameState.copy_slot(0, 9), "copy succeeds")
	if DisplayServer.get_name() != "headless":
		bad += _saveui_check(FileAccess.get_file_as_bytes(GameState.slot_shot_path(0)) == FileAccess.get_file_as_bytes(GameState.slot_shot_path(9)), "copy preserves screenshot")
	GameState.delete_slot(9)
	bad += _saveui_check(not FileAccess.file_exists(GameState.slot_shot_path(9)), "delete removes screenshot")
	UI.auto = false
	_show_slot_preview(9)
	bad += _saveui_check(_slot_preview.find_child("Snapshot", true, false).texture == null, "empty slot clears the previous screenshot")
	_hide_slot_preview()
	UI.auto = true
	GameState.current_slot = 1
	await _go("caccoon", "start")
	await _wait(0.5)
	bad += _saveui_check(await save_now(), "second journey saves separately")
	for i in range(2, GameState.SLOT_COUNT):
		GameState.copy_slot(1, i)
	# all ten full: a new journey's first save picks no slot. Dad asks once (Yes/No), then writes over the save made
	# longest ago; saying no saves nothing
	var oldest := GameState.oldest_slot()
	GameState.current_slot = -1
	UI.auto_log.clear()
	UI.auto_answers = [1]
	bad += _saveui_check(not await save_now() and GameState.current_slot == -1, "full slots: saying no saves nothing")
	UI.auto_answers = [0]
	bad += _saveui_check(await save_now() and GameState.current_slot == oldest, "full slots: yes writes over the oldest save (slot %d)" % oldest)
	bad += _saveui_check(UI.auto_log.filter(func(l): return String(l).begins_with("[menu] ") and not String(l).begins_with("[menu]  ")).is_empty(),
		"full slots: no slot list to pick from: %s" % str(UI.auto_log))
	GameState.current_slot = 1
	# A pre-thumbnail save must show an honest placeholder, never another slot's image.
	if FileAccess.file_exists(GameState.slot_shot_path(8)):
		DirAccess.remove_absolute(GameState.slot_shot_path(8))
	UI.auto = false
	slot_manager()
	await _wait(0.3)
	var menu = UI.stack.back()
	menu.buttons[0].grab_focus()
	await _wait(0.2)
	bad += _saveui_check(_slot_preview != null, "Load Game opens a screenshot preview")
	_press("ui_down")
	await _wait(0.3)
	bad += _saveui_check(menu._focus == 1, "keyboard changes the selected save")
	if DisplayServer.get_name() != "headless":
		var shown: Texture2D = _slot_preview.find_child("Snapshot", true, false).texture
		bad += _saveui_check(shown != null and shown.get_image().get_data() == GameState.slot_texture(1).get_image().get_data(), "focus displays that slot's screenshot")
	menu._pick(1)
	await _wait(0.2)
	bad += _saveui_check(_slot_preview != null, "load/copy/delete actions keep the selected preview")
	bad += _saveui_check(UI.stack.back()._select_hit != null and UI.stack.back()._cancel_hit != null, "slot menus hang A: Select and B: Cancel")
	UI.stack.back()._cancel()
	await _wait(0.3)
	menu = UI.stack.back()
	menu.buttons[9].grab_focus()
	await _wait(0.3)
	var viewport_rect := get_viewport().get_visible_rect()
	# The headless display reports a dummy 64x64 window. Verify actual layout in the windowed runs.
	if DisplayServer.get_name() != "headless":
		bad += _saveui_check(viewport_rect.encloses(menu._outer.get_global_rect()), "whole menu fits inside the screen")
		bad += _saveui_check(menu._scroll.get_global_rect().end.x <= _slot_preview.get_global_rect().position.x
			and menu._panel.get_global_rect().encloses(_slot_preview.get_global_rect()), "list and snapshot share one book, side by side")
	bad += _saveui_check(menu._scroll.get_global_rect().grow(1.0).encloses(menu.buttons[9].get_global_rect()), "all ten slots remain reachable with full-sized rows")
	bad += _saveui_check(menu.buttons[9].size.y >= UIKit.row_h(), "rows honor the shared button minimum")
	bad += _saveui_check(menu._rail._down.size.y >= UIKit.row_h() and menu._rail._up.size.y >= UIKit.row_h(), "scroll buttons honor the same minimum")
	var standard_button := Button.new()
	standard_button.text = "OK"
	UI.hud.add_child(standard_button)
	bad += _saveui_check(standard_button.get_combined_minimum_size().y + 0.1 >= UIKit.row_h(), "ordinary themed buttons honor the same minimum")
	standard_button.queue_free()
	bad += _saveui_check(not UI.is_touch() and (not Prefs.touch_enabled() or UIKit.row_h() >= UIKit.MIN_TOUCH_HEIGHT), "hidden title controls preserve touch sizing")
	menu.buttons[8].grab_focus()
	await _wait(0.2)
	bad += _saveui_check(_slot_preview.find_child("Snapshot", true, false).texture == null
		and _slot_preview.find_child("MissingSnapshot", true, false) != null, "legacy save has a missing-screenshot placeholder")
	var previous_scroll: int = menu._scroll.scroll_vertical
	menu._rail.step(-1)
	await _wait(0.3)
	bad += _saveui_check(menu._scroll.scroll_vertical < previous_scroll if previous_scroll > 0 else not menu._rail.active, "the up arrow scrolls back when the list overflows")
	var selected = menu.buttons[clampi(int(_test.get("slot", "0")), 0, 9)]
	selected.grab_focus()
	menu._scroll.ensure_control_visible(selected)
	await _wait(0.3)
	print("SAVE UI TEST DONE: %d problem(s)" % bad)


func _saveui_check(ok: bool, label: String) -> int:
	print("ok " if ok else "FAIL ", label)
	return 0 if ok else 1


## Houses on this map whose porch (its deck, its roof) or front steps stand out past the front of the plot, over the
## path or road in front: there should be none, such a house being set back on its plot (house_models.gd plan()).
## Prints each.
func _porches_out(w) -> int:
	var n := 0
	for b in w.map.get("buildings", []):
		var hp: Dictionary = b.get("house_plan", {})
		if not hp.has("steps"):
			continue
		var reach := (hp["steps"]["rect"] as Rect2).end.y
		if hp.has("porch"):
			reach = maxf(reach, (hp["porch"]["rect"] as Rect2).end.y)
		var pr := HouseModels.porch_roof(String(hp["key"]))
		if not pr.is_empty() and hp.get("porch_roof", true):
			reach = maxf(reach, float(hp["offset"].z) + float(pr["front"]) * float(hp["scale"].z))
		if reach > float(b["d"]) / 2.0 + 0.01:
			print("FAIL %s over the street: %s, the %s at %d,%d (%s) reaches %.2f past its plot" % ["porch" if hp.has("porch") else "front steps",
				w.map_id, b["shop"], b["x"], b["y"], hp["key"], reach - float(b["d"]) / 2.0])
			n += 1
	return n


## Saves what's on screen to `path`, small: just the part --crop names (x0,y0,x1,y1: fractions of the screen, or
## pixels if any is over 1), shrunk to --shot_w pixels wide at most (default 960; 0 keeps every pixel). Prints where
## it went and its size.
func _save_shot(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	if _test.has("crop"):
		var c: Array = Array(String(_test["crop"]).split(",")).map(func(x): return float(x))
		if c.size() == 4:
			var px: bool = c.any(func(x): return x > 1.0)
			var sz := Vector2(img.get_width(), img.get_height())
			var a := Vector2(c[0], c[1]) if px else Vector2(c[0], c[1]) * sz
			var b := Vector2(c[2], c[3]) if px else Vector2(c[2], c[3]) * sz
			var r := Rect2i(Vector2i(a), Vector2i(b - a)).intersection(Rect2i(Vector2i.ZERO, Vector2i(sz)))
			if r.size.x > 0 and r.size.y > 0:
				img = img.get_region(r)
	var max_w := int(_test.get("shot_w", "960"))
	if max_w > 0 and img.get_width() > max_w:
		img.resize(max_w, maxi(1, roundi(img.get_height() * float(max_w) / img.get_width())), Image.INTERPOLATE_BILINEAR)
	# (a .jpg path saves a small JPEG, as for the README's screenshots)
	if path.get_extension().to_lower() in ["jpg", "jpeg"]:
		img.save_jpg(path, 0.85)
	else:
		img.save_png(path)
	print("screenshot saved: %s (%dx%d)" % [path, img.get_width(), img.get_height()])


# ---------------------------------------------------------------- automated flow test
## Isolated prologue playback / screenshots: --scene=intro --at=25 --hold=1 --shot=...
## --verify=1 exercises real skip inputs and the New Game handoff; --hold=0 watches the whole film.
func _opening_test() -> void:
	if _test.get("verify", "0") == "1":
		var bad := 0
		for device in ["keyboard", "controller", "start", "pointer"]:
			var film = _opening(4.0, true)
			await get_tree().process_frame
			if device == "pointer":
				bad += await _opening_ui_check(film)
				var before_click: int = film._beat
				await _opening_click(film.dialogue.text_label)
				if film._beat != before_click + 1:
					bad += 1
					print("FAIL cinematic dialog tap did not continue")
				film.skip()
			else:
				var event: InputEvent
				if device == "keyboard":
					var key := InputEventKey.new()
					key.physical_keycode = KEY_ESCAPE
					key.pressed = true
					event = key
				else:
					var pad := InputEventJoypadButton.new()
					pad.button_index = JOY_BUTTON_START if device == "start" else JOY_BUTTON_B
					pad.pressed = true
					event = pad
				if device != "start":
					# a tap of B (or Esc) turns the page like A; it never skips
					var before_tap: int = film._beat
					Input.parse_input_event(event)
					await get_tree().process_frame
					event.set("pressed", false)
					Input.parse_input_event(event)
					await get_tree().process_frame
					await get_tree().process_frame
					if film.skipped or film._beat != before_tap + 1:
						bad += 1
						print("FAIL a tap of B should turn the page: ", device)
					event.set("pressed", true)
				# held, it skips the film, the top-centre HUD saying to keep holding while the bar under it fills
				Input.parse_input_event(event)
				await _wait(film.SKIP_HOLD * 0.6)
				if film.skipped or not film.skip_track.visible or not "holding" in UI.top_bar.current_text():
					bad += 1
					print("FAIL intro hold to skip: ", device, " skipped=", film.skipped, " hud=", UI.top_bar.current_text())
				await _wait(film.SKIP_HOLD * 0.4 + 0.3)
				event.set("pressed", false)
				Input.parse_input_event(event)
			if not film.skipped or film.running:
				bad += 1
				print("FAIL intro skip ", device)
			if GameState.has_flute() or not GameState.party.is_empty() or GameState.flag("missing_trainers") or GameState.visited != ["caccoon"]:
				bad += 1
				print("FAIL prologue changed the hero's knowledge or starting inventory")
			film.queue_free()
			_cinematic = null
			await get_tree().process_frame
		var film = _opening(0.0, true)
		# The controls are named in the top-centre HUD as a scene begins, and it puts itself away again.
		await _wait(0.6)
		if not "Skip" in UI.top_bar.current_text() or not "Next" in UI.top_bar.current_text():
			bad += 1
			print("FAIL film controls missing from the top-centre HUD: ", UI.top_bar.current_text())
		await _wait(film.HUD_HOLD + 0.6)
		if UI.top_bar.current_text() != "":
			bad += 1
			print("FAIL film HUD still up after its four seconds: ", UI.top_bar.current_text())
		var original_size := get_window().size
		# The 2640x1080 phone captures exposed controls anchored to the wrong viewport.
		for resolution in [Vector2i(1280, 720), Vector2i(2640, 1080)]:
			get_window().size = resolution
			bad += await _opening_ui_check(film)
		get_window().size = original_size
		for beat in film.BEATS.size() - 1:
			await get_tree().process_frame
			await get_tree().process_frame
			film._next()
			bad += await _opening_ui_check(film)
		if film._scene != "room" or film.dialogue.speaker != GameState.player_name or not film.dialogue.bubble_mode:
			bad += 1
			print("FAIL cinematic beat progression")
		var dark_beats: Array = film.BEATS.filter(func(beat): return float(beat[0]) < film.DAWN)
		if String(dark_beats.back()[4]) != "cages" or not String(dark_beats.back()[3]).is_empty():
			bad += 1
			print("FAIL cage reveal no longer cuts straight to spring")
		# A/Next uses the normal dialogue behavior: reveal typing first, then continue.
		film.dialogue.text_label.visible_characters = 0
		var last_beat: int = film._beat
		film._next()
		if film._beat != last_beat or film.dialogue.text_label.visible_characters != -1:
			bad += 1
			print("FAIL cinematic dialogue reveal")
		film.elapsed = film.LENGTH - 0.01
		film.preview = false
		film._process(0.1)
		if film.running or film.skipped:
			bad += 1
			print("FAIL natural cinematic completion")
		film.queue_free()
		_cinematic = null
		await get_tree().process_frame
		# Skip the actual New Game flow. Mom must still give the egg/flute objective once.
		UI.auto = true
		_begin_adventure()
		await _wait(0.1)
		_cinematic.skip()
		while _transitioning or world == null or not GameState.flag("woke_up"):
			await get_tree().process_frame
		await _wait(0.3)
		# The game starts up in the hero's own bedroom; Mom's plan for the day waits downstairs.
		var first_home := MapLoader.interior_of("caccoon", "home")
		if not GameState.flag("opening_seen") or GameState.map_id != MapLoader.wake_room(first_home) or GameState.has_flute() 				or world.player_pos != world.map["spawns"]["wake"] or GameState.flag("intro_done"):
			bad += 1
			print("FAIL intro handoff: ", GameState.map_id, " at ", world.player_pos)
		await _go(first_home, "entry")
		await _wait(0.3)
		if not GameState.flag("intro_done"):
			bad += 1
			print("FAIL Mom's first-morning plan downstairs")
		var early := " ".join(UI.auto_log)
		if "Legion" in early or "vanishing" in early or "kidnap" in early:
			bad += 1
			print("FAIL early story spoiler")
		# Dustwell tells its news through posters and townsfolk: arriving sets the flag without a speech
		var before := UI.auto_log.size()
		await _go("dustwell", "start")
		if not GameState.flag("missing_trainers"):
			bad += 1
			print("FAIL Dustwell reveal")
		if UI.auto_log.size() != before:
			bad += 1
			print("FAIL Dustwell arrival speech: ", UI.auto_log.slice(before))
		var count := UI.auto_log.size()
		await Story.on_map_enter(world)
		if UI.auto_log.size() != count:
			bad += 1
			print("FAIL Dustwell reveal repeated")
		print("INTRO TEST DONE: %d problem(s)" % bad)
		return
	GameState.player_name = String(_test.get("name", "Andrew"))
	var film = _opening(float(_test.get("at", "0")), _test.get("hold", "1") == "1")
	if film.preview:
		# (the real places take a moment to build as sets)
		while film.loading:
			await get_tree().process_frame
		if _test.get("typing", "0") == "1" and is_instance_valid(film.dialogue):
			# (--typing=1: the line types out as in playback rather than all at once, --wait seconds in)
			film.dialogue.instant_text = false
			film.dialogue.text_label.visible_characters = 0
			film.dialogue.shown = 0.0
		await _wait(float(_test.get("wait", "1.5")))
		if _test.has("shot"):
			_save_shot(String(_test["shot"]))
	else:
		await film.finished
		print("INTRO PLAYBACK DONE: skipped=", film.skipped)
		UI.auto = _test.get("auto_end", "0") == "1"
		if UI.auto:
			await _finish_opening(film)
		else:
			# Mom's call up the stairs waits for A: the shot is taken with it standing
			_finish_opening(film)
			while not GameState.flag("woke_up"):
				await get_tree().process_frame
		print("INTRO HANDOFF DONE: home=", MapLoader.is_interior(GameState.map_id), " room=", GameState.map_id, " objective=", GameState.flag("intro_done"), " flute=", GameState.has_flute())
		if _test.has("shot"):
			await _wait(1.6)
			_save_shot(String(_test["shot"]))
		return
	film.queue_free()
	_cinematic = null
	await get_tree().process_frame


func _opening_ui_check(film: Node3D) -> int:
	while film.loading:
		await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var bad := 0
	var visible := get_viewport().get_visible_rect().grow(1.0)
	var controls: Array = []
	if UI.is_touch():
		# only A and B on a phone, looking as they always do: nothing can move in a film
		var pad: Dictionary = UI.controls._buttons
		var plain: bool = UI.controls._labels["a"].text == "A" and UI.controls._labels["b"].text == "B" and UI.controls.button_rect("a").size.x == UI.controls.ROUND
		if pad["up"].visible or pad["start"].visible or not pad["a"].visible or not pad["b"].visible or not plain:
			bad += 1
			print("FAIL film touch pad: d-pad ", pad["up"].visible, " A ", pad["a"].visible, " label ", UI.controls._labels["a"].text)
	if film.dialogue == null and String(film.BEATS[film._beat][3]) != "":
		bad += 1
		print("FAIL cinematic line missing at beat ", film._beat)
	if is_instance_valid(film.dialogue) and not film.dialogue.bubble_mode:
		bad += 1
		print("FAIL the film has narration: everything is said by someone")
	if is_instance_valid(film.dialogue):
		controls.append(film.dialogue.text_label)
		if film.dialogue.name_panel != null:
			controls.append(film.dialogue.name_panel)
		# spoken lines are speech bubbles; only narration takes the dark window
		if film.dialogue.bubble_mode != (film.dialogue.speaker != ""):
			bad += 1
			print("FAIL cinematic speech is not in a bubble: ", film.dialogue.speaker)
		if film.dialogue.lines.size() > 1:
			bad += 1
			print("FAIL cinematic line needs more than one page: ", film.dialogue.lines)
		if film.dialogue.text_label.get_line_count() > film.dialogue.LINES_PER_PAGE:
			bad += 1
			print("FAIL cinematic dialogue overflows its window")
	for control in controls:
		if not visible.encloses(control.get_global_rect()) or control.size.x <= 0 or control.size.y <= 0:
			bad += 1
			print("FAIL cinematic control offscreen: ", control.get_global_rect(), " viewport ", visible)
			if is_instance_valid(film.dialogue):
				print("layout detail: beat=", film._beat, " window=", get_window().size, " box=", film.dialogue._box_h, " text font=", film.dialogue.text_label.get_theme_font_size("font_size"), " lines=", film.dialogue.text_label.get_line_count(), " label minimum=", film.dialogue.text_label.get_combined_minimum_size())
				for child in film.dialogue.get_children():
					if child is PanelContainer:
						print("panel ", child.get_global_rect(), " min=", child.get_combined_minimum_size())
	if film.overlay.get_parent() != UI.root:
		bad += 1
		print("FAIL cinematic overlay outside shared UI")
	# (the real places it films keep their own painted signs; the film adds no text of its own to a scene)
	var floating: Array = film.stage.find_children("*", "Label3D", true, false).filter(func(l): return not is_instance_valid(film.set_world) or not film.set_world.is_ancestor_of(l))
	if not floating.is_empty():
		bad += 1
		print("FAIL floating cinematic scene text")
	return bad


func _opening_click(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = at
		get_viewport().push_input(click, true)
		await get_tree().process_frame


## The real tower interactions, including the locked control, rescue, reload and repeat visit.
func _rescue_test() -> void:
	UI.auto = true
	var bad := 0
	var tower := MapLoader.floor_id(MapLoader.interior_of("cogsworth", "ceo_tower"), 4)
	await _go(tower, "entry")
	var captives: Array = world.npcs.values().filter(func(n): return n.get("id", "") == "captive")
	if captives.size() != 3 or _npc("freight_control").is_empty():
		bad += 1
		print("FAIL freight cages / control missing")
	await Story.talk(world, _npc("freight_control"))
	if GameState.flag("tower_cages_opened"):
		bad += 1
		print("FAIL rescue unlocked before Gearheart defeat")
	await Story._finale(world, {})
	if not "still locked" in String(UI.auto_log.back()) or GameState.flag("game_cleared"):
		bad += 1
		print("FAIL finale allowed before trainer rescue")
	if _test.get("preview", "") == "locked":
		UI.auto = false
		world.cam_free = true
		world.cam.position = Vector3(7.5, 6.6, 16.5)
		world.cam.look_at(Vector3(7.5, 0.7, 4.7))
		await _wait(1.0)
		return
	GameState.set_flag("ceo_defeated")
	await Story.talk(world, _npc("freight_control"))
	await _wait(0.9)
	while _transitioning or not _pending_goto.is_empty():
		await get_tree().process_frame
	if not GameState.flag("tower_cages_opened") or world.npcs.values().any(func(n): return n.get("id", "") == "captive"):
		bad += 1
		print("FAIL rescue state / cleared cages")
	var before := GameState.gold
	await Story.talk(world, _npc("freight_control"))
	if GameState.gold != before:
		bad += 1
		print("FAIL repeat rescue changed rewards")
	await _go("cogsworth", "start")
	var rescued: Array = world.npcs.values().filter(func(n): return n.get("id", "") == "rescued_trainer")
	if rescued.size() != 3:
		bad += 1
		print("FAIL rescued trainers not reunited in Cogsworth")
	for npc in rescued:
		var at: Vector2i = npc["pos"]
		if not MapGen.walkable(MapGen.get_t(world.map, at.x, at.y)):
			bad += 1
			print("FAIL rescued trainer on unwalkable tile")
	print("RESCUE TEST DONE: %d problem(s)" % bad)
	UI.auto = false
	if _test.has("shot"):
		world.cam_free = true
		var at: Vector3 = rescued[1]["node"].position
		world.cam.position = at + Vector3(0, 5.4, 10)
		world.cam.look_at(at + Vector3(0, 0.6, 0))
		await _wait(3.2)
		UI.say(["We're going home together. Thanks for giving us our first spring back."], "Trainer Bea")
		await _wait(1.2)


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


## A temple from start to finish (--scene=guardian --temple=...): the tablet, the singing stones in its order,
## learning the song, waking the guardian, the battle (autoplay) and the capture. Prints what happened.
func _guardian_test(tk: String) -> void:
	UI.auto = true
	autoplay = true
	var t: Dictionary = WorldDB.TEMPLES[tk]
	GameState.set_flag("ritual_done")
	await _enter_temple(tk)
	await _wait(1.0)
	for b in GameState.party:
		b.level = int(_test.get("level", str(int(t["level"]) + 4)))
		if RaceDB.for_level(b.race, b.level) != b.race:
			b.evolve(RaceDB.for_level(b.race, b.level))
		b.heal_full()
	await _solve_stones(tk)
	print("%s stones solved %s, knows %s: %s" % [tk, GameState.flag("stones_" + tk), t["song"], GameState.knows_song(String(t["song"]))])
	await _on_to_guardian(tk)
	var g := _npc("guardian_" + tk)
	print("guardian found: ", not g.is_empty())
	if not g.is_empty() and _test.has("shots"):
		await _guardian_shots(tk, g)
	if not g.is_empty():
		await Story.talk(world, g)
	print("GUARDIAN %s: captured %s, summons %s, flag %s, now on %s, party %s" % [tk, GameState.summons.has(tk), GameState.summons,
		GameState.flag("guardian_" + tk), GameState.map_id, GameState.party.map(func(x): return "%s L%d %d/%d" % [x.nickname, x.level, x.hp, x.max_hp()])])
	# a befriended guardian stays in its nest
	print("GUARDIAN %s still in nest: %s" % [tk, not _npc("guardian_" + tk).is_empty()])
	if _test.has("shots") and GameState.flag("guardian_" + tk):
		await _wait(1.5)
		await RenderingServer.frame_post_draw
		_save_shot(String(_test["shots"]).path_join("guardian_%s_befriended.png" % tk))


## With --shots: the guardian asleep in its nest, from the path in front of it and from high above, then its bubbles
## (what it says when woken, and once won over) shown over it the way you'd see them.
func _guardian_shots(tk: String, g: Dictionary) -> void:
	var dir := String(_test["shots"])
	var gp: Vector2i = g["pos"]
	for goal in [gp + Vector2i(2, 0), gp + Vector2i(-2, 0), gp + Vector2i(0, 2), gp + Vector2i(-3, 1)]:
		await _walk_test([goal])
		if world.player_pos == goal:
			break
	await _wait(1.5)
	await RenderingServer.frame_post_draw
	_save_shot(dir.path_join("guardian_%s_nest.png" % tk))
	world.cam_free = true
	world.cam.position = world.tile_pos(gp) + Vector3(0, 3.2, 4.2)
	world.cam.look_at(world.tile_pos(gp) + Vector3(0, 0.5, 0), Vector3.UP)
	await _wait(0.3)
	await RenderingServer.frame_post_draw
	_save_shot(dir.path_join("guardian_%s_close.png" % tk))
	world.cam_free = false
	world._place_camera(true)
	await _wait(0.3)
	var race := RaceDB.race_name(int(WorldDB.TEMPLES[tk]["guardian"]))
	var lines: Dictionary = Story.GUARDIAN_LINES.get(tk, {})
	for k in ["wake", "won"]:
		if not lines.has(k):
			continue
		var page: String = lines[k][1]
		var d = UI.DialogBox.new()
		d.setup([page], race, null, world.speaker_node(race))
		UI.push(d)
		await _wait(2.5)
		await RenderingServer.frame_post_draw
		_save_shot(dir.path_join("guardian_%s_%s.png" % [tk, k]))
		UI.pop(d)
		await _wait(0.3)


## --scene=tides-walk: the Temple of Tides played on foot, by walking and pressing the interact button: out of the hall
## into each puzzle room, each lever thrown in a solving order, down the steps to the treasure and out again, down the
## hall as its water falls, the song, the door it opens, and the path to the guardian. (No beasts prowl meanwhile, by the
## repelling incense: this is about the ways through.) --shots=dir saves each stage. Prints a count of problems at the end.
func _tides_walk_test() -> void:
	var bad := 0
	UI.auto = true
	autoplay = true
	GameState.incense_steps = 99999
	GameState.incense_kind = -1
	GameState.gear["flute"] = "reed_flute"
	GameState.set_flag("ritual_done")
	await _go("reef")
	await _wait(1.0)
	var hall := String(_bld("temple")["interior"])
	await _go(hall, "entry")
	await _settle(hall)
	await _tides_shot("1_hall_flooded")
	# only the first door can be reached while the hall is flooded
	bad += _tides_check("hall flooded: falls room door reachable, maze door not", _tides_reach(hall, "temple_tides_falls") and not _tides_reach(hall, "temple_tides_maze") and not _tides_reach(hall, "temple_tides_song"))
	bad += _tides_check("every pull of the first room's levers stops one fall, starts one, or both", _tides_table_ok())
	bad += await _tides_room(hall, "temple_tides_falls", "falls", [0, 1, 2, 3, 2], "tides_falls_solved", "tide_pendant", "2")
	await _tides_shot("3_hall_lowered")
	bad += _tides_check("hall lowered: maze door reachable, song door not", _tides_reach(hall, "temple_tides_maze") and not _tides_reach(hall, "temple_tides_song"))
	bad += await _tides_room(hall, "temple_tides_maze", "maze", [0, 1, 2, 3, 4], "tides_maze_solved", "tide_charm", "4")
	await _tides_shot("5_hall_drained")
	bad += _tides_check("hall drained: song door reachable", _tides_reach(hall, "temple_tides_song"))
	bad += _tides_check("one treasure on the drained floor, a few tiles from the west wall's stone panel", world.npcs.values().filter(func(n): return n.get("id", "") == "chest" and n["pos"] == Vector2i(4, 10)).size() == 1)
	var song := await _tides_door(hall, "temple_tides_song")
	bad += _tides_check("into the song room", world.map_id == song)
	await _tides_shot("6_song_room_locked")
	await _solve_stones("water")
	await _wait(2.5)
	bad += _tides_check("the song opened the stone door", GameState.flag("tides_song_door") and _tides_reach(song, "temple_water"))
	await _tides_shot("7_song_room_open")
	var last := await _tides_door(song, "temple_water")
	bad += _tides_check("into the octagon", world.map_id == last)
	await _tides_shot("8_octagon")
	# (the guardian rests in a nest on a round dais: you stand at the dais's foot, at the end of the lane)
	var gp: Vector2i = _npc("guardian_water")["pos"]
	await _walk_test([gp + Vector2i(-3, 0)])
	world.facing = Vector2i(1, 0)
	load("res://scripts/gfx/voxel_person.gd").face(world.player, Vector2i(1, 0))
	await _wait(0.2)
	bad += _tides_check("at the foot of the guardian's dais", world.player_pos == gp + Vector2i(-3, 0) and world.npc_footprints.get(gp + Vector2i(-2, 0), Vector2i(-99, -99)) == gp)
	await _tides_shot("9_guardian")
	print("TIDES WALK DONE: %d problem(s)" % bad)


func _tides_table_ok() -> bool:
	var table: Array = TidePuzzles.PUZZLES["falls"]["running"]
	var bits := func(v: int) -> int: return (v & 1) + (v >> 1 & 1) + (v >> 2 & 1)
	for a in table.size():
		for b in TidePuzzles.LEVERS:
			var now: int = table[a]
			var then: int = table[a ^ (1 << b)]
			if now == then or bits.call(now & ~then) > 1 or bits.call(then & ~now) > 1:
				return false
	return true


func _tides_check(what: String, ok: bool) -> int:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	return int(not ok)


## Taps a chest from where you stand, as on a phone, and waits for it to open.
func _tides_tap_chest(chest: Dictionary, what: String) -> int:
	var at: Vector3 = world.tile_pos(chest["pos"]) + chest.get("pick_offset", Vector3.ZERO) + Vector3(0, 0.35, 0)
	var screen: Vector2 = world.cam.unproject_position(at)
	var on_screen: bool = not world.cam.is_position_behind(at) and Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).has_point(screen)
	var picked: Dictionary = world._pick(screen)
	if not on_screen or picked.get("tile", Vector2i(-1, -1)) != chest["pos"]:
		return _tides_check("%s chest at %s in view and picked by a tap (from %s: on screen %s, pick %s)" % [what, chest["pos"],
			world.player_pos, on_screen, picked], false)
	world.tap_at(screen)
	for i in 150:
		await _wait(0.1)
		if GameState.flag(String(chest["chest"])) and not (world.busy or UI.busy()):
			break
	return _tides_check("%s chest opened by a tap (player now %s)" % [what, world.player_pos], GameState.flag(String(chest["chest"])))


## The maze cubby's panel stands `steps` steps lowered, as many as its levers set right.
func _tides_check_panel(steps: int, when: String) -> int:
	var rw = world.room_walls
	var want: float = rw.tide_panel_y - rw.TIDE_STEP_DROP * steps
	return _tides_check("maze panel %d steps down %s (right levers %d, panel y %.2f, want %.2f)" % [steps, when,
		TidePuzzles.right_levers("maze", GameState.flags), rw.tide_panel.position.y, want],
		rw.tide_step == steps and absf(rw.tide_panel.position.y - want) < 0.02 and TidePuzzles.right_levers("maze", GameState.flags) == steps)


## With --shots: the view you'd see, and the whole room from high above it.
func _tides_shot(n: String) -> void:
	if not _test.has("shots"):
		return
	var dir := String(_test["shots"])
	_save_shot(dir.path_join("tides_%s.png" % n))
	var mw: float = world.map["w"]
	var mh: float = world.map["h"]
	var hgt := maxf(mw, mh) * 0.72
	world.cam_free = true
	world.cam.position = Vector3(mw / 2.0, hgt, mh * 0.5 + mh * 0.55 + hgt * 0.45)
	world.cam.look_at(Vector3(mw / 2.0, 0, mh * 0.5), Vector3.UP)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_save_shot(dir.path_join("tides_%s_whole.png" % n))
	world.cam_free = false
	world._place_camera(true)


## With --shots: one of the maze's cubbies close up, from where its reveal looks at it.
func _tides_cubby_shot(n: String, tile := TidePuzzles.CUBBY_TILE) -> void:
	if not _test.has("shots"):
		return
	var focus: Vector3 = world.tile_pos(tile + Vector2i.DOWN) + Vector3(0, 0.8, -0.4)
	world.cam_free = true
	world.cam.transform = Transform3D(Basis.looking_at(Vector3(0, -2.4, -5.0)), focus + Vector3(0, 2.4, 5.0))
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_save_shot(String(_test["shots"]).path_join("tides_%s_cubby.png" % n))
	world.cam_free = false
	world._place_camera(true)


## The door tile in the room leading to room `key` (Vector2i(-1, -1) if there's none yet).
func _tides_door_tile(key: String) -> Vector2i:
	for t: Vector2i in world.map["exits"]:
		if String(MapLoader.load_map(String(world.map["exits"][t]["to"]), {}).get("room_key", "")) == key:
			return t
	return Vector2i(-1, -1)


## Whether you can walk from where you stand to the door to room `key` right now.
func _tides_reach(_room: String, key: String) -> bool:
	var door := _tides_door_tile(key)
	if door.x < 0:
		return false
	var seen := {world.player_pos: true}
	var q := [world.player_pos]
	while not q.is_empty():
		var p: Vector2i = q.pop_front()
		if p == door:
			return true
		for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
			var n: Vector2i = p + d
			if not seen.has(n) and world._can_step(p, n) and not world.npcs.has(n):
				seen[n] = true
				q.append(n)
	return false


func _tides_door(room: String, key: String) -> String:
	var door := _tides_door_tile(key)
	var to := String(world.map["exits"][door]["to"])
	await _tides_go_to(door, to)
	await _settle(to)
	return to if world.map_id == to else room


## Walks to a door, going through it when you're in front of it.
func _tides_go_to(door: Vector2i, to: String) -> void:
	var before: Vector2i = door + Vector2i(0, 1) if world._walkable(door + Vector2i(0, 1)) else (door + Vector2i(1, 0) if world._walkable(door + Vector2i(1, 0)) else door + Vector2i(-1, 0))
	await _walk_test([before])
	await _wait(0.2)
	world._step(door - world.player_pos, false)
	for i in 60:
		if world.map_id == to:
			break
		await _wait(0.1)


## Walks to a tile beside `p` (not over water) and turns to face it.
func _tides_walk_beside(p: Vector2i) -> void:
	await _walk_test([p + Vector2i(0, 1), p + Vector2i(1, 0), p + Vector2i(-1, 0), p + Vector2i(0, -1)])
	var off: Vector2i = p - world.player_pos
	if absi(off.x) + absi(off.y) == 1:
		world.facing = off
		load("res://scripts/gfx/voxel_person.gd").face(world.player, off)
	await _wait(0.2)


func _tides_press() -> void:
	await _press("interact")
	await _wait(0.5)
	for i in 300:
		if not (world.busy or UI.busy()):
			break
		await _wait(0.1)


## A puzzle room: through its door from the hall, each lever in `order` (the solving one), the treasure, and back.
func _tides_room(hall: String, key: String, id: String, order: Array, flag: String, item: String, shot: String) -> int:
	var bad := 0
	var room := await _tides_door(hall, key)
	bad += _tides_check("into %s" % key, world.map_id == room and room != hall)
	await _tides_shot(shot + "a_%s_start" % id)
	var levers := {}
	for sw in world.npcs.values():
		if sw.get("id", "") == "tide_switch":
			levers[int(sw["index"])] = sw["pos"]
	if id == "maze":
		bad += _tides_check("maze fifth lever hidden initially", not world.npcs[levers[4]]["node"].visible)
		bad += _tides_check("maze treasure's panel shut and dark initially", world.room_walls.tide_chest_panel.visible and not world.room_walls.tide_chest_light.visible)
		bad += _tides_check("maze holds one treasure, in its cubby", world.npcs.values().filter(func(n): return n.get("id", "") == "chest").size() == 1)
		await _tides_cubby_shot(shot + "a0_maze_step0")
		# All sixteen original patterns now require the fifth lever; the old solution cannot drain the room.
		for bits in 16:
			var flags := {}
			for i in 4:
				flags[TidePuzzles.lever_flag(id, i)] = bool(bits & (1 << i))
			bad += _tides_check("maze pattern %d needs the drain lever" % bits, not TidePuzzles.is_solution(id, flags))
	var k := 0
	for i: int in order:
		k += 1
		var lever_at: Vector2i = levers[i]
		var thrown := GameState.flag(TidePuzzles.lever_flag(id, i))
		if k == 1:
			# (the first by a tap on it, as on a phone: you walk over and it's thrown)
			world._walk_to([lever_at + Vector2i(0, 1), lever_at + Vector2i(1, 0), lever_at + Vector2i(-1, 0), lever_at + Vector2i(0, -1)], lever_at, false)
			for j in 200:
				if GameState.flag(TidePuzzles.lever_flag(id, i)) != thrown and not (world.busy or UI.busy()):
					break
				await _wait(0.1)
			bad += _tides_check("%s lever %d thrown by a tap" % [id, i], GameState.flag(TidePuzzles.lever_flag(id, i)) != thrown)
		else:
			await _tides_walk_beside(lever_at)
		var beside: bool = (world.player_pos - lever_at).length_squared() == 1
		var last: bool = k == order.size()
		if k == 1:
			pass
		elif last:
			# (a moment of the drain itself)
			if id == "maze":
				var screen: Vector2 = world.cam.unproject_position(world.tile_pos(lever_at) + Vector3(0, 0.7, -1.4))
				bad += _tides_check("fifth lever can be tapped inside the cubby", world._pick(screen).get("tile", Vector2i.ZERO) == lever_at)
				world.tap_at(screen)
			else:
				await _press("interact")
			await _wait(1.3)
			await _tides_shot(shot + "c_%s_draining" % id)
			for j in 300:
				if not (world.busy or UI.busy()):
					break
				await _wait(0.1)
		elif id == "maze" and i == 3:
			await _press("interact")
			await _wait(1.7)
			if _test.has("shots"):
				await _save_shot(String(_test["shots"]).path_join("tides_4b3_cubby_reveal.png"))
			for j in 300:
				if not (world.busy or UI.busy()):
					break
				await _wait(0.1)
			bad += _tides_check("four down reveal cubby without draining", GameState.flag(TidePuzzles.CUBBY_FLAG) and not GameState.flag(flag) and world.npcs[levers[4]]["node"].visible)
			await GameState.main.reload_map()
			await _settle(room)
			bad += _tides_check("cubby and fifth lever remain open after reload", world.npcs[levers[4]]["node"].visible and not world.room_walls.tide_panel.visible)
			await _tides_shot(shot + "b4_cubby_open")
		else:
			await _tides_press()
			# (once the falls have finished changing)
			if k == 2:
				await _wait(0.8)
				await _tides_shot(shot + "b_%s_midway" % id)
			elif k == order.size() - 1:
				await _wait(0.8)
				await _tides_shot(shot + "b2_%s_nearly" % id)
		if id == "maze" and i < 3:
			await _wait(0.7)
			bad += _tides_check_panel(k, "after lever %d" % i)
			await _tides_cubby_shot(shot + "a%d_maze_step%d" % [k, k])
			if k == 2:
				# (thrown back up, the panel rises a step; down again, it sinks again)
				await _tides_press()
				await _wait(0.7)
				bad += _tides_check_panel(1, "lever %d thrown back" % i)
				await _tides_press()
				await _wait(0.7)
				bad += _tides_check_panel(2, "lever %d down again" % i)
				await GameState.main.reload_map()
				await _settle(room)
				bad += _tides_check_panel(2, "after reload")
				bad += _tides_check("fifth lever shows behind the lowered panel", world.npcs[levers[4]]["node"].visible)
		bad += _tides_check("%s lever %d (step %d): beside it %s, running now %s" % [id, i, k, beside, TidePuzzles.running(id, GameState.flags)], beside)
	await _wait(0.5)
	bad += _tides_check("%s solved" % id, GameState.flag(flag))
	await _tides_shot(shot + "d_%s_drained" % id)
	var had := int(GameState.inventory.get(item, 0))
	var chest: Dictionary = {}
	for p in world.npcs:
		if world.npcs[p].get("id", "") == "chest" and world.npcs[p].get("hidden_until", "") == flag:
			chest = world.npcs[p]
	if id == "maze":
		bad += _tides_check("treasure's panel sunk and its cubby lit once drained", not world.room_walls.tide_chest_panel.visible and world.room_walls.tide_chest_light.visible)
		await _tides_cubby_shot(shot + "c2_maze_treasure", TidePuzzles.CHEST_CUBBY_TILE)
	bad += await _tides_tap_chest(chest, id)
	await _tides_walk_beside(chest["pos"])
	var at_chest: Vector2i = world.player_pos
	for tries in 3:
		if GameState.flag(String(chest["chest"])):
			break
		await _tides_press()
	bad += _tides_check("%s treasure opened, from %s" % [id, at_chest], int(GameState.inventory.get(item, 0)) > had or GameState.gear.values().has(item))
	if id == "maze":
		await _tides_cubby_shot(shot + "c3_maze_treasure_opened", TidePuzzles.CHEST_CUBBY_TILE)
		await GameState.main.reload_map()
		await _settle(world.map_id)
		bad += _tides_check("treasure's cubby still open after reload", not world.room_walls.tide_chest_panel.visible and world.room_walls.tide_chest_light.visible)
	# and back out up the steps to the door
	var back: Vector2i = _tides_door_tile("temple_tides_hall")
	await _tides_go_to(back, hall)
	await _settle(hall)
	bad += _tides_check("%s: out of the pool and back to the hall" % id, world.map_id == hall)
	return bad


## Goes inside a temple (or down to Gravenmoor's crypt, the ghost guardian's).
func _enter_temple(tk: String) -> void:
	var t: Dictionary = WorldDB.TEMPLES[tk]
	if tk == "ghost":
		await _go("gravenmoor")
		await _wait(1.0)
		await _go(MapLoader.floor_id(_bld("cathedral")["interior"], 2), "entry")
		return
	await _go(String(t["route"]))
	await _wait(1.0)
	await _go(_bld("temple")["interior"], "entry")
	await _down_to_guardian(tk)


## In the Temple of Tides, with its water drained (--scene=tides-walk plays that part), goes to the room with its stones.
func _down_to_guardian(tk: String) -> void:
	var t: Dictionary = WorldDB.TEMPLES[tk]
	if not t.has("song_room"):
		return
	GameState.set_flag("tides_falls_solved")
	GameState.set_flag("tides_maze_solved")
	var rooms: Array = t["rooms"]
	var base: String = MapLoader.parent_of(world.map_id) + "#" + world.map_id.get_slice("#", 1).get_slice("@", 0)
	await _go(MapLoader.floor_id(base, rooms.find(t["song_room"]) + 1), "from_" + String(rooms[0]))
	await _wait(0.5)


## In a temple whose stones have a room of their own: on through the door the song opened, to the guardian.
func _on_to_guardian(tk: String) -> void:
	var t: Dictionary = WorldDB.TEMPLES[tk]
	if not t.has("song_room"):
		return
	await _go(MapLoader.floor_id(world.map_id.get_slice("@", 0), (t["rooms"] as Array).find(t["room"]) + 1), "from_" + String(t["song_room"]))
	await _wait(1.0)


## Reads the tablet, then strikes the temple's stones in its order (the song is then learned in auto mode).
func _solve_stones(tk: String) -> void:
	var song: String = WorldDB.TEMPLES[tk]["song"]
	await Story.talk(world, _npc("song_tablet"))
	var stones := {}
	for p in world.npcs:
		if world.npcs[p].get("id", "") == "song_stone":
			stones[int(world.npcs[p]["stone"])] = world.npcs[p]
	for i in Places.stone_order(song):
		await Story.talk(world, stones[i])


func _bld(shop: String) -> Dictionary:
	for b in world.map["buildings"]:
		if b["shop"] == shop:
			return b
	return {}


func _npc(id: String) -> Dictionary:
	for p in world.npcs:
		if world.npcs[p].get("id", "") == id:
			return world.npcs[p]
	return {}


## Where the teacher who gives `lesson` stands: [map, spawn] (the Coastal Path, Youngster Kit's cabin, or for the
## coaches' lessons the arena of their town).
func _teacher_spot(lesson: String) -> Array:
	for t in Story.ARENA_LESSONS:
		if t["lesson"] == lesson:
			return [MapLoader.interior_of(String(t["town"]), "arena"), "entry"]
	for t in Story.LESSON_TRAINERS:
		if t["lesson"] == lesson and not MapLoader.load_map("route1", {})["anchors"].has(t["anchor"]):
			return [MapLoader.interior_of("route1", "cabin"), "entry"]
	return ["route1", "west"]


## The teacher who gives `lesson` (see Story.LESSON_TRAINERS and ARENA_LESSONS).
func _lesson_trainer(lesson: String) -> Dictionary:
	for p in world.npcs:
		if world.npcs[p].get("lesson", "") == lesson:
			return world.npcs[p]
	return {}


func _step(name: String, answers: Array) -> void:
	UI.auto_answers = answers
	print("--- ", name, "  gold=", GameState.gold, " party=", GameState.party.map(func(x): return "%s L%d" % [x.nickname, x.level]))


## Waits for any queued map change to finish, then jumps to `id` (flow test helper).
func _go(id: String, spawn = "start") -> void:
	for i in 200:
		if _pending_goto.is_empty() and not _transitioning:
			break
		await _wait(0.1)
	await _do_goto(id, spawn)


func _flow_test() -> void:
	Engine.time_scale = 30.0
	UI.auto = true
	autoplay = true
	GameState.new_game("Flow")
	var home := MapLoader.interior_of("caccoon", "home")
	await _go(home, "entry")
	await _wait(2.5)
	print("intro done? ", GameState.flag("intro_done"), " songs ", GameState.songs, " party ", GameState.party.size())
	await _go("caccoon", "start")
	await _wait(2.0)
	print("east exits while beastless: ", world.map["exits"].values().filter(func(e): return e["to"] == "route1").size())
	_step("elder egg", [0, 0])
	await Story.talk(world, _npc("elder"))
	print("eggs: ", GameState.eggs)
	await _go(MapLoader.interior_of("caccoon", "center"), "entry")
	await _wait(1.5)
	_step("hatch at center", [0])
	await Places.beast_center("caccoon")
	print("party after hatch: ", GameState.party.map(func(x): return "%s L%d" % [x.nickname, x.level]), " has_starter ", GameState.flag("has_starter"))
	await _go("caccoon", "center")
	await _wait(1.5)
	print("east exits with a beast: ", world.map["exits"].values().filter(func(e): return e["to"] == "route1").size(),
		"  guard has news: ", Story.npc_has_news(_npc("guard")), "  hint: ", Story.next_goal())
	_step("Scout Bram sends you off", [])
	await Story.talk(world, _npc("guard"))
	await _go("route1", "west")
	await _wait(1.5)
	print("now on ", world.map_id, " encounter ", world.map["encounter"].keys(), " transitioning ", _transitioning,
		"  wild beasts before the flute: ", world.wilds.size())
	for t in Story.LESSON_TRAINERS:
		_step("Coastal Path lesson: " + String(t["lesson"]), [])
		var spot := _teacher_spot(String(t["lesson"]))
		if world.map_id != spot[0]:
			await _go(spot[0], spot[1])
			await _wait(1.0)
		# (Youngster Kit stops you at his door; the others are talked to here: --scene=coaches walks the path)
		if GameState.flag("lesson_" + String(t["lesson"])):
			print(t["name"], " stopped you as you came in")
		else:
			await Story.talk(world, _lesson_trainer(String(t["lesson"])))
		await _wait(0.5)
		if t["lesson"] == "potions":
			# Old Hal the builder: he asks you to mend the footbridge with the logs by his door, then gives you an egg
			await _go(MapLoader.interior_of("route1", "cabin"), "entry")
			await _wait(1.0)
			await Story.talk(world, _npc("builder"))
			await _go("route1", "west")
			await _wait(1.0)
			await Story.talk(world, _npc("logpile"))
			print("the builder's logs: ", GameState.item_count("bridge_log"), "  hint: ", Story.next_goal())
			for q in world.map["obstacles"]:
				var bridge: Dictionary = world.map["obstacles"][q]
				if bridge["kind"] == "broken_bridge":
					UI.auto_answers = [0]
					await Story.field_move(world, bridge)
					print("footbridge mended: ", GameState.flag(bridge["flag"]), "  logs left ", GameState.item_count("bridge_log"), "  hint: ", Story.next_goal())
					break
			var eggs_before := GameState.eggs.size()
			await _go(MapLoader.interior_of("route1", "cabin"), "entry")
			await _wait(1.0)
			await Story.talk(world, _npc("builder"))
			print("the builder's egg: ", GameState.eggs.size() - eggs_before, "  hint: ", Story.next_goal())
			await _go("route1", "west")
			await _wait(1.0)
	print("after the lessons: tutorial_done ", GameState.flag("tutorial_done"), "  starter ", GameState.party[0].nickname, " Lv", GameState.party[0].level,
		"  minor potions ", GameState.item_count("minor_potion"), "  hint: ", Story.next_goal())
	_step("wild battle at Lv1", [])
	world.busy = true
	await Story.wild_encounter(world)
	world.busy = false
	await _wait(1.0)
	for i in 6:
		GameState.heal_party()
		if world.map_id != "route1":
			await _go("route1", "west")
		world.busy = true
		await Story.wild_encounter(world)
		world.busy = false
	print("after 7 wild battles: ", GameState.party.map(func(x): return "%s L%d" % [x.nickname, x.level]), " eggs ", GameState.eggs.size())
	print("flute before Bellerive: ", GameState.has_flute(), "  songs ", GameState.songs)
	await _go("tidewater", "west")
	await _wait(1.5)
	# Uncle Rafe is at home, by the west gate
	await _go(MapLoader.interior_of("tidewater", "uncle"), "entry")
	await _wait(1.0)
	_step("uncle's flute lessons", [])
	await Story.talk(world, _npc("uncle"))
	print("after the uncle: flute ", GameState.has_flute(), "  songs ", GameState.songs)
	_pending_goto = {}
	GameState.heal_party()
	GameState.gold = 99999
	for r in [6, 27, 15, 33]:
		GameState.add_beast(Beasts.create(r, 20))
	print("starting songs: ", GameState.songs)
	await _go("route1", "west")
	await _wait(1.0)
	print("wild beasts on the Coastal Path with a flute: ", world.wilds.size(), "  sizes ", world.wilds.map(func(w): return (w["beasts"] as Array).size()))
	await _go("route2", "west")
	await _wait(1.0)
	var bard := {}
	for p in world.npcs:
		if world.npcs[p].get("song", "") != "":
			bard = world.npcs[p]
	print("bard on route2: ", bard.get("name", "none"), " plays ", bard.get("song", ""))
	_step("bard battle, fumble the song", [])
	UI.auto_flute = [{"acc": 0.8, "mistakes": 2}]
	await Story.talk(world, bard)
	print("after fumble knows jig: ", GameState.knows_song("jig"))
	GameState.heal_party()
	_step("bard encore, perfect playback", [0])
	await Story.talk(world, bard)
	print("after encore knows jig: ", GameState.knows_song("jig"))
	await _go("cogsworth", "center")
	await _wait(1.0)
	GameState.gold = 99999
	_step("music shop: free song, then sheet music", [0, 0, 0, 1, 0, -1, 2, 0, 4])
	await Places.open(_bld("music_shop"), world)
	print("songs after music shop: ", GameState.songs, " free used: ", GameState.flag("maestro_free_song"))
	_step("music shop: failing a sheet keeps it", [1, 0, -1, 2, 0, 1, 4])
	UI.auto_flute = [{"acc": 0.0, "mistakes": 3, "failed": "misses"}]
	await Places.open(_bld("music_shop"), world)
	print("sheets owned after a failed try: ", GameState.inventory.keys().filter(func(k): return String(k).begins_with("sheet_")))
	await _go("tidewater", "center")
	await _wait(2.0)
	_step("electronics (no shards)", [0, 2])
	await Places.open(_bld("electronics"), world)
	GameState.shards = 11
	_step("electronics upgrade x2", [0, 0, 1, 0, -1, 2, 2])
	await Places.open(_bld("electronics"), world)
	print("shield ", GameState.max_shield, " shards ", GameState.shards)
	_step("apothecary", [0, 0, 0, -1, 2])
	await Places.open(_bld("apothecary"), world)
	_step("sky tower (fly to caccoon)", [0])
	await Places.skytower(_bld("skytower"))
	await _wait(2.0)
	print("after sky tower: ", world.map_id, " at ", world.player_pos)
	await _go("tidewater", "dock")
	await _wait(1.5)
	_step("ferry before the Wave Crest", [0])
	await Story.talk(world, _npc("ferry"))
	await _wait(1.0)
	print("still in ", world.map_id, "  hint: ", Story.next_goal())
	# the Dune Road before the Temple of Tides: a step into the sandstorm, and the Dune Ranger sends you back
	_step("dune road in the sandstorm", [])
	await _go("route3", "south")
	await _wait(1.0)
	print("sandstorm on the Dune Road: ", world.map.get("sandstorm", false), "  ranger at ", _npc("ranger").get("pos", "-"), "  you at ", world.player_pos)
	Input.action_press("move_up")
	await _wait(0.3)
	Input.action_release("move_up")
	await _wait(4.0)
	print("after the Dune Ranger: ", world.map_id, " at ", world.player_pos, "  said: ", UI.auto_log.back() if not UI.auto_log.is_empty() else "")
	await _go("tidewater", "dock")
	await _wait(1.5)
	_step("arena: Coach Rory, Coach Ondine, then Tide Captain Marina", [])
	await Places.leader_talk(_bld("arena"))
	print("Marina before the lessons: ", UI.auto_log.back(), "  crest ", GameState.crests.has("Wave Crest"))
	print("  the host's Challenge before the lessons: ", await Places.arena_challenge("tidewater"))
	# Rory stops you on entry. Ondine waits to be spoken to, leaving a route into the lobby.
	await _go(MapLoader.interior_of("tidewater", "arena"), "entry")
	await _wait(1.0)
	await Story.talk(world, _lesson_trainer("elements"))
	for l in ["team", "elements"]:
		print("  lesson ", l, ": done ", GameState.flag("lesson_" + l))
	print("arena lessons done: ", Story.arena_lessons_done("tidewater"), "  hint: ", Story.next_goal())
	GameState.heal_party()
	print("Marina: ", await Places.arena_challenge("tidewater"), "  Wave Crest ", GameState.crests.has("Wave Crest"), "  hint: ", Story.next_goal())
	await _go("tidewater", "dock")
	await _wait(1.5)
	_step("ferry", [0])
	await Story.talk(world, _npc("ferry"))
	await _wait(2.0)
	print("after ferry: ", world.map_id)
	_step("chief shell", [])
	await Story.talk(world, _npc("chief_shell"))
	await _go("kelpwick", "center")
	await _wait(1.5)
	print("kelpwick gate tiles: ", world.map["gate_tiles"].size())
	_step("chief kelp", [])
	await Story.talk(world, _npc("chief_kelp"))
	print("kelp_heard ", GameState.flag("kelp_heard"), "  hint: ", Story.next_goal())
	await _go("route2", "west")
	await _wait(1.5)
	print("tourist on the Isle Trail: ", not _npc("tourist").is_empty())
	# no Beast Center in Kelpwick: Reef Warden Nerissa, in the great hut, gets the villagers off the reef path
	print("kelpwick has a center: ", MapLoader.load_map("kelpwick", GameState.flags)["buildings"].any(func(b): return b["shop"] == "center"))
	await _go(MapLoader.interior_of("kelpwick", "arena"), "entry")
	await _wait(1.0)
	GameState.heal_party()
	_step("nerissa", [])
	print("Nerissa: ", await Places.arena_challenge("kelpwick"), "  Coral Crest ", GameState.crests.has("Coral Crest"))
	await _go("kelpwick", "center")
	await _wait(1.5)
	print("island_peace ", GameState.flag("island_peace"), " gate tiles now ", world.map["gate_tiles"].size(), "  hint: ", Story.next_goal())
	await _go("reef", "west")
	await _wait(1.5)
	var tb := _bld("temple")
	await _go(tb["interior"], "entry")
	await _wait(1.5)
	await _down_to_guardian("water")
	_step("temple stones", [])
	await _solve_stones("water")
	await _on_to_guardian("water")
	print("stones_water ", GameState.flag("stones_water"), " knows song_tides ", GameState.knows_song("song_tides"))
	for p in world.npcs:
		if world.npcs[p].get("kind", "") == "guardian":
			for b in GameState.party:
				# (and grown into the form Lv 40 gives, as levelling up would have)
				b.level = 40
				if RaceDB.for_level(b.race, b.level) != b.race:
					b.evolve(RaceDB.for_level(b.race, b.level))
				b.heal_full()
			_step("water guardian", [])
			await Story.talk(world, world.npcs[p])
			break
	print("guardian_water ", GameState.flag("guardian_water"), " summons ", GameState.summons, " eggs ", GameState.eggs.map(func(e): return e["kind"]))
	await _go("route3", "south")
	await _wait(1.0)
	print("Dune Road after the Temple of Tides: sandstorm ", world.map.get("sandstorm", false), "  ranger ", not _npc("ranger").is_empty())
	await _go("sundown", "center")
	await _wait(1.5)
	_step("sheriff", [])
	await Story.talk(world, _npc("sheriff"))
	await _go("route5", "south")
	await _wait(1.5)
	var hid := _bld("hideout")
	await _go(hid["interior"], "entry")
	await _wait(1.5)
	for n in world.npcs.values().duplicate():
		if n.get("bandit_boss", false):
			for b in GameState.party:
				b.heal_full()
			_step("bandit boss", [])
			await Story.talk(world, n)
	print("bandits_cleared ", GameState.flag("bandits_cleared"))
	await _go("route5", "south")
	await _wait(1.5)
	print("route5 gate tiles ", world.map["gate_tiles"].size())
	await _go("cogsworth", "center")
	await _wait(1.5)
	var ct := _bld("ceo_tower")
	for f in [1, 2, 3, 4]:
		await _go(MapLoader.floor_id(ct["interior"], f), "entry")
		await _wait(1.5)
		# people walk about their rooms, so go by who's there rather than where they stood
		for n2 in world.npcs.values().duplicate():
			if n2.has("robot_body") and not GameState.flag(n2["flag"]):
				for b in GameState.party:
					b.heal_full()
				await Story.talk(world, n2)
		print("floor ", f, " room ", world.map.get("room_key", "(not in the tower: " + world.map_id + ")"), " stairs ok: ", await Story.can_use_exit(world, {"to": MapLoader.floor_id(ct["interior"], f + 1)}))
	for b in GameState.party:
		b.heal_full()
	_step("ceo", [])
	await Story.talk(world, _npc("ceo"))
	print("ceo_defeated ", GameState.flag("ceo_defeated"), " shards ", GameState.shards)
	await Story.talk(world, _npc("freight_control"))
	await _wait(1.0)
	print("tower_cages_opened ", GameState.flag("tower_cages_opened"))
	await _go("vinehollow", "center")
	await _wait(1.5)
	_step("shaman", [])
	await Story.talk(world, _npc("shaman"))
	await _wait(1.5)
	await Story.talk(world, _npc("relic"))
	await _go("route8", "west")
	await _wait(1.5)
	await Story.talk(world, _npc("relic"))
	await _go("route9", "north")
	await _wait(1.5)
	print("route9 temple before ritual: ", not _bld("temple").is_empty())
	await Story.talk(world, _npc("relic"))
	await _go("vinehollow", "center")
	await _wait(1.5)
	_step("shrine ritual", [])
	await Story.talk(world, _npc("shrine"))
	await _go("route9", "north")
	await _wait(1.5)
	print("ritual_done ", GameState.flag("ritual_done"), " route9 temple now: ", not _bld("temple").is_empty())
	await _go("gravenmoor", "west")
	await _wait(2.0)
	print("ghost_merge ", GameState.flag("ghost_merge"))
	_step("gravedigger", [])
	await Story.talk(world, _npc("gravedigger"))
	GameState.party = []
	for r in [9, 27, 18, 33, 6, 24]:
		GameState.party.append(Beasts.create(r, 72))
	for n3 in world.npcs.values().duplicate():
		if n3.get("flag", "") == "tr_gravenmoor_gate":
			await Story.talk(world, n3)
	var cat := _bld("cathedral")
	await _go(cat["interior"], "entry")
	await _wait(1.5)
	_step("nyx", [])
	await Story.talk(world, _npc("nyx"))
	await _go(MapLoader.floor_id(cat["interior"], 3), "entry")
	await _wait(1.5)
	for b in GameState.party:
		b.heal_full()
	_step("finale", [])
	print("vexmora present: ", not _npc("vexmora").is_empty(), " room ", world.map.get("room_key", ""))
	await Story.talk(world, _npc("vexmora"))
	print("game_cleared=", GameState.flag("game_cleared"))
	_step("shield loss battle", [])
	GameState.party = [Beasts.create(0, 2)]
	GameState.max_shield = 1
	GameState.recharge_shield()
	await _go("route10", "west")
	await _wait(1.5)
	var r: String = await start_battle({"wild": true, "foes": [Beasts.create(21, 40)], "seed": 3})
	await _wait(2.0)
	print("hopeless battle -> ", r, "  now at ", world.map_id if world else "?", "  shield ", GameState.shield, "/", GameState.max_shield)
	_step("save/load", [])
	var n_before := GameState.all_beasts().size()
	await save_now()
	GameState.load_game(GameState.current_slot)
	print("save roundtrip beasts: ", n_before, " -> ", GameState.all_beasts().size(), " eggs ", GameState.eggs.size(), " shield ", GameState.max_shield)
	print("LOG TAIL:")
	for l in UI.auto_log.slice(maxi(0, UI.auto_log.size() - 12)):
		print("   ", l)
	print("FLOW TEST DONE")
	Engine.time_scale = 1.0


## The four-way walking test (--scene=walk4): prints each check and a count of problems at the end.
func _walk4_test() -> void:
	await _do_goto("tidewater", "center")
	await _wait(1.5)
	var w = world
	var bad := [0]
	# every frame: someone walking the grid is always on a tile's middle line across one axis or the other, with their
	# feet on the ground (on a terrace's level, along a ramp's slope; a porch's deck is stepped up onto)
	var watch := func():
		if not is_instance_valid(w) or not w.is_inside_tree():
			return
		var pos: Vector3 = w.player.position
		if absf(fposmod(pos.x, 1.0) - 0.5) > 0.01 and absf(fposmod(pos.z, 1.0) - 0.5) > 0.01:
			bad[0] += 1
			print("  OFF THE GRID at ", pos)
		var from := Vector2i(floori(w.move_from.x), floori(w.move_from.z))
		var porch: bool = w.ground_h.has(Vector2i(floori(pos.x), floori(pos.z))) or w.ground_h.has(w.player_pos) or w.ground_h.has(from)
		# (stepping between the grass pillow and a path, their feet are at one height or the other, or between)
		var to := Vector2i(floori(w.move_to.x), floori(w.move_to.z))
		var ground := Elev.height_at(w.map, pos.x, pos.z)
		var lifts := [w._grass_lift(Vector2i(floori(pos.x), floori(pos.z))), w._grass_lift(from), w._grass_lift(to)]
		var lo: float = ground + lifts.min()
		var hi: float = ground + lifts.max()
		if not porch and (pos.y < lo - 0.02 or pos.y > hi + 0.02):
			bad[0] += 1
			print("  OFF THE GROUND at %s (the ground is at %.2f)" % [pos, ground])
	get_tree().process_frame.connect(watch)
	# Find an open patch in the current town layout. Buildings and terraces have moved since the original test.
	var start := Vector2i(-1, -1)
	for y in range(2, int(w.map["h"]) - 5):
		for x in range(2, int(w.map["w"]) - 8):
			var p := Vector2i(x, y)
			var clear := true
			for dy in range(-2, 4):
				for dx in range(0, 8):
					if (dy < 0 and dx != 1) or (dy > 0 and dx > 4):
						continue
					var q := p + Vector2i(dx, dy)
					if not w._walkable(q) or not is_equal_approx(w._lift(q), w._lift(p)) or w.map["exits"].has(q):
						clear = false
			if clear:
				start = p
				break
		if start.x >= 0:
			break
	if start.x < 0:
		print("FAIL no open patch for four-way movement test")
		get_tree().process_frame.disconnect(watch)
		print("WALK TEST DONE: 1 problem(s)")
		return
	var origin := start
	w.player_pos = start
	w.player.position = w.tile_pos(start)
	var check := func(what: String, want: Vector2i) -> void:
		# (the world sees a key a frame after it's pressed)
		await get_tree().process_frame
		await get_tree().process_frame
		for i in 100:
			if not w.moving:
				break
			await get_tree().process_frame
		var at: Vector2i = w.player_pos
		var centred: bool = not w.moving and (w.player.position as Vector3).is_equal_approx(w.tile_pos(at))
		var four: bool = absi(w.facing.x) + absi(w.facing.y) == 1
		var ok: bool = centred and four and (want.x == -999 or at == want)
		if not ok:
			bad[0] += 1
		print("%s %s: at %s%s, facing %s, on the tile's centre %s" % ["ok  " if ok else "FAIL", what, at, "" if want.x == -999 or at == want else " (wanted %s)" % want, w.facing, centred])
	# two keys pressed together: one of the four ways, never a diagonal
	Input.action_press("move_right")
	Input.action_press("move_down")
	await _wait(0.45)
	Input.action_release("move_right")
	Input.action_release("move_down")
	await check.call("keys right+down together", Vector2i(-999, -999))
	var p: Vector2i = w.player_pos
	var straight: bool = p.x == start.x or p.y == start.y
	if not straight:
		bad[0] += 1
	print("%s   ... walked straight from %s to %s" % ["ok  " if straight else "FAIL", start, p])
	# holding right, then down too: keep going right; let go of right: down
	w.player_pos = start
	w.player.position = w.tile_pos(start)
	Input.action_press("move_right")
	await _wait(0.25)
	Input.action_press("move_down")
	await _wait(0.4)
	var mid: Vector2i = w.player_pos
	var kept: bool = mid.y == start.y and mid.x > start.x
	if not kept:
		bad[0] += 1
	print("%s right held, then down too: still going right (at %s)" % ["ok  " if kept else "FAIL", mid])
	Input.action_release("move_right")
	await _wait(0.3)
	Input.action_release("move_down")
	await check.call("let go of right, down takes over", Vector2i(-999, -999))
	var turned: bool = w.player_pos.y > mid.y
	if not turned:
		bad[0] += 1
	print("%s   ... then went down (at %s)" % ["ok  " if turned else "FAIL", w.player_pos])
	# the briefest tap still makes one whole step
	w.player_pos = start
	w.player.position = w.tile_pos(start)
	await _press("move_right")
	await check.call("a one-frame tap right", start + Vector2i(1, 0))
	# a change of way part way through a step: the step finishes first
	start = w.player_pos
	Input.action_press("move_up")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release("move_up")
	Input.action_press("move_left")
	await _wait(0.05)
	Input.action_release("move_left")
	await check.call("up, switched to left mid-step", Vector2i(-999, -999))
	var finished: bool = w.player_pos.y == start.y - 1
	if not finished:
		bad[0] += 1
	print("%s   ... the step up finished first (at %s)" % ["ok  " if finished else "FAIL", w.player_pos])
	# the gamepad's d-pad
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_DPAD_DOWN
	jb.pressed = true
	Input.parse_input_event(jb)
	await _wait(0.3)
	var jb2 := InputEventJoypadButton.new()
	jb2.button_index = JOY_BUTTON_DPAD_DOWN
	Input.parse_input_event(jb2)
	await check.call("gamepad d-pad down", Vector2i(-999, -999))
	# A nearly cardinal stick push stays right; diagonals are covered by the controllers scenario.
	p = w.player_pos
	for ax in [[JOY_AXIS_LEFT_X, 0.8], [JOY_AXIS_LEFT_Y, 0.15]]:
		var jm := InputEventJoypadMotion.new()
		jm.axis = ax[0]
		jm.axis_value = ax[1]
		Input.parse_input_event(jm)
	await _wait(0.4)
	for ax in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var jm2 := InputEventJoypadMotion.new()
		jm2.axis = ax
		jm2.axis_value = 0.0
		Input.parse_input_event(jm2)
	await check.call("gamepad stick right and a little down", Vector2i(-999, -999))
	var stick_ok: bool = w.player_pos.y == p.y and w.player_pos.x > p.x
	if not stick_ok:
		bad[0] += 1
	print("%s   ... went right only (%s to %s)" % ["ok  " if stick_ok else "FAIL", p, w.player_pos])
	# B held: a run
	start = origin
	w.player_pos = start
	w.player.position = w.tile_pos(start)
	Input.action_press("run")
	Input.action_press("move_right")
	await _wait(0.2)
	var pace: float = w.move_speed
	Input.action_release("move_right")
	Input.action_release("run")
	await check.call("running right (pace %.1f)" % pace, Vector2i(-999, -999))
	if pace < 7.0:
		bad[0] += 1
		print("FAIL   ... B held should run")
	# the touch d-pad
	if UI.is_touch():
		var to_window := Vector2(get_window().size) / get_viewport().get_visible_rect().size
		var arm: float = UI.controls.ARM
		var right_btn: TouchScreenButton = UI.controls._buttons["right"]
		w.player_pos = start
		w.player.position = w.tile_pos(start)
		var at: Vector2 = right_btn.position + Vector2(arm, arm) / 2.0
		_touch(at * to_window, true)
		await _wait(0.35)
		_touch(at * to_window, false)
		await check.call("touch d-pad: right arm", Vector2i(-999, -999))
		w.player_pos = start + Vector2i.RIGHT
		w.player.position = w.tile_pos(w.player_pos)
		# a thumb on the corner between up and right holds just one of them
		var up_btn: TouchScreenButton = UI.controls._buttons["up"]
		var corner: Vector2 = up_btn.position + Vector2(arm + 4.0, arm - 4.0)
		_touch(corner * to_window, true)
		await get_tree().process_frame
		var both: bool = Input.is_action_pressed("move_up") and Input.is_action_pressed("move_right")
		var one: bool = Input.is_action_pressed("move_up") or Input.is_action_pressed("move_right")
		await _wait(0.3)
		_touch(corner * to_window, false)
		if both or not one:
			bad[0] += 1
		print("%s touch d-pad: a thumb between up and right holds one arrow (up %s, right %s)" % ["ok  " if one and not both else "FAIL",
			Input.is_action_pressed("move_up"), Input.is_action_pressed("move_right")])
		await check.call("   ... and walks one way", Vector2i(-999, -999))
	# tap to walk, a few tiles away round a corner
	w.player_pos = start
	w.player.position = w.tile_pos(start)
	await _wait(0.2)
	var goal := start + Vector2i(3, 2)
	w.tap_at(w.cam.unproject_position(w.tile_pos(goal)))
	for i in 60:
		await _wait(0.1)
		if w._path.is_empty() and not w.moving:
			break
	await check.call("tap to walk to %s" % goal, goal)
	# a porch's raised deck: walk up onto it and off again
	var decks: Array = w.ground_h.keys().filter(func(t): return float(w.ground_h[t]) > 0.0 and w._walkable(t))
	if decks.is_empty():
		print("(no raised porch on this map)")
	else:
		var deck: Vector2i = decks[0]
		await _walk_test([deck])
		await check.call("onto a porch deck at height %.2f" % float(w.ground_h[deck]), deck)
		var y_ok: bool = is_equal_approx(w.player.position.y, w._lift(deck) + float(w.ground_h[deck]))
		if not y_ok:
			bad[0] += 1
		print("%s   ... standing on the deck (y %.2f)" % ["ok  " if y_ok else "FAIL", w.player.position.y])
		await _walk_test([deck + Vector2i(0, 2)])
		await check.call("off the deck again", deck + Vector2i(0, 2))
	# Use the authored cliffs and ramps, rather than coordinates from the former beach layout.
	var reachable: Dictionary = w._reachable(w.map["spawns"]["start"])
	var edge := Vector2i(-1, -1)
	var cliff_dir := Vector2i.ZERO
	var top := Vector2i(-1, -1)
	var downhill := Vector2i.ZERO
	var ramp_steps := 0
	var beside := Vector2i(-1, -1)
	var side_dir := Vector2i.ZERO
	for terrain_tile: Vector2i in reachable:
		if not w._walkable(terrain_tile):
			continue
		for d: Vector2i in w.FOUR_WAYS:
			var q := terrain_tile + d
			if edge.x < 0 and reachable.has(q) and w._walkable(q) and w._lift(terrain_tile) > w._lift(q) and not Elev.joined(w.map, terrain_tile, q):
				edge = terrain_tile
				cliff_dir = d
		var up := Elev.ramp_dir(w.map, terrain_tile)
		if top.x >= 0 or up == Vector2i.ZERO or Elev.ramp_dir(w.map, terrain_tile + up) != Vector2i.ZERO or not w._walkable(terrain_tile + up):
			continue
		var count := 1
		while Elev.ramp_dir(w.map, terrain_tile - up * count) == up:
			count += 1
		if not w._walkable(terrain_tile - up * count):
			continue
		var side := Vector2i(-up.y, up.x)
		for sign_n in [-1, 1]:
			var at: Vector2i = terrain_tile + side * sign_n
			if not w._walkable(at) or w._can_step(at, terrain_tile):
				continue
			top = terrain_tile + up
			downhill = -up
			ramp_steps = count + 1
			beside = at
			side_dir = -side * sign_n
			break
	if edge.x < 0 or top.x < 0:
		print("FAIL no accessible cliff/ramp fixture in the town")
		bad[0] += 1
		get_tree().process_frame.disconnect(watch)
		print("WALK TEST DONE: %d problem(s)" % bad[0])
		return
	var actions := {Vector2i.UP: "move_up", Vector2i.DOWN: "move_down", Vector2i.LEFT: "move_left", Vector2i.RIGHT: "move_right"}
	w.player_pos = edge
	w.player.position = w.tile_pos(edge)
	await _press(actions[cliff_dir])
	await check.call("at the cliff's edge: no step", edge)
	w.player_pos = beside
	w.player.position = w.tile_pos(beside)
	await _press(actions[side_dir])
	await check.call("onto a ramp from its side: no step", beside)
	w.player_pos = top
	w.player.position = w.tile_pos(top)
	for i in ramp_steps:
		await _press(actions[downhill])
		await check.call("down the ramp, step %d" % (i + 1), top + downhill * (i + 1))
	var low: bool = w.player.position.y < w.tile_pos(top).y and w.player.position.is_equal_approx(w.tile_pos(top + downhill * ramp_steps))
	if not low:
		bad[0] += 1
	print("%s   ... from the upper path (y %.2f) to the lower path (y %.2f)" % ["ok  " if low else "FAIL", w.tile_pos(top).y, w.player.position.y])
	# A tap below a cliff walks round by the actual ramps.
	w.player_pos = edge
	w.player.position = w.tile_pos(edge)
	await _wait(0.3)
	var sand := edge + cliff_dir
	w.tap_at(w.cam.unproject_position(w.tile_pos(sand)))
	for i in 80:
		await _wait(0.1)
		if w._path.is_empty() and not w.moving:
			break
	await check.call("tap below the cliff: down a ramp to it", sand)
	get_tree().process_frame.disconnect(watch)
	print("WALK TEST DONE: %d problem(s)" % bad[0])


## A finger touching (or lifting off) the screen at `at` (window pixels).
func _touch(at: Vector2, down: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.pressed = down
	t.position = at
	Input.parse_input_event(t)


func _battle_choice_input(device: String, accept: bool) -> void:
	for pressed in [true, false]:
		var event: InputEvent
		match device:
			"touch":
				var tap := InputEventScreenTouch.new()
				tap.position = UI.controls.button_rect("a" if accept else "b").get_center() * Vector2(get_window().size) / get_viewport().get_visible_rect().size
				tap.pressed = pressed
				event = tap
			"gamepad":
				var pad := InputEventJoypadButton.new()
				pad.button_index = JOY_BUTTON_A if accept else JOY_BUTTON_B
				pad.pressed = pressed
				event = pad
			_:
				var key := InputEventKey.new()
				key.physical_keycode = KEY_A if accept else KEY_S
				key.pressed = pressed
				event = key
		Input.parse_input_event(event)
		await get_tree().process_frame
	await _wait(0.12)


## --scene=battlecmd: a trainer battle's command panel played with the keys and a touch A, your fire beasts on the
## ring's fire side (top corner, middle) and an air one on its fire / air corner, and the ring last turned to the air
## side: the battle turns it round to a side with a beast standing in its middle; one tap of A confirms once; your
## own action, then each beast from the top, has its move and then its target confirmed (one target still has it
## picked out by its arrow; a move that hits them all shows an arrow on each); ▲ on your own bar turns the ring;
## Move's rules (the beast in the middle can't leave it, a corner beast steps into a fallen one's place or over to
## another side, which then faces the foe; one beast moves each round); and with everyone facing the foe down, the
## ring turns by itself. --stop=trainer|target|all|move stops at that moment (for --shot). Prints "BATTLE COMMANDS DONE: n".
func _battlecmd_test() -> void:
	Engine.time_scale = 2.0
	await _do_goto("route1", "west")
	await _wait(1.5)
	var bad := [0]
	var check := func(ok: bool, what: String) -> void:
		if not ok:
			bad[0] += 1
		print("%s %s" % ["ok  " if ok else "FAIL", what])
	var stop := String(_test.get("stop", ""))
	var fire_a := Beasts.create(0, 20)
	var fire_b := Beasts.create(3, 20)
	var air_c := Beasts.create(30, 20)
	var water := Beasts.create(24, 20)
	fire_b.moves.append("fire_spin")
	# (sturdy, so none of them falls by chance before the test downs it)
	for b in [fire_a, fire_b, air_c]:
		b.base["hp"] = float(b.base["hp"]) * 4.0
		b.hp = b.max_hp()
	GameState.beast_slots = 4
	GameState.party = [fire_a, fire_b, air_c, water]
	fire_a.slot = 7
	fire_b.slot = 0
	air_c.slot = 1
	water.slot = 4
	water.hp = 0
	GameState.storage = []
	GameState.ring_side = 1
	GameState.max_shield = 4
	GameState.shield = 4
	var foes := [Beasts.create(12, 20), Beasts.create(15, 20)]
	if _test.has("foes"):
		# --foes=30,0: other races to aim at (an air and a fire beast: one weak to your fire side's moves, one resisting)
		foes = Array(String(_test["foes"]).split(",")).map(func(r): return Beasts.create(int(r), 20))
	if _test.has("stage_map"):
		GameState.map_id = String(_test["stage_map"])
	start_battle({"wild": _test.get("wild", "0") == "1", "foes": foes,
		"arena": _test.get("arena", "0") == "1", "fishing": _test.get("fishing", "0") == "1",
		"trainer": {"name": "Tess", "cls": "Tester", "team": []}, "seed": 7})
	var bt: Node = null
	var heal_foes := [true]
	var panel := func():
		# the next command panel, with the foes healed (so the test's battle lasts)
		for i in 3000:
			var top = UI.stack.back() if not UI.stack.is_empty() else null
			if top != null and top.get_script() == load(PANEL_PATH) and not top.closed:
				for f in foes:
					if heal_foes[0]:
						f.hp = f.max_hp()
				return top
			await get_tree().process_frame
		return null
	var key := func(a: String) -> void:
		await _press(a)
		await _wait(0.12)
	var opt_to := func(p, id: String, move := "") -> void:
		# ◄ ► round the focused bar to an option
		for i in 12:
			var o: Dictionary = p.rows[p.focus]["options"][int(p.rows[p.focus].get("sel", 0))]
			if String(o.get("id", "")) == id and (move == "" or String(o.get("move", "")) == move):
				return
			await key.call("ui_right")
	var p = await panel.call()
	for c in view.get_children():
		if c.get_script() == load(BATTLE_PATH):
			bt = c
	check.call(p != null and bt != null, "the command panel opens")
	if p == null:
		print("BATTLE COMMANDS DONE: %d problem(s)" % bad[0])
		return
	check.call(bt.ally_side == 0, "the ring last faced the air side (nobody in its middle): it starts turned to the %s side" % Ring.side_element(bt.ally_side))
	check.call(bt._selected_refs == ["trainer_self"] and bt.floating.actor == "trainer_self", "only the trainer is outlined while choosing their action")
	check.call(bt.floating.action_rect.size.y >= UIKit.row_h(), "floating action respects the input target minimum")
	check.call(is_zero_approx(bt._beast_crit_chance(0.51, 0.0)) and is_equal_approx(bt._beast_crit_chance(0.5, 0.0), 0.05)
		and is_equal_approx(bt._beast_crit_chance(0.375, 0.0), 0.10) and is_equal_approx(bt._beast_crit_chance(0.25, 0.0), 0.15)
		and is_equal_approx(bt._beast_crit_chance(0.125, 0.0), 0.225) and is_equal_approx(bt._beast_crit_chance(0.0, 0.0), 0.30)
		and is_equal_approx(bt._beast_crit_chance(0.75, 0.20), 0.20), "beast critical chance follows the HP curve and adds move bonuses")
	var icon_groups := {}
	for r in p.rows:
		var options: Array = r["options"].duplicate()
		for root in r["options"]:
			options.append_array(root.get("choices", []))
		for o in options:
			if String(o.get("label", "")) != "":
				icon_groups[String(o["label"])] = ActionIcons.group(String(o.get("icon", ""))) if String(o.get("icon", "")) != "" else "none"
	check.call(not icon_groups.values().has("none") and icon_groups.get("Slingshot", "") == "attack" and icon_groups.get("Watch", "") == "support"
		and icon_groups.get("Defend", "") == "support" and icon_groups.get("Ember", "element") == "element" and icon_groups.get("Tackle", "attack") == "attack",
		"every action has an icon: elemental attacks by element, plain attacks grey, the rest navy (%s)" % str(icon_groups))
	check.call(bt.pads["ally"][2].get_meta("sigil").albedo_color.r < 0.5, "empty 3D pads stay visibly dim")
	if String(_test.get("scene", "")) in ["battle-focus", "battle-redirect"]:
		return # this focused fixture starts at command selection; battlecmd covers the caption and picker checks below
	if _test.get("scene", "") == "battlecmd":
		# AUTO (battle.gd _beasts_auto): with the Codex's tips on, it fills in every standing beast's move and target;
		# off (or with its tips off) the beasts wait for you.
		var flags_was := [GameState.flag("has_codex"), GameState.flag("codex_off"), GameState.flag("codex_auto")]
		GameState.set_flag("has_codex")
		GameState.set_flag("codex_off", false)
		GameState.set_flag("codex_auto")
		var arows: Array = bt._panel_rows()
		var abeasts: Array = arows.slice(1).filter(func(r): return r.get("status", "") == "")
		check.call(not abeasts.is_empty() and abeasts.all(func(r): return r.get("done", false) and r.has("act")), "AUTO chooses every standing beast's move")
		var aacts: Array = bt._acts_from_rows(arows)
		check.call(aacts.size() == abeasts.size() + 1 and aacts.slice(1).all(func(a): return String(a.get("type", "")) in ["move", "defend"]), "AUTO's choices become the beasts' actions (%s)" % str(aacts.map(func(a): return a.get("type", ""))))
		GameState.set_flag("codex_off", true)
		check.call(bt._panel_rows().slice(1).all(func(r): return not r.get("done", false)), "with the Codex's tips off there's no AUTO")
		GameState.set_flag("codex_off", false)
		bt._auto_battle = "off"
		check.call(not bt._beasts_auto(), "AUTO can be switched off for one battle")
		bt._auto_battle = ""
		# each beast's AUTO plan: a healer heals a hurt ally and attacks when nobody's hurt; Save MP picks free moves
		var ab = abeasts[0]["beast"]
		var plan_was: String = ab.auto_plan
		var amoves: Array = bt._usable_moves(ab)
		var aheal := ""
		for mv in amoves:
			if String(bt.MoveDB.get_move(mv)["kind"]) == "heal" and bt.MoveDB.mp_cost(mv) <= ab.mp:
				aheal = mv
		ab.auto_plan = "heal"
		if aheal != "":
			var hp_was: int = ab.hp
			ab.hp = maxi(1, ab.max_hp() / 4)
			check.call(String(bt._ai_choose(ab, true).get("move", "")) == aheal, "AUTO Healing heals a hurt beast")
			ab.hp = hp_was
		ab.hp = ab.max_hp()
		var full: Dictionary = bt._ai_choose(ab, true)
		check.call(String(full.get("type", "")) != "move" or String(bt.MoveDB.get_move(String(full["move"]))["kind"]) == "attack", "AUTO Healing attacks when nobody needs healing")
		ab.auto_plan = "conserve"
		var cheap: Dictionary = bt._ai_choose(ab, true)
		check.call(String(cheap.get("type", "")) != "move" or String(bt.MoveDB.get_move(String(cheap["move"]))["kind"]) == "attack", "AUTO Save MP attacks")
		ab.auto_plan = plan_was
		GameState.set_flag("has_codex", flags_was[0])
		GameState.set_flag("codex_off", flags_was[1])
		GameState.set_flag("codex_auto", flags_was[2])
		bt._rows_now = p.rows
		# Elemental attacks (spell_db.gd): no Attack submenu. The named weapon aims straight away, and each learned
		# elemental attack sits right after it on the main bar and aims straight away too; a spell spends the hero's MP
		# and hits with its element, never critically.
		check.call(bt._weapon_options().size() == 1, "before any spell the trainer has just the weapon")
		for device in ["keyboard", "gamepad", "touch"]:
			await _battle_choice_input(device, true)
			check.call(p.picking and not p.rows[0].has("attack_parent"), "%s aims directly before spell unlock" % device)
			await _battle_choice_input(device, false)
			check.call(not p.picking and p.focus == 0, "%s cancels weapon aim" % device)
		GameState.learn_spell("water")
		# (no element's magic without its stone, GameState.has_stone: the Temple of Tides hands over the Water Stone)
		GameState.receive_item("water_stone")
		var wopts: Array = bt._weapon_options()
		var wlabels: Array = wopts.map(func(o): return String(o["label"]))
		check.call(wlabels == ["Slingshot", "Water Shot"] if GameState.weapons()[0] == "slingshot" else wlabels.size() == 2 and wlabels[0] == ItemDB.item_name(GameState.weapons()[0]),
			"after Water the weapon's plain shot comes first, then its elemental attack, both on the main bar (%s)" % str(wlabels))
		check.call(wopts.all(func(o): return not o.has("choices")), "no weapon option opens a submenu")
		# Put the new loadout's elemental attack on the live command panel, just after the weapon.
		var weapon_row: Dictionary = p.rows[0]
		var weapon_index: int = weapon_row["options"].find_custom(func(o): return o["id"] == "weapon")
		weapon_row["options"].insert(weapon_index + 1, wopts[1])
		weapon_row["sel"] = weapon_index + 1
		p._redraw()
		for device in ["keyboard", "gamepad", "touch"]:
			await _battle_choice_input(device, true)
			check.call(p.picking and not weapon_row.has("attack_parent"), "%s aims an elemental attack straight from the main bar" % device)
			await _battle_choice_input(device, false)
			check.call(not p.picking and weapon_row["options"][weapon_row["sel"]]["label"] == wopts[1]["label"], "%s cancels back to the elemental attack" % device)
		weapon_row["options"].remove_at(weapon_index + 1)
		weapon_row["sel"] = weapon_index
		p._redraw()
		var mp_was: int = GameState.trainer_mp
		var foe_hp: int = foes[0].hp
		var stages: Dictionary = bt._st(foes[0])["stages"]
		var evasion: int = stages["eva"]
		stages["eva"] = -6
		await bt._do_weapon({"weapon": GameState.weapons()[0], "spell": "water", "target": foes[0]})
		stages["eva"] = evasion
		check.call(GameState.trainer_mp == mp_was - bt.SpellDB.mp_cost("water"), "an elemental attack spends its MP (%d -> %d)" % [mp_was, GameState.trainer_mp])
		check.call(foes[0].hp < foe_hp, "the elemental attack lands through the weapon")
		GameState.trainer_mp = 0
		var low: Dictionary = bt._weapon_options()[1]
		check.call(low.get("disabled", false) and not bt._weapon_options()[0].get("disabled", false), "short of MP the spell is greyed out and the plain shot stays free")
		var after_hit: int = foes[0].hp
		await bt._do_weapon({"weapon": GameState.weapons()[0], "spell": "water", "target": foes[0]})
		check.call(foes[0].hp == after_hit and GameState.trainer_mp == 0, "a spell without MP does not turn into a Basic attack")
		GameState.receive_item("spirit_drop")
		await bt._do_item({"item": "spirit_drop", "target": "trainer_self"})
		check.call(GameState.trainer_mp == mini(15, GameState.trainer_max_mp()), "a battle item can restore the trainer's MP from zero")
		foes[0].hp = foe_hp
		GameState.known_spells = []
		GameState.trainer_mp = 0
		GameState.set_flag("trainer_mp_unlocked", false)
		GameState.set_flag("learned_water", false)
		bt._refresh()
	# The top bar resolves the subject: your side's icon in the right slot, the other side's in the left, the unused
	# slot keeping its space; centred, clear of the foe's grid, wrapping long messages.
	var tb = UI.top_bar
	check.call(tb.visible and tb.battle and tb.left_icon.visible and tb.right_icon.visible, "the top bar stays up through the battle with both icon slots")
	check.call(bt.floating.menu_rect.position.y >= tb.get_global_rect().end.y, "the floating menu leaves the top bar clear")
	bt._show_option({}, {})
	bt._commanding = false
	bt._select_hud_actor(null)
	bt._caption("%s used Ember!" % fire_a.nickname, fire_a)
	await _wait(0.12)
	check.call(tb.right_icon.texture == PixelArt.beast_texture(fire_a.genes) and tb.left_icon.texture == null, "move messages show the acting beast's icon (your side: on the right)")
	check.call(absf(tb.get_global_rect().get_center().x - bt.hud.get_viewport_rect().size.x * 0.5) < 1.0, "battle message is centred on the screen")
	check.call(tb.right_icon.position.x > tb.label.get_parent().position.x, "player beast avatar is to the right of the report")
	var text_x: float = tb.label.get_global_rect().position.x
	if stop == "message":
		return
	bt._caption("%s fires the slingshot!" % GameState.player_name)
	check.call(tb.right_icon.texture == bt._speaker_icons["trainer_self"], "trainer messages show the trainer's portrait")
	await _wait(0.12)
	if stop == "trainer-message":
		return
	bt._caption("Tess plays a song!")
	check.call(tb.left_icon.texture == bt._speaker_icons["foe_trainer"] and tb.right_icon.texture == null, "rival messages use the rival's portrait, on the left")
	await _wait(0.12)
	check.call(tb.left_icon.get_global_rect().end.x <= tb.label.get_global_rect().position.x, "enemy trainer portrait is to the left of the report")
	if stop == "enemy-trainer-message":
		return
	await bt._deal(fire_a, foes[0], {"dmg": 1, "eff": 2.0, "crit": false, "pierce": false})
	check.call(tb.label.text == "Extra effective!" and tb.left_icon.texture == PixelArt.beast_texture(foes[0].genes), "effective hit shows a short message and the affected beast")
	check.call(tb.left_icon.get_global_rect().end.x <= tb.label.get_global_rect().position.x, "enemy beast avatar is to the left of the report")
	if stop == "effective":
		return
	await bt._deal(fire_a, foes[0], {"dmg": 1, "eff": 0.5, "crit": false, "pierce": false})
	check.call(tb.label.text == "%s is resistant." % foes[0].nickname, "resisted hit names its target")
	if stop == "resistant":
		return
	await bt._deal(fire_a, foes[0], {"dmg": 1, "eff": 1.0, "crit": false, "pierce": false})
	check.call(tb.label.text == "%s is resistant." % foes[0].nickname, "neutral damage adds no effectiveness message")
	bt._caption("Ember!")
	await _wait(0.12)
	var short_w: float = tb.size.x
	bt._caption("%s used Ember!" % fire_a.nickname, fire_a)
	await _wait(0.12)
	check.call(tb.size.x > short_w, "the bar grows with its text")
	bt._caption("%s recovered 999 HP and is ready to fight again, standing tall on the sand!" % foes[0].nickname, foes[0])
	await _wait(0.12)
	var safe_left: float = UIKit.safe_rect(bt.hud).position.x
	check.call(tb.size.x <= bt._bar_width() + 1.0 and tb.get_global_rect().position.x >= safe_left and tb.get_global_rect().encloses(tb.label.get_global_rect()),
		"long messages wrap inside the safe top bar")
	check.call(tb.label.get_line_count() >= 2, "a long message wraps onto a second line")
	if stop == "long-message":
		return
	# Items and songs use the same arrow-only picker, including cancellation and direct grid taps.
	var picked := []
	var choose := func(): picked.append(await bt._choose_target(foes, "Target"))
	choose.call()
	await _wait(0.12)
	check.call(UI.stack.back() != p and bt._target_refs.size() == 1 and not bt.floating.menu_rect.has_area(), "item and song targets use arrows without a HUD box")
	await key.call("ui_cancel")
	check.call(picked == [null] and UI.stack.back() == p, "B cancels the item or song target picker")
	picked.clear()
	choose.call()
	await _wait(0.12)
	await key.call("ui_right")
	await _tap_at(bt.screen_anchor(foes[1], 0.5))
	check.call(picked.is_empty(), "a first tap on the selected 3D target only aims")
	await _tap_at(bt.screen_anchor(foes[1], 0.5))
	check.call(picked == [foes[1]] and UI.stack.back() == p, "item target supports keyboard navigation and tap confirmation")
	bt._caption("")
	bt._commanding = true
	p._point_row()
	p._redraw()
	if stop == "trainer":
		return
	await _tap_at(bt.floating.action_rect.get_center())
	check.call(p.picking and not p.rows[0].has("attack_parent") and not p.rows[0].get("done", false),
		"a tap on Slingshot goes directly to aiming without confirming")
	await key.call("ui_cancel")
	check.call(bt.find_children("*", "Label3D", true, false).all(func(label): return label.text != "▼"), "no floating triangle is created")
	# One touch A goes straight to the equipped weapon's target selection.
	UI.controls._send("a", true)
	await get_tree().process_frame
	UI.controls._send("a", false)
	await _wait(0.2)
	check.call(p.picking and p.focus == 0 and not p.rows[0].get("done", false), "one press on Slingshot aims without confirming")
	check.call(bt.floating.aiming and bt.floating.actor == "trainer_self" and bt._target_refs.size() == 1 and bt.floating.tag_rects.has(bt._target_refs[0]) and bt._aim_from == "trainer_self" and bt.aim_mesh.mesh.get_surface_count() > 0, "targeting keeps the trainer's bar, gives the target a bar and draws an arch from the trainer")
	await key.call("ui_accept")
	check.call(p.rows[0].get("done", false) and p.focus == 1 and not p.picking, "A confirms the target: on to the top beast (focus %d)" % p.focus)
	# the top beast: a one-target move (Bite; at Lv 20 its first move is Fire Spin, which hits all), then its target
	if _test.get("scene", "") == "battlecmd":
		# no Attack submenu: every move sits on the beast's main bar, plain attacks, then elemental ones, then support
		var rank := func(o: Dictionary) -> int:
			if String(o.get("id", "")) != "move":
				return 3
			var m: Dictionary = bt.MoveDB.get_move(String(o["move"]))
			return (0 if String(m["el"]) == "neutral" else 1) if String(m["kind"]) == "attack" else 2
		var ranks: Array = (p.rows[1]["options"] as Array).map(func(o): return rank.call(o))
		var sorted_ranks: Array = ranks.duplicate()
		sorted_ranks.sort()
		check.call(ranks == sorted_ranks and ranks[0] == 0 and p.rows[1]["options"].all(func(o): return not o.has("choices")),
			"beast moves come first on the main bar, the plain attack leading (%s)" % str((p.rows[1]["options"] as Array).map(func(o): return String(o.get("label", "")))))
	await opt_to.call(p, "move", "bite")
	await key.call("ui_accept")
	check.call(p.picking and p.focus == 1 and not p.rows[1].get("done", false), "the top beast's move needs its target before it's set")
	await _wait(0.1)
	check.call(bt.floating.aiming and is_same(bt.floating.actor, fire_a) and bt._target_refs.size() == 1 and bt._aim_from == fire_a and bt.aim_mesh.mesh.get_surface_count() > 0, "a beast's arch starts at that beast, whose bar names the target (%d target(s))" % bt._target_refs.size())
	var first_target = bt._target_refs[0]
	await key.call("ui_right")
	check.call(bt._target_refs.size() == 1 and bt._target_refs[0] != first_target, "► moves the arrow to the other foe")
	if stop in ["target", "arc"]:
		return
	await key.call("ui_cancel")
	check.call(not p.picking and bt.floating.menu_rect.has_area() and bt._target_refs.is_empty(), "B returns to move info and clears target arrows")
	await key.call("ui_accept")
	var row: Dictionary = p.rows[p.focus]
	var other := posmod(int(row["target_sel"]) + 1, row["targets"].size())
	var target_ref = row["targets"][other]["ref"]
	var at: Vector2 = bt.screen_anchor(target_ref, 0.5)
	await _tap_at(at)
	check.call(p.picking and int(row["target_sel"]) == other, "tap another 3D foe aims without confirming")
	await _tap_at(bt.screen_anchor(target_ref, 0.5))
	check.call(p.focus == 2 and row.get("done", false), "second tap confirms that target once")
	check.call(p.rows[1].get("done", false) and p.focus == 2 and not p.rows[2].get("done", false), "A: the top beast is set, on to the middle one (the round waits)")
	# the middle beast: Move is out (it guards you); Fire Spin hits them all
	var shift: Dictionary = {}
	for o in p.rows[2]["options"]:
		if o.get("id", "") == "shift":
			shift = o
	check.call(not shift.is_empty() and shift.get("disabled", false), "the beast in the middle can't Move: \"%s\"" % shift.get("desc", ""))
	await opt_to.call(p, "move", "fire_spin")
	await key.call("ui_accept")
	check.call(p.picking and p.rows[2].get("target_all", false) and bt.floating.aiming and bt.floating.tag_rects.size() == 2 and bt._target_refs.size() == 2 and bt._aim_from == fire_b and bt.aim_mesh.mesh.get_surface_count() > 0, "Fire Spin draws arches from its attacker to both foes")
	for f in bt._target_refs:
		var eff := Elements.multiplier("fire", bt._guard_el(f))
		check.call(bt.target_mark(f) == ("weak" if eff > 1.0 else ("resist" if eff < 1.0 else "")) and bt.floating._bars.any(func(b): return is_same(b["ref"], f) and b["mark"] == bt.target_mark(f)),
			"%s's bar shows how Fire Spin meets it: '%s'" % [f.nickname, bt.target_mark(f)])
	if stop == "all":
		return
	await key.call("ui_left")
	check.call(bt._target_refs.size() == 2, "◄ doesn't pick one out of a move that hits them all")
	await key.call("ui_accept")
	check.call(p.rows[2].get("done", false) and p.focus == 3, "A: on to the bottom beast")
	await opt_to.call(p, "move")
	await key.call("ui_accept")
	await key.call("ui_accept")
	# the middle beast falls before the round is over (as if knocked out), for round two
	fire_b.hp = 0
	p = await panel.call()
	check.call(p != null and bt.round_no == 2, "after the bottom beast's target, the round played out (now round %d)" % bt.round_no)
	check.call(bt.camera_home_at_turn, "round two's choices open only once the camera is back on its resting view")
	if p == null:
		print("BATTLE COMMANDS DONE: %d problem(s)" % bad[0])
		return
	fire_a.hp = fire_a.max_hp()
	air_c.hp = air_c.max_hp()
	# a panel reopened on a fallen beast's row (after Items, Flute, Summon or Run) moves on to the next that can act
	var probe: Control = load(PANEL_PATH).new().setup([{"kind": "trainer", "done": true}, {"kind": "beast", "status": "down"},
		{"kind": "beast", "status": ""}], {}, 1, Callable(), {})
	check.call(probe.focus == 2, "a fainted beast never gets a turn: the panel skips its row (focus %d)" % probe.focus)
	probe.free()
	# round two: Watch, then ▲ on your own bar turns the ring
	await opt_to.call(p, "watch")
	await key.call("ui_accept")
	var side_was: int = bt.ally_side
	await key.call("ui_up")
	p = await panel.call()
	check.call(bt.ally_side != side_was, "▲ on your own bar turns the ring (%s side now)" % Ring.side_element(bt.ally_side))
	# and round to the fire side again: ▼ past the bottom beast
	for i in 4:
		if bt.ally_side == 0:
			break
		while p.focus < p.rows.size() - 1 and p._next_beast(p.focus, 1) > 0:
			await key.call("ui_down")
		await key.call("ui_down")
		p = await panel.call()
	check.call(bt.ally_side == 0, "▼ past the bottom beast turns it back to the fire side")
	# Move: the air beast on the fire / air corner may step to the air side's middle, or its corner
	var air_row := -1
	var fire_row := -1
	for i in p.rows.size():
		if p.rows[i].get("beast", null) == air_c:
			air_row = i
		if p.rows[i].get("beast", null) == fire_a:
			fire_row = i
	var spots: Array = bt._shift_spots(air_c)
	check.call(spots.has(2) and not spots.has(0), "%s may Move to %s (not the fire side's middle)" % [air_c.nickname, spots.map(func(k): return Ring.slot_name(k))])
	check.call(bt._shift_spots(fire_a) == [0], "%s may Move into the fallen middle beast's place: %s" % [fire_a.nickname, bt._shift_spots(fire_a).map(func(k): return Ring.slot_name(k))])
	while p.focus != air_row:
		await key.call("ui_down" if p.focus < air_row else "ui_up")
	await opt_to.call(p, "shift")
	await key.call("ui_accept")
	check.call(p.picking and String(p.rows[air_row].get("pick_kind", "")) == "slot", "Move picks a slot")
	var first_slot: int = int(p.rows[air_row]["targets"][int(p.rows[air_row]["target_sel"])]["ref"])
	await key.call("ui_down")
	var second_slot: int = int(p.rows[air_row]["targets"][int(p.rows[air_row]["target_sel"])]["ref"])
	check.call(spots.size() < 2 or first_slot != second_slot, "▼ goes on to the next slot (%s, then %s)" % [Ring.slot_name(first_slot), Ring.slot_name(second_slot)])
	while int(p.rows[air_row]["targets"][int(p.rows[air_row]["target_sel"])]["ref"]) != 2:
		await key.call("ui_down")
	if stop == "move":
		return
	await _tap_at(bt.screen_anchor(2, 0.0))
	check.call(p.picking and not p.rows[air_row].get("done", false), "first tap on a legal 3D pad only aims")
	await _tap_at(bt.screen_anchor(2, 0.0))
	check.call(p.rows[air_row].get("done", false), "A: %s will Move to the air side's middle" % air_c.nickname)
	# one beast moves each round
	while p.focus != fire_row:
		await key.call("ui_up" if p.focus > fire_row else "ui_down")
	await opt_to.call(p, "shift")
	await key.call("ui_accept")
	check.call(not p.picking and not p.rows[fire_row].get("done", false), "a second beast can't Move the same round")
	await opt_to.call(p, "move")
	await key.call("ui_accept")
	await key.call("ui_accept")
	for i in 20:
		if UI.stack.is_empty() or UI.stack.back() != p:
			break
		await key.call("ui_accept")
	p = await panel.call()
	check.call(air_c.slot == 2 and bt.ally_side == 1, "%s moved to the %s, and the air side faces the foe now (%s side)" % [air_c.nickname, Ring.slot_name(air_c.slot), Ring.side_element(bt.ally_side)])
	check.call(bt.pads["ally"][1].get_meta("sigil").albedo_color.r < 0.5, "Move dims the pad the beast left empty")
	# everyone facing the foe down: the ring turns by itself
	UI.stack.back().close({"kind": "go"})
	air_c.hp = 0
	p = await panel.call()
	check.call(p != null and bt.ally_side != 1 and Ring.side_alive(bt.ally_ring, bt.ally_side), "with everyone on the air side down, the ring turned by itself to the %s side" % Ring.side_element(bt.ally_side))
	# Tess's Move: her middle beast falls, and her corner beast steps into its place
	var mid_foe = bt.foe_ring.get(bt.foe_side * 2, null)
	var corner_foe = null
	for k in Ring.side_slots(bt.foe_side):
		var f = bt.foe_ring.get(k, null)
		if f != null and f != mid_foe and f.hp > 0:
			corner_foe = f
	check.call(mid_foe != null and corner_foe != null, "Tess's ring: %s in the middle, %s on a corner" % [mid_foe.nickname if mid_foe != null else "nobody", corner_foe.nickname if corner_foe != null else "nobody"])
	if mid_foe != null and corner_foe != null:
		mid_foe.hp = 0
		heal_foes[0] = false
		# your side braces (Defend, and you Watch), so nobody knocks the corner beast out first
		for r in p.rows:
			var want := "watch" if r["kind"] == "trainer" else "defend"
			for i in (r["options"] as Array).size():
				if String(r["options"][i].get("id", "")) == want:
					r["sel"] = i
			r["done"] = true
		p.close({"kind": "go"})
		p = await panel.call()
		var now_mid = bt.foe_ring.get(bt.foe_side * 2, null)
		check.call(now_mid == corner_foe and corner_foe.hp > 0 and not bt._side_open("foe"),
			"Tess's %s moved into the middle, covering her again (middle now: %s)" % [corner_foe.nickname, now_mid.nickname if now_mid != null else "nobody"])
	print("BATTLE COMMANDS DONE: %d problem(s)" % bad[0])


## --scene=ringedit: the ring editor (ring_editor.gd, GameState.ring_move): who may go where on the ring and in and out
## of storage, every lit cell agreeing with the rules, and taps (as a finger would) picking a beast up and putting it
## down. Prints each check and "RING EDIT DONE: n problem(s)".
func _ringedit_test() -> void:
	await _do_goto("tidewater", "center")
	await _wait(1.5)
	var bad := [0]
	var check := func(ok: bool, what: String) -> void:
		if not ok:
			bad[0] += 1
		print("%s %s" % ["ok  " if ok else "FAIL", what])
	# fire, water and air beasts on the ring (3 / 3), an earth and a second fire one in storage
	var fire := Beasts.create(0, 6)
	var water := Beasts.create(24, 6)
	var air := Beasts.create(30, 6)
	var earth := Beasts.create(12, 6)
	var fire2 := Beasts.create(3, 4)
	GameState.beast_slots = 3
	GameState.party = [fire, water, air]
	fire.slot = 0
	water.slot = 4
	air.slot = 2
	GameState.storage = [earth, fire2]
	GameState.ring_side = 0
	check.call(GameState.ring_move_reason(fire, {"slot": 4}) != "", "a fire beast can't stand on the water side: \"%s\"" % GameState.ring_move_reason(fire, {"slot": 4}))
	check.call(GameState.ring_move(fire, {"slot": 1}) == "" and fire.slot == 1, "fire to the empty fire / air corner")
	check.call(GameState.ring_move_reason(fire, {"slot": 2}) != "", "fire can't trade places with the air side's middle: \"%s\"" % GameState.ring_move_reason(fire, {"slot": 2}))
	check.call(GameState.ring_move_reason(air, {"slot": 1}) != "", "air can't trade places with fire on the fire / air corner, as fire can't stand on the air side: \"%s\"" % GameState.ring_move_reason(air, {"slot": 1}))
	check.call(GameState.ring_move_reason(earth, {"slot": 6}) != "", "a full ring takes no one from storage onto an empty slot: \"%s\"" % GameState.ring_move_reason(earth, {"slot": 6}))
	check.call(GameState.ring_move_reason(earth, {"slot": 4}) != "", "earth can't take the water side's middle")
	check.call(GameState.ring_move(fire2, {"slot": 1}) == "" and fire2.slot == 1 and GameState.storage.has(fire) and fire.slot == -1,
		"the stored fire beast trades places with the one on the corner")
	check.call(GameState.ring_move_reason(earth, {"slot": 2}) != "", "earth can't swap in for the air side's beast")
	check.call(GameState.ring_move(water, {"store": GameState.storage.size()}) == "" and GameState.storage.has(water) and GameState.party.size() == 2,
		"water into storage's empty cell")
	check.call(GameState.ring_move(earth, {"slot": 6}) == "" and earth.slot == 6, "now there's room: earth onto the earth side")
	check.call(GameState.ring_move(water, {"store": 0}) == "" and GameState.storage[0] == water, "storage reorders freely")
	GameState.ring_move(earth, {"store": GameState.storage.size()})
	GameState.ring_move(fire2, {"store": GameState.storage.size()})
	check.call(GameState.party.size() == 1 and GameState.ring_move_reason(air, {"store": GameState.storage.size()}) != "",
		"the last beast stays with you: \"%s\"" % GameState.ring_move_reason(air, {"store": GameState.storage.size()}))
	# back to fire, water and air on the ring, earth and fire2 in storage, for the screen
	for b in [fire, water]:
		GameState.ring_move(b, {"slot": 0 if b == fire else 4})
	# the editor: lit cells match the rules
	world.frozen = true
	var ed: Node = load("res://scripts/ui/ring_editor.gd").new()
	UI.push(ed)
	await _wait(0.6)
	var cell_of := func(dest: Dictionary):
		for c in ed.cells:
			if c.dest == dest:
				return c
		return null
	var tap := func(c) -> void:
		var at: Vector2 = (c as Control).get_global_rect().get_center()
		var vp := get_viewport()
		var px: Vector2 = vp.get_screen_transform() * vp.get_canvas_transform() * at
		for down in [true, false]:
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = down
			ev.position = px
			ev.global_position = px
			Input.parse_input_event(ev)
			await get_tree().process_frame
		await get_tree().process_frame
	await tap.call(cell_of.call({"slot": 0}))
	check.call(ed.picked == fire, "tapping the fire beast picks it up (picked: %s)" % (ed.picked.nickname if ed.picked != null else "none"))
	var lit := []
	var agree := true
	for c in ed.cells:
		var rule: bool = GameState.ring_move_reason(fire, c.dest) == "" and ed.beast_in(c.dest) != fire
		if ed.can_go(c.dest) != rule:
			agree = false
		if ed.can_go(c.dest):
			lit.append(c.dest)
	check.call(agree, "the lit cells are just the ones the rules allow: %s" % [lit])
	check.call(not ed.can_go({"slot": 4}) and not ed.can_go({"slot": 2}), "the water and air sides stay dark for a fire beast")
	await tap.call(cell_of.call({"slot": 4}))
	check.call(fire.slot == 0 and ed.picked == fire and ed.hint.text != "", "tapping a dark cell does nothing but say why: \"%s\"" % ed.hint.text)
	await tap.call(cell_of.call({"slot": 7}))
	check.call(fire.slot == 7 and ed.picked == null, "tapping a lit slot moves it there (now on the %s)" % Ring.slot_name(fire.slot))
	await tap.call(cell_of.call({"store": 1}))
	await tap.call(cell_of.call({"slot": 7}))
	check.call(fire2.slot == 7 and GameState.storage.has(fire), "a stored beast tapped onto an occupied slot trades places with it")
	await tap.call(cell_of.call({"slot": 7}))
	await tap.call(cell_of.call({"slot": 7}))
	check.call(ed.picked == null and fire2.slot == 7, "tapping the picked-up beast again puts it back down")
	# the d-pad stays on the editor's own cells and Done, even with something focusable behind it (the book's rows,
	# when it's opened from the Start book)
	var decoys := []
	for at in [Vector2(20, 300), Vector2(20, 640), Vector2(1100, 20), Vector2(600, 690)]:
		var decoy := Button.new()
		decoy.text = "behind"
		decoy.position = at
		decoy.size = Vector2(160, 56)
		ed.get_parent().add_child(decoy)
		ed.get_parent().move_child(decoy, ed.get_index())
		decoys.append(decoy)
	await get_tree().process_frame
	var mine: Array = ed.cells + [ed.done_button]
	var strays := []
	for c in mine:
		for act in ["ui_left", "ui_right", "ui_up", "ui_down"]:
			(c as Control).grab_focus()
			await get_tree().process_frame
			await _press(act)
			await get_tree().process_frame
			var f := get_viewport().gui_get_focus_owner()
			if not mine.has(f):
				strays.append("%s %s" % [(c as Control).get("dest") if c != ed.done_button else "Done", act])
	check.call(strays.is_empty(), "the d-pad never leaves the editor's cells and Done%s" % ("" if strays.is_empty() else ": " + ", ".join(strays)))
	# ...and reaches every one of them from the ring's first cell
	var seen := [mine[0]]
	var todo := [mine[0]]
	while not todo.is_empty():
		var c: Control = todo.pop_back()
		for side in ["focus_neighbor_left", "focus_neighbor_right", "focus_neighbor_top", "focus_neighbor_bottom"]:
			var n = c.get_node_or_null(c.get(side))
			if n != null and mine.has(n) and not seen.has(n):
				seen.append(n)
				todo.append(n)
	check.call(seen.size() == mine.size(), "the d-pad reaches all %d cells and Done (%d of %d reached)" % [mine.size() - 1, seen.size(), mine.size()])
	for decoy in decoys:
		decoy.queue_free()
	(cell_of.call({"slot": 0}) as Control).grab_focus()
	# for the screenshot: the air beast picked up
	await tap.call(cell_of.call({"slot": 2}))
	print("RING EDIT DONE: %d problem(s)" % bad[0])


## --scene=coaches: a new trainer (a Lv 1 hatchling, no flute, no lessons) walks the Coastal Path by tapped walks from
## Cocoon Cove to Bellerive, in and out of Youngster Kit's cabin and over his footbridge, then (with a flute) into
## Bellerive's arena. The path teachers and Rory stop you; Ondine waits for you to speak after you walk into the lobby.
func _coaches_test() -> void:
	Engine.time_scale = 8.0
	UI.auto = true
	autoplay = true
	GameState.party = [Beasts.create(0, 1)]
	GameState.storage = []
	GameState.fix_ring()
	GameState.ring_side = maxi(0, Ring.best_side(GameState.ring()))
	GameState.gear["flute"] = ""
	GameState.set_flag("tutorial_done", false)
	GameState.set_flag("has_codex", false)
	var bad := [0]
	var teachers: Array = Story.LESSON_TRAINERS + Story.ARENA_LESSONS
	# every frame: a lesson that's just been given, and where you were
	var given := []
	var watch := func():
		for t in teachers:
			if GameState.flag("lesson_" + String(t["lesson"])) and not given.has(t["lesson"]):
				given.append(t["lesson"])
				print("  %s %s stopped you (%s, at %s)" % [t["cls"], t["name"], world.map_id, world.player_pos])
	get_tree().process_frame.connect(watch)
	await _go("route1", "west")
	await _settle("route1")
	# along the trail (Youngster Kit stops you by the creek) to the builder's door, and in: he asks you to mend the
	# footbridge with the logs by his door
	var cabin := _bld("cabin")
	await _walk_road([cabin["door"] + Vector2i(0, 1)])
	world._step(Vector2i(0, -1), false)
	await _settle(MapLoader.interior_of("route1", "cabin"))
	await Story.talk(world, _npc("builder"))
	await _walk_road(world.map["exits"].keys())
	await _settle("route1")
	await Story.talk(world, _npc("logpile"))
	# his logs, across the footbridge
	var post := Vector2i(-999, -999)
	for q in world.map["obstacles"]:
		var r: Vector2i = q + Vector2i(-1, 0)
		if world.map["obstacles"][q]["kind"] == "broken_bridge" and not world.map["obstacles"].has(r) and world._walkable(r):
			post = r
	await _walk_road([post])
	world.facing = Vector2i(1, 0)
	UI.auto_answers = [0]
	await world._interact()
	var mended: bool = not world.map["obstacles"].has(post + Vector2i(1, 0))
	print("%s footbridge mended with the builder's logs" % ("ok  " if mended else "FAIL"))
	if not mended:
		bad[0] += 1
	# on along the trail to Bellerive
	await _walk_road(world.map["exits"].keys().filter(func(e): return world.map["exits"][e]["to"] == "tidewater"))
	await _settle("tidewater")
	var path_lessons: Array = Story.LESSON_TRAINERS.map(func(t): return t["lesson"])
	var ok: bool = given == path_lessons and GameState.flag("tutorial_done")
	print("%s the Coastal Path's teachers, in order: %s (wanted %s), tutorial_done %s" % ["ok  " if ok else "FAIL", given, path_lessons, GameState.flag("tutorial_done")])
	if not ok:
		bad[0] += 1
	# Uncle Rafe's flute, then into the arena: no coaches any more (the Codex explains teams and elements), so nobody
	# stops you and Tide Captain Marina can be challenged straight away
	GameState.gear["flute"] = "reed_flute"
	GameState.set_flag("reed_flute")
	var arena := _bld("arena")
	await _walk_road([arena["door"] + Vector2i(0, 1)])
	world._step(Vector2i(0, -1), false)
	await _settle(MapLoader.interior_of("tidewater", "arena"))
	ok = Story.arena_lessons_done("tidewater") and _lesson_trainer("team").is_empty() and _lesson_trainer("elements").is_empty()
	print("%s nobody stops you in the arena and Marina can be challenged" % ("ok  " if ok else "FAIL"))
	if not ok:
		bad[0] += 1
	await _walk_road([Vector2i(6, 3)])
	ok = world.player_pos == Vector2i(6, 3)
	print("%s can walk round into the master's hall" % ("ok  " if ok else "FAIL"))
	if not ok:
		bad[0] += 1
	ok = GameState.flag("has_codex")
	print("%s Picnicker Mae gave you the Codex" % ("ok  " if ok else "FAIL"))
	if not ok:
		bad[0] += 1
	get_tree().process_frame.disconnect(watch)
	print("starter ", GameState.party[0].nickname, " Lv", GameState.party[0].level, "  hint: ", Story.next_goal())
	print("coaches DONE: %d problem(s)" % bad[0])


## Focused regression and visible preview: one automatic lesson, then walk past the entrance.
func _arena_entry_test() -> void:
	UI.auto = true
	autoplay = true
	Engine.time_scale = 8.0
	GameState.set_flag("seen_tidewater")
	GameState.set_flag("lesson_team", false)
	GameState.set_flag("lesson_elements", false)
	var id := MapLoader.interior_of("tidewater", "arena")
	await _go(id, "entry")
	await _settle(id)
	# (no coaches wait in the lobby any more: nobody stops you)
	var nobody: bool = _lesson_trainer("team").is_empty() and _lesson_trainer("elements").is_empty() and not world.busy
	Engine.time_scale = 1.0
	UI.auto = false
	await get_tree().create_timer(0.5).timeout
	if _test.has("shot"):
		_save_shot(String(_test["shot"]).replace(".png", "_entry.png"))
	UI.auto = true
	await _walk_road([Vector2i(6, 3)])
	var moved: bool = world.player_pos == Vector2i(6, 3) and world.map_id == id
	print("ARENA ENTRY: nobody stops you %s, walked round to the master %s" % [nobody, moved])
	print("ARENA ENTRY DONE: %d problem(s)" % (int(not nobody) + int(not moved)))
	UI.auto = false


## --scene=lessons: every guided battle (the Coastal Path's four teachers; later topics are the Codex's)
## played by a button masher (random presses of A, B and the d-pad, nothing automatic), once with just a hatchling and
## once with a second beast beside it. Every bar and every menu must offer exactly one thing to pick, your beasts must
## never go down, and every lesson must be won. --seed=n
func _lessons_test() -> void:
	Engine.time_scale = 3.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_test.get("seed", "1"))
	var bad := [0]
	var teachers: Array = Story.LESSON_TRAINERS + Story.ARENA_LESSONS
	for party in [[0], [0, 3]]:
		for t in teachers:
			var lesson := String(t["lesson"])
			while _transitioning or not _pending_goto.is_empty() or in_battle:
				await _wait(0.1)
			# a new trainer's hatchling (and a second fire beast, as if adopted from the kennel), with no lessons yet
			GameState.party = []
			for r in party:
				GameState.party.append(Beasts.create(r, 1 if lesson != "flute" else 3))
			GameState.storage = []
			GameState.fix_ring()
			GameState.ring_side = maxi(0, Ring.best_side(GameState.ring()))
			for l in teachers:
				GameState.set_flag("lesson_" + String(l["lesson"]), false)
			GameState.set_flag(String(t.get("needs", "")), true)
			GameState.set_flag("tutorial_done", lesson == "flute")
			GameState.set_flag("flute_lesson_done", false)
			GameState.caught = {}
			GameState.gear["flute"] = "reed_flute" if lesson == "flute" else ""
			var res := [""]
			if lesson == "flute":
				_do_goto("route1", "west")
				while _transitioning:
					await get_tree().process_frame
				await _wait(1.5)
				var wild := func(): res[0] = await Story.wild_battle(world, [Beasts.create(27, 3)], "wild")
				wild.call()
			else:
				var spot := _teacher_spot(lesson)
				_do_goto(spot[0], spot[1])
				while _transitioning:
					await get_tree().process_frame
				await _wait(1.5)
				# (Youngster Kit and the arena's coaches have stopped you already)
				if not (world.busy or in_battle):
					Story.talk(world, _lesson_trainer(lesson))
			var problems := {}
			var presses := 0
			var lowest := 999
			for i in 6000:
				if not in_battle and (res[0] != "" or GameState.flag("lesson_" + lesson)) and not world.busy and not UI.busy():
					break
				var top = UI.stack.back() if not UI.stack.is_empty() else null
				if top != null and top.get_script() == load(PANEL_PATH):
					for j in top.rows.size():
						var row: Dictionary = top.rows[j]
						# (a submenu's Back row is navigation, not a second choice)
						var open: Array = row["options"].filter(func(o): return not o.get("disabled", false) and o.get("id", "") != "back")
						if row.get("status", "") == "" and not row.get("locked", false) and open.size() != 1:
							problems["a bar offers %s" % [open.map(func(o): return o.get("label", ""))]] = true
						if top.picking and j == top.focus and (row.get("targets", []) as Array).size() != 1:
							problems["%d targets to pick from" % (row["targets"] as Array).size()] = true
				elif top is UI.ListMenu:
					var open2: Array = top.items.filter(func(o): return not o.get("disabled", false))
					if open2.size() != 1:
						problems["the %s menu offers %s" % [top.title, open2.map(func(o): return o.get("text", ""))]] = true
				if in_battle:
					for c in view.get_children():
						if c.get_script() == load(BATTLE_PATH):
							for b in c.ally_slots:
								if b != null:
									lowest = mini(lowest, b.hp)
									if b.hp <= 0:
										problems["%s went down" % b.nickname] = true
				_press(["ui_accept", "ui_accept", "ui_accept", "ui_left", "ui_right", "ui_up", "ui_down", "ui_cancel"][rng.randi() % 8])
				presses += 1
				await _wait(0.12)
			var won: bool = res[0] == "win" if lesson == "flute" else GameState.flag("lesson_" + lesson)
			if not won:
				problems["not won"] = true
			bad[0] += problems.size()
			print("%s %s's lesson (%s), %d beast(s): %d presses, lowest HP %d%s" % ["ok  " if problems.is_empty() else "FAIL", t["name"], lesson, party.size(), presses, lowest,
				"" if problems.is_empty() else "  " + ", ".join(problems.keys())])
	print("lessons DONE: %d problem(s)" % bad[0])


## the poses --anim=cycle runs through, in turn (beast_rig.gd)
const NB_CYCLE := ["idle", "attack", "cast", "defend", "block", "hit", "heavy", "faint"]
const NB_PAGE := 5
var _nb_root: Node3D


func _newbeasts_test() -> void:
	if _test.get("anim", "") == "cycle" and _test.get("page", "") == "all":
		await _newbeasts_all()
		return
	var Rig = load("res://scripts/gfx/beast_rig.gd")
	if is_instance_valid(_nb_root):
		_nb_root.free()
	var root := Node3D.new()
	_nb_root = root
	view.add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#9cc3e6")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var anim := String(_test.get("anim", "idle"))
	var ghost: bool = _test.get("ghost", "0") == "1"
	# the cells, [column, row, label, form or [a, b, seed]]: a column per line, its stages down it; or a row per pair
	# of parents, then a few of their merges
	var cells := []
	if _test.has("forms"):
		var form_column := 0
		var preview_columns := maxi(1, int(_test.get("columns", "3")))
		for explicit_form in String(_test["forms"]).split(","):
			var form_id := RaceDB.of_form(explicit_form)
			var caption := RaceDB.race_name(form_id) if form_id >= 0 else explicit_form.trim_prefix("generated_").replace("_", " ").capitalize()
			cells.append([form_column % preview_columns, form_column / preview_columns, caption, explicit_form])
			form_column += 1
	elif _test.has("merge"):
		var r := 0
		for pair in String(_test["merge"]).split(","):
			var a := pair.get_slice("+", 0)
			var b := pair.get_slice("+", 1)
			cells.append([0, r, a, a])
			cells.append([1, r, b, b])
			var seeds := String(_test.get("seeds", "1,2,3")).split(",")
			for k in seeds.size():
				cells.append([2 + k, r, "%s × %s #%s" % [a.get_slice("_", 0), b.get_slice("_", 0), seeds[k]], [a, b, int(seeds[k])]])
			r += 1
	else:
		var c := 0
		var stages := String(_test.get("stages", "1,2,3")).split(",")
		# (--page=N: the lines NB_PAGE at a time, in RaceDB's order)
		var lines := ",".join(RaceDB.LINES.slice(0, 5).map(func(l): return String(l[0])))
		if _test.has("page") and String(_test["page"]).is_valid_int():
			var all: Array = RaceDB.LINES.map(func(l): return String(l[0]))
			var from := int(_test["page"]) * NB_PAGE
			lines = ",".join(all.slice(from, from + NB_PAGE))
		for line in String(_test.get("lines", lines)).split(","):
			for k in stages.size():
				var f := "%s_%s" % [line, stages[k]]
				cells.append([c, k, f, f])
			c += 1
	var cols := 0
	var rows := 0
	for cell in cells:
		cols = maxi(cols, cell[0] + 1)
		rows = maxi(rows, cell[1] + 1)
	# --view: three (three quarters, the default), side or front (looking it in the face)
	var vw := String(_test.get("view", "three"))
	var across := Vector3(1, 0, 0) if vw != "front" else Vector3(0, 0, -1)
	var back := Vector3(0, 0, -1) if vw != "front" else Vector3(-1, 0, 0)
	var yaw := float(_test.get("yaw", "-60" if vw == "three" else "0"))
	var dx := 2.2
	var dy := 1.8
	var rigs := []
	for cell in cells:
		var rig: Node3D = Rig.new()
		root.add_child(rig)
		if cell[3] is Array:
			rig.setup_merge(cell[3][0], cell[3][1], cell[3][2], ghost)
		else:
			rig.setup(cell[3], ghost)
		var s: float = 1.0
		var at: Vector3 = across * (cell[0] * dx) + Vector3(0, -cell[1] * dy, 0) + back * (cell[1] * 0.8)
		rig.position = at
		rig.scale = Vector3(s, s, s)
		rig.rotation_degrees.y = yaw
		rig.state = anim if anim in ["idle", "walk", "lie"] else "idle"
		# (its glow casting: its line's element; a merge's, its frame's)
		var frame_form: String = cell[3][0] if cell[3] is Array else String(cell[3])
		rig.set_meta("el_col", load("res://scripts/data/elements.gd").color(RaceDB.element(maxi(RaceDB.of_form(frame_form), 0))))
		rigs.append(rig)
		var pad := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.75
		cyl.bottom_radius = 0.75
		cyl.height = 0.04
		pad.mesh = cyl
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color("#8fbf6a")
		pad.material_override = pm
		pad.position = at - Vector3(0, 0.02, 0)
		root.add_child(pad)
		var lb := Label3D.new()
		lb.font = UIKit.font_body()
		lb.text = cell[2]
		lb.font_size = 36
		lb.outline_size = 8
		lb.pixel_size = 0.004
		lb.position = at + Vector3(0, -0.22, 0) - back * 0.8
		if vw == "front":
			lb.rotation_degrees.y = 90.0
		root.add_child(lb)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var vs := get_viewport().get_visible_rect().size
	cam.size = maxf(rows * dy + 0.3, (cols * dx + 0.2) * vs.y / vs.x) / float(_test.get("zoom", "1"))
	var mid: Vector3 = across * ((cols - 1) * dx / 2.0) + Vector3(0, -(rows - 1) * dy / 2.0 + 0.5, 0) + back * ((rows - 1) * 0.4)
	mid.y += float(_test.get("centre", "0"))
	cam.position = mid - back * 10.0 + Vector3(0, 2.0, 0)
	cam.look_at(mid, Vector3.UP)
	cam.current = true
	if anim == "attack":
		# an attack every 1.3 s, the first 0.4 s in (--at: a screenshot that long into it)
		var tm := Timer.new()
		tm.wait_time = 1.3
		root.add_child(tm)
		tm.timeout.connect(func() -> void:
			for rig in rigs:
				rig.attack())
		await _wait(0.4)
		for rig in rigs:
			rig.attack()
		tm.start()
		if _test.has("at"):
			await _wait(float(_test["at"]))
	elif anim in NB_CYCLE or anim == "cycle":
		# the battle's poses: one (--anim=cast|defend|block|hit|heavy|faint, --at: a screenshot that long into it, once),
		# or every one in turn (cycle), the pose named over them
		var title := Label3D.new()
		title.font = UIKit.font_body()
		title.font_size = 64
		title.outline_size = 12
		title.pixel_size = cam.size / 1400.0
		title.position = Vector3(0, cam.size * 0.44, -5.0)
		title.no_depth_test = true
		cam.add_child(title)
		await _wait(0.5)
		if anim != "cycle":
			# (--wait=0 --shot=x.png: the shot --at seconds in)
			title.text = anim.capitalize()
			_nb_start(rigs, anim)
			await _wait(maxf(float(_test.get("at", "0.5")), 0.0))
			return
		while true:
			for pose in NB_CYCLE:
				await _nb_pose(rigs, pose, title)
			if _test.has("shots") or _test.get("quit", "1") == "1" or _test.has("page_all"):
				break


## --scene=newbeasts --anim=cycle --page=all: every line, NB_PAGE at a time, then ghosts of every kind of body, then
## merges, each page through every pose (with --shots=dir: <dir>/<page>_<pose>.png at each pose's telling moment).
func _newbeasts_all() -> void:
	var pages := []
	for i in ceili(RaceDB.LINES.size() / float(NB_PAGE)):
		pages.append({"page": str(i), "tag": "page%d" % i})
	# a ghost of each kind: on four, on two, flying, a serpent and a blob
	pages.append({"lines": "scorpion,cactus,owl,worm,berry", "ghost": "1", "tag": "ghosts"})
	pages.append({"merge": "dino_3+owl_3,crab_2+frog_2,worm_2+bat_2", "seeds": "1,2", "tag": "merges"})
	var keep := _test.duplicate()
	for pg in pages:
		_test = keep.duplicate()
		_test.erase("page")
		_test.merge(pg, true)
		_test["page_all"] = "1"
		await _newbeasts_test()
	_test = keep


## Starts one pose on every rig shown (beast_rig.gd): a block braced first, as a defended hit is.
func _nb_start(rigs: Array, pose: String) -> void:
	for r in rigs:
		match pose:
			"attack":
				r.attack()
			"cast":
				r.cast(r.get_meta("el_col", Color.WHITE))
			"defend":
				r.guard = true
			"block":
				r.guard = true
				r.block()
			"hit", "heavy":
				r.recoil(0.55 if pose == "hit" else 1.0, pose == "heavy")
			"faint":
				r.faint()


## One pose on every rig shown, named over them, with --shots at its telling moment: the blow landing, a cast
## gathering and let go, braced, a block and the hits at their hardest, fainted; then back to standing.
func _nb_pose(rigs: Array, pose: String, title: Label3D) -> void:
	var Rig = load("res://scripts/gfx/beast_rig.gd")
	var wind: float = Rig.CAST_TIME * Rig.RELEASE_AT
	var names := {"idle": "Idle", "attack": "Attack (a plain move)", "cast": "Cast: gathering", "release": "Cast: let go",
		"defend": "Defend (held)", "block": "Block (a defended or resisted hit)", "hit": "Hit",
		"heavy": "Heavy hit (critical, extra effective)", "faint": "Faint"}
	title.text = names.get(pose, pose)
	if pose == "block":
		for r in rigs:
			r.guard = true
		await _wait(0.4)
	_nb_start(rigs, pose)
	match pose:
		"idle":
			await _nb_moment(0.6, "idle")
		"attack":
			await _nb_moment(Rig.ATTACK_TIME * Rig.HIT_AT, "attack")
			await _wait(Rig.ATTACK_TIME * (1.0 - Rig.HIT_AT) + 0.3)
		"cast":
			await _nb_moment(wind * 0.85, "cast")
			title.text = names["release"]
			await _nb_moment(wind * 0.15 + 0.08, "release")
			await _wait(Rig.CAST_TIME - wind + 0.3)
		"defend":
			await _nb_moment(0.7, "defend")
			await _wait(0.5)
		"block":
			await _nb_moment(0.1, "block")
			await _wait(0.6)
		"hit", "heavy":
			await _nb_moment(0.05 if pose == "hit" else 0.065, pose)
			await _wait(1.0)
		"faint":
			await _nb_moment(1.0, "faint")
			await _wait(0.6)
	for r in rigs:
		r.guard = false
		r.state = "idle"
	if pose in ["defend", "block", "faint"]:
		await _wait(1.0)


## (t seconds on, the frame drawn, then saved as <--shots>/<--tag>_<name>.png)
func _nb_moment(t: float, name: String) -> void:
	await _wait(t)
	if not _test.has("shots"):
		return
	await RenderingServer.frame_post_draw
	var dir := String(_test["shots"])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	_save_shot(dir.path_join("%s_%s.png" % [String(_test.get("tag", "beasts")), name]))


## Tapped walks to the nearest of `goals` on this map, again after each stop (a teacher's lesson, say), until you're on
## one or the map changes.
func _walk_road(goals: Array) -> void:
	var w = world
	for i in 3000:
		if world != w or _transitioning or not _pending_goto.is_empty():
			return
		if w.player_pos in goals and not w.moving:
			return
		if not (w.busy or w.moving or in_battle or UI.busy()) and w._path.is_empty():
			w._walk_to(goals, Vector2i(-999, -999), false)
		await _wait(0.1)
	print("FAIL   couldn't walk to ", goals, " (at ", w.player_pos, ")")


## Waits until you're on map `id` with nothing going on (its arrival and any lesson that stops you there done).
func _settle(id: String) -> void:
	for i in 3000:
		if world != null and world.map_id == id and not _transitioning and _pending_goto.is_empty() and not world.busy and not in_battle and not UI.busy():
			await _wait(0.5)
			if not (world.busy or in_battle):
				return
		await _wait(0.1)
	print("FAIL   never settled on ", id)


## --scene=doorway: round the house at home. Mom has your skin, hair and eyes and no hat; nobody gets onto the stairs
## through the handrail beside them, only at their open end (up from the foot, down from beside the top step); and a
## door stops you in front of it and swings open as the room fades, and the one you come in by swings shut behind you.
## --shot=x.png saves x_mom.png, x_open.png (--at seconds into the front door opening) and x_shut.png (coming into your
## bedroom).
func _doorway_test() -> void:
	var Townfolk = load("res://scripts/gfx/townfolk.gd")
	var bad := 0
	var shot := String(_test.get("shot", ""))
	GameState.set_flag("called_dad")
	GameState.hero = {"skin": "#9a6440", "hair": "#d8b060", "eyes": "#3a7a4a"}
	var home := MapLoader.interior_of("caccoon", "home")
	await _do_goto(home, "entry")
	await _settle(home)
	var mom: Dictionary = {}
	for p in world.npcs:
		if world.npcs[p].get("id", "") == "mom":
			mom = world.npcs[p]
	var mat: ShaderMaterial = null
	for mi in (mom["node"] as Node).find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).material_override is ShaderMaterial:
			mat = (mi as MeshInstance3D).material_override
	var same := mat != null
	for k in ["skin", "hair", "eyes"]:
		var c: Color = mat.get_shader_parameter(k) if mat != null else Color.BLACK
		same = same and Color(c.r, c.g, c.b).is_equal_approx(Color(GameState.hero[k]))
	var kinds: Array = Townfolk.data()["parts"]
	var hatted: bool = (Townfolk.outfit(mom["look"])["parts"] as Array).any(func(id): return kinds[int(id)]["kind"] in ["hat", "hood"])
	print("%s Mom has your skin, hair and eyes: %s; a hat or hood: %s" % ["ok  " if same and not hatted else "FAIL", same, hatted])
	bad += int(not same) + int(hatted)
	if shot != "":
		_save_shot(shot.replace(".png", "_mom.png"))
	# up the stairs (and back down them) only at their open end
	bad += _stairs_test()
	var up: Vector2i = world.stair_ways.keys().filter(func(t): return not (world.stair_ways[t] as Array).is_empty())[0]
	bad += await _stair_walk_test(up, shot.replace(".png", "_up.png") if shot != "" else "")
	bad += _stairs_test()
	# into your bedroom: the door shuts behind you
	# (your journal lies in that doorway until you pick it up, so only one who has it comes in by this door)
	GameState.set_flag("has_journal")
	var bed_door: Vector2i = world.map["exits"].keys().filter(func(t): return world.room_walls.door_leaves.has(t) and "home_bed" in MapLoader.load_map(world.map["exits"][t]["to"], {}).get("room_key", ""))[0]
	bad += await _door_test(bed_door, shot.replace(".png", "_shut.png") if shot != "" else "", true)
	# back out, down the stairs, and out of the front door
	bad += await _door_test(world.map["exits"].keys().filter(func(t): return world.room_walls.door_leaves.has(t))[0])
	var down: Vector2i = world.stair_ways.keys().filter(func(t): return not (world.stair_ways[t] as Array).is_empty())[0]
	bad += await _stair_walk_test(down, shot.replace(".png", "_down.png") if shot != "" else "")
	var foot_ok: bool = world.player_pos == world.map["spawns"]["from_above"] and world.facing == world.map["spawn_face"]["from_above"]
	print("%s down the stairs: at %s facing %s, off their foot" % ["ok  " if foot_ok else "FAIL", world.player_pos, world.facing])
	bad += int(not foot_ok)
	bad += await _door_test(world.map["front_doors"][0], shot.replace(".png", "_open.png") if shot != "" else "")
	print("DOORWAY TEST DONE: %d problem(s)" % bad)


## Puts you on tile p (doorway test).
func _stand(p: Vector2i) -> void:
	world.player_pos = p
	world.player.position = world.tile_pos(p)


## Tries every way onto the room's stairs (doorway test): only their open end may be stepped onto from. Prints and
## returns the problems.
func _stairs_test() -> int:
	var bad := 0
	for t in world.stair_ways:
		for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			var from: Vector2i = t + d
			if world.stair_ways.has(from) or not world._walkable(from):
				continue
			var ok: bool = world._can_step(from, t) == (from in world.stair_ways[t])
			if not ok:
				print("FAIL   %s: onto the stairs at %s from %s %s" % [world.map.get("room_key", ""), t, from, "allowed" if world._can_step(from, t) else "refused"])
				bad += 1
	print("%s %s: the stairs only from %s" % ["ok  " if bad == 0 else "FAIL", world.map.get("room_key", ""), world.stair_ways.values().filter(func(a): return not a.is_empty())])
	return bad


## Takes the stairs at tile t from their open end (doorway test): you must walk on up (or down) them, the screen going
## dark once you're on them, and on the other floor be seen walking the last of the way as it comes back. `snap`:
## screenshots on the way (x_1.png) and arriving (x_2.png). Prints and returns the problems.
func _stair_walk_test(t: Vector2i, snap := "") -> int:
	var w = world
	var to := String(w.map["exits"][t]["to"])
	var up: bool = MapGen.get_t(w.map, t.x, t.y) == MapGen.STAIRS_UP
	_stand(w.stair_ways[t][0])
	var y0: float = w.player.position.y
	w._step(t - w.player_pos, false)
	await _wait(0.4)
	var dy: float = w.player.position.y - y0
	var dark: float = UI.fade_rect.color.a
	var ok: bool = (dy > 0.2 if up else dy < -0.2) and dark > 0.1 and dark < 0.99
	print("%s %s: %s the stairs, %+.2f after 0.4 s, the screen %d%% dark" % ["ok  " if ok else "FAIL", w.map.get("room_key", ""), "up" if up else "down", dy, roundi(dark * 100.0)])
	if snap != "":
		_save_shot(snap.replace(".png", "_1.png"))
	for i in 80:
		if world != w and world.map_id == to:
			break
		await _wait(0.04)
	# coming up out of the stairwell (below the floor), or down the flight (above it)
	var start_y: float = world.player.position.y
	var walking: bool = not world._climb.is_empty()
	await _wait(0.35)
	if snap != "":
		_save_shot(snap.replace(".png", "_2.png"))
	await _settle(to)
	var landed: bool = world.player.position.is_equal_approx(world.tile_pos(world.player_pos)) and world._climb.is_empty()
	var ok2: bool = walking and (start_y < -0.5 if up else start_y > 0.5) and landed
	print("%s %s: came %s the last of the stairs from %+.2f, and stepped off at %s" % ["ok  " if ok2 else "FAIL", world.map.get("room_key", ""), "up" if up else "down", start_y, world.player_pos])
	return int(not ok) + int(not ok2)


## Walks at the door at tile t from the floor beside it (doorway test): you must stop in front of it while it swings
## open, then come out on the far side; `shut`: and the door you came in by there must stand open and swing shut.
## `snap`: a screenshot as it opens (or, with `shut`, just after you come in). Prints and returns the problems.
func _door_test(t: Vector2i, snap := "", shut := false) -> int:
	var w = world
	var from := Vector2i(-1, -1)
	for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
		if w._walkable(t + d) and not w.map["exits"].has(t + d):
			from = t + d
	var to := String(w.map["exits"][t]["to"])
	_stand(from)
	w._step(t - from, false)
	await _wait(float(_test.get("at", "0.25")))
	var leaf: Node3D = w.room_walls.door_leaves[t]["node"]
	var ok: bool = w.player_pos == from and not w.moving and absf(leaf.rotation.y) > 0.3
	print("%s %s: stopped at %s, the door at %s %.0f degrees open" % ["ok  " if ok else "FAIL", w.map.get("room_key", w.map_id), w.player_pos, t, rad_to_deg(absf(leaf.rotation.y))])
	if snap != "" and not shut:
		_save_shot(snap)
	for i in 80:
		if world != w and world.map_id == to:
			break
		await _wait(0.04)
	if shut and world.map_id == to:
		var behind: Vector2i = world.player_pos - world.facing
		var swing: Node3D = world.room_walls.door_leaves[behind]["node"] if world.room_walls.door_leaves.has(behind) else null
		var open_at_first: bool = swing != null and absf(swing.rotation.y) > 0.3
		await _wait(0.3)
		if snap != "":
			_save_shot(snap)
		await _wait(0.8)
		var shut_now: bool = swing != null and is_zero_approx(swing.rotation.y)
		print("%s %s: came in at %s, the door behind you open %s, then shut %s" % ["ok  " if open_at_first and shut_now else "FAIL", world.map.get("room_key", ""), world.player_pos, open_at_first, shut_now])
		ok = ok and open_at_first and shut_now
	await _settle(to)
	return int(not ok)


## The mascot test (--scene=mascot): prints each check and a count of problems at the end.
func _mascot_test() -> void:
	var MoveDB = load("res://scripts/data/move_db.gd")
	var bad := 0
	for id in WorldDB.TOWN_ORDER:
		var race: int = WorldDB.TOWNS[id]["mascot"]
		var mv: String = WorldDB.TOWNS[id].get("signature", "")
		var m: Dictionary = MoveDB.get_move(mv)
		# (a dual line's move may be of its second element)
		var el := RaceDB.element2(race) if String(m.get("el", "")) == RaceDB.element2(race) else RaceDB.element(race)
		var strongest := 0
		for p in MoveDB.POOLS[el]:
			strongest = maxi(strongest, int(MoveDB.get_move(p).get("power", 0)))
		var levelled: bool = RaceDB.learnset(race).any(func(e): return e[1] == mv)
		var ok: bool = mv != "" and MoveDB.MOVES.has(mv) and m["el"] == el and m["kind"] == "attack" and int(m["power"]) > strongest and not levelled and int(MoveDB.SIGNATURE.get(mv, -1)) == RaceDB.first_form(race)
		if not ok:
			bad += 1
		print("%s %-11s %-12s %-18s %s power %d (strongest %s move by levelling: %d)  %s statue" % ["ok  " if ok else "FAIL", id, RaceDB.race_name(race), m.get("name", "?"), el, int(m.get("power", 0)), el, strongest, WorldDB.statue_metal(id)])
	UI.auto = true
	await _do_goto("caccoon", "start")
	await _wait(1.5)
	var mascot := _npc("mascot")
	# (straight into the party: the mascot only teaches a beast you have with you)
	# a Dracone (the fire Draco line's second form, as Cocoon Cove's Dracomni mascot)
	var kin := Beasts.create(WorldDB.TOWNS["caccoon"]["mascot"] - 2, 39)
	GameState.party.append(kin)
	UI.auto_answers = [0]
	await Story.talk(world, mascot)
	var early: bool = not kin.known.has("bandit_blaze")
	print("%s a Lv 39 %s can't learn it yet: %s" % ["ok  " if early else "FAIL", kin.nickname, UI.auto_log.back()])
	kin.level = 40
	# (its fire slots are full: yes to learning, forget the first fire move, yes to forgetting it)
	UI.auto_answers = [0, 0, 0]
	await Story.talk(world, mascot)
	var learned: bool = kin.known.has("bandit_blaze")
	print("%s at Lv 40 it learns Bandit Blaze: %s  (moves %s)" % ["ok  " if learned else "FAIL", learned, kin.moves])
	GameState.party.erase(kin)
	var other := Beasts.create(3, 45)
	GameState.party.append(other)
	UI.auto_answers = [0]
	await Story.talk(world, mascot)
	var refused: bool = not other.known.has("bandit_blaze")
	print("%s a %s (another fire line) isn't taught: %s" % ["ok  " if refused else "FAIL", other.nickname, UI.auto_log.back()])
	var child := Beasts.merge(other, kin, true)
	# (a merge keeps the parents' moves that fit its slots, so a fennec child may or may not keep it)
	var kept: bool = not child.known.has("bandit_blaze") or RaceDB.first_form(child.race) == RaceDB.first_form(kin.race)
	print("%s a merge (%s) can keep Bandit Blaze only if it's of the mascot's line: %s" % ["ok  " if kept else "FAIL", RaceDB.race_name(child.race), child.known.has("bandit_blaze")])
	for ok2 in [early, learned, refused, kept]:
		if not ok2:
			bad += 1
	UI.auto = false
	print("MASCOT TEST DONE: %d problem(s)" % bad)


## Battle test scenes: once the command panel is up, presses --keys (a b l r u d: A, B, left, right, up, down), one
## every --gap seconds.
func _battle_keys() -> void:
	if not _test.has("keys"):
		return
	var tries := 0
	while tries < 1200 and not (UI.stack.size() > 0 and UI.stack.back().get_script() == load(PANEL_PATH)):
		await get_tree().process_frame
		tries += 1
		# (a lesson's words come first: read on through them)
		if tries % 30 == 0 and UI.stack.size() > 0 and UI.stack.back() is UI.DialogBox:
			_press("ui_accept")
	await _test_keys()


## Presses --keys one after another (a, b, l, r, u, d), --gap seconds apart (0.4 to begin with).
func _test_keys() -> void:
	for k in String(_test.get("keys", "")).split(",", false):
		await _press({"a": "ui_accept", "b": "ui_cancel", "l": "ui_left", "r": "ui_right", "u": "ui_up", "d": "ui_down"}.get(k, "ui_accept"))
		await _wait(float(_test.get("gap", "0.4")))


## Walks the player (by tapped path) to one of `goals` and waits until they arrive.
func _walk_test(goals: Array) -> void:
	world._walk_to(goals, Vector2i(-999, -999), false)
	for i in 120:
		await _wait(0.1)
		if world._path.is_empty() and not world.moving:
			break


## Plays a push puzzle: for each [block tile, direction], walk behind the block and push it.
func _solve_pushes(moves: Array, start: Vector2i) -> void:
	world.player_pos = start
	world.player.position = world.tile_pos(start)
	for m in moves:
		var block: Vector2i = m[0]
		var d: Vector2i = m[1]
		if not world.pushables.has(block):
			print("   no block at ", block, " (blocks: ", world.pushables.keys(), ")")
			return
		await _walk_test([block - d])
		if world.player_pos != block - d:
			print("   couldn't reach ", block - d, " (at ", world.player_pos, ")")
			return
		world._step(d, false)
		await _wait(0.8)


func _tap_at(at: Vector2) -> void:
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = at * Vector2(get_window().size) / get_viewport().get_visible_rect().size
		Input.parse_input_event(ev)
		await get_tree().process_frame
	await _wait(0.12)


## --scene=maker --verify=1: the character creator's two tabs. Each shows only its own rows, full-sized; the keys walk
## between them (up onto the tabs, left and right switching, A from Look's last row on to Colours) and taps open a tab
## and pick a swatch, one change per tap; switching tabs never moves or resizes the panel, and nothing leaves the screen.
func _maker_test(m: Control) -> void:
	var bad := [0]
	var check := func(ok: bool, what: String) -> void:
		if not ok:
			bad[0] += 1
			print("FAIL ", what)
	await _wait(0.3)
	var screen_rect := get_viewport().get_visible_rect().grow(1.0)
	var page_rect: Rect2 = m._pages[0].get_global_rect()
	for k in m.TABS.size():
		m._open_tab(k, false)
		await get_tree().process_frame
		check.call((m.TABS[k]["rows"] as Array).size() <= 4, "tab %d has no more than four rows" % k)
		for id in m._rows:
			var shown: bool = (m._rows[id] as Control).is_visible_in_tree()
			check.call(shown == (m.TABS[k]["rows"] as Array).has(id), "tab %d shows %s: %s" % [k, id, shown])
			if shown:
				var r: Rect2 = (m._rows[id] as Control).get_global_rect()
				check.call(r.size.y >= UIKit.row_h() - 0.5, "row %s only %d tall" % [id, r.size.y])
				check.call(screen_rect.encloses(r), "row %s off screen: %s" % [id, r])
				check.call(page_rect.encloses(r.grow(-1.0)), "row %s inside its page (nothing scrolls)" % id)
		check.call(m._pages[k].size == page_rect.size, "tab %d keeps its page size" % k)
		check.call((m._tabs[k] as Control).size.y >= UIKit.row_h() - 8.5, "tab %d only %d tall" % [k, (m._tabs[k] as Control).size.y])
	for id in m._rows:
		check.call(not m._values[id].text.is_empty() or (m.COLORS.has(id) and not m._dyeable(id)), "row %s shows its value" % id)
		# (the shirt's second color is named for what it dyes: "Sleeves", "Collar"...)
		check.call(m._rows[id].text == (m._accent() if id == "shirt_color2" else m.ROW_NAMES[id]), "row %s names itself on its left" % id)
	check.call(m._rows.has("shirt") and m._rows.has("shirt_color"), "the shirt and its color are rows of their own")
	for k in m.TABS.size():
		for id in m.TABS[k]["rows"]:
			if m.PIECES.has(id) or id == "hairdo":
				check.call((m.TABS[k]["heads"] as Dictionary).has(id) and m.ROW_NAMES[id] == "Type", "%s has a header over its Type row" % id)
	m._open_tab(1, false)
	await get_tree().process_frame
	var heads_shown: Array = m._heads.filter(func(h: Control) -> bool: return h.is_visible_in_tree())
	check.call(heads_shown.size() == 2 and heads_shown[0].get_global_rect().end.y <= m._rows["hairdo"].get_global_rect().position.y + 0.5, "the Hair tab shows the Hair and Hat headers over their rows")
	check.call(screen_rect.encloses(m._start.get_global_rect()), "Confirm off screen")
	# (a 16:9 phone has no room above the pad for it: the pad's own Start does the same, as the arrows may meet A's edge)
	check.call(m._start.get_global_rect().end.y <= screen_rect.end.y - UI.bottom_reserve()
		or UI.is_touch() and screen_rect.size.x / screen_rect.size.y < 2.0, "the Start button stays above the key guide")
	for k in m.TABS.size():
		m._open_tab(k, false)
		await get_tree().process_frame
		for id in m.TABS[k]["rows"]:
			for side in [-1, 1]:
				# (on a 16:9 touch screen the last row's right arrow may meet A's edge; the rest of the row still works)
				check.call(not UI.touch_blocks(m.arrow_rect(id, side).get_center()) or screen_rect.size.x / screen_rect.size.y < 2.0, "%s's arrow under the touch pad" % id)
	check.call(not UI.touch_blocks(m._start.get_global_rect().get_center()) or screen_rect.size.x / screen_rect.size.y < 2.0, "the Start button under the touch pad")
	check.call(m._column.position.x >= screen_rect.size.x * 0.33 - 1.0, "the menu stays on the right, clear of the hero")
	# the keys
	m._open_tab(0, false)
	m._go("gender", false)
	await _press("ui_up")
	check.call(m.row == "tab", "up from Gender onto the tabs (got %s)" % m.row)
	await _press("ui_right")
	check.call(m.tab == 1 and m.row == "tab", "right on the tabs opens Hair (tab %d, row %s)" % [m.tab, m.row])
	await _press("ui_down")
	check.call(m.row == "hairdo", "down from the tabs to Hair (got %s)" % m.row)
	var hd: int = m.pick["hairdo"]
	await _press("ui_right")
	check.call(m.pick["hairdo"] == posmod(hd + 1, m.Townfolk.HAIRDOS.size()), "right steps the hairdo")
	m._go("hat", false)
	await _press("ui_right")
	check.call(m.pick["hat"] == 0 and m._values["hat"].text == m.Wardrobe.HATS[0][0], "right puts on the first hat, named (%s)" % m._values["hat"].text)
	await _press("ui_left")
	check.call(m.pick["hat"] == -1 and m._values["hat"].text == "None" and not m._dyeable("hat_color"), "left takes it off; no color to choose")
	m._go("hat_color", false)
	await _press("ui_accept")
	check.call(m._picker == null, "no hat: its color doesn't open")
	m._open_tab(0, false)
	m._go("name", false)
	await _press("ui_accept")
	check.call(m.row == "skin", "A on Name goes on to Skin (got %s)" % m.row)
	# the grid of colors: A on Shirt color opens it, moving dyes the hero as it goes, B puts the old color back
	m._open_tab(3, false)
	m._go("shirt", false)
	await _press("ui_accept")
	check.call(m._picker == null and m.row == "shirt_color", "A on Shirt goes on to Shirt color (got %s)" % m.row)
	var was: String = m.dye["top"]
	await _press("ui_accept")
	await get_tree().process_frame
	check.call(m._picker != null and UI.stack.back() == m._picker, "A on Shirt color opens its colors")
	if m._picker != null:
		var pk = m._picker
		for c in pk.chips:
			check.call((c as Control).size.y >= (UIKit.MIN_TOUCH_HEIGHT if UIKit.touch_ui() else UIKit.MIN_BUTTON_HEIGHT) - 0.5, "a colour too small to tap")
			check.call(screen_rect.encloses((c as Control).get_global_rect()), "a colour off screen")
		await _press("ui_right")
		check.call(m.dye["top"] != was, "moving through the colours dyes the shirt")
		await _press("ui_cancel")
		await get_tree().process_frame
		check.call(m.dye["top"] == was and m._picker == null and UI.stack.back() == m, "B puts the old colour back")
	# a tap on the row (between its arrows) opens it; a tap on a color picks it, Confirm keeps it
	await _tap_at(m._values["shirt_color"].get_global_rect().get_center())
	await get_tree().process_frame
	check.call(m._picker != null, "tapping Shirt color opens its colors")
	if m._picker != null:
		var pk = m._picker
		await _tap_at(pk.chips[5].get_global_rect().get_center())
		check.call(m.dye["top"] == m.Wardrobe.CLOTH[5] and m._picker != null, "one tap on a colour picks it, the grid stays")
		check.call(not m._start_hit.visible, "the Start button steps aside while the grid is up")
		var cr: Rect2 = pk.confirm.get_global_rect()
		var gr: Rect2 = pk.box.get_global_rect()
		var pair: Rect2 = pk.cancel.get_global_rect().merge(cr)
		check.call(cr.position.y < gr.end.y and cr.end.y > gr.end.y and pk.cancel.get_global_rect().end.x < cr.position.x and absf(pair.get_center().x - gr.get_center().x) < 2.0, "B: Cancel and A: Confirm hang centred off the grid's bottom edge")
		await _tap_at(cr.get_center())
		await get_tree().process_frame
		check.call(m.dye["top"] == m.Wardrobe.CLOTH[5] and m._picker == null and m._start_hit.visible, "A: Confirm keeps it")
		check.call(m._values["shirt_color"].text == m.Wardrobe.NAMES["CLOTH"][5], "the row names the color (%s)" % m._values["shirt_color"].text)
	# the arrows by tap: one step each way
	var sh: int = m.pick["shirt"]
	await _tap_at(m.arrow_rect("shirt", 1).get_center())
	check.call(m.pick["shirt"] == posmod(sh + 1, m._styles("shirt").size()), "tapping Shirt's right arrow steps it on once")
	await _tap_at(m.arrow_rect("shirt", -1).get_center())
	check.call(m.pick["shirt"] == sh, "tapping its left arrow steps it back")
	# the tabs by tap
	await _tap_at(m._tabs[4].get_global_rect().get_center())
	check.call(m.tab == 4, "tapping Legs opens it (tab %d, at %s; screen on top %s)" % [m.tab, m._tabs[4].get_global_rect(), UI.stack.back()])
	var shoes: int = m.pick["shoes"]
	m._go("shoes", false)
	await _press("ui_right")
	check.call(m.pick["shoes"] != shoes and m.look()["shoes_style"] == m.pick["shoes"], "the shoes change and go in the look")
	m._go("shoes_color", false)
	await _press("ui_down")
	check.call(m.row == "tab", "down from the last row round to the tabs (got %s)" % m.row)
	await _press("ui_accept")
	check.call(not m.closed, "A alone doesn't begin the game")
	var tabs_w: float = m._tabs.back().get_global_rect().end.x - m._tabs[0].get_global_rect().position.x
	var win: Rect2 = m._pages[0].get_parent().get_parent().get_parent().get_global_rect()
	check.call(absf(tabs_w - win.size.x) < 2.0, "the tabs together are as wide as the window (%d against %d)" % [tabs_w, win.size.x])
	check.call(win.position.y - m._tabs[0].get_global_rect().end.y >= m.TAB_GAP - 0.5, "a gap between the tabs and the window")
	var st: Rect2 = m._start.get_global_rect()
	check.call(st.position.y < win.end.y and st.end.y > win.end.y and st.get_center().x > win.get_center().x and st.end.x <= win.end.x, "the Start button hangs off the window's bottom right corner (%s against %s)" % [st, win])
	check.call(st.size.y < UIKit.row_h(), "the Start button is small")
	check.call(m._start.icon != null, "the Start button shows the Start prompt")
	var got := [null]
	m.done.connect(func(r) -> void: got[0] = r)
	await _press("menu")
	await get_tree().process_frame
	check.call(got[0] is Dictionary and (got[0] as Dictionary).has("look"), "Start confirms")
	print("MAKER TEST DONE: %d problem(s)" % bad[0])


func _press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	var ev2 := InputEventAction.new()
	ev2.action = action
	ev2.pressed = false
	Input.parse_input_event(ev2)


func _gallery(cat: String, page := 0) -> void:
	var VA = load("res://scripts/gfx/voxel_assets.gd")
	var root := Node3D.new()
	view.add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#6a8ab0")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var names := []
	for k in VA.Manifest.ASSETS:
		if String(VA.Manifest.ASSETS[k]).contains("/" + cat + "/"):
			names.append(k)
	names = names.slice(page * 12, page * 12 + 12)
	var cols := 4
	var i := 0
	for n in names:
		var bb: AABB = VA.aabb(n)
		var mi: MeshInstance3D = VA.instance(n, 2.4) if bb.size.y >= maxf(bb.size.x, bb.size.z) else VA.instance(n, -1.0, 2.6)
		mi.position += Vector3((i % cols) * 3.2, 0, (i / cols) * 3.4)
		root.add_child(mi)
		var l := Label3D.new()
		l.font = UIKit.font_body()
		l.text = n
		l.font_size = 40
		l.pixel_size = 0.008
		l.outline_size = 8
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = Vector3((i % cols) * 3.2, 2.5, (i / cols) * 3.4 + 0.8)
		root.add_child(l)
		i += 1
	var rows := int(ceil(names.size() / float(cols)))
	var cam := Camera3D.new()
	root.add_child(cam)
	var center := Vector3((cols - 1) * 1.6, 0, (rows - 1) * 1.7)
	cam.fov = 45
	cam.position = center + Vector3(0, 7.5, 9.5)
	cam.look_at(center, Vector3.UP)
	cam.current = true


## Close-up of the player character from four sides (test scene "hero").
func _hero_gallery() -> void:
	var VPer = load("res://scripts/gfx/voxel_person.gd")
	var root := Node3D.new()
	view.add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#7aa0c8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	# --body=female --top=3a6ab8 --trousers=... --hair=... --eyes=... --pack_colour=...: the hero as the character
	# creator can make them
	var look := {"face": "hero"}
	for k in ["body", "top", "trousers", "hair", "eyes", "pack_colour", "person", "hairdo"]:
		if _test.has(k):
			look[k] = _test[k] if not k in ["person", "hairdo"] else int(_test[k])
	if _test.has("model"):
		look = {"model": _test["model"]}
	# --pose=walk: side views an eighth of a stride apart (--speed: 1.7 a stroll, 4.6 the hero's jog, 7.8 a sprint);
	# --pose=talk: four moments a second apart of someone talking; --pose=sit: sitting, from four sides; --pose=kneel:
	# kneeling (a beaten trainer), from four sides (--at: seconds into sinking down, else settled);
	# --packs=1: the hero's pack in four colours (from behind)
	var walk: bool = _test.get("pose", "") == "walk"
	var act: String = _test.get("pose", "") if _test.get("pose", "") in ["talk", "sit", "kneel"] else ""
	# --pose=ready --weapon=slingshot|boomerang|bat: a trainer's weapon held ready, from four sides; --pose=throw|
	# boomerang|catch|swing: four moments of its use (--at=a,b,c,d seconds in), from three-quarters front (--view=side)
	var weapon_pose: String = _test.get("pose", "") if _test.get("pose", "") in ["ready", "throw", "boomerang", "catch", "swing"] else ""
	var dirs := [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]
	for i in 4:
		# --trainer=n: four route trainers (random looks from seed n on, in their camo)
		if _test.has("trainer"):
			var rng := RandomNumberGenerator.new()
			rng.seed = int(_test["trainer"]) + i
			look = MapGen.random_look(rng)
			look["outfit"] = "camo"
		if _test.has("packs"):
			look["pack_colour"] = ["#7a4a2a", "#b03a3a", "#3a5a8a", "#4a6a3a"][i]
		var rig: Node3D = VPer.build(look)
		VPer.face(rig, Vector2i(1, 0) if walk else (Vector2i(0, 1) if act == "talk" else ([Vector2i(0, -1), Vector2i(-1, 0)][int(_test.get("view", "0"))] if _test.has("packs") else dirs[i])))
		if walk:
			VPer.animate(rig, i * PI / 4.0 + float(_test.get("phase", "0")), float(_test.get("speed", "4.6")), 0.0)
		elif act == "talk":
			VPer.set_talking(rig, true, true)
			VPer.animate(rig, 0.0, 0.0, 10.0 + i * 1.1)
		elif act == "sit":
			var World = load("res://scripts/world/world.gd")
			World.seat(rig, dirs[i])
			VPer.animate(rig, 0.0, 0.0, 10.0 + i * 1.1)
		elif act == "kneel":
			# sinking down over --at seconds, a frame at a time as the game would
			VPer.set_pose(rig, "kneel", 0.0, not _test.has("at"))
			var at := float(_test.get("at", "0"))
			for k in int(at * 30.0) + 1:
				VPer.animate(rig, 0.0, 0.0, 10.0 + k / 30.0)
		elif weapon_pose != "":
			var kind: String = {"throw": "slingshot", "boomerang": "boomerang", "catch": "boomerang", "swing": "bat"}.get(weapon_pose, String(_test.get("weapon", "slingshot")))
			VPer.set_ready(rig, kind, true)
			if weapon_pose == "ready":
				VPer.animate(rig, 0.0, 0.0, 10.0)
			else:
				VPer.face(rig, Vector2i(1, 0) if _test.get("view", "") == "side" else Vector2i(1, 1))
				var ats := String(_test.get("at", "0.0,0.07,0.15,0.25")).split(",")
				VPer.set_action(rig, weapon_pose, 10.0)
				VPer.animate(rig, 0.0, 0.0, 10.0)
				VPer.animate(rig, 0.0, 0.0, 10.0 + float(ats[mini(i, ats.size() - 1)]))
		rig.position = Vector3(i * 1.4, 0, 0)
		root.add_child(rig)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 30
	cam.position = Vector3(2.1, 2.2, 5.6)
	cam.look_at(Vector3(2.1, 0.85, 0), Vector3.UP)
	cam.current = true


func _beast_gallery(page: int) -> void:
	var VB = load("res://scripts/gfx/voxel_beast.gd")
	var RaceDB = load("res://scripts/data/race_db.gd")
	var root := Node3D.new()
	view.add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#7aa0c8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var genes_list := []
	if page < 4:
		# the lines' forms, then the legendaries
		for i in range(page * 12, mini(page * 12 + 12, RaceDB.NORMAL_COUNT + RaceDB.LEGENDARY.size())):
			genes_list.append([RaceDB.race_name(i), RaceDB.genes(i)])
	else:
		# merges of final forms (Lv 40), some with a ghost
		for i in 12:
			var a := Beasts.create(i * 3, 40, i % 3 == 0)
			var b := Beasts.create((i * 7 + 13) % RaceDB.NORMAL_COUNT, 40)
			var c := Beasts.merge(a, b, true)
			genes_list.append([c.nickname, c.genes])
	var t0 := Time.get_ticks_msec()
	var Model = load("res://scripts/gfx/beast_model.gd")
	for i in genes_list.size():
		# (drawn as the game draws it: a new beast animated, a legendary its old model)
		var mi: Node3D = Model.rig(genes_list[i][1], 1.2)
		if mi == null:
			mi = MeshInstance3D.new()
			(mi as MeshInstance3D).mesh = VB.mesh(genes_list[i][1])
		mi.rotation.y = -0.6
		mi.position = Vector3((i % 4) * 2.6, 0, (i / 4) * 2.6)
		root.add_child(mi)
		var l := Label3D.new()
		l.font = UIKit.font_body()
		l.text = genes_list[i][0]
		l.font_size = 36
		l.pixel_size = 0.008
		l.outline_size = 8
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = mi.position + Vector3(0, 2.2, 0.6)
		root.add_child(l)
	print("built %d beasts in %d ms" % [genes_list.size(), Time.get_ticks_msec() - t0])
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 40
	cam.position = Vector3(3.9, 6.5, 10.5)
	cam.look_at(Vector3(3.9, 0.6, 2.6), Vector3.UP)
	cam.current = true


func _style_gallery(which: String) -> void:
	var VBld = load("res://scripts/gfx/voxel_buildings.gd")
	var root := Node3D.new()
	view.add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#86a8cc")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 25, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("#6a9a4a")
	ground.material_override = gm
	root.add_child(ground)
	var specs := []
	if which == "special":
		specs = [["coastal", "arena", 8, 5], ["coastal", "skytower", 3, 3], ["steampunk", "electronics", 5, 3], ["steampunk", "ceo_tower", 5, 4], ["gothic", "cathedral", 8, 7], ["western", "hideout", 4, 3], ["jungle", "temple", 6, 4]]
	else:
		for shop in ["center", "apothecary", "house", "home", "bookstore", "cafe"]:
			specs.append([which, shop, 6 if shop == "center" else (4 if shop == "house" else 5), 4 if shop == "center" else 3])
	var x := 0.0
	var t0 := Time.get_ticks_msec()
	for sp in specs:
		var b := {"shop": sp[1], "w": sp[2], "d": sp[3], "x": 0, "y": 0, "door": Vector2i(int(sp[2]) / 2, int(sp[3]) - 1), "height": 2.6 if int(sp[3]) >= 4 else 2.2, "seed": 3, "glow": "#5ad06a"}
		var n: Node3D = VBld.build(b, sp[0])
		n.position = Vector3(x + float(sp[2]) / 2.0, 0, 0)
		root.add_child(n)
		x += float(sp[2]) + 1.5
	print("built buildings in %d ms" % (Time.get_ticks_msec() - t0))
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 45
	cam.position = Vector3(x / 2.0, 9.0, 15.0)
	cam.look_at(Vector3(x / 2.0, 1.5, 0), Vector3.UP)
	cam.current = true


## Triangles per mesh in a world (perf test): which meshes cost the most, counting every multimesh instance.
func _perf_breakdown(root: Node) -> void:
	var tally := {}
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var mesh: Mesh = null
		var count := 1
		var shadow := false
		if n is MultiMeshInstance3D and n.multimesh != null:
			mesh = n.multimesh.mesh
			count = n.multimesh.instance_count
			shadow = n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif n is MeshInstance3D:
			mesh = n.mesh
			shadow = n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mesh == null:
			continue
		var tris := 0
		for s in mesh.get_surface_count():
			var arr := mesh.surface_get_arrays(s)
			var idx = arr[Mesh.ARRAY_INDEX]
			tris += (idx.size() if idx != null else arr[Mesh.ARRAY_VERTEX].size()) / 3
		var key := "%s %s#%d%s" % [n.get_class(), mesh.resource_path.get_file() if mesh.resource_path != "" else mesh.get_class(), mesh.get_instance_id() % 10000, " (shadow)" if shadow else ""]
		if not tally.has(key):
			tally[key] = [0, 0]
		tally[key][0] += tris * count
		tally[key][1] += count
	var keys := tally.keys()
	keys.sort_custom(func(a, b): return tally[a][0] > tally[b][0])
	for k in keys.slice(0, 18):
		print("    %9d tris  x%-5d %s" % [tally[k][0], tally[k][1], k])
