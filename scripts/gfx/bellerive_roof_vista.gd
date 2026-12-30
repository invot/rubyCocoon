extends RefCounted
## The view from Bellerive's Sky Tower roof (interior_maps.gd "skytower_top", parent "tidewater"): the white bell tower
## carrying the deck, the French Quarter spread out below it, woods behind the town's roofs, and the sand clearing where
## the north country begins, ringed with banded mesas under a warm sky. Built from one fixed seed, so the view is always
## the same; its light vista townhouses are kept for later visits, and it builds a house at a time on a cooperative load
## so the loading screen keeps moving. Everything is scenery only: nothing casts shadows (the deck, railings and people
## still do).

const VBld = preload("res://scripts/gfx/voxel_buildings.gd")
const VT = preload("res://scripts/gfx/voxel_textures.gd")
const VA = preload("res://scripts/gfx/voxel_assets.gd")
const VP = preload("res://scripts/gfx/voxel_props.gd")
const Creole = preload("res://scripts/gfx/creole_builder.gd")
const Finish = preload("res://scripts/gfx/town_finish.gd")
const HouseBuilder = preload("res://scripts/gfx/house_builder.gd")
const BeastModel = preload("res://scripts/gfx/beast_model.gd")
const BeastRigScript = preload("res://scripts/gfx/beast_rig.gd")
const VoxelBeast = preload("res://scripts/gfx/voxel_beast.gd")
const RaceDB = preload("res://scripts/data/race_db.gd")
const WorldDB = preload("res://scripts/data/world_db.gd")
const WaterShader = preload("res://scripts/gfx/water.gdshader")
const SKY_SHADER = preload("res://scripts/gfx/skytower_sky.gdshader")

## The town's street level, far below the deck (which sits at y = 0).
const GROUND := -11.2
const SEA := -12.75
## The quay's edge: the promenade ends here and the harbour water begins.
const QUAY_Z := 24.0
## The gap in the north row of houses where the road leaves town.
const ROAD_X := 12.8
## Where the dirt road bends toward the middle of the clearing.
const ROAD_SAND_X := 15.5
## The sand clearing's wavy southern edge in the north.
const DESERT_EDGE := -58.0
## Warm sky haze that ties the far sand and mesas to the sky at the horizon.
const HAZE := Color("#efdcba")
const FOG_BEGIN := 22.0
const FOG_END := 220.0
const WHITE := Color("#f4f0e8")
const TRIM := Color("#f6f1e6")
const STONE := Color("#ddd2bc")
## The town mascot's statue is cast in the metal its tier gets in world_db.gd (`statue_metal`).
const STATUE_METAL := {"bronze": "#b8783e", "silver": "#c8ccd6", "gold": "#e0b040"}


## The sky the roof looks out under: sea-blue overhead, sand-warm at the horizon, soft cream clouds.
static func sky() -> Sky:
	var mat := ShaderMaterial.new()
	mat.shader = SKY_SHADER
	mat.set_shader_parameter("horizon", Color("#f4e2c0"))
	mat.set_shader_parameter("zenith", Color("#4a94de"))
	mat.set_shader_parameter("cloud_sun", Color("#fff7e6"))
	mat.set_shader_parameter("cloud_shade", Color("#c6d6e6"))
	var s := Sky.new()
	s.sky_material = mat
	s.radiance_size = Sky.RADIANCE_SIZE_64
	s.process_mode = Sky.PROCESS_MODE_QUALITY
	return s


## Long warm haze for the roof's environment: only the far town, woods and desert soften, not the deck or the people.
static func apply_haze(env: Environment) -> void:
	env.fog_light_color = HAZE
	env.fog_density = 1.0
	env.fog_depth_begin = FOG_BEGIN
	env.fog_depth_end = FOG_END
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.55
	env.fog_sun_scatter = 0.12


## Builds the whole vista under a new node and returns it (a coroutine: it hands the frame back between houses on a
## cooperative load, through `world._build_checkpoint()`).
static var _preloaded := {}
static func build(world: Node3D, w: int, h: int) -> Node3D:
	var _xs := ["tree_dome", "tree_big", "tree_oak", "shrub_1", "shrub_3", "shrub_4", "bush_1", "bush_2", "tree_cypress", "grass_leaf_1", "grass_leaf_2", "mountain_1", "mountain_4", "dead_tree"]
	for _n in _xs:
		ResourceLoader.load_threaded_request("res://assets/nature/" + _n + ".res")
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x8e11e7
	var root := Node3D.new()
	root.name = "BelleriveRoofVista"
	world.add_child(root)
	var c := Vector2(float(w) * 0.5, float(h) * 0.5)
	var plants := {}
	var avoid: Array = []
	var _pt := Time.get_ticks_usec()
	_add_ground(root)
	print("VPROF ground ", (Time.get_ticks_usec() - _pt) / 1000.0); _pt = Time.get_ticks_usec()
	_add_sea(root)
	print("VPROF sea ", (Time.get_ticks_usec() - _pt) / 1000.0); _pt = Time.get_ticks_usec()
	await _add_town(world, root, rng, plants, avoid)
	print("VPROF town ", (Time.get_ticks_usec() - _pt) / 1000.0); _pt = Time.get_ticks_usec()
	for _n in _xs:
		var _s0 := Time.get_ticks_usec()
		_preloaded[_n] = ResourceLoader.load_threaded_get("res://assets/nature/" + _n + ".res")
		print("VX threaded get ", _n, " ", (Time.get_ticks_usec() - _s0) / 1000.0, " ms")
	_add_grounds(root, rng, plants)
	print("VPROF grounds ", (Time.get_ticks_usec() - _pt) / 1000.0); _pt = Time.get_ticks_usec()
	_add_tower(root, c)
	print("VPROF tower ", (Time.get_ticks_usec() - _pt) / 1000.0); _pt = Time.get_ticks_usec()
	_add_quay(root, rng)
	print("VPROF quay ", (Time.get_ticks_usec() - _pt) / 1000.0); _pt = Time.get_ticks_usec()
	_add_woods(root, rng, plants, avoid)
	print("VPROF woods ", (Time.get_ticks_usec() - _pt) / 1000.0); _pt = Time.get_ticks_usec()
	_add_desert(root, rng, plants)
	print("VPROF desert ", (Time.get_ticks_usec() - _pt) / 1000.0); _pt = Time.get_ticks_usec()
	_add_mesas(root, rng)
	print("VPROF mesas ", (Time.get_ticks_usec() - _pt) / 1000.0); _pt = Time.get_ticks_usec()
	_flush_plants(root, plants)
	print("VPROF flush ", (Time.get_ticks_usec() - _pt) / 1000.0); _pt = Time.get_ticks_usec()
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	print("VPROF shadows ", (Time.get_ticks_usec() - _pt) / 1000.0)
	return root


# ================================================================ ground: grass, sand, streets and water
static func _ground_mat(tex: String, tint: Color, scale := 0.25) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = VT.texture(tex)
	m.albedo_color = tint
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 1.0
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3(scale, scale, scale)
	return m


static func _plane(root: Node3D, cx: float, y: float, cz: float, sx: float, sz: float, mat: Material, turn := 0.0) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = Vector2(sx, sz)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = mat
	mi.position = Vector3(cx, y, cz)
	mi.rotation.y = turn
	root.add_child(mi)
	return mi


## The southern edge of the sand clearing at x: a long lazy wave, pulled south where the road runs out of town.
static func _sand_edge(x: float) -> float:
	var z := DESERT_EDGE + 8.0 * sin(x * 0.052 + 0.5) + 4.2 * sin(x * 0.113 - 0.9) + 4.5 * sin(x * 0.024 + 2.0)
	return z - 10.0 * exp(-pow((x - ROAD_SAND_X) / 7.5, 2.0))


static func _road_x(z: float) -> float:
	if z > -42.0:
		return ROAD_X
	if z > -54.0:
		return lerpf(ROAD_X, ROAD_SAND_X, (-42.0 - z) / 12.0)
	return ROAD_SAND_X + (-54.0 - z) * 0.03


