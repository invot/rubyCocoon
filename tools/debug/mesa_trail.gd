extends RefCounted
## Walk the detour, take the tools from Tuck, and exercise the repaired crossing and an older save.
const Maps = preload("res://scripts/world/map_loader.gd")
const Elev = preload("res://scripts/world/elevation.gd")
const Desert = preload("res://scripts/world/scaraba_desert.gd")
const WEST_BANK := Vector2i(11, 17)
const EAST_BANK := Vector2i(22, 17)
const TOOLS := "mesa_bridge_tools"
const REPAIRED := "mesa_bridge_repaired"

var problems := 0


func run(main, opts: Dictionary) -> int:
	GameState.new_game("Mesa Trail")
	GameState.set_flag("intro_done")
	GameState.set_flag("river_restored")
	for n: Dictionary in Maps.load_map("route4", {})["npcs"]:
		GameState.set_flag(n["flag"])
	main.autoplay = true
	UI.auto = true
	Engine.time_scale = 3.0
	if opts.has("mesa_shots"):
		await _shots(main, opts["mesa_shots"])
	else:
		await _play(main)
	print("MESA TRAIL DONE: %d problem(s)" % problems)
	return problems


func _check(ok: bool, message: String) -> void:
	print("ok " if ok else "FAIL ", message)
	if not ok:
		problems += 1


func _play(main) -> void:
	GameState.incense_kind = -1
	GameState.incense_steps = 1000
	GameState.set_flag("puzzle_route4")
	GameState.set_flag("pushed_route4", [[10, 17, "boulder"]])
	await main._go("route4", WEST_BANK + Vector2i.RIGHT)
	_check(main.world._walkable(main.world.player_pos) and main.world.pushables.is_empty(),
		"an old save on the new canyon moves to safe ground without reviving maze boulders")
	_check(not main.world._can_step(WEST_BANK, WEST_BANK + Vector2i.RIGHT), "the broken bridge cannot be walked onto")
	await main._go("route4", "south")
	var trail_steps: int = await _walk(main, Vector2i(12, 1))
	await main._go("route4", WEST_BANK)
	var long_way: int = await _walk(main, EAST_BANK)
	_check(long_way > WEST_BANK.distance_to(EAST_BANK) * 3, "the far bank is reachable via the mountain detour")
	await _walk(main, Vector2i(23, 17))
	main.world.facing = Vector2i.UP
	await main.world._interact()
	_check(GameState.flag("mesa_builder_asked") and not GameState.flag(REPAIRED), "Cal points to the cave and still needs his tools")
	await _walk(main, Vector2i(12, 1))
	main.world._step(Vector2i.UP, false)
	await main._settle("route5")
	_check(main.world.map_id == "route5", "the north trail exit leads to the Scaraba Desert before repair")
	var cave: Dictionary = Maps.building_of(main.world.map, 3)
	var front: Vector2i = cave["door"] + Vector2i.DOWN
	_check(Elev.surface(main.world.map, front) == 0 and Elev.surface(main.world.map, front + Vector2i(0, -9)) >= 6,
		"the cave mouth opens at ground level below the high mesa")
	# (the desert is wide: along the pale trail, bend by bend, the way a tap-walk can reach)
	for p: Vector2i in _along(Desert.route(false), front):
		if await _walk(main, p) < 0:
			return
	if await _walk(main, front) < 0:
		return
	main.world.facing = Vector2i.UP
	await main.world._interact()
	await main._settle(cave["interior"])
	_check(main.world.map_id == cave["interior"] and not GameState.flag("met_sheriff"), "the cliff cave opens on the first desert visit")
	await _walk(main, Vector2i(6, 4))
	main.world.facing = Vector2i.LEFT
	await main.world._interact()
	await main.world._interact()
	_check(GameState.item_count(TOOLS) == 1, "Tuck hands over one tool roll")
	var exit: Vector2i = main.world.map["front_doors"][0]
	await _walk(main, exit + Vector2i.LEFT)
	main.world._step(Vector2i.RIGHT, false)
	await main._settle("route5")
	_check(main.world.player_pos == front and is_zero_approx(main.world.tile_pos(front).y), "the side door returns to ground level at the cliff")
	var back := _along(Desert.route(false), front)
	back.reverse()
	for p: Vector2i in back:
		await _walk(main, p)
	await _walk(main, Desert.SOUTH + Vector2i.UP)
	main.world._step(Vector2i.DOWN, false)
	await main._settle("route4")
	await _walk(main, Vector2i(23, 17))
	main.world.facing = Vector2i.UP
	await main.world._interact()
	await main._settle("route4")
	_check(GameState.flag(REPAIRED) and GameState.item_count(TOOLS) == 0 and main.world.map["rope_bridge"]["mended"],
		"returning the tools repairs the bridge and reloads its deck")
	await _walk(main, EAST_BANK)
	var shortcut: int = await _walk(main, WEST_BANK)
	_check(shortcut == WEST_BANK.distance_to(EAST_BANK) and shortcut < long_way, "the bridge is the direct route west")
	_check(await _walk(main, EAST_BANK) == shortcut, "the bridge works eastbound too")
	await main._go("route4", "south")
	var repaired_steps: int = await _walk(main, Vector2i(12, 1))
	_check(repaired_steps > 0 and repaired_steps + 12 <= trail_steps,
		"the shortcut cuts the shore-to-desert walk from %d to %d steps" % [trail_steps, repaired_steps])
	await _walk(main, Vector2i(7, 35))
	GameState.receive_item("bat")
	main.world.facing = Vector2i.UP
	await main.world._interact()
	main.world.facing = Vector2i.LEFT
	await main.world._interact()
	_check(GameState.flag("weapon_route4_mesa_rock") and main.world._walkable(Vector2i(6, 35)),
		"Wren's moved boulder can still be broken and keeps its original save flag")
	_check(GameState.save_game(8) and GameState.load_game(8), "the repaired bridge state can be saved and loaded")
	await main._go("route4", GameState.pos)
	_check(GameState.flag(REPAIRED) and main.world._can_step(WEST_BANK, WEST_BANK + Vector2i.RIGHT),
		"the restored save keeps the bridge open")


