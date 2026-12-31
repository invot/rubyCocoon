extends "res://scripts/main_title.gd"
## Part of main.gd: map transitions, save slots and battles.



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


func precompile_shaders() -> Dictionary:
	if not ShaderPrecompile.wanted() or is_instance_valid(_precompiler):
		return {}
	_precompiler = ShaderPrecompile.new()
	_precompiler.name = "ShaderPrecompile"
	add_child(_precompiler)
	Prefs.lift_frame_cap(true)
	var stats: Dictionary = await _precompiler.run(view)
	Prefs.lift_frame_cap(false)
	print("Shader precompile: ", stats)
	_precompiler.queue_free()
	_precompiler = null
	return stats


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
	Prefs.lift_frame_cap(true)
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
	Prefs.lift_frame_cap(false)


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
	GameState.visit(id, String(world.map.get("room_key", "")))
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
	world.begin_door_arrival()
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


## Picks one of the ten slots: the list on the left page, the selected save's snapshot and details on the right, and
## "A: Select" / "B: Cancel" hanging under the book's middle. Returns -1 if cancelled.
func pick_slot(title: String, only_filled := false, preview := true, start := 0) -> int:
	var slots: Array[int] = []
	var items := _slot_items(only_filled, slots)
	if items.is_empty():
		return -1
	if preview:
		# (the right-hand page already says where and when)
		for it in items:
			it.erase("desc")
	var start_row := maxi(0, slots.find(start))
	var opts := _slot_menu_opts({"width": 420, "rows": 10, "start": start_row}, preview)
	if preview:
		_show_slot_preview(slots[start_row])
		opts["on_focus"] = func(k): _show_slot_preview(slots[k])
	var c: int = await UI.choose(title, items, opts)
	_hide_slot_preview()
	return slots[c] if c >= 0 and c < slots.size() else -1


## The slots as menu rows: name and play time, with where and when in the description.
## only_filled skips empty slots; `slots` gets the real slot number of each row.
func _slot_items(only_filled: bool, slots: Array[int] = []) -> Array:
	var items := []
	for i in GameState.SLOT_COUNT:
		var info := GameState.slot_info(i)
		if info.is_empty():
			if only_filled:
				continue
			items.append({"text": "Slot %d" % (i + 1), "right": "empty", "desc": "An empty slot."})
		else:
			items.append({"text": "Slot %d   %s" % [i + 1, info["name"]], "right": GameState.time_text(info["play_time"]),
				"desc": "%s  ·  saved %s
%s" % [info["place"], info["date"], ", ".join((info["party"] as Array).slice(0, 3)) if not (info["party"] as Array).is_empty() else "No beasts yet"]})
		slots.append(i)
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
