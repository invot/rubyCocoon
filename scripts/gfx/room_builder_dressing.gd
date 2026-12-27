extends "res://scripts/gfx/room_builder_windows.gd"
## Part of room_builder.gd: cubbies, closets, platforms, the wood of a room and dressing a home.



# ---------------------------------------------------------------- cubbies and closets
## Picks the wall cubbies and closets before the walls are built: closets where the template asks for them
## ("closets": [[x, y, w], ...], a run of back-wall tiles), and in a home a cubby or two on plain stretches of back
## wall with nothing tall before them, away from windows, doors and each other.
func _plan_cubbies() -> void:
	if map.get("puzzle", "") == "maze":
		var tp := preload("res://scripts/data/tide_puzzles.gd")
		_cubbies[tp.CUBBY_TILE] = {"inside": Vector2i.DOWN, "kind": "tide"}
		_cubbies[tp.CHEST_CUBBY_TILE] = {"inside": Vector2i.DOWN, "kind": "tide"}
	for cl in map.get("room", {}).get("closets", []):
		for i in int(cl[2]):
			_cubbies[Vector2i(int(cl[0]) + i, int(cl[1]))] = {"inside": Vector2i(0, 1), "kind": "closet", "x0": int(cl[0]), "w": int(cl[2])}
	if not home or map.get("room", {}).get("cubbies", -1) == 0:
		return
	if map.get("room", {}).has("cubby_sources"):
		for tile in map["room"]["cubby_sources"]:
			_cubbies[tile] = {"inside": Vector2i.DOWN, "kind": "cubby", "x0": tile.x, "w": 1}
		return
	var furn: Dictionary = map.get("furniture", {})
	var cands := []
	for y in range(0, h - 2):
		for x in range(2, w - 2):
			if code(x, y) != MapGen.IWALL or zone(x, y + 1) == "":
				continue
			var ok := true
			for dx in [-1, 0, 1]:
				if code(x + dx, y) != MapGen.IWALL or _cubbies.has(Vector2i(x + dx, y)):
					ok = false
			for dx in [-2, 2]:
				if code(x + dx, y) in [MapGen.IWINDOW, MapGen.IDOOR, MapGen.LOCKED] or _cubbies.has(Vector2i(x + dx, y)):
					ok = false
			var front: String = furn.get(Vector2i(x, y + 1), "")
			if map.get("room", {}).has("living_template") and (not MapGen.walkable(code(x, y + 1)) or map["npcs"].any(func(n): return n["pos"] == Vector2i(x, y + 1))):
				ok = false
			if front in ["wardrobe", "fridge", "pantry", "storage", "bookshelf", "shelf", "bunk", "coat_stand", "bed", "floor_lamp", "plant"] \
					or code(x, y + 1) in [MapGen.STAIRS_UP, MapGen.STAIRS_DOWN, MapGen.SHELF, MapGen.BOOKSHELF, MapGen.FIREPLACE, MapGen.BED]:
				ok = false
			if ok:
				cands.append(Vector2i(x, y))
	var want := int(map.get("room", {}).get("cubbies", 1 if w < 12 else 2))
	var r := RandomNumberGenerator.new()
	r.seed = pick_seed * 31 + 7
	var placed := 0
	while placed < want and not cands.is_empty():
		var t: Vector2i = cands.pop_at(r.randi_range(0, cands.size() - 1))
		if [-2, -1, 1, 2].any(func(dx): return _cubbies.has(t + Vector2i(dx, 0))):
			continue
		_cubbies[t] = {"inside": Vector2i(0, 1), "kind": "cubby", "x0": t.x, "w": 1}
		placed += 1


## A sealed stone recess using the shared cubby geometry, for the maze's drain lever or its treasure; its panel sinks
## below the raised walkway.
func _tide_cubby(x: int, y: int) -> void:
	var low := Elev.surface(map, Vector2i(x, y + 1))
	var high := low + 1.55
	_bars(x, y, _foot(x, y), low, true, false, true, true, false, false)
	_bars(x, y, high, H, true, false, true, true, false, false)
	var chest_cubby: bool = Vector2i(x, y) == preload("res://scripts/data/tide_puzzles.gd").CHEST_CUBBY_TILE
	_recess(x, y, Vector2i.DOWN, low, high, 0.46, TIDE_CUBBY_DEPTH if chest_cubby else TIDE_LEVER_DEPTH,
		true, _ashlar(stone.darkened(0.32)))
	var box := BoxMesh.new()
	box.size = Vector3(0.92, high - low, 0.12)
	box.material = wall_mat(default_zone)
	var panel := MeshInstance3D.new()
	panel.mesh = box
	var light := OmniLight3D.new()
	light.position = Vector3(x + 0.5, low + 1.0, y + 1.05)
	light.light_color = Color("#ffda82")
	light.omni_range = 3.0
	if Vector2i(x, y) == preload("res://scripts/data/tide_puzzles.gd").CHEST_CUBBY_TILE:
		# (the treasure's: shut, dark and its light off until the drain)
		var open: bool = map.get("tide_chest_open", false)
		panel.name = "SecretTreasurePanel"
		panel.position = Vector3(x + 0.5, (low + high) / 2.0, y + 0.64)
		panel.visible = not open
		light.light_energy = 2.0
		light.visible = open
		tide_chest_panel = panel
		tide_chest_light = light
	else:
		panel.name = "SecretSluicePanel"
		tide_panel_y = (low + high) / 2.0
		tide_step = int(map.get("tide_cubby_step", 0))
		panel.position = Vector3(x + 0.5, tide_panel_y - TIDE_STEP_DROP * tide_step, y + 0.64)
		panel.visible = not map.get("tide_cubby_open", false)
		light.light_energy = 2.0 if map.get("tide_cubby_open", false) else TIDE_STEP_GLOW * tide_step
		tide_panel = panel
		tide_cubby_light = light
	parent.add_child(panel)
	parent.add_child(light)


