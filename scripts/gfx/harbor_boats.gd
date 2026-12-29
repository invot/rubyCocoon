extends RefCounted
## Harbour boats, built in code from smooth shapes (boat_shapes.gd) in the game's cozy painted style: curved sheer
## hulls with rounded gunwales, pillowy cabin roofs, warm framed windows, life rings, fenders, bunting and planters.
## A paddle steamer, a shrimp trawler, a sloop, a rowing skiff, a schooner under sail, a motor yacht and a launch.
## Each is modelled along z, its bow towards +z (as the PSX pack's boats, so a map's "boats" yaw turns them the same
## way), with its waterline at y = 0 and its hull below it (world.gd _build_boats floats them there and scales them to
## their length).

const VBld = preload("res://scripts/gfx/voxel_buildings.gd")
const S = preload("res://scripts/gfx/boat_shapes.gd")
const Windows = preload("res://scripts/gfx/cartoon_windows.gd")

const CREAM := Color("#f6efdf")
const CORAL := Color("#dc6f5c")
const TEAL := Color("#4f9f9a")
const NAVY := Color("#41608a")
const SAGE := Color("#5e8f70")
const BUTTER := Color("#f1c96b")
const PINK := Color("#e9a0a4")
const SKY := Color("#8cc0d8")
const HONEY := Color("#c99560")
const WALNUT := Color("#8a5c3c")
const DECK := Color("#d9ad76")
const SLATE := Color("#465470")
const ROPE := Color("#d8c092")
const SAIL := Color("#f7eeda")
const PANE := Color("#498caa")
const WARM := Color("#ffdb95")
const LEAF := Color("#6ea85a")

const KINDS := ["steamboat", "trawler", "sloop", "skiff", "schooner", "motor_yacht", "motor_launch"]

static var _cache := {}


static func has(name: String) -> bool:
	return name in KINDS


static func mesh(name: String) -> ArrayMesh:
	if _cache.has(name):
		return _cache[name]
	var k := VBld.Kit.new()
	match name:
		"steamboat":
			_steamboat(k)
		"trawler":
			_trawler(k)
		"sloop":
			_sloop(k)
		"skiff":
			_skiff(k)
		"schooner":
			_schooner(k)
		"motor_yacht":
			_motor_yacht(k)
		"motor_launch":
			_motor_launch(k)
	_cache[name] = k.mesh()
	return _cache[name]


# ---------------------------------------------------------------- shared fittings

## A railing along `path` (its foot), h tall: a rounded wooden top rail, a thinner middle wire and posts.
static func _rail(k: VBld.Kit, path: Array, h: float, post: Color, top: Color, closed := true, spacing := 0.5) -> void:
	var up := Vector3(0, h, 0)
	var high := path.map(func(p): return p + up)
	var mid := path.map(func(p): return p + up * 0.55)
	S.tube(k, "color", high, 0.032, top, 6, closed)
	S.tube(k, "color", mid, 0.012, post, 4, closed)
	var count := path.size() if closed else path.size() - 1
	for i in count:
		var a: Vector3 = path[i]
		var b: Vector3 = path[(i + 1) % path.size()]
		var n := maxi(1, roundi(a.distance_to(b) / spacing))
		for j in n + (0 if closed or i < count - 1 else 1):
			var p := a.lerp(b, float(j) / float(n))
			S.tube(k, "color", [p, p + up], 0.019, post, 5)


## The buildings' own window (cartoon_windows.gd): bevelled surround, cap and sill, mullions and glass that reflects
## the sky, on a wall at `at` facing `n`, `w` by `h` of glass. Drawn at a house window's size and shrunk, so its frame
## keeps a house window's proportions; set a little into the wall, within the boat's deck posts.
static func _glazed(k: VBld.Kit, at: Vector3, n: Vector3, w: float, h: float, trim: Color) -> void:
	var up := 1.8
	var drawn := VBld.Kit.new()
	Windows.paint(drawn, Vector3.ZERO, n, w * up, h * up, trim, PANE)
	var seed_ := Windows.seed_of(at)
	for mat: String in drawn.surf:
		var from: Array = drawn.surf[mat]
		var to: Array = k._arrays(mat)
		for i in from[0].size():
			to[0].append(at - n * 0.03 + from[0][i] / up)
			to[1].append(from[1][i])
			# (each pane's own shimmer seed rides in its glass's alpha)
			to[2].append(Color(from[2][i], seed_) if mat == "glass" else from[2][i])
			to[3].append(from[3][i])


## A round brass-rimmed porthole.
static func _porthole(k: VBld.Kit, at: Vector3, n: Vector3, r: float) -> void:
	S.panel(k, "glass", at + n * 0.02, n, r * 2.0, r * 2.0, r, Color(PANE, Windows.seed_of(at)))
	S.circle(k, "brass", at + n * 0.028, n, r + 0.005, maxf(0.022, r * 0.28), Color("#e0b660"))


## A life ring, red and cream by quarters, hung on a wall facing `n`.
static func _life_ring(k: VBld.Kit, at: Vector3, n: Vector3, r := 0.16) -> void:
	S.circle(k, "color", at + n * 0.05, n, r, r * 0.34, [CORAL, CREAM], 24, 3)


## A rope fender hung over the side from y_top, its barrel at y.
static func _fender(k: VBld.Kit, at: Vector3, y_top: float, col := CREAM) -> void:
	S.tube(k, "color", [Vector3(at.x * 0.97, y_top, at.z), at + Vector3(0, 0.17, 0)], 0.012, ROPE, 4)
	S.lathe(k, "color", at, [Vector2(0.0, -0.17), Vector2(0.065, -0.14), Vector2(0.09, -0.06), Vector2(0.09, 0.08),
		Vector2(0.065, 0.14), Vector2(0.025, 0.18)], col, 10)


