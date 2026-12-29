extends RefCounted
## Scaraba's two landmark buildings (town_maps.gd "sundown", building_looks "castle" and "jackal_base"): the old
## castle along the north wall, now a museum of the days when wizards ruled Rubia, and the Jackals' walled yard in
## the south-east corner. Both are solid adobe masses in adobe_town.gd's clay, with their doors shut.
##
## Local origin: the middle of the plot on the ground; the front faces +z (the camera). The camera looks down at
## about 29 degrees, so from the forecourt only the first 4 to 5 units of height are on screen: the gate, the
## banners, the sage emblem and the front towers are all kept within that.

const VBld := preload("res://scripts/gfx/voxel_buildings.gd")
const Trim := preload("res://scripts/gfx/scaraba_trim.gd")
const Windows := preload("res://scripts/gfx/cartoon_windows.gd")
const IN := 0.1

const MUD := Color("#dcb284")
const PALE := Color("#e8ca9c")
const DEEP := Color("#c8935f")
const LIME := Color("#f0e0c0")
const WOOD := Color("#6e4a2e")
const PLANK := Color("#8a5c36")
const IRON := Color("#3a3238")
const TEAL := Color("#4f8f8a")
const CLOTH := Color("#2f6f78")
const GOLD := Color("#d8ac4c")
## the five sages: four stones for the four the histories name, the fifth left blank like its placard
const SAGES := [Color("#4fae8a"), Color("#d8604a"), Color("#4a86c8"), Color("#e0b040"), Color("#f2e8d2")]


static func build(b: Dictionary) -> Node3D:
	return _castle(b) if b.get("castle", false) else _jackal_base(b)


# ------------------------------------------------------------------ the castle

static func _castle(b: Dictionary) -> Node3D:
	var node := Node3D.new()
	var w := float(b["w"])
	var d := float(b["d"])
	var k := VBld.Kit.new()
	k.soft = true
	var windows: Array[Transform3D] = []
	var front := d / 2.0 - IN
	var wing := w / 2.0 - 0.1
	var curtain_z := front - 1.0
	# (the towers stand in from the plot's ends: at its edge they hid a hero in the lane beside the castle)
	var tower_x := wing - 1.75
	var back := -d / 2.0 + 0.2

	# the sandstone footing under everything, and the curtain range: one solid block, so nothing inside can show
	k.box(Trim.CLAY, Vector3(0, 0.09, (back + curtain_z + 0.15) / 2.0),
		Vector3(tower_x * 2.0 + 0.6, 0.18, curtain_z + 0.15 - back), DEEP.darkened(0.12))
	_mass(k, Vector2(-tower_x, back), Vector2(tower_x, curtain_z), 0.0, 2.5, MUD)
	_merlons(k, Vector2(-tower_x + 1.2, curtain_z - 0.12), Vector2(-3.0, curtain_z - 0.12), 2.5)
	_merlons(k, Vector2(3.0, curtain_z - 0.12), Vector2(tower_x - 1.2, curtain_z - 0.12), 2.5)

	# the two ranges of the curtain either side of the gatehouse
	for side: float in [-1.0, 1.0]:
		var from := side * 2.75
		var to := side * (tower_x - 0.9)
		var lo := minf(from, to)
		var hi := maxf(from, to)
		Trim.frieze(k, Vector3(lo, 2.05, curtain_z + 0.012), Vector3(hi, 2.05, curtain_z + 0.012), Vector3.BACK, 0.3)
		# viga ends along the front (and the same along the back), stopping in the wall skin
		var x := lo + 0.45
		while x < hi - 0.2:
			_viga(k, Vector3(x, 1.82, curtain_z), Vector3.BACK)
			_viga(k, Vector3(x, 1.82, back), Vector3.FORWARD)
			x += 0.85
		# square unglazed windows and the rounded buttresses between them
		var span := hi - lo
		for at: float in [0.3, 0.74]:
			windows.append(Transform3D(Basis.IDENTITY, Vector3(lo + span * at, 1.05, curtain_z + 0.125)))
		for at: float in [0.08, 0.52, 0.95]:
			_buttress(k, Vector3(lo + span * at, 0.0, curtain_z), 0.27, 2.35)

	# the palace behind, stepped back so its windows and domes show over the curtain
	var keep_front := 0.15
	_mass(k, Vector2(-5.6, back), Vector2(5.6, keep_front), 2.5, 4.0, PALE)
	_merlons(k, Vector2(-5.4, keep_front - 0.12), Vector2(5.4, keep_front - 0.12), 4.0)
	Trim.frieze(k, Vector3(-5.6, 3.62, keep_front + 0.012), Vector3(5.6, 3.62, keep_front + 0.012), Vector3.BACK, 0.3)
	for x: float in [-4.6, -3.3, -1.9, 1.9, 3.3, 4.6]:
		windows.append(Transform3D(Basis.IDENTITY, Vector3(x, 3.15, keep_front + 0.125)))
	_dome(k, Vector3(0, 4.0, -1.55), 1.75, 0.5, TEAL)
	for x: float in [-4.1, 4.1]:
		_dome(k, Vector3(x, 4.0, -1.55), 1.05, 0.35, DEEP)

	# round corner towers, two at the front and two at the back
	for side: float in [-1.0, 1.0]:
		_tower(k, Vector3(side * tower_x, 0, front - 1.38), 1.22, 3.5, windows)
		_tower(k, Vector3(side * tower_x, 0, back + 1.25), 1.15, 3.9, windows)

	_gatehouse(k, front, curtain_z - 0.5)

	var mesh := k.mesh()
	for xf in windows:
		Windows.curtained(mesh, 0.62, xf)
	var km := MeshInstance3D.new()
	km.mesh = mesh
	node.add_child(km)
	b["height"] = 5.0
	return node


