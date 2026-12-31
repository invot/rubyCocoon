extends RefCounted
## The game's one water well, built from the textured building kit (voxel_buildings.gd Kit): a ring of separate blocks
## in staggered courses under a coping, its mouth a black hole that fades toward the middle (no water shows, even in a
## refilled well), or boarded over and padlocked while it is locked.
##   "town"    Dustwell's: warm fieldstone, timber posts, a windlass with rope, crank and bucket, a boarded roof
##   "adobe"   Scaraba's: sandstone blocks and a bare timber frame, no roof
##   "church"  the mages' church well: cut grey stone, worn steps going down inside, a bare timber frame
## The mesh stands on y = 0, centred on x/z, its front +z, its ring RING across the middle of its blocks; callers
## scale it. town_check.py's height for Dustwell's well (1.95) is the roof's ridge.

const VBld = preload("res://scripts/gfx/voxel_buildings.gd")

## the ring's outer and inner radius, and how high the blocks stand under the coping
const OUT := 0.76
const IN := 0.55
const WALL := 0.56
const COURSES := 3
const BLOCKS := 11

const LOOKS := {
	"town": {"mat": "stone", "stone": "#b3a18a", "cap": "#cfc0a6", "mortar": "#6e6254", "wood": "#8a5c38",
		"roof": "#9b573f"},
	"adobe": {"mat": "stone", "stone": "#dcae78", "cap": "#f0cf9e", "mortar": "#9a7452", "wood": "#7a4e30"},
	"church": {"mat": "stone", "stone": "#9c978e", "cap": "#c2bdb2", "mortar": "#57534e", "wood": "#6a5238"},
}

static var _cache := {}


static func mesh(kind: String, locked := false) -> ArrayMesh:
	var key := kind + ("+locked" if locked else "")
	if not _cache.has(key):
		_cache[key] = _build(kind, locked)
	return _cache[key]


