extends RefCounted
## The two fisherman's shacks on the Bellerive docks (shop "fishery"), standing on the pier's planks: weathered upright
## boards under a patched, rusty tin roof weighed down with stones, an open lean-to on one side, a lamplit window, a
## crooked stovepipe and the clutter of the trade. Gil's is faded sea-blue, with fish drying under the lean-to, crab
## pots and a cat asleep on a barrel; the Harbour Equipment Shack is faded red, with its lean-to full of oars, rope
## and an anchor. They are work sheds, not houses: keep them that way.
## Origin at the footprint's centre on the deck, front facing +z. Everything on the deck stays inside the footprint.

const VBld = preload("res://scripts/gfx/voxel_buildings.gd")
const Props = preload("res://scripts/gfx/harbor_props.gd")
const Details = preload("res://scripts/gfx/cove_details.gd")
const Stucco = preload("res://scripts/gfx/cove_stucco.gdshader")

const LOOKS := {
	"fish": {"wall": Color("#7fa9a4"), "patch": Color("#b39069"), "roof": [Color("#b9674c"), Color("#b4bcb6"), Color("#c88a5c")], "lean": -1.0},
	"gear": {"wall": Color("#b4675a"), "patch": Color("#a98e6c"), "roof": [Color("#6f8f94"), Color("#b4bcb6"), Color("#9aa09a")], "lean": 1.0},
}
const TRIM := Color("#e9dcc0")
const TIMBER := Color("#7a583c")
const PALE := Color("#b08c64")
const STONE := Color("#a9a49a")

const WALL_H := 2.05
const APEX := 3.05

static var _materials := {}


static func build(b: Dictionary, door_lx: float) -> Node3D:
	var variant := "gear" if "harbour_shack" in b.get("rooms", []) else "fish"
	var look: Dictionary = LOOKS[variant]
	var w: float = b["w"]
	var d: float = b["d"]
	var side: float = look["lean"]  # +1 right, -1 left (Gil stands on the left, so his window goes right)
	var front := d / 2.0 - 0.45  # the wall stands back, leaving a porch's width of deck for gear
	var back := -d / 2.0 + 0.15
	# the hut leans a little to the side away from its lean-to
	var mid_x := door_lx - side * 0.12
	var half := 1.3
	var k = VBld.Kit.new()
	k.soft = true
	k.material_overrides["wall"] = _boards(look["wall"])
	k.material_overrides["patch"] = _boards(look["patch"])
	for i in 3:
		k.material_overrides["tin%d" % i] = _tin(look["roof"][i], i == 1)
	_hut(k, mid_x, half, front, back)
	_roof(k, mid_x, half, front, back)
	_door(k, door_lx, front, b.get("locked", false))
	_window(k, Vector3(door_lx - side * 0.93, 1.18, front), variant == "fish")
	Props.lantern(k, Vector3(door_lx + side * 0.8, 1.72, front))
	Props.porthole(k, Vector3(mid_x, 2.43, front + 0.02), Vector3.BACK, 0.19)
	for s in [-1.0, 1.0]:
		Props.porthole(k, Vector3(mid_x + s * half, 1.3, front - 0.5), Vector3(s, 0, 0), 0.2)
	var lean_from := mid_x + side * half
	var lean_to := side * (w / 2.0 - 0.14)
	_lean_to(k, lean_from, lean_to, front, back)
	var z := front + 0.24
	var far := -side * (w / 2.0 - 0.45)  # the open deck beside the hut, across from the lean-to
	var under := (lean_from + lean_to) / 2.0
	Props.torus(k, Vector3(door_lx + side * 0.8, 1.06, front + 0.08), Vector3.RIGHT, Vector3.UP, 0.21, 0.065, [Props.CREAM, Props.RED])
	_buoy_line(k, Vector3(mid_x - side * (half - 0.02), 1.86, front + 0.08))
	if variant == "fish":
		Props.sign_fish(k, Vector3(door_lx, 2.03, front + 0.14), Color("#3f7f84"))
		_drying_rack(k, lean_from, lean_to, front - 0.1)
		Props.barrel(k, Vector3(under - 0.22, 0.0, z), 0.2, 0.52)
		Props.cat(k, Vector3(under - 0.22, 0.52, z))
		Props.bucket(k, Vector3(under + 0.26, 0.0, z + 0.06), Color("#4a8f94"))
		Props.net(k, mid_x - side * half, (front + back) / 2.0 + 0.1)
		_crab_pot(k, Vector3(far, 0.0, front - 0.25), 0.62)
		_crab_pot(k, Vector3(far + 0.04, 0.34, front - 0.3), 0.54)
		Props.float_crate(k, Vector3(far, 0.0, z + 0.04))
		Props.rods(k, door_lx + 0.27 - side * 0.61, front)  # beside the door, under the window
	else:
		Props.sign_anchor(k, Vector3(door_lx, 2.03, front + 0.14), Color("#3d6f86"))
		Props.oars(k, under + 0.62, front - 0.55)
		Props.anchor(k, Vector3(under + 0.18, 0.04, front + 0.2), 0.72, Props.IRON)
		Props.barrel(k, Vector3(under - 0.3, 0.0, front - 0.3), 0.22, 0.6)
		Props.coil(k, Vector3(under - 0.3, 0.64, front - 0.3), 0.14)
		Props.coil(k, Vector3(under - 0.3, 0.04, z + 0.02), 0.18)
		Props.net(k, mid_x - side * half, (front + back) / 2.0 + 0.1)
		Props.crate(k, Vector3(far, 0.0, front - 0.2), 0.5)
		Props.crate(k, Vector3(far - 0.03, 0.5, front - 0.22), 0.34)
		Props.float_crate(k, Vector3(far + 0.05, 0.0, z + 0.04))
	var pipe_x := mid_x - side * 0.72
	var pipe_top := _stovepipe(k, Vector3(pipe_x, _roof_y(pipe_x, mid_x, half), back + 0.55))
	var node := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = "HarborShack"
	mi.mesh = k.mesh()
	node.add_child(mi)
	node.add_child(Props.smoke(pipe_top))
	return node


