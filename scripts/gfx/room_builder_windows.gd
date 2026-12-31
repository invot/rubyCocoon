extends "res://scripts/gfx/room_builder_decor.gd"
## Part of room_builder.gd: the openings in walls and the window boxes.



# ---------------------------------------------------------------- openings in walls
## A hole through wall tile (x, y) from height y0 to y1, `half` wide either side of the tile's middle, lined `depth`
## deep from the room-side face (past the wall's back, where nothing else is): the wall either side of the hole on
## both faces, and the reveal (both sides and the head; the bottom and back too if `closed`) in `lining`.
## A splayed reveal widens at the back so the view is visible from an angle.
func _recess(x: int, y: int, inside: Vector2i, y0: float, y1: float, half: float, depth: float, closed: bool,
		lining: Material = null, span := 1, splay := 0.0) -> void:
	var m := _row(y)
	var z := zone(x + inside.x, y + inside.y)
	if z == "":
		z = default_zone
	var mat: Material = lining if lining != null else wall_mat(z)
	# (a lining of its own gets its own surface: the mesher keeps one material per key)
	var key := "recess" if lining == null else "recess_%d" % lining.get_instance_id()
	var along := Vector3(absf(float(inside.y)), 0, absf(float(inside.x)))
	var inward := Vector3(inside.x, 0, inside.y)
	# (a hole `span` tiles wide is centred on the run of tiles from (x, y) on)
	var c := Vector3(x + 0.5, 0, y + 0.5) + along * (span - 1) * 0.5
	var up := Vector3.UP
	var rear_half := half + splay
	for f in [[c + inward * T / 2.0, inward], [c - inward * T / 2.0, -inward]]:
		var o: Vector3 = f[0]
		var edge := half if f[1] == inward else rear_half
		for s in [-1.0, 1.0]:
			var a: Vector3 = o + along * s * span * 0.5
			var b: Vector3 = o + along * s * edge
			_face(m, z, [a + up * y0, b + up * y0, b + up * y1, a + up * y1], f[1], along)
	var face := c + inward * T / 2.0
	var back := face - inward * depth
	for s in [-1.0, 1.0]:
		var p: Vector3 = face + along * s * half
		var q: Vector3 = back + along * s * rear_half
		var normal: Vector3 = (-along * s - inward * (splay / depth)).normalized()
		m.quad(key, mat, [p + up * y0, q + up * y0, q + up * y1, p + up * y1], normal, inward, Vector3.DOWN, 0.86)
	m.quad(key, mat, [face - along * half + up * y1, face + along * half + up * y1, back + along * rear_half + up * y1,
		back - along * rear_half + up * y1], Vector3.DOWN, along, inward, 0.8)
	if closed:
		m.quad(key, mat, [face - along * half + up * y0, face + along * half + up * y0, back + along * rear_half + up * y0,
			back - along * rear_half + up * y0], Vector3.UP, along, inward, 0.95)
		m.quad(key, mat, [back - along * rear_half + up * y0, back + along * rear_half + up * y0, back + along * rear_half + up * y1,
			back - along * rear_half + up * y1], inward, along, Vector3.DOWN, 0.82)


## A painted casing round a hole in wall tile (x, y): two jambs and a head on the room face, `half` from the middle
## (and a foot under it if `with_foot`).
func _casing(x: int, y: int, inside: Vector2i, y0: float, y1: float, half: float, with_foot: bool) -> void:
	var m := _row(y)
	var mat := _trim_mat()
	var along := Vector3(absf(float(inside.y)), 0, absf(float(inside.x)))
	var inward := Vector3(inside.x, 0, inside.y)
	var face := Vector3(x + 0.5, 0, y + 0.5) + inward * (T / 2.0 + 0.014)
	var horiz := inside.y != 0
	var foot := CASING if with_foot else 0.0
	for s in [-1.0, 1.0]:
		m.box("casing", mat, face + along * s * (half + CASING / 2.0) + Vector3.UP * ((y0 - foot) + y1) / 2.0,
			_axes(along, CASING, y1 - y0 + foot, 0.03, horiz))
	m.box("casing", mat, face + Vector3.UP * (y1 + CASING / 2.0), _axes(along, half * 2.0 + CASING * 2.0, CASING, 0.03, horiz))
	if with_foot:
		m.box("casing", mat, face + Vector3.UP * (y0 - CASING / 2.0), _axes(along, half * 2.0 + CASING * 2.0, CASING, 0.03, horiz))