## A planter of leaves and flowers, `len` long, its foot at `at`, running along z (or x, `along_x`).
static func _planter(k: VBld.Kit, at: Vector3, length: float, along_x := false, seed_ := 0) -> void:
	var size := Vector3(length, 0.14, 0.18) if along_x else Vector3(0.18, 0.14, length)
	S.rbox(k, "planks", at + Vector3(0, 0.07, 0), size, 0.04, HONEY)
	var n := maxi(2, roundi(length / 0.13))
	var flowers := [PINK, BUTTER, CREAM, CORAL]
	for i in n:
		var f := (float(i) + 0.5) / float(n) - 0.5
		var off := Vector3(f * length, 0, 0) if along_x else Vector3(0, 0, f * length)
		k.blob("color", at + off + Vector3(0, 0.17, 0), Vector3(0.09, 0.07, 0.09), LEAF.darkened(0.08 * float(i % 2)), 7, 4)
		k.blob("color", at + off + Vector3(0.02 if i % 2 == 0 else -0.02, 0.23, 0.02), Vector3(0.042, 0.036, 0.042), flowers[(i + seed_) % 4], 6, 4)


## A little lantern glowing on top of a post at `at` (the post's foot).
static func _lantern(k: VBld.Kit, at: Vector3, h: float) -> void:
	S.tube(k, "color", [at, at + Vector3(0, h, 0)], 0.022, SLATE, 6)
	var top := at + Vector3(0, h + 0.07, 0)
	k.blob("glow", top, Vector3(0.065, 0.075, 0.065), WARM, 8, 5)
	S.lathe(k, "color", top + Vector3(0, 0.05, 0), [Vector2(0.09, 0.0), Vector2(0.06, 0.035), Vector2(0.0, 0.07)], SLATE, 8)
	S.lathe(k, "color", top - Vector3(0, 0.08, 0), [Vector2(0.03, 0.0), Vector2(0.06, 0.02)], SLATE, 8)


## A sagging string from a to b hung with little pastel flags, and a warm bulb between every pair (`lights`).
static func _bunting(k: VBld.Kit, a: Vector3, b: Vector3, sag: float, lights := true) -> void:
	var at := func(t: float) -> Vector3:
		return a.lerp(b, t) - Vector3(0, sin(t * PI) * sag, 0)
	var n := maxi(4, roundi(a.distance_to(b) / 0.3))
	var path := []
	for i in n * 2 + 1:
		path.append(at.call(float(i) / float(n * 2)))
	S.tube(k, "color", path, 0.008, SLATE, 4)
	var cols := [CORAL, BUTTER, TEAL, CREAM, PINK]
	var along := (b - a).normalized()
	for i in n:
		var p: Vector3 = at.call((float(i) + 0.5) / float(n))
		S.flag(k, p - along * 0.075, p + along * 0.075, p - Vector3(0, 0.17, 0), cols[i % cols.size()])
		if lights and i > 0:
			k.blob("glow", at.call(float(i) / float(n)) - Vector3(0, 0.035, 0), Vector3.ONE * 0.032, WARM, 6, 4)


## A barrel with two dark hoops, standing at `at`.
static func _barrel(k: VBld.Kit, at: Vector3, r: float, h: float) -> void:
	S.lathe(k, "planks", at, [Vector2(r * 0.78, 0.0), Vector2(r * 0.97, h * 0.25), Vector2(r, h * 0.5),
		Vector2(r * 0.97, h * 0.75), Vector2(r * 0.8, h), Vector2(0.0, h)], HONEY, 12)
	for y in [0.2, 0.8]:
		S.circle(k, "color", at + Vector3(0, h * y, 0), Vector3.UP, r * 0.95, 0.018, SLATE, 16)


## A coil of rope lying on a deck.
static func _rope_coil(k: VBld.Kit, at: Vector3, r: float) -> void:
	for i in 3:
		S.circle(k, "color", at + Vector3(0, 0.025 + 0.012 * i, 0), Vector3.UP, r - 0.04 * i, 0.025, ROPE, 16)


## A rounded crate with a lighter lid.
static func _crate(k: VBld.Kit, at: Vector3, s: float) -> void:
	S.rbox(k, "planks", at + Vector3(0, s / 2.0, 0), Vector3(s, s, s), s * 0.14, HONEY)
	S.rbox(k, "planks", at + Vector3(0, s, 0), Vector3(s * 1.08, s * 0.16, s * 1.08), s * 0.07, DECK)


# ---------------------------------------------------------------- the boats