## Upright weathered boards with their nail heads, painted `colour` (cove_stucco.gdshader, so they fade with the rest).
static func _boards(colour: Color) -> ShaderMaterial:
	var key := "boards" + colour.to_html()
	if not _materials.has(key):
		var mat := ShaderMaterial.new()
		mat.resource_name = "Shack boards"
		mat.shader = Stucco
		mat.set_shader_parameter("paint", colour)
		mat.set_shader_parameter("albedo_tex", load(Details.TEX + "wood.png"))
		mat.set_shader_parameter("normal_tex", load(Details.TEX + "wood_n.png"))
		mat.set_shader_parameter("uv_scale", 0.55)
		mat.set_shader_parameter("relief_depth", 0.8)
		mat.set_shader_parameter("relief", 1.8)
		_materials[key] = mat
	return _materials[key]


## Corrugated tin painted `colour`: `rusty` sheets keep the texture's rust runs, the rest only its ribs.
static func _tin(colour: Color, rusty: bool) -> ShaderMaterial:
	var key := "tin%s%s" % [colour.to_html(), rusty]
	if not _materials.has(key):
		var mat := Details.roof_material("coral", null, true).duplicate() as ShaderMaterial
		mat.set_shader_parameter("clay", colour)
		if not rusty:
			# the bare sheet's grey, so the two kinds sit at one brightness
			mat.set_shader_parameter("albedo_tex", null)
			mat.set_shader_parameter("clay", colour * 0.66)
		mat.set_shader_parameter("span", Vector2(1.3, 1.3))
		_materials[key] = mat
	return _materials[key]


# ---------------------------------------------------------------- shell

