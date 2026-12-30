extends RefCounted
## The Temple of Tides: a little sea shrine in its bridge's style (temple_props.gd ornate_bridge): cream limestone,
## lagoon-teal rails and domes, gilt trim, scallop shells and pearls. Two low rounded terraces carry the sanctuary,
## with its columns and arched door, under a ribbed dome. Built in game units on the temple's plot, centred, its grand
## stair climbing from the door tile at the front (+z, towards the camera). Kept low so the door and dome show.

const VBld = preload("res://scripts/gfx/voxel_buildings.gd")
const VA = preload("res://scripts/gfx/voxel_assets.gd")
const Shapes = preload("res://scripts/gfx/boat_shapes.gd")
const Temple = preload("res://scripts/gfx/temple_props.gd")

const LIMESTONE := Temple.LIMESTONE
const SANDSTONE := Temple.SANDSTONE
const LAGOON := Temple.LAGOON
const CELADON := Temple.CELADON
const GILT := Temple.GILT
const CREAM := Color("#f6e3bd")
const SHELL := Color("#ffdaa0")
const PEARL := Color("#fff2ca")
const CORAL := Color("#ff9a86")
const GLASS := Color("#9fe6ee")
const DUSK := Color("#123a48")

## the terraces' tops
const LOW := 0.85
const HIGH := 1.35

static var _mesh: ArrayMesh


static func build(node: Node3D, w: float, d: float, door_lx: float) -> void:
	if _mesh == null:
		_mesh = _model()
	# (modelled for a 16 by 17 plot)
	var s := minf(w / 16.0, d / 17.0)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	mi.scale = Vector3.ONE * s
	mi.position = Vector3(door_lx, 0, (d / 2.0) - 8.5 * s)
	node.add_child(mi)
	_garden(node, s, door_lx, mi.position.z)


static func _model() -> ArrayMesh:
	var k := Temple._bridge_kit()
	# the terraces, each with its rail, broken at the front for the stair
	_terrace(k, Vector2(12.6, 12.4), -0.3, 0.0, LOW, 0.6)
	_terrace(k, Vector2(9.4, 8.4), -0.4, LOW, HIGH - LOW, 0.5)
	_rail_loop(k, Vector2(12.2, 12.0), -0.3, LOW, 0.5, 1.75)
	_stair(k, 8.7, 5.85, 0.0, LOW, 2.9)
	_stair(k, 4.9, 3.75, LOW, HIGH, 2.5)
	for x: int in [-1, 1]:
		# the flight's cheeks: a teal rail sweeping down to a pearl at its foot
		var top := Vector3(x * 1.67, LOW, 5.9)
		var foot := Vector3(x * 1.67, 0.0, 8.3)
		var mid := top.lerp(foot, 0.5) - Vector3.UP * 0.12
		Shapes.tube(k, "limestone", [top, mid, foot], 0.16, LIMESTONE, 6)
		var rail := [top + Vector3.UP * 0.57, mid + Vector3.UP * 0.52, foot + Vector3.UP * 0.57]
		Shapes.tube(k, "color", rail, 0.085, LAGOON, 6)
		for i in range(1, 8):
			var t := i / 8.0
			var base: Vector3 = top.lerp(mid, t * 2.0) if t < 0.5 else mid.lerp(foot, t * 2.0 - 1.0)
			_spindle(k, base)
		_post(k, foot + Vector3.UP * 0.12)
		_post(k, top)
		# a shell fountain either side of the stair's foot
		_fountain(k, Vector3(x * 3.3, 0, 7.2))
		# little lamp posts at the terraces' corners and beside the upper flight
		_post(k, Vector3(x * 1.45, HIGH, 3.75))
		# flower bowls on the upper terrace
		_flower_bowl(k, Vector3(x * 3.55, HIGH, 2.9))
		# scallops along the lower terrace's face
		for sx: float in [3.3, 5.0]:
			_shell(k, Vector3(x * sx, 0.40, 5.93), 0.30)
		_shell(k, Vector3(x * 2.9, LOW + 0.25, 3.82), 0.17)
	_sanctuary(k)
	return k.mesh()


