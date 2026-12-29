extends RefCounted
## Harbour clutter and the shapes it is made of (barrels, nets, rope, anchors, floats), drawn into a building's
## `VBld.Kit`. Shared by the dock shacks (harbor_shacks.gd) and the painted cottage (fisher_cottage.gd).

const CREAM := Color("#fff2da")
const WOOD := Color("#a8754a")
const DARK := Color("#5a3f30")
const IRON := Color("#3a4048")
const ROPE := Color("#d9bd85")
const RED := Color("#d8503c")
const LEAF := Color("#5fa84a")
const BRASS := Color("#f0c850")
const LAMPLIT := Color("#e8bd72")
const FLOATS := [Color("#d8503c"), Color("#f4efe2"), Color("#4fb0a8"), Color("#f0b83c")]


static func porthole(k, c: Vector3, n: Vector3, r: float) -> void:
	var u := Vector3.UP.cross(n).normalized()
	for i in 20:
		var a := TAU * i / 20.0
		var b := TAU * (i + 1) / 20.0
		k.poly("glow", [c + n * 0.02, c + n * 0.02 + (u * cos(a) + Vector3.UP * sin(a)) * r,
			c + n * 0.02 + (u * cos(b) + Vector3.UP * sin(b)) * r], n, LAMPLIT.darkened(0.12))
	torus(k, c + n * 0.04, u, Vector3.UP, r + 0.02, 0.055, [CREAM])
	beam(k, c + n * 0.05 - u * r, c + n * 0.05 + u * r, 0.018, CREAM)
	beam(k, c + n * 0.05 - Vector3.UP * r, c + n * 0.05 + Vector3.UP * r, 0.018, CREAM)


static func smoke(at: Vector3) -> CPUParticles3D:
	var puff := SphereMesh.new()
	puff.radius = 0.12
	puff.height = 0.24
	puff.radial_segments = 8
	puff.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	puff.material = mat
	var p := CPUParticles3D.new()
	p.name = "ChimneySmoke"
	p.mesh = puff
	p.position = at
	p.amount = 6
	p.lifetime = 3.6
	p.preprocess = 3.6
	p.direction = Vector3(0.35, 1.0, 0.0)
	p.spread = 9.0
	p.gravity = Vector3(0.06, 0.02, 0.0)
	p.initial_velocity_min = 0.26
	p.initial_velocity_max = 0.34
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.45))
	grow.add_point(Vector2(1.0, 1.5))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.98, 0.95, 0.75))
	fade.set_color(1, Color(1.0, 0.98, 0.95, 0.0))
	p.color_ramp = fade
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


# ---------------------------------------------------------------- decorations

static func fish(k, c: Vector3, length: float, col: Color) -> void:
	k.blob("color", c, Vector3(length * 0.34, length * 0.2, 0.045), col)
	for n in [Vector3.BACK, Vector3.FORWARD]:
		k.poly("color", [c + Vector3(-length * 0.28, 0, 0), c + Vector3(-length * 0.55, length * 0.2, 0), c + Vector3(-length * 0.55, -length * 0.2, 0)], n, col.darkened(0.08))
	k.blob("color", c + Vector3(length * 0.19, length * 0.04, 0.042), Vector3.ONE * length * 0.038, DARK)


static func board(k, c: Vector3, accent: Color) -> void:
	k.box("color", c, Vector3(0.86, 0.26, 0.05), CREAM)
	k.box("color", c + Vector3(0, 0, 0.026), Vector3(0.76, 0.2, 0.012), accent)


static func sign_fish(k, c: Vector3, accent: Color) -> void:
	board(k, c, accent)
	fish(k, c + Vector3(0.03, 0, 0.05), 0.36, Color("#ffd27a"))


static func sign_anchor(k, c: Vector3, accent: Color) -> void:
	board(k, c, accent)
	anchor(k, c + Vector3(0, -0.085, 0.05), 0.2, Color("#ffd27a"))


