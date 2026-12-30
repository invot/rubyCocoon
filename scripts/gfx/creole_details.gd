extends RefCounted
## The cosy trimmings on Bellerive's French Quarter (creole_builder.gd): lace ironwork, flowers, bougainvillea, pots,
## lanterns, shop windows full of goods, scalloped awnings, fanlights and the odd sleeping cat. Everything draws into the
## building's own VBld.Kit, so a house stays one mesh. A front faces +z.

const VBld = preload("res://scripts/gfx/voxel_buildings.gd")

const TRIM := Color("#f8f2e4")
const LEAF := Color("#4f9a3e")
const BARK := Color("#7a5a3a")
const CLAY := Color("#c8704a")
const BLOOMS: Array[Color] = [Color("#f27aa8"), Color("#e04a94"), Color("#ff8068"), Color("#ffd24a"), Color("#fff2e6"), Color("#a878e0")]
const BOUGAINVILLEA: Array[Color] = [Color("#e8388c"), Color("#f4569e"), Color("#cc2a7c")]
const CATS: Array[Color] = [Color("#e8964a"), Color("#8a8e98"), Color("#3a3438"), Color("#f4ead8")]
const WARM := Color("#ffdc92")


static func pick(list: Array, rng: RandomNumberGenerator) -> Color:
	return list[rng.randi_range(0, list.size() - 1)]


# ---------------------------------------------------------------- ironwork
## A turned cast-iron column from the ground to `top`.
static func post(k: VBld.Kit, x: float, z: float, top: float, iron: Color) -> void:
	k.box("color", Vector3(x, 0.09, z), Vector3(0.14, 0.18, 0.14), iron)
	VBld._column(k, "color", Vector3(x, 0.18, z), 0.038, top - 0.18, 6, iron)
	for y: float in [0.2, 0.95, top - 0.3]:
		VBld._column(k, "color", Vector3(x, y, z), 0.062, 0.05, 6, iron.lightened(0.08))


## The lace frieze between two posts, hung from a beam at y: spindles over a rail, and a curled bracket each end.
static func lace(k: VBld.Kit, x0: float, x1: float, y: float, z: float, iron: Color) -> void:
	var span := x1 - x0
	if span < 0.4:
		return
	VBld._beam(k, "color", Vector3(x0, y - 0.17, z), Vector3(x1, y - 0.17, z), 0.025, iron)
	var n := maxi(1, int(span / 0.14))
	for i in range(1, n):
		var x := x0 + span * i / n
		k.box("color", Vector3(x, y - 0.085, z), Vector3(0.018, 0.17, 0.018), iron)
		if i % 2 == 0:
			k.box("color", Vector3(x, y - 0.205, z), Vector3(0.034, 0.05, 0.02), iron)
	var reach := minf(0.46, span * 0.34)
	for end: Array in [[x0, 1.0], [x1, -1.0]]:
		var ex: float = end[0]
		var way: float = end[1]
		var last := Vector3(ex, y - 0.17 - reach, z)
		for i in range(1, 6):
			var t := PI / 2.0 * i / 5.0
			var p := Vector3(ex + way * reach * (1.0 - cos(t)), y - 0.17 - reach + reach * sin(t), z)
			VBld._beam(k, "color", last, p, 0.028, iron)
			last = p
		k.ring("color", Vector3(ex + way * reach * 0.3, y - 0.17 - reach * 0.3, z), reach * 0.17, 0.012, [iron], 10)


# ---------------------------------------------------------------- plants
static func flower(k: VBld.Kit, p: Vector3, col: Color, r := 0.055) -> void:
	k.blob("color", p, Vector3(r, r * 0.8, r), col, 6, 4)


static func leaves(k: VBld.Kit, p: Vector3, r: float, shade := 0.0) -> void:
	k.blob("leaf", p, Vector3(r, r * 0.7, r * 0.85), LEAF.darkened(shade), 7, 4)