## Painted trim: the scheme's in a home, else a light version of the room's trim.
func _trim_mat() -> Material:
	return surface("window_frame", _sch("trim") if home else trim.lightened(0.55))


## The size of window this room has (see BOX_SIZES).
func _window_size() -> String:
	return "tall" if map.get("room", {}).get("full_height_windows", false) and not scaraba_textiles else "window"


## Plans the window boxes, back walls first (side walls' boxes stop where they meet them), marking the windows they
## serve in _boxed. Returns [{start, n, out, deep, base}], one per box.
func _plan_boxes() -> Array:
	var boxes := []
	if float(map.get("room", {}).get("wall_height", H)) < H:
		return boxes
	var size: Dictionary = BOX_SIZES[_window_size()]
	var balconies: Dictionary = map.get("balcony_doors", {})
	var claimed := {}
	for out: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0)]:
		var along := Vector2i(absi(out.y), absi(out.x))
		for y in h - 1:
			for x in w:
				var t := Vector2i(x, y)
				if _boxed.has(t) or not _box_window(t, out):
					continue
				# the deepest box (up to the size's own) that fits behind this window
				var deep := int(size["deep"])
				while deep >= int(size["min"]) and not _box_cells_free(t, out, claimed, deep):
					deep -= 1
				if deep < int(size["min"]):
					continue
				# from this window (the first on its wall line) back up to `past` tiles, and on past the last window
				var past := int(size["past"])
				var start := t
				for i in past:
					var q := start - along
					if not _box_line_ok(q, out, claimed, deep):
						break
					start = q
				var finish := t
				var last := t
				var windows := [t]
				var q2 := t + along
				while (q2 - last).length() <= past and _box_line_ok(q2, out, claimed, deep):
					finish = q2
					if _box_window(q2, out):
						last = q2
						windows.append(q2)
					q2 += along
				var n := int((finish - start).length()) + 1
				for i in n:
					var p: Vector2i = start + along * i
					if _outside(p):
						claimed[p] = true
					for k in range(1, deep + 1):
						claimed[p + out * k] = true
				# (a balcony doorway's garden lies half a storey below its sill, under its little balcony)
				var sill := Elev.surface(map, t)
				var drop := BALCONY_DROP if windows.any(func(wt): return balconies.has(wt)) else 0.0
				var box := {"start": start, "n": n, "out": out, "deep": deep, "base": sill - drop, "sill": sill}
				for wt in windows:
					_boxed[wt] = true
					_box_of[wt] = box
				boxes.append(box)
	return _merge_boxes(boxes)


## Boxes on the same wall line that meet end to end become one box (the user's 2026-11-15 direction: a run of the
## hotel's doorways two tiles apart planned a little box behind each, their ends showing between them). The merged box
## takes the shallower depth and the lower floor.
func _merge_boxes(boxes: Array) -> Array:
	var merged := true
	while merged:
		merged = false
		for i in boxes.size():
			for j in boxes.size():
				if i == j:
					continue
				var a: Dictionary = boxes[i]
				var b: Dictionary = boxes[j]
				var out: Vector2i = a["out"]
				if b["out"] != out:
					continue
				var along := Vector2i(absi(out.y), absi(out.x))
				var a_end: Vector2i = a["start"] + along * int(a["n"])
				if b["start"] != a_end:
					continue
				a["n"] = int(a["n"]) + int(b["n"])
				a["deep"] = mini(int(a["deep"]), int(b["deep"]))
				a["base"] = minf(float(a["base"]), float(b["base"]))
				a["sill"] = maxf(float(a.get("sill", a["base"])), float(b.get("sill", b["base"])))
				for t in _box_of.keys():
					if _box_of[t] == b:
						_box_of[t] = a
				boxes.remove_at(j)
				merged = true
				break
			if merged:
				break
	return boxes