static func anchor(k, foot: Vector3, h: float, col: Color) -> void:
	var t := h * 0.055
	beam(k, foot + Vector3(0, h * 0.04, 0), foot + Vector3(0, h * 0.82, 0), t, col)
	beam(k, foot + Vector3(-h * 0.22, h * 0.66, 0), foot + Vector3(h * 0.22, h * 0.66, 0), t, col)
	torus(k, foot + Vector3(0, h * 0.92, 0), Vector3.RIGHT, Vector3.UP, h * 0.1, t * 0.8, [col])
	var c := foot + Vector3(0, h * 0.36, 0)
	for i in 8:
		var a := PI + PI * i / 8.0
		var b := PI + PI * (i + 1) / 8.0
		beam(k, c + Vector3(cos(a), sin(a), 0) * h * 0.34, c + Vector3(cos(b), sin(b), 0) * h * 0.34, t, col)
	for side in [-1.0, 1.0]:
		var tip := c + Vector3(side * h * 0.34, 0, 0)
		for n in [Vector3.BACK, Vector3.FORWARD]:
			k.poly("color", [tip + Vector3(0, h * 0.14, t), tip + Vector3(-h * 0.1, -h * 0.02, t), tip + Vector3(h * 0.1, -h * 0.02, t)], n, col)


## Little flags strung under the eaves, either side of the door's gable.
static func bunting(k, door_lx: float, hw: float, front: float) -> void:
	for side in [-1.0, 1.0]:
		var a := Vector3(door_lx + side * 0.9, 2.14, front + 0.3)
		var b := Vector3(side * (hw + 0.1), 2.14, front + 0.3)
		var last := a
		for i in 8:
			var t := (i + 1) / 8.0
			var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * 0.13, 0)
			beam(k, last, p, 0.011, ROPE)
			if i < 7:
				for n in [Vector3.BACK, Vector3.FORWARD]:
					k.poly("color", [p + Vector3(-0.065, -0.01, 0), p + Vector3(0.065, -0.01, 0), p + Vector3(0, -0.17, 0)], n, FLOATS[i % FLOATS.size()])
			last = p


## Glass floats in rope slings, strung under the eaves.
static func floats(k, door_lx: float, hw: float, front: float) -> void:
	for side in [-1.0, 1.0]:
		var a := Vector3(door_lx + side * 0.9, 2.14, front + 0.3)
		var b := Vector3(side * (hw + 0.1), 2.14, front + 0.3)
		var last := a
		for i in 4:
			var t := (i + 1) / 4.0
			var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * 0.12, 0)
			beam(k, last, p, 0.012, ROPE)
			if i < 3:
				var c := p - Vector3(0, 0.12, 0)
				k.blob("color", c, Vector3.ONE * 0.095, [Color("#4fb0a8"), Color("#e8a83c"), Color("#5a9a5a")][i])
				k.blob("color", c + Vector3(-0.03, 0.035, 0.08), Vector3.ONE * 0.022, CREAM)
				torus(k, c, Vector3.RIGHT, Vector3.BACK, 0.096, 0.012, [ROPE])
			last = p


static func lantern(k, c: Vector3) -> void:
	beam(k, c + Vector3(0, 0.17, 0.0), c + Vector3(0, 0.17, 0.17), 0.018, IRON)
	var p := c + Vector3(0, 0, 0.17)
	k.blob("glow", p, Vector3(0.085, 0.11, 0.085), Color("#ffd98a"))
	lathe(k, p + Vector3(0, 0.09, 0), [Vector2(0.12, 0.0), Vector2(0.03, 0.09)], IRON)
	lathe(k, p + Vector3(0, -0.14, 0), [Vector2(0.06, 0.0), Vector2(0.08, 0.05)], IRON)


static func barrel(k, at: Vector3, r: float, h: float) -> void:
	lathe(k, at, [Vector2(r * 0.82, 0.0), Vector2(r, h * 0.3), Vector2(r, h * 0.7), Vector2(r * 0.82, h)], WOOD)
	for y in [h * 0.2, h * 0.8]:
		torus(k, at + Vector3(0, y, 0), Vector3.RIGHT, Vector3.BACK, r * 0.95, 0.018, [IRON])


