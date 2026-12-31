extends RefCounted
## Dustwell's jail (frontier_builder.gd, "frontier": "jail"): a squat blockhouse of grey stone, iron-barred windows, an
## iron-banded plank door with a barred peephole, a ribbed red porch roof on iron-shod posts, and a stepped stone false
## front carrying the JAIL sign and a sheriff's star. Local origin as frontier_builder.gd's; returns its top.

const VBld = preload("res://scripts/gfx/voxel_buildings.gd")
const Details = preload("res://scripts/gfx/frontier_details.gd")
const Lettering = preload("res://scripts/gfx/world_lettering.gd")

const PLINTH := 0.18
const PORCH := 1.15
## the top of the stone walls and the porch beam
const WALL := 3.0
const BEAM := 2.62

const MORTAR := Color("#6c6e76")
const STONES := [Color("#b4b7be"), Color("#a5a9b2"), Color("#c3c5ca"), Color("#999da8"), Color("#b9b8bc")]
const DRESSED := Color("#d3d4d6")
const BASE := Color("#868a95")
const TIMBER := Color("#93492f")
const TIMBER_DARK := Color("#6d3426")
const HONEY := Color("#d9a054")
const ROOF := Color("#c4553a")
const TEAL := Color("#3f7276")
const IRON := Color("#2d2f36")
const BRASS := Color("#f0c850")


