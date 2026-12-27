extends RefCounted
## Small low-poly props: grass tufts, flowers, eggs, crystal shards, item sacks, field obstacles and the wordless
## shop signs. Most are drawn with the voxel-style Grid of lowpoly_mesher.gd, which turns the shapes into polygons;
## grass and flowers are cut-out cards and the shop icons a pixel-art texture, the way PS1 games drew them.

const VM = preload("res://scripts/gfx/lowpoly_mesher.gd")
const MeshStore = preload("res://scripts/gfx/mesh_store.gd")
const VS := 0.0625

static var _cache := {}


static func _cached(key: String, maker: Callable) -> ArrayMesh:
	if not _cache.has(key):
		# (read back from disk where baked: mesh_store.gd)
		_cache[key] = MeshStore.fetch("props", key, maker)
	return _cache[key]


# ---------------------------------------------------------------- cut-out cards
## A see-through painted texture on crossed upright cards (grass, flowers): `planes` cards turned evenly around the
## middle, `w` wide and `h` tall, standing on y = 0. The small painting is enlarged with a soft filter first, so blades
## and petals get smooth, rounded edges rather than steps.
static func _cards(img: Image, planes: int, w: float, h: float, tint := Color.WHITE) -> ArrayMesh:
	if img.get_width() < 64:
		img.resize(img.get_width() * 4, img.get_height() * 4, Image.INTERPOLATE_CUBIC)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.albedo_color = tint
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	for p in planes:
		var ang := PI * float(p) / planes + 0.3
		var d := Vector3(cos(ang), 0, sin(ang)) * (w / 2.0)
		var a := -d
		var b := d
		var quad := [[a, Vector2(0, 1)], [b, Vector2(1, 1)], [b + Vector3(0, h, 0), Vector2(1, 0)], [a + Vector3(0, h, 0), Vector2(0, 0)]]
		for k in [0, 1, 2, 0, 2, 3]:
			verts.append(quad[k][0])
			uvs.append(quad[k][1])
			# lit as if facing up, so a card looks the same from both sides and matches the ground under it
			normals.append(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, m)
	return mesh


# ---------------------------------------------------------------- plants
## lily_pad.gdshader moves a leaf by at most (1 + 0.45) * 0.045 = 0.06525 world units.
## Its shader cancels instance scale, so pad batches need this margin after their transforms.
const LILY_SWELL_BOUND := 0.07

## A softly domed floating leaf: rounded rim, open notch and quiet painted veins, all one cached mesh.
static func lily_pad() -> ArrayMesh:
	return _cached("lily_pad", func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var centre := Vector3(0.035, 0.038, 0.0)
		var leaf := Color("#6b963f")
		var rim := Color("#4e7838")
		var points: Array[Vector3] = []
		for i in 41:
			var angle := lerpf(0.24, TAU - 0.24, float(i) / 40.0)
			var radius := 0.45 * (1.0 + 0.025 * sin(angle * 3.0))
			points.append(Vector3(cos(angle) * radius, 0.012, sin(angle) * radius * 0.92))
		var triangle := func(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color):
			for v in [[a, ca], [b, cb], [c, cc]]:
				st.set_normal(Vector3.UP)
				st.set_color((v[1] as Color).srgb_to_linear())
				st.add_vertex(v[0])
		for i in 40:
			var a := points[i]
			var b := points[i + 1]
			triangle.call(centre, a, b, leaf.lightened(0.12), leaf, leaf)
			triangle.call(a, a - Vector3.UP * 0.022, b, rim, rim, rim)
			triangle.call(b, a - Vector3.UP * 0.022, b - Vector3.UP * 0.022, rim, rim, rim)
		for end in [points[0], points[-1]]:
			triangle.call(centre, end, end - Vector3.UP * 0.022, rim, rim, rim)
			triangle.call(centre, end - Vector3.UP * 0.022, centre - Vector3.UP * 0.022, rim, rim, rim)
		for angle in [0.65, 1.7, 2.8, 3.9, 5.1, 5.65]:
			var along := Vector3(cos(angle), 0.0, sin(angle) * 0.92)
			var across := Vector3(-sin(angle), 0.0, cos(angle)) * 0.004
			var start := centre + along * 0.03 + Vector3.UP * 0.006
			var tip := centre.lerp(Vector3(along.x * 0.45, 0.012, along.z * 0.45), 0.82) + Vector3.UP * 0.006
			triangle.call(start - across, start + across, tip, leaf.lightened(0.18), leaf.lightened(0.18), leaf.lightened(0.05))
		var mesh := st.commit()
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://scripts/gfx/lily_pad.gdshader")
		mesh.surface_set_material(0, mat)
		return mesh)