## A painted planter `length` long at c (its middle), heaped with blooms and trailing over its front.
static func planter(k: VBld.Kit, c: Vector3, length: float, box_col: Color, rng: RandomNumberGenerator) -> void:
	k.box("color", c, Vector3(length, 0.13, 0.14), box_col)
	k.box("color", c + Vector3(0, 0.055, 0.01), Vector3(length + 0.04, 0.035, 0.16), TRIM)
	var one := pick(BLOOMS, rng)
	var two := pick(BLOOMS, rng)
	var n := maxi(2, int(length / 0.13))
	for i in n:
		var x := -length / 2.0 + length * (i + 0.5) / n
		leaves(k, c + Vector3(x, 0.1, 0.0), 0.085, 0.08 * (i % 2))
		flower(k, c + Vector3(x + rng.randf_range(-0.03, 0.03), 0.15 + rng.randf_range(0.0, 0.05), 0.045), one if i % 3 else two)
		if i % 2 == 0:
			flower(k, c + Vector3(x + 0.05, 0.19, -0.02), two, 0.045)
		if i % 3 == 1:
			leaves(k, c + Vector3(x, -0.06, 0.09), 0.045, 0.1)
			leaves(k, c + Vector3(x + 0.02, -0.14, 0.09), 0.035, 0.15)


## A basket of flowers or ferns on a chain, hung at p (its bowl).
static func basket(k: VBld.Kit, p: Vector3, iron: Color, rng: RandomNumberGenerator) -> void:
	k.box("color", p + Vector3(0, 0.27, 0), Vector3(0.014, 0.34, 0.014), iron)
	k.blob("color", p, Vector3(0.14, 0.09, 0.14), CLAY, 8, 4)
	var bloom := pick(BLOOMS, rng)
	var flowering := rng.randf() < 0.6
	for i in 7:
		var a := TAU * i / 7.0
		var at := p + Vector3(cos(a) * 0.15, 0.07 - 0.05 * (i % 2), sin(a) * 0.11)
		leaves(k, at, 0.1, 0.06 * (i % 3))
		if flowering:
			flower(k, at + Vector3(cos(a) * 0.05, 0.05, sin(a) * 0.04), bloom)
		if i % 2 == 0:
			k.blob("leaf", p + Vector3(cos(a) * 0.19, -0.09, sin(a) * 0.13), Vector3(0.045, 0.11, 0.045), LEAF.darkened(0.16), 6, 4)
	leaves(k, p + Vector3(0, 0.17, 0), 0.13, -0.0)
	if flowering:
		flower(k, p + Vector3(0.03, 0.26, 0.04), bloom, 0.065)


## Bougainvillea climbing from a tub at (x, z) up to y `top`, then tumbling along the front toward `way` (-1 or 1).
static func bougainvillea(k: VBld.Kit, x: float, z: float, top: float, way: float, rng: RandomNumberGenerator) -> void:
	k.box("color", Vector3(x, 0.16, z), Vector3(0.3, 0.32, 0.24), Color("#3f7a78"))
	k.box("color", Vector3(x, 0.33, z), Vector3(0.34, 0.05, 0.28), TRIM)
	var bloom := pick(BOUGAINVILLEA, rng)
	var last := Vector3(x, 0.3, z)
	var y := 0.3
	var i := 0
	while y < top:
		y = minf(top, y + 0.22)
		var p := Vector3(x + sin(y * 4.6) * 0.075, y, z + cos(y * 4.6) * 0.05)
		VBld._beam(k, "color", last, p, 0.035, BARK)
		last = p
		var high := y / top
		if i % 2 == 0 or high > 0.6:
			var side := 1.0 if i % 4 < 2 else -1.0
			var at := p + Vector3(side * 0.09, 0.02, 0.04)
			leaves(k, at, 0.08 + high * 0.05, 0.05 * (i % 3))
			if high > 0.35 or i % 3 == 0:
				for f in 2 + int(high * 3.0):
					flower(k, at + Vector3(rng.randf_range(-0.11, 0.11), rng.randf_range(-0.08, 0.1), rng.randf_range(0.02, 0.09)), bloom, 0.042)
		i += 1
	var reach := rng.randf_range(1.0, 1.6)
	for j in 9:
		var t := j / 8.0
		var at := Vector3(x + way * reach * t, top - 0.02 - sin(t * PI * 2.2) * 0.07 - t * 0.14, z + 0.03)
		leaves(k, at, 0.13 - t * 0.05, 0.05 * (j % 3))
		for f in 4 - int(t * 2.5):
			flower(k, at + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.16, 0.08), rng.randf_range(0.05, 0.11)), bloom, 0.045)


