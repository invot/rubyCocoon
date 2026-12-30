extends RefCounted
## Smooth shapes for the harbour's boats (harbor_boats.gd), written into a VBld.Kit's surfaces with their own normals
## and world-unit UVs: lofted hulls, tubes, lathed solids, rounded boxes and slabs, pillow roofs, flat rounded panels
## and billowing sails.

const VBld = preload("res://scripts/gfx/voxel_buildings.gd")


## One triangle with its own normals and UVs, wound to face along them; a little darker the more it looks down.
static func tri(k: VBld.Kit, mat: String, p: Array, n: Array, uv: Array, col: Color) -> void:
	var arr: Array = k._arrays(mat)
	var face: Vector3 = n[0] + n[1] + n[2]
	var order := [0, 1, 2]
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(face) > 0.0:
		order = [0, 2, 1]
	for i in order:
		var nn: Vector3 = (n[i] as Vector3).normalized()
		var sh := 1.0 if mat == "glow" else lerpf(0.84, 1.0, clampf(nn.y * 0.5 + 0.55 + nn.z * 0.12, 0.0, 1.0))
		arr[0].append(p[i])
		arr[1].append(nn)
		arr[2].append(Color(col.r * sh, col.g * sh, col.b * sh, col.a))
		arr[3].append(uv[i])


static func quad(k: VBld.Kit, mat: String, p: Array, n: Array, uv: Array, col: Color) -> void:
	for t in [[0, 1, 2], [0, 2, 3]]:
		var a: Vector3 = p[t[0]]
		var b: Vector3 = p[t[1]]
		var c: Vector3 = p[t[2]]
		if (b - a).cross(c - a).length_squared() < 1e-12:
			continue
		tri(k, mat, [a, b, c], [n[t[0]], n[t[1]], n[t[2]]], [uv[t[0]], uv[t[1]], uv[t[2]]], col)


## A smooth sheet through `rows` (arrays of as many points), its normals averaged and turned to agree with `out`
## (point -> a rough outward direction).
static func grid(k: VBld.Kit, mat: String, rows: Array, col, out: Callable) -> void:
	var ni := rows.size()
	var nj: int = rows[0].size()
	var normals := []
	var agree := 0.0
	for i in ni:
		var row := []
		for j in nj:
			var a: Vector3 = rows[mini(i + 1, ni - 1)][j] - rows[maxi(i - 1, 0)][j]
			var b: Vector3 = rows[i][mini(j + 1, nj - 1)] - rows[i][maxi(j - 1, 0)]
			var n := a.cross(b)
			var hint: Vector3 = out.call(rows[i][j])
			if n.length_squared() < 1e-10:
				n = Vector3.ZERO
			agree += n.normalized().dot(hint.normalized())
			row.append(n.normalized())
		normals.append(row)
	var flip := -1.0 if agree < 0.0 else 1.0
	for i in ni:
		for j in nj:
			if normals[i][j] == Vector3.ZERO:
				normals[i][j] = (out.call(rows[i][j]) as Vector3).normalized()
			else:
				normals[i][j] *= flip
	var u := []
	for i in ni:
		var row := []
		for j in nj:
			var du: float = 0.0 if i == 0 else u[i - 1][j].x + (rows[i][j] as Vector3).distance_to(rows[i - 1][j])
			var dv: float = 0.0 if j == 0 else row[j - 1].y + (rows[i][j] as Vector3).distance_to(rows[i][j - 1])
			row.append(Vector2(du, dv))
		u.append(row)
	for i in ni - 1:
		for j in nj - 1:
			var c: Color = col.call(i, j) if col is Callable else col
			quad(k, mat, [rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1]],
				[normals[i][j], normals[i + 1][j], normals[i + 1][j + 1], normals[i][j + 1]],
				[u[i][j], u[i + 1][j], u[i + 1][j + 1], u[i][j + 1]], c)


