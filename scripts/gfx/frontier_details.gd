extends RefCounted
## The cosy trimmings of Dustwell's timber street (frontier_builder.gd): framed windows with shutters and flower
## boxes, panelled doors, porch brackets and scalloped valances, hanging baskets and porch things. All of it is rounded
## kit geometry on a sealed front wall; `z` is that wall's face and everything faces +z.

const VBld = preload("res://scripts/gfx/voxel_buildings.gd")
const CREAM := Color("#fbf1dc")
const WOOD := Color("#8a5a36")
const DARK := Color("#5a3424")
const IRON := Color("#2a2a30")
const BRASS := Color("#f0c850")
const LEAF := Color("#5f9a4a")
const BLOOMS := [Color("#f26d8d"), Color("#ffd35c"), Color("#fff4e8"), Color("#f4894c"), Color("#b58ae0")]
const TERRACOTTA := Color("#c8704a")
## shutters and doors against each siding paint
const ACCENTS := {"red": "#4fa79a", "orange": "#3f8f9e", "yellow": "#4d9b8c", "pink": "#5aa7a0", "coral": "#4a93a8",
	"gold": "#5b8fb0", "rose": "#66a88a", "mint": "#e8826a", "lavender": "#f0b450"}


static func accent(name: String, rng: RandomNumberGenerator) -> Color:
	return Color(ACCENTS.get(name, ["#4fa79a", "#e8826a", "#5b8fb0"][rng.randi_range(0, 2)]))


## A half disc (a fanlight, an arch head, a scallop when `r` is negative downwards) facing +z.
static func half_disc(k: VBld.Kit, mat: String, c: Vector3, rx: float, ry: float, col: Color, seg := 8) -> void:
	for i in seg:
		var a0 := PI * float(i) / seg
		var a1 := PI * float(i + 1) / seg
		k.poly(mat, [c, c + Vector3(cos(a0) * rx, sin(a0) * ry, 0), c + Vector3(cos(a1) * rx, sin(a1) * ry, 0)], Vector3.BACK, col)


static func disc(k: VBld.Kit, mat: String, c: Vector3, r: float, col: Color, seg := 14) -> void:
	for i in seg:
		var a0 := TAU * float(i) / seg
		var a1 := TAU * float(i + 1) / seg
		k.poly(mat, [c, c + Vector3(cos(a0), sin(a0), 0) * r, c + Vector3(cos(a1), sin(a1), 0) * r], Vector3.BACK, col)


static func diamond(k: VBld.Kit, c: Vector3, r: float, rim: Color, middle: Color) -> void:
	for layer in [[r, rim, 0.0], [r * 0.58, middle, 0.006]]:
		var rr: float = layer[0]
		var p: Vector3 = c + Vector3(0, 0, float(layer[2]))
		k.poly("color", [p + Vector3(0, rr, 0), p + Vector3(-rr, 0, 0), p + Vector3(0, -rr, 0), p + Vector3(rr, 0, 0)], Vector3.BACK, layer[1])


## A beam from a to b in the x/y plane, `t` thick and `deep` front to back (braces, slanted trim).
static func beam(k: VBld.Kit, a: Vector3, b: Vector3, t: float, deep: float, col: Color) -> void:
	var side := Vector3(-(b.y - a.y), b.x - a.x, 0).normalized() * t / 2.0
	var f := Vector3(0, 0, deep / 2.0)
	var q := [a + side, b + side, b - side, a - side]
	k.poly("color", [q[0] + f, q[1] + f, q[2] + f, q[3] + f], Vector3.BACK, col)
	k.poly("color", [q[0] - f, q[1] - f, q[2] - f, q[3] - f], Vector3.FORWARD, col)
	k.poly("color", [q[0] + f, q[1] + f, q[1] - f, q[0] - f], side, col)
	k.poly("color", [q[3] + f, q[2] + f, q[2] - f, q[3] - f], -side, col)


## A little clump of flowers: leaves and a few round heads.
static func clump(k: VBld.Kit, c: Vector3, width: float, variant: int) -> void:
	var n := maxi(2, int(width / 0.17))
	for i in n:
		var x := c.x - width / 2.0 + width * (i + 0.5) / n
		k.blob("color", Vector3(x, c.y + 0.02, c.z), Vector3(0.11, 0.08, 0.09), LEAF.darkened(0.1 * (i % 2)), 7, 4)
		var head: Color = BLOOMS[(variant + i) % BLOOMS.size()]
		var at := Vector3(x + (0.03 if i % 2 else -0.03), c.y + 0.1 + 0.02 * (i % 3), c.z + 0.05)
		k.blob("color", at, Vector3(0.06, 0.055, 0.05), head, 7, 4)
		k.blob("color", at + Vector3(0, 0, 0.045), Vector3(0.022, 0.022, 0.015), BRASS if head != BLOOMS[1] else TERRACOTTA, 5, 3)