## A flat strip lying along points [Vector2(x, z)] at y, width[i] wide at each point, facing up.
static func _ribbon(root: Node3D, pts: Array, widths: Array, y: float, mat: Material) -> void:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		var wa: float = float(widths[i]) * 0.5
		var wb: float = float(widths[i + 1]) * 0.5
		var a0 := a - side * wa
		var a1 := a + side * wa
		var b0 := b - side * wb
		var b1 := b + side * wb
		for p in [a0, b1, a1, a0, b0, b1]:
			verts.append(Vector3(p.x, y, p.y))
			norms.append(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	root.add_child(mi)


static func _add_ground(root: Node3D) -> void:
	# land: the grass Bellerive stands on, out to the horizon
	_plane(root, 5.0, GROUND, -168.0, 900.0, 384.0, _ground_mat("paint_grass", Color("#78b858")))
	# a darker woodland floor under the belt of trees behind town
	_plane(root, 8.0, GROUND + 0.012, -38.0, 200.0, 34.0, _ground_mat("paint_grass", Color("#639f4a")))
	# the sand clearing in the north: one mesh from its wavy edge to the far haze
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var step := 4.0
	var x := -360.0
	while x < 364.0:
		var x1 := x + step
		var z0 := _sand_edge(x)
		var z1 := _sand_edge(x1)
		var far := -470.0
		for p in [Vector2(x, z0), Vector2(x1, far), Vector2(x1, z1), Vector2(x, z0), Vector2(x, far), Vector2(x1, far)]:
			verts.append(Vector3(p.x, GROUND + 0.03, p.y))
			norms.append(Vector3.UP)
		x = x1
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	var sand := ArrayMesh.new()
	sand.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var sand_mi := MeshInstance3D.new()
	sand_mi.mesh = sand
	sand_mi.material_override = _ground_mat("paint_sand", Color("#e8cf98"))
	root.add_child(sand_mi)
	# warm flagstone square in the middle of town, the cobbled street along its north side, the riverfront walk
	_plane(root, 5.5, GROUND + 0.04, 7.5, 43.0, 24.6, _ground_mat("paint_plaza", Color("#d6c2a4")))
	_plane(root, 6.0, GROUND + 0.05, -6.4, 70.0, 3.2, _ground_mat("paint_paving", Color("#9a948c")))
	_plane(root, 5.5, GROUND + 0.05, 21.9, 880.0, 4.2, _ground_mat("paint_paving", Color("#c2b6a4")))
	# the road out of town: cobbles through the gap in the houses, then a packed-sand track to the clearing
	var cobble := _ground_mat("paint_paving", Color("#9a948c"))
	_ribbon(root, [Vector2(ROAD_X, -8.0), Vector2(ROAD_X, -18.0)], [3.0, 3.0], GROUND + 0.05, cobble)
	var track := _ground_mat("paint_path", Color("#d9b986"))
	var pts := []
	var widths := []
	for i in 34:
		var z := -18.0 - float(i) * 7.5
		pts.append(Vector2(_road_x(z), z))
		widths.append(lerpf(2.9, 1.7, clampf(float(i) / 12.0, 0.0, 1.0)))
	_ribbon(root, pts, widths, GROUND + 0.045, track)


static func _add_sea(root: Node3D) -> void:
	# the harbour south of the quay: animated water over a deep blue bed
	var water := ShaderMaterial.new()
	water.shader = WaterShader
	water.set_shader_parameter("frames", VT.frames("water"))
	water.set_shader_parameter("frame_count", float(VT.WATER_FRAMES))
	water.set_shader_parameter("fps", 6.0)
	water.set_shader_parameter("tint", Color("#3a8ad0"))
	water.set_shader_parameter("opacity", 0.92)
	water.set_shader_parameter("absorption_strength", 1.1)
	water.set_shader_parameter("tex_scale", 0.22)
	water.set_shader_parameter("wave_height", 0.03)
	_plane(root, 5.0, SEA, QUAY_Z + 250.0, 940.0, 500.0, water)
	_plane(root, 5.0, SEA - 0.9, QUAY_Z + 250.0, 940.0, 500.0, _ground_mat("paint_sand", Color("#2f6f9c"), 0.2))


# ================================================================ the town below the deck
## Houses built before, kept as plain parts [mesh, material override, local transform]: a later entry stamps out fresh
## mesh nodes from them (well under a millisecond for the whole town) instead of building each house again. Only
## resources are held, so nothing is left over at exit.
static var _templates := {}


## Every mesh under a freshly built house as [mesh, material override, transform from the house's own origin]. The
## house node itself is not kept: its meshes live on as resources in the list.
static func _flatten(house: Node3D) -> Array:
	var parts := []
	for c in house.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var at: Node = mi
		while at != null and at != house:
			if at is Node3D:
				xf = (at as Node3D).transform * xf
			at = at.get_parent()
		parts.append([mi.mesh, mi.material_override, xf])
	return parts


## Stamps a flat house at (cx, cz) on the ground, turned by `rot`.
static func _stamp(root: Node3D, parts: Array, cx: float, cz: float, rot: float) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(cx, GROUND, cz)
	holder.rotation.y = rot
	for part in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.material_override = part[1]
		mi.transform = part[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
	root.add_child(holder)


## One townhouse of the French Quarter's north row, standing on the ground at (cx, cz), front facing local +z.
static func _house(root: Node3D, shop: String, cx: float, cz: float, bw: float, bd: float, rot: float,
		rng: RandomNumberGenerator) -> void:
	var side := 1 if rng.randf() < 0.5 else -1
	var dx := clampi(int(round(bw * 0.5)) + side, 1, maxi(1, int(bw) - 2))
	var seed_ := rng.randi()
	var key := "%s|%.2f|%.2f|%d|%d" % [shop, bw, bd, dx, seed_]
	if not _templates.has(key):
		# (the same seed the town's own Creole.build gives the house, so it wears the same colours and roof)
		var sub := RandomNumberGenerator.new()
		sub.seed = ("creole:%s:%d:%d" % [shop, seed_, 0]).hash()
		var row := Node3D.new()
		var house := Node3D.new()
		house.position.z = -Creole.GALLERY_SETBACK / 2.0
		row.add_child(house)
		_townhouse(house, shop, bw, bd - Creole.GALLERY_SETBACK, float(dx) + 0.5 - bw / 2.0, sub)
		_templates[key] = _flatten(row)
		row.free()
	_stamp(root, _templates[key], cx, cz, rot)


## A larger townhouse of the row behind the street front, or far out past the square's corners.
static func _backdrop(root: Node3D, cx: float, cz: float, rot: float, rng: RandomNumberGenerator, avoid: Array) -> void:
	var seed_ := rng.randi()
	var key := "backdrop|%d" % seed_
	if not _templates.has(key):
		var sub := RandomNumberGenerator.new()
		sub.seed = seed_
		var bw := float(sub.randi_range(5, 7))
		sub.randi()
		var built := Node3D.new()
		_townhouse(built, "house", bw, 4.0, float(int(bw) / 2) + 0.5 - bw / 2.0, sub, true)
		_templates[key] = {"parts": _flatten(built), "radius": maxf(bw, 4.0) * 0.5 + Creole.GALLERY}
		built.free()
	var t: Dictionary = _templates[key]
	_stamp(root, t["parts"], cx, cz, rot)
	avoid.append(Vector3(cx, cz, float(t["radius"]) + 1.6))


# ================================================================ vista townhouses
## The French Quarter's townhouses as the roof sees them: the pastel or brick walls, tall shuttered windows, shop
## windows and striped awnings, iron galleries with flower boxes and hanging baskets, white cornices and slate, gable
## or parapet roofs of the town's own Creole houses (creole_builder.gd), drawn with flat painted detail instead of the
## close-up finery the roof, eleven metres up, cannot show (lace rings, louvre slats, street clutter). One mesh to a
## house, about 3-6 ms instead of 65-135 ms (the first house of a fresh load pays about 10-35 ms more for the shared
## textures and sign boards). The random turns at the top are Creole._townhouse's own, in the same order, so every
## house keeps its brick or stucco, paint, shutters, floors, gallery and roof.
static func _townhouse(node: Node3D, shop: String, w: float, d: float, door_lx: float, rng: RandomNumberGenerator,
		outskirt := false) -> float:
	var commercial: bool = shop in VBld.COMMERCIAL or shop == "electronics"
	rng.randi()
	var k := VBld.Kit.new()
	var brick := not commercial and rng.randf() < 0.3
	var paint := Color(Creole.STUCCO[rng.randi_range(0, Creole.STUCCO.size() - 1)])
	if shop == "electronics":
		paint = Color("#e4eef4")
	var wall_col := Color(Creole.BRICK) if brick else paint
	var wall_kind := "brick" if brick else "plaster"
	var shutter := Color(Creole.SHUTTERS[rng.randi_range(0, Creole.SHUTTERS.size() - 1)])
	var brand := Color(VBld.SHOP_ROOF.get(shop, "#c84040"))
	if commercial:
		shutter = brand.darkened(0.35)
	var floors := 3 if not commercial and w >= 4 and rng.randf() < 0.4 else 2
	var kind := "gallery" if commercial or rng.randf() < 0.55 else "balcony"
	var roof: String = ["hip", "parapet", "gable"][rng.randi_range(0, 2)]
	if commercial:
		roof = "parapet" if rng.randf() < 0.6 else "hip"
	# surfaces: the body wears the town's painted stucco (or brick) finish, with two lighter shades for parapets and
	# their panels; trims, roofs and timber take the kit's shared town finishes (Creole._finish)
	k.material_overrides["wall"] = Finish.wall(wall_kind, wall_col)
	k.material_overrides["wall_hi"] = Finish.wall(wall_kind, wall_col.lightened(0.08))
	k.material_overrides["wall_lo"] = Finish.wall(wall_kind, wall_col.lightened(0.2))
	Creole._finish(k)
	var trim := Creole.TRIM
	var zf := d / 2.0 - HouseBuilder.INSET
	var x0 := -w / 2.0 + HouseBuilder.INSET + HouseBuilder.THICK
	var x1 := w / 2.0 - HouseBuilder.INSET - HouseBuilder.THICK
	var top := Creole.PLINTH + Creole.S * floors + 0.12 * (floors - 1)
	# the walls: one body from the stone plinth to the cornice, and the step up to the door
	k.box("wall", Vector3(0, (Creole.PLINTH + top) / 2.0, 0), Vector3(w - 0.2, top - Creole.PLINTH, d - 0.2))
	k.box("stone", Vector3(0, Creole.PLINTH / 2.0, 0), Vector3(w - 0.08, Creole.PLINTH, d - 0.08), Creole.BASE)
	k.box("stone", Vector3(door_lx, 0.07, zf + 0.2), Vector3(1.3, 0.14, 0.32), Creole.BASE.lightened(0.08))
	if brick:
		_corner_stones(k, w, zf, Creole.PLINTH, top, Color("#e8dcc8"))
	elif rng.randf() < 0.45:
		_corner_stones(k, w, zf, Creole.PLINTH, top, trim)
	var decks := []
	var door_w := 1.5
	for f in floors:
		var y := Creole.PLINTH + float(f) * (Creole.S + 0.12)
		if f == 0:
			_door_way(k, door_lx, door_w, y, zf, shutter)
			if commercial:
				_shop_window(k, shop, x0, door_lx - 0.56, y, zf, brand, rng)
				_shop_window(k, shop, door_lx + 0.56, x1, y, zf, brand, rng)
			else:
				_bays(k, x0, door_lx - door_w / 2.0, y, zf, shutter, rng, true)
				_bays(k, door_lx + door_w / 2.0, x1, y, zf, shutter, rng, true)
		else:
			_bays(k, x0, x1, y, zf, shutter, rng, false)
			decks.append(y)
		if f < floors - 1:
			# the white string course between storeys
			k.box("plaster", Vector3(0, y + Creole.S + 0.06, 0), Vector3(w - 0.1, 0.12, d - 0.1), trim)
	# the gallery (or iron balcony) on every upper floor: deck, railings, flowers, a hanging basket in every other bay
	var front := zf + Creole.GALLERY - 0.05
	var posts: Array = Creole._post_spots(w, door_lx)
	for i in decks.size():
		var dy: float = decks[i]
		Creole._deck(k, w, zf, dy - 0.12, kind == "gallery")
		_iron_rail(k, Vector3(-w / 2.0 + 0.03, dy, front), Vector3(w / 2.0 - 0.03, dy, front), 0.92)
		for sx in [-1.0, 1.0]:
			_iron_rail(k, Vector3(sx * (w / 2.0 - 0.03), dy, zf + 0.05), Vector3(sx * (w / 2.0 - 0.03), dy, front), 0.92)
		if kind == "balcony":
			for px: float in posts:
				if absf(px - door_lx) > 0.75:
					VBld._beam(k, "color", Vector3(px, dy - 0.7, zf + 0.04), Vector3(px, dy - 0.16, zf + Creole.GALLERY - 0.14), 0.05, Creole.IRON)
		var spots := maxi(1, int(w / 1.6))
		for j in spots:
			if (j + i) % 2 == 0 or spots == 1:
				_flower_box(k, Vector3(-w / 2.0 + w * (float(j) + 0.5) / float(spots), dy + 0.86, front + 0.07), 0.62, shutter.lightened(0.15), rng)
		for j in posts.size() - 1:
			var a: float = posts[j]
			var b2: float = posts[j + 1]
			var mid := (a + b2) / 2.0
			if absf(mid - door_lx) > 0.5 and (kind == "gallery" or i > 0) and (j + i) % 2 == 0:
				_hanging_basket(k, Vector3(mid, dy - 0.65, front - 0.2), rng)
	if kind == "gallery":
		for px: float in posts:
			_iron_post(k, px, front, top - 0.26)
	_gallery_roof(k, w, zf, top)
	# the white cornice along the front, with its row of dentils
	k.box("plaster", Vector3(0, top + 0.1, zf - 0.02), Vector3(w + 0.02, 0.2, 0.22), trim)
	k.box("plaster", Vector3(0, top + 0.215, zf), Vector3(w + 0.08, 0.05, 0.28), trim)
	var dx0 := -w / 2.0 + 0.2
	while dx0 < w / 2.0 - 0.1:
		_panel(k, "color", dx0 - 0.055, top + 0.045, dx0 + 0.055, top + 0.15, zf + 0.092, trim.darkened(0.14))
		dx0 += 0.3
	# the roof: a slate hip, a dormered slate gable, or a flat roof behind a parapet with a pediment and urns
	var ridge := top
	match roof:
		"hip":
			ridge = VBld._hip(k, w, d - 0.1, top + 0.08, 0.62, 0.22, false, "slate", Creole.SLATE, trim)
			Creole._hip_trim(k, w, d - 0.1, top + 0.08, 0.22)
			Creole._chimney(k, Vector3(-w / 2.0 + 0.7, top, -d / 2.0 + 0.6), top + 1.5)
		"gable":
			ridge = VBld._gable(k, w, d - 0.1, top + 0.08, 0.95, 0.2, "slate", Creole.SLATE, "wall", Color.WHITE, trim)
			Creole._gable_trim(k, w, d - 0.1, top + 0.08, 0.95, 0.2)
			for dx in Creole._dormer_spots(w, door_lx):
				Creole._dormer(k, dx, top + 0.12, (d - 0.1) / 2.0 + 0.2, 0.95, wall_col, shutter)
			for sx in [-1.0, 1.0]:
				Creole._chimney(k, Vector3(sx * (w / 2.0 - 0.35), top, 0.0), ridge + 0.55)
		_:
			k.box("tin", Vector3(0, top + 0.12, -0.05), Vector3(w - 0.2, 0.1, d - 0.3), Color("#7a7068"))
			k.box("wall_hi", Vector3(0, top + 0.45, zf - 0.08), Vector3(w, 0.5, 0.16))
			k.box("plaster", Vector3(0, top + 0.72, zf - 0.08), Vector3(w + 0.06, 0.08, 0.24), trim)
			k.poly("plaster", [Vector3(door_lx - 0.8, top + 0.76, zf - 0.02), Vector3(door_lx + 0.8, top + 0.76, zf - 0.02), Vector3(door_lx, top + 1.2, zf - 0.02)], Vector3.BACK, trim)
			_ring(k, Vector3(door_lx, top + 0.93, zf + 0.01), 0.12, 0.03, brand if commercial else shutter)
			var pn := maxi(2, int(w / 1.25))
			for i in pn:
				var px := -w / 2.0 + w * (float(i) + 0.5) / float(pn)
				var pw := w / float(pn) - 0.3
				_panel(k, "wall_lo", px - pw / 2.0, top + 0.33, px + pw / 2.0, top + 0.57, zf + 0.012, Color.WHITE)
			for sx in [-1.0, 1.0]:
				var ux: float = sx * (w / 2.0 - 0.14)
				k.box("plaster", Vector3(ux, top + 0.83, zf - 0.08), Vector3(0.14, 0.14, 0.14), trim)
				k.blob("plaster", Vector3(ux, top + 1.04, zf - 0.08), Vector3(0.11, 0.13, 0.11), trim, 6, 3)
				k.box("wall", Vector3(sx * (w / 2.0 - 0.08), top + 0.45, 0.0), Vector3(0.16, 0.5, d - 0.3))
			k.box("wall", Vector3(0, top + 0.45, -d / 2.0 + 0.2), Vector3(w, 0.5, 0.16))
			Creole._chimney(k, Vector3(w / 2.0 - 0.6, top, -d / 2.0 + 0.6), top + 1.3)
			ridge = top + 1.2
	if commercial:
		_shop_sign(node, k, shop, w, door_lx, zf, decks[0] - 0.12, brand)
	if shop == "electronics":
		Creole._blade_sign(node, k, Vector3(w / 2.0 - 0.15, decks[0] + 0.35, zf + Creole.GALLERY + 0.05))
	# bougainvillea up one front corner, over the top gallery
	if not commercial and rng.randf() < (0.55 if not outskirt else 0.25) or (commercial and rng.randf() < 0.3):
		var way := 1.0 if rng.randf() < 0.5 else -1.0
		_bougainvillea(k, -way * (w / 2.0 - 0.24), decks[decks.size() - 1] + 0.95, zf + 0.14, way, rng)
	var km := MeshInstance3D.new()
	km.mesh = k.mesh()
	node.add_child(km)
	return ridge


## A flat painted panel on a front wall (facing south, +z).
static func _panel(k: VBld.Kit, mat: String, x0: float, y0: float, x1: float, y1: float, z: float, col: Color) -> void:
	k.poly(mat, [Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z)], Vector3.BACK, col)


## One tall window centred at c on a storey at y: a white frame and glazing bars over pale blue glass with a soft
## glint, and a pair of louvred shutters open flat against the wall.
static func _window(k: VBld.Kit, c: float, share: float, y: float, zf: float, shutter: Color) -> void:
	var trim := Creole.TRIM
	var ow := share * 0.5
	var hw := ow / 2.0
	var gy := y + 0.42
	var gh := 2.04
	_panel(k, "color", c - hw, gy, c + hw, gy + gh, zf + 0.012, Color("#b2d3ea"))
	k.poly("color", [Vector3(c - hw + 0.05, gy + 0.07, zf + 0.016), Vector3(c - hw * 0.2, gy + 0.07, zf + 0.016), Vector3(c + hw * 0.25, gy + gh * 0.62, zf + 0.016), Vector3(c - hw * 0.05, gy + gh * 0.62, zf + 0.016)], Vector3.BACK, Color("#ddecf7"))
	_panel(k, "color", c - hw - 0.085, gy - 0.02, c - hw, gy + gh + 0.06, zf + 0.03, trim)
	_panel(k, "color", c + hw, gy - 0.02, c + hw + 0.085, gy + gh + 0.06, zf + 0.03, trim)
	_panel(k, "color", c - hw - 0.085, gy + gh, c + hw + 0.085, gy + gh + 0.11, zf + 0.03, trim)
	_panel(k, "color", c - hw - 0.13, gy - 0.1, c + hw + 0.13, gy - 0.02, zf + 0.03, trim)
	_panel(k, "color", c - 0.026, gy, c + 0.026, gy + gh, zf + 0.036, trim)
	for row in [0.36, 0.69]:
		_panel(k, "color", c - hw, gy + gh * row - 0.026, c + hw, gy + gh * row + 0.026, zf + 0.036, trim)
	var pw := ow * 0.5
	var sh := 1.87
	var sy := y + 0.37
	for sx in [-1.0, 1.0]:
		var px: float = c + sx * (hw + pw / 2.0 + 0.035)
		_panel(k, "color", px - pw / 2.0, sy, px + pw / 2.0, sy + sh, zf + 0.022, shutter)
		for row in [0.2, 0.5, 0.8]:
			_panel(k, "color", px - pw / 2.0 + 0.045, sy + sh * row - 0.018, px + pw / 2.0 - 0.045, sy + sh * row + 0.018, zf + 0.026, shutter.darkened(0.3))


## A span of a storey's front in bays, a tall window centred in each; `boxes` adds a window box of flowers.
static func _bays(k: VBld.Kit, a: float, b: float, y: float, zf: float, shutter: Color, rng: RandomNumberGenerator, boxes: bool) -> void:
	var span := b - a
	if span < 1.05:
		return
	var n := maxi(1, int(round(span / 1.55)))
	var share := span / float(n)
	for i in n:
		var c := a + share * (float(i) + 0.5)
		_window(k, c, share, y, zf, shutter)
		if boxes:
			_flower_box(k, Vector3(c, y + 0.25, zf + 0.16), share * 0.5 + 0.1, shutter.lightened(0.2), rng)


## The front door: a panelled blue leaf in a white frame, with a warm fanlight over the lintel.
static func _door_way(k: VBld.Kit, x: float, dw: float, y: float, zf: float, col: Color) -> void:
	var trim := Creole.TRIM
	var hw := dw * 0.25
	var door := Color("#2f5aa8")
	_panel(k, "color", x - hw, y, x + hw, y + 2.06, zf + 0.02, door)
	for sx in [-1.0, 1.0]:
		var pa: float = x + sx * 0.045
		var pb: float = x + sx * (hw - 0.05)
		_panel(k, "color", minf(pa, pb), y + 0.2, maxf(pa, pb), y + 0.86, zf + 0.024, door.darkened(0.22))
		_panel(k, "color", minf(pa, pb), y + 1.06, maxf(pa, pb), y + 1.86, zf + 0.024, door.darkened(0.22))
		var fa: float = x + sx * hw
		var fb: float = x + sx * (hw + 0.12)
		_panel(k, "color", minf(fa, fb), y, maxf(fa, fb), y + 2.2, zf + 0.035, trim)
	_panel(k, "color", x - hw - 0.12, y + 2.18, x + hw + 0.12, y + 2.32, zf + 0.035, trim)
	_panel(k, "color", x - 0.08, y + 2.2, x + 0.08, y + 2.36, zf + 0.04, col.lightened(0.15))
	k.box("color", Vector3(x + hw - 0.12, y + 1.0, zf + 0.06), Vector3(0.05, 0.12, 0.05), Color("#d8b050"))
	var r := hw + 0.06
	for i in 6:
		var a0 := PI * float(i) / 6.0
		var a1 := PI * float(i + 1) / 6.0
		k.poly("glow", [Vector3(x, y + 2.32, zf + 0.03), Vector3(x + cos(a0) * r, y + 2.32 + sin(a0) * 0.3, zf + 0.03), Vector3(x + cos(a1) * r, y + 2.32 + sin(a1) * 0.3, zf + 0.03)], Vector3.BACK, Color("#ffe6a8"))
	VBld._beam(k, "color", Vector3(x - r * 0.72, y + 2.56, zf + 0.04), Vector3(x + r * 0.72, y + 2.56, zf + 0.04), 0.055, trim)


## A shop's window over the span a..b of the ground floor at y: a panelled stall riser in the shop's colour, shelves of
## its wares against a lamplit backing (or the bookstore's painted picture), and glazing bars over the glass.
static func _shop_window(k: VBld.Kit, shop: String, a: float, b: float, y: float, zf: float, brand: Color, rng: RandomNumberGenerator) -> void:
	var span := b - a
	if span < 0.7:
		return
	var trim := Creole.TRIM
	var w := span - 0.1
	var mid := (a + b) / 2.0
	var x0 := mid - w / 2.0
	var x1 := mid + w / 2.0
	var deep := brand.darkened(0.28)
	k.box("color", Vector3(mid, y + 0.26, zf + 0.07), Vector3(w + 0.06, 0.52, 0.14), deep)
	var panels := maxi(1, int(round(w / 0.6)))
	for i in panels:
		var px := x0 + w * (float(i) + 0.5) / float(panels)
		var ph := w / float(panels) * 0.5
		_panel(k, "color", px - ph + 0.07, y + 0.11, px + ph - 0.07, y + 0.41, zf + 0.143, brand.lightened(0.12))
		_panel(k, "color", px - ph + 0.15, y + 0.17, px + ph - 0.15, y + 0.35, zf + 0.146, deep.lightened(0.08))
	k.box("color", Vector3(mid, y + 0.56, zf + 0.11), Vector3(w + 0.14, 0.08, 0.22), trim)
	if shop == "bookstore":
		# (the painted shelves of books, as the town's own shopfront shows them)
		var key := "window_bookstore"
		k.material_overrides[key] = Creole.Trim.window_material("bookstore")
		var from := Vector3(x0 - (w if mid > 0.0 else 0.0), y + 2.0, zf + 0.032)
		k.poly(key, [Vector3(x0, y + 0.6, zf + 0.032), Vector3(x1, y + 0.6, zf + 0.032), Vector3(x1, y + 2.0, zf + 0.032), Vector3(x0, y + 2.0, zf + 0.032)], Vector3.BACK, Color.WHITE, Vector3.RIGHT, from)
	else:
		_panel(k, "color", x0, y + 0.6, x1, y + 2.0, zf + 0.03, Color("#f4cf94"))
		_panel(k, "color", x0, y + 1.82, x1, y + 2.0, zf + 0.034, Color("#c99a6c"))
		for shelf in [0.62, 1.12]:
			_panel(k, "color", x0, y + shelf - 0.03, x1, y + shelf + 0.03, zf + 0.04, Color("#8a5c38"))
			_wares(k, shop, x0 + 0.08, x1 - 0.08, y + shelf + 0.03, zf + 0.045, rng)
	for px in [x0, x1]:
		_panel(k, "color", px - 0.05, y + 0.6, px + 0.05, y + 2.06, zf + 0.05, deep)
	_panel(k, "color", x0 - 0.08, y + 2.0, x1 + 0.08, y + 2.12, zf + 0.055, deep)
	_panel(k, "color", x0 - 0.11, y + 2.12, x1 + 0.11, y + 2.18, zf + 0.06, trim)
	_panel(k, "color", x0, y + 1.62, x1, y + 1.67, zf + 0.07, trim)
	var bars := maxi(2, int(round(w / 0.62)))
	for i in range(1, bars):
		var bx := x0 + w * float(i) / float(bars)
		_panel(k, "color", bx - 0.02, y + 0.6, bx + 0.02, y + 2.02, zf + 0.07, trim)
	k.poly("color", [Vector3(x0 + 0.1, y + 0.68, zf + 0.075), Vector3(x0 + 0.15, y + 0.68, zf + 0.075), Vector3(x0 + 0.42, y + 1.14, zf + 0.075), Vector3(x0 + 0.37, y + 1.14, zf + 0.075)], Vector3.BACK, Color("#ffffff"))


## A shop's wares along a shelf of its window: bright little bottles, jars, cakes, screens or boxes, painted flat.
static func _wares(k: VBld.Kit, shop: String, x0: float, x1: float, y: float, z: float, rng: RandomNumberGenerator) -> void:
	var bright: Array[Color] = [Color("#d8584a"), Color("#3f8a78"), Color("#e8b040"), Color("#5a78c0"), Color("#8a5aa8"), Color("#6aa85a")]
	var x := x0
	while x < x1 - 0.1:
		var col := Creole.Trim.pick(bright, rng)
		match shop:
			"cafe":
				_panel(k, "color", x, y, x + 0.17, y + 0.05, z, Creole.TRIM)
				_panel(k, "color", x + 0.02, y + 0.05, x + 0.15, y + 0.12, z, Color("#e8c080"))
				_panel(k, "color", x + 0.03, y + 0.12, x + 0.14, y + 0.165, z + 0.002, [Color("#f8b0c0"), Color("#fff0d0"), Color("#9a6040")][rng.randi_range(0, 2)])
				_panel(k, "color", x + 0.07, y + 0.165, x + 0.1, y + 0.2, z + 0.002, Color("#d8343a"))
				x += 0.24
			"electronics":
				_panel(k, "color", x, y, x + 0.26, y + 0.22, z, Color("#3a404c"))
				_panel(k, "glow", x + 0.03, y + 0.03, x + 0.23, y + 0.19, z + 0.004, Color("#7ae8ff"))
				x += 0.33
			"beast_gear":
				_panel(k, "color", x, y, x + 0.17, y + 0.17, z, col)
				_panel(k, "color", x + 0.03, y + 0.07, x + 0.14, y + 0.1, z + 0.004, Creole.TRIM)
				x += 0.24
			_:
				_panel(k, "color", x + 0.02, y, x + 0.13, y + 0.16, z, col)
				_panel(k, "color", x + 0.045, y + 0.16, x + 0.105, y + 0.21, z, col.lightened(0.25))
				x += 0.19


## A painted iron railing (top, middle and bottom rails, uprights and a crossed band) from p0 to p1 on a deck at y.
static func _iron_rail(k: VBld.Kit, p0: Vector3, p1: Vector3, h: float) -> void:
	var along := p1 - p0
	var len := along.length()
	if len < 0.05:
		return
	var dir := along / len
	var iron := Creole.IRON
	for ry in [0.08, 0.62, h]:
		VBld._beam(k, "color", Vector3(p0.x, p0.y + ry, p0.z), Vector3(p1.x, p1.y + ry, p1.z), 0.045 if ry == h else 0.03, iron)
	var n := maxi(1, int(round(len / 0.3)))
	for i in range(1, n):
		var p := p0 + dir * (len * float(i) / float(n))
		VBld._beam(k, "color", Vector3(p.x, p.y + 0.08, p.z), Vector3(p.x, p.y + h, p.z), 0.024, iron)
	var m := maxi(1, int(round(len / 0.6)))
	for i in m:
		var a := p0 + dir * (len * float(i) / float(m))
		var b := p0 + dir * (len * float(i + 1) / float(m))
		VBld._beam(k, "color", Vector3(a.x, a.y + 0.3, a.z), Vector3(b.x, b.y + 0.62, b.z), 0.024, iron)
		VBld._beam(k, "color", Vector3(a.x, a.y + 0.62, a.z), Vector3(b.x, b.y + 0.3, b.z), 0.024, iron)


## A turned cast-iron gallery post from the flags up to `top` at (x, z).
static func _iron_post(k: VBld.Kit, x: float, z: float, top: float) -> void:
	k.box("color", Vector3(x, 0.09, z), Vector3(0.14, 0.18, 0.14), Creole.IRON)
	VBld._column(k, "color", Vector3(x, 0.18, z), 0.042, top - 0.18, 6, Creole.IRON)


## A painted planter heaped with leaves and blooms, centred at c.
static func _flower_box(k: VBld.Kit, c: Vector3, length: float, box_col: Color, rng: RandomNumberGenerator) -> void:
	k.box("color", c, Vector3(length, 0.13, 0.14), box_col)
	k.box("color", c + Vector3(0, 0.055, 0.01), Vector3(length + 0.04, 0.035, 0.16), Creole.TRIM)
	var leaf := Creole.Trim.LEAF
	var bloom := Creole.Trim.pick(Creole.Trim.BLOOMS, rng)
	var second := Creole.Trim.pick(Creole.Trim.BLOOMS, rng)
	k.blob("leaf", c + Vector3(0, 0.11, 0.0), Vector3(length * 0.5, 0.085, 0.1), leaf, 6, 3)
	var n := maxi(2, int(round(length / 0.2)))
	for i in n:
		var bx := -length * 0.4 + length * 0.8 * float(i) / float(n - 1)
		k.box("color", c + Vector3(bx, 0.17 + (0.015 if i % 2 == 0 else 0.0), 0.04), Vector3(0.085, 0.07, 0.07), bloom if i % 2 == 0 else second)


## A hanging basket of ferns and flowers on a chain, at p (its bowl).
static func _hanging_basket(k: VBld.Kit, p: Vector3, rng: RandomNumberGenerator) -> void:
	VBld._beam(k, "color", p + Vector3(0, 0.08, 0), p + Vector3(0, 0.4, 0), 0.022, Creole.IRON)
	k.box("color", p, Vector3(0.27, 0.15, 0.25), Color("#c8704a"))
	k.blob("leaf", p + Vector3(0, 0.14, 0.01), Vector3(0.2, 0.14, 0.17), Creole.Trim.LEAF, 6, 3)
	var bloom := Creole.Trim.pick(Creole.Trim.BLOOMS, rng)
	k.box("color", p + Vector3(-0.08, 0.2, 0.08), Vector3(0.075, 0.06, 0.07), bloom)
	k.box("color", p + Vector3(0.07, 0.17, 0.11), Vector3(0.075, 0.06, 0.07), bloom.lightened(0.22))


## The light tin roof over the top floor's gallery, its dark iron edge and white scalloped fringe.
static func _gallery_roof(k: VBld.Kit, w: float, zf: float, top: float) -> void:
	var y0 := top - 0.05
	var y1 := top - 0.3
	var ze := zf + Creole.GALLERY + 0.12
	var hw := w / 2.0 + 0.04
	VBld._slope(k, "tin", [Vector3(-hw, y0, zf), Vector3(hw, y0, zf), Vector3(hw, y1, ze), Vector3(-hw, y1, ze)], Color("#9aa4a0"), Vector3.RIGHT)
	k.poly("tin", [Vector3(-hw, y0 - 0.03, zf), Vector3(hw, y0 - 0.03, zf), Vector3(hw, y1 - 0.03, ze), Vector3(-hw, y1 - 0.03, ze)], Vector3.DOWN, Color("#6a706c"))
	k.box("color", Vector3(0, y1 - 0.08, ze), Vector3(w + 0.1, 0.14, 0.04), Creole.IRON)
	var n := maxi(1, int(round((w + 0.08) / 0.24)))
	var sw := (w + 0.08) / float(n)
	var fy := y1 - 0.14
	for i in n:
		var xa := -hw + float(i) * sw
		var xb := xa + sw
		k.poly("color", [Vector3(xa, fy, ze + 0.03), Vector3(xb, fy, ze + 0.03), Vector3(xb - sw * 0.24, fy - 0.11, ze + 0.03), Vector3(xa + sw * 0.24, fy - 0.11, ze + 0.03)], Vector3.BACK, Creole.TRIM)


## Stone quoins up both front corners, long and short blocks alternating, flat on the wall.
static func _corner_stones(k: VBld.Kit, w: float, zf: float, y0: float, y1: float, col: Color) -> void:
	var y := y0
	var i := 0
	while y < y1 - 0.12:
		var h := minf(0.4, y1 - y)
		var wide := 0.42 if i % 2 == 0 else 0.28
		for sx in [-1.0, 1.0]:
			var edge: float = sx * (w / 2.0 - 0.02)
			var inner: float = edge - sx * wide
			_panel(k, "color", minf(edge, inner), y + 0.03, maxf(edge, inner), y + h - 0.05, zf + 0.014, col)
		y += 0.5
		i += 1


## A painted ring with a solid centre on a front face (the round window in a parapet's pediment).
static func _ring(k: VBld.Kit, c: Vector3, r: float, tube: float, col: Color) -> void:
	const SIDES := 10
	for i in SIDES:
		var a0 := TAU * float(i) / SIDES
		var a1 := TAU * float(i + 1) / SIDES
		var d0 := Vector3(cos(a0), sin(a0), 0)
		var d1 := Vector3(cos(a1), sin(a1), 0)
		k.poly("color", [c + d0 * (r - tube), c + d0 * (r + tube), c + d1 * (r + tube), c + d1 * (r - tube)], Vector3.BACK, col)
		k.poly("color", [c, c + d0 * (r - tube), c + d1 * (r - tube)], Vector3.BACK, col.lightened(0.28))


## A striped awning sloping out from the wall at (y, zf), with a short valance at its edge.
static func _awning(k: VBld.Kit, x0: float, x1: float, y: float, zf: float, depth: float, brand: Color) -> void:
	var drop := 0.26
	var n := maxi(1, int(round((x1 - x0) / 0.42)))
	var w := (x1 - x0) / float(n)
	for i in n:
		var col := brand if i % 2 == 0 else Creole.TRIM
		var xa := x0 + float(i) * w
		var xb := xa + w
		k.poly("color", [Vector3(xa, y, zf), Vector3(xb, y, zf), Vector3(xb, y - drop, zf + depth), Vector3(xa, y - drop, zf + depth)], Vector3(0, depth, drop), col)
		k.poly("color", [Vector3(xa, y - drop, zf + depth), Vector3(xb, y - drop, zf + depth), Vector3(xb - w * 0.16, y - drop - 0.13, zf + depth + 0.01), Vector3(xa + w * 0.16, y - drop - 0.13, zf + depth + 0.01)], Vector3.BACK, col)


## The shop's painted board hanging from the gallery beam over the door, and its striped awning under the gallery.
static func _shop_sign(node: Node3D, k: VBld.Kit, shop: String, w: float, door_lx: float, zf: float, deck_y: float, brand: Color) -> void:
	var sy := deck_y - 0.42
	var sz := zf + Creole.GALLERY - 0.08
	for sx in [-0.62, 0.62]:
		k.box("color", Vector3(door_lx + sx, deck_y - 0.12, sz), Vector3(0.03, 0.2, 0.03), Creole.IRON)
	Creole._hang_board(node, k, shop, Vector3(door_lx, sy, sz), brand)
	_awning(k, -w / 2.0 + 0.1, w / 2.0 - 0.1, deck_y - 0.25, zf, 0.62, brand)


## A climbing bougainvillea in a tub at the front corner: a leafy column to the top gallery and a drift of bloom.
static func _bougainvillea(k: VBld.Kit, x: float, y_top: float, z: float, way: float, rng: RandomNumberGenerator) -> void:
	var leaf := Creole.Trim.LEAF
	var bloom := Creole.Trim.pick(Creole.Trim.BOUGAINVILLEA, rng)
	k.box("color", Vector3(x, 0.18, z - 0.04), Vector3(0.3, 0.34, 0.24), Color("#3f7a78"))
	var mid := minf(y_top, 3.2)
	k.blob("leaf", Vector3(x, mid * 0.58, z + 0.02), Vector3(0.17, mid * 0.5, 0.12), leaf, 6, 3)
	k.blob("leaf", Vector3(x + way * 0.24, y_top - 0.05, z + 0.06), Vector3(0.32, 0.2, 0.14), leaf.darkened(0.08), 6, 3)
	for i in 6:
		var t := float(i) / 5.0
		var at := Vector3(x + way * (0.08 + 0.4 * t) + rng.randf_range(-0.05, 0.05), y_top + rng.randf_range(-0.12, 0.18), z + 0.16)
		k.box("color", at, Vector3(0.09, 0.08, 0.07), bloom if i % 2 == 0 else bloom.lightened(0.15))


static func _add_town(world: Node3D, root: Node3D, rng: RandomNumberGenerator, plants: Dictionary, avoid: Array) -> void:
	# the north row, facing south across the cobbled street: the houses the roof looks out over
	var row := [
		["house", -18.1, 4.8, -0.05], ["apothecary", -12.9, 5.0, 0.08], ["house", -7.7, 4.8, -0.04],
		["bookstore", -2.6, 5.0, 0.06], ["cafe", 2.5, 4.8, -0.06], ["electronics", 7.6, 4.8, 0.08],
		["house", 16.7, 4.4, 0.04], ["beast_gear", 21.6, 5.0, -0.06],
	]
	var _tt := Time.get_ticks_usec()
	var _ty := 0.0
	for spec in row:
		var h0 := Time.get_ticks_usec()
		_house(root, spec[0], spec[1], -10.05 + float(spec[3]), spec[2], 4.0, 0.0, rng)
		var h1 := Time.get_ticks_usec()
		await world._build_checkpoint()
		var h2 := Time.get_ticks_usec()
		_ty += (h2 - h1) / 1000.0
		print("VPROF   house %s %.2f ms, checkpoint %.2f ms" % [spec[0], (h1 - h0) / 1000.0, (h2 - h1) / 1000.0])
	var b0 := Time.get_ticks_usec()
	# the next row north behind the street front: only their upper storeys show over the roofs
	for at in [[-9.0, -15.9], [1.5, -15.9], [20.5, -15.9]]:
		_backdrop(root, float(at[0]), float(at[1]), 0.0, rng, avoid)
		var c0 := Time.get_ticks_usec()
		await world._build_checkpoint()
		_ty += (Time.get_ticks_usec() - c0) / 1000.0
	print("VPROF   backdrops ", (Time.get_ticks_usec() - b0) / 1000.0)
	b0 = Time.get_ticks_usec()
	# the square's palms, standing clear at its four corners
	for at in [[-14.6, -3.3, 4.6], [25.4, -3.3, 4.4], [25.4, 18.5, 4.8], [-14.6, 18.5, 4.4]]:
		_tree(plants, "palm", at[0], at[1], GROUND + 0.05, at[2], rng)
	print("VPROF   palms ", (Time.get_ticks_usec() - b0) / 1000.0)
	b0 = Time.get_ticks_usec()
	# the bronze mascot on its pedestal in the garden
	_statue(root, -7.6, 13.2)
	print("VPROF   statue ", (Time.get_ticks_usec() - b0) / 1000.0, " checkpoints total ", _ty)


static func _statue(root: Node3D, x: float, z: float) -> void:
	var _st := Time.get_ticks_usec()
	var k := VBld.Kit.new()
	k.soft = true
	Finish.dress(k)
	k.box("stone", Vector3(0, 0.3, 0), Vector3(1.8, 0.6, 1.8), Color("#c8c0b0"))
	k.box("stone", Vector3(0, 0.65, 0), Vector3(1.5, 0.1, 1.5), Color("#e8c060"))
	var ped := MeshInstance3D.new()
	ped.mesh = k.mesh()
	ped.position = Vector3(x, GROUND + 0.06, z)
	root.add_child(ped)
	var genes := RaceDB.genes(int(WorldDB.TOWNS["tidewater"]["mascot"]))
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(String(STATUE_METAL[String(WorldDB.statue_metal("tidewater"))]))
	metal.metallic = 0.85
	metal.roughness = 0.32
	metal.metallic_specular = 0.7
	var _s0 := Time.get_ticks_usec()
	var rig: Node3D = BeastModel.rig(genes, 1.5)
	print("VPROF     statue rig ", (Time.get_ticks_usec() - _s0) / 1000.0); _s0 = Time.get_ticks_usec()
	if rig != null:
		(rig as BeastRigScript).perch()
		BeastModel.cast(rig, metal)
		print("VPROF     statue cast ", (Time.get_ticks_usec() - _s0) / 1000.0)
	else:
		var m := MeshInstance3D.new()
		m.mesh = VoxelBeast.mesh(genes)
		m.scale = Vector3(1.5, 1.5, 1.5)
		m.material_override = metal
		rig = m
	rig.rotation.y = -PI / 2.0 + 0.4
	rig.position = Vector3(x, GROUND + 0.76, z)
	root.add_child(rig)
	print("VPROF     statue total ", (Time.get_ticks_usec() - _st) / 1000.0)


# ================================================================ the bell tower under the deck
## The white stucco shaft the deck crowns: a clock stage, a belfry with a brass bell, and a moulded cornice carrying
## the balcony. Modelled on the town's own bell tower (creole_builder.gd _bell_tower), cut off at the deck.
static func _add_tower(root: Node3D, c: Vector2) -> void:
	var k := VBld.Kit.new()
	k.soft = true
	Finish.dress(k)
	var at := Vector3(c.x, 0.0, c.y)
	var base := GROUND
	# underside of the deck and the cornice that carries it
	k.box("planks", at + Vector3(0, -0.16, 0), Vector3(11.0, 0.3, 8.0), Color("#b08a58").darkened(0.28), true)
	k.box("plaster", at + Vector3(0, -0.62, 0), Vector3(9.6, 0.34, 6.6), TRIM)
	k.box("plaster", at + Vector3(0, -0.95, 0), Vector3(8.9, 0.32, 5.9), WHITE)
	# the belfry: an open lantern of four piers over a low dark parapet, a brass bell hanging from a beam inside
	var by := -3.05
	k.box("plaster", at + Vector3(0, by + 0.24, 0), Vector3(6.3, 0.48, 3.9), Color("#3a3430"))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.box("plaster", at + Vector3(sx * 3.4, by + 1.05, sz * 2.3), Vector3(0.52, 2.1, 0.52), WHITE)
			k.blob("plaster", at + Vector3(sx * 3.4, by + 2.42, sz * 2.3), Vector3(0.2, 0.3, 0.2), TRIM, 9, 5)
	for sz in [-1.0, 1.0]:
		k.box("plaster", at + Vector3(0, by + 1.9, sz * 2.3), Vector3(7.3, 0.42, 0.46), WHITE)
	for sx in [-1.0, 1.0]:
		k.box("plaster", at + Vector3(sx * 3.4, by + 1.9, 0), Vector3(0.46, 0.42, 4.6), WHITE)
	k.box("planks", at + Vector3(0, by + 1.95, 0), Vector3(0.22, 0.2, 4.2), Color("#8a6a44"))
	k.blob("brass", at + Vector3(0, by + 1.5, 0), Vector3(0.52, 0.56, 0.52), Color("#d8b050"), 10, 6)
	k.blob("brass", at + Vector3(0, by + 0.74, 0), Vector3(0.14, 0.15, 0.14), Color("#b89038"), 8, 4)
	# the clock stage
	k.box("plaster", at + Vector3(0, -3.3, 0), Vector3(8.3, 0.3, 6.3), TRIM)
	k.box("plaster", at + Vector3(0, -4.45, 0), Vector3(7.7, 2.0, 5.7), WHITE)
	var cy := -4.45
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.box("plaster", at + Vector3(sx * 3.7, cy, sz * 2.7), Vector3(0.34, 2.0, 0.34), TRIM)
	# a clock face on all four sides
	_clock(k, at + Vector3(0, cy, 2.89), Vector3.RIGHT, Vector3.UP, Vector3.BACK, 0.82)
	_clock(k, at + Vector3(0, cy, -2.89), Vector3.LEFT, Vector3.UP, Vector3.FORWARD, 0.82)
	_clock(k, at + Vector3(3.89, cy, 0), Vector3.FORWARD, Vector3.UP, Vector3.RIGHT, 0.82)
	_clock(k, at + Vector3(-3.89, cy, 0), Vector3.BACK, Vector3.UP, Vector3.LEFT, 0.82)
	# the lower shaft down to the street: white walls, a plinth, corner pilasters, a tall dark window
	k.box("plaster", at + Vector3(0, -5.62, 0), Vector3(8.5, 0.34, 6.5), TRIM)
	var low_h := -5.8 - base
	k.box("plaster", at + Vector3(0, base + low_h * 0.5, 0), Vector3(8.2, low_h, 6.2), WHITE)
	k.box("stone", at + Vector3(0, base + 0.35, 0), Vector3(8.7, 0.7, 6.7), Color("#cfc6b4"))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.box("plaster", at + Vector3(sx * 4.0, base + 0.7 + (low_h - 0.7) * 0.5, sz * 3.0), Vector3(0.44, low_h - 0.7, 0.44), TRIM)
	k.box("plaster", at + Vector3(0, base + 3.4, 3.13), Vector3(1.5, 2.6, 0.12), Color("#3a3430"))
	k.box("plaster", at + Vector3(0, base + 4.78, 3.15), Vector3(1.9, 0.22, 0.2), TRIM)
	k.box("plaster", at + Vector3(0, base + 3.4, -3.13), Vector3(1.5, 2.6, 0.12), Color("#3a3430"))
	var mi := MeshInstance3D.new()
	mi.mesh = k.mesh()
	root.add_child(mi)


## A round clock face on a wall: `n` is the way the face looks, `u` its right hand and `v` its up, from `at`.
static func _clock(k: VBld.Kit, at: Vector3, u: Vector3, v: Vector3, n: Vector3, r: float) -> void:
	const SIDES := 18
	for i in SIDES:
		var a0 := TAU * float(i) / SIDES
		var a1 := TAU * float(i + 1) / SIDES
		var p0 := u * cos(a0) * r + v * sin(a0) * r
		var p1 := u * cos(a1) * r + v * sin(a1) * r
		k.poly("plaster", [at, at + p0, at + p1], n, Color("#fbf6e8"))
		k.poly("brass", [at + p0 * 1.16, at + p1 * 1.16, at + p1, at + p0], n, Color("#c8a040"))
	# the hours: twelve small studs, then the hands at ten past ten
	for h in 12:
		var a := TAU * float(h) / 12.0
		var d := u * sin(a) + v * cos(a)
		var m := u * cos(a) + v * sin(a)
		k.poly("brass", [at + n * 0.02 + d * r * 0.7 - m * 0.045, at + n * 0.02 + d * r * 0.7 + m * 0.045,
			at + n * 0.02 + d * r * 0.84 + m * 0.03, at + n * 0.02 + d * r * 0.84 - m * 0.03], n, Color("#3a3a3a"))
	for hand in [[Vector2(-0.42, 0.52), 0.065], [Vector2(0.62, 0.36), 0.045]]:
		var tip: Vector2 = hand[0]
		var hw: float = hand[1]
		var dir := tip.normalized()
		var across := Vector2(-dir.y, dir.x) * hw
		var p0 := at + n * 0.03
		var p1 := at + n * 0.03 + u * tip.x * r + v * tip.y * r
		k.poly("brass", [p0 + u * across.x + v * across.y, p1 + u * across.x * 0.6 + v * across.y * 0.6,
			p1 - u * across.x * 0.6 - v * across.y * 0.6, p0 - u * across.x - v * across.y], n, Color("#2e2e2e"))
	k.blob("brass", at + n * 0.05, Vector3(0.07, 0.07, 0.07), Color("#c8a040"), 8, 4)


# ================================================================ garden, park and promenade
static func _add_grounds(root: Node3D, rng: RandomNumberGenerator, plants: Dictionary) -> void:
	var _g0 := Time.get_ticks_usec()
	# a walled lawn west of the square: statue, hedges, flowers and four oaks
	var gx := -7.6
	var gz := 13.2
	var lawn := _ground_mat("paint_grass", Color("#6fb355"))
	_plane(root, gx, GROUND + 0.065, gz, 10.4, 8.4, lawn)
	var k := VBld.Kit.new()
	Finish.dress(k)
	var kerb := STONE.lightened(0.08)
	for sz in [-1.0, 1.0]:
		k.box("stone", Vector3(gx, GROUND + 0.1, gz + sz * 4.26), Vector3(10.9, 0.2, 0.24), kerb)
	for sx in [-1.0, 1.0]:
		k.box("stone", Vector3(gx + sx * 5.26, GROUND + 0.1, gz), Vector3(0.24, 0.2, 8.6), kerb)
	var kerb_mi := MeshInstance3D.new()
	kerb_mi.mesh = k.mesh()
	root.add_child(kerb_mi)
	# clipped hedges inside the kerb, with a gate gap in the middle of the east side
	for i in 8:
		var hz := gz - 3.6 + float(i) * 1.0 + 0.1
		var s := 0.86 + 0.12 * sin(float(i) * 1.7)
		_bush(plants, "shrub_3", gx - 4.6, hz, GROUND + 0.07, s, rng)
		if absf(hz - gz) > 0.6:
			_bush(plants, "shrub_3", gx + 4.6, hz, GROUND + 0.07, s, rng)
	for i in 6:
		var hx := gx - 3.4 + float(i) * 1.35
		_bush(plants, "shrub_3", hx, gz - 3.7, GROUND + 0.07, 0.8, rng)
		_bush(plants, "shrub_3", hx, gz + 3.7, GROUND + 0.07, 0.8, rng)
	# four corner beds of flowers and the ring round the statue
	for corner in [[-3.6, -2.6], [3.6, -2.6], [-3.6, 2.6], [3.6, 2.6]]:
		_flowers(plants, rng, gx + corner[0], gz + corner[1], 1.3, 0.9, 26)
	for i in 22:
		var a := TAU * float(i) / 22.0
		_flower(plants, rng, gx + cos(a) * 1.75, gz + sin(a) * 1.75, GROUND + 0.08)
	for at in [[-3.9, -3.1, 4.2], [3.9, -3.1, 4.0], [-3.9, 3.1, 4.0], [3.9, 3.1, 4.2]]:
		_tree(plants, "tree_oak", gx + at[0], gz + at[1], GROUND + 0.07, at[2], rng)

	print("VPROF   grounds: garden ", (Time.get_ticks_usec() - _g0) / 1000.0); _g0 = Time.get_ticks_usec()
	# the park east of the square: a fenced lawn with live oaks and flower beds
	var px := 39.0
	var pz := 3.0
	_plane(root, px, GROUND + 0.065, pz, 12.0, 24.0, _ground_mat("paint_grass", Color("#6cb253")))
	var fence := {}
	for i in 12:
		for j in 24:
			# (the gate on the square side stays open)
			if i == 0 and (j == 11 or j == 12):
				continue
			var mask := 0
			if i > 0:
				mask |= 1
			if i < 11:
				mask |= 2
			if j > 0:
				mask |= 4
			if j < 23:
				mask |= 8
			if not fence.has(mask):
				fence[mask] = []
			(fence[mask] as Array).append(_tx(px - 5.5 + float(i), GROUND + 0.07, pz - 11.5 + float(j), 0.0, 1.0))
	print("VPROF   grounds: fence loop prep ", (Time.get_ticks_usec() - _g0) / 1000.0, " masks ", fence.size()); _g0 = Time.get_ticks_usec()
	for mask in fence:
		_multimesh(root, Creole.garden_fence(int(mask)), fence[mask])
	print("VPROF   grounds: fence meshes ", (Time.get_ticks_usec() - _g0) / 1000.0); _g0 = Time.get_ticks_usec()
	for at in [[-3.2, -8.6, 4.6], [2.6, -7.0, 4.2], [-3.0, -2.4, 4.4], [3.4, 1.6, 4.8], [-2.8, 5.4, 4.2], [2.8, 8.2, 4.6], [-3.0, 9.4, 4.0]]:
		_tree(plants, "tree_oak", px + at[0], pz + at[1], GROUND + 0.07, at[2], rng)
	for at in [[3.6, -3.8, 4.6], [-3.6, -0.2, 4.2]]:
		_tree(plants, "palm", px + at[0], pz + at[1], GROUND + 0.07, at[2], rng)
	for at in [[0.0, -8.8, 3.4, 1.6], [0.0, 4.0, 3.8, 2.0], [-2.6, -5.6, 1.6, 1.2], [2.6, 5.6, 1.6, 1.2]]:
		_flowers(plants, rng, px + at[0], pz + at[1], at[2], at[3], 30)
	for i in 10:
		_bush(plants, ["shrub_1", "shrub_3", "bush_1"][i % 3], px + rng.randf_range(-4.6, 4.6), pz + rng.randf_range(-10.4, 10.4), GROUND + 0.07, rng.randf_range(0.7, 1.05), rng)
	print("VPROF   grounds: park trees etc ", (Time.get_ticks_usec() - _g0) / 1000.0)


static func _add_quay(root: Node3D, rng: RandomNumberGenerator) -> void:
	# the stone wall of the quay, its balustrade and piers, lamps on every other pier, and two landing stages
	var k := VBld.Kit.new()
	k.soft = true
	Finish.dress(k)
	var wall_h := (GROUND - 0.04) - (SEA - 2.4)
	k.box("stone", Vector3(5.0, (GROUND - 0.04 + SEA - 2.4) * 0.5, QUAY_Z + 0.45), Vector3(880.0, wall_h, 0.9), STONE)
	# two timber landing stages reaching into the harbour
	for sx in [-7.0, 30.0]:
		var py := GROUND - 0.85
		k.box("planks", Vector3(sx, py, QUAY_Z + 7.0), Vector3(2.6, 0.22, 14.0), Color("#a07a50").darkened(0.12))
		for pz in [QUAY_Z + 1.2, QUAY_Z + 5.0, QUAY_Z + 9.0, QUAY_Z + 13.4]:
			for side in [-1.1, 1.1]:
				k.box("planks", Vector3(sx + side, (py + SEA - 1.4) * 0.5, pz), Vector3(0.24, py - SEA + 1.4, 0.24), Color("#7a5c3c"))
	var km := MeshInstance3D.new()
	km.mesh = k.mesh()
	root.add_child(km)
	var balusters := []
	var piers := []
	var lamps := []
	var ls := VA.fit_scale("lamp", 2.8)
	var y := GROUND + 0.06
	var z := QUAY_Z - 0.22
	for run in 10:
		var pier_x := -32.0 + float(run) * 9.0
		piers.append(_tx(pier_x, y, z, 0.0, 1.0))
		if run % 2 == 0 or run == 9:
			lamps.append(_tx(pier_x, y + 0.87, z, 0.0, ls))
		for j in 9:
			balusters.append(_tx(pier_x + 0.5 + float(j), y, z, 0.0, 1.0))
	for at in [[-13.6, -2.6], [24.4, -2.6], [-13.6, 18.4], [24.4, 18.4], [-17.6, 8.2], [27.6, 8.2]]:
		lamps.append(_tx(at[0], y, at[1], 0.0, ls))
	_multimesh(root, Creole.balustrade(), balusters)
	_multimesh(root, Creole.pier(), piers)
	_multimesh(root, VA.street_lamp(), lamps)


# ================================================================ woods between town and desert
static var _prof_seen := {}
static func _tree(plants: Dictionary, name: String, x: float, z: float, y: float, height: float, rng: RandomNumberGenerator) -> void:
	var _t := Time.get_ticks_usec()
	var s := VA.fit_scale(name, height)
	var _t1 := Time.get_ticks_usec()
	_push(plants, name, _tx(x, y - VA.aabb(name).position.y * s - 0.05, z, rng.randf() * TAU, s))
	var _t2 := Time.get_ticks_usec()
	if _t2 - _t > 800:
		print("VPROF     slow _tree ", name, " first=", not _prof_seen.has(name), " fit ", (_t1 - _t) / 1000.0, " rest ", (_t2 - _t1) / 1000.0)
	_prof_seen[name] = true


static func _bush(plants: Dictionary, name: String, x: float, z: float, y: float, height: float, rng: RandomNumberGenerator) -> void:
	var _t := Time.get_ticks_usec()
	var s := VA.fit_scale(name, height)
	var _t1 := Time.get_ticks_usec()
	_push(plants, name, _tx(x, y - VA.aabb(name).position.y * s, z, rng.randf() * TAU, s))
	var _t2 := Time.get_ticks_usec()
	if _t2 - _t > 800:
		print("VPROF     slow _bush ", name, " first=", not _prof_seen.has(name), " fit ", (_t1 - _t) / 1000.0, " rest ", (_t2 - _t1) / 1000.0)
	_prof_seen[name] = true


## A rock or boulder of the pack, sized by `width` across and sunk a little into the ground at y.
static func _rock(plants: Dictionary, name: String, x: float, z: float, y: float, width: float, rng: RandomNumberGenerator) -> void:
	var _t := Time.get_ticks_usec()
	var s := VA.fit_scale(name, -1.0, width)
	_push(plants, name, _tx(x, y - VA.aabb(name).position.y * s - 0.045 * s, z, rng.randf() * TAU, s))
	if Time.get_ticks_usec() - _t > 800:
		print("VPROF     slow _rock ", name, " ", (Time.get_ticks_usec() - _t) / 1000.0)


## A tuft of dry straw grass standing on the sand at y.
static func _tuft(plants: Dictionary, rng: RandomNumberGenerator, x: float, z: float, y: float) -> void:
	var _t := Time.get_ticks_usec()
	var key := "dry_grass_%d" % rng.randi_range(0, 1)
	var s := rng.randf_range(0.9, 1.7)
	var bb := VA.dry_grass(int(key.trim_prefix("dry_grass_"))).get_aabb()
	var _t1 := Time.get_ticks_usec()
	_push(plants, key, _tx(x, y - bb.position.y * s, z, rng.randf() * TAU, s))
	var _t2 := Time.get_ticks_usec()
	if _t2 - _t > 800:
		print("VPROF     slow _tuft ", key, " first=", not _prof_seen.has(key), " mesh ", (_t1 - _t) / 1000.0, " rest ", (_t2 - _t1) / 1000.0)
	_prof_seen[key] = true


static func _flower(plants: Dictionary, rng: RandomNumberGenerator, x: float, z: float, y: float) -> void:
	var _t := Time.get_ticks_usec()
	var key := "flowers_%d" % rng.randi_range(0, 2)
	var s := rng.randf_range(0.85, 1.25)
	_push(plants, key, _tx(x, y, z, rng.randf() * TAU, s))
	if Time.get_ticks_usec() - _t > 800:
		print("VPROF     slow _flower ", key, " ", (Time.get_ticks_usec() - _t) / 1000.0)


static func _flowers(plants: Dictionary, rng: RandomNumberGenerator, cx: float, cz: float, rx: float, rz: float, count: int) -> void:
	for i in count:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		_flower(plants, rng, cx + cos(a) * r * rx, cz + sin(a) * r * rz, GROUND + 0.09)


static func _push(plants: Dictionary, key: String, xf: Transform3D) -> void:
	if not plants.has(key):
		plants[key] = []
	(plants[key] as Array).append(xf)


static func _tx(x: float, y: float, z: float, rot: float, s: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(s, s, s)), Vector3(x, y, z))