static func _build(kind: String, locked: bool) -> ArrayMesh:
	var look: Dictionary = LOOKS[kind]
	var k := VBld.Kit.new()
	k.soft = true
	var rng := RandomNumberGenerator.new()
	rng.seed = ("well:" + kind).hash()
	var mat: String = look["mat"]
	var stone := Color(look["stone"])
	var mortar := Color(look["mortar"])
	# the mortar the blocks are set in: a ring just inside their faces, showing in every joint
	_wedge(k, mat, 0.0, TAU, IN + 0.025, OUT - 0.035, 0.0, WALL, mortar, 22)
	var rise := WALL / float(COURSES)
	for j in COURSES:
		for i in BLOCKS:
			var a0 := TAU * (float(i) + 0.5 * float(j % 2)) / float(BLOCKS)
			var a1 := a0 + TAU / float(BLOCKS) - 0.035
			var col := stone.darkened(rng.randf_range(0.0, 0.16)).lightened(rng.randf_range(0.0, 0.07))
			_wedge(k, mat, a0, a1, IN + rng.randf_range(0.0, 0.015), OUT + rng.randf_range(-0.02, 0.018),
				float(j) * rise + 0.012, float(j + 1) * rise - 0.012, col, 2)
	# the coping: wider flat stones over the joints
	for i in 9:
		var a0 := TAU * float(i) / 9.0 + 0.2
		var col := Color(look["cap"]).darkened(rng.randf_range(0.0, 0.1))
		_wedge(k, mat, a0, a0 + TAU / 9.0 - 0.03, IN - 0.04, OUT + 0.055, WALL, WALL + 0.12 + rng.randf_range(0.0, 0.015), col, 3)
	_hole(k, mortar.darkened(0.5))
	if kind == "church":
		# worn steps winding down the shaft, each one further into the dark
		for i in 5:
			var a := -0.4 + float(i) * 0.55
			_tread(k, a, a + 0.5, IN - 0.2 - float(i) * 0.012, IN, WALL - 0.03 + float(i) * 0.001,
				stone.darkened(0.3 + float(i) * 0.14))
	var wood := Color(look["wood"])
	var roofed: bool = look.has("roof")
	var post := 0.82
	var top := 1.62 if roofed else 1.5
	for sx in [-1.0, 1.0]:
		k.box("planks", Vector3(sx * post, top / 2.0, -0.06), Vector3(0.12, top, 0.12), wood)
		k.box(mat, Vector3(sx * post, 0.07, -0.06), Vector3(0.24, 0.14, 0.24), stone.darkened(0.12))
		# braces up to the beam
		VBld._beam(k, "planks", Vector3(sx * post, top - 0.3, -0.06), Vector3(sx * (post - 0.24), top - 0.04, -0.06),
			0.065, wood.darkened(0.1))
	k.box("planks", Vector3(0, top, -0.06), Vector3(post * 2.0 + 0.22, 0.1, 0.12), wood.darkened(0.06), true)
	# the windlass between the posts, rope wound round its middle, an iron crank out to the east
	var roll := 1.08
	var iron := Color("#4a4a52")
	VBld._beam(k, "planks", Vector3(-post, roll, -0.06), Vector3(post, roll, -0.06), 0.11, wood.lightened(0.12))
	var rope := Color("#cdb58a")
	for i in 6:
		k.box("color", Vector3(-0.09 + float(i) * 0.036, roll, -0.06), Vector3(0.028, 0.15, 0.15), rope.darkened(0.08 * float(i % 2)))
	VBld._beam(k, "color", Vector3(post, roll, -0.06), Vector3(post + 0.14, roll, -0.06), 0.04, iron)
	VBld._beam(k, "color", Vector3(post + 0.13, roll, -0.06), Vector3(post + 0.13, roll - 0.2, -0.06), 0.04, iron)
	VBld._beam(k, "color", Vector3(post + 0.12, roll - 0.2, -0.06), Vector3(post + 0.26, roll - 0.2, -0.06), 0.045, wood)
	# the bucket hangs in the mouth, wound up clear of the boards when the well is shut
	var hang := WALL + (0.3 if locked else 0.2)
	k.box("color", Vector3(0.06, (roll + hang + 0.2) / 2.0, -0.02), Vector3(0.022, roll - hang - 0.2, 0.022), rope)
	_bucket(k, Vector3(0.06, hang, -0.02), wood, iron)
	if locked:
		_boards(k, wood, iron, rng)
	if roofed:
		_roof(k, Color(look["roof"]), wood, rng)
	return k.mesh()


## The mouth of the shaft: flat rings darkening from the stone at the edge to black, unlit so nothing shades them.
static func _hole(k: VBld.Kit, edge: Color) -> void:
	var rings := 14
	var y := WALL - 0.04
	for i in rings:
		var r0 := (IN + 0.02) * (1.0 - float(i) / float(rings))
		var r1 := (IN + 0.02) * (1.0 - float(i + 1) / float(rings))
		var col := edge.lerp(Color.BLACK, smoothstep(0.0, 0.55, float(i) / float(rings - 1)))
		if i == rings - 1:
			_disc(k, "hole", r0, y, col)
		else:
			_tread(k, 0.0, TAU, r1, r0, y, col, 20)
	var unlit := StandardMaterial3D.new()
	unlit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	unlit.vertex_color_use_as_albedo = true
	unlit.vertex_color_is_srgb = true
	k.material_overrides["hole"] = unlit


## A flat piece of a ring in the hole's unlit material.
static func _tread(k: VBld.Kit, a0: float, a1: float, r0: float, r1: float, y: float, col: Color, steps := 3) -> void:
	var at := func(a: float, r: float) -> Vector3: return Vector3(sin(a) * r, y, cos(a) * r)
	for i in steps:
		var b0 := lerpf(a0, a1, float(i) / float(steps))
		var b1 := lerpf(a0, a1, float(i + 1) / float(steps))
		k.poly("hole", [at.call(b0, r0), at.call(b1, r0), at.call(b1, r1), at.call(b0, r1)], Vector3.UP, col)


