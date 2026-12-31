extends "res://scripts/gfx/room_builder_walls.gd"
## Part of room_builder.gd: the stairs and the furniture.



func _stairs() -> void:
	if not has_flights(map):
		return
	for y in h:
		for x in w:
			if code(x, y) == MapGen.STAIRS_UP:
				_flight(x, y)
			elif code(x, y) == MapGen.STAIRS_DOWN:
				_well(x, y)
	if map.get("room_key", "") == "home":
		_phone_shelf()


## A shallow shelf on the solid stair wall, left of the home phone.
func _phone_shelf() -> void:
	var wood := surface("frame", trim)
	var top := Vector3(10.72, 1.10, 2.14)
	floor_mesher.box("frame", wood, top - Vector3(0, 0.03, 0), Vector3(0.94, 0.06, 0.28))
	for x in [-0.32, 0.32]:
		floor_mesher.box("frame", wood, top + Vector3(x, -0.13, -0.07), Vector3(0.055, 0.14, 0.14))
	_stand("home/books_stack", top + Vector3(-0.26, 0, 0), -0.05, 1.15)
	_stand("home/plant_succulent", top, 0.0)
	_stand("home/vase_flowers", top + Vector3(0.25, 0, 0), 0.15, 1.15)


## The flight that tile (x, y) is part of: [this tile's place along it counted from its foot, how many tiles long it
## is, the way it climbs (a unit step), the way across it] (see flight).
func _stair_run(x: int, y: int) -> Array:
	var f := flight(map, Vector2i(x, y))
	var up: Vector2i = f["up"]
	var foot: Vector2i = f["foot"]
	var place := (x - foot.x) * up.x + (y - foot.y) * up.y
	return [place, f["n"], Vector3(up.x, 0, up.y), Vector3(absi(up.y), 0, absi(up.x))]


## How a tile of a flight meets the walls round it: [where it starts and ends across the flight (from the tile's
## middle, along its `side`), how far its top end reaches on past the tile]. Against a wall it runs right up to the
## wall's face.
func _stair_fit(x: int, y: int, run: Array) -> Array:
	var rise: Vector3 = run[2]
	var side: Vector3 = run[3]
	var reach := 0.5 - T / 2.0
	var sd := Vector2i(int(side.x), int(side.z))
	var u := Vector2i(int(rise.x), int(rise.z))
	var a0 := -0.5 - (reach if wallish(x - sd.x, y - sd.y) else 0.0)
	var a1 := 0.5 + (reach if wallish(x + sd.x, y + sd.y) else 0.0)
	var top := reach if int(run[0]) == int(run[1]) - 1 and wallish(x + u.x, y + u.y) else 0.0
	return [a0, a1, top]


func _flight(x: int, y: int) -> void:
	var run := _stair_run(x, y)
	var place: int = run[0]
	var n: int = run[1]
	var rise: Vector3 = run[2]
	var side: Vector3 = run[3]
	var fit := _stair_fit(x, y, run)
	var a0: float = fit[0]
	var a1: float = fit[1]
	var mid := side * (a0 + a1) / 2.0
	var wide := side * (a1 - a0)
	var z := zone(x, y)
	var tread := floor_mat(z)
	var body := wall_mat(z)
	var c := Vector3(x + 0.5, 0, y + 0.5)
	var step_h := H / float(n * 4)
	for j in 4:
		var sy := (place * 4 + j + 1) * step_h
		# the top step runs on to the wall it climbs into
		var deep := 0.25 + (float(fit[2]) if j == 3 else 0.0)
		var at := c + mid + rise * (-0.5 + deep / 2.0 + j * 0.25)
		floor_mesher.box("stair_" + z, body, at + Vector3(0, (sy - 0.03) / 2.0, 0), wide + rise.abs() * deep + Vector3(0, sy - 0.03, 0))
		floor_mesher.box("floor_" + z, tread, at + Vector3(0, sy - 0.015, 0), wide + rise.abs() * (deep + 0.02) + Vector3(0, 0.03, 0))
		floor_mesher.box("floor_" + z, tread, c + mid + rise * (-0.5 + j * 0.25 - 0.005) + Vector3(0, sy - step_h / 2.0, 0),
			wide + rise.abs() * 0.01 + Vector3(0, step_h, 0))
	if place != 0:
		return
	if stone_stairs:
		# (a temple's or a vault's flight: a solid stone parapet up its open side instead of a wooden handrail)
		_stone_parapet(c, side, a1 - 0.11 if a0 < -0.5 else a0 + 0.11, rise, n, float(fit[2]))
		return
	# the handrail up the open side, from a newel post at the foot until it meets the top of the wall
	var open := (a1 - 0.05) if a0 < -0.5 else (a0 + 0.05)
	var wood := surface("frame", trim)
	var foot := c + side * open - rise * 0.45
	var slope := H / float(n)
	var last := (H - 0.95) / slope
	floor_mesher.box("frame", wood, foot + Vector3(0, 0.55, 0), Vector3(0.1, 1.1, 0.1))
	_beam("frame", wood, foot + Vector3(0, 1.05, 0), foot + rise * last + Vector3(0, last * slope + 0.95, 0), 0.035)
	var t := 0.25
	while t < last:
		var floor_y: float = (floorf(t / 0.25) + 1.0) * step_h
		floor_mesher.box("frame", wood, foot + rise * t + Vector3(0, (floor_y + t * slope + 0.95) / 2.0, 0),
			Vector3(0.04, t * slope + 0.95 - floor_y, 0.04))
		t += 0.25