## A round bar through the points of `path` (closed into a loop or capped at its ends). `radius` is one number or
## [start, ..., end] spread along it; `col` one colour, or several taken in turn every `block` segments.
static func tube(k: VBld.Kit, mat: String, path: Array, radius, col, sides := 8, closed := false, block := 1) -> void:
	var n := path.size()
	var rings := []
	var norms := []
	var side := Vector3.ZERO
	for i in n:
		var prev: Vector3 = path[(i - 1 + n) % n] if closed else path[maxi(i - 1, 0)]
		var next: Vector3 = path[(i + 1) % n] if closed else path[mini(i + 1, n - 1)]
		var dir := (next - prev).normalized()
		if side == Vector3.ZERO:
			side = dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
		side = (side - dir * side.dot(dir)).normalized()
		var other := dir.cross(side).normalized()
		var r: float
		if radius is Array:
			var f := float(i) / float(maxi(1, n - 1)) * float(radius.size() - 1)
			r = lerpf(radius[int(f)], radius[mini(int(f) + 1, radius.size() - 1)], f - floorf(f))
		else:
			r = radius
		var ring := []
		var nr := []
		for j in sides:
			var a := TAU * float(j) / float(sides)
			var d := side * cos(a) + other * sin(a)
			ring.append(path[i] + d * r)
			nr.append(d)
		rings.append(ring)
		norms.append(nr)
	var segs := n if closed else n - 1
	var u := 0.0
	for i in segs:
		var i1 := (i + 1) % n
		var len_: float = (path[i1] as Vector3).distance_to(path[i])
		var c: Color = col[(i / block) % col.size()] if col is Array else col
		for j in sides:
			var j1 := (j + 1) % sides
			var v0 := float(j) / float(sides) * 0.3
			var v1 := float(j + 1) / float(sides) * 0.3
			quad(k, mat, [rings[i][j], rings[i1][j], rings[i1][j1], rings[i][j1]], [norms[i][j], norms[i1][j], norms[i1][j1], norms[i][j1]],
				[Vector2(u, v0), Vector2(u + len_, v0), Vector2(u + len_, v1), Vector2(u, v1)], c)
		u += len_
	if closed:
		return
	for end in [0, n - 1]:
		var dir: Vector3 = (path[0] - path[1]).normalized() if end == 0 else (path[n - 1] - path[n - 2]).normalized()
		var c: Color = col[0] if col is Array else col
		for j in sides:
			tri(k, mat, [path[end], rings[end][j], rings[end][(j + 1) % sides]], [dir, dir, dir], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0, 0.1)], c)


## A ring of tube (radius r, `thick`) about `c`, lying in the plane facing `axis`.
static func circle(k: VBld.Kit, mat: String, c: Vector3, axis: Vector3, r: float, thick: float, col, seg := 16, block := 1) -> void:
	var a := axis.normalized()
	var u := a.cross(Vector3.UP if absf(a.y) < 0.95 else Vector3.RIGHT).normalized()
	var v := a.cross(u)
	var path := []
	for i in seg:
		var t := TAU * float(i) / float(seg)
		path.append(c + (u * cos(t) + v * sin(t)) * r)
	tube(k, mat, path, thick, col, 6, true, (seg / 8) if block > 1 else 1)


## A solid turned about the upright at `at`: `profile` is (radius, height) points from the foot up.
static func lathe(k: VBld.Kit, mat: String, at: Vector3, profile: Array, col: Color, sides := 14) -> void:
	var flat := []
	for i in profile.size() - 1:
		var d: Vector2 = profile[i + 1] - profile[i]
		flat.append(Vector2(d.y, -d.x).normalized())
	var v := 0.0
	for i in profile.size() - 1:
		var p0: Vector2 = profile[i]
		var p1: Vector2 = profile[i + 1]
		var n0: Vector2 = flat[i]
		var n1: Vector2 = flat[i]
		# rounded over gentle turns, creased at sharp ones
		if i > 0 and n0.dot(flat[i - 1]) > 0.55:
			n0 = (n0 + flat[i - 1]).normalized()
		if i < flat.size() - 1 and n1.dot(flat[i + 1]) > 0.55:
			n1 = (n1 + flat[i + 1]).normalized()
		var len_ := p0.distance_to(p1)
		for j in sides:
			var a := TAU * float(j) / float(sides)
			var b := TAU * float(j + 1) / float(sides)
			var da := Vector3(cos(a), 0, sin(a))
			var db := Vector3(cos(b), 0, sin(b))
			var ua := a * maxf(p0.x, p1.x)
			var ub := b * maxf(p0.x, p1.x)
			quad(k, mat, [at + da * p0.x + Vector3(0, p0.y, 0), at + da * p1.x + Vector3(0, p1.y, 0),
					at + db * p1.x + Vector3(0, p1.y, 0), at + db * p0.x + Vector3(0, p0.y, 0)],
				[da * n0.x + Vector3(0, n0.y, 0), da * n1.x + Vector3(0, n1.y, 0), db * n1.x + Vector3(0, n1.y, 0), db * n0.x + Vector3(0, n0.y, 0)],
				[Vector2(ua, -v), Vector2(ua, -v - len_), Vector2(ub, -v - len_), Vector2(ub, -v)], col)
		v += len_