## A locked well's cover: planks laid over the coping, two battens nailed across them, and a chain with a padlock.
static func _boards(k: VBld.Kit, wood: Color, iron: Color, rng: RandomNumberGenerator) -> void:
	var y := WALL + 0.165
	for i in 5:
		var z := -0.52 + float(i) * 0.26
		var half := sqrt(0.74 * 0.74 - z * z) + rng.randf_range(-0.03, 0.04)
		k.box("planks", Vector3(rng.randf_range(-0.02, 0.02), y + rng.randf_range(0.0, 0.008), z),
			Vector3(half * 2.0, 0.055, 0.245), wood.lightened(rng.randf_range(0.02, 0.2)), true)
	for x in [-0.36, 0.36]:
		k.box("planks", Vector3(x, y + 0.055, 0), Vector3(0.13, 0.04, 1.04), wood.darkened(0.18), true)
		for z in [-0.42, -0.13, 0.13, 0.42]:
			k.box("color", Vector3(x, y + 0.08, z), Vector3(0.035, 0.012, 0.035), iron.darkened(0.3))
	# the chain, stapled to the coping at each end, its links lying flat and on edge by turns
	for i in 19:
		var flat := i % 2 == 0
		k.box("color", Vector3(-0.72 + float(i) * 0.08, y + 0.09, 0.27), Vector3(0.095, 0.03 if flat else 0.06,
			0.065 if flat else 0.025), iron.lightened(0.18))
	for x in [-0.73, 0.73]:
		k.box("color", Vector3(x, y + 0.02, 0.27), Vector3(0.07, 0.17, 0.09), iron.darkened(0.2))
	# the padlock, lying face up over the chain
	var brass := Color("#c9993f")
	k.box("color", Vector3(0, y + 0.13, 0.34), Vector3(0.17, 0.06, 0.15), brass)
	for x in [-0.05, 0.05]:
		k.box("color", Vector3(x, y + 0.13, 0.23), Vector3(0.03, 0.03, 0.09), iron.lightened(0.3))
	k.box("color", Vector3(0, y + 0.13, 0.19), Vector3(0.13, 0.03, 0.03), iron.lightened(0.3))
	k.box("color", Vector3(0, y + 0.162, 0.35), Vector3(0.028, 0.008, 0.055), Color("#3a2a10"))


## A plank bucket hung by its handle: staves narrowing to the foot, two iron hoops.
static func _bucket(k: VBld.Kit, at: Vector3, wood: Color, iron: Color) -> void:
	VBld._column(k, "planks", at - Vector3.UP * 0.06, 0.105, 0.19, 12, wood.lightened(0.12))
	for y in [-0.04, 0.08]:
		VBld._column(k, "color", at + Vector3.UP * float(y), 0.115, 0.025, 12, iron)
	_disc(k, "color", 0.085, at.y + 0.132, Color("#2a1c12"), Vector2(at.x, at.z))
	for sx in [-0.095, 0.095]:
		VBld._beam(k, "color", at + Vector3(sx, 0.11, 0), at + Vector3(0, 0.2, 0), 0.016, iron)


