extends RefCounted
## The wind temple's plate rooms, played (docs/wind-pieces-format.md): floor plates held by the hero or a twin, mouths
## in the walls that gust the hero off a path, updrafts that carry them over, singing pillars and the great pinwheel.
## The rules are wind_puzzle.gd's (plate_*), the models wind_pieces.gd's, the twins twin_followers.gd's; air_temple.gd
## hands a room here when its "wind" is {"kind": "plates"}. A room starts afresh each time it's walked into, both twins
## at the hero's side; only a turned pinwheel and a hall once crossed are remembered (their flags).

const Wind = preload("res://scripts/world/wind_puzzle.gd")
const Pieces = preload("res://scripts/gfx/wind_pieces.gd")
const Elev = preload("res://scripts/world/elevation.gd")
const ScarabaTown = preload("res://scripts/story/scaraba_town.gd")
const Followers = preload("res://scripts/story/twin_followers.gd")
const SendHud = preload("res://scripts/ui/twin_send_hud.gd")

const WHO := ["Tam", "Saffi"]
## what each pillar sings, note 1 to 6
const NOTES := [392.0, 440.0, 523.0, 587.0, 659.0, 784.0]
const BLOW_TIME := 0.09
const LIFT_TIME := 0.75
const LIFT_HEIGHT := 1.5
## what a tap picks of a mouth in the wall (wind_pieces.gd hole), from its tile's middle
const HOLE_BOUNDS := AABB(Vector3(-0.45, 0.0, -0.45), Vector3(0.9, 1.2, 0.9))

## The room being played: its key, its pieces and its state (wind_puzzle.gd plate_state).
static var room := ""
static var pcs := {}
static var st := {}
## Called (pillar id, its note 1-6) each time wind starts to reach a pillar: a later room's song puzzle listens here.
static var on_note := Callable()

static var _singing := {}
static var _down := {}


static func _key(map: Dictionary) -> String:
	return String(map.get("room_key", ""))


static func _here(world) -> bool:
	return is_instance_valid(world) and room == _key(world.map) and Wind.plate_room(world.map)


static func twins_along() -> bool:
	return GameState.flag("twins_found") or (GameState.flag("met_twins") and not GameState.flag("twins_home"))


static func pin_flag(id: String) -> String:
	return String(pcs[id].get("flag", "wind_pin_%s_%s" % [room, id]))


# ---------------------------------------------------------------- the objects
## The room's solid pieces (holes, pillars, pinwheels) as story objects. Plates and updrafts are floor: on_enter draws
## them.
static func objects(map: Dictionary) -> Array:
	_begin(map)
	var out := []
	for id in pcs:
		var pc: Dictionary = pcs[id]
		if String(pc["kind"]) in Wind.FLOORED:
			continue
		var piece := {"kind": "story", "id": "wind_piece", "piece": String(id), "name": "", "pos": pc["at"],
			"scene": _piece_node(pc), "facing": Vector2i.DOWN, "still": true}
		if String(pc["kind"]) == "hole":
			# (a squat block: a tap over it reaches the door behind it rather than a person's height of empty air)
			piece["pick_bounds"] = HOLE_BOUNDS
		out.append(piece)
	return out


## A hall once crossed stays still ("wind": {"done_at": the tile before its far door}), so the way back is open.
static func quiet_flag(key: String) -> String:
	return "wind_quiet_" + key


## Stills the hall when the hero stands at, or beyond, its "done_at". True the one time it does.
static func _crossed(world) -> bool:
	var at: Variant = Wind.rules(world.map).get("done_at", null)
	if at == null or st["turned"].has(Wind.QUIET):
		return false
	var p: Vector2i = st["hero"]
	if p.y != at.y or p.x < at.x:
		return false
	GameState.set_flag(quiet_flag(room))
	st["turned"] = (st["turned"] as Dictionary).duplicate()
	st["turned"][Wind.QUIET] = true
	return true


static func _begin(map: Dictionary) -> void:
	room = _key(map)
	pcs = Wind.pieces(map)
	var turned := {}
	for id in pcs:
		if String(pcs[id]["kind"]) == "pinwheel" and GameState.flag(pin_flag(id)):
			turned[String(id)] = true
	if GameState.flag(quiet_flag(room)):
		turned[Wind.QUIET] = true
	st = Wind.plate_state(Vector2i(-1, -1), turned)
	_singing = {}
	_down = {}


