extends RefCounted
## From the high street to the tower, through the workroom, and around the two exterior stair cuts.
const Maps = preload("res://scripts/world/map_loader.gd")
const Tower = preload("res://scripts/gfx/skytower_hut.gd")
var bad := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		bad += 1
		print("FAIL ", message)


func run(main, opts: Dictionary) -> void:
	main.get_window().title = "Ruby Cocoon - Kelpwick Sky Tower"
	UI.auto = true
	GameState.set_flag("island_peace")
	await main._go("kelpwick", "center")
	var b: Dictionary = main._bld("skytower")
	var arena: Dictionary = main._bld("arena")
	var base: Vector2i = b["door"] + Vector2i.DOWN
	var foot := base + Vector2i(2, 0)
	var room: String = b["interior"]
	var roof := Maps.floor_id(room, 2)
	check(b["y"] + b["d"] < arena["y"], "tower is behind the arena")
	check(main.world.tile_pos(base).y > main.world.tile_pos(arena["door"]).y, "tower is on higher ground")
	await main._walk_test([base])
	check(main.world.player_pos == base, "woods path connects the high street to the tower")
	if main.world.player_pos != base:
		await main._go("kelpwick", base)
	if _can_shoot(opts):
		var town = main.world
		var origin: Vector3 = town._spiral_origin()
		town.cam_free = true
		var focus: bool = town.cam.attributes.dof_blur_far_enabled
		town.cam.attributes.dof_blur_far_enabled = false
		town.cam.position = origin + Vector3(14.5, 12.5, 21.0)
		town.cam.look_at(origin + Vector3(1.1, 5.3, 2.7), Vector3.UP)
		await main._wait(0.4)
		_shot(main, opts, "grove")
		town.cam_free = false
		town.cam.attributes.dof_blur_far_enabled = focus
		await main._wait(0.55)
	await _direction(main, "move_up")
	await _settle(main, room)
	check(main.world.map_id == room, "the street door enters the workroom")
	if main.world.map_id != room:
		await main._go(room, "entry")
	var lobby = main.world
	var furniture: Dictionary = lobby.map["furniture"]
	check(lobby.npcs.size() == 1 and lobby.npcs.values()[0]["kind"] == "keeper", "one worker is on duty")
	check(lobby.stair_ways.is_empty() and lobby.map["exits"].size() == 1, "workroom has no stairs")
	check(furniture.values().filter(func(kind): return "crate" in kind).size() >= 8, "cargo fills the workroom")
	await main._walk_test([Vector2i(2, 4)])
	_shot(main, opts, "workroom")
	await main._walk_test([lobby.map["front_doors"][0]])
	await _settle(main, "kelpwick")
	await main._walk_test([foot])
	check(main.world.player_pos == foot, "street-side stair approach is reachable")
	await _traverse(main, opts, roof, true)
	if main.world.map_id != roof:
		await main._go(roof, "entry")
	check(main.world.npcs.values().any(func(n): return n.get("id", "") == "thunderhawk"), "Hoobertus operates on the deck")
	_shot(main, opts, "deck")
	await _traverse(main, opts, "kelpwick", false)
	check(main.world.map_id == "kelpwick" and main.world.player_pos == foot, "descent returns to the stair foot")
	UI.auto = false
	print("KELPWICK TOWER DONE: %d problem(s)" % bad)


func _traverse(main, opts: Dictionary, to: String, up: bool) -> void:
	var from = main.world
	var approach: Vector2i = from.map["spawns"]["from_spiral"]
	var start: Vector3 = from.tile_pos(approach)
	if from.player_pos != approach:
		check(false, "%s starts at %s instead of %s" % [from.map_id, from.player_pos, approach])
		return
	if UI.is_touch():
		var origin: Vector3 = from._spiral_origin()
		var at := origin + (Vector3(Tower.RUN_RADIUS, Tower.QUAY, 1.35) if up else Vector3(0.20, Tower.ROOF_Y, 2.12))
		from.tap_at(from.cam.unproject_position(at))
	else:
		_direction(main, "move_up")
	var began := false
	var cut := false
	var departure := "climb" if up else "descent"
	var finish := "arrival" if up else "return"
	var cutoff := Time.get_ticks_msec() + 8000
	while main.world == from and Time.get_ticks_msec() < cutoff:
		if is_instance_valid(from.player):
			var rise: float = from.player.position.y - start.y
			if not began and (rise > 0.33 if up else rise < -0.16) and UI.fade_rect.color.a < 0.30:
				began = true
				_shot(main, opts, departure)
			cut = cut or UI.fade_rect.color.a > 0.95
		await main.get_tree().process_frame
	var arrived := false
	var until := Time.get_ticks_msec() + 12000
	while Time.get_ticks_msec() < until:
		cut = cut or UI.fade_rect.color.a > 0.95
		if not is_instance_valid(main.world):
			await main.get_tree().process_frame
			continue
		if main.world.map_id == to and not main.world._climb.is_empty() and UI.fade_rect.color.a < 0.06:
			arrived = true
			_shot(main, opts, finish)
			break
		if main.world.map_id == to and not main.world.busy and not main.map_change_pending():
			break
		await main.get_tree().process_frame
	await _settle(main, to)
	check(began and cut and arrived, "%s visibly walks at both ends of a full black cut" % departure)
	var world = main.world
	check(world.map_id == to and world.player.position.is_equal_approx(world.tile_pos(world.player_pos)),
		"%s finishes at the playable tile centre (%s, %s, expected %s)" %
		[departure, world.map_id, world.player.position, world.tile_pos(world.player_pos)])


func _settle(main, id: String) -> void:
	var until := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < until:
		var world = main.world
		if is_instance_valid(world) and world.map_id == id and not main.map_change_pending() and not world.busy and not world.moving and world._climb.is_empty():
			return
		await main.get_tree().process_frame
	check(false, "map change to %s did not settle" % id)


func _direction(main, action: String) -> void:
	Input.action_press(action)
	await main._wait(0.08)
	Input.action_release(action)


func _can_shoot(opts: Dictionary) -> bool:
	return opts.has("shots") and DisplayServer.get_name() != "headless"


func _shot(main, opts: Dictionary, name: String) -> void:
	if _can_shoot(opts):
		main._save_shot("%s/%s.png" % [opts["shots"], name])
