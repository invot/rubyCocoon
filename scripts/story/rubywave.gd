extends RefCounted
## Rubywave Five debt scene and the Scaraba Desert's ordered pressure plates.
const Desert = preload("res://scripts/world/scaraba_desert.gd")
const Person = preload("res://scripts/gfx/voxel_person.gd")
const VBld = preload("res://scripts/gfx/voxel_buildings.gd")
const NAMES := ["Riff", "Tempo", "Cadence", "Encore"]
const MODELS := [13, 29, 62, 74]
const SHIRTS := ["#b93646", "#3a6ab8", "#3a8a4a", "#7a4aa8"]
const POINT_NAMES := ["Top center", "Middle right", "Bottom right", "Bottom left", "Middle left"]
const PLATE_COUNT := 5
# Plate indices run clockwise from top center. Follow the tablet's four carved lines.
const PRESS_ORDER := [0, 3, 1, 4, 2]
const ASSIGNMENTS := "desert_star_assignments"
const TABLET_BOUNDS := AABB(Vector3(-0.85, 0.0, -0.40), Vector3(1.70, 2.03, 0.95))
const WAIT_AT := [Vector2i(-5, 4), Vector2i(-2, 5), Vector2i(2, 5), Vector2i(5, 4)]
const DIAMOND := "desert_diamond"
const OFFICE_RUN_SPEED := 6.0
## The pentagon's height above the sand and how far it reaches past the plates.
const SLAB_TOP := 0.12
const SLAB_REACH := 1.24
const PLATE_TOP := 0.18
const PLATE_DROP := 0.15


static func look(i: int) -> Dictionary:
	return {"model": "tf%d" % MODELS[i], "shirt": SHIRTS[i]}


static func assignments() -> Dictionary:
	var saved: Dictionary = GameState.flags.get(ASSIGNMENTS, {})
	var placed := {}
	for member in saved:
		placed[member] = int(saved[member])
	return placed


static func people(map: Dictionary) -> Array:
	if not map.get("streamed_desert", false):
		return []
	var out := [{"kind": "story", "id": "desert_star", "name": "", "scene": _tablet(), "still": true,
		"pos": Desert.STAR_TABLET, "pick_bounds": TABLET_BOUNDS}]
	if GameState.flag("band_freed") and not Desert.open(GameState.flags):
		var placed := assignments()
		for i in NAMES.size():
			var point := int(placed.get(str(i), -1))
			out.append({"kind": "story", "id": "desert_musician", "name": NAMES[i], "member": i,
				"look": look(i), "pos": Desert.platform(point) if point >= 0 else Desert.STAR + WAIT_AT[i],
				"facing": Vector2i.UP, "still": true, "story": point < 0})
	return out


static func read_tablet() -> void:
	GameState.set_flag("desert_star_seen")
	var lines := ["A five-pointed star is carved into the stone. The line from the lower-right point to the top is missing.",
		"A diamond marks the top point. The carved path starts there and ends at the lower right."]
	if not GameState.flag("band_freed"):
		lines.append("Along the base, an inscription mentions a caravan chest beside a lone palm far to the west.")
	await UI.say(lines)


static func desert_dialogue(world, n: Dictionary) -> void:
	if not GameState.flag("desert_band_met"):
		await Story.say(["Every way we tried brought us back to this star. There must be something here.",
			"The plates sink if you step on them in the right order. We got a couple down, but we can't work out the whole thing.",
			"We can each hold down a plate. If you can read the tablet, tell us where to stand and take the last one yourself."], n["name"])
		GameState.set_flag("desert_band_met")
	var placed := assignments()
	if placed.has(str(n["member"])):
		await Story.say(["I'll hold this plate down."] if placed.size() < NAMES.size() else ["It's your turn. Take the last plate."], n["name"])
		return
	# Frame all five plates on the left while the choices are open on the right.
	var camera: Camera3D = world.cam
	var focus: CameraAttributesPractical = camera.attributes
	var was_free: bool = world.cam_free
	var had_blur := focus.dof_blur_far_enabled
	var original := camera.transform
	world.cam_free = true
	focus.dof_blur_far_enabled = false
	var aim: Vector3 = world.tile_pos(Desert.STAR) + Vector3(7.0, 0, 0.5)
	camera.position = aim + Vector3(0, 20, 23)
	camera.look_at(aim)
	await _choose_platform(world, n, placed)
	focus.dof_blur_far_enabled = had_blur
	world.cam_free = was_free
	if was_free:
		camera.transform = original