static func flower_box(k: VBld.Kit, c: Vector3, width: float, col: Color, variant: int) -> void:
	k.box("planks", c, Vector3(width, 0.17, 0.2), col)
	k.box("color", c + Vector3(0, 0.08, 0.01), Vector3(width + 0.04, 0.035, 0.22), CREAM)
	clump(k, c + Vector3(0, 0.11, 0.02), width - 0.08, variant)


## A framed window: glass, cream frame and glazing bars, a curtain valance, a sill; optional shutters, flower box and
## arched head. `c` is the middle of the opening on the wall's face.
static func window(k: VBld.Kit, c: Vector3, w: float, h: float, o: Dictionary) -> void:
	var shutter: Color = o.get("shutter", Color("#4fa79a"))
	k.box("color", c + Vector3(0, 0, 0.015), Vector3(w + 0.14, h + 0.14, 0.04), CREAM)
	k.box("glass", c + Vector3(0, 0, 0.042), Vector3(w, h, 0.02), Color("#8cc4dc"))
	# tied curtains and their valance
	var curtain: Color = o.get("curtain", Color("#f6b9a0"))
	k.box("color", c + Vector3(0, h / 2.0 - 0.07, 0.058), Vector3(w, 0.12, 0.012), curtain)
	for i in 4:
		half_disc(k, "color", c + Vector3(-w / 2.0 + w * (i + 0.5) / 4.0, h / 2.0 - 0.12, 0.066), w / 8.0, -0.06, curtain, 5)
	for sx in [-1.0, 1.0]:
		var x: float = c.x + sx * w / 2.0
		k.poly("color", [Vector3(x, c.y + h / 2.0 - 0.1, c.z + 0.058), Vector3(x - sx * w * 0.24, c.y + h / 2.0 - 0.1, c.z + 0.058),
			Vector3(x - sx * w * 0.06, c.y - h * 0.05, c.z + 0.058), Vector3(x, c.y - h * 0.05, c.z + 0.058)], Vector3.BACK, curtain)
	# glazing bars
	k.box("color", c + Vector3(0, 0, 0.07), Vector3(0.04, h, 0.025), CREAM)
	k.box("color", c + Vector3(0, -0.02, 0.07), Vector3(w, 0.04, 0.025), CREAM)
	# the lintel and the sill
	k.box("planks", c + Vector3(0, h / 2.0 + 0.1, 0.07), Vector3(w + 0.26, 0.1, 0.14), WOOD)
	if o.get("arch", false):
		half_disc(k, "color", c + Vector3(0, h / 2.0 + 0.15, 0.05), w * 0.4, 0.14, CREAM)
		half_disc(k, "color", c + Vector3(0, h / 2.0 + 0.15, 0.056), w * 0.4 - 0.05, 0.09, shutter)
	k.box("color", c + Vector3(0, -h / 2.0 - 0.08, 0.08), Vector3(w + 0.22, 0.07, 0.16), CREAM)
	if o.get("shutters", false):
		var sw := 0.19
		for sx in [-1.0, 1.0]:
			var x: float = c.x + sx * (w / 2.0 + 0.08 + sw / 2.0)
			k.box("planks", Vector3(x, c.y, c.z + 0.04), Vector3(sw, h + 0.08, 0.06), shutter)
			for yy in [-0.3, 0.3]:
				k.box("color", Vector3(x, c.y + h * yy, c.z + 0.08), Vector3(sw - 0.02, 0.05, 0.02), shutter.darkened(0.28))
			diamond(k, Vector3(x, c.y, c.z + 0.075), 0.055, CREAM, shutter.darkened(0.3))
	if o.has("box"):
		flower_box(k, c + Vector3(0, -h / 2.0 - 0.2, 0.12), w + 0.12, shutter.darkened(0.12), int(o["box"]))