static func _terrace(k: VBld.Kit, size: Vector2, z: float, y: float, h: float, corner: float) -> void:
	var c := Vector3(0, y, z)
	Shapes.slab(k, "limestone", c, size, h - 0.1, corner, 0.02, SANDSTONE, 2)
	Shapes.slab(k, "limestone", c, size + Vector2.ONE * 0.16, 0.18, corner + 0.08, 0.03, CREAM, 2)
	Shapes.slab(k, "limestone", c + Vector3.UP * (h - 0.16), size + Vector2.ONE * 0.22, 0.16, corner + 0.11, 0.035, LIMESTONE, 2)
	var edge := Shapes.rounded_path(c + Vector3.UP * (h - 0.19), size + Vector2.ONE * 0.08, corner + 0.04, 2)
	Shapes.tube(k, "color", edge, 0.055, LAGOON, 4, true)
	var line := Shapes.rounded_path(c + Vector3.UP * (h - 0.29), size + Vector2.ONE * 0.04, corner + 0.02, 2)
	Shapes.tube(k, "color", line, 0.02, GILT, 4, true)


static func _spindle(k: VBld.Kit, p: Vector3) -> void:
	Shapes.lathe(k, "limestone", p, [Vector2(0.075, 0.07), Vector2(0.048, 0.2),
		Vector2(0.048, 0.4), Vector2(0.075, 0.56)], LIMESTONE, 6)


## The bridge's pearl post.
static func _post(k: VBld.Kit, p: Vector3) -> void:
	Temple._bridge_post(k, p)


## The balustrade round a terrace, open at the front `gap` either side of the middle.
static func _rail_loop(k: VBld.Kit, size: Vector2, z: float, y: float, corner: float, gap: float) -> void:
	var loop := Shapes.rounded_path(Vector3(0, y, z), size, corner, 2)
	var front := z + size.y / 2.0
	# the loop as one open run, from the right of the gap round the back to its left
	var pts := [Vector3(gap, y, front)]
	var n := loop.size()
	var first := 0
	for i in n:
		var a: Vector3 = loop[i]
		var b: Vector3 = loop[(i + 1) % n]
		if is_equal_approx(a.z, front) and is_equal_approx(b.z, front) and a.x > 0.0 and b.x < 0.0:
			first = i
	# (rounded_path runs front-right, front-left, back-left, back-right: walk it backwards from the front-right)
	for i in n:
		pts.append(loop[(first - i + n) % n])
	pts.append(Vector3(-gap, y, front))
	var rail := []
	var trim := []
	for p: Vector3 in pts:
		rail.append(p + Vector3.UP * 0.56)
		trim.append(p + Vector3.UP * 0.475)
	Shapes.tube(k, "color", rail, 0.085, LAGOON, 6)
	Shapes.tube(k, "color", trim, 0.018, GILT, 4)
	Shapes.tube(k, "limestone", pts.map(func(p): return p + Vector3.UP * 0.04), 0.1, LIMESTONE, 6)
	var carry := 0.0
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var len_ := a.distance_to(b)
		var t := 0.42 - carry
		while t < len_:
			_spindle(k, a.lerp(b, t / len_))
			t += 0.42
		carry = len_ - (t - 0.42)
	for p: Vector3 in [pts[0], pts[pts.size() - 1]]:
		_post(k, p)
	for x: int in [-1, 1]:
		for cz: float in [-1.0, 1.0]:
			var off := corner * 0.293
			_post(k, Vector3(x * (size.x / 2.0 - off), y, z + cz * (size.y / 2.0 - off)))