## A patch of flowers: blooms painted on a card lying just above the ground (the camera looks down on them), with
## a few short upright cards of stems and blooms among them for depth.
static func flowers(variant: int) -> ArrayMesh:
	return _cached("flowers:%d" % variant, func():
		var petals := [Color("#ff5a6a"), Color("#ffe060"), Color("#ffffff"), Color("#a080ff"), Color("#ff9a3a")]
		var rng := RandomNumberGenerator.new()
		rng.seed = variant * 313
		var green := Color("#4a8a3a")
		var flat := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		flat.fill(Color(green, 0.0))
		# four or five round-petalled blooms, each about a sixth of a tile across
		var spots := [Vector2(26, 26), Vector2(90, 32), Vector2(58, 64), Vector2(26, 96), Vector2(96, 96)]
		for i in spots.size():
			if i == 4 and variant % 2 == 0:
				continue
			var at: Vector2 = spots[i] + Vector2(rng.randi_range(-6, 6), rng.randi_range(-6, 6))
			_bloom(flat, at, 14.0, petals[rng.randi_range(0, petals.size() - 1)])
		var up := Image.create(128, 64, false, Image.FORMAT_RGBA8)
		up.fill(Color(green, 0.0))
		for i in 3:
			var x := rng.randi_range(18, 110)
			var top := rng.randi_range(16, 34)
			for y in range(top, 64):
				for dx in range(-2, 2):
					up.set_pixel(x + dx, y, green)
			_bloom(up, Vector2(x, top), 8.0, petals[rng.randi_range(0, petals.size() - 1)])
		var mesh := _cards(up, 2, 0.7, 0.22)
		var lying := _cards(flat, 1, 0.95, 0.95)
		# turn the second card flat: it lies 2 cm above the ground
		var arrays := lying.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var axis := Vector3(cos(0.3), 0, sin(0.3))
		for i in verts.size():
			var v := verts[i]
			verts[i] = Vector3(v.x, 0.02, v.z) + axis.cross(Vector3.UP) * (v.y - 0.475)
		arrays[Mesh.ARRAY_VERTEX] = verts
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(1, lying.surface_get_material(0))
		return mesh)


## One flower seen from above: five round petals about `c`, `r` pixels out, and a yellow heart.
static func _bloom(img: Image, c: Vector2, r: float, col: Color) -> void:
	var discs := []
	for i in 5:
		discs.append([c + Vector2.from_angle(i * TAU / 5.0 - PI / 2.0) * r * 0.55, r * 0.5, col])
	discs.append([c, r * 0.36, Color("#ffd040") if col != Color("#ffe060") else Color("#e8902a")])
	for disc in discs:
		var at: Vector2 = disc[0]
		var radius: float = disc[1]
		for y in range(maxi(0, int(at.y - radius)), mini(img.get_height(), int(at.y + radius) + 2)):
			for x in range(maxi(0, int(at.x - radius)), mini(img.get_width(), int(at.x + radius) + 2)):
				var gap := Vector2(x + 0.5, y + 0.5).distance_to(at)
				if gap <= radius:
					var shade: Color = disc[2]
					img.set_pixel(x, y, shade.darkened(0.14) if gap > radius - 1.6 else shade)


static func bush(base_hex: String, variant: int) -> ArrayMesh:
	return _cached("bush:%s:%d" % [base_hex, variant], func():
		var g := VM.Grid.new(16, 13, 16)
		var base := Color(base_hex)
		var a := g.add_color(base)
		var b := g.add_color(base.darkened(0.2))
		var c := g.add_color(base.lightened(0.18))
		var rng := RandomNumberGenerator.new()
		rng.seed = variant * 71 + base_hex.hash()
		for i in 6:
			var p := Vector3(rng.randf_range(4, 12), rng.randf_range(3, 7), rng.randf_range(4, 12))
			g.ellipsoid(p, Vector3(rng.randf_range(3, 5), rng.randf_range(3, 5), rng.randf_range(3, 5)), [a, b][i % 2])
		g.paint_if(c, a, func(x, y, z): return (x / 2 * 7 + y / 2 * 3 + z / 2 * 5) % 7 == 0)
		return VM.build(g, VS))


## Low-poly cacti: 0 a saguaro with two arms, 1 a saguaro with one, 2 a barrel cactus in flower.
static func cactus(variant: int) -> ArrayMesh:
	return _cached("cactus:%d" % variant, func():
		var g := VM.Grid.new(20, 34, 20)
		var green := g.add_color(Color("#5aa046"))
		var dark := g.add_color(Color("#3f7e34"))
		var ribs := func(x, y, z): return (x + z) % 3 == 0
		if variant == 2:
			g.ellipsoid(Vector3(10, 6, 10), Vector3(6.5, 6.5, 6.5), green)
			g.paint_if(dark, green, ribs)
			var bloom := g.add_color(Color("#ff6a9a"))
			g.ellipsoid(Vector3(10, 12.5, 10), Vector3(2.2, 1.2, 2.2), bloom)
			return VM.build(g, VS)
		g.capsule(Vector3(10, 0, 10), Vector3(10, 30, 10), 2.8, 2.5, green)
		var arms := [[1.0, 13.0, 21.0]] if variant == 1 else [[1.0, 11.0, 19.0], [-1.0, 16.0, 25.0]]
		for arm in arms:
			var sx: float = arm[0]
			g.capsule(Vector3(10, arm[1], 10), Vector3(10 + sx * 6.0, arm[1], 10), 1.9, 1.9, green)
			g.capsule(Vector3(10 + sx * 6.0, arm[1], 10), Vector3(10 + sx * 6.0, arm[2], 10), 1.9, 1.7, green)
		g.paint_if(dark, green, ribs)
		return VM.build(g, VS))