## A ginger cat curled up asleep.
static func cat(k, at: Vector3) -> void:
	var fur := Color("#e8964a")
	k.blob("color", at + Vector3(0, 0.1, -0.02), Vector3(0.19, 0.11, 0.15), fur)
	var head := at + Vector3(0.11, 0.13, 0.09)
	k.blob("color", head, Vector3(0.095, 0.085, 0.085), fur.lightened(0.08))
	for side in [-1.0, 1.0]:
		var ear: Vector3 = head + Vector3(side * 0.055, 0.06, 0.01)
		k.poly("color", [ear + Vector3(-0.035, 0, 0), ear + Vector3(0.035, 0, 0), ear + Vector3(side * 0.01, 0.075, 0)], Vector3.BACK, fur)
		beam(k, head + Vector3(side * 0.02, 0.012, 0.084), head + Vector3(side * 0.06, 0.012, 0.076), 0.006, DARK)
	k.blob("color", head + Vector3(0, -0.022, 0.082), Vector3(0.028, 0.018, 0.012), CREAM)
	for i in 6:
		var a := PI * 0.95 - i * 0.28
		k.blob("color", at + Vector3(cos(a) * 0.17, 0.045, 0.02 + sin(a) * 0.14), Vector3.ONE * 0.042, fur.darkened(0.18 if i % 2 == 0 else 0.0))


static func crate(k, at: Vector3, s: float) -> void:
	k.box("planks", at + Vector3(0, s / 2.0, 0), Vector3(s, s, s * 0.9), WOOD.lightened(0.12))
	for y in [s * 0.1, s * 0.9]:
		k.box("color", at + Vector3(0, y, s * 0.46), Vector3(s + 0.02, s * 0.13, 0.025), DARK)
	for x in [-s * 0.42, s * 0.42]:
		k.box("color", at + Vector3(x, s / 2.0, s * 0.46), Vector3(s * 0.12, s, 0.025), DARK)


static func float_crate(k, at: Vector3) -> void:
	crate(k, at, 0.4)
	for f in 5:
		k.blob("color", at + Vector3(-0.13 + f * 0.065, 0.45 + 0.04 * (f % 2), 0.02 - 0.05 * (f % 3)), Vector3.ONE * 0.085, FLOATS[f % FLOATS.size()])


static func bucket(k, at: Vector3, paint: Color) -> void:
	lathe(k, at, [Vector2(0.11, 0.0), Vector2(0.15, 0.27)], paint)
	torus(k, at + Vector3(0, 0.27, 0), Vector3.RIGHT, Vector3.BACK, 0.15, 0.016, [CREAM])
	fish(k, at + Vector3(0.0, 0.33, 0.03), 0.22, Color("#8fc4d8"))


static func rods(k, hw: float, front: float) -> void:
	for i in 2:
		var foot := Vector3(hw - 0.42 + i * 0.24, 0.02, front + 0.4)
		var tip := Vector3(hw - 0.12 + i * 0.2, 2.02 - i * 0.18, front + 0.08)
		beam(k, foot, tip, 0.018, Color("#8a5a34"))
		beam(k, foot, foot.lerp(tip, 0.16), 0.034, Color("#c8925a"))
		k.blob("color", foot.lerp(tip, 0.24), Vector3.ONE * 0.05, IRON)
		beam(k, tip, tip + Vector3(0, -0.55, 0.06), 0.005, CREAM)
		k.blob("color", tip + Vector3(0, -0.57, 0.06), Vector3(0.045, 0.06, 0.045), RED)


static func oars(k, hw: float, front: float) -> void:
	var x := hw - 0.62
	for side in [-1.0, 1.0]:
		var foot := Vector3(x - side * 0.24, 0.03, front + 0.4)
		var head := Vector3(x + side * 0.24, 1.86, front + 0.09)
		beam(k, foot, head, 0.025, Color("#c8925a"))
		var dir := (head - foot).normalized()
		var blade := foot + dir * 0.2
		beam(k, foot, blade + dir * 0.12, 0.05, Color("#c8925a"))
		k.blob("color", blade + Vector3(0, 0, 0.01), Vector3(0.085, 0.22, 0.04), RED if side < 0.0 else CREAM)
		k.blob("color", head, Vector3.ONE * 0.042, DARK)


static func coil(k, at: Vector3, r: float) -> void:
	for i in 3:
		torus(k, at + Vector3(0, i * 0.045, 0), Vector3.RIGHT, Vector3.BACK, r - i * 0.02, 0.028, [ROPE, ROPE.darkened(0.12)])