static func build(node: Node3D, w: float, d: float, door_lx: float, locked: bool) -> float:
	var body := Node3D.new()
	body.position.z = -PORCH / 2.0
	node.add_child(body)
	var bd := d - PORCH
	var k := VBld.Kit.new()
	k.soft = true
	var rng := RandomNumberGenerator.new()
	rng.seed = int(w * 31.0 + d * 7.0)
	# the stones' outer faces: front, sides
	var zf := bd / 2.0 - 0.06
	var xs := w / 2.0 - 0.08
	var zp := bd / 2.0 + PORCH - 0.16
	var zfront := bd / 2.0 + PORCH - 0.03

	# the solid core behind the blocks (the mortar between them; it seals the whole shell)
	k.box("color", Vector3(0, WALL / 2.0, (zf - 0.06 - bd / 2.0 + 0.06) / 2.0), Vector3((xs - 0.05) * 2.0, WALL, zf - 0.06 + bd / 2.0 - 0.06), MORTAR)

	var door_w := 0.96
	var door_h := 2.02
	var span0 := door_lx - door_w / 2.0 - 0.16
	var span1 := door_lx + door_w / 2.0 + 0.16
	var windows := []
	for side in [[-xs, span0], [span1, xs]]:
		var mid: float = (side[0] + side[1]) / 2.0
		windows.append([mid, minf(1.02, side[1] - side[0] - 0.42)])
	var sill := PLINTH + 0.86
	var head := sill + 1.08

	# ---- the stonework: staggered courses, leaving the door and windows clear
	var course := 0.3
	var rows := int(ceil(WALL / course))
	for r in rows:
		var y0 := r * course
		var hh := minf(course, WALL - y0) - 0.025
		if hh < 0.05:
			continue
		var cy := y0 + hh / 2.0
		var low := r < 2
		# front, in the clear spans
		var clear := [[-xs, xs]]
		if y0 < PLINTH + door_h + 0.1:
			clear = _cut(clear, span0 + 0.03, span1 - 0.03)
		if y0 + hh > sill and y0 < head:
			for win in windows:
				clear = _cut(clear, win[0] - win[1] / 2.0 - 0.02, win[0] + win[1] / 2.0 + 0.02)
		for part in clear:
			_course(k, rng, part[0], part[1], cy, hh, zf, r, low, false)
		# the sides
		for sx in [-1.0, 1.0]:
			_course(k, rng, -bd / 2.0 + 0.08, zf - 0.02, cy, hh, sx * xs, r, low, true)

	# ---- the boardwalk and its step
	k.box("planks", Vector3(0, PLINTH / 2.0, (zf + zfront - 0.32) / 2.0), Vector3(w - 0.04, PLINTH, zfront - 0.32 - zf), Color("#c08a52"))
	k.box("planks", Vector3(door_lx, PLINTH / 4.0, zfront - 0.16), Vector3(1.4, PLINTH / 2.0, 0.32), Color("#a8713f"))
	for sx in [-1.0, 1.0]:
		k.box("planks", Vector3(sx * (w / 2.0 - 0.6), PLINTH / 2.0, zfront - 0.16), Vector3(1.2, PLINTH, 0.32), Color("#c08a52"))

	# ---- the door: teal planks, strap hinges, a barred peephole and a brass ring
	var foot := Vector3(door_lx, PLINTH, zf)
	for sx in [-1.0, 1.0]:
		var jx: float = sx * (door_w / 2.0 + 0.08)
		k.box("planks", foot + Vector3(jx, door_h / 2.0, 0.02), Vector3(0.15, door_h, 0.14), TIMBER)
		k.box("color", foot + Vector3(jx, 0.13, 0.04), Vector3(0.19, 0.26, 0.16), IRON)
	k.box("stone", foot + Vector3(0, door_h + 0.17, 0.02), Vector3(door_w + 0.6, 0.3, 0.18), DRESSED)
	k.box("planks", foot + Vector3(0, door_h / 2.0, -0.01), Vector3(door_w, door_h, 0.08), TEAL)
	for i in range(1, 6):
		k.box("color", foot + Vector3(-door_w / 2.0 + door_w * i / 6.0, door_h / 2.0, 0.032), Vector3(0.016, door_h - 0.04, 0.008), TEAL.darkened(0.35))
	for yy in [0.2, door_h - 0.22]:
		k.box("color", foot + Vector3(-0.08, yy, 0.045), Vector3(door_w - 0.2, 0.11, 0.025), IRON)
		for i in 4:
			k.blob("color", foot + Vector3(-door_w / 2.0 + 0.14 + i * 0.2, yy, 0.062), Vector3(0.025, 0.025, 0.016), DRESSED, 6, 4)
	var peep := foot + Vector3(0, door_h * 0.66, 0.045)
	k.box("color", peep, Vector3(0.48, 0.4, 0.025), IRON.lightened(0.18))
	k.box("glass", peep + Vector3(0, 0, 0.016), Vector3(0.36, 0.28, 0.01), Color("#8cc4dc"))
	for x in [-0.09, 0.0, 0.09]:
		k.box("color", peep + Vector3(x, 0, 0.032), Vector3(0.028, 0.3, 0.028), IRON)
	var latch := foot + Vector3(door_w * 0.3, door_h * 0.45, 0.045)
	k.box("color", latch, Vector3(0.14, 0.3, 0.025), Color("#d8952f"))
	k.ring("color", latch + Vector3(0, -0.05, 0.035), 0.065, 0.017, [BRASS], 14)
	if locked:
		VBld._door_lock(k, foot + Vector3(0, 1.0, 0.05), 0.8, 1.9)

	# ---- the barred windows, front and sides
	for win in windows:
		_barred(k, Vector3(win[0], (sill + head) / 2.0, zf), win[1], head - sill)
	for sx in [-1.0, 1.0]:
		var side := VBld.Kit.new()
		side.soft = true
		_barred(side, Vector3.ZERO, 0.62, 0.6)
		var mi := MeshInstance3D.new()
		mi.mesh = side.mesh()
		mi.position = Vector3(sx * xs, 1.75, 0.0)
		mi.rotation.y = sx * PI / 2.0
		body.add_child(mi)

	# ---- lanterns either side of the door
	for sx in [-1.0, 1.0]:
		var lp := Vector3(door_lx + sx * (door_w / 2.0 + 0.27), PLINTH + 1.62, zf + 0.12)
		k.box("color", lp + Vector3(0, 0.22, -0.06), Vector3(0.04, 0.04, 0.16), IRON)
		k.box("color", lp + Vector3(0, 0.15, 0), Vector3(0.19, 0.07, 0.19), IRON)
		k.box("glow", lp, Vector3(0.12, 0.22, 0.12), Color("#ffd890"))
		k.box("color", lp + Vector3(0, -0.14, 0), Vector3(0.16, 0.06, 0.16), IRON)

	# ---- the porch: heavy posts shod in iron, braces, a rail at each end, the ribbed red roof
	var posts := [-w / 2.0 + 0.16, w / 2.0 - 0.16]
	for px in posts:
		k.box("planks", Vector3(px, (PLINTH + BEAM) / 2.0, zp), Vector3(0.18, BEAM - PLINTH, 0.18), TIMBER)
		for yy in [PLINTH + 0.07, PLINTH + 0.4, BEAM - 0.22]:
			k.box("color", Vector3(px, yy, zp), Vector3(0.23, 0.09, 0.23), IRON)
		# the end rail back to the wall
		k.box("planks", Vector3(px, PLINTH + 0.78, (zf + zp) / 2.0), Vector3(0.09, 0.09, zp - zf), TIMBER)
		for i in [1, 2]:
			k.box("planks", Vector3(px, PLINTH + 0.39, lerpf(zf, zp, i / 3.0)), Vector3(0.06, 0.76, 0.06), TIMBER_DARK)
	Details.braces(k, posts, BEAM, zp)
	k.box("planks", Vector3(0, BEAM + 0.08, zp), Vector3(w - 0.06, 0.16, 0.2), TIMBER_DARK)
	var yw := WALL + 0.1
	var yb := BEAM + 0.17
	var lip := zp + 0.2
	k.poly("color", [Vector3(-w / 2.0, yw, zf), Vector3(w / 2.0, yw, zf), Vector3(w / 2.0, yb, lip), Vector3(-w / 2.0, yb, lip)], Vector3(0, 1, 0.3), ROOF)
	k.poly("color", [Vector3(-w / 2.0, yw - 0.07, zf), Vector3(w / 2.0, yw - 0.07, zf), Vector3(w / 2.0, yb - 0.07, lip), Vector3(-w / 2.0, yb - 0.07, lip)], Vector3.DOWN, TIMBER_DARK)
	k.box("color", Vector3(0, yb - 0.035, lip), Vector3(w + 0.04, 0.1, 0.07), ROOF.darkened(0.18))
	var ribs := int(w / 0.38)
	for i in ribs + 1:
		var x := -w / 2.0 + 0.03 + (w - 0.06) * i / ribs
		var a := Vector3(x, yw + 0.025, zf)
		var b := Vector3(x, yb + 0.025, lip)
		var half := Vector3(0.028, 0, 0)
		k.poly("color", [a - half, a + half, b + half, b - half], Vector3(0, 1, 0.3), ROOF.lightened(0.16))

	# ---- the flat roof, and the false front: three stone steps framed in dark timber
	k.box("tin", Vector3(0, WALL + 0.06, -0.05), Vector3(w - 0.2, 0.12, bd - 0.14), Color("#8a9099"))
	Details.chimney(k, Vector3(-w * 0.26, WALL + 0.1, -0.2), 1.45)
	var z := zf - 0.04
	var base := WALL
	# [centre x, width, top]
	var panels := [[-w * 0.36, w * 0.28, base + 1.0], [w * 0.36, w * 0.28, base + 1.0], [0.0, w * 0.46, base + 1.3]]
	for p in panels:
		var cx: float = p[0]
		var pw: float = p[1]
		var top: float = p[2]
		k.box("color", Vector3(cx, (base + top) / 2.0, z - 0.02), Vector3(pw, top - base, 0.1), MORTAR)
		var fr := int(ceil((top - base) / course - 0.05))
		var fh := (top - base) / fr
		for r in fr:
			_course(k, rng, cx - pw / 2.0, cx + pw / 2.0, base + (r + 0.5) * fh, fh - 0.025, z + 0.07, r, false, false)
		k.box("planks", Vector3(cx, top + 0.02, z + 0.02), Vector3(pw + 0.02, 0.09, 0.22), TIMBER_DARK)
		k.box("planks", Vector3(cx, top + 0.1, z + 0.02), Vector3(pw + 0.14, 0.08, 0.28), TIMBER.lightened(0.15))
		for sx in [-1.0, 1.0]:
			k.box("planks", Vector3(cx + sx * (pw / 2.0 - 0.06), (base + top) / 2.0, z + 0.03), Vector3(0.13, top - base, 0.16), TIMBER_DARK)
	for sx in [-1.0, 1.0]:
		Details.diamond(k, Vector3(sx * w * 0.36, base + 0.58, z + 0.09), 0.2, TIMBER_DARK, Color("#f2d27a"))

	# the sign
	var sy := base + 0.68
	var bw := minf(2.2, w * 0.46)
	k.box("planks", Vector3(0, sy, z + 0.11), Vector3(bw, 0.66, 0.1), TIMBER_DARK)
	load("res://scripts/gfx/town_finish.gd").frame(k, Vector3(0, sy, z + 0.165), Vector2(bw, 0.66))
	for sx in [-1.0, 1.0]:
		Details.diamond(k, Vector3(sx * (bw / 2.0 - 0.22), sy, z + 0.175), 0.11, HONEY, Color("#f2d27a"))
		Details.diamond(k, Vector3(sx * (bw / 2.0 + 0.14), sy, z + 0.14), 0.22, TIMBER_DARK, TIMBER)
	var label := Label3D.new()
	Lettering.apply(label, "JAIL")
	label.font_size = 64
	label.pixel_size = 0.0068
	label.outline_size = 0
	label.modulate = Color("#fff0c8")
	label.position = Vector3(0, sy, z + 0.185)
	body.add_child(label)

	# the sheriff's star in its round badge over the sign
	var badge := Vector3(0, base + 1.42, z + 0.13)
	for layer in [[0.53, TIMBER_DARK, -0.04], [0.45, HONEY, 0.0], [0.39, TEAL, 0.015]]:
		Details.disc(k, "color", badge + Vector3(0, 0, layer[2]), layer[0], layer[1], 22)
	k.ring("color", badge + Vector3(0, 0, -0.04), 0.5, 0.055, [TIMBER_DARK], 24)
	_star(k, badge + Vector3(0, 0, 0.05), 0.4)

	var km := MeshInstance3D.new()
	km.mesh = k.mesh()
	body.add_child(km)
	return badge.y + 0.55