## Heaps of dried mud bedded round the stranded steamboat's hull and stern wheel, in the boat's own space with the
## river bed at y = 0 (world_movement.gd _build_boats sets them beside her; they stay put when she floats off).
static func beached_mud() -> ArrayMesh:
	if _cache.has("beached_mud"):
		return _cache["beached_mud"]
	var k := VBld.Kit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var earth := [Color("#8d5a37"), Color("#7b4c30"), Color("#a36c42")]
	var hull := _steamboat_hull()
	var heap := func(at: Vector3, size: float) -> void:
		var r := Vector3(size * rng.randf_range(0.85, 1.2), size * rng.randf_range(0.6, 0.9), size * rng.randf_range(0.85, 1.25))
		S.clump(k, at, r, earth[rng.randi() % earth.size()], rng)
	for side in [-1.0, 1.0]:
		var z := -3.5
		while z < 3.5:
			var x := hull.half((z + hull.l / 2.0) / hull.l) + rng.randf_range(0.02, 0.24)
			heap.call(Vector3(side * x, 0, z), rng.randf_range(0.34, 0.66))
			# (crumbs broken off it, a little way out)
			for i in rng.randi_range(1, 3):
				heap.call(Vector3(side * (x + rng.randf_range(0.45, 1.1)), 0, z + rng.randf_range(-0.35, 0.35)), rng.randf_range(0.1, 0.24))
			z += rng.randf_range(0.55, 0.95)
		# banked up against the stern wheel
		for z_wheel in [-5.1, -4.5, -3.9]:
			heap.call(Vector3(side * rng.randf_range(0.75, 1.05), 0, z_wheel + rng.randf_range(-0.2, 0.2)), rng.randf_range(0.36, 0.55))
	for x in [-0.6, 0.0, 0.55]:
		heap.call(Vector3(x, 0, -4.6 + rng.randf_range(-0.3, 0.3)), rng.randf_range(0.2, 0.34))
	heap.call(Vector3(0.25, 0, 3.6), 0.3)
	heap.call(Vector3(-0.2, 0, 3.75), 0.22)
	_cache["beached_mud"] = k.mesh()
	return _cache["beached_mud"]


static func _steamboat_hull() -> S.Hull:
	var hull := S.Hull.new(7.6, 2.4)
	hull.draft = 0.36
	hull.free = 0.46
	hull.sheer_bow = 0.3
	hull.sheer_stern = 0.08
	hull.stern = 0.86
	hull.mid = 0.55
	hull.full = 2.6
	hull.rake = 0.3
	return hull