## The gatehouse stands proud of the curtain round the great doors: two pylons, an arched lintel carrying the sage
## emblem, and the museum's long banners.
static func _gatehouse(k: VBld.Kit, front: float, rear: float) -> void:
	var half := 2.7
	var opening := 1.05
	var top := 4.05
	for side: float in [-1.0, 1.0]:
		_mass(k, Vector2(minf(side * opening, side * half), rear), Vector2(maxf(side * opening, side * half), front), 0.0, top, DEEP)
		_buttress(k, Vector3(side * half, 0.0, front - 0.22), 0.3, top + 0.1)
	_mass(k, Vector2(-opening, rear), Vector2(opening, front), 2.5, top, DEEP)
	# the back of the doorway and the two great leaves, just inside the wall's face
	k.box(Trim.CLAY, Vector3(0, 1.25, (rear + front - 0.22) / 2.0), Vector3(opening * 2.0, 2.5, front - 0.22 - rear), DEEP.darkened(0.45))
	var leaf_z := front - 0.17
	for side: float in [-1.0, 1.0]:
		var mid := side * 0.51
		k.box("wood_dark", Vector3(mid, 1.23, leaf_z), Vector3(1.0, 2.46, 0.1), PLANK)
		for seam: float in [-0.25, 0.0, 0.25]:
			k.box("wood_dark", Vector3(mid + seam, 1.23, leaf_z + 0.052), Vector3(0.025, 2.4, 0.012), WOOD.darkened(0.25))
		for y: float in [0.42, 1.95]:
			k.box("color", Vector3(mid, y, leaf_z + 0.064), Vector3(0.96, 0.1, 0.025), IRON)
			for stud: float in [-0.36, -0.12, 0.12, 0.36]:
				k.blob("color", Vector3(mid + stud, y, leaf_z + 0.08), Vector3(0.035, 0.035, 0.025), GOLD, 8, 4)
		k.ring("color", Vector3(side * 0.22, 1.15, leaf_z + 0.08), 0.13, 0.025, [GOLD], 16)
	# a round arch of pale plaster stones over the doors, on the face of the wall
	for i in 11:
		var a := PI * float(i) / 10.0
		var at := Vector3(cos(a) * 1.2, 1.95 + sin(a) * 1.1, front + 0.025)
		k.box(Trim.CLAY, at, Vector3(0.3, 0.3, 0.07), LIME if i % 2 == 0 else PALE.darkened(0.08))
	for side: float in [-1.0, 1.0]:
		for y: float in [0.16, 0.72, 1.3]:
			k.box(Trim.CLAY, Vector3(side * 1.2, y, front + 0.012), Vector3(0.3, 0.42, 0.05), LIME if y == 0.72 else PALE.darkened(0.08))
		_banner(k, Vector3(side * 1.9, 3.5, front + 0.03), 0.78, 2.25)
	_emblem(k, Vector3(0, 3.62, front + 0.04), 0.42)
	Trim.frieze(k, Vector3(-half + 0.3, top - 0.02, front + 0.012), Vector3(half - 0.3, top - 0.02, front + 0.012), Vector3.BACK, 0.24)
	k.box(Trim.CLAY, Vector3(0, top + 0.28, (rear + front) / 2.0), Vector3(half * 2.0 + 0.12, 0.12, front - rear + 0.12), LIME)
	_merlons(k, Vector2(-half + 0.2, front - 0.16), Vector2(half - 0.2, front - 0.16), top + 0.34)