static func _hut(k, mid_x: float, half: float, front: float, back: float) -> void:
	var l := mid_x - half
	var r := mid_x + half
	for face in [[front, Vector3.BACK], [back, Vector3.FORWARD]]:
		var z: float = face[0]
		var n: Vector3 = face[1]
		k.poly("wall", [Vector3(l, 0, z), Vector3(r, 0, z), Vector3(r, WALL_H, z), Vector3(l, WALL_H, z)], n)
		k.poly("wall", [Vector3(l, WALL_H, z), Vector3(r, WALL_H, z), Vector3(mid_x, APEX, z)], n)
	for s in [-1.0, 1.0]:
		var x: float = mid_x + s * half
		k.poly("wall", [Vector3(x, 0, front), Vector3(x, 0, back), Vector3(x, WALL_H, back), Vector3(x, WALL_H, front)], Vector3(s, 0, 0))
	# corner posts, the sill beam and the tie beam across the gable
	for x in [l, r]:
		for z in [front, back]:
			k.box("planks", Vector3(x, WALL_H / 2.0, z), Vector3(0.15, WALL_H + 0.04, 0.15), TIMBER)
	k.box("planks", Vector3(mid_x, 0.08, front + 0.03), Vector3(half * 2.0 + 0.1, 0.16, 0.08), TIMBER)
	k.box("planks", Vector3(mid_x, WALL_H + 0.02, front + 0.03), Vector3(half * 2.0, 0.1, 0.07), TIMBER)
	# boards nailed over old holes
	for p in [[l + 0.34, 0.42, 0.44, 0.3, -0.06], [r - 0.3, 0.34, 0.34, 0.4, 0.09], [mid_x - 0.52, 2.3, 0.26, 0.34, -0.1]]:
		var c := Vector3(p[0], p[1], front + 0.022)
		var tilt: float = p[4]
		var u := Vector3(cos(tilt), sin(tilt), 0) * (p[2] as float) / 2.0
		var v := Vector3(-sin(tilt), cos(tilt), 0) * (p[3] as float) / 2.0
		k.poly("patch", [c - u - v, c + u - v, c + u + v, c - u + v], Vector3.BACK)
		for su in [-0.72, 0.72]:
			for sv in [-0.7, 0.7]:
				k.blob("color", c + u * su + v * sv + Vector3(0, 0, 0.008), Vector3.ONE * 0.018, Props.DARK)


static func _roof_y(x: float, mid_x: float, half: float) -> float:
	return APEX - absf(x - mid_x) * (APEX - WALL_H) / half


## Two slopes of lapped tin sheets, each a shade and a length of its own, the ridge running front to back.
static func _roof(k, mid_x: float, half: float, front: float, back: float) -> void:
	var out := half + 0.24
	var from := back - 0.16
	var sheets := 3
	var run := (front + 0.3 - from) / sheets
	for s in [-1.0, 1.0]:
		var eave_x: float = mid_x + s * out
		var eave_y := _roof_y(eave_x, mid_x, half) + 0.07
		var n := Vector3(s * (APEX - WALL_H), half, 0).normalized()
		for i in sheets:
			var z0 := from + i * run - 0.03
			var z1 := from + (i + 1) * run + 0.03
			var lift := n * (0.012 * (i % 2))
			var droop := 0.05 * ((i + (1 if s > 0.0 else 0)) % 3)
			var tip := Vector3(eave_x + s * droop * 0.7, eave_y - droop * 0.5, 0)
			var top := Vector3(mid_x, APEX + 0.07, 0)
			var mat := "tin%d" % ((i + (0 if s < 0.0 else 2)) % 3)
			k.poly(mat, [top + Vector3(0, 0, z0) + lift, top + Vector3(0, 0, z1) + lift, tip + Vector3(0, 0, z1) + lift, tip + Vector3(0, 0, z0) + lift], n)
		var under := Vector3(0, -0.06, 0)
		k.poly("color", [Vector3(mid_x, APEX + 0.07, from) + under, Vector3(mid_x, APEX + 0.07, front + 0.3) + under,
			Vector3(eave_x, eave_y, front + 0.3) + under, Vector3(eave_x, eave_y, from) + under], -n, Props.DARK)
		# a patch of another sheet, and the barge boards at both gables
		var up := Vector3(-s * half, APEX - WALL_H, 0).normalized()
		var px: float = mid_x + s * 0.68
		var at := Vector3(px, _roof_y(px, mid_x, half) + 0.07, front - 0.42 if s < 0.0 else back + 0.7) + n * 0.035
		var across := Vector3(0, 0, 0.27)
		k.poly("tin%d" % (1 if s < 0.0 else 0), [at - up * 0.24 - across, at - up * 0.24 + across, at + up * 0.22 + across, at + up * 0.22 - across], n)
		for z in [from - 0.02, front + 0.32]:
			Props.beam(k, Vector3(eave_x, eave_y - 0.03, z), Vector3(mid_x, APEX + 0.03, z), 0.05, PALE)
		# stones holding the sheets down
		for i in 2:
			var sx: float = mid_x + s * (0.5 + 0.55 * i)
			var sz := back + 0.45 + 0.75 * i if s < 0.0 else front - 0.15 - 0.8 * i
			k.blob("color", Vector3(sx, _roof_y(sx, mid_x, half) + 0.15, sz), Vector3(0.12, 0.08, 0.1), STONE.darkened(0.08 * i))
	Props.beam(k, Vector3(mid_x, APEX + 0.11, from - 0.06), Vector3(mid_x, APEX + 0.11, front + 0.36), 0.055, TIMBER)