## A terracotta pot at p: 0 a clipped ball, 1 a heap of flowers, 2 a little tiered tree.
static func pot(k: VBld.Kit, p: Vector3, kind: int, rng: RandomNumberGenerator) -> void:
	k.box("color", p + Vector3(0, 0.12, 0), Vector3(0.22, 0.24, 0.2), CLAY)
	k.box("color", p + Vector3(0, 0.25, 0), Vector3(0.27, 0.06, 0.24), CLAY.lightened(0.1))
	match kind:
		0:
			k.box("color", p + Vector3(0, 0.36, 0), Vector3(0.04, 0.16, 0.04), BARK)
			k.blob("leaf", p + Vector3(0, 0.55, 0), Vector3(0.17, 0.17, 0.15), LEAF, 10, 6)
		1:
			var bloom := pick(BLOOMS, rng)
			leaves(k, p + Vector3(0, 0.34, 0), 0.16)
			for i in 6:
				var a := TAU * i / 6.0
				flower(k, p + Vector3(cos(a) * 0.1, 0.42 + 0.03 * (i % 2), sin(a) * 0.08), bloom)
			flower(k, p + Vector3(0, 0.49, 0), bloom, 0.065)
		_:
			k.box("color", p + Vector3(0, 0.5, 0), Vector3(0.035, 0.46, 0.035), BARK)
			for i in 3:
				k.blob("leaf", p + Vector3(0, 0.36 + i * 0.2, 0), Vector3(0.17 - i * 0.04, 0.085, 0.14 - i * 0.03), LEAF.darkened(0.1 - i * 0.05), 8, 4)


# ---------------------------------------------------------------- little things
## A cat curled up asleep at p, its head toward `way`.
static func cat(k: VBld.Kit, p: Vector3, way: float, col: Color) -> void:
	k.blob("color", p + Vector3(0, 0.075, 0), Vector3(0.16, 0.09, 0.11), col, 10, 6)
	var head := p + Vector3(way * 0.14, 0.1, 0.045)
	k.blob("color", head, Vector3(0.085, 0.075, 0.075), col, 10, 6)
	for side: float in [-0.042, 0.042]:
		var ear := head + Vector3(side, 0.052, 0)
		k.poly("color", [ear + Vector3(-0.03, 0, 0.02), ear + Vector3(0.03, 0, 0.02), ear + Vector3(side * 0.2, 0.062, 0.01)], Vector3.BACK, col.darkened(0.12))
		k.box("color", head + Vector3(side * 0.85, 0.008, 0.074), Vector3(0.028, 0.008, 0.006), Color("#2a2024"))
	k.blob("color", head + Vector3(0, -0.02, 0.07), Vector3(0.016, 0.012, 0.012), Color("#e88a8a"), 5, 3)
	var last := p + Vector3(-way * 0.14, 0.06, 0)
	for i in range(1, 6):
		var t := i / 5.0
		var q := p + Vector3(-way * 0.14 + way * 0.2 * t, 0.04, sin(t * PI) * 0.08 + 0.08 * t)
		VBld._beam(k, "color", last, q, 0.035, col.darkened(0.1))
		last = q


