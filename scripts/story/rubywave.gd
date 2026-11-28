extends RefCounted
## Rubywave Five debt scene and the five-person crossing puzzle.
const Desert = preload("res://scripts/world/scaraba_desert.gd")
const Person = preload("res://scripts/gfx/voxel_person.gd")
const NAMES := ["Riff", "Tempo", "Cadence", "Encore"]
const MODELS := [13, 29, 62, 74]
const SHIRTS := ["#b93646", "#3a6ab8", "#3a8a4a", "#7a4aa8"]
const POINT_NAMES := ["North", "Northeast", "Southeast", "Southwest", "Northwest"]
const WAIT_AT := [Vector2i(-5, 4), Vector2i(-2, 5), Vector2i(2, 5), Vector2i(5, 4)]
const ASSIGNMENTS := "desert_band_platforms"
const DIAMOND := "desert_diamond"


static func look(i: int) -> Dictionary:
	return {"model": "tf%d" % MODELS[i], "shirt": SHIRTS[i]}


static func assignments() -> Dictionary:
	return GameState.flags.get(ASSIGNMENTS, {})


static func people(map: Dictionary) -> Array:
	if not map.get("streamed_desert", false):
		return []
	var out := [{"kind": "story", "id": "desert_star", "name": "", "still": true,
		"pos": Desert.STAR + Vector2i(2, 7), "scene": _tablet()}]
	if GameState.flag("band_freed") and not Desert.open(GameState.flags):
		var placed := assignments()
		for i in NAMES.size():
			var point := int(placed.get(str(i), -1))
			out.append({"kind": "story", "id": "desert_musician", "name": NAMES[i], "member": i,
				"look": look(i), "pos": Desert.platform(point) if point >= 0 else Desert.STAR + WAIT_AT[i],
				"facing": Vector2i.UP, "still": true, "story": point < 0})
	return out


static func tablet() -> void:
	GameState.set_flag("desert_star_seen")
	if Desert.open(GameState.flags):
		await Story.say(["The five stones light the road. Follow it around each bend to reach Scaraba."])
	elif GameState.flag("band_freed"):
		await Story.say(["Five people, five points. Ask each musician to take a different platform, then stand on the last one."])
	else:
		await Story.say(["Five people must stand on the five points at once. Four musicians would be just enough company.",
			"Someone scratched a note below. “A caravan buried a chest beside the lone palm west of here.”"])


static func direct(world, n: Dictionary) -> void:
	if Desert.open(GameState.flags):
		await Story.say(["See you in Cogsworth!"], n["name"])
		return
	GameState.set_flag("desert_star_seen")
	# Keep the star in view through the question, the choice and the musician's walk.
	var camera: Camera3D = world.cam
	var focus: CameraAttributesPractical = camera.attributes
	var was_free: bool = world.cam_free
	var had_blur := focus.dof_blur_far_enabled
	var original := camera.transform
	world.cam_free = true
	focus.dof_blur_far_enabled = false
	var aim: Vector3 = world.tile_pos(Desert.STAR) + Vector3(8.0, 0, 2.2)
	camera.position = aim + Vector3(0, 19, 22)
	camera.look_at(aim)
	await _choose_platform(world, n)
	focus.dof_blur_far_enabled = had_blur
	world.cam_free = was_free
	if was_free:
		camera.transform = original


static func _choose_platform(world, n: Dictionary) -> void:
	var member := str(n["member"])
	var placed := assignments()
	var old_point := int(placed.get(member, -1))
	await Story.say(["Which point should I take?" if old_point < 0 else "Want me to take another point?"], n["name"])
	var choices := []
	for i in POINT_NAMES.size():
		choices.append({"text": "%s platform" % POINT_NAMES[i], "disabled": i == old_point or i in placed.values()})
	var point: int = await UI.choose("Choose a platform", choices,
		{"anchor": "right", "keep_anchor": true, "beside_pad": true, "cancel_button": true})
	if point < 0 or point >= POINT_NAMES.size() or choices[point]["disabled"]:
		return
	var goal := Desert.platform(point)
	var path := _platform_walk(world, n["pos"], goal)
	if path.is_empty():
		await Story.say(["Give me a little room to get over there."], n["name"])
		return
	await world.walk_npc_aside(n, path, Vector2i.UP)
	if n["pos"] == goal:
		placed[member] = point
		GameState.set_flag(ASSIGNMENTS, placed)
		_refresh_platforms(world)
		await Story.say(["All set. Take the last platform when we're in place." if placed.size() == 4 else "I'll hold this spot."], n["name"])