static func _choose_platform(world, n: Dictionary, placed: Dictionary) -> void:
	await Story.say(["Which plate should I stand on?"], n["name"])
	var choices := []
	for i in PLATE_COUNT:
		choices.append({"text": POINT_NAMES[i], "disabled": i in placed.values()})
	var point := await UI.choose("Choose a platform", choices,
		{"anchor": "right", "keep_anchor": true, "beside_pad": true, "cancel_button": true})
	if point < 0 or point >= PLATE_COUNT or choices[point]["disabled"]:
		return
	var origin: Vector2i = n["pos"]
	var goal := Desert.platform(point)
	var path := _platform_walk(world, origin, goal)
	if path.is_empty():
		await Story.say(["Give me a little room to get over there."], n["name"])
		return
	await world.walk_npc_aside(n, path, Vector2i.UP)
	if n["pos"] != goal:
		return
	if point != PRESS_ORDER[placed.size()]:
		Sfx.play("fail")
		# The plate stayed up. Walk back along the same clear route.
		var back := [origin] + path.slice(0, path.size() - 1)
		back.reverse()
		await Story.say(["This one won't sink yet. I'll step back."], n["name"])
		await world.walk_npc_aside(n, back, Vector2i.UP)
		return
	placed[str(n["member"])] = point
	GameState.set_flag(ASSIGNMENTS, placed)
	n["story"] = false
	world.refresh_npc_marks()
	_refresh_platforms(world)
	Sfx.right_chime(placed.size())
	await Story.say(["That's four. Take the last plate yourself."] if placed.size() == NAMES.size() else ["It sank! I'll hold it here."], n["name"])


static func _platform_walk(world, start: Vector2i, goal: Vector2i) -> Array:
	var other_plates := []
	for i in PLATE_COUNT:
		var tile := Desert.platform(i)
		if tile != goal:
			other_plates.append(tile)
	var previous := {start: start}
	var queue := [start]
	var i := 0
	while i < queue.size() and not previous.has(goal):
		var tile: Vector2i = queue[i]
		i += 1
		for side in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
			var next: Vector2i = tile + side
			if not Desert.PUZZLE_AREA.has_point(next) or next == world.player_pos or next in other_plates or previous.has(next):
				continue
			if world._can_step(tile, next):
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
	if Desert.open(GameState.flags) or not GameState.flag("band_freed") or not Desert.PUZZLE_AREA.has_point(world.player_pos):
		return false
	if world.player_pos != Desert.platform(PRESS_ORDER.back()) or assignments().size() != NAMES.size():
		for i in PLATE_COUNT:
			if world.player_pos == Desert.platform(i):
				Sfx.play("fail")
				break
		return false
	world._clear_path()
	world.busy = true
	GameState.set_flag(Desert.SOLVED)
	GameState.set_flag(Desert.PROGRESS, 2)
	_refresh_platforms(world)
	Sfx.secret_chime()
	await Story.say(["Look, a trail! That ought to get us out of these dunes. See you in Cogsworth!"], "Riff")
	world.busy = false
	UI.toast("A trail to Scaraba appears in the sand.")
	# Rebuild the desert with the north trail.
	if GameState.main != null:
		GameState.main.reload_map()
	return true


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
	var doorway := start + Vector3(0.35, 0, 0)
	var rush: Tween = world.create_tween().set_parallel(true)
	for i in NAMES.size():
		var node: Node3D = Person.build(look(i))
		group.add_child(node)
		musicians.append(node)
		node.position = start + Vector3(-0.45 - i * 0.38, 0, 0)
		node.hide()
		var delay := i * 0.16
		var end := Vector3(marks[i].x, start.y, marks[i].y)
		rush.tween_callback(node.show).set_delay(delay)
		delay = _run_segment(rush, node, node.position, doorway, delay)
		delay = _run_segment(rush, node, doorway, end, delay, doorway.distance_to(node.position))
		rush.tween_callback(Person.animate.bind(node, 0.0, 0.0)).set_delay(delay)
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
	await UI.say(["I just hope nothing holds us up on the way. We've kept those fans waiting long enough!"], NAMES[3], null, musicians[3])
	if world.room_walls != null:
		world.room_walls.open_door(Vector2i(0, 3))
	var leave: Tween = world.create_tween().set_parallel(true)
	for i in musicians.size():
		var node: Node3D = musicians[i]
		var delay := i * 0.12
		var exit := start - Vector3(0.7, 0, 0)
		delay = _run_segment(leave, node, node.position, doorway, delay)
		delay = _run_segment(leave, node, doorway, exit, delay, doorway.distance_to(node.position))
		leave.tween_callback(node.hide).set_delay(delay)
	await leave.finished
	group.queue_free()
	if world.room_walls != null:
		world.room_walls.shut_door(Vector2i(0, 3))
	Person.face(world.player, world.facing, true)
	world.cam_free = saved_free
	world.refresh_npc_marks()