func _well(x: int, y: int) -> void:
	var run := _stair_run(x, y)
	var place: int = run[0]
	var n: int = run[1]
	var rise: Vector3 = run[2]
	var side: Vector3 = run[3]
	var fit := _stair_fit(x, y, run)
	var a0: float = fit[0]
	var a1: float = fit[1]
	var mid := side * (a0 + a1) / 2.0
	var wide := side * (a1 - a0)
	var top: float = fit[2]
	var z := zone(x, y)
	var tread := floor_mat(z)
	var c := Vector3(x + 0.5, 0, y + 0.5)
	# as deep as the floor in front hides it (a shallow room, like a landing, would show the rest under its front edge)
	var bottom := -minf(H + 0.2, EDGE + (h - 1.5 - y) * VIEW_SLOPE)
	for j in 4:
		# counted from the top step down; darker the deeper
		var s := (n - 1 - place) * 4 + (3 - j)
		var ty := -(s + 1) * H / float(n * 4)
		if ty <= bottom:
			continue
		var shade := clampf(1.0 - float(s) / float(n * 4) * 1.3, 0.12, 1.0)
		var deep := 0.25 + (top if j == 3 else 0.0)
		var at := c + mid + rise * (-0.5 + deep / 2.0 + j * 0.25)
		floor_mesher.box("floor_" + z, tread, at + Vector3(0, (ty + bottom) / 2.0, 0), wide + rise.abs() * deep + Vector3(0, ty - bottom, 0), shade)
	# the wall it runs along, carried on down, and its far end (vertex shades are linear: 0.2 shows at about half)
	var back := a0 if a0 < -0.5 else a1
	floor_mesher.box("stair_" + z, wall_mat(z), c + side * back + rise * (top / 2.0) + Vector3(0, bottom / 2.0, 0),
		rise.abs() * (1.0 + top) + side * 0.04 + Vector3(0, -bottom, 0), 0.2)
	if place == 0:
		floor_mesher.box("stair_" + z, wall_mat(z), c + mid - rise * 0.5 + Vector3(0, bottom / 2.0, 0),
			wide + rise.abs() * 0.04 + Vector3(0, -bottom, 0), 0.16)
	if place == n - 1:
		# the riser from the landing (or the wall) down to the top step
		var step := H / float(n * 4)
		floor_mesher.box("floor_" + z if top == 0.0 else "stair_" + z, tread if top == 0.0 else wall_mat(z),
			c + mid + rise * (0.5 + top - 0.01) + Vector3(0, -step / 2.0, 0), wide + rise.abs() * 0.02 + Vector3(0, step, 0))
	if stone_stairs:
		_stone_kerb(c, side, a0, a1, mid, wide, rise, place, n, bottom)
		return
	# the rail: along the side towards the room, open at the top step, and round the far end, with a baluster every
	# eighth of a tile so it shows against the floor
	var wood := surface("frame", trim)
	var open := (a1 - 0.03) if a0 < -0.5 else (a0 + 0.03)
	if place == n - 1:
		floor_mesher.box("frame", wood, c + side * open - rise * 0.47 + Vector3(0, 0.5, 0), Vector3(0.08, 1.0, 0.08))
		return
	floor_mesher.box("frame", wood, c + side * open + Vector3(0, 0.85, 0), rise.abs() + side * 0.06 + Vector3(0, 0.06, 0))
	floor_mesher.box("frame", wood, c + side * open - rise * 0.45 + Vector3(0, 0.42, 0), Vector3(0.07, 0.85, 0.07))
	for k in range(1, 8):
		floor_mesher.box("frame", wood, c + side * open + rise * (-0.45 + k * 0.125) + Vector3(0, 0.41, 0), Vector3(0.04, 0.82, 0.04))
	if place == 0:
		var far := c - rise * 0.47
		var other := a0 + a1 - open
		floor_mesher.box("frame", wood, far + mid + Vector3(0, 0.85, 0), wide + rise.abs() * 0.06 + Vector3(0, 0.06, 0))
		floor_mesher.box("frame", wood, far + side * other + Vector3(0, 0.42, 0), Vector3(0.07, 0.85, 0.07))
		var gaps := maxi(roundi(absf(other - open) / 0.125), 1)
		for k in range(1, gaps):
			floor_mesher.box("frame", wood, far + side * lerpf(open, other, float(k) / gaps) + Vector3(0, 0.41, 0), Vector3(0.04, 0.82, 0.04))


func _stone_parapet(foot: Vector3, side: Vector3, across: float, rise: Vector3, n: int, reach: float) -> void:
	var body := wall_mat("")
	var cap := surface("coping", stone.lightened(0.14))
	var slope := H / float(n)
	var s0 := -0.36
	var s1 := float(n) - 0.5 + reach
	var sc := (H - PARAPET) / slope - 0.5
	# the parapet's outline along the flight: (distance up it from the foot tile's middle, height)
	var pts: Array[Vector2] = [Vector2(s0, 0.0), Vector2(s1, 0.0)]
	if sc < s1:
		pts.append(Vector2(s1, H))
		pts.append(Vector2(sc, H))
	else:
		pts.append(Vector2(s1, slope * (s1 + 0.5) + PARAPET))
	pts.append(Vector2(s0, slope * (s0 + 0.5) + PARAPET))
	var at := func(q: Vector2, face: float) -> Vector3:
		return foot + rise * q.x + side * (across + face * PARAPET_T / 2.0) + Vector3.UP * q.y
	for face in [-1.0, 1.0]:
		for i in range(1, pts.size() - 1):
			floor_mesher.tri("stair_ancient", body, [at.call(pts[0], face), at.call(pts[i], face), at.call(pts[i + 1], face)],
				side * face, rise, Vector3.DOWN)
	# its top (sloped, then level where it's cut), each length under its coping, and its foot end
	for i in range(2, pts.size() - 1):
		var a: Vector3 = at.call(pts[i], -1.0)
		var b: Vector3 = at.call(pts[i + 1], -1.0)
		var a2: Vector3 = at.call(pts[i], 1.0)
		var b2: Vector3 = at.call(pts[i + 1], 1.0)
		var nrm := (b - a).cross(side).normalized()
		if nrm.y < 0.0:
			nrm = -nrm
		floor_mesher.quad("stair_ancient", body, [a, b, b2, a2], nrm, rise, side)
		_beam("coping", cap, (a + a2) / 2.0 + nrm * 0.03, (b + b2) / 2.0 + nrm * 0.03, PARAPET_T * 0.68, true, 0.3)
	var f0: Vector3 = at.call(pts[0], -1.0)
	var f1: Vector3 = at.call(pts[0], 1.0)
	var top0 := pts.back() as Vector2
	floor_mesher.quad("stair_ancient", body, [f0, f1, f1 + Vector3.UP * top0.y, f0 + Vector3.UP * top0.y], -rise, side, Vector3.DOWN)
	# the newel block at the foot, and its cap
	var newel := foot + rise * (s0 + 0.04) + side * across
	floor_mesher.box("stair_ancient", body, newel + Vector3(0, 0.52, 0), rise.abs() * 0.34 + side * 0.34 + Vector3(0, 1.04, 0))
	floor_mesher.box("coping", cap, newel + Vector3(0, 1.08, 0), rise.abs() * 0.44 + side * 0.44 + Vector3(0, 0.08, 0))