## Rounded stone steps from (z0, y0) up to (z1, y1), a teal runner down the middle.
static func _stair(k: VBld.Kit, z0: float, z1: float, y0: float, y1: float, wide: float) -> void:
	var count := maxi(3, roundi((y1 - y0) / 0.14))
	var run := (z0 - z1) / count
	for i in count:
		var top := lerpf(y0, y1, float(i + 1) / count)
		var front := z0 - run * i
		var depth := front - z1 + 0.1
		var flare := 0.5 * pow(1.0 - float(i) / count, 2.0)
		Shapes.slab(k, "limestone", Vector3(0, y0, front - depth / 2.0), Vector2(wide + flare, depth), top - y0, 0.05, 0.02,
			LIMESTONE if i % 2 == 0 else CREAM, 1)
		Shapes.slab(k, "limestone", Vector3(0, top - 0.005, front - run / 2.0), Vector2(wide * 0.34, run), 0.016, 0.01, 0.0, CELADON, 1)


static func _shell(k: VBld.Kit, c: Vector3, r: float) -> void:
	k.blob("color", c, Vector3(r, r, r * 0.25), LAGOON, 8, 4)
	Shapes.circle(k, "color", c, Vector3.BACK, r, r * 0.1, GILT, 8)
	for i in range(-2, 3):
		var a := i * 0.4
		var root := c + Vector3(0, -r * 0.45, r * 0.26)
		var tip := root + Vector3(sin(a), cos(a), 0) * r * (1.15 - absf(i) * 0.1)
		Shapes.tube(k, "color", [root, root.lerp(tip, 0.8), tip], [r * 0.07, r * 0.2, r * 0.1], SHELL, 4)
	k.blob("color", c + Vector3(0, -r * 0.45, r * 0.34), Vector3.ONE * r * 0.2, PEARL, 6, 4)


## A scallop-rimmed basin of water on a stout foot, a pearl spilling into it.
static func _fountain(k: VBld.Kit, p: Vector3) -> void:
	Shapes.lathe(k, "limestone", p, [Vector2(0.48, -0.1), Vector2(0.46, 0.14), Vector2(0.2, 0.24), Vector2(0.17, 0.46),
		Vector2(0.62, 0.66), Vector2(0.72, 0.82), Vector2(0.63, 0.84), Vector2(0.56, 0.74), Vector2(0.001, 0.72)], LIMESTONE, 10)
	Shapes.circle(k, "color", p + Vector3.UP * 0.83, Vector3.UP, 0.675, 0.04, LAGOON, 10)
	Shapes.circle(k, "color", p + Vector3.UP * 0.15, Vector3.UP, 0.45, 0.025, GILT, 10)
	for i in 10:
		var a := TAU * i / 10.0
		k.blob("limestone", p + Vector3(cos(a) * 0.68, 0.75, sin(a) * 0.68), Vector3.ONE * 0.11, CREAM, 6, 4)
	Shapes.lathe(k, "color", p, [Vector2(0.6, 0.775), Vector2(0.001, 0.78)], GLASS, 10)
	Shapes.lathe(k, "limestone", p, [Vector2(0.11, 0.7), Vector2(0.075, 1.0), Vector2(0.2, 1.08), Vector2(0.14, 1.1)], LIMESTONE, 8)
	k.blob("color", p + Vector3.UP * 1.24, Vector3.ONE * 0.17, PEARL, 8, 5)
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var out := Vector3(cos(a), 0, sin(a))
		Shapes.tube(k, "color", [p + out * 0.16 + Vector3.UP * 1.09, p + out * 0.33 + Vector3.UP * 1.04,
			p + out * 0.42 + Vector3.UP * 0.8], [0.028, 0.022, 0.012], GLASS, 4)


