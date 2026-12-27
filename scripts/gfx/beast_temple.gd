extends RefCounted
## The Beast Center: the same small temple in every town (it works by magic, not machines; see room_builder.gd's
## ancient rooms and world.gd's relics for its inside). A squat eight-sided drum of grey stone on a plinth, a broad
## base course around its foot, a gabled entrance with terracotta eaves and a carved paw roundel,
## and a blue arched door between stone pilasters and lanterns. Above, stepped terracotta tiers and
## a little red drum support the golden thatched dome, topped with a coral and teal crest.
##
## Sealed all round like every building (AGENTS.md "Building exteriors and scale"): a closed shell with capped tops,
## the door a closed leaf set just inside its arch, at least house_models.gd DOOR_H tall.

const VBld = preload("res://scripts/gfx/voxel_buildings.gd")
const HouseModels = preload("res://scripts/gfx/house_models.gd")
const Trim = preload("res://scripts/gfx/scaraba_trim.gd")

const STONE := Color("#b9b5ad")
const STONE_DARK := Color("#9c978e")
const TERRACOTTA := Color("#c4664c")
const RED := Color("#a8443a")
const GOLD := Color("#d8a848")
const THATCH := Color("#d6aa52")
const TEAL := Color("#5ccfc4")
const BRONZE := Color("#a68050")
const GLAZE := Color("#487b75")
const LIMESTONE := Color("#d1c4ac")
const CORAL := Color("#e0785a")
## The door is blue, like every front door you can walk through.
const DOOR_BLUE := Color("#3a68b8")

## The doorway: a full-size door (house_models.gd DOOR_H, 1.8) with room to spare, under a round arch.
const DOOR_W := 1.0
const DOOR_TALL := 2.05
## How tall the drum's wall stands above the plinth.
const WALL := 3.3
const PLINTH := 0.28

static var _cache := {}


static var _stone: ShaderMaterial


static func aged_stone() -> ShaderMaterial:
	if _stone == null:
		_stone = ShaderMaterial.new()
		_stone.resource_name = "Temple aged stone"
		_stone.shader = preload("res://scripts/gfx/temple_stone.gdshader")
		_stone.set_shader_parameter("albedo_tex", load("res://assets/exteriors/cove_detail/grain.png"))
		_stone.set_shader_parameter("normal_tex", load("res://assets/exteriors/cove_detail/grain_n.png"))
	return _stone


## The temple for a building dictionary (w, d, door, x, seed, low, step_drop). Sets b["height"] to its wall's top.
## `step_drop` is how far the ground in front of the door lies below the temple's base (its door tile is a doorstep,
## raised like the turf, while the path before it isn't): the step and planters reach down to it, so the hero's feet
## stand on the step's top rather than sinking through it, and nothing floats.
static func build(b: Dictionary, scaraba := false) -> Node3D:
	var plot_width: float = b["w"]
	var d: float = b["d"]
	var door_lx: float = float(b["door"].x) + 0.5 - (float(b["x"]) + plot_width / 2.0)
	# An even-width plot has no middle tile. Fit the whole temple symmetrically around
	# the walkable door tile, using the nearer plot edge to set the width.
	var w := plot_width - 2.0 * absf(door_lx)
	var low: bool = b.get("low", false)
	var drop := maxf(0.0, float(b.get("step_drop", 0.0)))
	b["height"] = PLINTH + WALL
	var key := "%d:%d:%s:%.2f:%s" % [int(w * 10), int(d * 10), low, drop, scaraba]
	var node := Node3D.new()
	var meshes: Array = _cache.get(key, [])
	if meshes.is_empty():
		var k := VBld.Kit.new()
		var leaf := VBld.Kit.new()
		# the same shape and colours in every town, the stone weathered with age (temple_stone.gdshader)
		k.material_overrides["color"] = aged_stone()
		_shell(k, leaf, w, d, low, drop, scaraba)
		meshes = [k.mesh(), leaf.mesh()]
		_cache[key] = meshes
	for m in meshes:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.position.x = door_lx
		node.add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = Color("#ffd8a0")
	l.light_energy = 0.7
	l.omni_range = 3.5
	l.position = Vector3(door_lx, 1.6, d / 2.0 + 0.6)
	node.add_child(l)
	return node


const PORTAL_DEPTH := 0.32