## The trail's bends (tiles, on the map) from its start up to the one nearest `goal`.
func _along(points: Array, goal: Vector2i) -> Array:
	var stop := 0
	for i in points.size():
		if (points[i] as Vector2).distance_to(Vector2(goal)) < (points[stop] as Vector2).distance_to(Vector2(goal)):
			stop = i
	var out := []
	for i in range(1, stop + 1):
		var p: Vector2 = points[i]
		out.append(Vector2i(clampi(floori(p.x), 1, Desert.SIZE.x - 2), clampi(floori(p.y), 1, Desert.SIZE.y - 2)))
	return out


func _walk(main, goal: Vector2i) -> int:
	var world = main.world
	world._walk_to([goal], Vector2i(-999, -999), true)
	var steps: int = world._path.size() + int(world.moving)
	for i in 500:
		if not world.moving and world._path.is_empty():
			break
		await main._wait(0.1)
	var arrived: bool = world.player_pos == goal
	_check(arrived, "walked to %s on %s%s" % [goal, world.map_id, "" if arrived else " (stopped at %s)" % world.player_pos])
	return steps if arrived else -1


func _shots(main, dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for view in [
			["mesa-broken", "route4", Vector2i(11, 17)],
			["mesa-switchbacks", "route4", Vector2i(28, 36)],
			["mesa-boulder", "route4", Vector2i(7, 37)],
			["mesa-cliff-cave", "route5", Desert.BEVER_CAVE + Vector2i(0, 3)],
			["mesa-bever", "route5#3", Vector2i(7, 5)],
			["mesa-repaired", "route4", Vector2i(16, 17)]]:
		if view[0] == "mesa-repaired":
			GameState.set_flag(REPAIRED)
		await main._go(view[1], view[2])
		await main._wait(2.5)
		main._save_shot(dir.path_join(view[0] + ".png"))
		if view[0] == "mesa-cliff-cave" and DisplayServer.get_name() != "headless":
			var cam: Camera3D = main.world.cam
			var lens := cam.fov
			cam.fov = 52.0
			await RenderingServer.frame_post_draw
			main._save_shot(dir.path_join("mesa-mountain.png"))
			cam.fov = lens