func _stone_kerb(c: Vector3, side: Vector3, a0: float, a1: float, mid: Vector3, wide: Vector3, rise: Vector3, place: int, n: int, bottom: float) -> void:
	var body := wall_mat("")
	var cap := surface("coping", stone.lightened(0.14))
	var open := (a1 - 0.1) if a0 < -0.5 else (a0 + 0.1)
	var tall := KERB - bottom
	if place == n - 1:
		var post := c + side * open - rise * 0.4
		floor_mesher.box("stair_ancient", body, post + Vector3(0, (0.74 + bottom) / 2.0, 0), rise.abs() * 0.3 + side * 0.3 + Vector3(0, 0.74 - bottom, 0))
		floor_mesher.box("coping", cap, post + Vector3(0, 0.78, 0), rise.abs() * 0.38 + side * 0.38 + Vector3(0, 0.08, 0))
		return
	floor_mesher.box("stair_ancient", body, c + side * open + Vector3(0, (KERB + bottom) / 2.0, 0), rise.abs() + side * 0.2 + Vector3(0, tall, 0))
	floor_mesher.box("coping", cap, c + side * open + Vector3(0, KERB + 0.03, 0), rise.abs() * 1.02 + side * 0.28 + Vector3(0, 0.06, 0))
	if place == 0:
		var far := c - rise * 0.4
		floor_mesher.box("stair_ancient", body, far + mid + Vector3(0, (KERB + bottom) / 2.0, 0), wide + rise.abs() * 0.2 + Vector3(0, tall, 0))
		floor_mesher.box("coping", cap, far + mid + Vector3(0, KERB + 0.03, 0), wide + rise.abs() * 0.28 + Vector3(0, 0.06, 0))
		# a squat post where the kerb turns the corner
		var corner := far + side * open
		floor_mesher.box("stair_ancient", body, corner + Vector3(0, (0.74 + bottom) / 2.0, 0), rise.abs() * 0.3 + side * 0.3 + Vector3(0, 0.74 - bottom, 0))
		floor_mesher.box("coping", cap, corner + Vector3(0, 0.78, 0), rise.abs() * 0.38 + side * 0.38 + Vector3(0, 0.08, 0))


## A bar at any slope. The optional bevelled form softens handrails and stout posts and caps both ends.
func _beam(key: String, mat: Material, a: Vector3, b: Vector3, r: float, bevelled := false, squash := 1.0) -> void:
	var dir := (b - a).normalized()
	var across := dir.cross(Vector3.UP)
	if across.length_squared() < 0.001:
		across = dir.cross(Vector3.RIGHT)
	var u := across.normalized() * r
	var v := u.cross(dir).normalized() * r * squash
	if bevelled:
		var corners := [u * 0.65 + v, u + v * 0.65, u - v * 0.65, u * 0.65 - v,
			-u * 0.65 - v, -u - v * 0.65, -u + v * 0.65, -u * 0.65 + v]
		for i in corners.size():
			var p: Vector3 = corners[i]
			var q: Vector3 = corners[(i + 1) % corners.size()]
			floor_mesher.quad(key, mat, [a + p, b + p, b + q, a + q], (p + q).normalized(), dir, (q - p).normalized())
			floor_mesher.tri(key, mat, [a, a + p, a + q], -dir, u.normalized(), v.normalized())
			floor_mesher.tri(key, mat, [b, b + p, b + q], dir, u.normalized(), v.normalized())
		return
	for f in [[u, v], [v, -u], [-u, -v], [-v, u]]:
		var p: Vector3 = f[0]
		var q: Vector3 = f[1]
		floor_mesher.quad(key, mat, [a + p - q, b + p - q, b + p + q, a + p + q], p.normalized(), dir, q.normalized())

func _bookcase_materials(mi: MeshInstance3D) -> void:
	var wood := Color(str(map.get("room", {}).get("wood", _frame_wood().to_html())))
	for si in mi.mesh.get_surface_count():
		var material := mi.mesh.surface_get_material(si) as ShaderMaterial
		if material == null:
			continue
		if material.shader == WOOD_SHADER:
			var tex: Texture2D = material.get_shader_parameter("albedo_tex")
			mi.set_surface_override_material(si, _wood_tone(tex, wood.darkened(0.12) if si == 1 else wood))
		elif material.shader == HomeDecor.SHADER:
			mi.set_surface_override_material(si, HomeDecor.atlas_material(scheme))
		elif material.shader == HomeDecor.PRINT_SHADER:
			var copy := material.duplicate() as ShaderMaterial
			copy.set_shader_parameter("slot0", _sch("wall"))
			copy.set_shader_parameter("slot1", _sch("fabric"))
			copy.set_shader_parameter("slot2", _sch("ceramic"))
			copy.set_shader_parameter("slot3", _sch("trim"))
			mi.set_surface_override_material(si, copy)

func _furniture() -> void:
	for part in furniture_groups(map):
		if part["kind"] != "rug":
			var first := parent.get_child_count()
			_place(part["kind"], part["tiles"])
			# (what each piece added, tagged "kind~x~y~w~h~yaw": DunGen's exporter hands the pieces over one by one,
			# so its 3D view can move them without a rebuild; tools/debug/dungeon_export.gd)
			if parent.get_child_count() > first:
				var lay := furniture_layout(map, part["kind"], part["tiles"])
				var tag := "%s~%d~%d~%d~%d~%d" % [part["kind"], lay["lo"].x, lay["lo"].y, int(lay["size"].x), int(lay["size"].y),
					posmod(roundi(rad_to_deg(float(lay["yaw"]))), 360)]
				for i in range(first, parent.get_child_count()):
					parent.get_child(i).set_meta("furniture_part", tag)