static func _flower_bowl(k: VBld.Kit, p: Vector3) -> void:
	Shapes.lathe(k, "color", p, [Vector2(0.2, 0.0), Vector2(0.17, 0.07), Vector2(0.36, 0.3), Vector2(0.37, 0.38),
		Vector2(0.3, 0.38)], LAGOON, 8)
	Shapes.circle(k, "color", p + Vector3.UP * 0.37, Vector3.UP, 0.35, 0.028, GILT, 8)
	k.blob("color", p + Vector3.UP * 0.42, Vector3(0.34, 0.2, 0.34), Color("#4fae55"), 8, 4)
	for i in 9:
		var a := TAU * i / 8.0
		var r := 0.0 if i == 8 else 0.23
		var at := p + Vector3(cos(a) * r, 0.62 if i == 8 else 0.53, sin(a) * r)
		var petal := CORAL if i % 2 == 0 else Color("#fff6e8")
		for j in 5:
			var b := TAU * j / 5.0
			k.blob("color", at + Vector3(cos(b), 0, sin(b)) * 0.055, Vector3(0.05, 0.035, 0.05), petal, 5, 3)
		k.blob("color", at + Vector3.UP * 0.025, Vector3.ONE * 0.035, GILT, 5, 3)


## A plump column on a teal-ringed foot, a celadon capital on top.
static func _column(k: VBld.Kit, p: Vector3, h: float) -> void:
	Shapes.lathe(k, "limestone", p, [Vector2(0.32, 0.0), Vector2(0.32, 0.12), Vector2(0.25, 0.2), Vector2(0.23, h * 0.35),
		Vector2(0.2, h - 0.28), Vector2(0.24, h - 0.2)], LIMESTONE, 8)
	Shapes.lathe(k, "color", p, [Vector2(0.23, h - 0.21), Vector2(0.34, h - 0.08), Vector2(0.34, h), Vector2(0.001, h)], CELADON, 8)
	for y: float in [0.19, h - 0.22]:
		Shapes.circle(k, "color", p + Vector3.UP * y, Vector3.UP, 0.255, 0.028, GILT, 8)


## A dome of glazed tiles with gilt ribs, `r` round and `h` high, a pearl in a cup on top.
static func _dome(k: VBld.Kit, c: Vector3, r: float, h: float, ribs: int, pearl: float) -> void:
	var rows := []
	var sides := ribs * 2
	for i in 6:
		var a := PI / 2.0 * i / 5.0
		var bulge := r * cos(a) * (1.0 + 0.09 * sin(minf(a * 2.6, PI)))
		var row := []
		for j in sides + 1:
			var t := TAU * j / sides
			row.append(c + Vector3(cos(t) * bulge, h * sin(a), sin(t) * bulge))
		rows.append(row)
	var tiles := func(i: int, j: int) -> Color:
		return Color("#3b9a98") if (i + j) % 2 == 0 else Color("#48aca6")
	Shapes.grid(k, "limestone", rows, tiles, func(p): return p - c + Vector3.UP * 0.1)
	for j in ribs:
		var rib := []
		for i in 6:
			rib.append(rows[i][j * 2])
		Shapes.tube(k, "color", rib, [r * 0.028, r * 0.014], GILT, 4)
	Shapes.circle(k, "color", c, Vector3.UP, r, r * 0.055, LAGOON, sides)
	for j in sides / 2:
		var t := TAU * (j + 0.5) / (sides / 2.0)
		k.blob("color", c + Vector3(cos(t) * r, -0.02, sin(t) * r), Vector3.ONE * r * 0.075, SHELL, 5, 3)
	var top := c + Vector3.UP * (h - 0.03)
	Shapes.lathe(k, "color", top, [Vector2(pearl * 1.5, 0.0), Vector2(pearl * 0.6, pearl * 0.5), Vector2(pearl * 1.15, pearl * 1.1),
		Vector2(pearl * 0.9, pearl * 1.2)], GILT, 8)
	k.blob("color", top + Vector3.UP * pearl * 1.9, Vector3.ONE * pearl, PEARL, 8, 5)


## A round window: aqua glass in a teal ring.
static func _porthole(k: VBld.Kit, c: Vector3, r: float) -> void:
	Shapes.circle(k, "color", c, Vector3.BACK, r, r * 0.22, LAGOON, 10)
	Shapes.circle(k, "color", c + Vector3.BACK * 0.04, Vector3.BACK, r * 1.2, r * 0.07, GILT, 10)
	k.blob("color", c, Vector3(r * 0.9, r * 0.9, 0.04), GLASS, 10, 4)
	Shapes.tube(k, "color", [c + Vector3(-r, 0, 0.05), c + Vector3(r, 0, 0.05)], r * 0.07, LIMESTONE, 6)
	Shapes.tube(k, "color", [c + Vector3(0, -r, 0.05), c + Vector3(0, r, 0.05)], r * 0.07, LIMESTONE, 6)