static func _blocked(avoid: Array, x: float, z: float) -> bool:
	for c: Vector3 in avoid:
		if Vector2(x - c.x, z - c.y).length() < c.z:
			return true
	return false


static func _add_woods(root: Node3D, rng: RandomNumberGenerator, plants: Dictionary, avoid: Array) -> void:
	var _w0 := Time.get_ticks_usec()
	var kinds := ["tree_oak", "tree_oak", "tree_oak", "tree_dome", "tree_dome", "tree_big", "tree_big", "tree_cypress", "palm", "palm"]
	# the belt of woods behind town, thinning into glades, stopping at the wavy edge of the sand
	for i in 640:
		var x := rng.randf_range(-86.0, 100.0)
		var z := rng.randf_range(-58.5, -19.0)
		if z < _sand_edge(x) + 2.5:
			continue
		if absf(x - _road_x(z)) < 2.8:
			continue
		if _blocked(avoid, x, z):
			continue
		var glade := sin(x * 0.17 + 1.1) * cos(z * 0.21 - 0.4)
		if glade > 0.5 and rng.randf() < 0.55:
			continue
		var name: String = kinds[rng.randi_range(0, kinds.size() - 1)]
		if z < -46.0 and rng.randf() < 0.4:
			name = ["tree_cypress", "tree_dome", "tree_big"][rng.randi_range(0, 2)]
		_tree(plants, name, x, z, GROUND, rng.randf_range(3.7, 5.5), rng)
	print("VPROF   woods: belt ", (Time.get_ticks_usec() - _w0) / 1000.0); _w0 = Time.get_ticks_usec()
	# scrub and undergrowth between the trunks and all along the wood's edge
	var shrubs := ["shrub_1", "shrub_3", "shrub_4", "bush_1", "bush_2"]
	for i in 520:
		var x := rng.randf_range(-84.0, 98.0)
		var z := rng.randf_range(-60.0, -17.2)
		if z < _sand_edge(x) + 0.5:
			continue
		if absf(x - _road_x(z)) < 2.0 or _blocked(avoid, x, z):
			continue
		_bush(plants, shrubs[rng.randi_range(0, shrubs.size() - 1)], x, z, GROUND + 0.02, rng.randf_range(0.65, 1.25), rng)
	print("VPROF   woods: scrub ", (Time.get_ticks_usec() - _w0) / 1000.0); _w0 = Time.get_ticks_usec()
	# groves east and west of the town for the views to the sides, and a row of oaks along the wood's south skirt
	for i in 90:
		var x := rng.randf_range(54.0, 96.0)
		var z := rng.randf_range(-16.0, 20.0)
		if _blocked(avoid, x, z):
			continue
		_tree(plants, kinds[rng.randi_range(0, kinds.size() - 1)], x, z, GROUND, rng.randf_range(3.6, 5.2), rng)
	for i in 80:
		var x := rng.randf_range(-88.0, -52.0)
		var z := rng.randf_range(-16.0, 20.0)
		if _blocked(avoid, x, z):
			continue
		_tree(plants, kinds[rng.randi_range(0, kinds.size() - 1)], x, z, GROUND, rng.randf_range(3.6, 5.2), rng)
	print("VPROF   woods: groves ", (Time.get_ticks_usec() - _w0) / 1000.0); _w0 = Time.get_ticks_usec()
	# tufts of straw grass creeping out of the wood onto the sand along the clearing's edge
	for i in 300:
		var x := rng.randf_range(-84.0, 98.0)
		var z := _sand_edge(x) + rng.randf_range(-6.0, 0.8)
		if absf(x - _road_x(z)) < 1.8 or _blocked(avoid, x, z):
			continue
		_tuft(plants, rng, x, z, GROUND + 0.045)
	print("VPROF   woods: tufts ", (Time.get_ticks_usec() - _w0) / 1000.0); _w0 = Time.get_ticks_usec()
	# trees on the far east and west margins of the town, for the peripheral view
	for at in [[-30.0, 8.5, 4.4], [-29.0, 19.5, 4.0], [43.5, -2.0, 4.2], [46.0, 13.0, 4.4], [-22.0, 22.6, 4.2], [37.0, 22.6, 4.4], [-30.5, -4.5, 4.0], [41.0, -9.5, 4.2]]:
		if not _blocked(avoid, at[0], at[1]):
			_tree(plants, "palm" if absf(at[0]) > 35.0 else "tree_oak", at[0], at[1], GROUND + 0.05, at[2], rng)
	print("VPROF   woods: margins ", (Time.get_ticks_usec() - _w0) / 1000.0)