static func _platform_walk(world, start: Vector2i, goal: Vector2i) -> Array:
	var previous := {start: start}
	var queue := [start]
	var i := 0
	while i < queue.size() and not previous.has(goal):
		var tile: Vector2i = queue[i]
		i += 1
		for side in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
			var next: Vector2i = tile + side
			if Desert.PUZZLE_AREA.has_point(next) and next != world.player_pos and not previous.has(next) and world._walkable(next):
				previous[next] = tile
				queue.append(next)
	var path := []
	if not previous.has(goal):
		return path
	while goal != start:
		path.push_front(goal)
		goal = previous[goal]
	return path


static func solve_on_step(world) -> bool:
	if Desert.open(GameState.flags) or not GameState.flag("band_freed"):
		return false
	var placed := assignments()
	if placed.size() != NAMES.size():
		return false
	var occupied := placed.values()
	for i in POINT_NAMES.size():
		if world.player_pos == Desert.platform(i) and i not in occupied:
			world._clear_path()
			world.busy = true
			GameState.set_flag(Desert.SOLVED)
			GameState.set_flag(Desert.PROGRESS, 2)
			_refresh_platforms(world)
			world._ground_mesh.reveal_trail()
			Sfx.secret_chime()
			UI.toast("A trail to Scaraba appears in the sand.")
			await Story.say(["There it is! Keep to the pale sand around the bends. We'll see you at the show."], "Riff")
			for n in world.npcs.values():
				if n.get("id", "") == "desert_musician":
					world.remove_npc(n)
			world.busy = false
			return true
	return false