# ---------------------------------------------------------------- eggs, shards, sacks
const EGG_COLORS := {
	"fire": ["#e8553a", "#ffd040"], "water": ["#3f8fe0", "#e8f4ff"], "earth": ["#9a6a40", "#7fc050"],
	"air": ["#e8f4f0", "#6ad8c0"], "ghost": ["#1d1626", "#b07cff"], "legendary": ["#f0c040", "#ffffff"],
}


static func egg(kind: String, accent_hex := "") -> ArrayMesh:
	return _cached("egg:%s:%s" % [kind, accent_hex], func():
		var g := VM.Grid.new(10, 13, 10)
		var cols: Array = EGG_COLORS.get(kind, EGG_COLORS["earth"])
		var shell := g.add_color(Color(cols[0]))
		var spot_glow: bool = kind in ["ghost", "legendary"]
		var spot := g.add_color(Color(accent_hex) if accent_hex != "" else Color(cols[1]), spot_glow)
		g.ellipsoid(Vector3(5, 6.2, 5), Vector3(4.6, 6.2, 4.6), shell)
		g.ellipsoid(Vector3(5, 4.8, 5), Vector3(4.9, 4.8, 4.9), shell)
		var rng := RandomNumberGenerator.new()
		rng.seed = kind.hash()
		for i in 9:
			var a := rng.randf() * TAU
			var y := rng.randf_range(2.5, 10.5)
			g.ellipsoid(Vector3(5 + cos(a) * 4.4, y, 5 + sin(a) * 4.4), Vector3(1.2, 1.2, 1.2), spot, shell)
		return VM.build(g, VS * 0.9))


static func shard() -> ArrayMesh:
	return _cached("shard", func():
		var g := VM.Grid.new(10, 14, 10)
		var a := g.add_color(Color("#7af0ff"), true)
		var b := g.add_color(Color("#c8fbff"), true)
		var base := g.add_color(Color("#5a6a7a"))
		g.ellipsoid(Vector3(5, 1, 5), Vector3(4, 1.2, 4), base)
		g.capsule(Vector3(5, 1, 5), Vector3(5, 12, 5), 2.2, 0.6, a)
		g.capsule(Vector3(3, 1, 4), Vector3(1.5, 7, 3), 1.5, 0.5, a)
		g.capsule(Vector3(7, 1, 6), Vector3(8.5, 8, 7), 1.5, 0.5, a)
		g.paint_if(b, a, func(x, y, z): return (x + y) % 4 == 0)
		return VM.build(g, VS))


static func sack() -> ArrayMesh:
	return _cached("sack", func():
		var VBld = load("res://scripts/gfx/voxel_buildings.gd")
		var k = VBld.Kit.new()
		k.soft = true
		var cloth := Color("#c8503a")
		k.blob("color", Vector3(0, 0.2, 0), Vector3(0.25, 0.21, 0.25), cloth, 14, 8)
		VBld._column(k, "color", Vector3(0, 0.37, 0), 0.075, 0.08, 12, cloth)
		VBld._column(k, "color", Vector3(0, 0.39, 0), 0.092, 0.035, 12, Color("#ffe080"))
		k.blob("color", Vector3(0, 0.47, 0), Vector3(0.11, 0.055, 0.11), cloth.lightened(0.06), 12, 6)
		return k.mesh())


