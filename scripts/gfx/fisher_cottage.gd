extends RefCounted
## A painted clapboard cottage with a shingled roof, a little gable and round window over an arched door, shuttered
## lamplit windows and flower boxes, in two looks: "fish" (butter yellow under coral, smoking chimney, a cat
## asleep on a barrel) and "gear" (coral under sea-green, anchor, oars, glass floats). A home on land, never on the
## docks (those are fisherman's shacks): a map's scenery house takes it with "cottage": "fish" (Cocoon Cove).
## Origin at the footprint's centre on the ground, front facing +z; needs a 5x3 footprint.

const VBld = preload("res://scripts/gfx/voxel_buildings.gd")
const Finish = preload("res://scripts/gfx/town_finish.gd")
const Windows = preload("res://scripts/gfx/cartoon_windows.gd")
const Props = preload("res://scripts/gfx/harbor_props.gd")

const LOOKS := {
	"fish": {"wall": Color("#f0c66a"), "roof": Color("#c8604a"), "accent": Color("#3f8f94")},
	"gear": {"wall": Color("#e59078"), "roof": Color("#3f8286"), "accent": Color("#2f6f8a")},
	"home": {"wall": Color("#8fa6ba"), "roof": Color("#c8604a"), "accent": Color("#3f8f94"), "shutter": Color("#c24a42")},
}

const WALL_H := 2.45
const RIDGE := 3.55
## The two-storey one (the player's home): wall tops, ridge, and the upper floor.
const HOME_WALL_H := 4.4
const HOME_RIDGE := 5.75
const UPSTAIRS := 2.45


static func build(b: Dictionary, door_lx: float, variant := "fish") -> Node3D:
	if variant == "home":
		return _build_home(b, door_lx)
	var look: Dictionary = LOOKS[variant]
	var w: float = b["w"]
	var d: float = b["d"]
	var hw := w / 2.0 - 0.35
	var front := d / 2.0 - 0.45  # the wall stands back, leaving a porch's width of ground for pots and barrels
	var back := -d / 2.0 + 0.15
	var k = VBld.Kit.new()
	k.soft = true
	k.material_overrides["wall"] = Finish.wall("boards", look["wall"])
	k.material_overrides["roof"] = Finish.shingles(look["roof"])
	_walls(k, hw, front, back, look)
	_roof(k, hw, front, back, look)
	_gable(k, door_lx, front, look)
	_door(k, door_lx, front, b.get("locked", false))
	for side in [-1.0, 1.0]:
		_front_window(k, Vector3(door_lx + side * 1.38, 1.32, front), look)
		_side_window(k, side, hw, (front + back) / 2.0, look)
	Props.lantern(k, Vector3(door_lx + 0.79, 1.9, front))
	var z := front + 0.24
	if variant == "fish":
		Props.sign_fish(k, Vector3(door_lx, 2.21, front + 0.13), look["accent"])
		Props.barrel(k, Vector3(-hw + 0.22, 0.0, z), 0.2, 0.6)
		Props.cat(k, Vector3(-hw + 0.22, 0.6, z))
		Props.float_crate(k, Vector3(door_lx + 0.95, 0.0, z))
		Props.rods(k, hw, front)
		Props.bucket(k, Vector3(door_lx - 0.88, 0.0, z + 0.04), look["accent"])
		Props.torus(k, Vector3(-hw - 0.08, 1.45, front - 0.55), Vector3.BACK, Vector3.UP, 0.24, 0.07, [Props.CREAM, Props.RED])
		Props.net(k, hw, (front + back) / 2.0)
	else:
		Props.sign_anchor(k, Vector3(door_lx, 2.21, front + 0.13), look["accent"])
		Props.floats(k, door_lx, hw, front)
		Props.anchor(k, Vector3(-hw + 0.3, 0.05, front + 0.14), 0.85, Props.IRON)
		Props.barrel(k, Vector3(hw - 0.24, 0.0, z), 0.2, 0.62)
		Props.coil(k, Vector3(hw - 0.24, 0.66, z), 0.11)
		Props.crate(k, Vector3(door_lx + 0.95, 0.0, z), 0.42)
		Props.crate(k, Vector3(door_lx + 0.93, 0.42, z - 0.02), 0.3)
		Props.coil(k, Vector3(door_lx - 0.92, 0.04, z), 0.19)
		Props.oars(k, hw, front)
		Props.torus(k, Vector3(hw + 0.08, 1.45, front - 0.55), Vector3.FORWARD, Vector3.UP, 0.24, 0.07, [Props.CREAM, Props.RED])
		Props.net(k, -hw, (front + back) / 2.0)
	var chimney_top := _chimney(k, Vector3(-hw + 0.55, 0.0, back + 0.55), front, back, variant == "fish")
	_vane(k, Vector3(hw - 0.45, RIDGE, (front + back) / 2.0), variant)
	var node := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = "PaintedCottage"
	mi.mesh = k.mesh()
	node.add_child(mi)
	if variant == "fish":
		node.add_child(Props.smoke(chimney_top))
	return node