## A paddle steamer, the river queen of the harbour: a round-bowed cream hull with a coral foot, two tiers of cabins
## with scalloped promenade decks, a teal-domed pilot house, two flared stacks and a paddle wheel at the stern.
static func _steamboat(k: VBld.Kit) -> void:
	var hull := _steamboat_hull()
	hull.build(k, CORAL, TEAL, CREAM, DECK, WALNUT)
	var y0 := hull.free - 0.08
	# the saloon: rounded walls, its windows warm, a red door amidships
	var cz := -0.6
	var cl := 5.4
	S.slab(k, "color", Vector3(0, y0, cz), Vector2(1.66, cl), 1.28, 0.34, 0.05, CREAM)
	S.slab(k, "color", Vector3(0, y0, cz), Vector2(1.7, cl + 0.04), 0.2, 0.36, 0.04, TEAL)
	for sx in [-1.0, 1.0]:
		var n := Vector3(sx, 0, 0)
		for z in [-2.7, -1.95, -1.2, 0.3, 1.05]:
			_glazed(k, Vector3(sx * 0.83, y0 + 0.74, z), n, 0.42, 0.54, TEAL)
		S.panel(k, "color", Vector3(sx * 0.845, y0 + 0.5, -0.45), n, 0.42, 0.95, 0.19, CORAL)
		_porthole(k, Vector3(sx * 0.846, y0 + 0.68, -0.45), n, 0.09)
		_life_ring(k, Vector3(sx * 0.83, y0 + 0.62, 1.68), n, 0.17)
	# the boiler deck over it, out to the hull's edge, planked, with a scalloped valance
	var d1 := y0 + 1.28
	var dz := -0.45
	var dsize := Vector2(2.34, 6.1)
	S.slab(k, "color", Vector3(0, d1, dz), dsize, 0.11, 0.6, 0.035, CREAM)
	S.slab(k, "wood_deck", Vector3(0, d1 + 0.105, dz), dsize - Vector2(0.16, 0.16), 0.012, 0.54, 0.0, DECK)
	for sx in [-1.0, 1.0]:
		S.scallops(k, Vector3(sx * dsize.x / 2.0, d1 + 0.02, dz - dsize.y / 2.0 + 0.6), Vector3(sx * dsize.x / 2.0, d1 + 0.02, dz + dsize.y / 2.0 - 0.6), Vector3(sx, 0, 0), 0.2, CORAL)
		var z := -3.0
		while z <= 2.0:
			S.tube(k, "color", [Vector3(sx * 1.06, y0, z), Vector3(sx * 1.06, d1, z)], 0.035, CREAM, 8)
			S.tube(k, "color", [Vector3(sx * 1.06, d1 - 0.22, z), Vector3(sx * 1.06, d1 - 0.02, z + 0.2)], 0.02, CREAM, 5)
			S.tube(k, "color", [Vector3(sx * 1.06, d1 - 0.22, z), Vector3(sx * 1.06, d1 - 0.02, z - 0.2)], 0.02, CREAM, 5)
			z += 1.0
	_rail(k, S.rounded_path(Vector3(0, d1 + 0.11, dz), dsize - Vector2(0.14, 0.14), 0.55), 0.36, CREAM, HONEY)
	# the upper cabin under its coral roof
	var tz := -0.75
	var tl := 3.7
	var t0 := d1 + 0.11
	S.slab(k, "color", Vector3(0, t0, tz), Vector2(1.42, tl), 0.82, 0.38, 0.04, CREAM)
	for sx in [-1.0, 1.0]:
		for z in [-2.0, -1.35, -0.7, -0.05, 0.6]:
			_glazed(k, Vector3(sx * 0.71, t0 + 0.43, z), Vector3(sx, 0, 0), 0.38, 0.44, TEAL)
	S.slab(k, "color", Vector3(0, t0 + 0.8, tz), Vector2(1.76, tl + 0.4), 0.09, 0.55, 0.03, CREAM)
	S.roof(k, "color", Vector3(0, t0 + 0.89, tz), Vector2(1.62, tl + 0.26), 0.26, 0.5, CORAL)
	# the pilot house forward on the upper roof
	var pz := 0.55
	var p0 := t0 + 0.92
	S.slab(k, "color", Vector3(0, p0, pz), Vector2(0.94, 0.86), 0.68, 0.26, 0.04, CREAM)
	for n in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)]:
		var out: float = 0.47 if n.x != 0.0 else 0.43
		_glazed(k, Vector3(0, p0 + 0.38, pz) + n * out, n, 0.42, 0.34, WALNUT)
	S.slab(k, "color", Vector3(0, p0 + 0.66, pz), Vector2(1.16, 1.08), 0.07, 0.36, 0.025, CREAM)
	S.roof(k, "color", Vector3(0, p0 + 0.73, pz), Vector2(1.04, 0.96), 0.32, 0.34, TEAL)
	k.blob("brass", Vector3(0, p0 + 1.09, pz), Vector3.ONE * 0.075, Color("#e8c060"), 10, 6)
	# the stacks, forward, with butter bands and flared dark lips
	for sx in [-1.0, 1.0]:
		var sp := Vector3(sx * 0.6, d1 + 0.1, 2.0)
		S.lathe(k, "color", sp, [Vector2(0.21, 0.0), Vector2(0.2, 0.12), Vector2(0.155, 0.25), Vector2(0.145, 2.65),
			Vector2(0.17, 2.82), Vector2(0.25, 2.98), Vector2(0.24, 3.06), Vector2(0.14, 3.06), Vector2(0.0, 3.0)], SLATE, 16)
		for y in [1.95, 2.3]:
			S.circle(k, "color", sp + Vector3(0, y, 0), Vector3.UP, 0.15, 0.04, BUTTER, 18)
	S.tube(k, "color", [Vector3(-0.6, d1 + 2.55, 2.0), Vector3(0.6, d1 + 2.55, 2.0)], 0.018, SLATE, 6)
	# planters, barrels, chairs and crates about the decks
	_planter(k, Vector3(-0.98, d1 + 0.11, 1.6), 0.6, false, 1)
	_planter(k, Vector3(0.98, d1 + 0.11, 1.6), 0.6, false, 2)
	_planter(k, Vector3(0, d1 + 0.11, -3.3), 0.9, true)
	_barrel(k, Vector3(-0.55, y0, 2.45), 0.17, 0.4)
	_crate(k, Vector3(0.45, y0, 2.45), 0.3)
	_rope_coil(k, Vector3(0, y0, 2.9), 0.19)
	for sx in [-1.0, 1.0]:
		_lantern(k, Vector3(sx * 0.95, d1 + 0.11, 2.3), 0.5)
		_lantern(k, Vector3(sx * 0.95, d1 + 0.11, -3.2), 0.5)
	# bunting from the bow's staff over the pilot house to the stern
	var bow := Vector3(0, 2.35, 3.55)
	S.tube(k, "color", [Vector3(0, y0, 3.55), bow], [0.04, 0.022], WALNUT, 8)
	S.tube(k, "color", [Vector3(0, t0, -3.0), Vector3(0, t0 + 1.75, -3.0)], [0.035, 0.022], WALNUT, 8)
	_bunting(k, bow, Vector3(0, d1 + 2.55, 2.0), 0.12)
	_bunting(k, Vector3(0, p0 + 1.1, pz), Vector3(0, t0 + 1.73, -3.0), 0.3)
	S.pennant(k, Vector3(0, 2.34, 3.55), 0.6, 0.3, CORAL)
	S.pennant(k, Vector3(0, t0 + 1.74, -3.0), 0.5, 0.28, TEAL)
	# the stern wheel: rounded coral paddles on two cream rims, on arms from the deck
	var wz := -4.45
	var wr := 0.9
	var wy := 0.34
	for sx in [-1.0, 1.0]:
		var hub := Vector3(sx * 0.92, wy, wz)
		S.circle(k, "color", hub, Vector3(1, 0, 0), wr, 0.05, CREAM, 28)
		S.circle(k, "color", hub, Vector3(1, 0, 0), wr * 0.45, 0.03, CREAM, 18)
		for i in 10:
			var a := TAU * float(i) / 10.0
			S.tube(k, "color", [hub, hub + Vector3(0, sin(a), cos(a)) * wr], 0.028, CREAM, 6)
		k.blob("brass", hub + Vector3(sx * 0.05, 0, 0), Vector3(0.09, 0.14, 0.14), Color("#e8c060"), 10, 6)
		S.tube(k, "color", [Vector3(sx * 1.02, y0 + 0.12, -3.6), hub], 0.06, WALNUT, 8)
		S.tube(k, "color", [Vector3(sx * 1.02, y0 + 0.7, -3.45), hub], 0.035, WALNUT, 8)
	for i in 10:
		var a := TAU * float(i) / 10.0
		var turn := Basis(Vector3.RIGHT, -a)
		S.rbox(k, "color", Vector3(0, wy + sin(a) * wr * 0.9, wz + cos(a) * wr * 0.9), Vector3(1.86, 0.075, 0.32), 0.035, CORAL, turn)
	S.tube(k, "color", [Vector3(-1.0, wy, wz), Vector3(1.0, wy, wz)], 0.07, SLATE, 10)