## A lantern on a scrolled arm out from the wall at p.
static func lantern(k: VBld.Kit, p: Vector3, iron: Color) -> void:
	k.box("color", p + Vector3(0, 0.17, 0.02), Vector3(0.09, 0.14, 0.03), iron)
	VBld._beam(k, "color", p + Vector3(0, 0.2, 0.02), p + Vector3(0, 0.16, 0.16), 0.025, iron)
	var c := p + Vector3(0, -0.02, 0.16)
	k.box("glow", c, Vector3(0.13, 0.19, 0.13), WARM)
	for dx: float in [-0.068, 0.068]:
		k.box("color", c + Vector3(dx, 0, 0.068), Vector3(0.018, 0.21, 0.018), iron)
	k.box("color", c + Vector3(0, -0.11, 0), Vector3(0.1, 0.035, 0.1), iron)
	k.box("color", c + Vector3(0, 0.115, 0), Vector3(0.2, 0.04, 0.2), iron)
	k.blob("color", c + Vector3(0, 0.145, 0), Vector3(0.07, 0.05, 0.07), iron, 6, 4)


## A chalk sandwich board on the pavement, facing the street.
static func chalkboard(k: VBld.Kit, p: Vector3, accent: Color) -> void:
	var tilt := Vector3(0, 0.62, -0.13)
	var face := [p + Vector3(-0.2, 0.03, 0.13), p + Vector3(0.2, 0.03, 0.13), p + Vector3(0.2, 0.03, 0.13) + tilt, p + Vector3(-0.2, 0.03, 0.13) + tilt]
	var n := Vector3(0, 0.21, 1.0)
	k.poly("color", face, n, Color("#c89a64"))
	var inset := [face[0].lerp(face[2], 0.07), face[1].lerp(face[3], 0.07), face[2].lerp(face[0], 0.07), face[3].lerp(face[1], 0.07)]
	for i in 4:
		inset[i] += n * 0.008
	k.poly("color", inset, n, Color("#33463c"))
	for line: Array in [[0.72, 0.62, TRIM], [0.54, 0.8, accent.lightened(0.35)], [0.38, 0.5, TRIM], [0.24, 0.66, TRIM]]:
		var mid: Vector3 = p + Vector3(0, 0.03, 0.13) + tilt * float(line[0]) + n * 0.022
		k.box("color", mid, Vector3(0.36 * float(line[1]), 0.022, 0.008), line[2])
	for sx: float in [-0.19, 0.19]:
		VBld._beam(k, "color", p + Vector3(sx, 0.0, -0.13), p + Vector3(sx, 0.64, 0.0), 0.03, Color("#a87c50"))


## A little iron table and two chairs, centred at c on whatever it stands on.
static func bistro(k: VBld.Kit, c: Vector3, iron: Color, rng: RandomNumberGenerator) -> void:
	VBld._column(k, "color", c, 0.028, 0.5, 6, iron)
	k.blob("color", c + Vector3(0, 0.51, 0), Vector3(0.21, 0.028, 0.21), TRIM, 14, 4)
	k.blob("color", c + Vector3(0.05, 0.57, 0), Vector3(0.042, 0.05, 0.042), pick(BLOOMS, rng), 7, 4)
	k.blob("color", c + Vector3(-0.07, 0.55, 0.03), Vector3(0.035, 0.028, 0.035), Color("#f8f4ee"), 7, 4)
	for side: float in [-1.0, 1.0]:
		var s := c + Vector3(side * 0.37, 0, 0)
		k.box("color", s + Vector3(0, 0.3, 0), Vector3(0.24, 0.035, 0.24), iron)
		for dx: float in [-0.09, 0.09]:
			for dz: float in [-0.09, 0.09]:
				k.box("color", s + Vector3(dx, 0.15, dz), Vector3(0.022, 0.3, 0.022), iron)
			k.box("color", s + Vector3(side * 0.11, 0.45, dx), Vector3(0.022, 0.3, 0.022), iron)
		k.box("color", s + Vector3(side * 0.11, 0.6, 0), Vector3(0.028, 0.05, 0.22), iron)