static func _sanctuary(k: VBld.Kit) -> void:
	var base := HIGH
	var front := 2.1
	var high := 2.15
	Shapes.slab(k, "limestone", Vector3(0, base, -0.4), Vector2(6.0, 5.0), high, 0.35, 0.02, CREAM, 2)
	Shapes.slab(k, "limestone", Vector3(0, base, -0.4), Vector2(6.2, 5.2), 0.3, 0.4, 0.04, SANDSTONE, 2)
	Shapes.slab(k, "limestone", Vector3(0, base + high - 0.04, -0.4), Vector2(6.55, 5.55), 0.3, 0.45, 0.05, LIMESTONE, 2)
	var eave := Shapes.rounded_path(Vector3(0, base + high - 0.02, -0.4), Vector2(6.56, 5.56), 0.45, 2)
	Shapes.tube(k, "color", eave, 0.075, LAGOON, 4, true)
	# a scalloped frill under the eaves, across the front
	for i in 13:
		var x := lerpf(-2.3, 2.3, i / 12.0)
		k.blob("color", Vector3(x, base + high - 0.09, front + 0.27), Vector3(0.15, 0.13, 0.07), CELADON if i % 2 == 0 else PEARL, 6, 3)
	# the arched door: the dark within, dressed stones, a teal arch and a gilt line
	var half := 0.88
	var spring := base + 1.02
	var z := front + 0.03
	var n := Vector3.BACK
	Shapes.panel(k, "color", Vector3(0, base + (spring - base) / 2.0, z), n, half * 2.0, spring - base, 0.01, DUSK)
	for i in 8:
		var a := PI * i / 8.0
		var b := PI * (i + 1) / 8.0
		var c := Vector3(0, spring, z)
		Shapes.tri(k, "color", [c, c + Vector3(cos(a), sin(a) * 0.86, 0) * half, c + Vector3(cos(b), sin(b) * 0.86, 0) * half],
			[n, n, n], [Vector2.ZERO, Vector2(0.2, 0), Vector2(0, 0.2)], DUSK)
	for step: Array in [[0.12, "limestone", 0.15, LIMESTONE], [0.28, "color", 0.07, LAGOON], [0.39, "color", 0.025, GILT]]:
		var out: float = half + step[0]
		var arch := [Vector3(-out, base, z + 0.06)]
		for i in 9:
			var a := PI - PI * i / 8.0
			arch.append(Vector3(cos(a) * out, spring + sin(a) * out * 0.86, z + 0.06))
		arch.append(Vector3(out, base, z + 0.06))
		Shapes.tube(k, step[1], arch, step[2], step[3], 4)
	# two half doors stood open, and a warm glimmer deep inside
	for x: int in [-1, 1]:
		Shapes.rbox(k, "color", Vector3(x * 0.66, base + 0.6, z + 0.03), Vector3(0.38, 1.18, 0.07), 0.03, Color("#4b9d98"))
		k.blob("color", Vector3(x * 0.54, base + 0.6, z + 0.1), Vector3.ONE * 0.045, GILT, 6, 4)
	k.blob("glow", Vector3(0, base + 0.85, z + 0.02), Vector3(0.09, 0.12, 0.02), Color("#ffe6a0"), 8, 4)
	_shell(k, Vector3(0, spring + 0.82, front + 0.22), 0.27)
	for x: int in [-1, 1]:
		_porthole(k, Vector3(x * 2.0, base + 1.1, front + 0.04), 0.34)
		_column(k, Vector3(x * 1.45, base, front + 0.42), high)
		_column(k, Vector3(x * 2.65, base, front + 0.2), high)
		# the side turrets, each with its own little dome
		var at := Vector3(x * 3.45, base, -0.9)
		Shapes.lathe(k, "limestone", at, [Vector2(0.95, 0.0), Vector2(0.95, 0.25), Vector2(0.82, 0.34), Vector2(0.78, 2.3),
			Vector2(0.94, 2.45), Vector2(0.94, 2.58), Vector2(0.001, 2.58)], CREAM, 12)
		for y: float in [0.34, 2.3]:
			Shapes.circle(k, "color", at + Vector3.UP * y, Vector3.UP, 0.82, 0.05, LAGOON, 12)
		_porthole(k, at + Vector3(0, 1.4, 0.82), 0.23)
		_dome(k, at + Vector3.UP * 2.6, 0.9, 0.95, 8, 0.16)
	# the great dome on its drum, little windows round it
	var drum := Vector3(0, base + high + 0.2, -0.5)
	Shapes.lathe(k, "limestone", drum, [Vector2(2.2, 0.0), Vector2(2.2, 0.14), Vector2(2.02, 0.2), Vector2(2.02, 0.66),
		Vector2(2.22, 0.76), Vector2(2.22, 0.86), Vector2(0.001, 0.86)], LIMESTONE, 12)
	Shapes.circle(k, "color", drum + Vector3.UP * 0.18, Vector3.UP, 2.07, 0.035, GILT, 12)
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		var out := Vector3(sin(a), 0, cos(a))
		var right := Vector3.UP.cross(out)
		var at := drum + out * 1.98
		Shapes.panel(k, "color", at + Vector3.UP * 0.4, out, 0.28, 0.34, 0.13, GLASS)
		var frame := [at + right * 0.17 + Vector3.UP * 0.21]
		for j in 3:
			var b := PI * j / 2.0
			frame.append(at + right * cos(b) * 0.17 + Vector3.UP * (0.46 + sin(b) * 0.16))
		frame.append(at - right * 0.17 + Vector3.UP * 0.21)
		Shapes.tube(k, "color", frame, 0.035, LAGOON, 4)
	_dome(k, drum + Vector3.UP * 0.88, 2.15, 1.85, 12, 0.3)