## The sage emblem: a plaster roundel with five stones set in a ring, one of them blank. No crown: the castle's
## rulers were wizards.
static func _emblem(k: VBld.Kit, c: Vector3, r: float) -> void:
	_roundel(k, c, r, GOLD.darkened(0.12))
	_roundel(k, c + Vector3(0, 0, 0.025), r * 0.86, LIME)
	k.ring("color", c + Vector3(0, 0, 0.055), r * 0.55, 0.018, [GOLD], 24)
	for i in 5:
		var a := PI / 2.0 - TAU * float(i) / 5.0
		var at := c + Vector3(cos(a) * r * 0.55, sin(a) * r * 0.55, 0.06)
		k.blob("color", at, Vector3(r * 0.17, r * 0.17, r * 0.12), SAGES[i], 10, 6)
	k.blob("color", c + Vector3(0, 0, 0.06), Vector3(r * 0.13, r * 0.13, r * 0.1), GOLD, 8, 5)


static func _roundel(k: VBld.Kit, c: Vector3, r: float, col: Color) -> void:
	for i in 24:
		var a := TAU * float(i) / 24.0
		var b := TAU * float(i + 1) / 24.0
		k.poly("color", [c, c + Vector3(cos(a) * r, sin(a) * r, 0), c + Vector3(cos(b) * r, sin(b) * r, 0)], Vector3.BACK, col)


## A long museum banner hung from a rod, with a swallow-tail foot and the five stones in a little ring.
static func _banner(k: VBld.Kit, p: Vector3, bw: float, long: float) -> void:
	k.box("wood_dark", p + Vector3(0, 0.03, 0.04), Vector3(bw + 0.2, 0.07, 0.07), WOOD)
	for side: float in [-1.0, 1.0]:
		k.blob("color", p + Vector3(side * (bw + 0.2) / 2.0, 0.03, 0.04), Vector3(0.06, 0.06, 0.06), GOLD, 8, 4)
	var h := bw / 2.0
	var foot := p.y - long
	var z := p.z + 0.02
	k.poly("fabric", [Vector3(p.x - h, p.y, z), Vector3(p.x + h, p.y, z), Vector3(p.x + h, foot + 0.3, z), Vector3(p.x - h, foot + 0.3, z)], Vector3.BACK, CLOTH)
	for side: float in [-1.0, 1.0]:
		k.poly("fabric", [Vector3(p.x, foot + 0.3, z), Vector3(p.x + side * h, foot + 0.3, z), Vector3(p.x + side * h, foot, z)], Vector3.BACK, CLOTH)
		k.box("fabric", Vector3(p.x + side * (h - 0.05), (p.y + foot + 0.3) / 2.0, z + 0.008), Vector3(0.045, long - 0.3, 0.012), GOLD)
	var c := Vector3(p.x, p.y - long * 0.36, z + 0.02)
	for i in 5:
		var a := PI / 2.0 - TAU * float(i) / 5.0
		_roundel(k, c + Vector3(cos(a) * bw * 0.23, sin(a) * bw * 0.23, 0), bw * 0.07, SAGES[4] if i == 4 else LIME)