## A wide shop window: a row of panes under a fanlight band, a panelled stall board and a planter along its foot.
static func shop_window(k: VBld.Kit, c: Vector3, w: float, h: float, col: Color, variant: int) -> void:
	k.box("color", c + Vector3(0, 0, 0.015), Vector3(w + 0.14, h + 0.14, 0.04), CREAM)
	k.box("glass", c + Vector3(0, 0, 0.042), Vector3(w, h, 0.02), Color("#8cc4dc"))
	var panes := maxi(2, int(round(w / 0.42)))
	for i in range(1, panes):
		k.box("color", c + Vector3(-w / 2.0 + w * float(i) / panes, 0, 0.066), Vector3(0.035, h, 0.025), CREAM)
	k.box("color", c + Vector3(0, h * 0.24, 0.066), Vector3(w, 0.045, 0.025), CREAM)
	for i in panes:
		half_disc(k, "color", c + Vector3(-w / 2.0 + w * (i + 0.5) / panes, h * 0.27, 0.058), w / panes * 0.42, h * 0.17, Color("#ffe3a0"), 6)
	k.box("planks", c + Vector3(0, h / 2.0 + 0.1, 0.07), Vector3(w + 0.24, 0.1, 0.14), WOOD)
	# the stall board under the glass
	k.box("planks", c + Vector3(0, -h / 2.0 - 0.25, 0.05), Vector3(w + 0.14, 0.36, 0.08), col)
	for i in panes:
		diamond(k, c + Vector3(-w / 2.0 + w * (i + 0.5) / panes, -h / 2.0 - 0.27, 0.095), 0.085, CREAM, col.darkened(0.3))
	k.box("color", c + Vector3(0, -h / 2.0 - 0.06, 0.09), Vector3(w + 0.22, 0.06, 0.17), CREAM)
	clump(k, c + Vector3(0, -h / 2.0 - 0.02, 0.12), w * 0.8, variant)


## A panelled plank door in a cream frame, with an arched window pane, a brass knob and a doormat. `c` is the middle of
## its foot on the wall's face.
static func door(k: VBld.Kit, c: Vector3, w: float, h: float, col: Color) -> void:
	for sx in [-1.0, 1.0]:
		k.box("planks", c + Vector3(sx * (w / 2.0 + 0.05), h / 2.0, 0.05), Vector3(0.11, h, 0.1), CREAM)
	k.box("planks", c + Vector3(0, h + 0.07, 0.06), Vector3(w + 0.34, 0.14, 0.14), WOOD)
	k.box("planks", c + Vector3(0, h / 2.0, 0.02), Vector3(w, h, 0.06), col)
	for x in [-0.22, 0.0, 0.22]:
		k.box("color", c + Vector3(x * w, h * 0.36, 0.052), Vector3(0.018, h * 0.66, 0.008), col.darkened(0.22))
	for yy in [0.12, 0.56]:
		k.box("color", c + Vector3(0, h * yy, 0.06), Vector3(w - 0.14, 0.07, 0.02), col.lightened(0.18))
	var win := c + Vector3(0, h * 0.73, 0.058)
	k.box("color", win, Vector3(w * 0.52, h * 0.19, 0.012), CREAM)
	half_disc(k, "color", win + Vector3(0, h * 0.095, 0.006), w * 0.26, w * 0.2, CREAM)
	k.box("glass", win + Vector3(0, 0, 0.012), Vector3(w * 0.42, h * 0.15, 0.008), Color("#8cc4dc"))
	half_disc(k, "glass", win + Vector3(0, h * 0.082, 0.014), w * 0.21, w * 0.15, Color("#8cc4dc"))
	k.box("color", win + Vector3(0, 0.02, 0.02), Vector3(0.03, h * 0.2, 0.008), CREAM)
	k.blob("color", c + Vector3(w * 0.32, h * 0.47, 0.085), Vector3(0.045, 0.045, 0.04), BRASS, 8, 5)
	# doormat
	k.box("color", c + Vector3(0, 0.012, 0.24), Vector3(w * 0.8, 0.024, 0.28), Color("#a85a4a"))
	k.box("color", c + Vector3(0, 0.02, 0.24), Vector3(w * 0.64, 0.016, 0.18), Color("#d9a066"))


static func horseshoe(k: VBld.Kit, c: Vector3) -> void:
	for i in 13:
		var a := deg_to_rad(-50.0 + 280.0 * i / 12.0)
		k.blob("color", c + Vector3(cos(a), -sin(a), 0) * 0.08, Vector3(0.03, 0.03, 0.022), Color("#c9c3bc"), 6, 4)


## A scalloped hem along the porch roof's front edge.
static func valance(k: VBld.Kit, x0: float, x1: float, y: float, z: float, a: Color, b: Color) -> void:
	var n := maxi(1, int(round((x1 - x0) / 0.3)))
	var step := (x1 - x0) / n
	for i in n:
		var c := Vector3(x0 + step * (i + 0.5), y, z)
		half_disc(k, "color", c, step / 2.0, -0.13, a if i % 2 == 0 else b, 6)