## Area rugs are the KayKit rugs (plain, striped or oval, the room's pick), stretched over their tiles a little in from
## the edges, in the room's rug colour (softened).
func _rugs() -> void:
	var colour := Color(str(map.get("room", {}).get("rug", "#a04040")))
	var names: Array = KINDS["rug"]["m"]
	var runners := runner_rects(map)
	for rect in rug_rectangles(map) + runners:
		# a runner is the plain rug, so its border isn't stretched into stripes or an oval along its length
		var pick: String = "kk_rug_rect" if rect in runners else names[absi(hash(str(map.get("room_key", "")) + str(rect.position))) % names.size()]
		var mesh := piece(pick)
		if mesh == null:
			continue
		var rug := MeshInstance3D.new()
		rug.name = "AreaRug"
		rug.mesh = mesh
		var bb := mesh.get_aabb()
		var lo := Vector2(rect.position) + Vector2(0.06, 0.06)
		var hi := Vector2(rect.end) - Vector2(0.06, 0.06)
		if rect in runners:
			# a runner's ends run on to the wall (or doorway) it meets, so it reaches from door to door
			var reach := 0.5 - T / 2.0
			if rect.size.x >= rect.size.y:
				lo.x -= reach if MapGen.get_t(map, rect.position.x - 1, rect.position.y) in RUG_BLOCKED else 0.0
				hi.x += reach if MapGen.get_t(map, rect.end.x, rect.position.y) in RUG_BLOCKED else 0.0
			else:
				lo.y -= reach if MapGen.get_t(map, rect.position.x, rect.position.y - 1) in RUG_BLOCKED else 0.0
				hi.y += reach if MapGen.get_t(map, rect.position.x, rect.end.y) in RUG_BLOCKED else 0.0
		var sz := hi - lo
		rug.scale = Vector3(sz.x / bb.size.x, 1.0, sz.y / bb.size.z)
		# softened toward undyed wool, as the rugs were before, so they stay muted
		tint_fabric(rug, colour.lerp(Color("#dfc9ac"), 0.3))
		rug.position = Vector3((lo.x + hi.x) * 0.5, 0.004, (lo.y + hi.y) * 0.5)
		rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(rug)


## Fixed-size hearth, its rear plane on the room-side face of the wall. Never stretch it.
## The hero's standing mirror on its tile, its feet against the wall behind it, facing into the room.
func _standing_mirror(group: Array) -> void:
	var layout := furniture_layout(map, "mirror", group)
	var lo: Vector2i = layout["lo"]
	var back: Vector2i = layout["back"]
	if not layout["against"]:
		push_warning("A standing mirror needs a wall behind it: %s %s" % [map.get("room_key", ""), lo])
		back = Vector2i(0, -1)
	var mirror := StandingMirror.build(StandingMirror.silvered())
	var center := Vector3(lo.x + 0.5, dais_at(map, lo), lo.y + 0.5)
	var b3 := Vector3(back.x, 0, back.y)
	mirror.position = center + b3 * (0.5 - T / 2.0) - b3 * (StandingMirror.FOOT_DEPTH / 2.0 + 0.02)
	mirror.rotation.y = atan2(-float(back.x), -float(back.y))
	parent.add_child(mirror)


func _fireplace(group: Array) -> void:
	var layout := furniture_layout(map, "fireplace", group)
	var lo: Vector2i = layout["lo"]
	var size: Vector2 = layout["size"]
	var back: Vector2i = layout["back"]
	if not layout["against"]:
		push_warning("Fireplace needs a solid wall: %s %s" % [map.get("room_key", ""), lo])
		return
	var room: Dictionary = map.get("room", {})
	var kit = load("res://scripts/gfx/fireplaces.gd")
	var style: String = room.get("fireplace_style", "fieldstone")
	var stone_colour := Color(str(room.get("fireplace_stone", kit.STONE.get(style, "#b9b1a0"))))
	var wood := Color(str(room.get("wood", KAYKIT_WOOD.to_html())))
	var mi: MeshInstance3D = kit.make(style, stone_colour, wood)
	mi.position = Vector3(lo.x + size.x / 2.0, dais_at(map, lo), lo.y + size.y / 2.0)
	var depth := size.y if back.y != 0 else size.x
	mi.position += Vector3(back.x, 0, back.y) * (depth / 2.0 + 0.5 - T / 2.0)
	mi.rotation.y = layout["yaw"]
	parent.add_child(mi)
	var glow := TempleLights.flame(Vector3(0, 0.26, 0.27), 0.13)
	glow.name = "HearthGlow"
	glow.add_to_group("untextured_fx")
	mi.add_child(glow)
	mi.add_child(TempleLights.light(Vector3(0, 0.5, 0.32), 0.65, 3.0))
	mi.set_meta("fireplace_tiles", group)


## A standing torch (TempleLights.standing_torch): a wooden post on a stone foot with KayKit's torch head, a live flame
## and a warm light pooling on the floor round it. It stands on its tile's own floor (a cave's level too).
func _torch_stand(group: Array) -> void:
	var layout := furniture_layout(map, "torch_stand", group)
	var lo: Vector2i = layout["lo"]
	var size: Vector2 = layout["size"]
	var pos := Vector3(lo.x + size.x / 2.0, 0, lo.y + size.y / 2.0)
	var offset: Vector2 = map.get("room", {}).get("furniture_offsets", {}).get(lo, Vector2.ZERO)
	pos += Vector3(offset.x, 0, offset.y)
	pos.y += dais_at(map, lo)
	if map.get("room", {}).get("cavern", false) and Elev.has(map):
		pos.y += Elev.surface(map, lo)
	var torch := TempleLights.standing_torch(pos)
	torch.rotation.y = float(layout["yaw"])
	torch.set_meta("furniture_origin", lo)
	torch.set_meta("furniture_kind", "torch_stand")
	parent.add_child(torch)
	for q in group:
		_placed[q] = String((KINDS["torch_stand"]["m"] as Array)[0])
	for l in torch.find_children("*", "OmniLight3D", true, false):
		lights.append(l)
	if not map.get("room", {}).get("no_fade", false):
		var pieces := []
		for n in torch.get_children():
			if n is GeometryInstance3D:
				pieces.append(n)
		add_prop(pieces, lo, size)