## The drum's front face (z), set back so its portal stands within the plot.
static func _front(d: float) -> float:
	return d / 2.0 - 0.1 - PORTAL_DEPTH


## The eight corners of a chamfered rectangle (half sizes hx, hz, corners cut by c), in order round it, at height y.
static func _ring(hx: float, hz: float, c: float, y: float, cz := 0.0) -> Array:
	return [Vector3(-hx + c, y, hz + cz), Vector3(hx - c, y, hz + cz), Vector3(hx, y, hz - c + cz), Vector3(hx, y, -hz + c + cz),
		Vector3(hx - c, y, -hz + cz), Vector3(-hx + c, y, -hz + cz), Vector3(-hx, y, -hz + c + cz), Vector3(-hx, y, hz - c + cz)]


## Mortar shows between the blocks: this much darker than the stone.
const MORTAR := 0.3


## Lays smooth stone blocks over a wall face (its corners: bottom left, bottom right, top right, top left, as seen
## from outside, facing `n`): courses `row` tall, blocks about `run` long and staggered course by course, each a
## touch proud of the face with a narrow joint round it where the darker mortar face shows, and each its own faint
## shade of `col`, so the wall reads as dressed blocks without any grainy texture.
static func _blocks_on(k: VBld.Kit, q: Array, n: Vector3, col: Color, row := 0.42, run := 0.82) -> void:
	var p00: Vector3 = q[0]
	var p10: Vector3 = q[1]
	var p11: Vector3 = q[2]
	var p01: Vector3 = q[3]
	var tall := ((p01 - p00).length() + (p11 - p10).length()) / 2.0
	var wide := ((p10 - p00).length() + (p11 - p01).length()) / 2.0
	if tall < 0.05 or wide < 0.05:
		return
	var rows := maxi(1, int(round(tall / row)))
	var cols := maxi(1, int(round(wide / run)))
	var out := n.normalized() * 0.012
	var gap_v := 0.016 / tall
	var gap_u := 0.016 / wide
	for r in rows:
		var v0 := float(r) / rows + gap_v
		var v1 := float(r + 1) / rows - gap_v
		# every other course starts half a block along
		var shift := 0.5 if r % 2 == 1 else 0.0
		var edges := [0.0]
		for c in range(1, cols + 1):
			var e := (c - shift) / cols
			if e > 0.0 and e < 1.0:
				edges.append(e)
		edges.append(1.0)
		for i in edges.size() - 1:
			var u0: float = edges[i] + (gap_u if i > 0 else 0.0)
			var u1: float = edges[i + 1] - (gap_u if i < edges.size() - 2 else 0.0)
			if u1 - u0 < 0.02:
				continue
			var h := absi(hash(Vector3i(r, i, int(p00.x * 7.0 + p00.z * 13.0)))) % 1000 / 1000.0
			var bc := col.darkened(0.05 * h) if h < 0.5 else col.lightened(0.05 * (h - 0.5))
			var pts := []
			for uv in [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]:
				var lo: Vector3 = p00.lerp(p10, uv.x)
				var hi: Vector3 = p01.lerp(p11, uv.x)
				pts.append(lo.lerp(hi, uv.y) + out)
			k.poly("color", pts, n, bc)


## A closed eight-sided block from y0 to y1, its top ring smaller by `shrink` (a step or a batter), capped on top.
static func _block(k: VBld.Kit, mat: String, hx: float, hz: float, c: float, y0: float, y1: float, col: Color, shrink := 0.0, cz := 0.0, blocks := false) -> void:
	var lo := _ring(hx, hz, c, y0, cz)
	var hi := _ring(hx - shrink, hz - shrink, maxf(0.05, c - shrink * 0.4), y1, cz)
	for i in 8:
		var a: Vector3 = lo[i]
		var b: Vector3 = lo[(i + 1) % 8]
		var mid := (a + b) / 2.0 - Vector3(0, 0, cz)
		var n := Vector3(mid.x, 0, mid.z).normalized() + Vector3(0, shrink / maxf(0.01, y1 - y0) * 0.5, 0)
		var face := [a, b, hi[(i + 1) % 8], hi[i]]
		if blocks:
			k.poly(mat, face, n, col.darkened(MORTAR))
			_blocks_on(k, face, n, col)
		else:
			k.poly(mat, face, n, col)
	# the top, as a fan from its middle
	var top := Vector3(0, y1, cz)
	for i in 8:
		k.poly(mat, [top, hi[i], hi[(i + 1) % 8]], Vector3.UP, col.lightened(0.04))