## One course of blocks from a to b: along x on the front (at z = `at`), or along z on a side wall (at x = `at`).
static func _course(k: VBld.Kit, rng: RandomNumberGenerator, a: float, b: float, cy: float, hh: float, at: float,
		row: int, low: bool, side: bool) -> void:
	var x := a
	var first := true
	while x < b - 0.04:
		var bw := rng.randf_range(0.42, 0.62)
		if first and row % 2 == 1:
			bw *= 0.55
		first = false
		var x2 := minf(x + bw, b)
		if b - x2 < 0.16:
			x2 = b
		var col: Color = BASE if low else STONES[rng.randi_range(0, STONES.size() - 1)]
		var proud := rng.randf_range(0.0, 0.02)
		var mid := (x + x2) / 2.0
		var len := x2 - x - 0.025
		if side:
			k.box("plaster", Vector3(at - signf(at) * (0.06 - proud / 2.0), cy, mid), Vector3(0.12 + proud, hh, len), col)
		else:
			k.box("plaster", Vector3(mid, cy, at - 0.06 + proud / 2.0), Vector3(len, hh, 0.12 + proud), col)
		x = x2


## Cuts [a, b] out of a list of spans.
static func _cut(spans: Array, a: float, b: float) -> Array:
	var out := []
	for s in spans:
		if b <= s[0] or a >= s[1]:
			out.append(s)
			continue
		if a > s[0]:
			out.append([s[0], a])
		if b < s[1]:
			out.append([b, s[1]])
	return out