## Half-round scallops hanging from the line y, from x0 to x1.
static func scallops(k: VBld.Kit, x0: float, x1: float, y: float, z: float, r: float, colours: Array) -> void:
	var n := maxi(1, int(round((x1 - x0) / (r * 2.0))))
	var rr := (x1 - x0) / (n * 2.0)
	for i in n:
		var c := Vector3(x0 + rr * (2 * i + 1), y, z)
		var col: Color = colours[i % colours.size()]
		for j in 6:
			var a := PI + PI * j / 6.0
			var b := PI + PI * (j + 1) / 6.0
			k.poly("color", [c, c + Vector3(cos(a) * rr, sin(a) * r, 0), c + Vector3(cos(b) * rr, sin(b) * r, 0)], Vector3.BACK, col)


## A striped awning with a rounded back and a scalloped edge, from the wall at (y, zf) out `depth` and 0.26 down.
static func awning(k: VBld.Kit, x0: float, x1: float, y: float, zf: float, depth: float, brand: Color) -> void:
	var drop := 0.26
	var steps := 5
	var n := maxi(1, int(round((x1 - x0) / 0.32)))
	var w := (x1 - x0) / n
	var at := func(t: float) -> Vector2:
		return Vector2(zf + depth * sin(t * PI / 2.0), y - drop * (1.0 - cos(t * PI / 2.0)))
	for i in n:
		var col := brand if i % 2 == 0 else TRIM
		for s in steps:
			var p: Vector2 = at.call(float(s) / steps)
			var q: Vector2 = at.call(float(s + 1) / steps)
			var normal := Vector3(0, q.x - p.x, p.y - q.y)
			k.poly("color", [Vector3(x0 + i * w, p.y, p.x), Vector3(x0 + (i + 1) * w, p.y, p.x), Vector3(x0 + (i + 1) * w, q.y, q.x), Vector3(x0 + i * w, q.y, q.x)], normal, col)
			k.poly("color", [Vector3(x0 + i * w, p.y - 0.012, p.x), Vector3(x0 + (i + 1) * w, p.y - 0.012, p.x), Vector3(x0 + (i + 1) * w, q.y - 0.012, q.x), Vector3(x0 + i * w, q.y - 0.012, q.x)], -normal, col.darkened(0.25))
	var edge: Vector2 = at.call(1.0)
	scallops(k, x0, x1, edge.y, edge.x, w / 2.0, [brand, TRIM])
	for side: Array in [[x0, Vector3.LEFT], [x1, Vector3.RIGHT]]:
		for s in steps:
			var p: Vector2 = at.call(float(s) / steps)
			var q: Vector2 = at.call(float(s + 1) / steps)
			k.poly("color", [Vector3(side[0], y - drop, zf), Vector3(side[0], p.y, p.x), Vector3(side[0], q.y, q.x)], side[1], brand.darkened(0.12))


# ---------------------------------------------------------------- doors and windows
## A half-round fanlight over a door opening `ow` wide whose lintel tops out at y.
static func fanlight(k: VBld.Kit, x: float, ow: float, y: float, zf: float) -> void:
	var r := ow / 2.0 + 0.08
	var h := minf(r, 0.36)
	var c := Vector3(x, y, zf + 0.05)
	for i in 10:
		var a := PI * i / 10.0
		var b := PI * (i + 1) / 10.0
		var pa := c + Vector3(cos(a) * r, sin(a) * h, 0)
		var pb := c + Vector3(cos(b) * r, sin(b) * h, 0)
		k.poly("glow", [c, pa, pb], Vector3.BACK, Color("#ffe6a8"))
		VBld._beam(k, "color", pa + Vector3(0, 0, 0.015), pb + Vector3(0, 0, 0.015), 0.055, TRIM)
		if i % 2 == 1:
			VBld._beam(k, "color", c + Vector3(0, 0, 0.015), pa + Vector3(0, 0, 0.015), 0.022, TRIM)