## A fishing net with cork floats, pinned up on a side wall.
static func net(k, wall_x: float, mid: float) -> void:
	var x := wall_x + signf(wall_x) * 0.05
	var from := mid - 1.02
	var at := func(u: float, v: float) -> Vector3:
		return Vector3(x, 1.95 - v * 1.3 - sin(u * PI) * 0.16 * (1.0 - v), from + u * 0.82)
	for i in 6:
		for j in 6:
			beam(k, at.call(i / 6.0, j / 6.0), at.call((i + 1) / 6.0, (j + 1) / 6.0), 0.008, ROPE)
			beam(k, at.call((i + 1) / 6.0, j / 6.0), at.call(i / 6.0, (j + 1) / 6.0), 0.008, ROPE)
	for i in 7:
		k.blob("color", at.call(i / 6.0, 0.0), Vector3.ONE * 0.06, FLOATS[i % FLOATS.size()])


# ---------------------------------------------------------------- shapes

## A square-section length from `a` to `b`, `t` either side of its line.
static func beam(k, a: Vector3, b: Vector3, t: float, col: Color) -> void:
	var d := (b - a).normalized()
	var s := d.cross(Vector3.BACK if absf(d.z) < 0.9 else Vector3.UP).normalized() * t
	var u := s.cross(d).normalized() * t
	for f in [[s, u], [u, -s], [-s, -u], [-u, s]]:
		var n: Vector3 = f[0]
		var across: Vector3 = f[1]
		k.poly("color", [a + n - across, b + n - across, b + n + across, a + n + across], n.normalized(), col)
	k.poly("color", [a - s - u, a + s - u, a + s + u, a - s + u], -d, col)
	k.poly("color", [b - s - u, b + s - u, b + s + u, b - s + u], d, col)


## A smooth ring of radius `r` in the plane of `u` and `v`, its eighths coloured in turn.
static func torus(k, c: Vector3, u: Vector3, v: Vector3, r: float, tube: float, colours: Array, sides := 20) -> void:
	var up := u.cross(v).normalized()
	var at := func(i: int, j: int) -> Array:
		var a := TAU * i / sides
		var b := TAU * j / 6.0
		var out := u * cos(a) + v * sin(a)
		var n := out * cos(b) + up * sin(b)
		return [c + out * r + n * tube, n]
	for i in sides:
		var col: Color = colours[(i * 8 / sides) % colours.size()]
		for j in 6:
			var q := [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
			for t in [[0, 1, 2], [0, 2, 3]]:
				k._tri("color", [q[t[0]][0], q[t[1]][0], q[t[2]][0]], [q[t[0]][1], q[t[1]][1], q[t[2]][1]], col)


## A round solid from a profile of (radius, height) rings, capped at the top.
static func lathe(k, at: Vector3, profile: Array, col: Color, sides := 12) -> void:
	var point := func(i: int, p: Vector2) -> Vector3:
		return at + Vector3(cos(TAU * i / sides) * p.x, p.y, sin(TAU * i / sides) * p.x)
	for j in profile.size() - 1:
		var lo: Vector2 = profile[j]
		var hi: Vector2 = profile[j + 1]
		var lean := (lo.x - hi.x) / maxf(hi.y - lo.y, 0.001)
		for i in sides:
			var na := Vector3(cos(TAU * i / sides), lean, sin(TAU * i / sides)).normalized()
			var nb := Vector3(cos(TAU * (i + 1) / sides), lean, sin(TAU * (i + 1) / sides)).normalized()
			# staves: every other side a shade deeper
			var shade := col if i % 2 == 0 else col.darkened(0.08)
			k._tri("color", [point.call(i, lo), point.call(i + 1, lo), point.call(i + 1, hi)], [na, nb, nb], shade)
			k._tri("color", [point.call(i, lo), point.call(i + 1, hi), point.call(i, hi)], [na, nb, na], shade)
	var top: Vector2 = profile.back()
	for i in sides:
		k._tri("color", [at + Vector3(0, top.y, 0), point.call(i, top), point.call(i + 1, top)], [Vector3.UP, Vector3.UP, Vector3.UP], col.darkened(0.15))