static func _tower(k: VBld.Kit, c: Vector3, r: float, h: float, windows: Array[Transform3D]) -> void:
	VBld._column(k, Trim.CLAY, c, r + 0.09, 0.45, 16, DEEP.darkened(0.1))
	VBld._column(k, Trim.CLAY, c, r, h, 16, MUD)
	VBld._column(k, Trim.CLAY, c + Vector3.UP * (h - 0.62), r + 0.03, 0.08, 16, TEAL)
	var band: Array = []
	for i in 16:
		var a := TAU * float(i) / 16.0
		band.append(Vector2(c.x, c.z) + Vector2(cos(a), sin(a)) * (r + 0.012))
	Trim.ring(k, band, Vector2(c.x, c.z), h - 0.5, 0.28)
	VBld._column(k, Trim.CLAY, c + Vector3.UP * (h - 0.16), r + 0.1, 0.16, 16, LIME)
	for i in 10:
		var a := TAU * (float(i) + 0.5) / 10.0
		k.box(Trim.CLAY, c + Vector3(cos(a) * (r - 0.08), h + 0.17, sin(a) * (r - 0.08)), Vector3(0.3, 0.34, 0.3), PALE)
	_dome(k, c + Vector3.UP * h, r * 0.68, 0.22, DEEP)
	windows.append(Transform3D(Basis.IDENTITY, Vector3(c.x, 1.3, c.z + r + 0.125)))
	windows.append(Transform3D(Basis.IDENTITY, Vector3(c.x, 2.45, c.z + r + 0.125)))


## A low plaster dome on a short drum, with a gilt knob.
static func _dome(k: VBld.Kit, c: Vector3, r: float, drum: float, col: Color) -> void:
	VBld._column(k, Trim.CLAY, c, r, drum, 16, PALE)
	VBld._column(k, Trim.CLAY, c + Vector3.UP * drum, r + 0.05, 0.08, 16, LIME)
	k.blob(Trim.CLAY, c + Vector3.UP * (drum + 0.04), Vector3(r * 0.96, r * 0.78, r * 0.96), col, 16, 9)
	var tip := c + Vector3.UP * (drum + 0.04 + r * 0.78)
	k.blob("color", tip + Vector3.UP * 0.07, Vector3(0.1, 0.1, 0.1), GOLD, 8, 5)
	k.blob("color", tip + Vector3.UP * 0.2, Vector3(0.05, 0.08, 0.05), GOLD, 8, 4)


# ------------------------------------------------------------------ the Jackals' yard