## Builds the planned window boxes.
func _window_boxes() -> void:
	var office: Vector2i = map["room"].get("office_window", Vector2i(-1, -1))
	for box in _plan_boxes():
		var indoor: bool = _box_of.get(office) == box
		_window_box(box["start"], box["n"], box["out"], box["base"], box["deep"], box["sill"], indoor)
		if indoor:
			ConcertHall.office_box(self, office)
	if _box_props.is_empty():
		return
	var batch := Node3D.new()
	batch.name = "WindowBoxNature"
	parent.add_child(batch)
	for mesh: Mesh in _box_props:
		var xfs: Array = _box_props[mesh]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.add_child(mmi)


## Outside the room (off the map or void).
func _outside(p: Vector2i) -> bool:
	return p.x < 0 or p.y < 0 or p.x >= w or p.y >= h or code(p.x, p.y) == MapGen.IVOID


## A window (or a balcony's open doorway, which looks into a box too) with the room on its inside and the outside on
## side `out`.
func _box_window(p: Vector2i, out: Vector2i) -> bool:
	return code(p.x, p.y) == MapGen.IWINDOW and zone(p.x + out.x, p.y + out.y) == "" \
		and zone(p.x - out.x, p.y - out.y) != "" and _outside(p + out)


## The `deep` tiles outside wall tile `p` are all outside the room and in no other box.
func _box_cells_free(p: Vector2i, out: Vector2i, claimed: Dictionary, deep := BOX_DEEP) -> bool:
	for k in range(1, deep + 1):
		var q := p + out * k
		if claimed.has(q) or not _outside(q):
			return false
	return true


## A box may carry on along its wall line over `p`: plain wall, a window facing the same way, or the outside, never a
## door or a diagonal, with free outside tiles beyond it.
func _box_line_ok(p: Vector2i, out: Vector2i, claimed: Dictionary, deep := BOX_DEEP) -> bool:
	if claimed.has(p):
		return false
	if not (_outside(p) or code(p.x, p.y) == MapGen.IWALL or _box_window(p, out)):
		return false
	return _box_cells_free(p, out, claimed, deep)