# ---------------------------------------------------------------- the player's home

## The same cottage a storey taller and wider, its door on the plot's door tile and the house centred on it: two
## upstairs windows laid out evenly, a little balcony over the door, the gable in the roof above, and the plot's
## spare ground planted thick.
static func _build_home(b: Dictionary, door_lx: float) -> Node3D:
	var look: Dictionary = LOOKS["home"]
	var w: float = b["w"]
	var d: float = b["d"]
	var hw := minf(3.0, w / 2.0 - absf(door_lx) - 0.35)
	var front := d / 2.0 - 0.45
	var back := front - 3.4
	var k = VBld.Kit.new()
	k.soft = true
	k.material_overrides["wall"] = Finish.wall("boards", look["wall"])
	k.material_overrides["roof"] = Finish.shingles(look["roof"])
	_walls(k, hw, front, back, look, HOME_WALL_H, HOME_RIDGE)
	_roof(k, hw, front, back, look, HOME_WALL_H, HOME_RIDGE)
	_gable(k, 0.0, front, look, HOME_WALL_H, HOME_RIDGE, (front - back) / 2.0)
	_door(k, 0.0, front, b.get("locked", false))
	# the painted band between the storeys
	k.box("color", Vector3(0, UPSTAIRS, front + 0.03), Vector3(hw * 2.0 + 0.12, 0.13, 0.07), Props.CREAM)
	for side in [-1.0, 1.0]:
		_front_window(k, Vector3(side * 1.72, 1.32, front), look)
		_front_window(k, Vector3(side * 1.72, UPSTAIRS + 1.15, front), look)
		_side_window(k, side, hw, (front + back) / 2.0, look)
		k.box("color", Vector3(side * (hw + 0.02), UPSTAIRS, (front + back) / 2.0), Vector3(0.07, 0.13, front - back), Props.CREAM)
		Windows.paint(k, Vector3(side * hw, UPSTAIRS + 1.15, (front + back) / 2.0), Vector3(side, 0, 0), 0.56, 0.66, Props.CREAM, Props.LAMPLIT)
	_balcony(k, front, look)
	Props.lantern(k, Vector3(0.79, 1.9, front))
	var z := front + 0.24
	Props.barrel(k, Vector3(-hw + 0.22, 0.0, z), 0.2, 0.6)
	Props.cat(k, Vector3(-hw + 0.22, 0.6, z))
	Props.float_crate(k, Vector3(0.95, 0.0, z))
	Props.rods(k, hw, front)
	Props.bucket(k, Vector3(-0.88, 0.0, z + 0.04), look["accent"])
	Props.torus(k, Vector3(-hw - 0.08, 1.45, front - 0.55), Vector3.BACK, Vector3.UP, 0.24, 0.07, [Props.CREAM, Props.RED])
	Props.net(k, hw, (front + back) / 2.0)
	_garden(k, hw, front, -w / 2.0 - door_lx, w / 2.0 - door_lx, d / 2.0, int(b.get("seed", 1)))
	var chimney_top := _chimney(k, Vector3(-hw + 0.7, 0.0, back + 0.8), front, back, true, HOME_WALL_H, HOME_RIDGE)
	_vane(k, Vector3(hw - 0.6, HOME_RIDGE, (front + back) / 2.0), "fish")
	var node := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = "PaintedCottage"
	mi.mesh = k.mesh()
	mi.position.x = door_lx
	node.add_child(mi)
	node.add_child(Props.smoke(chimney_top + Vector3(door_lx, 0, 0)))
	return node