## A shrimp trawler: a plump teal hull with a high bow, a round-cornered wheelhouse under a coral roof, a mast with its
## two booms raised in a V, nets and floats hanging from them, and a cheerful clutter astern.
static func _trawler(k: VBld.Kit) -> void:
	var hull := S.Hull.new(3.6, 1.36)
	hull.draft = 0.3
	hull.free = 0.44
	hull.sheer_bow = 0.36
	hull.sheer_stern = 0.1
	hull.stern = 0.78
	hull.mid = 0.45
	hull.rake = 0.2
	hull.build(k, CORAL, CREAM, TEAL, DECK, WALNUT)
	var y0 := hull.free - 0.08
	var wz := 0.42
	S.slab(k, "color", Vector3(0, y0, wz), Vector2(0.86, 0.9), 0.86, 0.24, 0.04, CREAM)
	for sx in [-1.0, 1.0]:
		_glazed(k, Vector3(sx * 0.43, y0 + 0.54, wz), Vector3(sx, 0, 0), 0.44, 0.36, TEAL)
	_glazed(k, Vector3(0, y0 + 0.54, wz + 0.45), Vector3(0, 0, 1), 0.44, 0.36, TEAL)
	S.slab(k, "color", Vector3(0, y0 + 0.84, wz), Vector2(1.06, 1.14), 0.07, 0.34, 0.025, CREAM)
	S.roof(k, "color", Vector3(0, y0 + 0.91, wz), Vector2(0.94, 1.0), 0.24, 0.3, CORAL)
	S.lathe(k, "color", Vector3(0.22, y0 + 1.05, wz - 0.2), [Vector2(0.09, 0.0), Vector2(0.08, 0.34), Vector2(0.11, 0.38), Vector2(0.0, 0.38)], SLATE, 10)
	_life_ring(k, Vector3(0, y0 + 0.4, wz - 0.45), Vector3(0, 0, -1), 0.15)
	var mp := Vector3(0, y0, -0.3)
	S.tube(k, "color", [mp, mp + Vector3(0, 2.3, 0)], [0.06, 0.035], HONEY, 10)
	k.blob("brass", mp + Vector3(0, 2.33, 0), Vector3.ONE * 0.05, Color("#e8c060"), 8, 5)
	for sx in [-1.0, 1.0]:
		var tip := mp + Vector3(sx * 1.18, 1.85, -0.12)
		S.tube(k, "color", [mp + Vector3(0, 0.5, 0), tip], [0.045, 0.025], HONEY, 8)
		S.tube(k, "color", [mp + Vector3(0, 2.25, 0), tip], 0.008, SLATE, 4)
		# the net: cords gathering from the boom to a bunched foot with cork floats
		var foot := tip + Vector3(-sx * 0.1, -1.15, 0)
		for i in 5:
			var f := float(i) / 4.0 - 0.5
			S.tube(k, "color", [tip, tip + Vector3(f * 0.14, -0.6, f * 0.5), foot + Vector3(f * 0.08, 0, f * 0.12)], 0.009, SAGE, 4)
		for y in [0.45, 0.75]:
			S.circle(k, "color", tip.lerp(foot, y), Vector3.UP, 0.13 * (1.0 - y * 0.4), 0.008, SAGE, 10)
		k.blob("color", foot, Vector3(0.11, 0.15, 0.13), SAGE, 9, 6)
		k.blob("color", foot + Vector3(0, -0.14, 0), Vector3.ONE * 0.07, BUTTER, 8, 5)
		k.blob("color", tip + Vector3(0, -0.12, 0), Vector3.ONE * 0.06, CORAL, 8, 5)
		_fender(k, Vector3(sx * 0.74, 0.17, -0.45), y0 + 0.1)
		_fender(k, Vector3(sx * 0.7, 0.19, 0.6), y0 + 0.12)
	# the winch, a barrel, crates of the catch and a coil of line
	S.tube(k, "color", [Vector3(-0.3, y0 + 0.14, -1.0), Vector3(0.3, y0 + 0.14, -1.0)], 0.1, CORAL, 12)
	for sx in [-1.0, 1.0]:
		S.circle(k, "color", Vector3(sx * 0.3, y0 + 0.14, -1.0), Vector3(1, 0, 0), 0.11, 0.03, SLATE, 14)
	_crate(k, Vector3(0.3, y0, -1.42), 0.26)
	_barrel(k, Vector3(-0.28, y0, -1.4), 0.14, 0.34)
	_rope_coil(k, Vector3(0, y0 + 0.06, 1.25), 0.15)
	_lantern(k, Vector3(0, hull.sheer(0.93) - 0.06, 1.55), 0.3)