## One window box `box_deep` tiles deep behind wall tiles `start` .. `start + along * (n - 1)`, its floor at height
## `base`. Below `sill` (where a balcony doorway's garden lies lower than the room) its front is the building's
## plastered wall all along, so nothing under the room shows.
func _window_box(start: Vector2i, n: int, out: Vector2i, base: float, box_deep := BOX_DEEP, sill := NAN, indoor := false) -> void:
	var biome: Dictionary = map.get("biome", {})
	var along := Vector3(absi(out.y), 0, absi(out.x))
	var o3 := Vector3(out.x, 0, out.y)
	var up := Vector3.UP
	var tall := float(map.get("room", {}).get("wall_height", H)) - base
	var len_u := float(n)
	var deep := float(box_deep)
	var origin := Vector3(start.x + 0.5, base, start.y + 0.5) + o3 * (T / 2.0) - along * 0.5
	var at := func(u: float, v: float, hh: float) -> Vector3: return origin + along * u + o3 * v + up * hh
	var grass := SurfaceTool.new()
	var view := SurfaceTool.new()
	var black := SurfaceTool.new()
	for st: SurfaceTool in [grass, view, black]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color.WHITE
	var flat := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
	# The garden or street floor, one repeat of its texture per two tiles.
	_st_quad(grass, [at.call(0.0, 0.0, 0.0), at.call(len_u, 0.0, 0.0), at.call(len_u, deep, 0.0), at.call(0.0, deep, 0.0)],
		[Vector2(0, 0), Vector2(len_u / 2.0, 0), Vector2(len_u / 2.0, deep / 2.0), Vector2(0, deep / 2.0)], up, white)
	# the landscape round the inside: up one end, along the back and down the other, continuous round the corners;
	# black on the outside of each
	var s0 := float(start.x + start.y) - deep
	var v_top := 0.06 if scaraba_textiles else 1.0 - VIEW_SHOWN
	var v_foot := 0.74 if scaraba_textiles else 1.0
	var sides := [[0.0, 0.0, 0.0, deep, along], [0.0, deep, len_u, deep, -o3], [len_u, deep, len_u, 0.0, -along]]
	var run := 0.0
	for seg in sides:
		var p0: Vector3 = at.call(seg[0], seg[1], 0.0)
		var p1: Vector3 = at.call(seg[2], seg[3], 0.0)
		var span := p0.distance_to(p1)
		var u0 := (s0 + run) / VIEW_SPAN
		var u1 := (s0 + run + span) / VIEW_SPAN
		var quad := [p0, p1, p1 + up * tall, p0 + up * tall]
		_st_quad(view, quad, [Vector2(u0, v_foot), Vector2(u1, v_foot), Vector2(u1, v_top), Vector2(u0, v_top)], seg[4], white)
		_st_quad(black, quad, flat, -(seg[4] as Vector3), white)
		run += span
	# a black lid, and black across the box's front everywhere but its windows (behind the walls' own faces, and
	# closing the gaps at the room's corners and wherever it runs on past the room)
	_st_quad(black, [at.call(0.0, 0.0, tall), at.call(len_u, 0.0, tall), at.call(len_u, deep, tall), at.call(0.0, deep, tall)], flat, up, white)
	var low := 0.0 if is_nan(sill) else maxf(0.0, sill - base)
	var facade := SurfaceTool.new()
	facade.begin(Mesh.PRIMITIVE_TRIANGLES)
	if low > 0.0:
		_st_quad(facade, [at.call(0.0, 0.0, 0.0), at.call(len_u, 0.0, 0.0), at.call(len_u, 0.0, low), at.call(0.0, 0.0, low)],
			[Vector2(0, 0), Vector2(len_u, 0), Vector2(len_u, low), Vector2(0, low)], -o3, white)
	for i in n:
		if not _boxed.has(start + Vector2i(int(along.x), int(along.z)) * i):
			_st_quad(black, [at.call(float(i), 0.0, low), at.call(float(i + 1), 0.0, low), at.call(float(i + 1), 0.0, tall),
				at.call(float(i), 0.0, tall)], flat, -o3, white)
	var finishes := [floor_mat("office"), wall_mat("office")] if indoor else _garden_finishes(biome)
	var bm := surface("wall_plaster", BOX_BLACK).duplicate() as StandardMaterial3D
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if scaraba_textiles:
		bm.albedo_texture = null
	var mesh := ArrayMesh.new()
	var parts := [[grass, finishes[0]], [view, finishes[1]], [black, bm]]
	if low > 0.0:
		parts.append([facade, wall_mat(default_zone)])
	for pair in parts:
		(pair[0] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, pair[1])
	var mi := MeshInstance3D.new()
	mi.name = "WindowBox"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if not indoor:
		_box_nature(start, n, out, at, biome, box_deep)


func _garden_finishes(biome: Dictionary) -> Array:
	var bid := String(biome.get("id", "coast"))
	var gm := StandardMaterial3D.new()
	gm.albedo_texture = preload("res://assets/textures/surfaces/ground_sand.png") if scaraba_textiles else load("res://assets/textures/surfaces/ground_grass.png")
	# the region's own grass (the texture is grey), a little parched in dry regions
	var turf := Color(str(biome.get("ground", "#7cc05a")))
	if scaraba_textiles:
		gm.albedo_color = Color(str(biome.get("sand", "#ecd8a0")))
	else:
		gm.albedo_color = Color("#8cb85a").lerp(turf, 0.35) if bid in BOX_DRY else turf.lightened(0.08)
	gm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	gm.roughness = 1.0
	var vm := StandardMaterial3D.new()
	var tex_path := VIEWS + ("scaraba" if scaraba_textiles else bid) + ".png"
	vm.albedo_texture = load(tex_path if ResourceLoader.exists(tex_path) else VIEWS + "coast.png")
	vm.albedo_color = Color("#e6ece6")
	vm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	vm.texture_repeat = true
	vm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return [gm, vm]