## A box of `size` about `c` with every edge rounded to `radius`, turned by `basis`.
static func rbox(k: VBld.Kit, mat: String, c: Vector3, size: Vector3, radius: float, col: Color, basis := Basis.IDENTITY) -> void:
	var h := size / 2.0
	var r := minf(radius, minf(h.x, minf(h.y, h.z)))
	var samples := func(half: float) -> Array:
		return [-half, -half + r * 0.4, -half + r, half - r, half - r * 0.4, half]
	for axis in 3:
		var a1 := (axis + 1) % 3
		var a2 := (axis + 2) % 3
		var s1: Array = samples.call(h[a1])
		var s2: Array = samples.call(h[a2])
		for side in [-1.0, 1.0]:
			var at := func(i: int, j: int) -> Array:
				var p := Vector3.ZERO
				p[axis] = side * h[axis]
				p[a1] = s1[i]
				p[a2] = s2[j]
				var q := p.clamp(-(h - Vector3.ONE * r), h - Vector3.ONE * r)
				var n := (p - q).normalized()
				return [c + basis * (q + n * r), basis * n, Vector2(s1[i], s2[j]) if axis == 1 else Vector2(p[a1], p[a2])]
			for i in s1.size() - 1:
				for j in s2.size() - 1:
					var v := [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
					var uvs := v.map(func(e): return Vector2(e[0].x + e[0].z * float(axis != 2), e[0].z if axis == 1 else -e[0].y))
					quad(k, mat, v.map(func(e): return e[0]), v.map(func(e): return e[1]), uvs, col)


## The outline of a rounded rectangle (x/z) `size` with `corner` radius: [point, outward] pairs.
static func _round_rect(size: Vector2, corner: float, steps := 5) -> Array:
	var h := size / 2.0
	var r := minf(corner, minf(h.x, h.y))
	var out := []
	var centres := [Vector2(h.x - r, h.y - r), Vector2(-h.x + r, h.y - r), Vector2(-h.x + r, -h.y + r), Vector2(h.x - r, -h.y + r)]
	for q in 4:
		for i in steps + 1:
			var a := PI / 2.0 * (q + float(i) / float(steps))
			var n := Vector2(cos(a), sin(a))
			out.append([centres[q] + n * r, n])
	return out


## The same outline as a loop of points at height c.y (a rail's foot).
static func rounded_path(c: Vector3, size: Vector2, corner: float, steps := 3) -> Array:
	return _round_rect(size, corner, steps).map(func(e): return c + Vector3(e[0].x, 0, e[0].y))


## Rings of a rounded rectangle joined into a surface: `levels` are [inset, height, normal's lean up (0..1)].
static func _rings(k: VBld.Kit, mat: String, c: Vector3, size: Vector2, corner: float, levels: Array, col: Color, steps := 5) -> void:
	var ringed := []
	for lv in levels:
		var inset: float = lv[0]
		var out := _round_rect(size - Vector2.ONE * inset * 2.0, maxf(0.01, corner - inset), steps)
		var lean: float = lv[2]
		ringed.append(out.map(func(e): return [c + Vector3(e[0].x, lv[1], e[0].y),
			Vector3(e[1].x * cos(lean * PI / 2.0), sin(lean * PI / 2.0), e[1].y * cos(lean * PI / 2.0))]))
	var n: int = ringed[0].size()
	for l in ringed.size() - 1:
		var u := 0.0
		for i in n:
			var j := (i + 1) % n
			var a: Array = ringed[l][i]
			var b: Array = ringed[l][j]
			var d: Array = ringed[l + 1][i]
			var e: Array = ringed[l + 1][j]
			var len_: float = (a[0] as Vector3).distance_to(b[0])
			var up: float = (a[0] as Vector3).distance_to(d[0])
			var v: float = -(a[0] as Vector3).y
			quad(k, mat, [a[0], b[0], e[0], d[0]], [a[1], b[1], e[1], d[1]],
				[Vector2(u, v), Vector2(u + len_, v), Vector2(u + len_, v - up), Vector2(u, v - up)], col)
			u += len_
	var top: Array = ringed[ringed.size() - 1]
	var y: float = levels[levels.size() - 1][1]
	var mid := c + Vector3(0, y, 0)
	for i in n:
		var a: Vector3 = top[i][0]
		var b: Vector3 = top[(i + 1) % n][0]
		if a.distance_squared_to(b) < 1e-8:
			continue
		tri(k, mat, [mid, a, b], [Vector3.UP, Vector3.UP, Vector3.UP], [Vector2(mid.x, mid.z), Vector2(a.x, a.z), Vector2(b.x, b.z)], col)


## A block with round corners standing on `c`, `h` tall, its top edge rounded by `bevel`. Fewer `steps` round the
## corners less finely, and under 5 the top edge is a single chamfer.
static func slab(k: VBld.Kit, mat: String, c: Vector3, size: Vector2, h: float, corner: float, bevel: float, col: Color, steps := 5) -> void:
	var b := minf(bevel, h * 0.9)
	var levels := [[0.0, 0.0, 0.0], [0.0, h - b, 0.0]]
	if b > 0.0:
		var turns := 3 if steps >= 5 else 1
		for i in range(1, turns + 1):
			var a := PI / 2.0 * float(i) / turns
			levels.append([b * (1.0 - cos(a)), h - b + b * sin(a), float(i) / turns])
	_rings(k, mat, c, size, corner, levels, col, steps)


## A pillowy roof rising `h` from the rounded rectangle at `c`.
static func roof(k: VBld.Kit, mat: String, c: Vector3, size: Vector2, h: float, corner: float, col: Color) -> void:
	var reach := minf(size.x, size.y) * 0.42
	var levels := []
	for i in 6:
		var a := PI / 2.0 * float(i) / 5.0
		levels.append([reach * (1.0 - cos(a)), h * sin(a), atan2(reach * sin(a), h * cos(a)) / (PI / 2.0)])
	_rings(k, mat, c, size, corner, levels, col)


## A flat rounded rectangle on a wall, centred at `at`, facing the level direction `n`.
static func panel(k: VBld.Kit, mat: String, at: Vector3, n: Vector3, w: float, h: float, corner: float, col: Color) -> void:
	var right := Vector3.UP.cross(n).normalized()
	var out := _round_rect(Vector2(w, h), corner, 4)
	for i in out.size():
		var a: Vector2 = out[i][0]
		var b: Vector2 = out[(i + 1) % out.size()][0]
		if a.distance_squared_to(b) < 1e-8:
			continue
		tri(k, mat, [at, at + right * a.x + Vector3.UP * a.y, at + right * b.x + Vector3.UP * b.y], [n, n, n],
			[Vector2.ZERO, a, b], col)


## A scalloped valance hanging from the line a-b, facing `n`: half rounds `size` across.
static func scallops(k: VBld.Kit, a: Vector3, b: Vector3, n: Vector3, size: float, col: Color) -> void:
	var count := maxi(1, roundi(a.distance_to(b) / size))
	var along := (b - a) / float(count)
	var r := along.length() / 2.0
	var dir := along.normalized()
	for i in count:
		var c := a + along * (i + 0.5) + n * 0.012
		for s in 6:
			var t0 := PI * s / 6.0
			var t1 := PI * (s + 1) / 6.0
			tri(k, "color", [c, c - dir * cos(t0) * r + Vector3.DOWN * sin(t0) * r, c - dir * cos(t1) * r + Vector3.DOWN * sin(t1) * r],
				[n, n, n], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0, 0.1)], col if i % 2 == 0 else Color("#f6efdf"))


