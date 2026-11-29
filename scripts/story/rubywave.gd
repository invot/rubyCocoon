extends RefCounted
## Rubywave Five debt scene and the five-person crossing puzzle: a stone pentagon in the Scaraba Desert with a pressure
## plate at each corner, which only sinks with someone on every plate at once. Stone-Sitter Ida sits beside it and
## explains it. Pressing all five opens the trail on to Scaraba (and the fork to Valkoog), so the desert is reloaded.
const Desert = preload("res://scripts/world/scaraba_desert.gd")
const Person = preload("res://scripts/gfx/voxel_person.gd")
const VBld = preload("res://scripts/gfx/voxel_buildings.gd")
const NAMES := ["Riff", "Tempo", "Cadence", "Encore"]
const MODELS := [13, 29, 62, 74]
const SHIRTS := ["#b93646", "#3a6ab8", "#3a8a4a", "#7a4aa8"]
const POINT_NAMES := ["North", "Northeast", "Southeast", "Southwest", "Northwest"]
const WAIT_AT := [Vector2i(-5, 4), Vector2i(-2, 5), Vector2i(2, 5), Vector2i(5, 4)]
const ASSIGNMENTS := "desert_band_platforms"
const DIAMOND := "desert_diamond"
const HINT_NAME := "Stone-Sitter Ida"
const HINT_LOOK := {"model": "tf2", "shirt": "#c98a3c", "pants": "#4a3f52", "hair": "#d9d2c4", "skin": "#c08a62",
	"shoes": "#5a4030"}
## The pentagon's top above the sand, and how far it reaches past its plates (from its middle, as a fraction).
const SLAB_TOP := 0.12
const SLAB_REACH := 1.24


static func look(i: int) -> Dictionary:
	return {"model": "tf%d" % MODELS[i], "shirt": SHIRTS[i]}


static func assignments() -> Dictionary:
	return GameState.flags.get(ASSIGNMENTS, {})


static func people(map: Dictionary) -> Array:
	if not map.get("streamed_desert", false):
		return []
	var out := [{"kind": "story", "id": "desert_star", "name": HINT_NAME, "look": HINT_LOOK, "still": true,
		"pos": Desert.HINT, "facing": Vector2i.DOWN}]
	if GameState.flag("band_freed") and not Desert.open(GameState.flags):
		var placed := assignments()
		for i in NAMES.size():
			var point := int(placed.get(str(i), -1))
			out.append({"kind": "story", "id": "desert_musician", "name": NAMES[i], "member": i,
				"look": look(i), "pos": Desert.platform(point) if point >= 0 else Desert.STAR + WAIT_AT[i],
				"facing": Vector2i.UP, "still": true, "story": point < 0})
	return out


## Stone-Sitter Ida, beside the pentagon: how the plates work, and what to do next.
static func hint() -> void:
	GameState.set_flag("desert_star_seen")
	if GameState.flag("desert_crossed"):
		await Story.say(["Scaraba's gate is up the track, past the fork. I'm staying put. These plates and I have an understanding."], HINT_NAME)
	elif Desert.open(GameState.flags):
		await Story.say(["Look at that track! The plates woke it right up. Follow it north to Scaraba.",
			"There's a fork just before the gate. The wind howls down the west branch. I'd stick to the main track, myself."], HINT_NAME)
	elif GameState.flag("band_freed"):
		await Story.say(["Ask each of your musicians to stand on a different plate. Then step on the last one yourself.",
			"All five pressed at once. That's the whole trick."], HINT_NAME)
	else:
		await Story.say(["Five plates, one at each corner. They only sink when all five are pressed at the same time.",
			"I've been hopping between them all week. Five people would do it. You'd need four friends.",
			"Oh, and folks say a caravan buried a chest beside the lone palm, a long walk west of here."], HINT_NAME)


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
			Sfx.secret_chime()
			await Story.say(["Feel that? All five plates went down at once!",
				"The track runs on north to Scaraba now. We'll see you at the show."], "Riff")
			for n in world.npcs.values():
				if n.get("id", "") == "desert_musician":
					world.remove_npc(n)
			world.busy = false
			UI.toast("A trail to Scaraba appears in the sand.")
			# (the way on and the fork to Valkoog are part of the desert now: build it again with them)
			if GameState.main != null:
				GameState.main.reload_map()
			return true
	return false