func _place(kind: String, group: Array) -> void:
	if kind == "fireplace":
		_fireplace(group)
		return
	if kind == "torch_stand":
		_torch_stand(group)
		return
	if kind == "mirror":
		_standing_mirror(group)
		return
	if kind == "counter_gate":
		_counter_gate(group)
		return
	if kind in ["hot_tub", "hot_tub_sign", "ice_maker", "plant_table", "luggage"]:
		return # Built by _hotel_details.
	if kind.begins_with("cell_") or kind == "wood_stove":
		return # Built by jail_props.gd.
	var k: Dictionary = KINDS.get(kind, {})
	var layout := furniture_layout(map, kind, group)
	var lo: Vector2i = layout["lo"]
	var size: Vector2 = layout["size"]
	var back: Vector2i = layout["back"]
	var against: bool = layout["against"]
	var yaw: float = layout["yaw"]
	var center := Vector3(lo.x + size.x / 2.0, 0, lo.y + size.y / 2.0)
	var along := absf(sin(yaw)) < 0.5
	var span := size.x if along else size.y
	var depth := size.y if along else size.x
	# room up to the wall's face beyond the tiles
	var reach := 0.5 - T / 2.0 if against else 0.0
	# in a home, anything the player can walk behind stays below their waist (and nothing fades)
	var front := home and behind_open(map, lo, size)
	var names: Array = k.get("home_m", k["m"]) if home else k["m"]
	if kind == "bookshelf":
		# One connected B footprint is one case. Keep the approved widths and never
		# squeeze a wide case into a single tile, or turn every home B into a cupboard.
		var fitted: Array = names.filter(func(n): return piece(n).get_aabb().size.x <= span * 0.96 + 0.001)
		if span >= 1.8:
			fitted = fitted.filter(func(n): return n != "bookcases/01-tall")
		if bookshelf_by_window(map, group):
			fitted = fitted.filter(func(n): return n == "bookcases/02-low")
		if fitted.is_empty():
			_furniture_problem("window-backed bookcase needs a two-tile low console at %s" % lo)
			return
		var avoid := _near_placed(group, false, _placed)
		var fresh := fitted.filter(func(n): return not n in avoid)
		if not fresh.is_empty():
			fitted = fresh
		if not fitted.is_empty():
			names = [fitted[posmod(hash(str(pick_seed) + str(lo)), fitted.size())]]
	if kind == "coffee_table" and map.get("room", {}).get("close_lounge", false):
		names = ["kk_table_low_2x2"] if minf(size.x, size.y) >= 1.8 else ["kk_table_low_2x1"]
	if front:
		var low := names.filter(func(n): return piece(n) != null and piece(n).get_aabb().size.y <= WAIST)
		if not low.is_empty():
			names = low
	# (the user's rule, 2026-11-15) never two exactly alike side by side, chairs excepted: a model a neighbouring
	# piece already has gives way to another choice or an alternative ("alt"). Connected counter runs are assemblies.
	var near := _near_placed(group, k.get("chair", false) or kind == "armchair", _placed)
	var used_alt := false
	# (standing torches are all the one model, and may flank a way: "alike")
	if not near.is_empty() and not k.get("alike", false):
		var fresh := names.filter(func(n): return not n in near)
		if fresh.is_empty():
			fresh = k.get("alt", []).filter(func(n): return not n in near and piece(n) != null 				and (not front or piece(n).get_aabb().size.y <= WAIST))
			used_alt = not fresh.is_empty()
		if not fresh.is_empty():
			names = fresh
		else:
			_furniture_problem("two alike %s pieces side by side at %s" % [kind, lo])
	var mesh := _choose(names, span, depth + reach, k.get("same", false))
	if mesh == null:
		return
	for n in names:
		if piece(n) == mesh:
			for q in group:
				_placed[q] = n
			break
	var bb := mesh.get_aabb()
	var sc := Vector3.ONE
	if mesh == piece("kk_drawers"):
		# A wide chest is always 1.7 tiles, including storage and alternative uses.
		if span < 1.8:
			_furniture_problem("wide drawers need two tiles at %s" % lo)
	elif k.get("rug", false):
		sc = Vector3(span * 0.92 / bb.size.x, 1.0, depth * 0.92 / bb.size.z)
	elif k.get("fit", false):
		sc = Vector3(span * 0.94 / bb.size.x, 1.0, minf(1.0, (depth + reach) * 0.94 / bb.size.z))
	elif k.get("fill", false):
		sc = Vector3(span * 0.98 / bb.size.x, 1.0, minf(1.0, (depth + reach) * 0.95 / bb.size.z))
	elif k.has("grow") and span >= 1.8:
		var s := minf(span * float(k["grow"]) / bb.size.x, (depth + reach) * 0.96 / bb.size.z)
		sc = Vector3(s, s, s)
	else:
		var s := minf(1.0, minf(span * 0.96 / bb.size.x, (depth + reach) * 0.96 / bb.size.z))
		sc = Vector3(s, s, s)
	# Authored tall planters keep their proportions within their blocked floor footprint.
	if k.has("height"):
		var s := minf(float(k["height"]) / bb.size.y, minf(span * 0.96 / bb.size.x, depth * 0.96 / bb.size.z))
		sc = Vector3.ONE * s
	if front and bb.size.y * sc.y > WAIST and bb.size.y * sc.y <= WAIST * WAIST_GIVE:
		# (an armchair's back a hand above the waist settles to it)
		sc.y *= WAIST / (bb.size.y * sc.y)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.scale = sc
	mi.rotation.y = yaw
	_decor_mats(mi)
	if kind == "bookshelf":
		_bookcase_materials(mi)
	# the pack's cloth: a building's chairs and stools match; each bed has its own blanket
	var cloth_at := posmod(pick_seed, CLOTH.size()) if k.get("same", false) 		else absi(hash(str(map.get("building", {}).get("seed", 0)) + str(lo))) % CLOTH.size()
	tint_fabric(mi, Color(CLOTH[cloth_at]))
	if map.get("room", {}).has("living_template") and kind in ["sofa", "armchair"]:
		# Legacy seating uses a coloured cloth atlas rather than the KayKit fabric channel.
		# Reuse its painted shading while taking the upholstery from this room's scheme.
		for surface_index in mesh.get_surface_count():
			var source := mesh.surface_get_material(surface_index) as BaseMaterial3D
			if source != null and source.albedo_texture != null and "furniture_cloth" in source.albedo_texture.resource_path:
				var key := "lounge_fabric:" + scheme + ":" + str(source.albedo_texture.get_rid())
				if not _mats.has(key):
					var material := ShaderMaterial.new()
					material.shader = load("res://scripts/gfx/lounge_fabric.gdshader")
					material.set_shader_parameter("albedo_tex", source.albedo_texture)
					material.set_shader_parameter("fabric", _sch("fabric"))
					_mats[key] = material
				mi.set_surface_override_material(surface_index, _mats[key])
	if k.has("tint"):
		var tm := StandardMaterial3D.new()
		var src := mesh.surface_get_material(0) as BaseMaterial3D
		if src != null:
			tm = src.duplicate()
		tm.albedo_color = Color(k["tint"])
		mi.material_override = tm
	var pos := center
	if against:
		# right up against the wall
		var wall_face := center + Vector3(back.x, 0, back.y) * (depth / 2.0 + reach)
		pos = wall_face - Vector3(back.x, 0, back.y) * (bb.size.z * sc.z / 2.0 + 0.01)
	if k.get("rug", false):
		pos.y = 0.012
	# Authored offsets attach small pieces to non-grid surfaces, such as a stair's
	# enclosing wall, while their tile and interaction approach stay unchanged.
	var offset: Vector2 = map.get("room", {}).get("furniture_offsets", {}).get(lo, Vector2.ZERO)
	pos += Vector3(offset.x, 0, offset.y)
	pos.y += dais_at(map, lo)
	if map.get("room", {}).get("cavern", false) and Elev.has(map):
		pos.y += Elev.surface(map, lo)
	if k.has("height"):
		pos.y -= bb.position.y * sc.y
	mi.position = pos
	mi.set_meta("furniture_origin", lo)
	mi.set_meta("furniture_kind", kind)
	parent.add_child(mi)
	if k.has("desk_side") and span >= 1.8:
		# a desk two tiles long: the table at one end, a chest of drawers at the other
		var shift := Basis(Vector3.UP, yaw) * Vector3(-(span / 2.0 - 0.5), 0, 0)
		mi.position += shift
		pos += shift
		var dr := _stand(k["desk_side"], mi.position - shift * 2.0, yaw)
		if dr != null and against:
			# its back to the wall too
			dr.position += Vector3(back.x, 0, back.y) * ((bb.size.z * sc.z - dr.mesh.get_aabb().size.z) / 2.0)
	# the piece and everything on it, to fade together if it's tall
	var pieces: Array = [mi]
	var top_y := bb.size.y * sc.y
	# things standing on it
	var tops: Array = map.get("room", {}).get("furniture_tops", {}).get(lo, k.get("top", []))
	if parlour and kind == "cabinet":
		# a parlour's cupboards hold its candles (_parlour_decor)
		tops = []
		_candle_spots.append(pos + Vector3(0, top_y, 0))
	elif used_alt and tops.is_empty():
		# a plain cupboard standing in for a dressed one gets a few things on it
		tops = KINDS["cabinet"]["top"]
	var near_tops := _near_placed(group, false, _placed_tops)
	var ends: bool = k.get("ends", false)
	if tops.size() > 1 and not ends:
		tops = tops.filter(func(n): return not n in near_tops)
	if not tops.is_empty() and (k.get("always_top", false) or used_alt or rng.randf() < 0.75):
		# ("ends": the first top at one end of the piece, the second at the other)
		var n_items := mini(2, tops.size()) if ends else (1 if k.get("always_top", false) else rng.randi_range(1, 1 + int(span * depth)))
		for i in n_items:
			var name: String = tops[i] if ends else (tops[rng.randi_range(0, tops.size() - 1)] if not k.get("always_top", false) else tops[0])
			if name == "":
				continue
			for q in group:
				_placed_tops[q] = name
			var t := MeshInstance3D.new()
			t.mesh = piece(name)
			if t.mesh == null:
				continue
			if front and top_y + t.mesh.get_aabb().size.y > WAIST:
				# (nothing on a piece at the front rises past the waist either)
				t.free()
				continue
			var spread := Vector3(bb.size.x * sc.x * 0.3, 0, bb.size.z * sc.z * 0.25)
			var off := Vector3(rng.randf_range(-1, 1) * spread.x, 0, rng.randf_range(-1, 1) * spread.z) if not k.get("always_top", false) else Vector3.ZERO
			t.scale = Vector3.ONE * float(k.get("top_scale", 1.0))
			if ends:
				# toward its end of the top, its whole footprint a hand inside the edges
				var tb: AABB = t.mesh.get_aabb()
				var room_x := maxf(0.0, bb.size.x * sc.x / 2.0 - 0.08 - tb.size.x * t.scale.x / 2.0)
				off = Vector3((-1.0 if i == 0 else 1.0) * minf(room_x, bb.size.x * sc.x * 0.3) - (tb.position.x + tb.size.x / 2.0) * t.scale.x,
					0, -(tb.position.z + tb.size.z / 2.0) * t.scale.z)
			var lift := 0.0
			if k.has("mat"):
				# a thin mat under it, a little bigger than it all round but never past the table's edges
				var foot := t.mesh.get_aabb().size * t.scale
				var mat := MeshInstance3D.new()
				var mb := BoxMesh.new()
				mb.size = Vector3(minf(foot.x + 0.1, bb.size.x * sc.x - 0.08), 0.008, minf(foot.z + 0.08, bb.size.z * sc.z - 0.06))
				mat.mesh = mb
				mat.material_override = plain_material(Color(k["mat"]))
				mat.position = pos + Basis(Vector3.UP, yaw) * off + Vector3(0, top_y + 0.004, 0)
				mat.rotation.y = yaw
				mat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				parent.add_child(mat)
				pieces.append(mat)
				lift = 0.008
			t.position = pos + Basis(Vector3.UP, yaw) * off + Vector3(0, top_y + lift, 0)
			t.rotation.y = yaw + (rng.randf_range(-0.6, 0.6) if not k.get("always_top", false) else 0.0)
			tint_fabric(t, Color(CLOTH[absi(hash(str(pos) + name)) % CLOTH.size()]))
			_decor_mats(t)
			parent.add_child(t)
			if kind == "phone":
				# it shakes when it rings
				preload("res://scripts/gfx/voxel_props.gd").fit_phone(t)
			pieces.append(t)
	if k.get("drinks", false):
		ConcertHall.dress_table(self, pos, top_y, yaw, pieces)
	if k.has("with"):
		var t2 := MeshInstance3D.new()
		t2.mesh = piece(k["with"])
		if t2.mesh != null:
			t2.position = pos + Basis(Vector3.UP, yaw) * Vector3(0.3, 0, -0.1)
			t2.rotation = Vector3(0, yaw, 0.15)
			parent.add_child(t2)
			pieces.append(t2)
	if k.get("goods", false):
		# (the band's storeroom keeps tins and boxes, concert_hall.gd)
		pieces.append_array(ConcertHall.pantry_goods(self, pos, yaw, bb, sc) if map.get("room", {}).get("goods", "") == "pantry"
			else _goods(pos, yaw, bb, sc))
	if home:
		pieces.append_array(_dress(kind, mi, bb, sc))
	elif top_y >= TALL and not map.get("room", {}).get("no_fade", false):
		# ("no_fade" rooms, such as the hotel lobby, keep every piece solid: the user's 2026-11-15 direction)
		add_prop(pieces, lo, size)
	if k.get("lamp", false):
		var l := OmniLight3D.new()
		l.light_color = Color("#ffcf8a")
		l.light_energy = 0.6
		l.omni_range = 2.6
		l.position = pos + Vector3(0, top_y - 0.1, 0)
		parent.add_child(l)
		lights.append(l)