static func _piece_node(pc: Dictionary) -> Node3D:
	match String(pc["kind"]):
		"hole":
			var syms := []
			for id in pc.get("stop", []) + pc.get("open", []):
				syms.append(String(pcs.get(String(id), {}).get("symbol", "")))
			return Pieces.hole(String(pc.get("dir", "v")), syms)
		"pillar":
			return Pieces.pillar(int(pc.get("note", 1)))
		"pinwheel":
			var n := Pieces.pinwheel()
			n.scale = Vector3.ONE * 1.3
			return n
	return Node3D.new()


## The symbol of the first plate (or the pinwheel's swirl) that wakes an updraft.
static func _wake_symbol(pc: Dictionary) -> String:
	for id in pc.get("wake", []):
		var w: Dictionary = pcs.get(String(id), {})
		if w.has("symbol"):
			return String(w["symbol"])
	return ""


# ---------------------------------------------------------------- walking in
static func on_enter(world) -> void:
	if room != _key(world.map):
		_begin(world.map)
	st["hero"] = world.player_pos
	st["twins"] = ["", ""]
	st["slow"] = []
	var gfx := _gfx(world)
	gfx.build_chasm(world.map, func(p: Vector2i) -> bool: return Wind.chasm(world.map, p),
		func(p: Vector2i) -> bool: return _floor(world.map, p),
		func(p: Vector2i) -> float: return _ledge(world.map, p))
	for id in pcs:
		var pc: Dictionary = pcs[id]
		var node: Node3D = null
		match String(pc["kind"]):
			"plate":
				node = Pieces.plate(String(pc.get("symbol", "")))
				node.name = "Plate_" + String(id)
			"updraft":
				var ways := []
				for w in Wind.lift_ways(world.map, pcs, id):
					ways.append([w[0], world.tile_pos(w[1]) - world.tile_pos(pc["at"])])
				node = gfx.lift_vent(_wake_symbol(pc), ways)
				node.name = "Up_" + String(id)
		if node != null:
			node.position = world.tile_pos(pc["at"])
			gfx.add_child(node)
	if twins_along():
		var f: Node3D = world.get_node_or_null("TwinFollowers")
		if f == null:
			ScarabaTown._spawn_followers(world)
		else:
			f.sent.clear()
			f.regroup()
		# (a room drawn for its drop alone, the stair hall, has no plate to send them to)
		if not Wind.plate_ids(pcs).is_empty():
			UI.hud.add_child(SendHud.new().setup(world, order.bind(world), caption))
	_crossed(world)
	_refresh(world, true)


static func _floor(map: Dictionary, p: Vector2i) -> bool:
	return not Wind.solid_tile(map, p) and not Wind.chasm(map, p)


## Where a chasm's stone face beside tile p starts: its floor, or a flight's low end (the steps fill the rest).
static func _ledge(map: Dictionary, p: Vector2i) -> float:
	if not Elev.has(map) or not _floor(map, p):
		return 0.0
	var up := Elev.ramp_dir(map, p)
	return Elev.surface(map, p) if up == Vector2i.ZERO else Elev.edge(map, p, -up)


static func _gfx(world) -> Node3D:
	var g: Node3D = world.get_node_or_null("WindPieces")
	if g == null:
		g = Pieces.new()
		g.name = "WindPieces"
		world.add_child(g)
	return g


# ---------------------------------------------------------------- drawing
## Plates sunk or raised, shutters, streams, updrafts, pillars and pinwheels as the state has them. `quiet`: without
## sounds (walking in).
static func _refresh(world, quiet := false) -> void:
	var gfx := _gfx(world)
	var down := Wind.held(pcs, st)
	var wind := Wind.streams(world.map, pcs, st)
	var sources := {}
	for id in pcs:
		sources[id] = pcs[id]["at"]
	var lift := func(t: Vector2i) -> float: return Elev.surface(world.map, t)
	gfx.draw_wind(wind["paths"], sources, true, lift)
	var people := {}
	for n in world.npcs.values():
		if n.get("id", "") == "wind_piece":
			people[String(n.get("piece", ""))] = n.get("node", null)
	var pressed := false
	for id in pcs:
		var pc: Dictionary = pcs[id]
		var node: Node3D = people.get(String(id), null)
		match String(pc["kind"]):
			"plate":
				var plate: Node3D = gfx.get_node_or_null("Plate_" + String(id))
				if plate != null:
					Pieces.press_plate(plate, down.has(String(id)))
				pressed = pressed or (down.has(String(id)) and not _down.has(String(id)))
			"updraft":
				var up: Node3D = gfx.get_node_or_null("Up_" + String(id))
				if up != null:
					Pieces.wake_vent(up, Wind.awake(pc, down, st))
			"hole":
				if node != null:
					Pieces.shut_hole(node, not Wind.blowing(pc, down, st))
			"pillar":
				if node != null:
					(node.get_node("Glow") as Node3D).visible = wind["sung"].has(id)
			"pinwheel":
				if node != null:
					gfx.spin(node.find_child("Petals", true, false), 2, -2.2 if st["turned"].has(String(id)) else 0.0)
	if pressed and not quiet:
		Sfx.play("lever")
	_down = down
	_sing(wind["sung"], quiet)