## The moulded hood over a tall window of a storey at y.
static func hood(k: VBld.Kit, c: float, ow: float, y: float, zf: float, accent: Color) -> void:
	k.box("plaster", Vector3(c, y + 2.3, zf + 0.06), Vector3(ow + 0.26, 0.09, 0.14), TRIM)
	k.box("plaster", Vector3(c, y + 2.39, zf + 0.05), Vector3(ow + 0.08, 0.09, 0.1), TRIM)
	k.box("plaster", Vector3(c, y + 2.34, zf + 0.12), Vector3(0.13, 0.17, 0.07), accent.lightened(0.15))


## Alternate long and short corner stones up a front corner at x (`way` -1 the left, 1 the right).
static func quoins(k: VBld.Kit, x: float, way: float, y0: float, y1: float, zf: float, col: Color) -> void:
	var y := y0
	var i := 0
	while y < y1 - 0.12:
		var h := minf(0.3, y1 - y)
		var wide := 0.38 if i % 2 == 0 else 0.26
		k.box("plaster", Vector3(x - way * wide / 2.0, y + h / 2.0, zf + 0.035), Vector3(wide, h - 0.04, 0.07), col)
		y += 0.3
		i += 1


## Shops whose window shows a painted picture (tools/bake/make_shop_windows.py) instead of modelled shelves of goods.
const PAINTED_WINDOWS := {"bookstore": "res://assets/exteriors/window_bookstore.png"}

static var _window_mats := {}


static func window_material(shop: String) -> StandardMaterial3D:
	if not _window_mats.has(shop):
		var picture: Texture2D = load(PAINTED_WINDOWS[shop])
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = picture
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.texture_repeat = false
		mat.roughness = 0.9
		# lamplit: it holds its colour in the gallery's shade
		mat.emission_enabled = true
		mat.emission_texture = picture
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.emission = Color.WHITE
		mat.emission_energy_multiplier = 0.25
		# the picture's two halves are the two windows; UVs come in world units from the pane's top left corner
		mat.uv1_scale = Vector3(1.0 / 3.08, -1.0 / 1.42, 1.0)
		_window_mats[shop] = mat
	return _window_mats[shop]