## The region's nature in a window box, the same every visit: small trees at the back, its shrubs, tufts and the odd
## rock nearer, and sometimes a stretch of its fence across the middle.
func _box_nature(start: Vector2i, n: int, out: Vector2i, at: Callable, biome: Dictionary, box_deep := BOX_DEEP) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s:%d:%d:%d:%d" % [map.get("room_key", ""), start.x, start.y, out.x, out.y])
	var trees := []
	for tw in biome.get("trees", [["tree_oak", 1]]):
		if String(tw[0]) != "stump":
			for k in int(tw[1]):
				trees.append(String(tw[0]))
	if trees.is_empty():
		trees = ["tree_oak"]
	var shrubs: Array = biome.get("shrubs", []).filter(func(s): return String(s).begins_with("bush") or String(s).begins_with("shrub"))
	if shrubs.is_empty():
		shrubs = ["bush_1", "bush_3"]
	var fenced := not scaraba_textiles and n >= 3 and box_deep >= 2 and r.randf() < 0.4
	# across the middle of the second row, a little nearer in a shallow box
	var fence_v := 1.9 if box_deep >= 3 else 1.4
	var f0 := r.randi_range(0, maxi(0, n - 3))
	var f1 := r.randi_range(mini(f0 + 2, n - 1), n - 1)
	if fenced:
		var style := "iron_fence" if String(biome.get("id", "")) in ["moor", "quarter"] else "fence"
		var FenceModels = load("res://scripts/gfx/fence_models.gd")
		var horiz := out.y != 0
		for i in range(f0, f1 + 1):
			var mask := 0
			if i > f0:
				mask |= 1 if horiz else 4
			if i < f1:
				mask |= 2 if horiz else 8
			_box_prop(FenceModels.tile(style, mask), Transform3D(Basis(), at.call(float(i) + 0.5, fence_v, 0.0)))
	for i in n:
		for j in box_deep:
			if fenced and i >= f0 and i <= f1 and j == 1:
				continue
			var roll := r.randf()
			var name := ""
			var size := 0.0
			if j == box_deep - 1 and roll < 0.5:
				name = trees[r.randi_range(0, trees.size() - 1)]
				size = r.randf_range(0.55, 0.9) if scaraba_textiles else r.randf_range(1.4, 2.3)
			elif roll < 0.5:
				name = shrubs[r.randi_range(0, shrubs.size() - 1)]
				size = r.randf_range(0.35, 0.75)
			elif roll < 0.75:
				name = BOX_TUFTS[r.randi_range(0, 2)]
				size = r.randf_range(0.2, 0.35)
			elif roll < 0.83:
				name = BOX_ROCKS[r.randi_range(0, 2)]
				size = r.randf_range(0.15, 0.3)
			else:
				continue
			var s := VA.fit_scale(name, size)
			var yaw := r.randf() * TAU
			var u := float(i) + 0.5 + r.randf_range(-0.3, 0.3)
			var v := float(j) + 0.5 + r.randf_range(-0.25, 0.25)
			# its whole footprint stays inside the box, clear of the room's wall (a wide shrub fitted by its height
			# would poke through it into the room) and of the landscape round it: smaller where it can't fit
			var bb := VA.aabb(name)
			var reach := Vector2(bb.size.x, bb.size.z).length() / 2.0 + Vector2(bb.get_center().x, bb.get_center().z).length()
			var room_for := minf(float(box_deep), float(n)) / 2.0 - BOX_CLEAR
			if reach * s > room_for:
				s = room_for / reach
			var rr := reach * s + BOX_CLEAR
			u = clampf(u, rr, float(n) - rr)
			v = clampf(v, rr, float(box_deep) - rr)
			var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s)
			_box_prop(VA.mesh(name), Transform3D(basis, at.call(u, v, -bb.position.y * s)))