## A plank door in the faded blue (or a locked one in crimson), under a little tin hood, on a step of planks.
static func _door(k, x: float, front: float, locked: bool) -> void:
	var paint: Color = VBld.LOCKED_DOOR if locked else VBld.OPEN_DOOR
	var z := front + 0.04
	k.box("planks", Vector3(x, 0.89, z), Vector3(1.04, 1.78, 0.06), TIMBER)
	for i in 4:
		k.box("planks", Vector3(x - 0.315 + i * 0.21, 0.86 - 0.015 * (i % 2), z + 0.035), Vector3(0.2, 1.64, 0.04), paint.darkened(0.05 * (i % 2)))
	for y in [0.38, 1.36]:
		k.box("planks", Vector3(x, y, z + 0.07), Vector3(0.82, 0.09, 0.03), PALE)
	Props.porthole(k, Vector3(x, 1.08, z + 0.05), Vector3.BACK, 0.13)
	if locked:
		VBld._door_lock(k, Vector3(x, 0.8, z + 0.02), 0.9, 1.6)
	else:
		k.blob("color", Vector3(x + 0.3, 0.8, z + 0.1), Vector3.ONE * 0.055, Props.BRASS)
	# the hood
	var a := Vector3(x - 0.64, 1.86, front + 0.02)
	var b := Vector3(x + 0.64, 1.86, front + 0.02)
	var drop := Vector3(0, -0.12, 0.32)
	var n := Vector3(0, 0.32, 0.12).normalized()
	k.poly("tin0", [a, b, b + drop, a + drop], n)
	var under := Vector3(0, -0.04, 0)
	k.poly("color", [a + under, b + under, b + drop + under, a + drop + under], -n, Props.DARK)
	for px in [-0.58, 0.58]:
		Props.beam(k, Vector3(x + px, 1.58, front + 0.04), Vector3(x + px, 1.73, front + 0.3), 0.03, TIMBER)
	k.box("planks", Vector3(x, 0.035, front + 0.17), Vector3(1.16, 0.07, 0.28), PALE)