static func _run_segment(tween: Tween, actor: Node3D, from: Vector3, to: Vector3, delay: float, distance_before := 0.0) -> float:
	var motion := to - from
	var distance := motion.length()
	var duration := distance / OFFICE_RUN_SPEED
	tween.tween_callback(Person.face_yaw.bind(actor, atan2(motion.x, motion.z), true)).set_delay(delay)
	# Interpolate the segment explicitly since the second segment starts at the doorway.
	tween.tween_method(func(traveled: float) -> void:
		actor.position = from.lerp(to, traveled / distance)
		Person.animate(actor, Person.phase_for(distance_before + traveled, OFFICE_RUN_SPEED), OFFICE_RUN_SPEED)
	, 0.0, distance, duration).set_delay(delay)
	return delay + duration


static func _tablet() -> Node3D:
	var root := Node3D.new()
	root.name = "ScarabaStarTablet"
	var stone := VBld.ruin_stone("stone", Color("#dab78b"), 0.0, 0.0, -10.0)
	_tablet_box(root, Vector3(0, 0.15, 0), Vector3(1.45, 0.3, 0.8), stone)
	var panel := Node3D.new()
	panel.position = Vector3(0, 1.05, 0)
	panel.rotation.x = -0.21
	root.add_child(panel)
	var slab := MeshInstance3D.new()
	var edge := PackedVector2Array([Vector2(-0.84, 0.8), Vector2(0.83, 0.8), Vector2(0.82, -0.63),
		Vector2(0.65, -0.88), Vector2(-0.68, -0.91), Vector2(-0.85, -0.67)])
	slab.mesh = _prism(edge, 0.15, -0.15)
	slab.rotation.x = PI / 2.0
	slab.material_override = stone
	panel.add_child(slab)
	var carving := _material(Color("#4a3021"))
	var points := [Vector2(0, 0.67), Vector2(0.63, 0.20), Vector2(0.41, -0.52),
		Vector2(-0.41, -0.52), Vector2(-0.63, 0.20)]
	for i in PRESS_ORDER.size() - 1:
		var a: Vector2 = points[PRESS_ORDER[i]]
		var b: Vector2 = points[PRESS_ORDER[i + 1]]
		var mid := (a + b) * 0.5
		var line := _tablet_box(panel, Vector3(mid.x, mid.y, 0.151), Vector3(a.distance_to(b), 0.055, 0.008), carving)
		line.rotation.z = (b - a).angle()
	for i in points.size():
		var point: Vector2 = points[i]
		var width := 0.17 if i == PRESS_ORDER.front() else 0.09
		var mark := _tablet_box(panel, Vector3(point.x, point.y, 0.155), Vector3(width, width, 0.012), carving)
		mark.rotation.z = PI / 4.0
	return root


static func _tablet_box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var piece := MeshInstance3D.new()
	piece.mesh = box
	piece.material_override = material
	piece.position = at
	parent.add_child(piece)
	return piece


## The pentagon: one low slab of sandstone, its corners just past the five plates, which stand a little proud of it.
## Everyone on it stands on its top (world.ground_h).
static func build(world) -> void:
	var middle := Vector2(Desert.STAR) + Vector2(0.5, 0.5)
	var corners := PackedVector2Array()
	for i in PLATE_COUNT:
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
	var plate_mesh := _prism(plate, PLATE_TOP, -0.02)
	for i in PLATE_COUNT:
		var pad := MeshInstance3D.new()
		pad.mesh = plate_mesh
		var at := Desert.platform(i)
		pad.position = Vector3(at.x + 0.5, SLAB_TOP, at.y + 0.5)
		points.add_child(pad)
	_refresh_platforms(world, true)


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

static func _refresh_platforms(world, immediate := false) -> void:
	var pads: Node3D = world.get_node("ScarabaPlatforms")
	var pressed := PRESS_ORDER if Desert.open(GameState.flags) else assignments().values()
	var raised_material := _material(Color("#9c704f"))
	var lit_material := _material(Color("#ebc275"), true)
	if pads.has_meta("motion"):
		var previous: Tween = pads.get_meta("motion")
		previous.kill()
	var motion := pads.create_tween().set_parallel(true) if not immediate else null
	if motion != null:
		pads.set_meta("motion", motion)
	for i in pads.get_child_count():
		var pad: MeshInstance3D = pads.get_child(i)
		var tile := Desert.platform(i)
		var lit := i in pressed
		var height := SLAB_TOP - (PLATE_DROP if lit else 0.0)
		world.ground_h[tile] = height + PLATE_TOP
		pad.material_override = lit_material if lit else raised_material
		if immediate:
			pad.position.y = height
		else:
			motion.tween_property(pad, "position:y", height, 0.16)
			var actor: Node3D = world.player if world.player_pos == tile else world.npcs.get(tile, {}).get("node")
			if actor != null:
				motion.tween_property(actor, "position:y", world.tile_pos(tile).y, 0.16)


static func _material(col: Color, glow := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.87
	mat.emission_enabled = glow
	mat.emission = col * 0.45
	return mat