static func _sing(sung: Dictionary, quiet: bool) -> void:
	var fresh := sung.keys().filter(func(id): return not _singing.has(id))
	fresh.sort_custom(func(a, b): return int(pcs[a].get("note", 1)) < int(pcs[b].get("note", 1)))
	_singing = sung.duplicate()
	if quiet:
		return
	for id in fresh:
		var note := clampi(int(pcs[id].get("note", 1)), 1, NOTES.size())
		Sfx.flute_note(NOTES[note - 1])
		if on_note.is_valid():
			on_note.call(String(id), note)


# ---------------------------------------------------------------- the air on the hero
## A step in a plate room (Story.field_guide_on_step, through air_temple.gd): the plates take the hero's weight, then
## the air acts. True when it carried them off.
static func on_step(world) -> bool:
	if not _here(world):
		return false
	var from: Vector2i = st["hero"]
	var d: Vector2i = world.player_pos - from
	var now := st.duplicate()
	now["hero"] = world.player_pos
	now["dir"] = d if absi(d.x) + absi(d.y) == 1 else world.facing
	now["slow"] = Wind.plate_ids(pcs).filter(func(id): return pcs[id]["at"] == from)
	var next := Wind.plate_settle(world.map, pcs, now, true)
	var events: Array = next["events"]
	st = next
	var crossed := events.is_empty() and _crossed(world)
	_refresh(world)
	if not events.is_empty():
		await _carry(world, events)
		if not is_instance_valid(world):
			return true
		# (a gust can set the hero down past "done_at", one step from the door)
		crossed = _crossed(world)
		if crossed:
			_refresh(world)
	# (gaps only the gusts got you over are spanned from now on: the room is built again with its "bridges")
	if crossed and world.map.get("room", {}).has("bridges"):
		world._clear_path()
		await Story.say(["The mouths in the walls fall still. Stone grinds, and spans slide out across the gaps behind you."])
		GameState.main.reload_map()
		return true
	return not events.is_empty()


## Shoved along streams and lifted over on updrafts, as `events` (plate_settle) has it.
static func _carry(world, events: Array) -> void:
	world._clear_path()
	world.busy = true
	var player: Node3D = world.player
	var at: Vector3 = player.position
	var tw: Tween = world.create_tween()
	var gusting := false
	for e in events:
		var to: Vector3 = world.tile_pos(e[1])
		if String(e[0]) == "blow":
			if not gusting:
				tw.tween_callback(Sfx.play.bind("wind"))
			gusting = true
			tw.tween_property(player, "position", to, BLOW_TIME)
		else:
			gusting = false
			tw.tween_callback(Sfx.play.bind("fly"))
			var start := at
			tw.tween_method(func(t: float): player.position = start.lerp(to, t) + Vector3(0, sin(PI * t) * LIFT_HEIGHT, 0),
				0.0, 1.0, LIFT_TIME)
		at = to
	await tw.finished
	if not is_instance_valid(world):
		return
	world.player_pos = st["hero"]
	player.position = world.tile_pos(st["hero"])
	world.busy = false
	var f: Node3D = world.get_node_or_null("TwinFollowers")
	if f != null:
		f.regroup()


# ---------------------------------------------------------------- orders
static func caption(i: int) -> String:
	var at := String(st["twins"][i])
	if at == "":
		return "Send %s" % WHO[i]
	return "%s: %s" % [WHO[i], Pieces.symbol_name(String(pcs[at].get("symbol", "")))]