func _box_prop(mesh: Mesh, xf: Transform3D) -> void:
	if not _box_props.has(mesh):
		_box_props[mesh] = []
	_box_props[mesh].append(xf)


## All interior panes share the same soft, screen-wide reflection over the view behind them.
func _clear_pane(x: int, y: int, c: Vector3, inside: Vector2i, width: float, height: float) -> void:
	var pane := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(width, height)
	pane.mesh = quad
	if _pane_glass == null:
		_pane_glass = ShaderMaterial.new()
		_pane_glass.shader = preload("res://scripts/gfx/interior_glass.gdshader")
		_pane_glass.set_shader_parameter("glass_shimmer", preload("res://assets/textures/surfaces/glass_shimmer.png"))
	pane.material_override = _pane_glass
	pane.position = c
	pane.rotation.y = atan2(float(inside.x), float(inside.y))
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_attach(x, y, pane)


func _nature_window(x: int, y: int, inside: Vector2i) -> void:
	var step := Vector2i(absi(inside.y), absi(inside.x))
	var k := 0
	while _full_glass(Vector2i(x, y) - step * (k + 1)):
		k += 1
	if k % 2 == 1:
		return  # the second tile of a pair: built with the first
	var span := 2 if _full_glass(Vector2i(x, y) + step) else 1
	var inward := Vector3(inside.x, 0, inside.y)
	var along := Vector3(absf(float(inside.y)), 0, absf(float(inside.x)))
	var horiz := inside.y != 0
	var half := span * 0.5 - NATURE_PIER
	# the reveal is lined in the frame's wood, so no plaster shows round the glass: one solid wooden frame
	_recess(x, y, inside, 0.0, H, half, WIN_DEPTH, false, surface("window_frame", trim.lightened(0.22)), span)
	var mid := Vector3(x + 0.5, 0, y + 0.5) + along * (span - 1) * 0.5
	var c := mid + Vector3.UP * (H / 2.0) + inward * (T / 2.0 - WIN_DEPTH)
	_clear_pane(x, y, c, inside, half * 2.0, H)
	_daylight.append({"at": mid + inward * (T / 2.0) + Vector3.UP * (H - 0.5), "in": inward})
	var m := _row(y)
	var frame := surface("window_frame", trim.lightened(0.22))
	var f := NATURE_FRAME
	var fc := c + inward * 0.07
	# the frame round the glass: thick jambs, a head under the ceiling and a deep kick rail along the floor
	for side in [-1.0, 1.0]:
		m.box("window_frame", frame, fc + along * side * (half - f / 2.0), _axes(along, f, H, 0.14, horiz))
	m.box("window_frame", frame, fc + Vector3.UP * (H / 2.0 - f / 2.0), _axes(along, half * 2.0, f, 0.14, horiz))
	m.box("window_frame", frame, fc + Vector3.UP * (-H / 2.0 + 0.11) + inward * 0.02, _axes(along, half * 2.0, 0.22, 0.18, horiz))
	# a broad casing on the room face, its jambs meeting the neighbour's over the pier between them
	var face := mid + inward * (T / 2.0 + 0.025)
	var cas := surface("window_frame", trim)
	for side in [-1.0, 1.0]:
		m.box("window_casing", cas, face + along * side * (half + NATURE_PIER / 2.0) + Vector3.UP * (H / 2.0),
			_axes(along, NATURE_PIER + 0.02, H, 0.05, horiz))