## A bathroom with more than one toilet has stalls: a partition either side of each toilet, out from the wall it backs
## onto, and a stall door left a little open. (One toilet: the room is small and has none.)
func _stalls() -> void:
	var furn: Dictionary = map.get("furniture", {})
	var toilets := []
	for q in furn:
		if furn[q] == "toilet":
			toilets.append(q)
	if toilets.size() < 2:
		return
	var panel := StandardMaterial3D.new()
	panel.albedo_color = Color("#c9ccd2")
	panel.roughness = 0.6
	for q: Vector2i in toilets:
		# only alongside other toilets in the same room
		var room := _room_of(q)
		var n := 0
		for o in toilets:
			if room.has(o):
				n += 1
		if n < 2:
			continue
		var back := Vector2i.ZERO
		for d in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			if wallish(q.x + d.x, q.y + d.y):
				back = d
				break
		if back == Vector2i.ZERO:
			continue
		var out := Vector3(-back.x, 0, -back.y)
		var side := Vector3(out.z, 0, -out.x)
		var wall := Vector3(q.x + 0.5, 0, q.y + 0.5) - out * (0.5 - T / 2.0)
		var deep := 1.0 - T / 2.0
		var pieces := []
		for s in [-1.0, 1.0]:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.05, 1.7, deep) if out.x == 0 else Vector3(deep, 1.7, 0.05)
			bm.material = panel
			mi.mesh = bm
			mi.position = wall + out * deep / 2.0 + side * s * 0.47 + Vector3(0, 0.95, 0)
			parent.add_child(mi)
			pieces.append(mi)
		# the door, hinged on one partition and swung a little open into the room
		var door := MeshInstance3D.new()
		var db := BoxMesh.new()
		db.size = Vector3(0.84, 1.5, 0.04)
		db.material = panel
		door.mesh = db
		var hinge := wall + out * deep + side * 0.47
		var yaw := atan2(out.x, out.z) + 0.6
		door.rotation.y = yaw
		door.position = hinge + Basis(Vector3.UP, yaw) * Vector3(-0.42, 0, 0) + Vector3(0, 0.95, 0)
		parent.add_child(door)
		pieces.append(door)
		add_prop(pieces, q, Vector2.ONE)