## A round band (n sides) from radius r0 at y0 to r1 at y1, capped on top when r1 > 0.
static func _frustum(k: VBld.Kit, mat: String, c: Vector3, r0: float, r1: float, y0: float, y1: float, col: Color, sides := 12) -> void:
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p := [c + Vector3(cos(a0) * r0, y0, sin(a0) * r0), c + Vector3(cos(a1) * r0, y0, sin(a1) * r0),
			c + Vector3(cos(a1) * r1, y1, sin(a1) * r1), c + Vector3(cos(a0) * r1, y1, sin(a0) * r1)]
		var am := (a0 + a1) / 2.0
		var n := Vector3(cos(am), (r0 - r1) / maxf(0.01, y1 - y0), sin(am))
		if r1 <= 0.001:
			k.poly(mat, [p[0], p[1], p[2]], n, col)
		else:
			k.poly(mat, p, n, col)
	if r1 > 0.001:
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			k.poly(mat, [c + Vector3(0, y1, 0), c + Vector3(cos(a0) * r1, y1, sin(a0) * r1), c + Vector3(cos(a1) * r1, y1, sin(a1) * r1)], Vector3.UP, col)
	# the underside, so a band that overhangs (an eave) is never seen through from below
	if r0 > r1:
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			k.poly(mat, [c + Vector3(0, y0, 0), c + Vector3(cos(a1) * r0, y0, sin(a1) * r0), c + Vector3(cos(a0) * r0, y0, sin(a0) * r0)], Vector3.DOWN, col.darkened(0.3))


static func _shell(k: VBld.Kit, leaf: VBld.Kit, w: float, d: float, low: bool, drop := 0.0, scaraba := false) -> void:
	var hx := w / 2.0 - 0.12
	var front := _front(d)
	var back := -d / 2.0 + 0.12
	var hz := (front - back) / 2.0
	var cz := (front + back) / 2.0
	var ch := minf(hx, hz) * 0.42
	# the plinth and the broad base course round the drum's foot
	_block(k, "color", hx + 0.08, hz + 0.08, ch + 0.04, 0.0, PLINTH, STONE_DARK, 0.0, cz)
	_block(k, "color", hx, hz, ch, PLINTH, PLINTH + 1.05, STONE.darkened(0.04), 0.0, cz, true)
	# the drum, battered in a little, and a course above it
	var drum := Color("#dfb380") if scaraba else STONE
	_block(k, Trim.CLAY if scaraba else "color", hx - 0.1, hz - 0.1, ch - 0.04, PLINTH + 1.05, PLINTH + WALL, drum, 0.06, cz, not scaraba)
	var top := PLINTH + WALL
	_block(k, "color", hx - 0.08, hz - 0.08, ch - 0.04, top, top + 0.16, STONE.lightened(0.06), 0.0, cz)
	if scaraba:
		var edge := _ring(hx - 0.13, hz - 0.13, ch - 0.06, 0.0, cz)
		Trim.ring(k, edge.map(func(p: Vector3) -> Vector2: return Vector2(p.x, p.z)), Vector2(0, cz), top - 0.34)
	top += 0.16
	# the stepped terracotta tiers
	var s := 0.6 if low else 1.0
	var rx := hx - 0.35
	var rz := hz - 0.35
	for i in 3:
		var h := 0.24 * s
		_block(k, "color", rx, rz, minf(rx, rz) * 0.42, top, top + h, TERRACOTTA.darkened(i * 0.05), 0.0, cz)
		top += h
		rx -= 0.28
		rz -= 0.28
	# the little red drum ringed with posts, and the golden thatched dome over it in two layers
	var r := clampf(minf(rx, rz) * 0.85, 0.6, 1.3)
	var c := Vector3(0, 0, cz)
	_frustum(k, "color", c, r, r, top, top + 0.55 * s, RED, 12)
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		k.box("planks", c + Vector3(cos(a) * (r + 0.03), top + 0.275 * s, sin(a) * (r + 0.03)), Vector3(0.1, 0.55 * s, 0.1), GOLD.darkened(0.25))
	top += 0.55 * s
	_frustum(k, "color", c, r + 0.4, r * 0.75, top - 0.06, top + 0.3 * s, THATCH.darkened(0.06), 14)
	_frustum(k, "color", c, r * 0.8, r * 0.38, top + 0.24 * s, top + 0.62 * s, THATCH, 14)
	_frustum(k, "color", c, r * 0.4, 0.12, top + 0.58 * s, top + 0.78 * s, THATCH.lightened(0.06), 14)
	top += 0.78 * s
	# the crest: coral petals round a teal jewel
	var crest := c + Vector3(0, top + 0.28, 0.02)
	k.box("color", c + Vector3(0, top + 0.06, 0), Vector3(0.22, 0.12, 0.22), TERRACOTTA)
	for i in 8:
		var a := TAU * i / 8.0
		var tip := crest + Vector3(cos(a) * 0.3, sin(a) * 0.3, 0)
		var side := Vector3(-sin(a), cos(a), 0) * 0.08
		k.poly("color", [crest + side, tip, crest - side], Vector3(0, 0, 1), CORAL)
		k.poly("color", [crest + side, crest - side, tip], Vector3(0, 0, -1), CORAL.darkened(0.15))
	k.box("glow", crest + Vector3(0, 0, 0.02), Vector3(0.14, 0.14, 0.1), TEAL)
	_portal(k, leaf, front, hx, drop, scaraba)