# ================================================================ the desert clearing in the north
static func _clump(x: float, z: float) -> float:
	var v := sin(x * 0.19 + 1.3) * cos(z * 0.17 - 0.4) + 0.6 * sin((x + z) * 0.13 + 2.0)
	return pow(clampf(0.5 + v * 0.35, 0.0, 1.0), 2.0)


static func _add_desert(root: Node3D, rng: RandomNumberGenerator, plants: Dictionary) -> void:
	var _d0 := Time.get_ticks_usec()
	var y := GROUND + 0.035
	# boulders: grey sandstone heaps, thick in clumps, with open sand between them
	var rocks := ["mountain_1", "mountain_4", "mountain_5", "mountain_7", "rock_big"]
	for i in 420:
		var x := rng.randf_range(-130.0, 145.0)
		var z := rng.randf_range(-210.0, -54.0)
		if z > _sand_edge(x) - 1.2:
			continue
		if absf(x - _road_x(z)) < 2.4:
			continue
		if rng.randf() > 0.05 + _clump(x, z) * 0.8:
			continue
		var far := clampf((-z - 70.0) / 110.0, 0.0, 1.0)
		_rock(plants, rocks[rng.randi_range(0, rocks.size() - 1)], x, z, y, rng.randf_range(1.4, 2.8) + far * rng.randf_range(0.0, 2.2), rng)
	print("VPROF   desert: rocks ", (Time.get_ticks_usec() - _d0) / 1000.0); _d0 = Time.get_ticks_usec()
	# cacti: the tall green kind of the north country, singly and in little groups
	for i in 190:
		var x := rng.randf_range(-110.0, 125.0)
		var z := rng.randf_range(-190.0, -58.0)
		if z > _sand_edge(x) - 0.8:
			continue
		if absf(x - _road_x(z)) < 1.9:
			continue
		if rng.randf() > 0.14 + _clump(x, z) * 0.45:
			continue
		_tree(plants, "cactus_%d" % rng.randi_range(1, 3), x, z, y, rng.randf_range(1.5, 3.0), rng)
	print("VPROF   desert: cacti ", (Time.get_ticks_usec() - _d0) / 1000.0); _d0 = Time.get_ticks_usec()
	# low scrub, dead trees and pebbles
	for i in 120:
		var x := rng.randf_range(-110.0, 125.0)
		var z := rng.randf_range(-170.0, -58.0)
		if z > _sand_edge(x) - 0.6 or absf(x - _road_x(z)) < 2.0:
			continue
		if rng.randf() > 0.3:
			continue
		_bush(plants, ["bush_2", "bush_1", "shrub_4"][rng.randi_range(0, 2)], x, z, y, rng.randf_range(0.55, 1.0), rng)
	for i in 14:
		var x := rng.randf_range(-90.0, 105.0)
		var z := rng.randf_range(-150.0, -62.0)
		if z > _sand_edge(x) - 2.5 or absf(x - _road_x(z)) < 3.0:
			continue
		_tree(plants, "dead_tree_bare" if rng.randf() < 0.6 else "dead_tree", x, z, y, rng.randf_range(2.4, 3.8), rng)
	for i in 320:
		var x := rng.randf_range(-120.0, 135.0)
		var z := rng.randf_range(-170.0, -56.0)
		if z > _sand_edge(x) - 0.4 or absf(x - _road_x(z)) < 1.5:
			continue
		if rng.randf() > 0.5:
			continue
		_rock(plants, ["rock_small", "field_rock", "stone_2", "stone_4"][rng.randi_range(0, 3)], x, z, y, rng.randf_range(0.28, 0.62), rng)
	print("VPROF   desert: scrub/dead/pebbles ", (Time.get_ticks_usec() - _d0) / 1000.0); _d0 = Time.get_ticks_usec()
	# straw-coloured tufts of dry grass in drifts over the sand, thinning far out
	for i in 1000:
		var far := rng.randf()
		var z := lerpf(-57.0, -170.0, far * far)
		var x := rng.randf_range(-120.0, 135.0)
		if z > _sand_edge(x) + 1.2 or absf(x - _road_x(z)) < 1.5:
			continue
		if rng.randf() > 0.75 - far * 0.45:
			continue
		_tuft(plants, rng, x, z, y)
	print("VPROF   desert: tufts ", (Time.get_ticks_usec() - _d0) / 1000.0); _d0 = Time.get_ticks_usec()
	# hand-placed accents in the near clearing so it reads at a glance: tall saguaros in little groups, and rock heaps
	for at in [[1.0, -72.0, 3.0], [-11.0, -68.0, 2.6], [20.5, -70.0, 3.2], [26.0, -82.0, 2.6], [-18.0, -86.0, 3.0],
			[38.0, -78.0, 2.8], [46.0, -98.0, 3.0], [10.0, -88.0, 2.6], [-3.0, -102.0, 3.0], [31.0, -108.0, 2.8]]:
		for j in rng.randi_range(2, 4):
			var cx := float(at[0]) + rng.randf_range(-2.6, 2.6)
			var cz := float(at[1]) + rng.randf_range(-2.2, 2.2)
			if cz > _sand_edge(cx) - 1.0 or absf(cx - _road_x(cz)) < 2.0:
				continue
			_tree(plants, "cactus_%d" % rng.randi_range(1, 3), cx, cz, y, float(at[2]) * rng.randf_range(0.75, 1.15), rng)
	for at in [[-22.0, -80.0, 8.0], [17.0, -78.0, 6.0], [34.0, -70.0, 7.0], [-8.0, -96.0, 9.0], [42.0, -102.0, 9.0], [-34.0, -100.0, 10.0]]:
		for j in rng.randi_range(3, 5):
			var bx := float(at[0]) + rng.randf_range(-3.2, 3.2)
			var bz := float(at[1]) + rng.randf_range(-2.6, 2.6)
			if bz > _sand_edge(bx) - 1.5 or absf(bx - _road_x(bz)) < 2.4:
				continue
			_rock(plants, rocks[rng.randi_range(0, rocks.size() - 1)], bx, bz, y, rng.randf_range(1.5, 2.6) + float(j) * 0.25, rng)
	print("VPROF   desert: accents ", (Time.get_ticks_usec() - _d0) / 1000.0)