## A window behind a riveted iron grille, with a dressed stone lintel and sill. `c` is its middle on the wall's face.
static func _barred(k: VBld.Kit, c: Vector3, w: float, h: float) -> void:
	k.box("color", c + Vector3(0, 0, -0.04), Vector3(w + 0.04, h + 0.04, 0.05), IRON)
	k.box("glass", c + Vector3(0, 0, -0.008), Vector3(w - 0.08, h - 0.08, 0.02), Color("#6fa6c4"))
	var n := int(w / 0.17)
	for i in n + 1:
		var x := -w / 2.0 + 0.03 + (w - 0.06) * i / n
		k.box("color", c + Vector3(x, 0, 0.03), Vector3(0.045, h, 0.045), IRON)
	for yy in [-h / 2.0 + 0.03, -0.02, h / 2.0 - 0.03]:
		k.box("color", c + Vector3(0, yy, 0.05), Vector3(w + 0.08 if yy == -0.02 else w, 0.075, 0.04), IRON)
	for i in n + 1:
		k.blob("color", c + Vector3(-w / 2.0 + 0.03 + (w - 0.06) * i / n, -0.02, 0.075), Vector3(0.02, 0.02, 0.014), DRESSED, 6, 4)
	k.box("stone", c + Vector3(0, h / 2.0 + 0.11, 0.03), Vector3(w + 0.3, 0.2, 0.14), DRESSED)
	k.box("stone", c + Vector3(0, -h / 2.0 - 0.08, 0.05), Vector3(w + 0.28, 0.15, 0.2), DRESSED)


## A raised five-pointed star with a ball at each point and a boss in the middle.
static func _star(k: VBld.Kit, c: Vector3, r: float) -> void:
	var pts := []
	for i in 10:
		var a := PI / 2.0 + TAU * float(i) / 10.0
		pts.append(c + Vector3(cos(a), sin(a), 0) * (r if i % 2 == 0 else r * 0.46))
	var peak := c + Vector3(0, 0, 0.08)
	for i in 10:
		var p: Vector3 = pts[i]
		var q: Vector3 = pts[(i + 1) % 10]
		var n := (p - peak).cross(q - peak).normalized()
		k.poly("color", [peak, p, q], n if n.z > 0.0 else -n, BRASS if i % 2 == 0 else BRASS.darkened(0.14))
	for i in range(0, 10, 2):
		k.blob("color", pts[i], Vector3(0.055, 0.055, 0.04), BRASS.lightened(0.12), 8, 5)
	Details.disc(k, "color", c + Vector3(0, 0, 0.09), r * 0.2, Color("#d89a30"), 12)
	Details.diamond(k, c + Vector3(0, 0, 0.098), r * 0.12, Color("#a8502c"), Color("#d8703c"))