## Lowers (or raises) the shut panel to `steps` steps down, with the cubby's glow to match.
func step_tide_cubby(steps: int) -> void:
	if not is_instance_valid(tide_panel) or not tide_panel.visible:
		return
	tide_step = steps
	if _tide_tween != null and _tide_tween.is_valid():
		_tide_tween.kill()
	_tide_tween = parent.create_tween()
	_tide_tween.tween_property(tide_panel, "position:y", tide_panel_y - TIDE_STEP_DROP * steps, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tide_tween.parallel().tween_property(tide_cubby_light, "light_energy", TIDE_STEP_GLOW * steps, 0.55)


func reveal_tide_cubby() -> void:
	if not is_instance_valid(tide_panel):
		return
	if _tide_tween != null and _tide_tween.is_valid():
		_tide_tween.kill()
	var tw := parent.create_tween()
	_tide_tween = tw
	tw.tween_property(tide_panel, "position:y", tide_panel_y - 1.6, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(tide_cubby_light, "light_energy", 2.0, 1.2)
	await tw.finished
	tide_panel.hide()


## The treasure's panel sinks into the floor as its cubby lights up.
func reveal_tide_chest() -> void:
	if not is_instance_valid(tide_chest_panel) or not tide_chest_panel.visible:
		return
	tide_chest_light.light_energy = 0.0
	tide_chest_light.show()
	var tw := parent.create_tween()
	tw.tween_property(tide_chest_panel, "position:y", tide_chest_panel.position.y - 1.6, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(tide_chest_light, "light_energy", 2.0, 1.2)
	await tw.finished
	tide_chest_panel.hide()


## The wall of a cubby's or closet's tile, with its hole, lining and contents (from _walls, for that tile).
func _cubby_wall(x: int, y: int) -> void:
	var cb: Dictionary = _cubbies[Vector2i(x, y)]
	if cb["kind"] == "tide":
		_tide_cubby(x, y)
		return
	var inside: Vector2i = cb["inside"]
	var e := wallish(x + 1, y)
	var wv := wallish(x - 1, y)
	var lining := _trim_mat()
	var c := Vector3(x + 0.5, 0, y + 0.5)
	var inward := Vector3(inside.x, 0, inside.y)
	var yaw := atan2(float(inside.x), float(inside.y))
	if cb["kind"] == "cubby":
		_bars(x, y, _foot(x, y), CUBBY["y0"], true, false, e, wv, false, false)
		_bars(x, y, CUBBY["y1"], H, true, false, e, wv, false, false)
		_recess(x, y, inside, CUBBY["y0"], CUBBY["y1"], CUBBY["half"], CUBBY["depth"], true, lining)
		_casing(x, y, inside, CUBBY["y0"], CUBBY["y1"], CUBBY["half"], true)
		var things: Array = [["home/books_stack", "home/vase_round"], ["home/plant_succulent", "home/candles"], ["home/vase_bud", "home/books_stack"],
			["home/photo_standing", "home/plant_succulent"]][posmod(x * 7 + y + pick_seed, 4)]
		for i in things.size():
			_stand(things[i], c + inward * (T / 2.0 - CUBBY["depth"] * 0.5) + Vector3.RIGHT * (-0.13 + 0.26 * i) + Vector3.UP * CUBBY["y0"], yaw)
		_shelf_door(x, y, 1, CUBBY["half"] * 2.0, CUBBY["y0"], CUBBY["y1"], lining)
		return
	# a closet: the wall above it, and a recess down to the floor across its tiles (the end tiles carry the wall
	# beside the opening and the recess's sides; the first tile the casing round the whole of it)
	var x0: int = cb["x0"]
	var cw: int = cb["w"]
	var y1: float = CLOSET["y1"]
	var depth: float = CLOSET["depth"]
	_bars(x, y, y1, H, true, false, e, wv, false, false)
	var m := _row(y)
	var face := c + inward * T / 2.0
	var back := face - inward * depth
	var lo_x := float(x) + (0.12 if x == x0 else 0.0)
	var hi_x := float(x + 1) - (0.12 if x == x0 + cw - 1 else 0.0)
	var zr := zone(x, y + 1) if zone(x, y + 1) != "" else default_zone
	for f in [[face, inward], [c - inward * T / 2.0, -inward]]:
		var o: Vector3 = f[0]
		if x == x0:
			_face(m, zr, [Vector3(x, 0, o.z), Vector3(lo_x, 0, o.z), Vector3(lo_x, y1, o.z), Vector3(x, y1, o.z)], f[1], Vector3.RIGHT)
		if x == x0 + cw - 1:
			_face(m, zr, [Vector3(hi_x, 0, o.z), Vector3(x + 1, 0, o.z), Vector3(x + 1, y1, o.z), Vector3(hi_x, y1, o.z)], f[1], Vector3.RIGHT)
	if x == x0:
		m.quad("recess", lining, [Vector3(lo_x, 0, face.z), Vector3(lo_x, 0, back.z), Vector3(lo_x, y1, back.z), Vector3(lo_x, y1, face.z)],
			Vector3.RIGHT, Vector3.BACK, Vector3.DOWN, 0.86)
	if x == x0 + cw - 1:
		m.quad("recess", lining, [Vector3(hi_x, 0, face.z), Vector3(hi_x, 0, back.z), Vector3(hi_x, y1, back.z), Vector3(hi_x, y1, face.z)],
			Vector3.LEFT, Vector3.BACK, Vector3.DOWN, 0.86)
	m.quad("recess", lining, [Vector3(lo_x, y1, face.z), Vector3(hi_x, y1, face.z), Vector3(hi_x, y1, back.z), Vector3(lo_x, y1, back.z)],
		Vector3.DOWN, Vector3.RIGHT, Vector3.BACK, 0.8)
	m.quad("recess", lining, [Vector3(lo_x, 0, back.z), Vector3(hi_x, 0, back.z), Vector3(hi_x, y1, back.z), Vector3(lo_x, y1, back.z)],
		inward, Vector3.RIGHT, Vector3.DOWN, 0.82)
	m.quad("recess_floor", lining, [Vector3(lo_x, 0.002, face.z), Vector3(hi_x, 0.002, face.z), Vector3(hi_x, 0.002, back.z),
		Vector3(lo_x, 0.002, back.z)], Vector3.UP, Vector3.RIGHT, Vector3.BACK)
	var shelf := _trim_mat()
	var levels := [0.0, 0.62, 1.12, 1.6]
	for sy in levels.slice(1):
		# (chunky boards, the user's direction: nothing thin)
		m.box("closet_shelf", shelf, Vector3((lo_x + hi_x) / 2.0, sy, (face.z + back.z) / 2.0), Vector3(hi_x - lo_x, SHELF_T, depth))
	if x == x0:
		var mid := float(x0) + cw / 2.0
		var fz := face.z + inward.z * 0.014
		for s in [-1.0, 1.0]:
			m.box("casing", shelf, Vector3(mid + s * (cw / 2.0 - 0.12 + CASING / 2.0), y1 / 2.0, fz), Vector3(CASING, y1, 0.03))
		m.box("casing", shelf, Vector3(mid, y1 + CASING / 2.0, fz), Vector3(cw - 0.24 + CASING * 2.0, CASING, 0.03))
		_shelf_door(x0, y, cw, cw - 0.24, 0.04, y1, shelf)
	# what's kept in it: blankets and books low down, pots and vases higher up
	var shelf_things := [["home/basket_blankets"], ["kk_book_set"], ["home/books_stack", "home/plant_succulent"], ["home/vase_round"]]
	var mid_z := (face.z + back.z) / 2.0
	for li in levels.size():
		if x == x0 and li == 2 and not shelf_doors[Vector2i(x0, y)].reward.is_empty():
			continue
		var items: Array = shelf_things[(li + x) % shelf_things.size()]
		for i in items.size():
			var ax := lerpf(lo_x + 0.2, hi_x - 0.2, (i + 0.5) / float(items.size()))
			var it := _stand(items[i], Vector3(ax, levels[li] + (SHELF_T / 2.0 if li > 0 else 0.0) + 0.002, mid_z), yaw)
			if it != null:
				var bb := it.mesh.get_aabb()
				var fit := minf(1.0, minf((hi_x - lo_x - 0.12) / maxf(bb.size.x, 0.01), (depth - 0.06) / maxf(bb.size.z, 0.01)))
				fit = minf(fit, 0.44 / maxf(bb.size.y, 0.01))
				it.scale = Vector3.ONE * fit


## The wood framing a shelf's sliding glass: the room's furniture wood, set apart from the wall as picture frames are
## (_frame_wood), on the floor boards' grain.
func _glass_frame_wood() -> Material:
	var base := surface("floor_wood", Color.WHITE)
	var toned := _wood_tone(base.albedo_texture, _frame_wood()) if base.albedo_texture != null else null
	if toned == null:
		return surface("floor_wood", _frame_wood().lightened(0.3))
	var m := (toned as ShaderMaterial).duplicate() as ShaderMaterial
	m.set_shader_parameter("uv_scale", Vector2(base.uv1_scale.x, base.uv1_scale.y))
	return m


## Keep glazing separate from the static wall batches, so only its leaf moves. Its rails and the leaf's frame are wood.
func _shelf_door(x: int, y: int, columns: int, width: float, bottom: float, top: float, wood: Material) -> void:
	var door := preload("res://scripts/gfx/shelf_door.gd").new()
	parent.add_child(door)
	var glass := _glass().duplicate() as StandardMaterial3D
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.24
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	door.setup(Vector3(x + columns / 2.0, 0, y + 0.5 + T / 2.0 + 0.045), width, bottom, top, wood, glass)
	for dx in columns:
		var tile := Vector2i(x + dx, y)
		door.tiles.append(tile)
		shelf_doors[tile] = door
	# Stable, modest finds; revisiting never rerolls a shelf. Authors can override or disable a find.
	var tile := Vector2i(x, y)
	var source_tile: Vector2i = map.get("room", {}).get("cubby_sources", {}).get(tile, tile)
	var item := String(map.get("room", {}).get("shelf_items", {}).get(source_tile,
		"minor_potion" if posmod(pick_seed + source_tile.x * 7 + source_tile.y * 13, 4) == 0 else ""))
	if item != "":
		var room_id := "%s@%s" % [map.get("building", {}).get("interior", map.get("parent", "")), map.get("floor_num", 1)]
		var flag := "shelf:%s:%d:%d" % [room_id, source_tile.x, source_tile.y]
		door.stock(item, flag, tile, piece("bottle"), surface("window_frame", Color("#d7ab58")), 1.12 + SHELF_T / 2.0 + 0.002 if top > 2.0 else bottom)


## Every indoor platform shares the lobby's continuous bevelled wooden balustrade.
func _daises() -> void:
	var wood := _rail_mat()
	for d in map.get("room", {}).get("dais", []):
		# (a performance stage, "rails": false, stays open towards its audience: the Oasis Saloon's concert hall)
		if not d.get("rails", true):
			continue
		var r := _dais_rect(d)
		var steps := {}
		for st in d.get("steps", []):
			steps[Vector2i(int(st[0]), int(st[1]))] = true
		var edges := {}
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var t := Vector2i(x, y)
				if steps.has(t):
					continue
				for q in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
					var o: Vector2i = t + q
					if r.has_point(o) or steps.has(o) or not code(o.x, o.y) in [MapGen.IFLOOR, MapGen.ITILE, MapGen.RUG, MapGen.MAT, MapGen.FURN]:
						continue
					var key := Vector3i(q.x, q.y, x if q.x != 0 else y)
					if not edges.has(key):
						edges[key] = []
					edges[key].append(y if q.x != 0 else x)
		for key: Vector3i in edges:
			var spans: Array = edges[key]
			spans.sort()
			var first := int(spans[0])
			var last := first
			for i in range(1, spans.size() + 1):
				if i < spans.size() and int(spans[i]) == last + 1:
					last = int(spans[i])
					continue
				var fixed := float(key.z) + 0.5 + float(key.x if key.x != 0 else key.y) * 0.42
				# (a run that ends beside a wall carries on into the wall's face, so no gap shows between them)
				var before := Vector2i(key.z, first - 1) if key.x != 0 else Vector2i(first - 1, key.z)
				var after := Vector2i(key.z, last + 1) if key.x != 0 else Vector2i(last + 1, key.z)
				var start := float(first) - (0.5 - T / 2.0 if code(before.x, before.y) in WALLISH else 0.0)
				var end := float(last + 1) + (0.5 - T / 2.0 if code(after.x, after.y) in WALLISH else 0.0)
				var a := Vector3(fixed, DAIS_H, start) if key.x != 0 else Vector3(start, DAIS_H, fixed)
				var b := Vector3(fixed, DAIS_H, end) if key.x != 0 else Vector3(end, DAIS_H, fixed)
				_indoor_railing(a, b, wood)
				if i < spans.size():
					first = int(spans[i])
					last = first


## A room's own railings ("rails": [[x, y, side], ...], side one of "n" "e" "s" "w"): the indoor balustrade along the edge
## between that tile and the one beside it, on the floor there. Runs that meet carry on as one railing (DunGen's railing
## brush paints one edge a tile), and on a platform they stand on its top.
func _rails() -> void:
	var list: Array = map.get("room", {}).get("rails", [])
	if list.is_empty():
		return
	var wood := _rail_mat()
	# (edges gathered by the line they run along and the floor they stand on: a run of them is one railing)
	var runs := {}
	for e in list:
		if e.size() < 3:
			continue
		var t := Vector2i(int(e[0]), int(e[1]))
		var side := String(e[2]).substr(0, 1).to_lower()
		if t.x < 0 or t.y < 0 or t.x >= w or t.y >= h or not side in ["n", "e", "s", "w"]:
			continue
		# (Elev already has a platform's tiles a level up, so a rail on one stands on its top)
		var lift := Elev.surface(map, t) if Elev.has(map) else 0.0
		var along_x := side == "n" or side == "s"
		var line := float(t.y) + (0.08 if side == "n" else 0.92) if along_x else float(t.x) + (0.08 if side == "w" else 0.92)
		var key := "%s:%.2f:%.2f" % ["x" if along_x else "z", line, lift]
		if not runs.has(key):
			runs[key] = []
		runs[key].append(t.x if along_x else t.y)
	for key: String in runs:
		var parts := key.split(":")
		var along_x := parts[0] == "x"
		var fixed := float(parts[1])
		var lift := float(parts[2])
		var spans: Array = runs[key]
		spans.sort()
		var first: int = int(spans[0])
		var last := first
		for i in range(1, spans.size() + 1):
			if i < spans.size() and int(spans[i]) == last + 1:
				last = int(spans[i])
				continue
			var a := Vector3(float(first), lift, fixed) if along_x else Vector3(fixed, lift, float(first))
			var b := Vector3(float(last + 1), lift, fixed) if along_x else Vector3(fixed, lift, float(last + 1))
			_indoor_railing(a, b, wood)
			if i < spans.size():
				first = int(spans[i])
				last = first


## The warm wood of platforms' railings, steps and sides.
func _rail_mat() -> Material:
	var room: Dictionary = map.get("room", {})
	if room.has("wood"):
		# (recoloured exactly as the room's furniture is, so they match)
		var base := surface("floor_wood", Color.WHITE)
		var toned := _wood_tone(base.albedo_texture, Color(str(room["wood"]))) if base.albedo_texture != null else null
		if toned != null:
			var m := (toned as ShaderMaterial).duplicate() as ShaderMaterial
			m.set_shader_parameter("uv_scale", Vector2(base.uv1_scale.x, base.uv1_scale.y))
			return m
	return surface("floor_wood", Color(str(room.get("wood", "#b07a4c"))))


func _one_wood(node: Node) -> void:
	var wood := Color(str(map["room"]["wood"]))
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh
		if mesh == null or not WOOD_PIECES.any(func(k): return k in mesh.resource_path):
			continue
		for i in mesh.get_surface_count():
			if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_name(i) == "fabric":
				continue
			var mat = mi.get_surface_override_material(i)
			if mat == null:
				mat = mesh.surface_get_material(i)
			if mat is StandardMaterial3D and mat.albedo_texture != null:
				var toned := _wood_tone(mat.albedo_texture, wood)
				if toned != null:
					mi.set_surface_override_material(i, toned)


# ---------------------------------------------------------------- dressing a home
## Cushions, throws and quilts on a home's seats and beds (mi: the piece as placed, its box bb at scale sc).
func _dress(kind: String, mi: MeshInstance3D, bb: AABB, sc: Vector3) -> Array:
	var out := []
	var yaw := mi.rotation.y
	var basis := Basis(Vector3.UP, yaw)
	var wdt := bb.size.x * sc.x
	var dep := bb.size.z * sc.z
	var hgt := bb.size.y * sc.y
	var at := mi.position
	match kind:
		"sofa":
			for s in [-1.0, 1.0]:
				out.append(_stand("home/cushion_square", at + basis * Vector3(s * wdt * 0.22, hgt * 0.48, -dep * 0.14), yaw))
			out.append(_stand("home/throw_blanket", at + basis * Vector3(wdt * 0.4, hgt * 0.74, 0.0), yaw))
		"armchair":
			out.append(_stand("home/cushion_square", at + basis * Vector3(0, hgt * 0.48, -dep * 0.14), yaw))
		"bed":
			# a patchwork quilt across the foot of the bed, lying on the covers (the mattress's top and sides measured
			# from the bed's own mesh, not guessed from its height, which counts the headboard) and hanging down both
			# sides of the bed most of the way to its frame, its fold rolled along the edge nearest the pillow
			var z := bb.size.z * 0.3
			var top := _surface_top(mi.mesh, bb.get_center().x, z - 0.2, z + 0.2, bb.size.x * 0.35)
			var half := _surface_side(mi.mesh, top * 0.7, z, bb)
			var q := MeshInstance3D.new()
			q.mesh = draped_quilt(half * sc.x, top * sc.y * 0.6, 0.6 * sc.z)
			q.material_override = HomeDecor.atlas_material(scheme)
			q.position = at + basis * Vector3(0, top * sc.y, z * sc.z)
			q.rotation.y = yaw
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(q)
			out.append(q)
	return out.filter(func(n): return n != null)


## A home's walls, dressed generously (the user's direction: shelves, paintings and the like): a big framed print
## centred over each bed and sofa against a back wall (the rocket over the bed in the player's own room), a mirror
## over a dresser, a dressed shelf over a desk, and on the other plain stretches of back wall a lone large print where
## three tiles are free, gallery pairs, clocks, dressed shelves and hanging plants; the side walls, seen at an angle,
## get flatter pieces. Paintings are boxy prints in thick frames (HomeDecor.framed_print); shelves are KayKit's chunky
## ones with a varied handful of things on them (_dressed_shelf). Nothing goes over a window's curtains, a cubby, or
## behind anything tall.
func _home_wall_decor() -> void:
	var furn: Dictionary = map.get("furniture", {})
	var hung := {}
	var mine := String(map.get("room_key", "")) == "home_bed"
	var up := Vector2i(0, 1)
	for part in furniture_groups(map):
		var kind: String = part["kind"]
		if not kind in ["bed", "sofa", "bunk"]:
			continue
		var layout := furniture_layout(map, kind, part["tiles"])
		if layout["back"] != Vector2i(0, -1) or not layout["against"]:
			continue
		var lo: Vector2i = layout["lo"]
		var size: Vector2 = layout["size"]
		var cx := lo.x + size.x / 2.0
		var tx := int(floor(cx))
		var ty := lo.y - 1
		var wall_clear := [tx - 1, tx, tx + 1].all(func(q):
			var p := Vector2i(q, ty)
			return code(q, ty) == MapGen.IWALL and not _cubbies.has(p) and not _by_window.has(p) \
				and not (scaraba_textiles and _wall_used.has(p)))
		if not wall_clear:
			continue
		var side := cx - (tx + 0.5)
		if kind == "bunk":
			_hang_decor("bunting", tx, ty, up, 2.25, side)
		elif mine and kind == "bed":
			_hang_frame(tx, ty, up, 1.8, side, 0.66, 0.86, HomeDecor.ROCKET)
		elif kind == "bed":
			if size.x >= 2.0:
				_hang_frame(tx, ty, up, 1.75, side, 1.2, 0.84)
				_hang_decor("wall_sconce", tx, ty, up, 1.55, side - size.x / 2.0 - 0.18)
				_hang_decor("wall_sconce", tx, ty, up, 1.55, side + size.x / 2.0 + 0.18)
			else:
				_hang_frame(tx, ty, up, 1.75, side, 0.62, 0.8)
		else:
			_hang_frame(tx, ty, up, 1.72, side, 1.2, 0.84)
			_hang_frame(tx, ty, up, 1.76, side - 0.98, 0.42, 0.54)
			_hang_frame(tx, ty, up, 1.76, side + 0.98, 0.42, 0.54)
		for q in [tx - 1, tx, tx + 1]:
			hung[Vector2i(q, ty)] = true
	var r := RandomNumberGenerator.new()
	r.seed = pick_seed * 13 + 5
	var low_front := ["", "sofa", "armchair", "dresser", "cabinet", "basket", "pouf", "chair", "table", "coffee_table"]
	for y in range(0, h - 1):
		for x in range(0, w):
			if code(x, y) != MapGen.IWALL or hung.has(Vector2i(x, y)) or _cubbies.has(Vector2i(x, y)) or _by_window.has(Vector2i(x, y)):
				continue
			if scaraba_textiles and _wall_used.has(Vector2i(x, y)):
				continue
			for inside in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)]:
				var t: Vector2i = Vector2i(x, y) + inside
				if zone(t.x, t.y) == "":
					continue
				var along := Vector2i(inside.y, inside.x)
				if not (wallish(x + along.x, y + along.y) and wallish(x - along.x, y - along.y)):
					continue
				# (back walls are dressed tile by tile; the side walls, seen at an angle, every other tile)
				if inside.y != 1 and (hung.has(Vector2i(x, y) + along) or hung.has(Vector2i(x, y) - along)):
					continue
				var front_kind: String = furn.get(t, "")
				var c := code(t.x, t.y)
				if c in [MapGen.SHELF, MapGen.BOOKSHELF, MapGen.BOARD, MapGen.TERMINAL, MapGen.FIREPLACE, MapGen.COUNTER, MapGen.STAIRS_UP,
						MapGen.STAIRS_DOWN] or front_kind in ["fridge", "wardrobe", "pantry", "storage", "bookshelf", "shelf", "bunk",
						"floor_lamp", "plant", "mirror"]:
					continue
				var got: Node3D = null
				var roll := r.randf()
				if inside.y == 1:
					match front_kind:
						"dresser", "cabinet":
							got = _hang_decor("mirror_arch", x, y, inside, 1.55, 0.0) if roll < 0.4 else _dressed_shelf(x, y, inside, 1.32, 0.0, false)
						"desk", "computer":
							got = _dressed_shelf(x, y, inside, 1.45, 0.0, false)
						"counter", "kitchen_sink", "stove":
							got = _dressed_shelf(x, y, inside, 1.5, 0.0, false) if roll < 0.6 else _hang_decor("plant_hanging", x, y, inside, 2.1, 0.0)
						"basin":
							got = _hang_decor("mirror_arch", x, y, inside, 1.5, 0.0)
						_:
							# three free tiles in a row: now and then a large print that holds the wall on its own, or a
							# long dressed shelf over two of them
							var run3 := true
							for dx in [1, 2]:
								var q := Vector2i(x + dx, y)
								if code(q.x, q.y) != MapGen.IWALL or _cubbies.has(q) or _by_window.has(q) or hung.has(q) \
										or (scaraba_textiles and _wall_used.has(q)) \
										or not furn.get(q + inside, "") in low_front or code(q.x, q.y + 1) in [MapGen.STAIRS_UP, MapGen.STAIRS_DOWN]:
									run3 = false
							if run3 and roll < 0.45:
								if roll < 0.3:
									var tall := r.randf() < 0.35
									got = _hang_frame(x, y, inside, 1.62, 1.0, 0.95 if tall else 1.55, 1.2 if tall else 1.05)
									for dx in [0, 1, 2]:
										hung[Vector2i(x + dx, y)] = true
								else:
									got = _dressed_shelf(x, y, inside, 1.3, 0.5, true)
									hung[Vector2i(x + 1, y)] = true
								hung[Vector2i(x, y)] = true
								break
							roll = r.randf()
							if hung.has(Vector2i(x - 1, y)) and hung.has(Vector2i(x - 2, y)) and roll > 0.9:
								# (now and then a gap, so the wall breathes)
								break
							if roll < 0.26:
								_hang_frame(x, y, inside, 1.62, -0.17, 0.44, 0.58)
								got = _hang_frame(x, y, inside, 1.7, 0.25, 0.32, 0.42)
							elif roll < 0.4 and not _clock_hung:
								got = _hang_decor("wall_clock", x, y, inside, 1.85, 0.0)
								_clock_hung = _mark_clock(got)
							elif roll < 0.6:
								got = _dressed_shelf(x, y, inside, 1.3, 0.0, false)
							elif roll < 0.74:
								got = _hang_frame(x, y, inside, 1.62, 0.0, 0.6, 0.6)
							elif roll < 0.86:
								got = _hang_decor("plant_hanging", x, y, inside, 2.1, 0.0)
							else:
								got = _hang_decor("tapestry", x, y, inside, 1.85, 0.0)
				elif roll < 0.8:
					var pick: String = ["woven_plate", "frame_s", "wall_sconce", "frame_sq", "frame_p", "plant_hanging"][r.randi_range(0, 5)]
					match pick:
						"frame_s":
							got = _hang_frame(x, y, inside, 1.62, 0.0, 0.34, 0.44)
						"frame_sq":
							got = _hang_frame(x, y, inside, 1.62, 0.0, 0.5, 0.5)
						"frame_p":
							got = _hang_frame(x, y, inside, 1.62, 0.0, 0.48, 0.64)
						_:
							got = _hang_decor(pick, x, y, inside, {"wall_sconce": 1.6, "plant_hanging": 2.1}.get(pick, 1.62), 0.0)
				if got != null:
					hung[Vector2i(x, y)] = true
				break


## A boxy framed print fw x fh hung on wall tile (x, y) facing `inside`, its middle `up` high and `side` along; a new
## print each time unless one is given. Every frame is the room's furniture wood (_frame_wood), never the floor's,
## the wall's or the trim's colour (the user's rule, 2026-11-15).
func _hang_frame(x: int, y: int, inside: Vector2i, up: float, side: float, fw: float, fh: float, print_id := "") -> MeshInstance3D:
	var over := {"wood": _frame_wood().to_html(false)}
	var mi := HomeDecor.framed_print(fw, fh, print_id if print_id != "" else _next_print(), scheme, _colourway(), false, over)
	var yaw := atan2(float(inside.x), float(inside.y))
	mi.position = Vector3(x + 0.5, up, y + 0.5) + Vector3(inside.x, 0, inside.y) * (T / 2.0 + 0.004) \
		+ Basis(Vector3.UP, yaw) * Vector3(side, 0, 0)
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_attach(x, y, mi)
	return mi


## A picture frame's wood: the room's furniture wood (its template's "wood", else KayKit's), never the floor's. Where
## that is too near the wall's paint it is deepened (on a pale wall) or lightened (on a dark one) until it contrasts.
func _frame_wood() -> Color:
	var room: Dictionary = map.get("room", {})
	var wood := Color(str(room["wood"])) if room.has("wood") else KAYKIT_WOOD
	if not home:
		return wood
	var wl := _sch("wall").get_luminance()
	for i in 6:
		if absf(wood.get_luminance() - wl) >= FRAME_CONTRAST:
			break
		wood = wood.darkened(0.2) if wl >= 0.45 else wood.lightened(0.2)
	return wood


## One of KayKit's chunky wall shelves (the long one over two tiles, else the short one), hung on wall tile (x, y)
## `up` high and `side` along, with a few things on it picked from SHELF_THINGS so no two shelves look alike.
func _dressed_shelf(x: int, y: int, inside: Vector2i, up: float, side: float, long: bool) -> MeshInstance3D:
	var base := _hang("kk_shelf_bare_large" if long else "kk_shelf_bare_small", x, y, inside, up, side)
	if base == null:
		return null
	tint_fabric(base, _sch("fabric"))
	var bb := base.mesh.get_aabb()
	var yaw := base.rotation.y
	var basis := Basis(Vector3.UP, yaw)
	# the board's top, between its two end blocks
	var inner := bb.size.x / 2.0 - 0.12
	var top := bb.size.y * 0.42
	var rr := RandomNumberGenerator.new()
	rr.seed = hash(Vector3i(x, y, pick_seed))
	var pool: Array = SHELF_THINGS.duplicate()
	var n := rr.randi_range(2, 4) if long else rr.randi_range(1, 2)
	for i in n:
		var at := lerpf(-inner, inner, (i + 0.5) / float(n))
		var name: String = pool.pop_at(rr.randi_range(0, pool.size() - 1))
		var mesh := piece(name)
		if mesh == null:
			continue
		var mb := mesh.get_aabb()
		# it fits its share of the board, the shelf's depth, and stays small
		var fit := minf(1.0, minf((inner * 2.0 / n) / maxf(mb.size.x, 0.01), (bb.size.z * 0.9) / maxf(mb.size.z, 0.01)))
		fit = minf(fit, 0.42 / maxf(mb.size.y, 0.01))
		var it := _stand(name, base.position + basis * Vector3(at + rr.randf_range(-0.03, 0.03), 0, 0) + Vector3(0, top, 0),
			yaw + rr.randf_range(-0.25, 0.25), fit)
		if it != null:
			tint_fabric(it, Color(CLOTH[rr.randi_range(0, CLOTH.size() - 1)]))
	return base


## A closed pair of staff-only wooden leaves (gate_fit says where), slightly below the counter's top; its fixture
## tiles supply the movement barrier.
func _counter_gate(group: Array) -> void:
	var fit := gate_fit(map, group)
	if not fit["anchored"]:
		push_warning("Counter gate needs a counter or wall at both ends: %s %s" % [map.get("room_key", ""), group])
	var a: Vector2i = fit["along"]
	var lo: Vector2i = fit["lo"]
	var hi: Vector2i = fit["hi"]
	var ends: Array = fit["ends"]
	var side: int = fit["side"]
	var along := Vector3(a.x, 0, a.y)
	var across := Vector3(a.y, 0, a.x)
	# its visible ends: a wall's face (walls stand in the middle of their tiles) or a counter's back; the leaves run on
	# into the wall or counter a little, so no crack shows
	var reach := {"wall": 0.5 - T / 2.0, "counter": 0.05, "": -0.06}
	var sink := {"wall": 0.03, "counter": 0.1, "": 0.0}
	var start := float(lo.x if a.x != 0 else lo.y) - float(reach[ends[0]])
	var stop := float(hi.x if a.x != 0 else hi.y) + 1.0 + float(reach[ends[1]])
	var mid := (start + stop) / 2.0
	var line := float(lo.y if a.x != 0 else lo.x) + 0.5 + side * (0.5 - GATE_FACE - 0.015)
	# the hinges on the staff side, away from the counter's end
	var staff := -float(side) if side != 0 else 1.0
	var desk: bool = mission or ancient or map.get("building", {}).get("shop", "") in ["center", "arena"]
	var top := DESK_TOP - 0.14 if desk else DISPLAY_TOP - 0.05
	var at := func(u: float, y: float, v: float) -> Vector3: return along * u + Vector3.UP * y + across * (line + v)
	var dims := func(u: float, y: float, v: float) -> Vector3: return (along * u + Vector3.UP * y + across * v).abs()
	var wood := _rail_mat()
	var panel := surface("floor_wood", MISSION_WOOD.lightened(0.12))
	var iron := surface("wall_plaster", Color("#554534"))
	var tall := top - 0.12
	for leaf in 2:
		var u0: float = start - float(sink[ends[0]]) if leaf == 0 else mid + 0.0125
		var u1: float = mid - 0.0125 if leaf == 0 else stop + float(sink[ends[1]])
		var v0: float = start if leaf == 0 else mid
		var v1: float = mid if leaf == 0 else stop
		floor_mesher.box("counter_gate_wood", wood, at.call((u0 + u1) / 2.0, 0.12 + tall / 2.0, 0.0), dims.call(u1 - u0, tall, 0.14))
		for face in [-1.0, 1.0]:
			floor_mesher.box("counter_gate_panel", panel, at.call((v0 + v1) / 2.0, 0.12 + tall * 0.45, face * 0.076),
				dims.call(maxf(v1 - v0 - 0.2, 0.1), tall * 0.55, 0.018))
		_beam("counter_gate_cap", wood, at.call(v0 + 0.02, top - 0.04, 0.0), at.call(v1 - 0.02, top - 0.04, 0.0), 0.095, true)
		var hinge: float = start + 0.09 if leaf == 0 else stop - 0.09
		for y in [0.12 + tall * 0.22, 0.12 + tall * 0.75]:
			floor_mesher.box("counter_gate_hinge", iron, at.call(hinge, y, staff * 0.08), dims.call(0.16, 0.1, 0.04))


func _luggage_stack(x: int, y: int) -> void:
	var strap := surface("wall_plaster", Color("#4a2c1a"))
	var stack: Array = LUGGAGE_STACKS[absi(x * 7 + y * 3) % LUGGAGE_STACKS.size()]
	# against the wall behind the tile (the balcony wall's face for the lobby)
	var back := float(y) + T / 2.0 + 0.04
	var base := 0.0
	for i in stack.size():
		var size := Vector3(stack[i][0], stack[i][1], stack[i][2])
		var colour := Color(LUGGAGE_COLOURS[absi(x * 5 + i * 2 + y) % LUGGAGE_COLOURS.size()])
		var c := Vector3(float(x) + 0.5, base + size.y * 0.5, back + size.z * 0.5)
		floor_mesher.box("luggage_" + colour.to_html(), surface("wall_plaster", colour), c, size)
		# two straps round the case, a little proud of it, and a handle on the front face
		for side in [-0.27, 0.27]:
			floor_mesher.box("luggage_strap", strap, c + Vector3(size.x * side, 0, 0), Vector3(0.07, size.y + 0.02, size.z + 0.02))
		floor_mesher.box("luggage_strap", strap, c + Vector3(0, 0, size.z * 0.5 + 0.02), Vector3(0.2, 0.06, 0.05))
		base += size.y

## Hotel fixtures share the room's painted, texture-sampling surfaces.
func _hotel_details() -> void:
	var room: Dictionary = map.get("room", {})
	if not String(map.get("room_key", "")).begins_with("hotel_"):
		return
	# Larger framed prints use the shared art builder, with authored spans clear of doors and windows.
	for art in room.get("paintings", []):
		_hang_frame(int(art[0]), int(art[1]), Vector2i(int(art[2]), int(art[3])),
			float(art[4]), float(art[5]), float(art[6]), float(art[7]))
	var ivory := surface("wall_plaster", Color("#eee3cd"))
	var dark := surface("wall_plaster", Color("#414951"))
	var tile := surface("floor_tiles", Color("#a3c8c2"))
	if room.get("balcony", false):
		var wood := surface("floor_wood", MISSION_WOOD)
		# Reception's separate rear counter sits below shelves and framed paintings on the balcony wall.
		for x in [6.8, 13.2]:
			var shelf := _stand("home/floating_shelf", Vector3(x, 1.85, 4.12), 0, 1.6)
			if shelf != null:
				_stand("home/books_stack", Vector3(x - 0.28, 1.93, 4.2), 0, 0.9)
				_stand("home/vase_flowers", Vector3(x + 0.4, 1.93, 4.2), 0, 0.9)
		for x in [9.0, 11.0]:
			var painting := _hang_frame(int(x), 4, Vector2i.DOWN, 1.78, 0, 1.8, 1.2)
			painting.position = Vector3(x, 1.78, 4.12)
		var paper := surface("wall_plaster", Color("#f6f0e5"))
		for x in [8.0, 11.4]:
			for sheet in 9:
				floor_mesher.box("reception_papers", paper, Vector3(x + sin(float(sheet)) * 0.025, DESK_TOP + 0.004 + float(sheet) * 0.007, 4.5 + cos(float(sheet)) * 0.018), Vector3(0.62, 0.006, 0.43))
		floor_mesher.box("balcony_wall", ivory, Vector3(10.5, 1.35, 4.0), Vector3(19.8, 2.7, T))
		# Seal the floor, rear and side walls beneath the open balcony; no void shows between its columns.
		for y in range(1, 4):
			for x in range(1, 20):
				_floor_quad(x, y, 0, 0, 1, 1, "hall", 0)
		floor_mesher.box("hotel_ivory", ivory, Vector3(10.5, 1.35, 0.5), Vector3(20, 2.7, T))
		for x in [0.5, 20.5]:
			floor_mesher.box("hotel_ivory", ivory, Vector3(x, 1.35, 2.25), Vector3(T, 2.7, 3.5))
		floor_mesher.box("hotel_ivory", ivory, Vector3(10.5, 2.58, 2.25), Vector3(19.8, 0.18, 3.5))
		var rail_wood := _rail_mat()
		# Unbroken, bevelled wooden rails meet the stair rails at the two stout landing posts.
		_indoor_railing(Vector3(1.0, 2.7, 4.0), Vector3(16.04, 2.7, 4.0), rail_wood)
		_indoor_railing(Vector3(17.96, 2.7, 4.0), Vector3(20.0, 2.7, 4.0), rail_wood)
		for x in [3.5, 9.5, 14.5]:
			floor_mesher.box("hotel_ivory", ivory, Vector3(x, 1.28, 3.8), Vector3(0.25, 2.56, 0.25))
		# One continuous sloped beam per side, following the five-tile flight rather than little stepped pieces.
		for x in [16.04, 17.96]:
			_indoor_railing(Vector3(x, 2.7, 4.0), Vector3(x, 0, 9.0), rail_wood)

	for fixture in room.get("fixtures", []):
		if fixture[2] == "plant_table":
			var c := Vector3(float(fixture[0]) + 0.5, 2.7, float(fixture[1]) + 0.5)
			var table := _stand("kk_table_small", c, 0, 0.7)
			if table != null:
				var bb := table.mesh.get_aabb()
				table.position.y -= bb.position.y * table.scale.y
				var top := table.position.y + bb.end.y * table.scale.y
				var name: String = ["home/plant_pillow_tall", "home/plant_pillow_round"][int(fixture[0]) % 2]
				var plant := _stand(name, Vector3(c.x, top, c.z), 0)
				if plant != null:
					var pb := plant.mesh.get_aabb()
					plant.scale = Vector3.ONE * (0.85 / pb.size.y)
					plant.position.y -= pb.position.y * plant.scale.y
			continue
		if fixture[2] == "luggage":
			_luggage_stack(int(fixture[0]), int(fixture[1]))
			continue
		if fixture[2] == "hot_tub_sign":
			# on the platform's front railing, facing the camera
			preload("res://scripts/gfx/hotel_spa.gd").plaque(parent, Vector2i(int(fixture[0]), int(fixture[1])), DAIS_H, ivory)
			continue
		if fixture[2] != "ice_maker":
			continue
		var c := Vector3(float(fixture[0]) + 0.5, 0, float(fixture[1]) + 0.5)
		floor_mesher.box("hotel_ivory", ivory, c + Vector3(0, 0.62, 0), Vector3(0.86, 1.24, 0.76))
		floor_mesher.box("hotel_iron", dark, c + Vector3(0, 0.7, 0.39), Vector3(0.56, 0.38, 0.025))
		floor_mesher.box("hotel_tile", tile, c + Vector3(0, 0.47, 0.45), Vector3(0.62, 0.07, 0.16))
		floor_mesher.box("hotel_iron", dark, c + Vector3(0.26, 1.08, 0.39), Vector3(0.12, 0.07, 0.03))
	if map.get("room_key", "") == "hotel_pool":
		# The spa stands on the same walkable dais used by room floors and movement.
		preload("res://scripts/gfx/hotel_spa.gd").build(parent, Vector3(3, DAIS_H, 2), tile, ivory)
	if room.has("pool_ladder"):
		_pool_ladder(Vector2i(int(room["pool_ladder"][0]), int(room["pool_ladder"][1])))
	for treadmill in room.get("treadmills", []):
		var c := Vector3(float(treadmill[0]) + 0.5, 0, float(treadmill[1]) + 0.5)
		floor_mesher.box("hotel_ivory", ivory, c + Vector3(0, 0.08, 0.1), Vector3(0.95, 0.16, 1.85))
		floor_mesher.box("hotel_iron", dark, c + Vector3(0, 0.18, 0.1), Vector3(0.7, 0.04, 1.55))
		for side in [-1, 1]:
			floor_mesher.box("hotel_ivory", ivory, c + Vector3(side * 0.43, 0.68, -0.7), Vector3(0.07, 1.2, 0.07))
		floor_mesher.box("hotel_iron", dark, c + Vector3(0, 1.25, -0.7), Vector3(0.92, 0.2, 0.32))


## A swimming pool's steel ladder on water tile `p` (a template's "pool_ladder"), against the pool's edge toward the
## floor beside it: two stout rails rising out of the water and arching over the coping onto the deck, with rungs
## below the surface. It stands within the edge's half tile, so the deck in front stays walkable.
func _pool_ladder(p: Vector2i) -> void:
	var out := Vector2i.ZERO
	for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
		if code(p.x + d.x, p.y + d.y) != MapGen.WATER and not code(p.x + d.x, p.y + d.y) in WALLISH:
			out = d
			break
	if out == Vector2i.ZERO:
		return
	var steel: StandardMaterial3D = surface("wall_plaster", Color("#c4cfd6"))
	steel.metallic = 0.55
	steel.roughness = 0.35
	var o := Vector3(out.x, 0, out.y)
	var side := Vector3(absf(out.y), 0, absf(out.x))
	var edge := Vector3(p.x + 0.5, 0, p.y + 0.5) + o * 0.5
	for s in [-0.24, 0.24]:
		var at: Vector3 = edge + side * s
		var pts := [at - o * 0.14 + Vector3(0, -0.5, 0), at - o * 0.14 + Vector3(0, 0.62, 0), at - o * 0.08 + Vector3(0, 0.76, 0),
			at + o * 0.08 + Vector3(0, 0.76, 0), at + o * 0.16 + Vector3(0, 0.62, 0), at + o * 0.16 + Vector3(0, 0.0, 0)]
		for i in pts.size() - 1:
			_beam("pool_ladder", steel, pts[i], pts[i + 1], 0.045, true)
		# a round foot plate where the rail meets the deck
		_beam("pool_ladder", steel, at + o * 0.16, at + o * 0.16 + Vector3(0, 0.03, 0), 0.08, true)
	for y in [-0.42, -0.22, 0.0]:
		_beam("pool_ladder", steel, edge - o * 0.14 - side * 0.24 + Vector3(0, y, 0), edge - o * 0.14 + side * 0.24 + Vector3(0, y, 0), 0.04, true, 0.6)


## The shared indoor balustrade: a continuous solid handrail, a lower rail, broad slats and capped, stout posts.
## Both level and sloping runs share the same bevelled, texture-sampling wood and closed ends.
func _indoor_railing(a: Vector3, b: Vector3, wood: Material) -> void:
	var length := a.distance_to(b)
	_beam("hotel_wood_rail", wood, a + Vector3.UP * 0.98, b + Vector3.UP * 0.98, 0.17, true, 0.7)
	_beam("hotel_wood_rail", wood, a + Vector3.UP * 0.24, b + Vector3.UP * 0.24, 0.075, true, 0.75)
	var posts := maxi(1, ceili(length / 1.6))
	for i in range(posts + 1):
		var base := a.lerp(b, float(i) / posts)
		_beam("hotel_wood_rail", wood, base, base + Vector3.UP * 1.08, 0.145, true)
		_beam("hotel_wood_rail", wood, base + Vector3.UP * 1.06, base + Vector3.UP * 1.18, 0.19, true)
	var slats := maxi(2, ceili(length / 0.44))
	for i in range(1, slats):
		var t := float(i) / slats
		var nearest_post := absf(t * posts - roundf(t * posts)) * length / posts
		if nearest_post < 0.22:
			continue
		var base := a.lerp(b, t)
		_beam("hotel_wood_rail", wood, base + Vector3.UP * 0.24, base + Vector3.UP * 0.9, 0.065, true)


## A room whose walls are covered in art (a template's "art_walls", the user's direction for the café, 2026-11-15):
## every free stretch of back and side wall gets boxy framed prints hung salon-style at varied heights, a large one
## across two tiles now and then, nothing over windows, doors, curtains or tall furniture.
func _art_walls() -> void:
	var furn: Dictionary = map.get("furniture", {})
	var hung := {}
	var r := RandomNumberGenerator.new()
	r.seed = pick_seed * 17 + 3
	for y in range(0, h - 1):
		for x in range(0, w):
			var t0 := Vector2i(x, y)
			if code(x, y) != MapGen.IWALL or hung.has(t0) or _cubbies.has(t0) or _by_window.has(t0):
				continue
			for inside in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)]:
				var t: Vector2i = t0 + inside
				if zone(t.x, t.y) == "":
					continue
				var along := Vector2i(inside.y, inside.x)
				if not (wallish(x + along.x, y + along.y) and wallish(x - along.x, y - along.y)):
					continue
				# beside a door or window: a narrow frame, set away from the opening
				var away := 0.0
				for sgn in [-1, 1]:
					if code(x + along.x * sgn, y + along.y * sgn) in [MapGen.IWINDOW, MapGen.IDOOR, MapGen.LOCKED]:
						away -= sgn * 0.14 * (1.0 if (along.x > 0 or along.y > 0) else -1.0)
				if code(t.x, t.y) in [MapGen.SHELF, MapGen.BOOKSHELF, MapGen.BOARD, MapGen.FIREPLACE, MapGen.STAIRS_UP, MapGen.STAIRS_DOWN] 						or furn.get(t, "") in ["fridge", "wardrobe", "pantry", "storage", "bookshelf", "shelf", "floor_lamp"]:
					continue
				# (over a tall plant the art hangs a little higher)
				var high := 0.2 if code(t.x, t.y) == MapGen.PLANT or furn.get(t, "") == "plant" else 0.0
				if away != 0.0:
					var lift0 := Elev.surface(map, t) if Elev.has(map) else 0.0
					_hang_frame(x, y, inside, 2.0 + lift0, away, 0.3, 0.4)
					_hang_frame(x, y, inside, 1.5 + lift0, away, 0.34, 0.44)
					hung[t0] = true
					break
				# the floor under it may be a platform: the art goes up with it
				var lift := (Elev.surface(map, t) if Elev.has(map) else 0.0) + high
				var next := t0 + along
				var pair_free: bool = code(next.x, next.y) == MapGen.IWALL and not hung.has(next) and not _by_window.has(next) 					and wallish(next.x + along.x, next.y + along.y) and not code(next.x + along.x, next.y + along.y) in [MapGen.IWINDOW, MapGen.IDOOR, MapGen.LOCKED] 					and not furn.get(next + inside, "") in ["fridge", "wardrobe", "pantry", "storage", "bookshelf", "shelf", "floor_lamp", "plant"] 					and not code(next.x + inside.x, next.y + inside.y) in [MapGen.SHELF, MapGen.BOOKSHELF]
				var roll := r.randf()
				# (a side wall's "along" runs south, so a two-tile piece's middle is half a tile that way)
				var half := 0.5 if (along.x > 0 or along.y > 0) else -0.5
				if pair_free and roll < 0.3 and high == 0.0:
					var wide := r.randf() < 0.6
					_hang_frame(x, y, inside, 1.72 + lift, half, 1.35 if wide else 0.95, 0.95 if wide else 1.2)
					hung[next] = true
				elif roll < 0.75:
					# a stacked pair: a small landscape over a portrait
					_hang_frame(x, y, inside, 2.02 + lift, r.randf_range(-0.12, 0.12), 0.48, 0.36)
					_hang_frame(x, y, inside, 1.48 + lift, r.randf_range(-0.12, 0.12), 0.42, 0.56)
				elif roll < 0.9:
					_hang_frame(x, y, inside, r.randf_range(1.6, 1.8) + lift, r.randf_range(-0.1, 0.1), 0.56, 0.74)
				else:
					_hang_frame(x, y, inside, 1.7 + lift, 0.0, 0.6, 0.6)
				hung[t0] = true
				break


func _into_room_side(x: int, y: int, horiz: bool) -> Vector2i:
	var inside := Vector2i.DOWN if horiz else Vector2i.RIGHT
	return -inside if zone(x + inside.x, y + inside.y) == "" else inside