# ================================================================ distant banded mesas
static func _mesa_mat(tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = VT.texture("cliff_sandstone")
	m.albedo_color = tint
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 1.0
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.09, 0.09, 0.09)
	return m


static func _mesa(root: Node3D, mat: Material, x: float, z: float, r: float, tall: float, tiers: int, rng: RandomNumberGenerator) -> void:
	var turn := rng.randf() * TAU
	var stretch := Vector3(rng.randf_range(1.0, 1.7), 1.0, rng.randf_range(0.8, 1.1))
	var base := GROUND - 1.0
	var top := base
	for tier in tiers:
		var cyl := CylinderMesh.new()
		cyl.radial_segments = rng.randi_range(6, 8)
		cyl.rings = 1
		cyl.cap_bottom = false
		cyl.bottom_radius = r if tier == 0 else r * rng.randf_range(0.45, 0.65)
		cyl.top_radius = cyl.bottom_radius * rng.randf_range(0.8, 0.92)
		cyl.height = tall if tier == 0 else tall * rng.randf_range(0.35, 0.6)
		var mi := MeshInstance3D.new()
		mi.mesh = cyl
		mi.material_override = mat
		var shift := Vector3(rng.randf_range(-0.22, 0.22) * r, 0, rng.randf_range(-0.22, 0.22) * r) if tier > 0 else Vector3.ZERO
		mi.position = Vector3(x, top + cyl.height * 0.5, z) + shift
		mi.rotation.y = turn
		mi.scale = stretch
		root.add_child(mi)
		top += cyl.height