## The projecting entrance sits against the drum's closed front wall.
static func _portal(k: VBld.Kit, leaf: VBld.Kit, front: float, hx: float, drop := 0.0, scaraba := false) -> void:
	var hw := clampf(1.45, 1.1, hx - 0.25)
	var zf := front + PORTAL_DEPTH
	var y0 := PLINTH
	var eave := y0 + 3.02
	var peak := eave + hw * 0.55
	var stone := STONE.lightened(0.04)
	var back := front - 0.10
	k.box("color", Vector3(0, (y0 + eave) / 2.0, (zf + back) / 2.0),
		Vector3(hw * 2.0, eave - y0, zf - back), stone.darkened(MORTAR))
	_blocks_on(k, [Vector3(-hw, y0, zf), Vector3(hw, y0, zf), Vector3(hw, eave, zf), Vector3(-hw, eave, zf)], Vector3.BACK, stone)
	k.poly("color", [Vector3(-hw, eave, zf), Vector3(hw, eave, zf), Vector3(0, peak, zf)], Vector3.BACK, LIMESTONE)
	k.poly("color", [Vector3(-hw, eave, back), Vector3(hw, eave, back), Vector3(0, peak, back)], Vector3.FORWARD, stone)
	for side: float in [-1.0, 1.0]:
		var ex := side * hw
		_blocks_on(k, [Vector3(ex, y0, zf), Vector3(ex, y0, back), Vector3(ex, eave, back), Vector3(ex, eave, zf)], Vector3(side, 0, 0), stone, 0.42, 0.4)
		k.poly("color", [Vector3(ex, eave, zf), Vector3(0, peak, zf), Vector3(0, peak, back), Vector3(ex, eave, back)],
			Vector3(side * (peak - eave), hw, 0), stone)
	_canopy(k, 0, hw, zf, back, eave, peak)
	_portal_trim(k, 0, hw, zf, eave, scaraba)
	_doorway(k, leaf, 0, zf)
	# a squared step before the door, laid square to the portal: a broad slab flush with the ground the hero stands on
	# in front (its top only a hair above it, so feet rest on it), and a narrower half-step up to the sill that stays
	# inside the door's own tile
	var ground := -drop
	var tread := ground + 0.03
	k.box("color", Vector3(0, (ground - 0.15 + tread) / 2.0, zf + 0.29), Vector3(1.8, tread - ground + 0.15, 1.18), STONE_DARK.lightened(0.05))
	var half := (tread + y0) / 2.0
	k.box("color", Vector3(0, (tread + half) / 2.0, zf + 0.03), Vector3(1.06, half - tread, 0.6), STONE_DARK.lightened(0.08))
	# the planters of agaves either side, against the drum's base course
	for sx: float in [-1.0, 1.0]:
		var px := sx * (hw + 0.55)
		if absf(px) > hx - 0.3:
			continue
		_planter(k, Vector3(px, -drop - 0.08, front + 0.22))