## A shop's window from va to vb over the wall section a..b of the ground floor at y: a panelled stall riser in the shop's colour, shelves
## of its goods against a lamplit backing (or a painted picture of them), and painted glazing bars with a glint on the glass.
static func shopfront(hb, k: VBld.Kit, a: float, b: float, va: float, vb: float, y: float, zf: float, mat: Material, brand: Color, shop: String, rng: RandomNumberGenerator) -> void:
	var span := b - a
	if span < 0.05:
		return
	hb.place("wall_1", Vector2i(0, 1), (a + b) / 2.0, span, y, mat)
	if span < 0.7:
		return
	var mid := (va + vb) / 2.0
	var w := vb - va - 0.1
	var x0 := mid - w / 2.0
	var x1 := mid + w / 2.0
	var deep := brand.darkened(0.28)
	# the riser and its raised panels
	k.box("color", Vector3(mid, y + 0.26, zf + 0.07), Vector3(w + 0.06, 0.52, 0.14), deep)
	var panels := maxi(1, int(round(w / 0.55)))
	for i in panels:
		var px := x0 + w * (i + 0.5) / panels
		k.box("color", Vector3(px, y + 0.26, zf + 0.15), Vector3(w / panels - 0.14, 0.3, 0.025), brand.lightened(0.12))
		k.box("color", Vector3(px, y + 0.26, zf + 0.166), Vector3(w / panels - 0.26, 0.18, 0.012), deep.lightened(0.08))
	k.box("color", Vector3(mid, y + 0.56, zf + 0.11), Vector3(w + 0.14, 0.08, 0.22), TRIM)
	# the lit inside of the window
	if PAINTED_WINDOWS.has(shop):
		var key := "window_" + shop
		k.material_overrides[key] = window_material(shop)
		# the right-hand window takes the picture's right half
		var from := Vector3(x0 - (w if mid > 0.0 else 0.0), y + 2.01, zf + 0.03)
		k.poly(key, [Vector3(x0, y + 0.59, zf + 0.03), Vector3(x1, y + 0.59, zf + 0.03), Vector3(x1, y + 2.01, zf + 0.03), Vector3(x0, y + 2.01, zf + 0.03)],
			Vector3.BACK, Color.WHITE, Vector3.RIGHT, from)
		# its shelves are still rolled, into a kit that's thrown away, so the rest of the building comes out as before
		var unused := VBld.Kit.new()
		for shelf: float in [0.62, 1.12]:
			goods(unused, shop, x0 + 0.08, x1 - 0.08, y + shelf + 0.02, zf + 0.085, rng)
	else:
		k.box("color", Vector3(mid, y + 1.3, zf + 0.012), Vector3(w, 1.42, 0.024), Color("#f4cf94"))
		k.box("color", Vector3(mid, y + 1.82, zf + 0.026), Vector3(w, 0.38, 0.006), Color("#c99a6c"))
		k.box("glow", Vector3(mid, y + 1.94, zf + 0.05), Vector3(0.14, 0.07, 0.04), WARM)
		for shelf: float in [0.62, 1.12]:
			k.box("color", Vector3(mid, y + shelf, zf + 0.075), Vector3(w - 0.06, 0.04, 0.11), Color("#8a5c38"))
			goods(k, shop, x0 + 0.08, x1 - 0.08, y + shelf + 0.02, zf + 0.085, rng)
	# the frame and glazing bars
	for px: float in [x0, x1]:
		k.box("color", Vector3(px, y + 1.32, zf + 0.1), Vector3(0.1, 1.46, 0.16), deep)
	k.box("color", Vector3(mid, y + 2.06, zf + 0.1), Vector3(w + 0.16, 0.12, 0.18), deep)
	k.box("color", Vector3(mid, y + 2.14, zf + 0.12), Vector3(w + 0.22, 0.05, 0.22), TRIM)
	k.box("color", Vector3(mid, y + 1.64, zf + 0.14), Vector3(w, 0.045, 0.035), TRIM)
	var bars := maxi(2, int(round(w / 0.5)))
	for i in range(1, bars):
		k.box("color", Vector3(x0 + w * i / bars, y + 1.32, zf + 0.14), Vector3(0.04, 1.42, 0.035), TRIM)
	var panes := bars * 2
	for i in range(1, panes):
		if i % 2 == 1:
			k.box("color", Vector3(x0 + w * i / panes, y + 1.83, zf + 0.14), Vector3(0.028, 0.34, 0.03), TRIM)
	var gx := x0 + 0.12
	k.poly("color", [Vector3(gx, y + 1.3, zf + 0.148), Vector3(gx + 0.035, y + 1.3, zf + 0.148), Vector3(gx + 0.2, y + 1.56, zf + 0.148), Vector3(gx + 0.165, y + 1.56, zf + 0.148)], Vector3.BACK, Color("#ffffff"))
	k.poly("color", [Vector3(gx + 0.09, y + 1.3, zf + 0.148), Vector3(gx + 0.105, y + 1.3, zf + 0.148), Vector3(gx + 0.2, y + 1.45, zf + 0.148), Vector3(gx + 0.185, y + 1.45, zf + 0.148)], Vector3.BACK, Color("#ffffff"))