## Corner braces where the posts meet the beam.
static func braces(k: VBld.Kit, posts: Array, y: float, z: float) -> void:
	for i in posts.size():
		for sx in [-1.0, 1.0]:
			if (sx < 0 and i == 0) or (sx > 0 and i == posts.size() - 1):
				continue
			var x: float = posts[i]
			beam(k, Vector3(x + sx * 0.04, y - 0.38, z), Vector3(x + sx * 0.38, y - 0.02, z), 0.07, 0.07, WOOD)


static func hanging_basket(k: VBld.Kit, top: Vector3, variant: int) -> void:
	for sx in [-1.0, 1.0]:
		beam(k, top, top + Vector3(sx * 0.11, -0.26, 0), 0.022, 0.022, IRON)
	k.blob("color", top + Vector3(0, -0.29, 0), Vector3(0.13, 0.085, 0.13), TERRACOTTA, 8, 5)
	clump(k, top + Vector3(0, -0.26, 0.02), 0.3, variant)


static func potted(k: VBld.Kit, foot: Vector3, variant: int) -> void:
	k.box("color", foot + Vector3(0, 0.12, 0), Vector3(0.24, 0.24, 0.24), TERRACOTTA)
	k.box("color", foot + Vector3(0, 0.25, 0), Vector3(0.29, 0.06, 0.29), TERRACOTTA.lightened(0.15))
	if variant % 2 == 0:
		# a round little cactus with a bloom
		var green := Color("#62a35a")
		k.blob("color", foot + Vector3(0, 0.46, 0), Vector3(0.11, 0.2, 0.11), green, 8, 6)
		for sx in [-1.0, 1.0]:
			k.blob("color", foot + Vector3(sx * 0.12, 0.48 + 0.04 * sx, 0), Vector3(0.055, 0.08, 0.055), green.darkened(0.08), 6, 4)
		k.blob("color", foot + Vector3(0, 0.68, 0), Vector3(0.055, 0.04, 0.055), BLOOMS[variant % BLOOMS.size()], 7, 4)
	else:
		clump(k, foot + Vector3(0, 0.31, 0), 0.3, variant)


static func bench(k: VBld.Kit, foot: Vector3, w: float, col: Color) -> void:
	k.box("planks", foot + Vector3(0, 0.3, 0.06), Vector3(w, 0.07, 0.3), col)
	k.box("planks", foot + Vector3(0, 0.55, -0.07), Vector3(w, 0.14, 0.05), col)
	for sx in [-1.0, 1.0]:
		k.box("planks", foot + Vector3(sx * (w / 2.0 - 0.06), 0.14, 0.06), Vector3(0.07, 0.28, 0.24), col.darkened(0.2))
		k.box("planks", foot + Vector3(sx * (w / 2.0 - 0.06), 0.42, -0.08), Vector3(0.06, 0.26, 0.04), col.darkened(0.2))
	k.blob("color", foot + Vector3(-w * 0.24, 0.39, 0.07), Vector3(0.14, 0.07, 0.11), Color("#e8826a"), 8, 4)


static func barrel(k: VBld.Kit, foot: Vector3) -> void:
	k.blob("color", foot + Vector3(0, 0.29, 0), Vector3(0.21, 0.36, 0.21), Color("#a8683c"), 10, 6)
	k.box("planks", foot + Vector3(0, 0.6, 0), Vector3(0.27, 0.04, 0.27), WOOD)
	for yy in [0.15, 0.43]:
		k.blob("color", foot + Vector3(0, yy, 0), Vector3(0.213, 0.025, 0.213), Color("#7a8088"), 10, 4)


## A stove pipe with its little hat, standing on the roof.
static func chimney(k: VBld.Kit, foot: Vector3, h: float) -> void:
	var grey := Color("#6d7078")
	k.box("color", foot + Vector3(0, h / 2.0, 0), Vector3(0.18, h, 0.18), grey)
	k.box("color", foot + Vector3(0, h, 0), Vector3(0.24, 0.06, 0.24), grey.darkened(0.2))
	k.box("color", foot + Vector3(0, h + 0.09, 0), Vector3(0.1, 0.12, 0.1), grey.darkened(0.3))
	k.blob("color", foot + Vector3(0, h + 0.18, 0), Vector3(0.2, 0.075, 0.2), grey, 10, 4)