## Continuous terracotta slopes with a bronze edge and a closed underside.
static func _canopy(k: VBld.Kit, x: float, hw: float, zf: float, back: float, eave: float, peak: float) -> void:
	var near := zf + 0.14
	var slope := (peak - eave) / hw
	var ridge := Vector3(x, peak + 0.20, near)
	var depth := Vector3(0, 0, back - near)
	var thickness := Vector3.DOWN * 0.22
	for side: float in [-1.0, 1.0]:
		var edge := ridge + Vector3(side * (hw + 0.24), -slope * (hw + 0.24), 0)
		var normal := Vector3(side * slope, 1, 0)
		k.poly("tile", [ridge, edge, edge + depth, ridge + depth], normal, TERRACOTTA, Vector3.BACK)
		k.poly("color", [ridge + thickness, edge + thickness, edge + depth + thickness, ridge + depth + thickness],
			-normal, STONE_DARK.darkened(0.22))
		k.poly("color", [edge, edge + depth, edge + depth + thickness, edge + thickness], Vector3(side, 0, 0), TERRACOTTA.darkened(0.22))
		k.poly("color", [ridge, edge, edge + thickness, ridge + thickness], Vector3.BACK, TERRACOTTA.darkened(0.23))
		k.poly("color", [ridge + depth, edge + depth, edge + depth + thickness, ridge + depth + thickness],
			Vector3.FORWARD, TERRACOTTA.darkened(0.23))
		var upper := Vector3(0, -0.025, 0.004)
		var lower := Vector3(0, -0.065, 0.004)
		k.poly("color", [ridge + upper, edge + upper, edge + lower, ridge + lower], Vector3.BACK, GOLD.darkened(0.14))
	var inset_peak := Vector3(x, peak - 0.16, zf + 0.022)
	var inset_edge := hw - 0.30
	k.poly("color", [Vector3(x - inset_edge, eave + 0.02, inset_peak.z), Vector3(x + inset_edge, eave + 0.02, inset_peak.z), inset_peak],
		Vector3.BACK, STONE_DARK.lightened(0.09))

static func _portal_trim(k: VBld.Kit, x: float, hw: float, zf: float, eave: float, scaraba := false) -> void:
	var band_y := eave - 0.18
	var width := hw * 2.0
	k.box("color", Vector3(x, band_y, zf + 0.025), Vector3(width, 0.17, 0.12), GLAZE.darkened(0.19), true)
	for dy: float in [-0.10, 0.10]:
		k.box("color", Vector3(x, band_y + dy, zf + 0.035), Vector3(width + 0.08, 0.045, 0.16), LIMESTONE, true)
	_paw_roundel(k, Vector3(x, eave + 0.155, zf + 0.126))
	if scaraba:
		Trim.frieze(k, Vector3(x - hw, band_y - 0.085, zf + 0.09),
			Vector3(x + hw, band_y - 0.085, zf + 0.09), Vector3.BACK, 0.17)
	for side: float in [-1.0, 1.0]:
		if not scaraba:
			for offset: float in [0.51, 0.79, 1.07]:
				var tile := Vector3(x + side * offset * hw / 1.45, band_y, zf + 0.088)
				k.poly("color", [tile + Vector3.UP * 0.055, tile + Vector3.RIGHT * 0.078,
					tile + Vector3.DOWN * 0.055, tile + Vector3.LEFT * 0.078], Vector3.BACK, BRONZE.lightened(0.22))
		var px := x + side * (hw - 0.15)
		var bottom := PLINTH + 0.25
		var top := band_y - 0.27
		var shaft := Vector3(px, (bottom + top) / 2.0, zf + 0.04)
		k.box(Trim.CLAY if scaraba else "color", shaft, Vector3(0.34 if scaraba else 0.23, top - bottom, 0.13), LIMESTONE.darkened(0.12))
		for dx: float in [-0.071, 0.071]:
			k.box("color", shaft + Vector3(dx, 0, 0.066), Vector3(0.043, top - bottom, 0.036), LIMESTONE)
		k.box("color", Vector3(px, PLINTH + 0.10, zf + 0.06), Vector3(0.37, 0.20, 0.21), STONE_DARK)
		k.box("color", Vector3(px, PLINTH + 0.225, zf + 0.06), Vector3(0.32, 0.07, 0.19), LIMESTONE)
		k.box("color", Vector3(px, top + 0.06, zf + 0.057), Vector3(0.30, 0.12, 0.17), LIMESTONE.darkened(0.1))
		k.box("color", Vector3(px, top + 0.145, zf + 0.065), Vector3(0.38, 0.07, 0.20), LIMESTONE, true)
		_lantern(k, Vector3(x + side * (hw - 0.41), PLINTH + 1.62, zf))