## A small lamplit window with tied-back curtains and tins of herbs, or old bottles, on the sill.
static func _window(k, p: Vector3, herbs: bool) -> void:
	k.box("color", p + Vector3(0, 0, 0.03), Vector3(0.66, 0.7, 0.06), TRIM)
	var z := p.z + 0.065
	k.poly("glow", [Vector3(p.x - 0.25, p.y - 0.27, z), Vector3(p.x + 0.25, p.y - 0.27, z), Vector3(p.x + 0.25, p.y + 0.27, z), Vector3(p.x - 0.25, p.y + 0.27, z)], Vector3.BACK, Color("#f0bd6a"))
	var cloth := Color("#d96a52")
	k.box("color", Vector3(p.x, p.y + 0.23, z + 0.012), Vector3(0.5, 0.09, 0.016), cloth)
	for side in [-1.0, 1.0]:
		k.box("color", Vector3(p.x + side * 0.21, p.y + 0.04, z + 0.008), Vector3(0.08, 0.34, 0.012), cloth)
	k.box("color", Vector3(p.x, p.y, z + 0.015), Vector3(0.035, 0.54, 0.02), TRIM)
	k.box("color", Vector3(p.x, p.y + 0.02, z + 0.015), Vector3(0.5, 0.035, 0.02), TRIM)
	k.box("planks", Vector3(p.x, p.y - 0.37, p.z + 0.1), Vector3(0.74, 0.07, 0.2), PALE)
	k.box("planks", Vector3(p.x, p.y + 0.38, p.z + 0.07), Vector3(0.72, 0.08, 0.12), PALE)
	var tins := [Color("#c8604a"), Color("#e9dcc0"), Color("#4f8f8a")]
	for i in 3:
		var at := Vector3(p.x - 0.19 + i * 0.19, p.y - 0.34, p.z + 0.13)
		if herbs:
			Props.lathe(k, at, [Vector2(0.05, 0.0), Vector2(0.062, 0.11)], tins[i], 8)
			k.blob("color", at + Vector3(0, 0.16, 0), Vector3(0.075, 0.07, 0.07), Props.LEAF.darkened(0.08 * i))
		else:
			Props.lathe(k, at, [Vector2(0.045, 0.0), Vector2(0.05, 0.1), Vector2(0.018, 0.14), Vector2(0.018, 0.18)], tins[(i + 2) % 3], 8)


## An open shed against one side: posts, a plank back and half wall, and a low tin roof falling away from the hut.
static func _lean_to(k, from_x: float, to_x: float, front: float, back: float) -> void:
	var s := signf(to_x - from_x)
	var high := 1.98
	var low := 1.62
	var lip := front + 0.22
	var from := back - 0.08
	var rear := [Vector3(from_x, 0, back), Vector3(to_x, 0, back), Vector3(to_x, low - 0.04, back), Vector3(from_x, high - 0.04, back)]
	k.poly("wall", rear, Vector3.BACK)
	k.poly("wall", rear, Vector3.FORWARD)
	var rail := front - 0.55
	for n in [Vector3(s, 0, 0), Vector3(-s, 0, 0)]:
		k.poly("patch", [Vector3(to_x, 0, back), Vector3(to_x, 0, rail), Vector3(to_x, 0.72, rail), Vector3(to_x, 0.72, back)], n)
	k.box("planks", Vector3(to_x, 0.74, (back + rail) / 2.0), Vector3(0.1, 0.07, rail - back), PALE)
	for z in [front - 0.02, back]:
		k.box("planks", Vector3(to_x, low / 2.0, z), Vector3(0.11, low, 0.11), TIMBER)
	Props.beam(k, Vector3(to_x, low - 0.3, front - 0.02), Vector3(to_x - s * 0.28, low - 0.02, front - 0.02), 0.028, TIMBER)
	var top := high + 0.05
	var bottom := low + 0.01
	var edge := to_x + s * 0.1
	var n := Vector3(s * (top - bottom), absf(edge - from_x), 0).normalized()
	var run := (lip - from) / 2.0
	for i in 2:
		var z0 := from + i * run - 0.02
		var z1 := from + (i + 1) * run + 0.02
		var lift := n * (0.012 * i)
		k.poly("tin%d" % (1 + i), [Vector3(from_x, top, z0) + lift, Vector3(from_x, top, z1) + lift,
			Vector3(edge, bottom - 0.04 * i, z1) + lift, Vector3(edge, bottom - 0.04 * i, z0) + lift], n)
	var under := Vector3(0, -0.05, 0)
	k.poly("color", [Vector3(from_x, top, from) + under, Vector3(from_x, top, lip) + under,
		Vector3(edge, bottom, lip) + under, Vector3(edge, bottom, from) + under], -n, Props.DARK)
	Props.beam(k, Vector3(from_x, top - 0.04, lip), Vector3(edge, bottom - 0.06, lip), 0.035, PALE)