static func _jackal_base(b: Dictionary) -> Node3D:
	var node := Node3D.new()
	var w := float(b["w"])
	var d := float(b["d"])
	var k := VBld.Kit.new()
	k.soft = true
	var windows: Array[Transform3D] = []
	var front := d / 2.0 - IN
	var side_x := w / 2.0 - 0.25
	var back := -d / 2.0 + 0.1
	var high := 1.95
	var clay := DEEP.darkened(0.06)

	k.box(Trim.CLAY, Vector3(0, 0.012, 0), Vector3(w - 0.3, 0.024, d - 0.3), DEEP.darkened(0.28))
	# the yard wall, and the gap in its front for the gate
	_mass(k, Vector2(-side_x - 0.15, back), Vector2(side_x + 0.15, back + 0.3), 0.0, high, clay)
	for side: float in [-1.0, 1.0]:
		_mass(k, Vector2(side * side_x - 0.15, back), Vector2(side * side_x + 0.15, front), 0.0, high, clay)
		_mass(k, Vector2(minf(side * 1.1, side * side_x), front - 0.3), Vector2(maxf(side * 1.1, side * side_x), front), 0.0, high, clay)
		_buttress(k, Vector3(side * side_x, 0.0, front - 0.18), 0.22, high + 0.16)
		# gate posts, and sharpened stakes along the tops of the walls
		k.box("wood_dark", Vector3(side * 1.1, 1.25, front - 0.11), Vector3(0.3, 2.5, 0.3), WOOD)
		var x := 1.45
		while x < side_x - 0.25:
			_stake(k, Vector3(side * x, high, front - 0.15))
			x += 0.36
		var z := back + 0.6
		while z < front - 0.45:
			_stake(k, Vector3(side * side_x, high, z))
			z += 0.42
	k.box("wood_dark", Vector3(0, 2.3, front - 0.11), Vector3(2.7, 0.22, 0.24), WOOD.darkened(0.12))
	# the gate: two leaves of rough planks, barred and padlocked
	var leaf_z := front - 0.1
	for side: float in [-1.0, 1.0]:
		var mid := side * 0.48
		k.box("wood_dark", Vector3(mid, 0.98, leaf_z), Vector3(0.94, 1.96, 0.1), PLANK.darkened(0.1))
		for seam: float in [-0.23, 0.0, 0.23]:
			k.box("wood_dark", Vector3(mid + seam, 0.98, leaf_z + 0.052), Vector3(0.025, 1.9, 0.012), WOOD.darkened(0.35))
		for y: float in [0.36, 1.58]:
			k.box("color", Vector3(mid, y, leaf_z + 0.062), Vector3(0.9, 0.09, 0.022), IRON)
	VBld._door_lock(k, Vector3(0.0, 0.98, leaf_z + 0.05), 0.55, 1.9)

	# the gang's hut at the back of the yard, and their lookout tower in the other back corner
	_mass(k, Vector2(-0.1, back + 0.2), Vector2(side_x, 0.15), 0.0, 2.45, MUD.darkened(0.1))
	_merlons(k, Vector2(0.1, 0.04), Vector2(side_x - 0.2, 0.04), 2.45)
	for x: float in [0.55, 1.5]:
		windows.append(Transform3D(Basis.IDENTITY, Vector3(x, 1.7, 0.275)))
	var tx := -side_x + 0.62
	_mass(k, Vector2(tx - 0.7, back + 0.05), Vector2(tx + 0.7, back + 1.35), 0.0, 3.1, clay)
	_mass(k, Vector2(tx - 0.8, back - 0.02), Vector2(tx + 0.8, back + 1.45), 3.1, 3.26, PALE)
	for cx: float in [-0.62, 0.0, 0.62]:
		for cz: float in [back + 0.12, back + 1.31]:
			k.box(Trim.CLAY, Vector3(tx + cx, 3.42, cz), Vector3(0.3, 0.32, 0.24), clay)
	for x: float in [-0.35, 0.0, 0.35]:
		_viga(k, Vector3(tx + x, 2.78, back + 1.35), Vector3.BACK)
	windows.append(Transform3D(Basis.IDENTITY, Vector3(tx, 2.3, back + 1.475)))
	k.box("wood_dark", Vector3(tx - 0.45, 4.05, back + 0.7), Vector3(0.07, 1.6, 0.07), WOOD)
	_flag(k, Vector3(tx - 0.42, 4.82, back + 0.7))

	_jackal_mark(k, Vector3(-1.62, 1.72, front + 0.03))
	_jackal_mark(k, Vector3(1.62, 1.72, front + 0.03))

	var mesh := k.mesh()
	for xf in windows:
		Windows.curtained(mesh, 0.5, xf)
	var km := MeshInstance3D.new()
	km.mesh = mesh
	node.add_child(km)
	b["height"] = 3.6
	return node