static func _paw_roundel(k: VBld.Kit, face: Vector3) -> void:
	var radius := 0.34
	var depth := Vector3.FORWARD * 0.13
	for i in 20:
		var a := TAU * i / 20.0
		var b := TAU * (i + 1) / 20.0
		var p := Vector3(cos(a), sin(a), 0)
		var q := Vector3(cos(b), sin(b), 0)
		var start := face + p * radius
		var end := face + q * radius
		k.poly("color", [start, end, end + depth, start + depth], p + q, BRONZE.darkened(0.18))
	VBld._disc(k, "color", face, radius, radius, 20, BRONZE)
	VBld.shrine_emblem(k, face, 0.28)

static func _lantern(k: VBld.Kit, at: Vector3) -> void:
	var metal := Color("#534436")
	var lamp := at + Vector3(0, 0, 0.17)
	k.box("color", at + Vector3(0, 0.04, 0.03), Vector3(0.13, 0.28, 0.08), metal)
	k.box("color", at + Vector3(0, 0.11, 0.115), Vector3(0.075, 0.05, 0.18), BRONZE, true)
	k.box("color", lamp, Vector3(0.15, 0.20, 0.15), Color("#f5ce8b"), true)
	for dx: float in [-0.076, 0.076]:
		for dz: float in [-0.076, 0.076]:
			k.box("color", lamp + Vector3(dx, 0, dz), Vector3(0.024, 0.22, 0.024), metal)
	k.box("color", lamp + Vector3.DOWN * 0.113, Vector3(0.20, 0.045, 0.20), metal, true)
	k.box("color", lamp + Vector3.UP * 0.114, Vector3(0.22, 0.045, 0.22), metal, true)
	_frustum(k, "color", Vector3(lamp.x, 0, lamp.z), 0.15, 0.045, lamp.y + 0.135, lamp.y + 0.215, GLAZE, 8)