## What a shop sets out on a shelf, from x0 to x1 standing at y.
static func goods(k: VBld.Kit, shop: String, x0: float, x1: float, y: float, z: float, rng: RandomNumberGenerator) -> void:
	var bright: Array[Color] = [Color("#d8584a"), Color("#3f8a78"), Color("#e8b040"), Color("#5a78c0"), Color("#8a5aa8"), Color("#6aa85a")]
	var x := x0
	while x < x1:
		var col := pick(bright, rng)
		var p := Vector3(x, y, z)
		match shop:
			"bookstore":
				var h := rng.randf_range(0.19, 0.31)
				k.box("color", p + Vector3(0, h / 2.0, 0), Vector3(0.06, h, 0.09), col)
				k.box("color", p + Vector3(0, h * 0.75, 0.047), Vector3(0.062, 0.025, 0.006), TRIM)
				x += 0.075
			"apothecary":
				var h := rng.randf_range(0.14, 0.26)
				k.blob("color", p + Vector3(0, h * 0.34, 0), Vector3(0.062, h * 0.36, 0.05), col, 8, 5)
				k.box("color", p + Vector3(0, h * 0.78, 0), Vector3(0.032, h * 0.3, 0.032), col.lightened(0.25))
				k.box("color", p + Vector3(0, h, 0), Vector3(0.045, 0.035, 0.045), Color("#b08858"))
				x += 0.16
			"cafe":
				var icing: Color = [Color("#f8b0c0"), Color("#fff0d0"), Color("#9a6040")][rng.randi_range(0, 2)]
				k.box("color", p + Vector3(0, 0.02, 0), Vector3(0.15, 0.025, 0.09), TRIM)
				k.blob("color", p + Vector3(0, 0.08, 0), Vector3(0.085, 0.055, 0.055), Color("#e8c080"), 8, 4)
				k.blob("color", p + Vector3(0, 0.125, 0), Vector3(0.08, 0.028, 0.052), icing, 8, 4)
				flower(k, p + Vector3(0, 0.165, 0), Color("#d8343a"), 0.024)
				x += 0.24
			"fortune":
				k.box("color", p + Vector3(0, 0.03, 0), Vector3(0.09, 0.05, 0.07), Color("#c8a040"))
				k.blob("glow", p + Vector3(0, 0.13, 0), Vector3.ONE * 0.075, Color("#b8a0f0"), 9, 6)
				x += 0.26
			"electronics":
				k.box("color", p + Vector3(0, 0.12, 0), Vector3(0.23, 0.2, 0.07), Color("#3a404c"))
				k.box("glow", p + Vector3(0, 0.125, 0.038), Vector3(0.18, 0.14, 0.01), Color("#7ae8ff"))
				x += 0.3
			"music_shop":
				k.blob("color", p + Vector3(0, 0.09, 0), Vector3(0.078, 0.085, 0.04), Color("#c87838"), 9, 5)
				k.blob("color", p + Vector3(0, 0.2, 0), Vector3(0.056, 0.06, 0.035), Color("#c87838"), 9, 5)
				k.box("color", p + Vector3(0, 0.31, 0.015), Vector3(0.026, 0.19, 0.02), Color("#5a3a24"))
				x += 0.22
			"trainer_gear":
				k.blob("color", p + Vector3(0, 0.12, 0), Vector3(0.11, 0.13, 0.06), col, 9, 6)
				k.box("color", p + Vector3(0, 0.17, 0.052), Vector3(0.15, 0.07, 0.025), col.darkened(0.2))
				k.box("color", p + Vector3(0, 0.14, 0.068), Vector3(0.03, 0.035, 0.012), Color("#f0d060"))
				x += 0.27
			"beast_gear":
				if rng.randf() < 0.5:
					k.blob("color", p + Vector3(0, 0.085, 0), Vector3.ONE * 0.085, col, 9, 6)
					k.blob("color", p + Vector3(0, 0.085, 0), Vector3(0.088, 0.022, 0.088), TRIM, 9, 4)
				else:
					VBld._beam(k, "color", p + Vector3(-0.07, 0.05, 0), p + Vector3(0.07, 0.11, 0), 0.04, TRIM)
					for end: Vector3 in [Vector3(-0.08, 0.045, 0), Vector3(0.08, 0.115, 0)]:
						for off: float in [-0.024, 0.024]:
							k.blob("color", p + end + Vector3(0, off, 0), Vector3.ONE * 0.028, TRIM, 6, 4)
				x += 0.22
			_:
				k.blob("color", p + Vector3(0, 0.08, 0), Vector3(0.07, 0.085, 0.055), col, 9, 5)
				k.box("color", p + Vector3(0, 0.17, 0), Vector3(0.09, 0.025, 0.07), col.lightened(0.2))
				x += 0.22