## The tiles of the room `q` is in: everything reachable without crossing a wall or a doorway.
func _room_of(q: Vector2i) -> Dictionary:
	var seen := {q: true}
	var stack := [q]
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var r: Vector2i = p + d
			if seen.has(r) or r.x < 0 or r.y < 0 or r.x >= w or r.y >= h or wallish(r.x, r.y):
				continue
			seen[r] = true
			stack.append(r)
	return seen


func _counters() -> void:
	if mission:
		_reception_desk()
		return
	if ancient:
		_stone_counters()
		return
	var shop: String = map.get("building", {}).get("shop", "")
	if shop in ["center", "arena"]:
		_reception_desk()
		return
	var room: Dictionary = map.get("room", {})
	var goods: Array = room.get("counter_goods", COUNTER_GOODS.get(shop, ["product_1", "books", "cup"]))
	var display: bool = room.get("counter_display", true)
	var keeper := Vector2i(-99, -99)
	for n in map.get("npcs", []):
		if n.get("kind", "") in ["keeper", "guide", "receptionist"] or n.get("role", "") == "keeper":
			keeper = n["pos"]
			break
	var long_piece := piece("el_display")
	var short_piece := piece("counter")
	if long_piece == null or short_piece == null:
		return
	var till_done := false
	var done := {}
	for y in h:
		for x in w:
			if code(x, y) != MapGen.COUNTER or done.has(Vector2i(x, y)):
				continue
			# the customer side: open floor away from the keeper, preferring the side towards the camera
			var face := Vector2i(0, 1)
			for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if MapGen.walkable(code(q.x, q.y)) and q.distance_to(keeper) >= 1.1:
					face = d
					break
			# the whole run along the counter's face: east for a counter facing north or south, south otherwise
			var step := Vector2i(1, 0) if face.y != 0 else Vector2i(0, 1)
			var run := [Vector2i(x, y)]
			while true:
				var nx: Vector2i = run[-1] + step
				if code(nx.x, nx.y) != MapGen.COUNTER or done.has(nx):
					break
				# a tile whose open side faces another way starts a run of its own
				var open := nx + face
				if not MapGen.walkable(code(open.x, open.y)) and code(open.x, open.y) != MapGen.COUNTER:
					break
				run.append(nx)
			for q in run:
				done[q] = true
			var yaw := atan2(float(face.x), float(face.y))
			# pieces of about four tiles (never under three) for a long run; short runs are single base units
			var pieces := []
			if display and run.size() >= 3:
				var k := maxi(1, int(round(run.size() / 4.5)))
				var at := 0
				for pi in k:
					var len := (run.size() - at) / (k - pi)
					pieces.append([at, len])
					at += len
			var along := Vector3(step.x, 0, step.y)
			# each display counter's raised block, as [its middle, half its length] along the run
			var blocks := []
			for pc in pieces:
				var a: int = pc[0]
				var n: int = pc[1]
				var c := Vector3(run[a].x + 0.5, 0, run[a].y + 0.5) + Vector3(step.x, 0, step.y) * (n - 1) / 2.0
				var bb := long_piece.get_aabb()
				var mi := MeshInstance3D.new()
				mi.mesh = long_piece
				mi.scale = Vector3(n * 0.99 / bb.size.x, 1.0, 0.92 / bb.size.z)
				mi.rotation.y = yaw
				mi.position = c
				parent.add_child(mi)
				var mid := c + Basis(Vector3.UP, yaw) * Vector3((DISPLAY_BLOCK.x + DISPLAY_BLOCK.y) / 2.0 * mi.scale.x, 0, 0)
				blocks.append([mid.dot(along), (DISPLAY_BLOCK.y - DISPLAY_BLOCK.x) / 2.0 * mi.scale.x])
			var ends := Vector2(Vector3(run[0].x + 0.5, 0, run[0].y + 0.5).dot(along), Vector3(run[-1].x + 0.5, 0, run[-1].y + 0.5).dot(along))
			if pieces.is_empty():
				var sb := short_piece.get_aabb()
				for q in run:
					var mi2 := MeshInstance3D.new()
					mi2.mesh = short_piece
					mi2.scale = Vector3(1.0 / sb.size.x, 1.0 / sb.size.y, 0.9 / sb.size.z)
					mi2.rotation.y = yaw
					mi2.position = Vector3(q.x + 0.5, 0, q.y + 0.5)
					parent.add_child(mi2)
			var top := DISPLAY_TOP if not pieces.is_empty() else BASE_UNIT_TOP
			for q in run:
				if map.get("counter_phone", Vector2i(-1, -1)) == q:
					var spot := Vector3(q.x + 0.5, 0, q.y + 0.5)
					_counter_phone(spot + along * _off_block(spot.dot(along), 0.28, blocks, ends), yaw, top)
					continue
				# nothing stands on the counter straight in front of the keeper: they're seen and spoken to across it
				if q.distance_to(keeper) < 1.01:
					continue
				var item := ""
				var mine := false
				if not till_done and q.distance_to(keeper) < 1.5:
					item = TILL.get(shop, "mall_register")
					till_done = true
					mine = true
				elif not goods.is_empty() and rng.randf() < 0.45:
					item = goods[rng.randi_range(0, goods.size() - 1)]
				if item == "" or piece(item) == null:
					continue
				var t := MeshInstance3D.new()
				t.mesh = piece(item)
				var back := Basis(Vector3.UP, yaw)
				var half := maxf(t.mesh.get_aabb().size.x, t.mesh.get_aabb().size.z) / 2.0
				if mine:
					# by the keeper, at the back edge of the counter, its front (keys, screen) turned to them; slid along
					# past the counter's raised block if it would stand in it
					t.position = Vector3(q.x + 0.5, top, q.y + 0.5) + back * Vector3(0, 0, -0.2)
					t.position += along * _off_block(t.position.dot(along), half, blocks, ends)
					t.rotation.y = yaw + PI
				else:
					t.position = Vector3(q.x + 0.5, top, q.y + 0.5) + back * Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.15, 0.05))
					t.rotation.y = yaw + rng.randf_range(-0.5, 0.5)
					# goods never stand in the raised block
					if _off_block(t.position.dot(along), half, blocks, ends) != 0.0:
						t.free()
						continue
				parent.add_child(t)