## The island's green drawn close about it: trees at its back corners and sides, shrubs round its foot.
static func _garden(node: Node3D, s: float, door_lx: float, z: float) -> void:
	# [model, height, x, y, z] in the model's units
	var plants := [
		["tree_big", 5.0, -7.3, 0.0, 6.4], ["tree_oak", 5.4, 7.3, 0.0, 6.2],
		["palm_bent", 5.2, -7.2, 0.0, 2.4], ["tree_big", 5.2, 7.4, 0.0, 1.8],
		["tree_oak", 5.6, 7.3, 0.0, -5.4], ["tree_big", 5.4, -7.3, 0.0, -6.0],
		["palm_bent", 6.0, -4.8, 0.0, -7.6], ["palm", 6.4, 4.8, 0.0, -7.8],
		["tree_oak", 5.0, 0.0, 0.0, -7.8],
		["bush_1", 0.9, -4.8, 0.0, 7.2], ["bush_3", 0.8, -6.2, 0.0, 7.9], ["bush_2", 0.9, 4.9, 0.0, 7.1],
		["shrub_1", 0.8, 6.2, 0.0, 7.8], ["shrub_4", 0.7, -4.2, 0.85, 0.9], ["bush_2", 0.6, 4.2, 0.85, 1.1],
		["shrub_1", 0.6, -5.3, 0.85, -4.6], ["shrub_3", 0.6, 5.3, 0.85, -4.2],
		["grass_leaf_0", 0.45, -2.3, 0.0, 7.8], ["grass_leaf_1", 0.45, 2.4, 0.0, 7.6],
	]
	for i in plants.size():
		var p: Array = plants[i]
		if not VA.has(p[0]):
			continue
		var plant := VA.instance(p[0], p[1])
		plant.position += Vector3(door_lx + float(p[2]) * s, float(p[3]) * s, z + float(p[4]) * s)
		plant.rotation.y = float(i) * 2.3
		node.add_child(plant)