## The hero's stride finishes first (and the plates take their weight), so an order is never worked out over a step
## still under way. False when that step took the choice away: a gust has them, or they've left the room.
static func _settle(world) -> bool:
	world._clear_path()
	if world.moving:
		# (held still, so a key kept down doesn't start the next step)
		var was: bool = world.frozen
		world.frozen = true
		while is_instance_valid(world) and world.moving:
			await world.get_tree().process_frame
		if not is_instance_valid(world):
			return false
		world.frozen = was
	return _here(world) and not world.busy


## Twin `i`'s button: which plate to stand on, or back to the hero.
static func order(i: int, world) -> void:
	if not _here(world) or world.busy or world.frozen or UI.busy():
		return
	if not await _settle(world) or UI.busy():
		return
	var ids := Wind.plate_ids(pcs).filter(func(id): return st["twins"][0] != id and st["twins"][1] != id)
	var items := ids.map(func(id): return "%s plate" % Pieces.symbol_name(String(pcs[id].get("symbol", ""))))
	if String(st["twins"][i]) != "":
		ids.append("")
		items.append("Call %s back" % WHO[i])
	# (cancel_button: the rows shrink to fit a phone rather than scroll, as a talk menu's do)
	var pick: int = await UI.choose("Send %s where?" % WHO[i], items, {"cancel_button": true})
	if pick >= 0 and pick < ids.size() and _here(world):
		await send(world, i, String(ids[pick]))


## Sends twin `i` (0 Tam, 1 Saffi) to plate `id`, or calls them back with "". False when it can't be done.
static func send(world, i: int, id: String) -> bool:
	if not _here(world) or world.busy:
		return false
	if not await _settle(world):
		return false
	var now := st.duplicate()
	now["hero"] = world.player_pos
	var next := Wind.plate_send(world.map, pcs, now, i, id)
	if next.is_empty():
		return false
	world._clear_path()
	world.busy = true
	var f: Node3D = world.get_node_or_null("TwinFollowers")
	if f != null:
		if id == "":
			f.recall(i)
		else:
			f.send(i, world.tile_pos(pcs[id]["at"]))
	Sfx.play("jump")
	await world.get_tree().create_timer(Followers.HOP_TIME).timeout
	if not is_instance_valid(world):
		return false
	world.busy = false
	st = next
	_refresh(world)
	var events: Array = next.get("events", [])
	if not events.is_empty():
		await _carry(world, events)
	return true


# ---------------------------------------------------------------- talking
static func talk(world, n: Dictionary) -> void:
	var id := String(n.get("piece", ""))
	if not pcs.has(id) or not _here(world):
		return
	var pc: Dictionary = pcs[id]
	match String(pc["kind"]):
		"hole":
			await Story.say(["A round mouth in the wall, breathing hard enough to sweep you off your feet."
				if Wind.blowing(pc, Wind.held(pcs, st), st) else "A mouth in the wall, its bronze shutter down. Quiet, for now."])
		"pillar":
			await Story.say(["A carved pillar with a little mouth in its side. When the wind blows in, it sings."])
		"pinwheel":
			await _turn_pinwheel(world, id)


static func _turn_pinwheel(world, id: String) -> void:
	var pc: Dictionary = pcs[id]
	if st["turned"].has(id):
		await Story.say(["The great pinwheel wheels round and round, humming."])
		return
	var needs := String(pc.get("needs_flag", ""))
	# ("stone": the wind stone turns it; the great hall's, met before anyone has taught Gust)
	var stone: bool = pc.get("stone", false)
	if (needs != "" and not GameState.flag(needs)) or not (stone or GameState.learned_spell("gust")):
		await Story.say(["A great pinwheel, taller than you. No breeze here is strong enough to turn it."])
		return
	if stone:
		await Story.say(["You hold the wind stone up to the great pinwheel. It creaks, and begins to turn."])
	elif not await Story.field_cast(world, "gust", "Cast Gust at the great pinwheel?"):
		return
	if not _here(world):
		return
	GameState.set_flag(pin_flag(id))
	var now := st.duplicate()
	now["hero"] = world.player_pos
	st = Wind.plate_turn(world.map, pcs, now, id)
	Sfx.play("fly")
	_refresh(world)
	var events: Array = st.get("events", [])
	if not events.is_empty():
		await _carry(world, events)