## A log lying along x, `length` voxels long and `r` voxels thick: a faceted bark tube with pale rings and a darker
## core on its sawn ends. Centred on X/Z, resting on y = 0, like the voxel log it replaces.
static func log_mesh(length: int, r: float) -> ArrayMesh:
	return _cached("log:%d:%s" % [length, r], func():
		var seg := 7
		var half := length * VS / 2.0
		var rad := r * VS
		var bark := [Color("#74502e"), Color("#5a3c22")]
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var cols := PackedColorArray()
		var ring := []
		for i in seg:
			var a := TAU * i / seg
			ring.append(Vector2(cos(a), sin(a)))
		var add := func(p: Vector3, n: Vector3, c: Color) -> void:
			verts.append(p + Vector3(0, rad, 0))
			normals.append(n)
			cols.append(c)
		for i in seg:
			var o0: Vector2 = ring[i]
			var o1: Vector2 = ring[(i + 1) % seg]
			var n0 := Vector3(0, o0.x, o0.y)
			var n1 := Vector3(0, o1.x, o1.y)
			var c: Color = bark[i % 2]
			var p := [Vector3(-half, o0.x * rad, o0.y * rad), Vector3(half, o0.x * rad, o0.y * rad), Vector3(half, o1.x * rad, o1.y * rad), Vector3(-half, o1.x * rad, o1.y * rad)]
			for k in [0, 2, 1, 0, 3, 2]:
				add.call(p[k], n0 if k in [0, 1] else n1, c)
			# the sawn ends: pale growth ring round a darker heart
			for e in [-1.0, 1.0]:
				var nx := Vector3(e, 0, 0)
				var mid := Vector3(half * e, 0, 0)
				var q0 := Vector3(half * e, o0.x * rad, o0.y * rad)
				var q1 := Vector3(half * e, o1.x * rad, o1.y * rad)
				var tri := [mid, q0, q1] if e > 0 else [mid, q1, q0]
				add.call(tri[0], nx, Color("#a8783e"))
				add.call(tri[1], nx, Color("#dcb87e"))
				add.call(tri[2], nx, Color("#dcb87e"))
		# (built anticlockwise: each triangle turned round so its outside faces out, or the log draws inside out, black)
		for t in range(0, verts.size(), 3):
			var v1 := verts[t + 1]
			verts[t + 1] = verts[t + 2]
			verts[t + 2] = v1
			var n1 := normals[t + 1]
			normals[t + 1] = normals[t + 2]
			normals[t + 2] = n1
			var c1 := cols[t + 1]
			cols[t + 1] = cols[t + 2]
			cols[t + 2] = c1
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = cols
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, VM.materials()[0])
		return mesh)


static func relic(kind: String) -> ArrayMesh:
	return _cached("relic:" + kind, func():
		var g := VM.Grid.new(9, 12, 9)
		var col: String = {"sun": "#ffcf40", "moon": "#c8d8ff", "earth": "#5ad06a"}.get(kind, "#ffcf40")
		var a := g.add_color(Color(col), true)
		var stone := g.add_color(Color("#8a7a6a"))
		g.box(1, 0, 1, 7, 2, 7, stone)
		g.ellipsoid(Vector3(4.5, 6.5, 4.5), Vector3(3, 3.5, 3), a)
		return VM.build(g, VS))


static func signpost() -> ArrayMesh:
	return _cached("signpost", func():
		var VBld = load("res://scripts/gfx/voxel_buildings.gd")
		var k = VBld.Kit.new()
		k.soft = true
		VBld._column(k, "color", Vector3(0, 0, -0.01), 0.055, 0.82, 10, Color("#8a6038"))
		k.box("color", Vector3(0, 0.71, 0.05), Vector3(0.75, 0.43, 0.09), Color("#a0744a"))
		var mesh: ArrayMesh = k.mesh()
		# the board's painted face with its writing, just proud of the wood
		var face := QuadMesh.new()
		face.size = Vector2(0.69, 0.37)
		var arrays := face.get_mesh_arrays()
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in verts.size():
			verts[i] += Vector3(0, 0.71, 0.098)
		arrays[Mesh.ARRAY_VERTEX] = verts
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load("res://assets/exteriors/cove_detail/signpost.png")
		mat.roughness = 0.9
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
		return mesh)


## The town's red payphone on its post (world.gd _build_payphone): a rounded booth box under a domed hood, the
## handset hung on its side. Origin on the ground, facing +z.
static func payphone() -> ArrayMesh:
	return _cached("payphone", func():
		var VBld = load("res://scripts/gfx/voxel_buildings.gd")
		var k = VBld.Kit.new()
		k.soft = true
		var red := Color("#c22f2a")
		var dark := Color("#2e2a32")
		VBld._column(k, "color", Vector3.ZERO, 0.17, 0.05, 14, dark)
		VBld._column(k, "color", Vector3.ZERO, 0.055, 0.92, 10, dark.lightened(0.08))
		k.box("color", Vector3(0.03, 1.18, 0), Vector3(0.48, 0.6, 0.3), red)
		k.blob("color", Vector3(0.03, 1.57, 0.02), Vector3(0.34, 0.19, 0.25), red.darkened(0.12), 16, 8)
		k.box("color", Vector3(0.05, 1.28, 0.15), Vector3(0.32, 0.22, 0.04), Color("#dfe6e8"))
		k.box("color", Vector3(0.05, 1.02, 0.15), Vector3(0.3, 0.2, 0.04), dark)
		for row in 3:
			for col in 3:
				k.blob("color", Vector3(-0.02 + col * 0.07, 1.075 - row * 0.055, 0.172), Vector3.ONE * 0.019, Color("#f4ecd8"), 8, 5)
		VBld._column(k, "color", Vector3(-0.27, 1.02, 0.05), 0.032, 0.3, 10, dark)
		for y in [1.02, 1.34]:
			k.blob("color", Vector3(-0.27, y, 0.08), Vector3(0.06, 0.055, 0.07), dark, 10, 6)
		return k.mesh())


