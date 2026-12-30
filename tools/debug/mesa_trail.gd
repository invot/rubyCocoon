extends RefCounted
## Walk the detour, battle Tuck for the tools, and exercise the repaired crossing and an older save.
const Maps = preload("res://scripts/world/map_loader.gd")
const MapGen = preload("res://scripts/world/map_gen.gd")
const Elev = preload("res://scripts/world/elevation.gd")
const Desert = preload("res://scripts/world/scaraba_desert.gd")
const Beasts = preload("res://scripts/core/beasts.gd")
const Rubywave = preload("res://scripts/story/rubywave.gd")
const WEST_BANK := Vector2i(13, 50)
const EAST_BANK := Vector2i(24, 50)
## where you stand to talk to Bridgeman Cal (his tile is just north)
const CAL_SPOT := Vector2i(25, 50)
## the tile below the way out north, to the Scaraba Desert
const NORTH_END := Vector2i(19, 1)
const TOOLS := "mesa_bridge_tools"
const REPAIRED := "mesa_bridge_repaired"
const CAVE := "route5#3"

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
	var trail_steps: int = await _walk(main, NORTH_END)
	await main._go("route4", WEST_BANK)
	var long_way: int = await _walk(main, EAST_BANK)
	_check(long_way > WEST_BANK.distance_to(EAST_BANK) * 3, "the far bank is reachable via the mountain detour")
	# the straight climb from the east bank replaces the old canyon-head loop
	var old_loop := [Vector2i(30, 18), Vector2i(30, 23), Vector2i(6, 34), Vector2i(6, 37), Vector2i(30, 37), Vector2i(32, 45)]
	_check(old_loop.all(func(p: Vector2i) -> bool: return MapGen.get_t(main.world.map, p.x, p.y) != MapGen.PATH),
		"the old canyon-head loop is no longer path")
	var new_trail := [Vector2i(26, 48), Vector2i(26, 37), Vector2i(26, 25), Vector2i(26, 13), Vector2i(19, 11)]
	_check(new_trail.all(func(p: Vector2i) -> bool: return MapGen.get_t(main.world.map, p.x, p.y) == MapGen.PATH),
		"the straight north trail runs from the bridge landing to the mesa top")
	var to_barn: int = await _walk(main, Vector2i(11, 11))
	_check(to_barn > 0 and to_barn <= 60, "the straight trail reaches the kennel barn from the bridge in %d steps" % to_barn)
	await main._go("route4", EAST_BANK)
	await _walk(main, CAL_SPOT)
	main.world.facing = Vector2i.UP
	await main.world._interact()
	_check(GameState.flag("mesa_builder_asked") and not GameState.flag(REPAIRED), "Cal points to the cave and still needs his tools")
	var to_desert: int = await _walk(main, NORTH_END)
	_check(to_desert > 0 and to_desert <= 60, "the straight trail reaches the desert exit from Cal's landing in %d steps" % to_desert)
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
	_check(main.world.map["floors"] == 1 and main.world.map["front_doors"].size() == 1, "the cave is one long descent with one way in")
	# (the incense keeps beasts away from this walk: set some down by hand to see where they may go)
	for i in 12:
		main.world._spawn_wild(2.0)
	_check(main.world._wild_target > 0 and not main.world.wilds.is_empty(), "wild beasts roam the cave's ledges")
	_check(main.world.wilds.all(func(w): return Elev.surface(main.world.map, w["pos"]) > Elev.surface(main.world.map, main.world.map["anchors"]["scaraba_bever"])),
		"none of them roam Tuck's own floor")
	for w in main.world.wilds:
		w["node"].queue_free()
	main.world.wilds.clear()
	var chest_at: Vector2i = main.world.map["chests"][0]["pos"]
	if await _walk(main, chest_at + Vector2i.DOWN) < 0:
		return
	main.world.facing = Vector2i.UP
	await main.world._interact()
	_check(GameState.flag(main.world.map["chests"][0]["flag"]), "the chest part-way down can be opened")
	var tuck: Vector2i = main.world.map["anchors"]["scaraba_bever"]
	if await _walk(main, tuck + Vector2i.DOWN) < 0:
		return
	main.world.facing = Vector2i.UP
	await main.world._interact()
	_check(not GameState.flag(Story.TUCK_DEFEATED) and GameState.item_count(TOOLS) == 0
		and GameState.item_count(Rubywave.DIAMOND) == 0, "Tuck keeps both rewards when the player cannot battle")
	GameState.party = [Beasts.create(54, 42), Beasts.create(51, 42)]
	GameState.set_flag("has_starter")
	await main.world._interact()
	_check(GameState.flag(Story.TUCK_DEFEATED) and GameState.item_count(TOOLS) == 1
		and GameState.item_count(Rubywave.DIAMOND) == 1, "beating Tuck earns the Tools and Diamond")
	_check(GameState.flag(Desert.DIAMOND_CHEST_FLAG), "Tuck's reward empties the original diamond chest")
	await main.world._interact()
	_check(GameState.item_count(TOOLS) == 1 and GameState.item_count(Rubywave.DIAMOND) == 1,
		"talking to defeated Tuck again grants no duplicate rewards")
	var exit: Vector2i = main.world.map["front_doors"][0]
	await _walk(main, exit + Vector2i.DOWN)
	main.world._step(Vector2i.UP, false)
	await main._settle("route5")
	_check(main.world.player_pos == front and is_zero_approx(main.world.tile_pos(front).y), "the back-wall door returns to ground level at the cliff")
	var chest: Dictionary = main.world.npcs.get(Desert.DIAMOND, {})
	_check(chest.get("chest", "") == Desert.DIAMOND_CHEST_FLAG and GameState.flag(chest["chest"]),
		"the lone-palm chest shares Tuck's Diamond claim")
	var back := _along(Desert.route(false), front)
	back.reverse()
	for p: Vector2i in back:
		await _walk(main, p)
	await _walk(main, Desert.SOUTH + Vector2i.UP)
	main.world._step(Vector2i.DOWN, false)
	await main._settle("route4")
	await _walk(main, CAL_SPOT)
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
	var repaired_steps: int = await _walk(main, NORTH_END)
	_check(repaired_steps > 0 and repaired_steps + 12 <= trail_steps,
		"the shortcut cuts the shore-to-desert walk from %d to %d steps" % [trail_steps, repaired_steps])
	await _walk(main, Vector2i(10, 72))
	GameState.receive_item("bat")
	main.world.facing = Vector2i.UP
	await main.world._interact()
	main.world.facing = Vector2i.RIGHT
	await main.world._interact()
	_check(GameState.flag("weapon_route4_mesa_rock") and main.world._walkable(Vector2i(11, 72)),
		"Wren's moved boulder can still be broken and keeps its original save flag")
	_check(GameState.save_game(8) and GameState.load_game(8), "the repaired bridge state can be saved and loaded")
	await main._go("route4", GameState.pos)
	_check(GameState.flag(REPAIRED) and main.world._can_step(WEST_BANK, WEST_BANK + Vector2i.RIGHT)
		and GameState.flag(Story.TUCK_DEFEATED) and GameState.item_count(Rubywave.DIAMOND) == 1,
		"the restored save keeps the bridge open, Tuck defeated and the Diamond in the bag")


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
	for i in 2000:
		if not world.moving and world._path.is_empty():
			break
		await main._wait(0.1)
	var arrived: bool = world.player_pos == goal
	_check(arrived, "walked to %s on %s%s" % [goal, world.map_id, "" if arrived else " (stopped at %s)" % world.player_pos])
	return steps if arrived else -1