## A small flag seen from both sides.
static func flag(k: VBld.Kit, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	for side in [1.0, -1.0]:
		var off: Vector3 = n * side * 0.003
		tri(k, "color", [a + off, b + off, c + off], [n * side + Vector3.UP * 0.6, n * side + Vector3.UP * 0.6, n * side + Vector3.UP * 0.6],
			[Vector2.ZERO, Vector2(0.15, 0), Vector2(0.07, 0.15)], col)


## A waving pennant from the top of a staff at `p`, streaming aft.
static func pennant(k: VBld.Kit, p: Vector3, length: float, h: float, col: Color) -> void:
	var at := func(t: float, v: float) -> Vector3:
		return p + Vector3(sin(t * TAU) * 0.05 * t, -h * (0.5 * t + v * (1.0 - t * 0.92)), -length * t)
	for i in 6:
		var t0 := float(i) / 6.0
		var t1 := float(i + 1) / 6.0
		var q := [at.call(t0, 0.0), at.call(t1, 0.0), at.call(t1, 1.0), at.call(t0, 1.0)]
		for side in [1.0, -1.0]:
			var n := Vector3(side, 0.4, 0)
			var off := Vector3(side * 0.003, 0, 0)
			quad(k, "color", q.map(func(v): return v + off), [n, n, n, n],
				[Vector2(t0, 0), Vector2(t1, 0), Vector2(t1, 0.3), Vector2(t0, 0.3)], col)
	k.blob("brass", p + Vector3(0, 0.02, 0), Vector3.ONE * 0.035, Color("#e8c060"), 8, 5)


## A sail filled by the wind (bellying towards +x), from its corners: tack, clew, peak and throat (a jib's peak and
## throat are one point), with two bands of `stripe` across it.
static func sail(k: VBld.Kit, tack: Vector3, clew: Vector3, peak: Vector3, throat: Vector3, belly: float, col: Color, stripe: Color) -> void:
	var rows := []
	var nv := 14
	var nu := 8
	for i in nv + 1:
		var v := float(i) / float(nv)
		var row := []
		for j in nu + 1:
			var u := float(j) / float(nu)
			var p := tack.lerp(clew, u).lerp(throat.lerp(peak, u), v)
			p.x += sin(u * PI) * sin(clampf(v * 0.92 + 0.04, 0.0, 1.0) * PI) * belly
			row.append(p)
		rows.append(row)
	var band := func(i: int, _j: int) -> Color:
		return stripe if i == 3 or i == 5 else col
	for side in [1.0, -1.0]:
		var sheet := rows.map(func(row): return row.map(func(p): return p + Vector3(side * 0.006, 0, 0)))
		grid(k, "color", sheet, band, func(_p): return Vector3(side, 0.15, 0))
	for edge in [rows.map(func(row): return row[0]), rows.map(func(row): return row[nu]), rows[0], rows[nv]]:
		if (edge[0] as Vector3).distance_to(edge[edge.size() - 1]) > 0.05:
			tube(k, "color", edge, 0.014, col.darkened(0.12), 4)


## A sheet of glazing or cloth between two lines of as many points, seen from both sides.
static func ribbon(k: VBld.Kit, mat: String, low: Array, high: Array, col: Color) -> void:
	var mid := Vector3.ZERO
	for p in low:
		mid += p
	mid /= float(low.size())
	mid += Vector3(0, 0, -0.5)
	grid(k, mat, [low, high], col, func(p): return (p - mid) * Vector3(1, 0, 1))
	grid(k, mat, [low.map(func(p): return p * Vector3(0.985, 1, 0.985)), high.map(func(p): return p * Vector3(0.985, 1, 0.985))],
		col.darkened(0.2), func(p): return (mid - p) * Vector3(1, 0, 1))


## A lump of dried mud bedded at `at`: a knobbly, flattened ball of half-sizes `r`, its underside left out.
static func clump(k: VBld.Kit, at: Vector3, r: Vector3, col: Color, rng: RandomNumberGenerator) -> void:
	var around := 9
	var turn := rng.randf() * TAU
	var rows := []
	for i in 5:
		var lat := lerpf(-0.35, PI / 2.0, i / 4.0)
		var row := []
		for j in around:
			var a := turn + TAU * j / around
			var knob := 1.0 if i == 4 else rng.randf_range(0.72, 1.22)
			row.append(at + Vector3(cos(a) * cos(lat) * r.x, sin(lat) * r.y, sin(a) * cos(lat) * r.z) * Vector3(knob, 1.0, knob))
		row.append(row[0])
		rows.append(row)
	grid(k, "color", rows, col, func(p): return p - at + Vector3(0, r.y * 0.3, 0))


## A striped awning arched across x, `w` wide and `l` long, with a scalloped edge along each side.
static func canopy(k: VBld.Kit, c: Vector3, w: float, l: float, rise: float, a: Color, b: Color) -> void:
	var stripes := 7
	for s in stripes:
		var z0 := c.z - l / 2.0 + l * s / stripes
		var z1 := c.z - l / 2.0 + l * (s + 1) / stripes
		var col := a if s % 2 == 0 else b
		var rows := []
		for z in [z0, z1]:
			var row := []
			for j in 9:
				var u := float(j) / 8.0 - 0.5
				row.append(Vector3(c.x + u * w, c.y + rise * (1.0 - 4.0 * u * u), z))
			rows.append(row)
		grid(k, "color", rows, col, func(_p): return Vector3.UP)
		grid(k, "color", rows.map(func(row): return row.map(func(p): return p - Vector3(0, 0.02, 0))), col.darkened(0.2), func(_p): return Vector3.DOWN)
		for sx in [-1.0, 1.0]:
			var x: float = c.x + sx * w / 2.0
			var zm := (z0 + z1) / 2.0
			var r := (z1 - z0) / 2.0
			for i in 6:
				var t0 := PI * i / 6.0
				var t1 := PI * (i + 1) / 6.0
				flag(k, Vector3(x, c.y, zm), Vector3(x, c.y - sin(t0) * r * 0.6, zm - cos(t0) * r), Vector3(x, c.y - sin(t1) * r * 0.6, zm - cos(t1) * r), col)


## A boat's hull lofted from its plan and profile: a full, round-shouldered bow, a squared-off stern, sides tucked in
## under the water and a deck line (sheer) that lifts at the ends.
class Hull:
	const Shapes = preload("res://scripts/gfx/boat_shapes.gd")
	var l: float
	var beam: float
	var draft := 0.3
	var free := 0.4
	var sheer_bow := 0.2
	var sheer_stern := 0.08
	## the stern's width and where the beam is widest, as shares of the beam and the length
	var stern := 0.75
	var mid := 0.45
	## how blunt the bow is (2 a fine point, 3 a round barge nose)
	var full := 2.1
	## how far the stem leans out over the water
	var rake := 0.2
	## an open boat: planked inside, with no deck
	var open := false
	var hull_mat := "color"

	func _init(length: float, width: float) -> void:
		l = length
		beam = width

	## Half the deck's width at t (0 the stern, 1 the bow).
	func half(t: float) -> float:
		var hb := beam / 2.0
		if t <= mid:
			return hb * lerpf(stern, 1.0, sin(t / mid * PI / 2.0))
		var s := clampf((t - mid) / (1.0 - mid), 0.0, 1.0)
		return hb * pow(maxf(0.0, 1.0 - pow(s, full)), 0.72)

	func sheer(t: float) -> float:
		return free + sheer_bow * pow(maxf(0.0, (t - 0.45) / 0.55), 2.2) + sheer_stern * pow(maxf(0.0, (0.45 - t) / 0.45), 2.0)

	## The hull's side at t and height y (side -1 port, 1 starboard).
	func point(t: float, y: float, side: float) -> Vector3:
		var v := clampf((y + draft) / (free + draft), 0.0, 1.0)
		var x := half(t) * (1.0 - 0.4 * pow(1.0 - v, 2.6))
		var z := -l / 2.0 + t * l + rake * pow(t, 5.0) * (v - 0.55) - rake * 0.25 * pow(1.0 - t, 4.0) * (v - 0.55)
		return Vector3(side * x, y, z)

	static func _t(i: int, n: int) -> float:
		var f := float(i) / float(n)
		return lerpf(f, (1.0 - cos(f * PI)) / 2.0, 0.6)

	## A line along both sides of the deck from t0 to t1 and round the bow (if t1 < 1, the two sides are joined across
	## the bow), `inset` in from the gunwale: rails.
	func deck_path(t0: float, t1: float, inset: float) -> Array:
		var port := []
		var star := []
		for i in 9:
			var t := lerpf(t0, t1, float(i) / 8.0)
			var x := maxf(0.02, half(t) - inset)
			var z := -l / 2.0 + t * l + rake * pow(t, 5.0) * 0.4
			port.append(Vector3(-x, sheer(t) - 0.06, z))
			star.append(Vector3(x, sheer(t) - 0.06, z))
		if t0 < 0.1:
			port.reverse()
			return port + star
		star.reverse()
		return port + star

	func build(k: VBld.Kit, foot: Color, stripe: Color, side_col: Color, deck: Color, wood: Color) -> void:
		var n := 22
		var out := func(p: Vector3) -> Vector3:
			return Vector3(p.x, (p.y - free) * 0.35, (p.z) * 0.12)
		var bands := [[-draft, 0.05, foot, 4], [0.05, 0.13, stripe, 1], [0.13, INF, side_col, 3]]
		for side in [-1.0, 1.0]:
			for band in bands:
				var rows := []
				for i in n + 1:
					var t := _t(i, n)
					var row := []
					var hi: float = sheer(t) if band[1] == INF else float(band[1])
					for j in int(band[3]) + 1:
						row.append(point(t, lerpf(band[0], hi, float(j) / float(band[3])), side))
					rows.append(row)
				Shapes.grid(k, hull_mat, rows, band[2], out)
		# the transom
		for band in bands:
			var rows := []
			for j in int(band[3]) + 1:
				var hi: float = sheer(0.0) if band[1] == INF else float(band[1])
				var y := lerpf(band[0], hi, float(j) / float(band[3]))
				var a := point(0.0, y, -1.0)
				var row := []
				for q in 5:
					row.append(Vector3(lerpf(a.x, -a.x, q / 4.0), y, a.z))
				rows.append(row)
			Shapes.grid(k, hull_mat, rows, band[2], func(_p): return Vector3.FORWARD)
		# the inside of the bulwarks, and the deck (or an open boat's floor)
		# (an open boat's floor stays above the swell (water.gdshader) and the boat's bob, or the harbour shows inside it)
		var floor_y := 0.11 if open else free - 0.08
		var thick := 0.045
		var deck_rows := []
		for side in [-1.0, 1.0]:
			var rows := []
			for i in n + 1:
				var t := _t(i, n)
				var row := []
				var rows_up := 3 if open else 1
				for j in rows_up + 1:
					var y := lerpf(floor_y, sheer(t), float(j) / float(rows_up))
					var p := point(t, y, side)
					p.x = side * maxf(0.0, absf(p.x) - thick)
					row.append(p)
				rows.append(row)
			Shapes.grid(k, "planks" if open else "color", rows, deck if open else side_col, func(p): return Vector3(-signf(p.x), 0.2, -p.z * 0.1))
		for i in n + 1:
			var t := _t(i, n)
			var a := point(t, floor_y, 1.0)
			a.x = maxf(0.0, a.x - thick)
			var row := []
			for q in 7:
				var f := q / 3.0 - 1.0
				row.append(Vector3(a.x * f, floor_y + (0.0 if open else 0.025 * (1.0 - f * f)), a.z))
			deck_rows.append(row)
		var planks := "planks" if open else "wood_deck"
		Shapes.grid(k, planks, deck_rows, deck.darkened(0.12) if open else deck, func(_p): return Vector3.UP)
		# the stern's inner board
		var back := []
		for j in 3:
			var y := lerpf(floor_y, sheer(0.0), j / 2.0)
			var a := point(0.0, y, -1.0)
			var row := []
			for q in 5:
				row.append(Vector3(lerpf(a.x + thick, -a.x - thick, q / 4.0), y, a.z + thick))
			back.append(row)
		Shapes.grid(k, "planks" if open else "color", back, deck if open else side_col, func(_p): return Vector3.BACK)
		# the rounded gunwale, and a rubbing strake below it
		var rim := []
		var strake := []
		for i in n + 1:
			var t := _t(i, n)
			var p := point(t, sheer(t), -1.0)
			p.x += thick * 0.5 if p.x < -0.01 else 0.0
			rim.append(p)
			strake.append(point(t, sheer(t) - 0.13, -1.0) + Vector3(-0.008, 0, 0))
		for i in range(n - 1, -1, -1):
			var p: Vector3 = rim[i]
			rim.append(Vector3(-p.x, p.y, p.z))
			var s: Vector3 = strake[i]
			strake.append(Vector3(-s.x, s.y, s.z))
		Shapes.tube(k, "color", rim, 0.045, wood, 8, true)
		if not open:
			Shapes.tube(k, "color", strake, 0.022, stripe, 6, true)
		else:
			# the clinker planks' laps
			for off in [0.1, 0.2]:
				for side in [-1.0, 1.0]:
					var lap := []
					for i in n + 1:
						var t := _t(i, n)
						lap.append(point(t, sheer(t) - off - 0.02, side) + Vector3(side * 0.004, 0, 0))
					Shapes.tube(k, "planks", lap, 0.014, wood.lightened(0.18), 4)