# ---------------------------------------------------------------- obstacles
## kinds: boulder, vines, driftwood, sand, dust, lava, ice, chasm, barricade, gate
static func obstacle(kind: String, variant := 0) -> ArrayMesh:
	return _cached("obst:%s:%d" % [kind, variant], func(): return _make_obstacle(kind, variant))


static func _make_obstacle(kind: String, variant: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash() + variant * 31
	match kind:
		"boulder":
			var g := VM.Grid.new(16, 15, 16)
			var a := g.add_color(Color("#8a8a86"))
			var b := g.add_color(Color("#6a6a68"))
			var crack := g.add_color(Color("#3a3a3a"))
			g.ellipsoid(Vector3(8, 6.5, 8), Vector3(7.5, 6.5, 7), a)
			g.ellipsoid(Vector3(6, 10, 7), Vector3(4.5, 4, 4.5), b)
			g.paint_if(crack, a, func(x, y, z): return absf(x - 8 - (y - 6) * 0.4) < 0.6 and z > 10)
			return VM.build(g, VS)
		"vines":
			var g := VM.Grid.new(16, 22, 10)
			var a := g.add_color(Color("#3a7a2a"))
			var b := g.add_color(Color("#5aa03a"))
			var thorn := g.add_color(Color("#c8c070"))
			var bloom := g.add_color(Color("#e85a8a"))
			for i in 14:
				var p := Vector3(rng.randf_range(0, 16), 0, rng.randf_range(2, 8))
				var q := Vector3(rng.randf_range(0, 16), rng.randf_range(10, 21), rng.randf_range(2, 8))
				g.capsule(p, q, 1.2, 0.7, a if i % 2 == 0 else b)
			g.paint_if(thorn, a, func(x, y, z): return (x * 5 + y * 3 + z) % 13 == 0)
			g.paint_if(bloom, b, func(x, y, z): return (x * 3 + y * 7 + z) % 29 == 0)
			return VM.build(g, VS)
		"driftwood":
			var g := VM.Grid.new(16, 10, 16)
			var a := g.add_color(Color("#b89a78"))
			var b := g.add_color(Color("#8a6a4a"))
			for i in 6:
				var y := 1.5 + i * 1.3
				var ang := rng.randf() * PI
				var d := Vector3(cos(ang), 0, sin(ang)) * 7.5
				g.capsule(Vector3(8, y, 8) - d, Vector3(8, y, 8) + d, 1.4, 1.2, a if i % 2 == 0 else b)
			return VM.build(g, VS)
		"sand":
			var g := VM.Grid.new(16, 9, 16)
			var a := g.add_color(Color("#e2c88a"))
			var b := g.add_color(Color("#cfb070"))
			g.ellipsoid(Vector3(8, 0, 8), Vector3(8, 8.5, 8), a)
			g.paint_if(b, a, func(x, y, z): return (x + y * 2) % 5 == 0)
			return VM.build(g, VS)
		"dust":
			# a whirl of dust: tubes winding up and out, widening like a funnel
			var g := VM.Grid.new(16, 28, 16)
			var a := g.add_color(Color("#d8b880"))
			var b := g.add_color(Color("#b89860"))
			for strand in 3:
				var prev := Vector3.ZERO
				for i in 9:
					var t := float(i) / 8.0
					var ang := t * TAU * 1.6 + strand * TAU / 3.0
					var r := 1.5 + t * 6.0
					var p := Vector3(8 + cos(ang) * r, t * 26.0, 8 + sin(ang) * r)
					if i > 0:
						g.capsule(prev, p, 0.8 + t * 1.2, 0.8 + t * 1.4, a if strand != 1 else b)
					prev = p
			return VM.build(g, VS)
		"lava":
			var g := VM.Grid.new(16, 5, 16)
			var hot := g.add_color(Color("#ff7a20"), true)
			var core := g.add_color(Color("#ffe060"), true)
			var crust := g.add_color(Color("#3a2a28"))
			g.ellipsoid(Vector3(8, 0, 8), Vector3(8, 4, 8), hot)
			g.paint_if(core, hot, func(x, y, z): return (x * 3 + z * 5) % 11 == 0)
			g.paint_if(crust, hot, func(x, y, z): return (x * 7 + z * 3 + y) % 6 == 0 and y >= 2)
			return VM.build(g, VS)
		"ice":
			var g := VM.Grid.new(16, 22, 12)
			var a := g.add_color(Color("#bfe8ff"))
			var b := g.add_color(Color("#e8f8ff"))
			var c := g.add_color(Color("#8ac8f0"))
			for i in 6:
				var x := rng.randf_range(2, 14)
				g.capsule(Vector3(x, 0, 6), Vector3(x + rng.randf_range(-2, 2), rng.randf_range(12, 21), 6 + rng.randf_range(-2, 2)), 3.2, 1.2, [a, b, c][i % 3])
			return VM.build(g, VS)
		"chasm":
			var g := VM.Grid.new(16, 3, 16)
			var post := g.add_color(Color("#6a4a30"))
			var rope := g.add_color(Color("#c8a870"))
			g.box(0, 0, 0, 1, 2, 1, post)
			g.box(14, 0, 0, 15, 2, 1, post)
			g.box(0, 0, 14, 1, 2, 15, post)
			g.box(14, 0, 14, 15, 2, 15, post)
			g.box(0, 2, 1, 0, 2, 3, rope)
			g.box(15, 2, 12, 15, 2, 14, rope)
			return VM.build(g, VS)
		"broken_bridge":
			var g := VM.Grid.new(16, 4, 16)
			var a := g.add_color(Color("#7a5a36"))
			var b := g.add_color(Color("#5a3e24"))
			for x in range(0, 16, 2):
				if (x / 2 + variant) % 3 == 1:
					continue
				var z0 := 0 if (x / 2) % 2 == 0 else 5
				g.box(x, 1, z0, x, 1 + (x / 2) % 2, z0 + 8 + (x / 4) % 3, a if (x / 2) % 2 == 0 else b)
			g.box(0, 3, 0, 6, 3, 0, b)
			g.box(11, 2, 15, 15, 2, 15, b)
			return VM.build(g, VS)
		"rope_cliff":
			# Only the rope: world.gd lays it against the existing escarpment's slope.
			var g := VM.Grid.new(16, 3, 16)
			var rope := g.add_color(Color("#c8a870"))
			g.capsule(Vector3(8, 0.6, 3), Vector3(8, 0.6, 15), 0.5, 0.5, rope)
			for z in [6, 10, 14]:
				g.ellipsoid(Vector3(8, 0.6, z), Vector3(0.85, 0.7, 0.7), rope)
			for i in 16:
				var a0 := i * TAU / 16.0
				var a1 := (i + 1) * TAU / 16.0
				g.capsule(Vector3(8 + cos(a0) * 2.7, 0.6, 3 + sin(a0) * 2.7), Vector3(8 + cos(a1) * 2.7, 0.6, 3 + sin(a1) * 2.7), 0.5, 0.5, rope)
			return VM.build(g, VS)
		"rope_ladder":
			var g := VM.Grid.new(16, 2, 16)
			var rope := g.add_color(Color("#c8a870"))
			var rung := g.add_color(Color("#8a5a32"))
			g.box(3, 0, 0, 3, 0, 15, rope)
			g.box(12, 0, 0, 12, 0, 15, rope)
			for z in range(1, 16, 3):
				g.box(3, 1, z, 12, 1, z, rung)
			return VM.build(g, VS)
		"ice_block":
			return load("res://assets/props/ice_block.res")
		"bridge":
			var g := VM.Grid.new(16, 4, 16)
			var a := g.add_color(Color("#8a6a40"))
			var b := g.add_color(Color("#6a4a2a"))
			for x in range(0, 16, 2):
				g.box(x, 1, 0, x, 2, 15, a if (x / 2) % 2 == 0 else b)
			g.box(0, 3, 0, 15, 3, 0, b)
			g.box(0, 3, 15, 15, 3, 15, b)
			return VM.build(g, VS)
		"barricade":
			var g := VM.Grid.new(16, 18, 10)
			var a := g.add_color(Color("#8a5a32"))
			var tip := g.add_color(Color("#c8b090"))
			for i in 5:
				var x := 1.5 + i * 3.2
				g.capsule(Vector3(x, 0, 2), Vector3(x + 1, 16, 7), 1.3, 0.7, a)
				g.set_v(int(x + 1), 16, 7, tip)
			g.capsule(Vector3(0, 6, 5), Vector3(15, 7, 5), 1.0, 1.0, a)
			return VM.build(g, VS)
		"gate":
			var VBld = load("res://scripts/gfx/voxel_buildings.gd")
			var k = VBld.Kit.new()
			k.soft = true
			var iron := Color("#4a4a52")
			for i in 5:
				var x := -0.4 + i * 0.2
				VBld._column(k, "color", Vector3(x, 0, 0), 0.04, 1.46, 10, iron)
				k.blob("color", Vector3(x, 1.5, 0), Vector3(0.055, 0.075, 0.055), iron, 10, 6)
			for y in [0.54, 1.41]:
				k.box("color", Vector3(0, y, 0), Vector3(0.98, 0.1, 0.11), iron.darkened(0.1))
			k.blob("color", Vector3(0, 0.93, 0.03), Vector3(0.13, 0.17, 0.09), Color("#c8a040"), 14, 8)
			return k.mesh()
	return ArrayMesh.new()


# ---------------------------------------------------------------- shop signs (no words)
## Each icon is 12x12. Letters map to the colours below; '.' shows the board.
const ICON_COLORS := {
	"r": "#d83a3a", "w": "#f4f0e8", "g": "#4ad06a", "l": "#b8ffc8", "b": "#3a6ad8", "y": "#ffd040",
	"o": "#8a5a32", "s": "#d8dce8", "h": "#c8a040", "k": "#f0c8a0", "n": "#2a2a3a", "p": "#a040c0",
	"c": "#5ad0f0", "d": "#5a3a26", "e": "#e88a3a",
}
const ICONS := {
	"center": ["............", "...rr..rr...", "...rr..rr...", ".rr......rr.", ".rr......rr.", "....rrrr....", "...rrrrrr...", "..rrrrrrrr..", "..rrrrrrrr..", "...rrrrrr...", "............", "............"],
	"apothecary": ["....oooo....", ".....ww.....", ".....ww.....", "....wggw....", "...wggggw...", "..wggggggw..", "..wglggggw..", "..wggggggw..", "..wggggggw..", "...wwwwww...", "............", "............"],
	"beast_gear": ["..bbbbbbbb..", "..bwbbbbwb..", "..bbbbbbbb..", "..bbbyybbb..", "..bbyyyybb..", "..bbbyybbb..", "...bbbbbb...", "...bbbbbb...", "....bbbb....", ".....bb.....", "............", "............"],
	"trainer_gear": ["............", "....eeee....", "....eeee....", "....eeee....", "....eeee....", "....eeeee...", "....eeeeeee.", "...eeeeeeeee", "...ddddddddd", "............", "............", "............"],
	"bookstore": ["............", "............", ".rrr....rrr.", ".rwwwrrwwwr.", ".rwnnwwnnwr.", ".rwwwwwwwwr.", ".rwnnwwnnwr.", ".rwwwwwwwwr.", ".rrrrrrrrrr.", ".....rr.....", "............", "............"],
	"arena": ["s..........s", ".s........s.", "..s......s..", "...s....s...", "....s..s....", ".....ss.....", ".....ss.....", "....s..s....", "..hhs..shh..", "...h....h...", "..h......h..", "............"],
	"cafe": ["...w..w.....", "....w..w....", "...w..w.....", "............", "..eeeeeee...", "..eeeeeeeee.", "..eeeeeee.e.", "..eeeeeeeee.", "...eeeee....", ".ddddddddd..", "............", "............"],
	"dojo": ["............", "...kkkkkk...", "..kkkkkkkk..", "..kdkdkdkk..", "..kkkkkkkk..", "..kkkkkkk...", "...kkkkkk...", "....rrrr....", "....rrrr....", "....rrrr....", "............", "............"],
	"museum": [".....ww.....", "...wwwwww...", ".wwwwwwwwww.", "............", ".w..w..w..w.", ".w..w..w..w.", ".w..w..w..w.", ".w..w..w..w.", ".w..w..w..w.", "wwwwwwwwwwww", "............", "............"],
	"music_hall": ["......wwwww.", "......wwwww.", "......w...w.", "......w...w.", "......w...w.", "......w...w.", "...wwww.wwww", "..wwwwwwwwww", "..wwww..wwww", "...ww....ww.", "............", "............"],
	"fortune": ["............", "....pppp....", "..pp....pp..", ".p..cccc..p.", "p..ccnncc..p", "p..ccnncc..p", ".p..cccc..p.", "..pp....pp..", "....pppp....", "............", "............", "............"],
	"electronics": [".......yy...", "......yy....", ".....yy.....", "....yy......", "...yyyyyy...", "......yy....", ".....yy.....", "....yy......", "...yy.......", "..yy........", "............", "............"],
	"music_shop": ["..........w.", ".........ww.", "........w.w.", "....yy..w...", "...yyyy.....", "..yyyy......", ".yyky.......", "yyyy........", "yky.........", "yy..........", "............", "............"],
	"skytower": ["............", "wwwwww......", ".wwwwwww....", "..wwwwwwww..", "...wwwwwwwww", "....wwwwwww.", ".....wwww...", "......ww....", "............", "............", "............", "............"],
}


## A shop's sign: its pixel-art icon painted on a board with a brass rim (a texture, as on the PS1), centred on its
## middle, the painted face towards +z.
static func icon(shop: String) -> ArrayMesh:
	return _cached("icon:" + shop, func():
		var painted := "res://assets/exteriors/cove_detail/plaque_%s.png" % (shop if ICONS.has(shop) else "center")
		if ResourceLoader.exists(painted):
			return _plaque(load(painted))
		var rows: Array = ICONS.get(shop, ICONS["center"])
		var img := Image.create(14, 14, false, Image.FORMAT_RGBA8)
		img.fill(Color("#c8a040"))
		img.fill_rect(Rect2i(1, 1, 12, 12), Color("#3a2618"))
		for y in 12:
			var row: String = rows[y]
			for x in 12:
				var ch := row[x]
				if ch != ".":
					img.set_pixel(x + 1, y + 1, Color(ICON_COLORS.get(ch, "#ffffff")))
		# mipmaps, nearest-sampled: sharp blocks up close, and no crawling pixels once the sign is small on screen
		img.generate_mipmaps()
		var m := StandardMaterial3D.new()
		m.albedo_texture = ImageTexture.create_from_image(img)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.roughness = 0.9
		var s := 14 * 0.042 / 2.0
		# just in front of the board's face (0.063), or the board hides the picture
		var d := 0.066
		var mesh := ArrayMesh.new()
		var front := [Vector3(-s, -s, d), Vector3(s, -s, d), Vector3(s, s, d), Vector3(-s, s, d)]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var verts := PackedVector3Array()
		var uvs := PackedVector2Array()
		for k in [0, 2, 1, 0, 3, 2]:
			verts.append(front[k])
			uvs.append(uv[k])
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		var normals := PackedVector3Array()
		normals.resize(6)
		normals.fill(Vector3(0, 0, 1))
		arrays[Mesh.ARRAY_NORMAL] = normals
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, m)
		# the board's edges and back, in the rim's brass
		var g := VM.Grid.new(14, 14, 3)
		var rim := g.add_color(Color("#a8802e"))
		g.box(0, 0, 0, 13, 13, 2, rim)
		var body := VM.build(g, 0.042, Vector3(7, 7, 1.5))
		for si in body.get_surface_count():
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body.surface_get_arrays(si))
			mesh.surface_set_material(mesh.get_surface_count() - 1, body.surface_get_material(si))
		return mesh)


