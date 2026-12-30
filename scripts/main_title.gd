extends "res://scripts/main_base.gd"
## Part of main.gd: the title screen.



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
	# (ready-made test saves in every Android build, for now)
	load("res://scripts/data/preset_saves.gd").install()
	await get_tree().process_frame
	if _test.get("title_precompile", "1") == "1":
		precompile_shaders()
	while true:
		var items := []
		# (--saves=0: a test run shows the title as a first launch would)
		if GameState.has_save() and _test.get("saves", "1") == "1":
			if GameState.latest_slot() >= 0:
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
			var cover := UI.swirl_cover()
			UI.root.add_child(cover)
			cover.set_progress(0.1)
			await get_tree().process_frame
			GameState.new_game(made["name"], made["look"])
			_clear_title()
			await _begin_adventure(cover)
			return


## Only New Game plays the prologue; loading a save keeps its normal map transition.
func _opening(at := 0.0, hold := false) -> Node3D:
	var film = _mount_opening(load("res://scripts/story/opening.gd"))
	film.start(at, hold)
	return film


func _mount_opening(script: GDScript) -> Node3D:
	_transitioning = true
	UI.allow_pause = false
	UI.controls.set_title_mode(true)
	if is_instance_valid(world):
		view.remove_child(world)
		world.queue_free()
		world = null
	screen.modulate.a = 1.0
	var film = script.new()
	_cinematic = film
	view.add_child(film)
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
	Prefs.lift_frame_cap(true)
	await set_world.build(id, true)
	Prefs.lift_frame_cap(false)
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


func _begin_adventure(cover: Control = null) -> void:
	var film
	if cover:
		var script := await wait_for_script("res://scripts/story/opening.gd")
		film = _mount_opening(script)
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		await film.prepare_opening(cover)
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await get_tree().process_frame
		cover.set_progress(1.0)
		await get_tree().process_frame
		await UI.leave_swirl(cover)
		UI.controls.release_touch_inputs()
		# Start the clock and accept skip only once the film is visible.
		film.start()
	else:
		film = _opening()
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