## The Jackals' banner: a ragged dark red cloth with a jackal's head on it, tall ears and long snout.
static func _jackal_mark(k: VBld.Kit, p: Vector3) -> void:
	var red := Color("#8a3430")
	var ink := Color("#231a1c")
	k.box("wood_dark", p + Vector3(0, 0.03, 0.02), Vector3(0.82, 0.06, 0.06), WOOD)
	k.poly("fabric", [p + Vector3(-0.34, 0, 0), p + Vector3(0.34, 0, 0), p + Vector3(0.34, -0.95, 0), p + Vector3(-0.34, -0.95, 0)], Vector3.BACK, red)
	for i in 3:
		var x := -0.34 + 0.2267 * float(i)
		k.poly("fabric", [p + Vector3(x, -0.95, 0), p + Vector3(x + 0.2267, -0.95, 0), p + Vector3(x + 0.113, -1.17, 0)], Vector3.BACK, red)
	var c := p + Vector3(0, -0.48, 0.015)
	for side: float in [-1.0, 1.0]:
		k.poly("color", [c + Vector3(side * 0.05, 0.08, 0), c + Vector3(side * 0.25, 0.36, 0), c + Vector3(side * 0.24, 0.0, 0)], Vector3.BACK, ink)
		k.poly("color", [c + Vector3(0, 0.12, 0), c + Vector3(side * 0.25, 0.02, 0), c + Vector3(0, -0.34, 0)], Vector3.BACK, ink)
		_roundel(k, c + Vector3(side * 0.09, 0.01, 0.01), 0.035, GOLD)


static func _flag(k: VBld.Kit, p: Vector3) -> void:
	var red := Color("#8a3430")
	var pts := [p, p + Vector3(0.95, -0.24, 0), p + Vector3(0, -0.52, 0)]
	k.poly("fabric", pts, Vector3.BACK, red)
	k.poly("fabric", pts, Vector3.FORWARD, red.darkened(0.2))


static func _stake(k: VBld.Kit, at: Vector3) -> void:
	var r := 0.085
	k.box("wood_dark", at + Vector3.UP * 0.1, Vector3(r * 1.5, 0.2, r * 1.5), WOOD)
	var pts := [Vector2(at.x - r, at.z - r), Vector2(at.x + r, at.z - r), Vector2(at.x + r, at.z + r), Vector2(at.x - r, at.z + r)]
	VBld._spire(k, "wood_dark", pts, at.y + 0.2, Vector2(at.x, at.z), 0.24, PLANK)


# ------------------------------------------------------------------ shared pieces

## A solid block of clay from corner `a` to corner `z` (x and depth), standing from y0 up to y1.
static func _mass(k: VBld.Kit, a: Vector2, z: Vector2, y0: float, y1: float, col: Color) -> void:
	k.box(Trim.CLAY, Vector3((a.x + z.x) / 2.0, (y0 + y1) / 2.0, (a.y + z.y) / 2.0), Vector3(z.x - a.x, y1 - y0, z.y - a.y), col)


## Stepped adobe merlons along a wall top from a to b (x and depth).
static func _merlons(k: VBld.Kit, a: Vector2, b: Vector2, y: float) -> void:
	var n := maxi(1, floori(a.distance_to(b) / 0.72))
	for i in n:
		var p := a.lerp(b, (float(i) + 0.5) / float(n))
		k.box(Trim.CLAY, Vector3(p.x, y + 0.14, p.y), Vector3(0.42, 0.28, 0.24), PALE)
		k.box(Trim.CLAY, Vector3(p.x, y + 0.34, p.y), Vector3(0.22, 0.14, 0.22), LIME)


## A thick rounded buttress engaged in a wall face, with a plaster cap.
static func _buttress(k: VBld.Kit, c: Vector3, r: float, h: float) -> void:
	VBld._column(k, Trim.CLAY, c, r + 0.04, 0.3, 12, DEEP.darkened(0.12))
	VBld._column(k, Trim.CLAY, c, r, h, 12, PALE.darkened(0.06))
	k.blob(Trim.CLAY, c + Vector3.UP * h, Vector3(r * 1.12, r * 0.75, r * 1.12), LIME, 12, 6)


## The end of a roof beam poking out of a wall: it starts at the wall's face and goes no further in.
static func _viga(k: VBld.Kit, at: Vector3, out: Vector3) -> void:
	VBld._beam(k, "wood_dark", at - out * 0.02, at + out * 0.2, 0.13, WOOD)
	k.box("wood_dark", at + out * 0.205, Vector3(0.12, 0.12, 0.012), PLANK.lightened(0.18))