## A shallow balcony over the door: a glazed door behind it, a painted rail and pots of flowers.
static func _balcony(k, front: float, look: Dictionary) -> void:
	var y := UPSTAIRS + 0.1
	var half := 0.78
	var lip := front + 0.42
	Windows.paint(k, Vector3(0, y + 0.72, front), Vector3.BACK, 0.62, 1.18, Props.CREAM, Props.LAMPLIT)
	k.box("planks", Vector3(0, y - 0.02, front + 0.21), Vector3(half * 2.0, 0.09, 0.44), Props.CREAM)
	for x in [-0.62, 0.62]:
		Props.beam(k, Vector3(x, y - 0.3, front + 0.02), Vector3(x, y - 0.05, front + 0.32), 0.035, Props.CREAM)
	for i in 9:
		var x := -half + 0.05 + i * (half * 2.0 - 0.1) / 8.0
		Props.beam(k, Vector3(x, y, lip - 0.04), Vector3(x, y + 0.5, lip - 0.04), 0.022, Props.CREAM)
	Props.beam(k, Vector3(-half, y + 0.52, lip - 0.04), Vector3(half, y + 0.52, lip - 0.04), 0.04, Props.CREAM)
	for side in [-1.0, 1.0]:
		Props.beam(k, Vector3(side * half, y + 0.52, front), Vector3(side * half, y + 0.52, lip - 0.04), 0.035, Props.CREAM)
		var pot := Vector3(side * 0.55, y + 0.03, front + 0.22)
		Props.lathe(k, pot, [Vector2(0.08, 0.0), Vector2(0.11, 0.17)], Color("#c8604a"), 10)
		_bush(k, pot + Vector3(0, 0.22, 0), 0.13, Props.RED if side < 0.0 else Color("#f6a0b8"))


const BLOOMS := [Color("#e8503c"), Color("#f6a0b8"), Color("#fff0d0"), Color("#f0b83c"), Color("#b890e0"), Color("#7fb8e8")]


## A round leafy clump of blobs, `r` across the middle, with blossoms of `bloom` over it.
static func _bush(k, at: Vector3, r: float, bloom: Color) -> void:
	k.blob("color", at, Vector3(r, r * 0.85, r), Props.LEAF)
	for i in 5:
		var a := TAU * i / 5.0 + at.x * 3.0
		k.blob("color", at + Vector3(cos(a) * r * 0.75, -r * 0.2 + r * 0.25 * (i % 2), sin(a) * r * 0.6), Vector3.ONE * r * 0.62,
			Props.LEAF.lightened(0.07 * (i % 3)).darkened(0.05 * (i % 2)))
	for i in 7:
		var a := TAU * i / 7.0 + at.z * 5.0
		var out := 0.55 + 0.35 * (i % 2)
		k.blob("color", at + Vector3(cos(a) * r * out, r * (0.95 - 0.45 * (i % 2)), sin(a) * r * out), Vector3.ONE * maxf(0.035, r * 0.17), bloom)