## A little sloop moored with its sail furled: a cream hull with a navy stripe, a low rounded cabin, a varnished mast
## with the sail bundled in a butter cover, and cushions in the cockpit.
static func _sloop(k: VBld.Kit) -> void:
	var hull := S.Hull.new(2.8, 1.0)
	hull.draft = 0.24
	hull.free = 0.3
	hull.sheer_bow = 0.17
	hull.sheer_stern = 0.08
	hull.stern = 0.66
	hull.mid = 0.45
	hull.rake = 0.18
	hull.build(k, NAVY, CORAL, CREAM, DECK, WALNUT)
	var y0 := hull.free - 0.07
	S.slab(k, "color", Vector3(0, y0, 0.18), Vector2(0.62, 0.86), 0.2, 0.24, 0.06, CREAM)
	S.roof(k, "color", Vector3(0, y0 + 0.2, 0.18), Vector2(0.54, 0.76), 0.1, 0.2, SKY)
	for sx in [-1.0, 1.0]:
		for z in [0.0, 0.34]:
			_porthole(k, Vector3(sx * 0.31, y0 + 0.11, z), Vector3(sx, 0, 0), 0.052)
	var mp := Vector3(0, y0, 0.5)
	S.tube(k, "color", [mp, mp + Vector3(0, 2.85, 0)], [0.042, 0.024], HONEY, 10)
	k.blob("brass", mp + Vector3(0, 2.88, 0), Vector3.ONE * 0.04, Color("#e8c060"), 8, 5)
	var boom := Vector3(0, y0 + 0.55, -1.05)
	S.tube(k, "color", [mp + Vector3(0, 0.5, 0), boom], 0.032, HONEY, 8)
	S.tube(k, "color", [mp + Vector3(0, 0.66, -0.06), Vector3(0, y0 + 0.66, -0.35), boom + Vector3(0, 0.09, 0.12)], [0.11, 0.1, 0.06], BUTTER, 12)
	for z in [0.15, -0.35, -0.8]:
		S.circle(k, "color", Vector3(0, y0 + 0.6, z), Vector3(0, 0, 1), 0.09, 0.012, CORAL, 14)
	var head := mp + Vector3(0, 2.75, 0)
	S.tube(k, "color", [head, Vector3(0, hull.sheer(0.97), 1.38)], 0.007, SLATE, 4)
	S.tube(k, "color", [head, Vector3(0, hull.sheer(0.03), -1.38)], 0.007, SLATE, 4)
	S.pennant(k, mp + Vector3(0, 2.8, 0), 0.34, 0.18, CORAL)
	for sx in [-1.0, 1.0]:
		S.rbox(k, "color", Vector3(sx * 0.24, y0 + 0.06, -0.72), Vector3(0.18, 0.11, 0.62), 0.05, CORAL)
		_fender(k, Vector3(sx * 0.55, 0.12, -0.2), y0 + 0.08)
	S.tube(k, "color", [Vector3(0, y0 + 0.14, -1.42), Vector3(0, y0 + 0.2, -0.95)], 0.028, WALNUT, 8)
	_rail(k, hull.deck_path(0.62, 0.97, 0.05), 0.18, CREAM, HONEY, false, 0.34)
	_rope_coil(k, Vector3(0, y0 + 0.02, 0.88), 0.11)


## A varnished rowing boat: an open clinker hull with a sage stripe, two thwarts, a pair of oars laid inside, a bucket
## and a folded striped blanket.
static func _skiff(k: VBld.Kit) -> void:
	var hull := S.Hull.new(2.1, 0.94)
	hull.draft = 0.12
	hull.free = 0.33
	hull.sheer_bow = 0.14
	hull.sheer_stern = 0.08
	hull.stern = 0.68
	hull.mid = 0.45
	hull.rake = 0.14
	hull.open = true
	hull.hull_mat = "planks"
	hull.build(k, HONEY.darkened(0.18), SAGE, HONEY, DECK, WALNUT)
	for z in [-0.42, 0.24]:
		var w := hull.half((z + 1.05) / 2.1) * 2.0 - 0.1
		S.rbox(k, "planks", Vector3(0, 0.22, z), Vector3(w, 0.055, 0.19), 0.025, DECK)
	for sx in [-1.0, 1.0]:
		var grip := Vector3(sx * 0.09, 0.27, -0.8)
		var blade := Vector3(sx * 0.2, 0.28, 0.62)
		S.tube(k, "color", [grip, blade], 0.022, DECK, 6)
		S.rbox(k, "color", blade + Vector3(sx * 0.01, 0, 0.14), Vector3(0.11, 0.035, 0.34), 0.016, CORAL)
		S.circle(k, "brass", Vector3(sx * 0.45, 0.36, -0.05), Vector3.UP, 0.035, 0.014, Color("#e0b660"), 10)
	S.lathe(k, "color", Vector3(0.16, 0.11, -0.08), [Vector2(0.075, 0.0), Vector2(0.1, 0.17), Vector2(0.085, 0.17), Vector2(0.0, 0.12)], TEAL, 12)
	S.rbox(k, "color", Vector3(0, 0.27, -0.42), Vector3(0.34, 0.06, 0.17), 0.028, CORAL)
	S.rbox(k, "color", Vector3(0, 0.302, -0.42), Vector3(0.34, 0.02, 0.05), 0.008, CREAM)
	_rope_coil(k, Vector3(0, 0.11, 0.62), 0.1)