## The red telephone on a counter (the room's "counter_phone"), on a white mat like the one on its usual table and
## turned to the customers. It shakes with the others when it rings.
func _counter_phone(at: Vector3, yaw: float, top: float) -> void:
	var t := MeshInstance3D.new()
	t.mesh = piece("phone_rotary")
	if t.mesh == null:
		return
	t.scale = Vector3.ONE * float(KINDS["phone"].get("top_scale", 1.0))
	var foot := t.mesh.get_aabb().size * t.scale
	var mat := MeshInstance3D.new()
	var mb := BoxMesh.new()
	mb.size = Vector3(foot.x + 0.1, 0.008, foot.z + 0.08)
	mat.mesh = mb
	mat.material_override = plain_material(Color(KINDS["phone"]["mat"]))
	mat.position = Vector3(at.x, top + 0.004, at.z)
	mat.rotation.y = yaw
	mat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mat)
	t.position = Vector3(at.x, top + 0.008, at.z)
	t.rotation.y = yaw
	preload("res://scripts/gfx/voxel_props.gd").fit_phone(t)
	parent.add_child(t)
	if map.get("room", {}).get("counter_phone_plant", false):
		var offset := Basis(Vector3.UP, yaw) * Vector3(0.7, 0, 0)
		var plant := _stand("home/plant_succulent", Vector3(at.x, top, at.z) + offset, yaw)
		if plant != null:
			var bb := plant.mesh.get_aabb()
			plant.scale = Vector3.ONE * (0.38 / bb.size.y)
			plant.position.y -= bb.position.y * plant.scale.y


## Report invalid furnishing to both the log and the interior audit.
func _furniture_problem(message: String) -> void:
	furniture_problems.append(message)
	push_error("%s: %s" % [map.get("room_key", ""), message])


## Models on neighbouring tiles, including diagonals; matching chairs are allowed.
func _near_placed(group: Array, chair: bool, of: Dictionary) -> Array:
	var out := []
	if chair:
		return out
	for q in group:
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				var r: Vector2i = q + Vector2i(dx, dy)
				if not r in group and of.has(r) and not of[r] in out:
					out.append(of[r])
	return out


## Pick the model that best fills the footprint; `same` keeps a building's chairs matching.
func _choose(names: Array, span: float, depth: float, same := false) -> Mesh:
	var best: Mesh = null
	var best_d := INF
	for i in names.size():
		var m := piece(names[i])
		if m == null:
			continue
		var bb := m.get_aabb()
		# how much it must shrink, plus how much room it leaves empty
		var shrink := maxf(0.0, maxf(bb.size.x / span, bb.size.z / depth) - 1.0)
		var empty := absf(span - bb.size.x) / span + absf(depth - bb.size.z) / depth * 0.5
		var tie := (0.0 if posmod(i - pick_seed, names.size()) == 0 else 0.1) if same else rng.randf() * 0.15
		var d := shrink * 3.0 + empty + tie
		if d < best_d:
			best_d = d
			best = m
	return best


## Goods on a shop's shelves: rows of packets and bottles at each shelf. Returns them.
func _goods(pos: Vector3, yaw: float, bb: AABB, sc: Vector3) -> Array:
	var out := []
	var basis := Basis(Vector3.UP, yaw)
	var width := bb.size.x * sc.x
	for shelf_y in [0.06, 0.36, 0.66]:
		var x := -width / 2.0 + 0.12
		while x < width / 2.0 - 0.1:
			var t := MeshInstance3D.new()
			t.mesh = piece(["product_1", "product_2", "product_3", "product_4", "bottle_2"][rng.randi_range(0, 4)])
			if t.mesh != null:
				t.position = pos + basis * Vector3(x, bb.size.y * sc.y * shelf_y, 0.0)
				t.rotation.y = yaw
				parent.add_child(t)
				out.append(t)
			x += rng.randf_range(0.1, 0.18)
	return out