## A tuft of leaf blades with a flower on a stem in the middle.
static func _flower(k, at: Vector3, height: float, bloom: Color) -> void:
	for i in 4:
		var a := TAU * i / 4.0 + at.x * 7.0
		k.blob("color", at + Vector3(cos(a) * 0.06, 0.04, sin(a) * 0.05), Vector3(0.06, 0.05, 0.045), Props.LEAF.lightened(0.06 * (i % 2)))
	var head := at + Vector3(0, height, 0)
	Props.beam(k, at, head, 0.01, Props.LEAF.darkened(0.15))
	for i in 5:
		var a := TAU * i / 5.0
		k.blob("color", head + Vector3(cos(a) * 0.045, 0.0, sin(a) * 0.045), Vector3(0.038, 0.025, 0.038), bloom)
	k.blob("color", head + Vector3(0, 0.02, 0), Vector3.ONE * 0.025, Color("#f8d048"))


## The plot's ground beside and in front of the house (none of it walkable): shrubs down both sides, flowers along the
## foot of the front wall and the front edge, leaving the doorway clear. `left` and `right` are the plot's edges and
## `edge` its front, all measured from the door.
static func _garden(k, hw: float, front: float, left: float, right: float, edge: float, garden_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = garden_seed
	for strip in [[left + 0.3, -hw - 0.35], [hw + 0.35, right - 0.3]]:
		var from: float = strip[0]
		var to: float = maxf(from, strip[1])
		var z := front - 2.6
		while z < edge - 0.25:
			var x := rng.randf_range(from, to)
			_bush(k, Vector3(x, 0.2, z), rng.randf_range(0.24, 0.36), BLOOMS[rng.randi() % BLOOMS.size()])
			_flower(k, Vector3(rng.randf_range(from, to), 0.0, z + 0.33), rng.randf_range(0.2, 0.34), BLOOMS[rng.randi() % BLOOMS.size()])
			z += 0.55
	var x := left + 0.25
	while x < right - 0.2:
		if absf(x) > 0.85:
			# low along the very front edge, so nothing by the wall is hidden
			_flower(k, Vector3(x, 0.0, edge - 0.14 + rng.randf_range(-0.05, 0.05)), rng.randf_range(0.1, 0.2), BLOOMS[rng.randi() % BLOOMS.size()])
			k.blob("color", Vector3(x + 0.16, 0.05, edge - 0.16), Vector3(0.11, 0.09, 0.09), Props.LEAF.darkened(0.08 * rng.randi_range(0, 2)))
		x += 0.34
	for side in [-1.0, 1.0]:
		for at in [1.3, 2.15]:
			if at < hw - 0.5:
				_bush(k, Vector3(side * at, 0.13, front + 0.16), 0.17, BLOOMS[rng.randi() % BLOOMS.size()])


# ---------------------------------------------------------------- shell

static func _walls(k, hw: float, front: float, back: float, look: Dictionary, wall_h := WALL_H, ridge_h := RIDGE) -> void:
	var mid := (front + back) / 2.0
	k.poly("wall", [Vector3(-hw, 0, front), Vector3(hw, 0, front), Vector3(hw, wall_h, front), Vector3(-hw, wall_h, front)], Vector3.BACK)
	k.poly("wall", [Vector3(-hw, 0, back), Vector3(hw, 0, back), Vector3(hw, wall_h, back), Vector3(-hw, wall_h, back)], Vector3.FORWARD)
	for side in [-1.0, 1.0]:
		var x: float = side * hw
		var n := Vector3(side, 0, 0)
		k.poly("wall", [Vector3(x, 0, front), Vector3(x, 0, back), Vector3(x, wall_h, back), Vector3(x, wall_h, front)], n)
		k.poly("wall", [Vector3(x, wall_h, front), Vector3(x, wall_h, back), Vector3(x, ridge_h - 0.04, mid)], n)
	# cream corner boards and a painted skirting round the foot
	for x in [-hw, hw]:
		for z in [front, back]:
			k.box("color", Vector3(x, wall_h / 2.0, z), Vector3(0.16, wall_h, 0.16), Props.CREAM)
	var skirt: Color = look["accent"]
	for z in [front + 0.02, back - 0.02]:
		k.box("color", Vector3(0, 0.1, z), Vector3(hw * 2.0 + 0.1, 0.2, 0.06), skirt)
	for x in [-hw - 0.02, hw + 0.02]:
		k.box("color", Vector3(x, 0.1, mid), Vector3(0.06, 0.2, front - back + 0.1), skirt)


static func _roof(k, hw: float, front: float, back: float, look: Dictionary, wall_h := WALL_H, ridge_h := RIDGE) -> void:
	var mid := (front + back) / 2.0
	var slope := (ridge_h - wall_h) / (front - mid)
	var over := 0.28
	var eave := wall_h - over * slope + 0.06
	var x := hw + 0.26
	var ridge := ridge_h + 0.06
	for side in [1.0, -1.0]:
		var z: float = (front + over) if side > 0.0 else (back - over)
		var pts := [Vector3(-x, ridge, mid), Vector3(x, ridge, mid), Vector3(x, eave, z), Vector3(-x, eave, z)]
		var n := Vector3(0, absf(z - mid), side * (ridge - eave)).normalized()
		k.poly("roof", pts, n)
		var lift := Vector3(0, 0.09, 0)
		k.poly("color", [pts[0] - lift, pts[1] - lift, pts[2] - lift, pts[3] - lift], -n, Props.DARK)
		# the eave board, and a barge board up each end of the slope
		Props.beam(k, Vector3(-x, eave - 0.04, z), Vector3(x, eave - 0.04, z), 0.055, Props.CREAM)
		for end in [-x, x]:
			Props.beam(k, Vector3(end, eave - 0.02, z), Vector3(end, ridge - 0.02, mid), 0.07, Props.CREAM)
	Props.beam(k, Vector3(-x - 0.05, ridge + 0.02, mid), Vector3(x + 0.05, ridge + 0.02, mid), 0.085, (look["roof"] as Color).darkened(0.22))
	for end in [-x - 0.06, x + 0.06]:
		k.blob("color", Vector3(end, ridge + 0.02, mid), Vector3.ONE * 0.12, Props.CREAM)


## The little gable over the door, with its round attic window.
static func _gable(k, door_lx: float, front: float, look: Dictionary, wall_h := WALL_H, ridge_h := RIDGE, half_depth := 1.2) -> void:
	var half := 0.86
	var apex := wall_h + 0.83
	var rise := (apex - wall_h) / half
	var z := front + 0.05
	k.poly("wall", [Vector3(door_lx - half, wall_h - 0.33, z), Vector3(door_lx + half, wall_h - 0.33, z), Vector3(door_lx + half, wall_h, z), Vector3(door_lx - half, wall_h, z)], Vector3.BACK)
	k.poly("wall", [Vector3(door_lx - half, wall_h, z), Vector3(door_lx + half, wall_h, z), Vector3(door_lx, apex, z)], Vector3.BACK)
	Props.beam(k, Vector3(door_lx - half, wall_h - 0.33, z), Vector3(door_lx + half, wall_h - 0.33, z), 0.045, Props.CREAM)
	# its two slopes run back until they meet the main roof's front slope
	var main_slope := (ridge_h - wall_h) / half_depth
	var out := half + 0.2
	var low := apex - out * rise + 0.08
	var top := apex + 0.08
	var lip := front + 0.36
	var meet_top := front - (top - wall_h - 0.06) / main_slope
	var meet_low := front - (low - wall_h - 0.06) / main_slope
	for side in [-1.0, 1.0]:
		var ex: float = door_lx + side * out
		var n := Vector3(side * rise, 1.0, 0).normalized()
		var pts := [Vector3(ex, low, lip), Vector3(door_lx, top, lip), Vector3(door_lx, top, meet_top), Vector3(ex, low, meet_low)]
		k.poly("roof", pts, n)
		var lift := Vector3(0, 0.08, 0)
		k.poly("color", [pts[0] - lift, pts[1] - lift, pts[2] - lift, pts[3] - lift], -n, Props.DARK)
		Props.beam(k, Vector3(ex, low - 0.03, lip), Vector3(door_lx, top - 0.03, lip), 0.065, Props.CREAM)
	Props.beam(k, Vector3(door_lx, top + 0.02, lip + 0.03), Vector3(door_lx, top + 0.02, meet_top), 0.07, (look["roof"] as Color).darkened(0.22))
	k.blob("color", Vector3(door_lx, top + 0.03, lip + 0.05), Vector3.ONE * 0.1, Props.CREAM)
	Props.porthole(k, Vector3(door_lx, wall_h + 0.21, z), Vector3.BACK, 0.2)


## A round-headed plank door with a little window and a brass knob, on a stone step.
static func _door(k, x: float, front: float, locked: bool) -> void:
	var paint: Color = VBld.LOCKED_DOOR if locked else VBld.OPEN_DOOR
	var r := 0.48
	var spring := 1.42
	var z := front + 0.05
	# one leaf, fanned from the middle of the sill so every face rises from it to the arch (the exterior check reads
	# a door's height from such faces)
	var edge := [Vector3(x + r, 0, z)]
	for i in 17:
		var a := PI * i / 16.0
		edge.append(Vector3(x + cos(a) * r, spring + sin(a) * r, z))
	edge.append(Vector3(x - r, 0, z))
	for i in edge.size() - 1:
		k.poly("color", [Vector3(x, 0, z), edge[i], edge[i + 1]], Vector3.BACK, paint)
	for i in 16:
		var a := PI * i / 16.0
		var b := PI * (i + 1) / 16.0
		Props.beam(k, Vector3(x + cos(a) * (r + 0.06), spring + sin(a) * (r + 0.06), z + 0.02),
			Vector3(x + cos(b) * (r + 0.06), spring + sin(b) * (r + 0.06), z + 0.02), 0.07, Props.CREAM)
	for side in [-1.0, 1.0]:
		k.box("color", Vector3(x + side * (r + 0.06), spring / 2.0, z + 0.02), Vector3(0.14, spring + 0.04, 0.12), Props.CREAM)
	for i in [-1, 0, 1]:
		k.box("color", Vector3(x + i * 0.23, 0.72, z + 0.006), Vector3(0.022, 1.36, 0.012), paint.darkened(0.25))
	Props.porthole(k, Vector3(x, 1.45, z), Vector3.BACK, 0.16)
	if locked:
		VBld._door_lock(k, Vector3(x, 0.95, z), r * 2.0, 1.9)
	else:
		k.blob("color", Vector3(x + 0.3, 0.9, z + 0.06), Vector3.ONE * 0.06, Props.BRASS)
	k.box("stone", Vector3(x, 0.035, front + 0.17), Vector3(1.24, 0.07, 0.3), Color("#c9bfae"))


static func _front_window(k, p: Vector3, look: Dictionary) -> void:
	Windows.paint(k, p, Vector3.BACK, 0.56, 0.66, Props.CREAM, Props.LAMPLIT)
	var shutter: Color = look.get("shutter", look["accent"])
	for side in [-1.0, 1.0]:
		var x: float = p.x + side * 0.54
		k.box("color", Vector3(x, p.y, p.z + 0.05), Vector3(0.24, 0.76, 0.07), shutter)
		for i in 4:
			k.box("color", Vector3(x, p.y - 0.24 + i * 0.16, p.z + 0.095), Vector3(0.17, 0.045, 0.02), shutter.lightened(0.22))
	# the flower box under the sill
	var y := p.y - 0.55
	k.box("planks", Vector3(p.x, y, p.z + 0.15), Vector3(0.84, 0.17, 0.22), Props.WOOD)
	k.box("color", Vector3(p.x, y + 0.09, p.z + 0.15), Vector3(0.9, 0.035, 0.26), Props.CREAM)
	var blooms := [Props.RED, Color("#f6a0b8"), Color("#fff0d0"), Color("#f0b83c"), Color("#b890e0")]
	for i in 7:
		var x := p.x - 0.34 + i * 0.113
		k.blob("color", Vector3(x, y + 0.14, p.z + 0.16 + 0.02 * (i % 2)), Vector3(0.09, 0.07, 0.08), Props.LEAF.darkened(0.1 * (i % 3)))
		k.blob("color", Vector3(x, y + 0.21 + 0.03 * (i % 2), p.z + 0.2), Vector3.ONE * 0.05, blooms[(i * 3) % blooms.size()])
	for i in 2:
		var x := p.x - 0.26 + i * 0.52
		for j in 3:
			k.blob("color", Vector3(x + 0.02 * j, y - 0.07 - j * 0.075, p.z + 0.27), Vector3(0.05, 0.045, 0.035), Props.LEAF)


static func _side_window(k, side: float, hw: float, mid: float, look: Dictionary) -> void:
	var n := Vector3(side, 0, 0)
	Windows.paint(k, Vector3(side * hw, 1.32, mid + 0.15), n, 0.56, 0.66, Props.CREAM, Props.LAMPLIT)
	Props.porthole(k, Vector3(side * hw, 2.74, mid), n, 0.17)
	k.box("color", Vector3(side * (hw + 0.14), 0.78, mid + 0.15), Vector3(0.18, 0.14, 0.78), look["accent"])
	for i in 5:
		k.blob("color", Vector3(side * (hw + 0.15), 0.9, mid - 0.13 + i * 0.14), Vector3(0.09, 0.08, 0.09), Props.LEAF)
		k.blob("color", Vector3(side * (hw + 0.2), 0.97, mid - 0.13 + i * 0.14), Vector3.ONE * 0.045, Props.RED if i % 2 == 0 else Props.CREAM)


static func _chimney(k, at: Vector3, front: float, back: float, tall: bool, wall_h := WALL_H, ridge_h := RIDGE) -> Vector3:
	var mid := (front + back) / 2.0
	var roof_y := ridge_h - absf(at.z - mid) * (ridge_h - wall_h) / (front - mid)
	var top := roof_y + (0.72 if tall else 0.55)
	k.box("brick", Vector3(at.x, (roof_y - 0.3 + top) / 2.0, at.z), Vector3(0.34, top - roof_y + 0.3, 0.34), Color("#c46a52"))
	k.box("color", Vector3(at.x, top + 0.04, at.z), Vector3(0.46, 0.1, 0.46), Props.CREAM)
	Props.lathe(k, Vector3(at.x, top + 0.08, at.z), [Vector2(0.11, 0.0), Vector2(0.09, 0.2)], Color("#b0563c"))
	return Vector3(at.x, top + 0.34, at.z)


## A weathervane on the ridge: a gilt fish on Gil's, a red pennant on the equipment shack.
static func _vane(k, at: Vector3, variant: String) -> void:
	Props.beam(k, at, at + Vector3(0, 0.68, 0), 0.022, Props.IRON)
	k.blob("color", at + Vector3(0, 0.3, 0), Vector3.ONE * 0.055, Props.BRASS)
	var top := at + Vector3(0, 0.62, 0)
	if variant == "fish":
		Props.fish(k, top + Vector3(0, 0.06, 0), 0.4, Props.BRASS)
	else:
		for n in [Vector3.BACK, Vector3.FORWARD]:
			k.poly("color", [top + Vector3(0.02, 0.08, 0), top + Vector3(0.5, -0.04, 0), top + Vector3(0.02, -0.18, 0)], n, Props.RED)
		k.blob("color", top + Vector3(0, 0.12, 0), Vector3.ONE * 0.05, Props.BRASS)