## A schooner under sail out in the bay: a sage hull with a butter stripe, two masts with full gaff sails and a jib, a
## bowsprit and a little deckhouse with its lamps lit.
static func _schooner(k: VBld.Kit) -> void:
	var hull := S.Hull.new(4.6, 1.36)
	hull.draft = 0.32
	hull.free = 0.42
	hull.sheer_bow = 0.3
	hull.sheer_stern = 0.18
	hull.stern = 0.6
	hull.mid = 0.45
	hull.rake = 0.34
	hull.build(k, CORAL, BUTTER, SAGE, DECK, WALNUT)
	var y0 := hull.free - 0.08
	S.slab(k, "color", Vector3(0, y0, -0.3), Vector2(0.7, 0.9), 0.34, 0.2, 0.05, CREAM)
	S.roof(k, "color", Vector3(0, y0 + 0.34, -0.3), Vector2(0.78, 0.98), 0.16, 0.26, CORAL)
	for sx in [-1.0, 1.0]:
		for z in [-0.52, -0.1]:
			_porthole(k, Vector3(sx * 0.35, y0 + 0.18, z), Vector3(sx, 0, 0), 0.075)
	var sprit := Vector3(0, hull.free + 0.52, 3.05)
	S.tube(k, "color", [Vector3(0, hull.free + 0.18, 2.15), sprit], [0.05, 0.028], HONEY, 8)
	for m in [[0.75, 3.55], [-0.95, 3.95]]:
		var z: float = m[0]
		var h: float = m[1]
		S.tube(k, "color", [Vector3(0, y0, z), Vector3(0, y0 + h, z)], [0.055, 0.028], HONEY, 10)
		k.blob("brass", Vector3(0, y0 + h + 0.03, z), Vector3.ONE * 0.045, Color("#e8c060"), 8, 5)
		var tack := Vector3(0, 0.95, z - 0.08)
		var clew := Vector3(0.14, 1.05, z - 1.45)
		var peak := Vector3(0.1, y0 + h * 0.93, z - 0.95)
		var throat := Vector3(0, y0 + h * 0.8, z - 0.08)
		S.sail(k, tack, clew, peak, throat, 0.3, SAIL, CORAL)
		S.tube(k, "color", [tack + Vector3(0, -0.02, 0.05), clew + Vector3(0, -0.02, -0.04)], 0.035, WALNUT, 8)
		S.tube(k, "color", [throat, peak + Vector3(0, 0.02, -0.04)], 0.028, WALNUT, 8)
		S.tube(k, "color", [Vector3(0, y0 + h, z), peak], 0.006, SLATE, 4)
	S.sail(k, sprit + Vector3(0, -0.03, -0.12), Vector3(0.14, 0.95, 0.98), Vector3(0, 3.35, 0.82), Vector3(0, 3.35, 0.82), 0.26, SAIL, CORAL)
	S.tube(k, "color", [Vector3(0, y0 + 3.55, 0.75), sprit], 0.007, SLATE, 4)
	S.pennant(k, Vector3(0, y0 + 4.0, -0.95), 0.55, 0.26, CORAL)
	_rail(k, hull.deck_path(0.03, 0.3, 0.06), 0.24, CREAM, HONEY, false, 0.4)
	_life_ring(k, Vector3(0, y0 + 0.18, -0.75), Vector3(0, 0, -1), 0.13)
	_barrel(k, Vector3(0.28, y0, -1.55), 0.13, 0.3)
	_crate(k, Vector3(-0.26, y0, -1.55), 0.24)
	_lantern(k, Vector3(0, hull.sheer(0.02) - 0.06, -2.2), 0.42)


## Shellhaven's motor yacht: a sleek cream hull with a navy foot, a teak swim step, a curved saloon glazed all round,
## sun cushions on the foredeck and a flybridge under a striped canopy.
static func _motor_yacht(k: VBld.Kit) -> void:
	var hull := S.Hull.new(7.2, 2.2)
	hull.draft = 0.36
	hull.free = 0.66
	hull.sheer_bow = 0.3
	hull.sheer_stern = -0.06
	hull.stern = 0.86
	hull.mid = 0.4
	hull.rake = 0.62
	hull.build(k, NAVY, CORAL, CREAM, DECK, HONEY)
	var y0 := hull.free - 0.08
	S.rbox(k, "wood_deck", Vector3(0, 0.16, -3.72), Vector3(1.75, 0.1, 0.5), 0.045, DECK)
	for sx in [-1.0, 1.0]:
		for z in [-2.1, -1.1, -0.1, 0.9]:
			var w := hull.half((z + 3.6) / 7.2)
			_porthole(k, Vector3(sx * w * 0.985, 0.36, z), Vector3(sx, 0, 0), 0.09)
		for z in [-2.3, 0.2]:
			_fender(k, Vector3(sx * 1.17, 0.26, z), y0 + 0.1)
	var cz := -0.35
	S.slab(k, "color", Vector3(0, y0, cz), Vector2(1.6, 2.9), 0.34, 0.66, 0.02, CREAM)
	S.slab(k, "color", Vector3(0, y0 + 0.34, cz), Vector2(1.56, 2.82), 0.42, 0.66, 0.02, Color("#5f8fa8"))
	for sx in [-1.0, 1.0]:
		for z in [-1.15, -0.45, 0.25]:
			S.tube(k, "color", [Vector3(sx * 0.785, y0 + 0.34, z), Vector3(sx * 0.785, y0 + 0.76, z)], 0.025, CREAM, 6)
		_glazed(k, Vector3(sx * 0.787, y0 + 0.54, -0.8), Vector3(sx, 0, 0), 0.42, 0.26, CREAM)
		_glazed(k, Vector3(sx * 0.787, y0 + 0.54, -0.1), Vector3(sx, 0, 0), 0.42, 0.26, CREAM)
	S.slab(k, "color", Vector3(0, y0 + 0.76, cz - 0.3), Vector2(1.8, 3.55), 0.13, 0.75, 0.05, CREAM)
	var top := y0 + 0.89
	# the flybridge: a curved coaming, two seats and a striped canopy
	S.tube(k, "color", [Vector3(-0.66, top, -0.3), Vector3(-0.56, top + 0.22, 0.55), Vector3(0, top + 0.28, 0.82),
		Vector3(0.56, top + 0.22, 0.55), Vector3(0.66, top, -0.3)], 0.055, NAVY, 10)
	for sx in [-1.0, 1.0]:
		S.rbox(k, "color", Vector3(sx * 0.34, top + 0.12, -0.45), Vector3(0.44, 0.22, 0.46), 0.09, CORAL)
		S.rbox(k, "color", Vector3(sx * 0.34, top + 0.36, -0.66), Vector3(0.44, 0.34, 0.14), 0.065, CORAL)
		for z in [-1.55, 0.2]:
			S.tube(k, "color", [Vector3(sx * 0.72, top, z), Vector3(sx * 0.72, top + 0.98, z + 0.08)], 0.026, CREAM, 8)
	S.canopy(k, Vector3(0, top + 0.98, -0.62), 1.62, 2.1, 0.16, CREAM, TEAL)
	# the aft deck's cushions and a table, the foredeck's sun pads
	for sx in [-1.0, 1.0]:
		S.tube(k, "color", [Vector3(sx * 0.8, y0, -2.1), Vector3(sx * 0.8, y0 + 0.76, -2.0)], 0.03, CREAM, 8)
		S.rbox(k, "color", Vector3(sx * 0.6, y0 + 0.11, -2.75), Vector3(0.36, 0.22, 0.9), 0.1, BUTTER)
		S.rbox(k, "color", Vector3(sx * 0.3, y0 + 0.14, 1.95), Vector3(0.5, 0.13, 0.9), 0.06, BUTTER)
		S.rbox(k, "color", Vector3(sx * 0.3, y0 + 0.24, 1.6), Vector3(0.44, 0.12, 0.22), 0.06, CORAL)
	S.lathe(k, "color", Vector3(0, y0, -2.75), [Vector2(0.14, 0.0), Vector2(0.035, 0.04), Vector2(0.035, 0.26), Vector2(0.27, 0.28), Vector2(0.27, 0.32), Vector2(0.0, 0.32)], HONEY, 14)
	_planter(k, Vector3(0, y0, -3.3), 0.7, true, 2)
	_life_ring(k, Vector3(0, y0 + 0.22, -1.8), Vector3(0, 0, -1), 0.16)
	_rail(k, hull.deck_path(0.56, 0.975, 0.08), 0.36, CREAM, HONEY, false, 0.55)
	_lantern(k, Vector3(0, hull.sheer(0.96) - 0.08, 3.25), 0.34)
	S.tube(k, "color", [Vector3(0, top + 1.1, -0.9), Vector3(0, top + 1.75, -0.9)], 0.022, HONEY, 8)
	S.pennant(k, Vector3(0, top + 1.74, -0.9), 0.46, 0.24, NAVY)


