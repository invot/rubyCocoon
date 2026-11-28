extends RefCounted
## Entering, getting lost, and following the trail in the continuous Scaraba Desert.
const Layout = preload("res://scripts/world/desert_layout.gd")
const Desert = preload("res://scripts/world/scaraba_desert.gd")
const WorldDB = preload("res://scripts/data/world_db.gd")
const StarLocks = preload("res://scripts/world/star_locks.gd")
const Rubywave = preload("res://scripts/story/rubywave.gd")
static var _lost_note := ""


static func arrive(id: String, spawn) -> void:
	if id != "route5":
		return
	if spawn is String and spawn in ["north", "south"]:
		GameState.set_flag(Desert.ENTRY, "sundown" if spawn == "north" else "route4")
		GameState.set_flag(Desert.PROGRESS, 1)


static func show_arrival_note() -> void:
	if not _lost_note.is_empty():
		UI.toast(_lost_note)
		_lost_note = ""


static func entry() -> String:
	return "sundown" if GameState.flags.get(Desert.ENTRY, "") == "sundown" else "route4"


static func on_step(world) -> bool:
	if not world.map.get("streamed_desert", false):
		return false
	if await Rubywave.solve_on_step(world):
		return true
	if Desert.open(GameState.flags):
		var points := Desert.route_from(entry())
		var progress := int(GameState.flags.get(Desert.PROGRESS, 0))
		var next := Desert.advance(world.player_pos, points, progress)
		if next != progress:
			GameState.set_flag(Desert.PROGRESS, next)
	return false


static func use_exit(world, ex: Dictionary) -> bool:
	if world.map_id != "route5":
		return true
	var origin := entry()
	var gate := String(ex.get("desert_gate", ""))
	if not gate.is_empty() and ex["to"] == origin:
		return true
	if not gate.is_empty() and Desert.open(GameState.flags) and int(GameState.flags.get(Desert.PROGRESS, 0)) == Desert.ROUTE.size():
		if ex["to"] == "sundown":
			GameState.set_flag("desert_crossed")
		return true
	# The dunes take you back to the entrance you used, with your progress and bag.
	ex["to"] = origin
	ex["spawn"] = "south" if origin == "sundown" else "north"
	ex["face"] = Vector2i.UP if origin == "sundown" else Vector2i.DOWN
	_lost_note = "You lost your bearings in the dunes and wound up back at %s." % WorldDB.map_name(origin)
	return true


## Valkoog's doors, shut (Places.knock): a star is cut across them, and its points light in the star's order, then
## they wait for a gust no water stone can make. Reading them sets valkoog_read (the twins open them: WP4, WP6).
static func valkoog_doors(world) -> void:
	var first := not GameState.flag("valkoog_read")
	GameState.set_flag("valkoog_read")
	for i in Layout.STAR.size():
		Sfx.flute_note(StarLocks.NOTES[int(Layout.STAR[i]) - 1])
		await GameState.main.get_tree().create_timer(0.35).timeout
	# with the twins along, their stones are the gust the doors were waiting for (WP6)
	if GameState.flag("met_twins") and not GameState.flag("twins_home") and not GameState.flag("guardian_air"):
		GameState.set_flag("valkoog_open")
		Sfx.secret_chime()
		await Story.say(["Tam and Saffi put their stones together and blow. The star on the doors flares through its order and holds, burning.",
			"With a long grinding of sand, Valkoog's doors swing inward. A stair runs up beyond them into the dark."])
		if world != null and GameState.main != null:
			await GameState.main.reload_map()
		return
	await Story.say(["A great star is carved across the doors. As you touch them, its points glow one by one: one, three, five, two, four, and the top again.",
		"Then nothing. The doors seem to be waiting for something. A breath of wind, maybe, stronger than any you can make."]
		if first else ["The star on the doors glows through its order and fades. They're still waiting for a wind."])
	if first and GameState.has_stone("water"):
		await Story.say(["You hold up the water stone. A little mist drifts from it, and the doors ignore it completely."])