static func _doorway(k: VBld.Kit, leaf: VBld.Kit, x: float, zf: float) -> void:
	var y0 := PLINTH
	var rad := DOOR_W / 2.0
	var rim := 0.24
	var spring := y0 + DOOR_TALL - rad
	var jamb := LIMESTONE.darkened(0.22)
	var arch := Vector3(x, spring, zf + 0.095)
	for side: float in [-1.0, 1.0]:
		var jamb_x := x + side * (rad + rim / 2.0)
		k.box("color", Vector3(jamb_x, (y0 + spring) / 2.0, zf + 0.04), Vector3(rim, spring - y0, 0.11), jamb)
		k.box("color", Vector3(x + side * (rad + 0.027), (y0 + spring) / 2.0, zf + 0.054),
			Vector3(0.053, spring - y0, 0.092), STONE_DARK.darkened(0.2))
		k.box("color", Vector3(jamb_x, spring - 0.05, zf + 0.052), Vector3(rim + 0.045, 0.11, 0.13), LIMESTONE)
		k.box("color", Vector3(jamb_x, y0 + 0.085, zf + 0.052), Vector3(rim + 0.045, 0.17, 0.13), LIMESTONE.darkened(0.1))
		for height: float in [0.48, 0.94]:
			k.box("color", Vector3(jamb_x, y0 + height, zf + 0.096), Vector3(rim - 0.06, 0.018, 0.012), jamb.darkened(0.18))
	var dz := zf + 0.054
	var head := Vector3(x, spring, dz)
	leaf.box("color", Vector3(x, (y0 + spring) / 2.0, dz - 0.022), Vector3(DOOR_W, spring - y0, 0.044), DOOR_BLUE)
	var segments := 12
	for i in segments:
		var a0 := PI * i / segments
		var a1 := PI * (i + 1) / segments
		var from := Vector3(cos(a0), sin(a0), 0)
		var to := Vector3(cos(a1), sin(a1), 0)
		var outer_from := arch + from * (rad + rim)
		var outer_to := arch + to * (rad + rim)
		var inner_from := arch + from * (rad + 0.055)
		var inner_to := arch + to * (rad + 0.055)
		k.poly("color", [inner_from, outer_from, outer_to, inner_to], Vector3.BACK, jamb.lightened(0.08 if i % 2 == 0 else 0.16))
		var setback := Vector3.FORWARD * 0.095
		k.poly("color", [outer_from, outer_to, outer_to + setback, outer_from + setback], from + to, jamb)
		var bevel := arch + Vector3.FORWARD * 0.03
		k.poly("color", [bevel + from * rad, inner_from, inner_to, bevel + to * rad], Vector3.BACK, STONE_DARK.darkened(0.2))
		leaf.poly("color", [head, head + from * rad, head + to * rad], Vector3.BACK, DOOR_BLUE)
	k.box("color", Vector3(x, spring + rad + 0.19, zf + 0.083), Vector3(0.16, 0.19, 0.09), LIMESTONE)
	for bx: float in [-0.25, 0.0, 0.25]:
		var top := spring + sqrt(rad * rad - bx * bx) - 0.025
		var joint := Vector3(x + bx, (y0 + top) / 2.0, dz + 0.002)
		leaf.box("color", joint, Vector3(0.015, top - y0, 0.004), DOOR_BLUE.darkened(0.29))
		leaf.box("color", joint + Vector3.RIGHT * 0.015, Vector3(0.012, top - y0, 0.004), DOOR_BLUE.lightened(0.11))
	for height: float in [0.41, 1.34]:
		var at := Vector3(x, y0 + height, dz + 0.012)
		leaf.poly("color", [at + Vector3(-0.46, -0.042, 0), at + Vector3(0.42, -0.020, 0),
			at + Vector3(0.42, 0.020, 0), at + Vector3(-0.46, 0.042, 0)], Vector3.BACK, Color("#3c3534"))
		for bx: float in [-0.39, -0.07, 0.34]:
			leaf.box("color", at + Vector3(bx, 0, 0.004), Vector3(0.027, 0.027, 0.01), BRONZE)
	var grip := Vector3(x + 0.31, y0 + 0.96, dz + 0.02)
	leaf.box("color", grip, Vector3(0.12, 0.19, 0.039), BRONZE.darkened(0.22))
	VBld._disc(leaf, "color", grip + Vector3.BACK * 0.027, 0.045, 0.051, 10, GOLD)
	VBld._disc(leaf, "color", grip + Vector3.BACK * 0.030, 0.024, 0.029, 10, BRONZE.darkened(0.4))

## Raised ceramic rim around the soil, with folded agave leaves.
static func _planter(k: VBld.Kit, foot: Vector3) -> void:
	var lip := PLINTH + 0.36
	var pot := TERRACOTTA.darkened(0.18)
	var center := Vector3(foot.x, lip, foot.z)
	k.box("color", Vector3(foot.x, (foot.y + lip) / 2.0, foot.z), Vector3(0.64, lip - foot.y, 0.34), pot)
	k.box("color", center + Vector3.DOWN * 0.085, Vector3(0.68, 0.055, 0.38), GLAZE)
	for side: float in [-1.0, 1.0]:
		k.box("color", center + Vector3(0, 0.015, side * 0.175), Vector3(0.70, 0.07, 0.052), pot.lightened(0.19))
		k.box("color", center + Vector3(side * 0.324, 0.015, 0), Vector3(0.052, 0.07, 0.30), pot.lightened(0.19))
	k.box("color", center + Vector3.UP * 0.006, Vector3(0.60, 0.012, 0.30), Color("#5a3e2a"))
	for j in 7:
		var a := TAU * j / 7.0 + 0.3
		var f := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-f.z, 0, f.x) * 0.051
		var stem := center + Vector3.UP * 0.012
		var tip := stem + Vector3(f.x * 0.26, 0.30 + 0.055 * (j % 3), f.z * 0.15)
		var fold := stem.lerp(tip, 0.44) - f * 0.027
		var normal := f + Vector3.UP * 0.5
		k.poly("color", [stem - side, fold, tip], normal, Color("#5d9870"))
		k.poly("color", [stem + side, fold, tip], normal, Color("#86b47e"))
		k.poly("color", [stem - side, stem + side, tip], -normal, Color("#557c56"))