func _shots(main, dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for view in [
			["mesa-broken", "route4", WEST_BANK],
			["mesa-switchbacks", "route4", Vector2i(30, 77)],
			["mesa-boulder", "route4", Vector2i(8, 74)],
			["mesa-cliff-cave", "route5", Desert.BEVER_CAVE + Vector2i(0, 3)],
			["bever-cave-entry", CAVE, Vector2i(7, 2)],
			["bever-cave-ladder", CAVE, Vector2i(9, 10)],
			["bever-cave-chest", CAVE, Vector2i(4, 13)],
			["bever-cave-lower", CAVE, Vector2i(9, 19)],
			["bever-tuck", CAVE, Vector2i(8, 29)],
			["mesa-repaired", "route4", Vector2i(18, 50)],
			["mesa-landing", "route4", Vector2i(26, 48)],
			["mesa-ramp", "route4", Vector2i(26, 25)],
			["mesa-shelf", "route4", Vector2i(26, 36)],
			["mesa-top", "route4", Vector2i(26, 18)],
			["mesa-turn", "route4", Vector2i(19, 11)],
			["mesa-barn", "route4", Vector2i(12, 11)],
		["mesa-entry", "route4", Vector2i(12, 92)]]:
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
		if view[0] == "bever-tuck":
			GameState.party = [Beasts.create(54, 42), Beasts.create(51, 42)]
			GameState.set_flag("has_starter")
			Engine.time_scale = 1.0
			UI.auto = false
			main.world.facing = Vector2i.LEFT
			main.world._interact()
			await main._wait(3.0)
			main._save_shot(dir.path_join("bever-tuck-talk.png"))
			UI.auto = true
			UI.clear_all()
			Engine.time_scale = 3.0
			await main._settle(view[1])