static func pay_debt(world) -> void:
	if not await Story.ask("Give Rosa the diamond to pay the band's debt?", "Rosa", "Give diamond", "Keep it"):
		return
	if not GameState.remove_item(DIAMOND):
		return
	GameState.set_flag("band_freed")
	GameState.set_flag("rubywave_tickets_promised")
	Sfx.secret_chime()
	await Story.say(["That'll cover every last cup. The Rubywave Five are free. I'll tear up the contract myself."], "Rosa")
	Sfx.music("saloon_free")

	# Hold the office's stage view and bring the whole band through the side door.
	var saved_free: bool = world.cam_free
	world.cam_free = true
	if world.room_walls != null:
		world.room_walls.open_door(Vector2i(0, 3))
	var group := Node3D.new()
	world.add_child(group)
	var musicians := []
	var marks := [Vector2(2.1, 3.65), Vector2(3.1, 4.55), Vector2(6.15, 4.4), Vector2(7.25, 4.0)]
	var start: Vector3 = world.tile_pos(Vector2i(0, 3))
	var rush: Tween = world.create_tween().set_parallel(true)
	for i in NAMES.size():
		var node: Node3D = Person.build(look(i))
		group.add_child(node)
		musicians.append(node)
		node.position = start + Vector3(-0.45 - i * 0.38, 0, 0)
		node.hide()
		Person.face(node, Vector2i.RIGHT)
		var delay := i * 0.16
		var end := Vector3(marks[i].x, start.y, marks[i].y)
		rush.tween_callback(node.show).set_delay(delay)
		var duration := node.position.distance_to(end) / 6.0
		rush.tween_property(node, "position", end, duration).set_delay(delay)
		rush.tween_method(func(t: float): Person.animate(node, t, 6.0), 0.0, duration * 5.0, duration).set_delay(delay)
	await rush.finished
	if world.room_walls != null:
		world.room_walls.shut_door(Vector2i(0, 3))
	for i in musicians.size():
		Person.face(musicians[i], Vector2i.RIGHT if i < 2 else Vector2i.LEFT, true)
		Person.animate(musicians[i], 0.0, 0.0)
	Person.face(world.player, Vector2i.LEFT, true)
	await UI.say(["Did you hear that? We're free! Pack the cases. We're off to Cogsworth!"], NAMES[0], null, musicians[0])
	await UI.say(["A city full of neon and people who actually asked to hear our songs."], NAMES[1], null, musicians[1])
	Person.face(world.player, Vector2i.RIGHT, true)
	await UI.say(["We'll leave two free tickets in your name at Brass & Reed. Bring a friend!"], NAMES[2], null, musicians[2])
	await UI.say(["First, we'll meet you at the five stones in the desert. You've done us a good turn. Let us do one for you."], NAMES[3], null, musicians[3])
	if world.room_walls != null:
		world.room_walls.open_door(Vector2i(0, 3))
	var leave: Tween = world.create_tween().set_parallel(true)
	for i in musicians.size():
		var node: Node3D = musicians[i]
		Person.face(node, Vector2i.LEFT, true)
		var delay := i * 0.12
		var exit := start - Vector3(0.7, 0, 0)
		var duration := node.position.distance_to(exit) / 6.0
		leave.tween_property(node, "position", exit, duration).set_delay(delay)
		leave.tween_method(func(t: float): Person.animate(node, t, 6.0), 0.0, duration * 5.0, duration).set_delay(delay)
	await leave.finished
	group.queue_free()
	if world.room_walls != null:
		world.room_walls.shut_door(Vector2i(0, 3))
	Person.face(world.player, world.facing, true)
	world.cam_free = saved_free
	world.refresh_npc_marks()


static func build(world) -> void:
	var points := Node3D.new()
	points.name = "ScarabaPlatforms"
	world.add_child(points)
	var stone := CylinderMesh.new()
	stone.top_radius = 0.63
	stone.bottom_radius = 0.68
	stone.height = 0.14
	stone.radial_segments = 8
	for i in POINT_NAMES.size():
		var at: Vector3 = world.tile_pos(Desert.platform(i))
		var pad := MeshInstance3D.new()
		pad.mesh = stone
		pad.position = at + Vector3(0, 0.027, 0)
		points.add_child(pad)
		var line := BoxMesh.new()
		var other: Vector3 = world.tile_pos(Desert.platform((i + 2) % POINT_NAMES.size()))
		line.size = Vector3(0.15, 0.021, at.distance_to(other))
		var trace := MeshInstance3D.new()
		trace.mesh = line
		trace.material_override = _material(Color("#aa7448"))
		world.add_child(trace)
		trace.position = (at + other) * 0.5 + Vector3(0, 0.019, 0)
		trace.look_at(other + Vector3(0, 0.019, 0), Vector3.UP)
	_refresh_platforms(world)

static func _refresh_platforms(world) -> void:
	var pads: Node3D = world.get_node("ScarabaPlatforms")
	var occupied := assignments().values()
	for i in pads.get_child_count():
		var lit := i in occupied or Desert.open(GameState.flags)
		pads.get_child(i).material_override = _material(Color("#ebc275") if lit else Color("#9c704f"), lit)


static func _tablet() -> Node3D:
	var root := Node3D.new()
	var tablet := MeshInstance3D.new()
	root.add_child(tablet)
	var stone := BoxMesh.new()
	stone.size = Vector3(0.76, 0.83, 0.27)
	tablet.position = Vector3(0, 0.42, 0)
	tablet.mesh = stone
	tablet.material_override = _material(Color("#ad7d58"))
	return root


static func _material(col: Color, glow := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.87
	mat.emission_enabled = glow
	mat.emission = col * 0.45
	return mat