## A park bench wide enough for two people to sit side by side (1.6 units: two tiles' street furniture, world.gd
## STREET_WIDE), in the shared wood (voxel_textures.gd WOOD) on the kit's plank grain like the stairs and signs: three
## seat slats at the hero's knee height, two back slats, and three frames (ends and middle) with arm rests at the ends.
## It faces +z; its back is at -z.
const BENCH_W := 1.6


## A shop's painted plaque, the same size and depth as the pixel one it replaces.
static func _plaque(texture: Texture2D) -> ArrayMesh:
	var s := 14 * 0.042 / 2.0
	var quad := QuadMesh.new()
	quad.size = Vector2(s, s) * 2.0
	quad.center_offset = Vector3(0, 0, 0.066)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, quad.get_mesh_arrays())
	var m := StandardMaterial3D.new()
	m.albedo_texture = texture
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.roughness = 0.85
	mesh.surface_set_material(0, m)
	return mesh


static func bench() -> ArrayMesh:
	return _cached("bench", func():
		var VT = load("res://scripts/gfx/voxel_textures.gd")
		var VBld = load("res://scripts/gfx/voxel_buildings.gd")
		var k = VBld.Kit.new()
		var frame: Color = VT.WOOD
		var slat: Color = VT.WOOD.lightened(0.14)
		var seat_y := 0.42
		for z in [0.15, 0.0, -0.15]:
			k.box("planks", Vector3(0, seat_y, z), Vector3(BENCH_W, 0.05, 0.13), slat)
		for y in [0.62, 0.8]:
			k.box("planks", Vector3(0, y, -0.24), Vector3(BENCH_W, 0.12, 0.05), slat)
		for x in [-BENCH_W / 2.0 + 0.1, 0.0, BENCH_W / 2.0 - 0.1]:
			var end: bool = x != 0.0
			# front leg, back post (up to the top back slat), and the rail under the seat joining them
			k.box("wood_beam_v", Vector3(x, (seat_y - 0.025) / 2.0, 0.17), Vector3(0.08, seat_y - 0.025, 0.08), frame)
			k.box("wood_beam_v", Vector3(x, 0.44, -0.2), Vector3(0.08, 0.88, 0.08), frame)
			k.box("planks", Vector3(x, seat_y - 0.06, -0.01), Vector3(0.08, 0.07, 0.42), frame)
			if end:
				# an arm rest on a short post above the front leg
				k.box("wood_beam_v", Vector3(x, seat_y + 0.1, 0.17), Vector3(0.07, 0.2, 0.07), frame)
				k.box("planks", Vector3(x, seat_y + 0.22, -0.02), Vector3(0.1, 0.05, 0.5), slat)
		return k.mesh())