## A small gabled roof over the windlass, set back and shallow so the camera sees into the well, its shingles laid in
## overlapping rows, barge boards at the ends and a ridge beam.
static func _roof(k: VBld.Kit, col: Color, wood: Color, rng: RandomNumberGenerator) -> void:
	var half := 1.0
	var eave := 1.58
	var ridge := 1.9
	var run := 0.4
	var z := -0.14
	for side in [-1.0, 1.0]:
		var foot := Vector3(0, eave, z + side * run)
		var crest := Vector3(0, ridge, z)
		var n := Vector3(0, run, side * (ridge - eave)).normalized()
		for row in 4:
			var lo := foot.lerp(crest, float(row) / 4.0) + n * 0.035
			var hi := foot.lerp(crest, minf(1.0, float(row + 1) / 4.0 + 0.06)) + n * 0.008
			var shade := col.darkened(rng.randf_range(0.0, 0.12))
			k.poly("shingle", [lo + Vector3.LEFT * half, lo + Vector3.RIGHT * half, hi + Vector3.RIGHT * half,
				hi + Vector3.LEFT * half], n, shade, Vector3.RIGHT)
			k.poly("planks", [lo + Vector3.LEFT * half, lo + Vector3.RIGHT * half, lo + Vector3.RIGHT * half - n * 0.035,
				lo + Vector3.LEFT * half - n * 0.035], Vector3(0, 0, side), shade.darkened(0.3))
		# the underside
		k.poly("planks", [foot + Vector3.LEFT * half, foot + Vector3.RIGHT * half, crest + Vector3.RIGHT * half,
			crest + Vector3.LEFT * half], -n, wood.darkened(0.25))
		for sx in [-half, half]:
			VBld._beam(k, "planks", foot + Vector3(sx, 0.015, 0), crest + Vector3(sx, 0.015, 0), 0.09, wood)
	for sx in [-0.82, 0.82]:
		k.poly("planks", [Vector3(sx, eave, z - run), Vector3(sx, eave, z + run), Vector3(sx, ridge - 0.02, z)],
			Vector3(signf(sx), 0, 0), wood.lightened(0.08))
		k.poly("planks", [Vector3(sx, eave, z - run), Vector3(sx, eave, z + run), Vector3(sx, ridge - 0.02, z)],
			Vector3(-signf(sx), 0, 0), wood.darkened(0.2))
	k.box("planks", Vector3(0, ridge + 0.02, z), Vector3(half * 2.0 + 0.08, 0.09, 0.11), wood.darkened(0.1), true)


## A block of a ring between angles a0 and a1 (0 = +z), radii r0..r1 and heights y0..y1, in `steps` flat segments:
## its outer and inner faces, top, underside and, for less than a full turn, its two ends.
static func _wedge(k: VBld.Kit, mat: String, a0: float, a1: float, r0: float, r1: float, y0: float, y1: float,
		col: Color, steps: int) -> void:
	var at := func(a: float, r: float, y: float) -> Vector3: return Vector3(sin(a) * r, y, cos(a) * r)
	for i in steps:
		var b0 := lerpf(a0, a1, float(i) / float(steps))
		var b1 := lerpf(a0, a1, float(i + 1) / float(steps))
		var mid: Vector3 = at.call((b0 + b1) / 2.0, 1.0, 0.0)
		var along := Vector3(mid.z, 0, -mid.x)
		k.poly(mat, [at.call(b0, r1, y0), at.call(b1, r1, y0), at.call(b1, r1, y1), at.call(b0, r1, y1)], mid, col)
		k.poly(mat, [at.call(b0, r0, y0), at.call(b1, r0, y0), at.call(b1, r0, y1), at.call(b0, r0, y1)], -mid,
			col.darkened(0.3))
		k.poly(mat, [at.call(b0, r0, y1), at.call(b1, r0, y1), at.call(b1, r1, y1), at.call(b0, r1, y1)], Vector3.UP, col)
		if y0 > 0.1:
			k.poly(mat, [at.call(b0, r0, y0), at.call(b1, r0, y0), at.call(b1, r1, y0), at.call(b0, r1, y0)],
				Vector3.DOWN, col.darkened(0.25))
		if a1 - a0 < TAU - 0.01:
			if i == 0:
				k.poly(mat, [at.call(b0, r0, y0), at.call(b0, r1, y0), at.call(b0, r1, y1), at.call(b0, r0, y1)], -along, col.darkened(0.12))
			if i == steps - 1:
				k.poly(mat, [at.call(b1, r0, y0), at.call(b1, r1, y0), at.call(b1, r1, y1), at.call(b1, r0, y1)], along, col.darkened(0.12))


static func _disc(k: VBld.Kit, mat: String, r: float, y: float, col: Color, c := Vector2.ZERO) -> void:
	for i in 20:
		var a0 := TAU * float(i) / 20.0
		var a1 := TAU * float(i + 1) / 20.0
		k.poly(mat, [Vector3(c.x, y, c.y), Vector3(c.x + sin(a0) * r, y, c.y + cos(a0) * r),
			Vector3(c.x + sin(a1) * r, y, c.y + cos(a1) * r)], Vector3.UP, col)