## The day's catch strung head-up along a pole under the lean-to.
static func _drying_rack(k, from_x: float, to_x: float, z: float) -> void:
	var a := Vector3(from_x, 1.55, z)
	var b := Vector3(to_x, 1.4, z)
	Props.beam(k, a, b, 0.018, PALE)
	var catch := [Color("#b9ccd4"), Color("#e8b06a"), Color("#a9c0b4"), Color("#d99a86")]
	for i in 4:
		var p := a.lerp(b, 0.16 + i * 0.22)
		Props.beam(k, p, p + Vector3(0, -0.1, 0), 0.006, Props.ROPE)
		var c := p + Vector3(0, -0.27, 0)
		var scales: Color = catch[i]
		k.blob("color", c, Vector3(0.07, 0.15, 0.035), scales)
		for n in [Vector3.BACK, Vector3.FORWARD]:
			k.poly("color", [c + Vector3(0, -0.11, 0), c + Vector3(0.075, -0.23, 0), c + Vector3(-0.075, -0.23, 0)], n, scales.darkened(0.12))
		k.blob("color", c + Vector3(0.018, 0.085, 0.033), Vector3.ONE * 0.014, Props.DARK)


## A slatted crab pot, netted across the front.
static func _crab_pot(k, at: Vector3, width: float) -> void:
	var h := 0.32
	var d := 0.36
	for y in [0.03, h]:
		for z in [-d / 2.0, d / 2.0]:
			Props.beam(k, at + Vector3(-width / 2.0, y, z), at + Vector3(width / 2.0, y, z), 0.022, PALE)
		for x in [-width / 2.0, width / 2.0]:
			Props.beam(k, at + Vector3(x, y, -d / 2.0), at + Vector3(x, y, d / 2.0), 0.022, PALE)
	for i in 4:
		var x := -width / 2.0 + i * width / 3.0
		for z in [-d / 2.0, d / 2.0]:
			Props.beam(k, at + Vector3(x, 0.03, z), at + Vector3(x, h, z), 0.016, TIMBER)
	for i in 4:
		var y := 0.07 + i * 0.065
		Props.beam(k, at + Vector3(-width / 2.0, y, d / 2.0), at + Vector3(width / 2.0, y + 0.06, d / 2.0), 0.005, Props.ROPE)
		Props.beam(k, at + Vector3(-width / 2.0, y + 0.06, d / 2.0), at + Vector3(width / 2.0, y, d / 2.0), 0.005, Props.ROPE)
	k.blob("color", at + Vector3(0, 0.12, 0), Vector3(0.1, 0.06, 0.08), Color("#d8703c"))


## Painted buoys hung on a line down the hut's outer corner.
static func _buoy_line(k, top: Vector3) -> void:
	Props.beam(k, top, top + Vector3(0, -0.82, 0), 0.008, Props.ROPE)
	var paints := [Color("#e8603c"), Color("#f4efe2"), Color("#4fb0a8")]
	for i in 3:
		var c := top + Vector3(0.03 * (i - 1), -0.22 - i * 0.29, 0.06)
		k.blob("color", c, Vector3(0.085, 0.12, 0.085), paints[i])
		Props.torus(k, c, Vector3.RIGHT, Vector3.BACK, 0.086, 0.014, [paints[(i + 1) % 3]])


## A crooked stovepipe with a tin hat; returns where its smoke starts.
static func _stovepipe(k, at: Vector3) -> Vector3:
	var iron := Color("#565a60")
	var bend := at + Vector3(0, 0.36, 0)
	var top := bend + Vector3(0.08, 0.32, 0)
	Props.beam(k, at + Vector3(0, -0.1, 0), bend, 0.075, iron)
	Props.beam(k, bend, top, 0.07, iron.lightened(0.06))
	Props.lathe(k, top + Vector3(0, 0.07, 0), [Vector2(0.16, 0.0), Vector2(0.02, 0.1)], iron.darkened(0.15), 10)
	k.box("color", bend, Vector3(0.19, 0.06, 0.19), iron.darkened(0.2))
	return top + Vector3(0, 0.24, 0)