static func pay_debt(world) -> void:
	if not await Story.ask("Here to settle the Rubywave Five's account?", "Rosa", "Settle it", "Not yet"):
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


## The pentagon: one low slab of sandstone, its corners just past the five plates, which stand a little proud of it.
## Everyone on it stands on its top (world.ground_h).
static func build(world) -> void:
	var middle := Vector2(Desert.STAR) + Vector2(0.5, 0.5)
	var corners := PackedVector2Array()
	for i in POINT_NAMES.size():
		corners.append(middle + (Vector2(Desert.platform(i)) + Vector2(0.5, 0.5) - middle) * SLAB_REACH)
	var slab := MeshInstance3D.new()
	slab.name = "ScarabaPentagon"
	slab.mesh = _prism(corners, SLAB_TOP, -0.25)
	slab.material_override = VBld.ruin_stone("stone", Color("#e1c79a"), 0.0, 0.0, -10.0)
	world.add_child(slab)
	for y in range(Desert.PUZZLE_AREA.position.y, Desert.PUZZLE_AREA.end.y):
		for x in range(Desert.PUZZLE_AREA.position.x, Desert.PUZZLE_AREA.end.x):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), corners):
				world.ground_h[Vector2i(x, y)] = SLAB_TOP
	var points := Node3D.new()
	points.name = "ScarabaPlatforms"
	world.add_child(points)
	# (each plate a squat pentagon of its own, turned the same way as the slab)
	var plate := PackedVector2Array()
	for k in 5:
		var a := -PI / 2.0 + k * TAU / 5.0
		plate.append(Vector2(cos(a), sin(a)) * 0.58)
	var plate_mesh := _prism(plate, 0.07, -0.02)
	for i in POINT_NAMES.size():
		var pad := MeshInstance3D.new()
		pad.mesh = plate_mesh
		var at := Desert.platform(i)
		pad.position = Vector3(at.x + 0.5, SLAB_TOP, at.y + 0.5)
		points.add_child(pad)
	_refresh_platforms(world)


## A flat-topped prism over a convex polygon (x, z on the ground) from `bottom` up to `top`, with its sides.
static func _prism(outline: PackedVector2Array, top: float, bottom: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var middle := Vector2.ZERO
	for q in outline:
		middle += q / outline.size()
	var n := outline.size()
	for k in n:
		var a := outline[k]
		var b := outline[(k + 1) % n]
		_face(st, [Vector3(middle.x, top, middle.y), Vector3(a.x, top, a.y), Vector3(b.x, top, b.y)], Vector3.UP)
		var out := Vector3(a.x + b.x - 2.0 * middle.x, 0, a.y + b.y - 2.0 * middle.y).normalized()
		_face(st, [Vector3(a.x, top, a.y), Vector3(b.x, top, b.y), Vector3(b.x, bottom, b.y)], out)
		_face(st, [Vector3(a.x, top, a.y), Vector3(b.x, bottom, b.y), Vector3(a.x, bottom, a.y)], out)
	return st.commit()


## One triangle facing `normal` (Godot's front faces wind clockwise as seen from in front).
static func _face(st: SurfaceTool, v: Array, normal: Vector3) -> void:
	if ((v[1] as Vector3) - v[0]).cross((v[2] as Vector3) - v[0]).dot(normal) > 0.0:
		v = [v[0], v[2], v[1]]
	st.set_normal(normal)
	for p: Vector3 in v:
		st.add_vertex(p)

static func _refresh_platforms(world) -> void:
	var pads: Node3D = world.get_node("ScarabaPlatforms")
	var occupied := assignments().values()
	for i in pads.get_child_count():
		var lit := i in occupied or Desert.open(GameState.flags)
		var pad: MeshInstance3D = pads.get_child(i)
		pad.material_override = _material(Color("#ebc275") if lit else Color("#9c704f"), lit)
		# (a pressed plate sits down into the slab)
		pad.position.y = SLAB_TOP - (0.045 if lit else 0.0)


static func _material(col: Color, glow := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.87
	mat.emission_enabled = glow
	mat.emission = col * 0.45
	return mat