## Tile `p` holds a floor-to-ceiling window (the room's full-height glazing).
func _full_glass(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < w and p.y < h and code(p.x, p.y) == MapGen.IWINDOW \
		and map.get("room", {}).get("full_height_windows", false) and not map.get("balcony_doors", {}).has(p)


## A recessed window (the user's direction, 2026-11-15): the glass sits back in the wall at the end of a reveal, a
## deep sill runs out under it into the room, a painted casing frames it, and curtains (living rooms and bedrooms)
## hang from a rod above it, either side of it, never across the glass or the reveal.
func _recessed_window(x: int, y: int, inside: Vector2i) -> void:
	var office: Vector2i = map["room"].get("office_window", Vector2i(-1, -1))
	if Vector2i(x, y) == office or Vector2i(x - 1, y) == office:
		# Both tiles share one reveal and pane. The office has a lamp of its own, no daylight.
		if x == office.x:
			_recess(x, y, inside, SILL, WIN_TOP, 0.88, WIN_DEPTH, false, surface("frame", trim), 2)
			var centre := Vector3(x + 1.0, (SILL + WIN_TOP) / 2.0, y + 0.5 + T / 2.0 - WIN_DEPTH + 0.018)
			_clear_pane(x, y, centre, inside, 1.76, WIN_TOP - SILL)
			ConcertHall.office_trim(self, office)
		return
	if map.get("room", {}).get("full_height_windows", false) and not scaraba_textiles:
		_nature_window(x, y, inside)
		return
	var m := _row(y)
	var z := zone(x + inside.x, y + inside.y)
	var horiz := inside.y != 0
	var along := Vector3(absf(float(inside.y)), 0, absf(float(inside.x)))
	var inward := Vector3(inside.x, 0, inside.y)
	var base_y := Elev.surface(map, Vector2i(x, y))
	# Line the whole opening in the frame finish, as with full-height windows. Leaving the reveal in the wall
	# material exposes a strip of wallpaper inside the casing, especially when viewed from the side.
	var frame := _trim_mat()
	var top := SCARABA_WIN_TOP if scaraba_textiles else WIN_TOP
	var depth := T if scaraba_textiles else WIN_DEPTH
	var splay := SCARABA_REVEAL_SPLAY if scaraba_textiles else 0.0
	_recess(x, y, inside, SILL + base_y, top + base_y, WIN_HALF, depth, false, frame, 1, splay)
	var c := Vector3(x + 0.5, base_y, y + 0.5)
	var back := c + inward * (T / 2.0 - depth)
	# The sill runs the depth of the reveal, with a lip under the casing.
	var sill_d := depth + (SCARABA_SILL_LIP if scaraba_textiles else 0.1)
	var sill_w := WIN_HALF * 2.0 + (splay * 2.0 if scaraba_textiles else 0.16)
	m.box("window_frame", frame, back + inward * (sill_d / 2.0) + Vector3.UP * (SILL - 0.025),
		_axes(along, sill_w, 0.05, sill_d, horiz))
	_casing(x, y, inside, SILL + base_y, top + base_y, WIN_HALF, false)
	if scaraba_textiles:
		_curtains(x, y, inside)
		return
	var mid := (SILL + WIN_TOP) / 2.0
	var tall := WIN_TOP - SILL
	if not _boxed.has(Vector2i(x, y)):
		# Keep a painted view where a real outside box cannot fit; glazing still goes over it.
		m.box("window_pane", _glass(), back + Vector3.UP * mid, _axes(along, WIN_HALF * 2.0, tall, 0.02, horiz))
		var pane := back + inward * 0.012
		var hills := surface("window_hills", Color("#739c87"))
		m.tri("window_hills", hills, [pane - along * WIN_HALF + Vector3.UP * (SILL + 0.02), pane + along * WIN_HALF + Vector3.UP * (SILL + 0.02),
			pane - along * 0.1 + Vector3.UP * (SILL + 0.38)], inward, along, Vector3.UP)
	_clear_pane(x, y, back + inward * 0.018 + Vector3.UP * mid, inside, WIN_HALF * 2.0, tall)
	if not parlour:
		# (a parlour's curtains are drawn: no daylight)
		_daylight.append({"at": c + inward * (T / 2.0) + Vector3.UP * (WIN_TOP - 0.15), "in": inward})
	# the sash: a frame round the glass and its cross bars, just in front of it
	var sash := back + inward * 0.03
	for s in [-1.0, 1.0]:
		m.box("window_frame", frame, sash + along * s * (WIN_HALF - 0.03) + Vector3.UP * mid, _axes(along, 0.06, tall, 0.05, horiz))
		m.box("window_frame", frame, sash + Vector3.UP * (mid + s * (tall / 2.0 - 0.03)), _axes(along, WIN_HALF * 2.0, 0.06, 0.05, horiz))
	m.box("window_frame", frame, sash + Vector3.UP * mid, _axes(along, 0.035, tall, 0.04, horiz))
	m.box("window_frame", frame, sash + Vector3.UP * (mid + 0.1), _axes(along, WIN_HALF * 2.0, 0.035, 0.04, horiz))
	if home and rng.randf() < 0.6:
		# a little plant or a bud vase on the sill
		var yaw := atan2(float(inside.x), float(inside.y))
		_stand(["home/plant_succulent", "home/vase_bud", "home/plant_succulent"][rng.randi_range(0, 2)],
			c + inward * (T / 2.0 - 0.08) + along * rng.randf_range(-0.18, 0.18) + Vector3.UP * SILL, yaw)
	if z in ["living", "bedroom"] or parlour:
		_window_curtains(x, y, inside)


## Adjacent windows share one rod.
func _window_curtains(x: int, y: int, inside: Vector2i) -> void:
	var step := Vector2i(absi(inside.y), absi(inside.x))
	if code(x - step.x, y - step.y) != MapGen.IWINDOW:
		var n := 1
		while code(x + step.x * n, y + step.y * n) == MapGen.IWINDOW:
			n += 1
		_curtains(x, y, inside, n)


## Curtains for a run of `n` recessed windows from (x, y): a turned rod above their casings and a pleated panel
## either side of the run. Parlour curtains meet and Scaraba's drapes part slightly over each opening.
func _curtains(x: int, y: int, inside: Vector2i, n := 1) -> void:
	var step := Vector2i(absi(inside.y), absi(inside.x))
	_by_window[Vector2i(x, y) - step] = true
	_by_window[Vector2i(x, y) + step * n] = true
	var closed := parlour or scaraba_textiles
	var mi := MeshInstance3D.new()
	if scaraba_textiles:
		mi.name = "WindowDrapes_%d_%d" % [x, y]
		var rod_y := SCARABA_HANGING_Y + TAPESTRY_ROD_Y * _scaraba_hanging_scale(inside)
		mi.mesh = _curtain_mesh(0.41, rod_y - CURTAIN_ROD_OFFSET, SILL - 0.3, true, SCARABA_CURTAIN_GAP)
	else:
		mi.mesh = _curtain_mesh(WIN_HALF + CASING + (n - 1) * 0.5, WIN_TOP + 0.2, SILL - (0.3 if closed else 0.16), closed)
	var cloth := _sch("fabric") if home else Color(CLOTH[absi(hash(str(map.get("room_key", "")))) % CLOTH.size()])
	if scaraba_textiles:
		cloth = SCARABA_CLOTHS[posmod(pick_seed, SCARABA_CLOTHS.size())]
	if parlour:
		cloth = PARLOUR_CURTAIN
	mi.material_override = HomeDecor.atlas_material(scheme, {"fabric": "#" + cloth.to_html(false)})
	var wall_gap := SCARABA_SILL_LIP + 0.012 if scaraba_textiles else (0.14 if closed else 0.07)
	mi.position = Vector3(x + 0.5, Elev.surface(map, Vector2i(x, y)), y + 0.5) \
		+ Vector3(inside.x, 0, inside.y) * (T / 2.0 + wall_gap) \
		+ Vector3(step.x, 0, step.y) * (n - 1) * 0.5
	mi.rotation.y = atan2(float(inside.x), float(inside.y))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_attach(x, y, mi)