## A varnished pleasure launch: a honey hull with a coral foot, a cream-striped foredeck, a curved windscreen and plump
## coral seats.
static func _motor_launch(k: VBld.Kit) -> void:
	var hull := S.Hull.new(4.2, 1.5)
	hull.draft = 0.26
	hull.free = 0.42
	hull.sheer_bow = 0.16
	hull.sheer_stern = -0.02
	hull.stern = 0.8
	hull.mid = 0.42
	hull.rake = 0.3
	hull.hull_mat = "planks"
	hull.build(k, CORAL, CREAM, HONEY, DECK, WALNUT)
	var y0 := hull.free - 0.08
	S.rbox(k, "color", Vector3(0, y0 + 0.012, -0.65), Vector3(1.1, 0.025, 1.9), 0.01, Color("#7d9a94"))
	S.slab(k, "planks", Vector3(0, y0, 0.86), Vector2(0.7, 0.9), 0.13, 0.3, 0.05, HONEY)
	S.tube(k, "color", [Vector3(0, y0 + 0.14, 0.45), Vector3(0, y0 + 0.14, 1.28)], 0.022, CREAM, 6)
	var low := [Vector3(-0.62, y0 + 0.02, -0.12), Vector3(-0.48, y0 + 0.06, 0.4), Vector3(0, y0 + 0.08, 0.54),
		Vector3(0.48, y0 + 0.06, 0.4), Vector3(0.62, y0 + 0.02, -0.12)]
	var high := [Vector3(-0.6, y0 + 0.14, -0.14), Vector3(-0.42, y0 + 0.4, 0.22), Vector3(0, y0 + 0.44, 0.34),
		Vector3(0.42, y0 + 0.4, 0.22), Vector3(0.6, y0 + 0.14, -0.14)]
	S.ribbon(k, "glass", low, high, Color(PANE, Windows.seed_of(high[2])))
	S.tube(k, "color", high, 0.028, CREAM, 8)
	for sx in [-1.0, 1.0]:
		S.rbox(k, "color", Vector3(sx * 0.32, y0 + 0.12, -0.28), Vector3(0.44, 0.2, 0.42), 0.09, CORAL)
		S.rbox(k, "color", Vector3(sx * 0.32, y0 + 0.3, -0.5), Vector3(0.44, 0.34, 0.13), 0.06, CORAL)
		_fender(k, Vector3(sx * 0.8, 0.17, -0.7), y0 + 0.1)
	S.rbox(k, "color", Vector3(0, y0 + 0.12, -1.38), Vector3(1.0, 0.22, 0.38), 0.1, CORAL)
	S.rbox(k, "wood_deck", Vector3(0, 0.15, -2.17), Vector3(1.0, 0.08, 0.34), 0.035, DECK)
	S.lathe(k, "color", Vector3(-0.22, y0 + 0.23, -1.38), [Vector2(0.07, 0.0), Vector2(0.09, 0.14), Vector2(0.0, 0.14)], TEAL, 10)
	_rope_coil(k, Vector3(0, y0 + 0.13, 1.02), 0.1)
	S.tube(k, "color", [Vector3(0, y0, -1.95), Vector3(0, y0 + 0.62, -2.02)], 0.018, HONEY, 6)
	S.pennant(k, Vector3(0, y0 + 0.61, -2.02), 0.3, 0.18, CORAL)