static func _add_mesas(root: Node3D, rng: RandomNumberGenerator) -> void:
	var near := _mesa_mat(Color("#cb7048"))
	var far := _mesa_mat(Color("#dfa878"))
	# the first rank of buttes and mesas past the clearing: warm orange banded rock
	var rank := [[-38.0, -134.0, 17.0, 8.0, 2], [48.0, -148.0, 15.0, 10.0, 2], [-10.0, -122.0, 6.0, 11.0, 1],
		[74.0, -130.0, 9.0, 12.0, 2], [-66.0, -158.0, 20.0, 9.0, 2], [20.0, -176.0, 8.0, 13.0, 2],
		[104.0, -172.0, 18.0, 10.0, 1], [-98.0, -128.0, 14.0, 8.0, 1], [136.0, -152.0, 13.0, 9.0, 2],
		[-122.0, -186.0, 22.0, 9.0, 1], [66.0, -100.0, 5.0, 8.0, 1], [-58.0, -104.0, 5.5, 9.0, 1]]
	for m in rank:
		_mesa(root, near, m[0], m[1], m[2], m[3], m[4], rng)
	# low sandstone ledges standing in the clearing's sides, like the canyon country's first steps
	var ledges := [[-34.0, -86.0, 7.5, 3.4, 2], [36.0, -92.0, 8.0, 4.0, 2], [-56.0, -112.0, 10.0, 5.0, 2],
		[64.0, -116.0, 9.0, 5.2, 2], [30.0, -66.0, 4.2, 2.4, 1], [-22.0, -68.0, 4.6, 2.6, 1]]
	for m in ledges:
		_mesa(root, near, m[0], m[1], m[2], m[3], m[4], rng)
	# the far ranks sinking into the haze: big flat-topped mesas on the horizon, and low hills at the sides
	var distant := [[-150.0, -280.0, 55.0, 13.0, 2], [-55.0, -302.0, 42.0, 10.0, 1], [35.0, -292.0, 48.0, 15.0, 2],
		[120.0, -312.0, 60.0, 12.0, 1], [212.0, -282.0, 40.0, 10.0, 2], [-242.0, -270.0, 45.0, 9.0, 1],
		[-10.0, -336.0, 80.0, 17.0, 2], [92.0, -256.0, 16.0, 13.0, 2], [-112.0, -238.0, 24.0, 10.0, 2],
		[172.0, -236.0, 22.0, 11.0, 2], [-190.0, -200.0, 18.0, 9.0, 1], [-168.0, -96.0, 16.0, 8.0, 2],
		[-176.0, -34.0, 15.0, 7.0, 1], [188.0, -92.0, 16.0, 8.0, 2], [164.0, -30.0, 13.0, 7.0, 1],
		[128.0, 26.0, 12.0, 6.0, 1], [-132.0, 22.0, 12.0, 6.0, 1]]
	for m in distant:
		_mesa(root, far, m[0], m[1], m[2], m[3], m[4], rng)


# ================================================================ multi-mesh plants and rocks
static func _mesh_for(key: String) -> Mesh:
	if key.begins_with("flowers_"):
		return VP.flowers(int(key.trim_prefix("flowers_")))
	if key.begins_with("dry_grass_"):
		return VA.dry_grass(int(key.trim_prefix("dry_grass_")))
	return VA.mesh(key)


static func _multimesh(root: Node3D, mesh: Mesh, xforms: Array, cull := 0.0) -> MultiMeshInstance3D:
	if xforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.extra_cull_margin = cull
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


static func _flush_plants(root: Node3D, plants: Dictionary) -> void:
	for key in plants:
		var name := String(key)
		var margin := 0.0
		if name.begins_with("tree_") or name.begins_with("palm") or name.begins_with("cactus_") or name.begins_with("shrub_") \
				or name.begins_with("bush_") or name.begins_with("flowers_") or name.begins_with("dry_grass_"):
			margin = VA.WIND_CULL_MARGIN
		_multimesh(root, _mesh_for(name), plants[key], margin)
