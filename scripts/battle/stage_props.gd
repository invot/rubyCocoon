extends RefCounted
## Battle-only scenery: small smooth, vertex-coloured models built in code, batched like the rest of the stage
## (battle._multimesh). Tall pieces carry their own soft contact shadow, since scenery casts none.
## Desert lands and arenas are dressed here entirely; green lands and halls get extra detail on top.
## The fighting lane and both rings stay open: only flat ground detail comes inside STAGE_CLEAR.
const CENTER := Vector3(0, 0, 1.5)
const STAGE_CLEAR := 10.6

static var _meshes := {}
static var _paint: StandardMaterial3D
static var _glow: StandardMaterial3D
static var _shade: StandardMaterial3D


static func arid(biome: Dictionary) -> bool:
	return String(biome.get("id", "")) in ["desert", "western", "mesa"]


# ================================================================ mesh building
class Builder:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()

	func tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ca: Color, cb: Color, cc: Color) -> void:
		# wind every triangle to face the way its normals do
		if (c - a).cross(b - a).dot(na + nb + nc) < 0.0:
			verts.append_array(PackedVector3Array([a, c, b]))
			normals.append_array(PackedVector3Array([na, nc, nb]))
			colors.append_array(PackedColorArray([ca, cc, cb]))
		else:
			verts.append_array(PackedVector3Array([a, b, c]))
			normals.append_array(PackedVector3Array([na, nb, nc]))
			colors.append_array(PackedColorArray([ca, cb, cc]))

	func quad(p: Array, n: Array, c: Array) -> void:
		tri(p[0], p[1], p[2], n[0], n[1], n[2], c[0], c[1], c[2])
		tri(p[0], p[2], p[3], n[0], n[2], n[3], c[0], c[2], c[3])

	## A flat-shaded face, facing away from `inside`.
	func face(p: Array, col: Color, inside: Vector3) -> void:
		var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]).normalized()
		if n.dot(p[0] - inside) < 0.0:
			n = -n
		for i in range(1, p.size() - 1):
			tri(p[0], p[i], p[i + 1], n, n, n, col, col, col)

	## A smooth tube through `path` (points), `radii` and `cols` per point. `ribs` > 0 pleats it like a cactus.
	func tube(path: Array, radii: Array, cols: Array, sides := 10, ribs := 0, depth := 0.14) -> void:
		var rings := []
		for i in path.size():
			var along: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
			var u := along.cross(Vector3.FORWARD if absf(along.z) < 0.9 else Vector3.RIGHT).normalized()
			var v := along.cross(u)
			var ring := []
			var count := ribs * 2 if ribs > 0 else sides
			for k in count:
				var a := TAU * k / count
				var out := u * cos(a) + v * sin(a)
				var groove := ribs > 0 and k % 2 == 1
				var r: float = radii[i] * (1.0 - depth if groove else 1.0)
				var col: Color = cols[i]
				ring.append([path[i] + out * r, out, col.darkened(0.22) if groove else col])
			rings.append(ring)
		for i in rings.size() - 1:
			var n: int = rings[i].size()
			for k in n:
				var j := (k + 1) % n
				var q := [rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]]
				quad([q[0][0], q[1][0], q[2][0], q[3][0]], [q[0][1], q[1][1], q[2][1], q[3][1]], [q[0][2], q[1][2], q[2][2], q[3][2]])

	## A rounded lump: an ellipsoid, roughened by `rough`, its underside a shade darker.
	func blob(c: Vector3, r: Vector3, col: Color, sides := 10, rings := 6, rough := 0.0, seed_n := 0) -> void:
		var grid := []
		for i in rings + 1:
			var lat := -PI / 2.0 + PI * i / rings
			var row := []
			for k in sides:
				var a := TAU * k / sides
				var d := Vector3(cos(lat) * cos(a), sin(lat), cos(lat) * sin(a))
				var w := 1.0 + rough * sin(a * 3.0 + seed_n + i * 1.7) * cos(lat * 4.0 + seed_n * 0.7 + k)
				if i == 0 or i == rings:
					w = 1.0
				row.append([c + d * r * w, (d / r).normalized(), col.darkened(0.28 * clampf(0.3 - d.y, 0.0, 1.0))])
			grid.append(row)
		for i in rings:
			for k in sides:
				var j := (k + 1) % sides
				var q := [grid[i][k], grid[i][j], grid[i + 1][j], grid[i + 1][k]]
				quad([q[0][0], q[1][0], q[2][0], q[3][0]], [q[0][1], q[1][1], q[2][1], q[3][1]], [q[0][2], q[1][2], q[2][2], q[3][2]])

	## A curved, tapering leaf or blade from `base`, bowing out along `dir` to its tip.
	func blade(base: Vector3, dir: Vector3, length: float, width: float, droop: float, col: Color, tip: Color) -> void:
		var side := dir.cross(Vector3.UP).normalized()
		if side.length_squared() < 0.01:
			side = Vector3.RIGHT
		var last: Array = []
		for i in 4:
			var t := i / 3.0
			var at := base + dir * length * t + Vector3.DOWN * droop * length * t * t
			var w := side * width * (1.0 - t * 0.94)
			var mid := at + Vector3.UP * width * 0.35 * (1.0 - t)
			var here := [at - w, mid, at + w, col.lerp(tip, t * t)]
			if not last.is_empty():
				for half in 2:
					quad([last[half], last[half + 1], here[half + 1], here[half]], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP],
						[last[3], last[3], here[3], here[3]])
			last = here

	## A box, faces flat.
	func box(c: Vector3, size: Vector3, col: Color) -> void:
		var h := size / 2.0
		for axis in 3:
			for s in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[axis] = s
				var u := Vector3.ZERO
				u[(axis + 1) % 3] = h[(axis + 1) % 3]
				var v := Vector3.ZERO
				v[(axis + 2) % 3] = h[(axis + 2) % 3]
				var m := c + n * h[axis]
				var shade := col if axis == 1 and s > 0.0 else col.darkened(0.08 if axis == 2 else 0.16)
				quad([m - u - v, m + u - v, m + u + v, m - u + v], [n, n, n, n], [shade, shade, shade, shade])

	## An irregular rock column in bands of `strata` colours: each band a little ledge, the top flat.
	func mesa(at: Vector3, radius: float, height: float, bands: int, strata: Array, seed_n: int, sides := 9) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_n
		var shape := []
		for k in sides:
			shape.append(rng.randf_range(0.76, 1.18))
		var y := 0.0
		var r := radius
		for b in bands:
			var h := height / bands * rng.randf_range(0.8, 1.2)
			var top_r := r * rng.randf_range(0.86, 0.96)
			var col: Color = strata[b % strata.size()]
			var lean := Vector3(rng.randf_range(-0.07, 0.07), 0, rng.randf_range(-0.07, 0.07)) * radius
			var lo := []
			var hi := []
			for k in sides:
				var a := TAU * k / sides
				var d: Vector3 = Vector3(cos(a), 0, sin(a)) * float(shape[k])
				lo.append(at + d * r + Vector3(0, y, 0) + lean)
				hi.append(at + d * top_r + Vector3(0, y + h, 0) + lean)
			var mid := at + lean + Vector3(0, y + h * 0.5, 0)
			for k in sides:
				var j := (k + 1) % sides
				face([lo[k], lo[j], hi[j], hi[k]], col.darkened(0.05 * (k % 3)), mid)
			face(hi, col.lightened(0.14), mid)
			y += h
			r = top_r * rng.randf_range(0.88, 1.02)

	func mesh(shadow_radius := 0.0, material: Material = null, extra: Builder = null, extra_material: Material = null) -> ArrayMesh:
		var out := ArrayMesh.new()
		_surface(out, self, material)
		if extra != null:
			_surface(out, extra, extra_material)
		if shadow_radius > 0.0:
			var disc := Builder.new()
			var mid := Color(0.12, 0.06, 0.14, 0.42)
			var rim := Color(0.12, 0.06, 0.14, 0.0)
			for k in 14:
				var a := TAU * k / 14.0
				var b := TAU * (k + 1) / 14.0
				disc.tri(Vector3(0, 0.025, 0), Vector3(cos(a), 0, sin(a)) * shadow_radius + Vector3(0, 0.025, 0),
					Vector3(cos(b), 0, sin(b)) * shadow_radius + Vector3(0, 0.025, 0), Vector3.UP, Vector3.UP, Vector3.UP, mid, rim, rim)
			_surface(out, disc, load("res://scripts/battle/stage_props.gd").shade_material())
		return out

	func _surface(out: ArrayMesh, from: Builder, material: Material) -> void:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = from.verts
		arrays[Mesh.ARRAY_NORMAL] = from.normals
		arrays[Mesh.ARRAY_COLOR] = from.colors
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, material if material != null else load("res://scripts/battle/stage_props.gd").paint_material())


static func paint_material() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = 0.95
		_paint.metallic_specular = 0.2
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _paint


static func glow_material() -> StandardMaterial3D:
	if _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.vertex_color_use_as_albedo = true
		_glow.vertex_color_is_srgb = true
		_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow.albedo_color = Color(1.7, 1.5, 1.3)
	return _glow


static func shade_material() -> StandardMaterial3D:
	if _shade == null:
		_shade = StandardMaterial3D.new()
		_shade.vertex_color_use_as_albedo = true
		_shade.vertex_color_is_srgb = true
		_shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shade.render_priority = -1
	return _shade


## Meshes by "kind/variant[/biome]": built once, shared by every battle.
static func mesh(key: String) -> ArrayMesh:
	if not _meshes.has(key):
		var part := key.split("/")
		var variant := int(part[1]) if part.size() > 1 else 0
		var land := part[2] if part.size() > 2 else "desert"
		_meshes[key] = _make(part[0], variant, land)
	return _meshes[key]


static func _strata(land: String) -> Array:
	match land:
		"mesa":
			return [Color("#a8502e"), Color("#c46a3c"), Color("#e09a62"), Color("#b25a38"), Color("#d98650")]
		"western":
			return [Color("#a8703e"), Color("#c48c52"), Color("#e0b878"), Color("#b47c48")]
		"grey":
			return [Color("#8a8690"), Color("#a09ca4"), Color("#7a7682")]
		_:
			return [Color("#c08850"), Color("#d8a666"), Color("#ecc88a"), Color("#c89258")]


static func _make(kind: String, v: int, land: String) -> ArrayMesh:
	var b := Builder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash() + v * 977
	var stone := Color("#cbbfae")
	var gold := Color("#e8b440")
	match kind:
		"saguaro":
			var skin := Color("#3f8a5a") if v != 1 else Color("#4a925a")
			var foot := skin.darkened(0.25)
			var top := skin.lightened(0.18)
			b.tube([Vector3.ZERO, Vector3(0, 0.3, 0), Vector3(0, 1.4, 0), Vector3(0, 2.7, 0), Vector3(0, 2.96, 0), Vector3(0, 3.08, 0)],
				[0.27, 0.29, 0.3, 0.27, 0.18, 0.02], [foot, skin, skin, skin, top, top], 10, 9)
			var arms: Array = [[[-1.0, 1.05, 1.0], [1.0, 1.5, 0.75]], [[1.0, 1.2, 1.15]], [[-1.0, 1.55, 0.7], [1.0, 0.95, 1.05]]][v % 3]
			for arm in arms:
				var sx: float = arm[0]
				var y: float = arm[1]
				var up: float = arm[2]
				b.tube([Vector3(sx * 0.15, y, 0), Vector3(sx * 0.55, y + 0.03, 0), Vector3(sx * 0.72, y + 0.22, 0),
					Vector3(sx * 0.74, y + up, 0), Vector3(sx * 0.74, y + up + 0.18, 0), Vector3(sx * 0.74, y + up + 0.27, 0)],
					[0.17, 0.18, 0.19, 0.18, 0.11, 0.015], [skin, skin, skin, skin, top, top], 8, 7)
			for i in 3:
				var at := Vector3(rng.randf_range(-0.12, 0.12), 3.04, rng.randf_range(-0.12, 0.12))
				b.blob(at, Vector3(0.09, 0.07, 0.09), Color("#fff2e0") if v != 2 else Color("#ff7aa0"), 7, 4)
				b.blob(at + Vector3(0, 0.05, 0), Vector3(0.035, 0.035, 0.035), Color("#ffd040"), 5, 3)
			return b.mesh(0.75)
		"pear":
			var skin := Color("#5a9a52")
			var pads := [[Vector3(0, 0.34, 0), 0.34, 0.0], [Vector3(-0.3, 0.78, 0.03), 0.27, 0.5], [Vector3(0.32, 0.74, -0.04), 0.3, -0.45],
				[Vector3(0.42, 1.14, 0.0), 0.2, -0.1], [Vector3(-0.44, 1.1, 0.05), 0.17, 0.25]]
			for i in pads.size():
				var r: float = pads[i][1]
				var at: Vector3 = pads[i][0]
				b.blob(at, Vector3(r * 0.78, r, r * 0.3), skin.lightened(0.05 * (i % 3)), 12, 7)
				if i > 1:
					for f in 2:
						b.blob(at + Vector3((f - 0.5) * r * 0.8, r * 0.92, 0), Vector3(0.065, 0.085, 0.065), Color("#e0486a"), 7, 4)
			return b.mesh(0.7)
		"agave":
			var leaf := Color("#6f9e8a") if v == 0 else Color("#8a9a58")
			for i in 16:
				var a := TAU * i / 16.0 * (1.0 if i % 2 == 0 else 1.03)
				var lift := 0.45 if i % 2 == 0 else 1.15
				var dir := Vector3(cos(a), lift, sin(a)).normalized()
				b.blade(Vector3(0, 0.06, 0), dir, rng.randf_range(0.75, 1.0), 0.12, 0.22, leaf.darkened(0.18), leaf.lightened(0.3))
			return b.mesh(0.8)
		"tuft":
			var straw := Color("#c2a45c") if land != "mesa" else Color("#b88a52")
			if land == "green":
				straw = Color("#5a9c46")
			for i in 26:
				var a := rng.randf() * TAU
				var dir := Vector3(cos(a) * rng.randf_range(0.2, 0.9), 1.0, sin(a) * rng.randf_range(0.2, 0.9)).normalized()
				b.blade(Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.16), dir, rng.randf_range(0.28, 0.55), 0.022,
					rng.randf_range(0.15, 0.4), straw.darkened(0.2), straw.lightened(0.28))
			return b.mesh()
		"brush":
			# a bare, twiggy desert shrub
			var wood := Color("#8a6844")
			for i in 11:
				var a := TAU * i / 11.0 + rng.randf_range(-0.2, 0.2)
				var mid := Vector3(cos(a) * 0.28, rng.randf_range(0.22, 0.45), sin(a) * 0.28)
				var end := mid + Vector3(cos(a + 0.5) * 0.26, rng.randf_range(0.14, 0.34), sin(a + 0.5) * 0.26)
				b.tube([Vector3.ZERO, mid, end], [0.04, 0.025, 0.008], [wood.darkened(0.2), wood, wood.lightened(0.2)], 5)
				b.blob(end, Vector3(0.05, 0.035, 0.05), Color("#b8a860"), 5, 3)
			return b.mesh(0.6)
		"pebbles":
			var strata := _strata(land)
			for i in 9:
				var a := rng.randf() * TAU
				var d := rng.randf_range(0.0, 0.9)
				var s := rng.randf_range(0.04, 0.14) * (1.6 if i == 0 else 1.0)
				b.blob(Vector3(cos(a) * d, s * 0.35, sin(a) * d), Vector3(s * 1.2, s * 0.6, s), strata[i % strata.size()].lerp(Color("#9a8a7a"), 0.25), 7, 4, 0.12, i)
			return b.mesh()
		"boulder":
			var strata := _strata(land)
			var col: Color = strata[0].lerp(strata[1], 0.5)
			b.mesa(Vector3.ZERO, 0.85, 0.9, 3, strata, 31 + v)
			b.blob(Vector3(0.75, 0.18, 0.3), Vector3(0.38, 0.3, 0.34), col, 8, 5, 0.18, v)
			b.blob(Vector3(-0.7, 0.12, 0.45), Vector3(0.26, 0.2, 0.24), strata[2], 7, 4, 0.18, v + 3)
			return b.mesh(1.45)
		"butte":
			var strata := _strata(land)
			b.mesa(Vector3.ZERO, 1.5, 4.6 + v * 0.5, 7, strata, 101 + v * 13, 11)
			b.mesa(Vector3(1.6, 0, 0.3), 0.85, 2.4, 4, strata, 211 + v, 8)
			b.mesa(Vector3(-1.45, 0, 0.5), 0.65, 1.3 + v * 0.3, 3, strata, 307 + v, 8)
			for i in 7:
				var a := rng.randf() * TAU
				b.blob(Vector3(cos(a) * 2.2, 0.12, sin(a) * 1.5), Vector3(0.34, 0.25, 0.3), strata[i % strata.size()], 7, 4, 0.2, i)
			return b.mesh(3.1)
		"skull":
			var bone := Color("#eee4cc")
			b.blob(Vector3(0, 0.2, -0.05), Vector3(0.22, 0.2, 0.22), bone, 10, 6)
			b.blob(Vector3(0, 0.11, 0.2), Vector3(0.11, 0.1, 0.22), bone, 8, 5)
			for s in [-1.0, 1.0]:
				b.blob(Vector3(s * 0.09, 0.24, 0.14), Vector3(0.055, 0.06, 0.04), Color("#4a3a30"), 7, 4)
				b.tube([Vector3(s * 0.15, 0.3, -0.06), Vector3(s * 0.42, 0.34, -0.08), Vector3(s * 0.56, 0.5, -0.02), Vector3(s * 0.57, 0.66, 0.05)],
					[0.065, 0.048, 0.03, 0.004], [Color("#a88a64"), Color("#c8b08a"), bone, bone], 7)
			return b.mesh(0.5)
		"wheel":
			# a broken wagon wheel half sunk in the sand, beside a leaning post
			var wood := Color("#8a5c38")
			var rim := []
			for i in 17:
				var a := -0.35 + (PI + 0.7) * i / 16.0
				rim.append(Vector3(cos(a) * 0.62, sin(a) * 0.62 + 0.16, 0))
			var thick := []
			var cols := []
			for i in rim.size():
				thick.append(0.065)
				cols.append(wood.darkened(0.12 * (i % 2)))
			b.tube(rim, thick, cols, 6)
			for i in 5:
				var a := PI * (i + 0.5) / 5.0
				b.tube([Vector3(0, 0.16, 0), Vector3(cos(a) * 0.6, sin(a) * 0.6 + 0.16, 0)], [0.04, 0.035], [wood.lightened(0.1), wood], 5)
			b.blob(Vector3(0, 0.16, 0), Vector3(0.14, 0.14, 0.14), wood.darkened(0.25), 8, 5)
			b.tube([Vector3(0.95, -0.05, 0), Vector3(1.05, 1.15, 0.06)], [0.09, 0.075], [wood.darkened(0.2), wood.lightened(0.12)], 7)
			b.tube([Vector3(0.7, 0.92, 0.08), Vector3(1.4, 1.0, 0.04)], [0.05, 0.05], [wood, wood], 6)
			return b.mesh(1.0)
		"flowers":
			var petals: Color = [Color("#ff7a94"), Color("#ffd84a"), Color("#ffffff"), Color("#a88aff")][v % 4]
			for i in 9:
				var a := rng.randf() * TAU
				var at := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.05, 0.6)
				var h := rng.randf_range(0.14, 0.34)
				b.tube([at, at + Vector3(0, h, 0)], [0.012, 0.01], [Color("#4a8a3a"), Color("#5a9a44")], 4)
				for p in 5:
					var q := TAU * p / 5.0
					b.blob(at + Vector3(cos(q) * 0.055, h, sin(q) * 0.055), Vector3(0.042, 0.016, 0.042), petals, 6, 3)
				b.blob(at + Vector3(0, h + 0.012, 0), Vector3(0.028, 0.022, 0.028), Color("#ffb020"), 6, 3)
				b.blade(at, Vector3(cos(a + 2.0), 0.7, sin(a + 2.0)).normalized(), 0.18, 0.035, 0.4, Color("#3f7e34"), Color("#7ab850"))
			return b.mesh()
		"fern":
			for i in 11:
				var a := TAU * i / 11.0
				var dir := Vector3(cos(a), rng.randf_range(0.7, 1.4), sin(a)).normalized()
				b.blade(Vector3(0, 0.05, 0), dir, rng.randf_range(0.7, 1.0), 0.13, 0.55, Color("#2f6e3a"), Color("#8ac850"))
			return b.mesh(0.75)
		"log":
			var bark := Color("#7a5434")
			b.tube([Vector3(-1.1, 0.27, 0), Vector3(0, 0.28, 0.05), Vector3(1.1, 0.26, 0)], [0.27, 0.29, 0.25], [bark, bark.lightened(0.08), bark], 11)
			for s in [-1.0, 1.0]:
				b.blob(Vector3(s * 1.1, 0.265, 0), Vector3(0.035, 0.24, 0.24), Color("#d8b47e"), 11, 6)
				b.blob(Vector3(s * 1.13, 0.265, 0), Vector3(0.025, 0.1, 0.1), Color("#a87c4c"), 9, 4)
			b.tube([Vector3(0.3, 0.45, 0.05), Vector3(0.45, 0.72, 0.18)], [0.09, 0.06], [bark, bark.darkened(0.1)], 7)
			for i in 6:
				b.blob(Vector3(rng.randf_range(-0.9, 0.9), 0.53, rng.randf_range(-0.08, 0.1)), Vector3(0.18, 0.05, 0.13), Color("#6a9a3a"), 8, 4)
			return b.mesh(1.3)
		"mushrooms":
			for i in 5:
				var at := Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.3, 0.3))
				var h := rng.randf_range(0.14, 0.38)
				var cap := Color("#d8503a") if v == 0 else Color("#c89a60")
				b.tube([at, at + Vector3(0, h, 0)], [0.05, 0.038], [Color("#e8dcc0"), Color("#f4ecd8")], 7)
				b.blob(at + Vector3(0, h, 0), Vector3(h * 0.55, h * 0.3, h * 0.55), cap, 10, 5)
				for p in 4:
					var q := TAU * p / 4.0 + i
					b.blob(at + Vector3(cos(q) * h * 0.33, h * 1.23, sin(q) * h * 0.33), Vector3(0.022, 0.012, 0.022), Color("#fff6e8"), 5, 3)
			return b.mesh()
		"lily":
			for i in 3:
				var at := Vector3(rng.randf_range(-0.5, 0.5), 0.02 + i * 0.006, rng.randf_range(-0.5, 0.5))
				var r := rng.randf_range(0.24, 0.42)
				for k in 11:
					var a := TAU * k / 12.0 + i
					var c := TAU * (k + 1) / 12.0 + i
					b.face([at, at + Vector3(cos(a), 0, sin(a)) * r, at + Vector3(cos(c), 0, sin(c)) * r],
						Color("#4a9a48").lightened(0.06 * i), at + Vector3.DOWN)
				if i == v:
					for p in 7:
						var q := TAU * p / 7.0
						b.blade(at, Vector3(cos(q), 0.8, sin(q)).normalized(), 0.19, 0.055, 0.0, Color("#ff9ac0"), Color("#fff0f6"))
					b.blob(at + Vector3(0, 0.09, 0), Vector3(0.05, 0.04, 0.05), Color("#ffd040"), 7, 4)
			return b.mesh()
		"reeds":
			for i in 14:
				var at := Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.3, 0.3))
				var h := rng.randf_range(0.7, 1.35)
				var lean := Vector3(rng.randf_range(-0.18, 0.18), h, rng.randf_range(-0.18, 0.18))
				b.blade(at, lean.normalized(), h, 0.035, 0.08, Color("#3f7a34"), Color("#b8c468"))
				if i % 3 == 0:
					b.tube([at, at + lean], [0.016, 0.012], [Color("#5a8a3a"), Color("#8a9a4a")], 4)
					b.tube([at + lean * 0.82, at + lean * 0.86, at + lean * 1.02, at + lean * 1.05], [0.015, 0.05, 0.046, 0.008],
						[Color("#7a4a28"), Color("#8a5430"), Color("#7a4a28"), Color("#5a3420")], 7)
			return b.mesh()
		"column":
			var fluted := Color("#d6cab6")
			b.box(Vector3(0, 0.15, 0), Vector3(1.15, 0.3, 1.15), stone.darkened(0.1))
			b.box(Vector3(0, 0.38, 0), Vector3(0.95, 0.16, 0.95), stone)
			if v == 0:
				b.tube([Vector3(0, 0.45, 0), Vector3(0, 2.0, 0), Vector3(0, 3.6, 0)], [0.38, 0.35, 0.3], [fluted.darkened(0.12), fluted, fluted], 12, 12, 0.11)
				b.box(Vector3(0, 3.66, 0), Vector3(0.72, 0.12, 0.72), gold)
				b.box(Vector3(0, 3.84, 0), Vector3(0.96, 0.24, 0.96), stone)
				b.blob(Vector3(0, 4.2, 0), Vector3(0.26, 0.26, 0.26), gold, 12, 7)
			else:
				# broken off: a stump and its fallen drum
				b.tube([Vector3(0, 0.45, 0), Vector3(0, 1.35, 0)], [0.38, 0.36], [fluted.darkened(0.12), fluted], 12, 12, 0.11)
				b.mesa(Vector3(0, 1.3, 0), 0.34, 0.28, 2, [fluted, fluted.darkened(0.1)], 7, 7)
				b.tube([Vector3(0.75, 0.32, 0.55), Vector3(1.5, 0.32, 0.85)], [0.33, 0.32], [fluted, fluted.darkened(0.08)], 12, 12, 0.11)
				b.blob(Vector3(1.5, 0.32, 0.85), Vector3(0.1, 0.28, 0.28), stone.darkened(0.15), 10, 6)
			return b.mesh(0.95)
		"brazier":
			var iron := Color("#4a4452")
			for i in 3:
				var a := TAU * i / 3.0
				b.tube([Vector3(cos(a) * 0.42, 0, sin(a) * 0.42), Vector3(cos(a) * 0.12, 0.65, sin(a) * 0.12), Vector3(cos(a) * 0.3, 1.1, sin(a) * 0.3)],
					[0.05, 0.045, 0.04], [iron, iron, iron], 6)
			b.tube([Vector3(0, 1.02, 0), Vector3(0, 1.2, 0), Vector3(0, 1.38, 0), Vector3(0, 1.42, 0)], [0.2, 0.42, 0.5, 0.44], [iron, iron.lightened(0.1), gold, gold], 14)
			var fire := Builder.new()
			fire.blob(Vector3(0, 1.42, 0), Vector3(0.4, 0.14, 0.4), Color("#ff6a20"), 10, 5, 0.2, 1)
			for i in 5:
				var a := TAU * i / 5.0
				var at := Vector3(cos(a) * 0.17, 1.45, sin(a) * 0.17)
				fire.tube([at, at + Vector3(cos(a) * 0.05, 0.25, sin(a) * 0.05), at * Vector3(0.5, 1, 0.5) + Vector3(0, rng.randf_range(0.5, 0.75), 0)],
					[0.13, 0.09, 0.005], [Color("#ff7a20"), Color("#ffa830"), Color("#ffe070")], 7)
			return b.mesh(0.7, null, fire, glow_material())
		"banner":
			var cloth: Color = [Color("#c8344a"), Color("#3468c0"), Color("#2f9a72"), Color("#8a4ab8")][v % 4]
			var wood := Color("#6a4630")
			b.tube([Vector3(0, 0, 0), Vector3(0, 3.6, 0)], [0.075, 0.06], [wood.darkened(0.15), wood], 8)
			b.blob(Vector3(0, 3.7, 0), Vector3(0.13, 0.15, 0.13), gold, 10, 6)
			b.tube([Vector3(-0.55, 3.38, 0.07), Vector3(0.55, 3.38, 0.07)], [0.045, 0.045], [gold, gold], 7)
			for i in 8:
				var x0 := -0.46 + 0.115 * i
				var x1 := x0 + 0.115
				var z0 := 0.1 + sin(i * 1.3) * 0.055
				var z1 := 0.1 + sin((i + 1) * 1.3) * 0.055
				var y0 := 1.5 + absf(x0) * 0.75
				var y1 := 1.5 + absf(x1) * 0.75
				var col := cloth.darkened(0.14 if i % 2 == 0 else 0.0)
				b.quad([Vector3(x0, 3.36, z0), Vector3(x1, 3.36, z1), Vector3(x1, y1, z1), Vector3(x0, y0, z0)],
					[Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK], [col, col, col.darkened(0.2), col.darkened(0.2)])
				b.quad([Vector3(x0, y0 + 0.1, z0 + 0.012), Vector3(x1, y1 + 0.1, z1 + 0.012), Vector3(x1, y1, z1 + 0.012), Vector3(x0, y0, z0 + 0.012)],
					[Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK], [gold, gold, gold, gold])
			b.blob(Vector3(0, 2.75, 0.17), Vector3(0.2, 0.2, 0.035), Color("#fff0c8"), 12, 6)
			return b.mesh(0.45)
		"stand":
			# a stretch of the arena's seating, its front towards +z: a wall, three stone tiers full of onlookers,
			# and an arcaded back wall under a coloured parapet
			var width := 7.1
			var wall := Color("#b8a890")
			b.box(Vector3(0, 0.6, 1.35), Vector3(width, 1.2, 0.3), wall)
			b.box(Vector3(0, 1.26, 1.35), Vector3(width, 0.14, 0.44), stone.lightened(0.1))
			var shirts := [Color("#e0564a"), Color("#4a86d8"), Color("#e8c04a"), Color("#56a86a"), Color("#b070c8"), Color("#f0e8d8"), Color("#e88a50")]
			var skins := [Color("#f0c098"), Color("#c88a5c"), Color("#8a5a3c"), Color("#e0a878")]
			for tier in 3:
				var y := 1.0 + tier * 0.65
				var z := 0.75 - tier * 0.85
				b.box(Vector3(0, y / 2.0, z), Vector3(width, y, 0.85), stone.darkened(0.06 * tier))
				for i in 8:
					if rng.randf() < 0.12:
						continue
					var at := Vector3(-width / 2.0 + 0.5 + i * 0.87 + rng.randf_range(-0.16, 0.16), y, z + rng.randf_range(-0.1, 0.12))
					var shirt: Color = shirts[rng.randi_range(0, shirts.size() - 1)]
					b.blob(at + Vector3(0, 0.28, 0), Vector3(0.22, 0.32, 0.18), shirt, 8, 5)
					b.blob(at + Vector3(0, 0.72, 0), Vector3(0.155, 0.165, 0.155), skins[rng.randi_range(0, skins.size() - 1)], 8, 5)
					b.blob(at + Vector3(0, 0.82, -0.03), Vector3(0.17, 0.12, 0.17), Color("#5a3a28").lerp(shirt, 0.2 if i % 3 == 0 else 0.0), 8, 4)
					if rng.randf() < 0.3:
						for s in [-1.0, 1.0]:
							b.tube([at + Vector3(s * 0.17, 0.4, 0), at + Vector3(s * 0.34, 0.86, 0.02)], [0.06, 0.05], [shirt, shirt], 5)
			b.box(Vector3(0, 2.35, -1.55), Vector3(width, 4.7, 0.35), wall.darkened(0.12))
			for i in 4:
				var x := -width / 2.0 + 0.9 + i * 1.77
				b.box(Vector3(x, 3.45, -1.34), Vector3(0.95, 1.1, 0.06), Color("#4a3e56"))
				b.blob(Vector3(x, 4.0, -1.37), Vector3(0.475, 0.42, 0.05), Color("#4a3e56"), 14, 8)
				b.box(Vector3(x - 0.885, 3.2, -1.28), Vector3(0.3, 2.3, 0.22), stone)
			b.box(Vector3(0, 4.75, -1.45), Vector3(width, 0.24, 0.62), stone.lightened(0.08))
			var trim: Color = [Color("#c8344a"), Color("#3468c0")][v % 2]
			for i in 6:
				var x := -width / 2.0 + 0.6 + i * 1.18
				b.face([Vector3(x - 0.45, 4.63, -1.12), Vector3(x + 0.45, 4.63, -1.12), Vector3(x, 3.95, -1.1)], trim if i % 2 == 0 else gold, Vector3(x, 4.4, -2.0))
			b.tube([Vector3(width / 2.0, 4.8, -1.45), Vector3(width / 2.0, 6.4, -1.45)], [0.07, 0.05], [Color("#6a4630"), Color("#6a4630")], 6)
			b.face([Vector3(width / 2.0, 6.35, -1.45), Vector3(width / 2.0 - 1.1, 6.05, -1.45), Vector3(width / 2.0, 5.65, -1.45)], trim, Vector3(0, 6.0, -3.0))
			return b.mesh()
		"crystals":
			var hue: Color = [Color("#8ae0ff"), Color("#c8a0ff"), Color("#ffb878")][v % 3]
			var glow := Builder.new()
			for i in 6:
				var a := TAU * i / 6.0 + rng.randf()
				var at := Vector3(cos(a), 0, sin(a)) * (0.0 if i == 0 else 0.34)
				var h := 1.3 if i == 0 else rng.randf_range(0.35, 0.8)
				var tip := at * 1.8 + Vector3(0, h, 0)
				glow.tube([at, at.lerp(tip, 0.75), tip], [0.16 if i == 0 else 0.09, 0.13 if i == 0 else 0.075, 0.004],
					[hue.darkened(0.6), hue.darkened(0.25), hue.lightened(0.3)], 6)
			b.mesa(Vector3.ZERO, 0.6, 0.22, 2, _strata("grey"), 5 + v)
			return b.mesh(0.95, null, glow, glow_material())
		"rubble":
			var strata := _strata("grey")
			for i in 6:
				var at := Vector3(rng.randf_range(-0.8, 0.8), 0.14, rng.randf_range(-0.6, 0.6))
				b.box(at, Vector3(rng.randf_range(0.25, 0.6), rng.randf_range(0.18, 0.32), rng.randf_range(0.2, 0.45)), strata[i % 3])
			b.box(Vector3(0.1, 0.42, 0), Vector3(0.55, 0.24, 0.35), strata[1])
			return b.mesh(1.1)
		"pilaster":
			# a buttress against a hall's wall with a half arch either side, its front towards +z
			var dim := Color("#6a6276")
			b.box(Vector3(0, 0.35, 0), Vector3(1.7, 0.7, 1.3), dim.darkened(0.15))
			b.box(Vector3(0, 4.2, -0.15), Vector3(1.15, 7.0, 0.85), dim)
			b.box(Vector3(0, 7.75, -0.05), Vector3(1.55, 0.35, 1.15), dim.lightened(0.15))
			for s in [-1.0, 1.0]:
				var arch := []
				var radii := []
				var cols := []
				for i in 9:
					var a := PI / 2.0 * i / 8.0
					arch.append(Vector3(s * (3.4 - cos(a) * 2.9), 7.9 + sin(a) * 2.2, -0.25))
					radii.append(0.26)
					cols.append(dim.darkened(0.08 * (i % 2)))
				b.tube(arch, radii, cols, 6)
			b.box(Vector3(0, 5.4, 0.32), Vector3(0.72, 2.6, 0.06), [Color("#7a2a48"), Color("#2a4a7a")][v % 2])
			b.box(Vector3(0, 6.75, 0.36), Vector3(0.9, 0.12, 0.1), gold.darkened(0.2))
			b.blob(Vector3(0, 5.6, 0.37), Vector3(0.2, 0.28, 0.03), gold, 12, 6)
			return b.mesh(1.3)
	push_error("unknown stage prop " + kind)
	return b.mesh()


# ================================================================ dressing
static func _add(batches: Dictionary, key: String, at: Vector3, yaw: float, scale: float) -> void:
	if not batches.has(key):
		batches[key] = []
	batches[key].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), at))


static func _on_arc(angle: float, radius: float) -> Vector3:
	return CENTER + Vector3(cos(angle), 0, sin(angle)) * radius


static func _flush(battle: Node3D, batches: Dictionary) -> void:
	for key in batches:
		battle._multimesh(mesh(key), batches[key])


## Flat litter across the open floor, clear of both rings, so the near ground is never one plain sheet.
static func _litter(battle: Node3D, batches: Dictionary, rng: RandomNumberGenerator, keys: Array, count: int, size := 1.0) -> void:
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 6:
		tries += 1
		var a := rng.randf() * TAU
		var at := _on_arc(a, sqrt(rng.randf()) * 17.0)
		if at.distance_to(battle.ALLY_CENTER) < 4.6 or at.distance_to(battle.FOE_CENTER) < 4.6:
			continue
		var key: String = keys[rng.randi_range(0, keys.size() - 1)]
		_add(batches, key, at, rng.randf() * TAU, rng.randf_range(0.7, 1.15) * size)
		placed += 1


## A desert land's whole stage: buttes on the horizon, stands of cacti and rock, and dry litter between.
static func dress_arid(battle: Node3D, rng: RandomNumberGenerator) -> void:
	var land := String(battle.biome["id"])
	var batches := {}
	var fishing: bool = battle.cfg.get("fishing", false)
	var tuft := "tuft/0/" + land
	var pebbles := "pebbles/0/" + land
	for i in 10:
		var angle := TAU * (i + 0.5) / 10.0 + rng.randf_range(-0.12, 0.12)
		if fishing and sin(angle) < 0.2:
			continue
		_add(batches, "butte/%d/%s" % [i % 3, land], _on_arc(angle, rng.randf_range(24.0, 26.5)), rng.randf_range(-0.5, 0.5) - angle - PI / 2.0,
			rng.randf_range(0.8, 1.25))
	if not fishing:
		# set pieces round the stage, the tall ones behind the far ring
		for i in 16:
			var angle := TAU * (i + rng.randf_range(-0.2, 0.2)) / 16.0
			var behind := sin(angle) < 0.15
			var radius := rng.randf_range(STAGE_CLEAR + 0.4, 15.0) if behind else rng.randf_range(13.0, 17.0)
			var at := _on_arc(angle, radius)
			var side := Vector3(cos(angle + PI / 2.0), 0, sin(angle + PI / 2.0))
			var out := Vector3(cos(angle), 0, sin(angle))
			match i % 4:
				0:
					_add(batches, "saguaro/%d" % (i / 4 % 3), at, rng.randf_range(-0.6, 0.6), rng.randf_range(0.85, 1.15))
					_add(batches, "agave/%d" % (i % 2), at + side * 1.4, rng.randf() * TAU, rng.randf_range(0.7, 1.0))
				1:
					_add(batches, "boulder/%d/%s" % [i % 2, land], at + out * 0.8, rng.randf() * TAU, rng.randf_range(0.8, 1.3))
					_add(batches, "pear/0", at + side * 1.6 - out * 0.3, rng.randf_range(-0.8, 0.8), rng.randf_range(0.8, 1.15))
				2:
					_add(batches, "wheel/0" if land == "western" or i == 6 else "brush/0", at, rng.randf_range(-0.8, 0.8), rng.randf_range(0.9, 1.2))
					_add(batches, "skull/0", at - out * 0.9 + side * 0.8, rng.randf_range(-1.0, 1.0), rng.randf_range(0.9, 1.2))
				3:
					_add(batches, "agave/%d" % (i / 4 % 2), at, rng.randf() * TAU, rng.randf_range(1.0, 1.35))
					_add(batches, "brush/0", at + side * 1.5 + out, rng.randf() * TAU, rng.randf_range(0.8, 1.2))
			for j in 4:
				_add(batches, tuft, at + side * rng.randf_range(-2.0, 2.0) + out * rng.randf_range(-1.0, 1.4), rng.randf() * TAU, rng.randf_range(0.7, 1.2))
		# the further ground
		for i in 34:
			var angle := TAU * (i + rng.randf_range(-0.4, 0.4)) / 34.0
			var at := _on_arc(angle, rng.randf_range(17.0, 23.0))
			var keys := ["saguaro/%d" % (i % 3), "boulder/%d/%s" % [i % 2, land], "brush/0", "pear/0", "agave/0"]
			var key: String = keys[(i * 3 + rng.randi_range(0, 1)) % keys.size()]
			_add(batches, key, at, rng.randf_range(-1.0, 1.0), rng.randf_range(0.75, 1.15))
			_add(batches, pebbles, at + Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5)), rng.randf() * TAU, 1.0)
		_litter(battle, batches, rng, [pebbles, pebbles, tuft], 58)
	_flush(battle, batches)


## A fishing spot: reed beds along the shore beside the dock and lily pads out on the water, clear of the beasts.
static func dress_fishing(battle: Node3D, rng: RandomNumberGenerator) -> void:
	var batches := {}
	var f: Vector3 = battle._toward("ally")
	var side := Vector3(-f.z, 0, f.x)
	var shore: Vector3 = battle.ALLY_CENTER - f * 4.0
	for s in [-1.0, 1.0]:
		for i in 7:
			var at: Vector3 = shore + side * s * (4.6 + i * 1.7 + rng.randf_range(-0.5, 0.5)) + f * rng.randf_range(-0.2, 0.9)
			_add(batches, "reeds/0", at + Vector3(0, -0.2, 0), rng.randf() * TAU, rng.randf_range(0.8, 1.2))
			if i % 2 == 0:
				var up: Vector3 = at - f * rng.randf_range(1.6, 3.0)
				_add(batches, "flowers/%d" % (i % 4), Vector3(up.x, 0, up.z), rng.randf() * TAU, 1.0)
				_add(batches, "pebbles/0/grey", Vector3(up.x, 0, up.z) + side * s * 1.2, rng.randf() * TAU, 1.0)
	for i in 14:
		var at: Vector3 = battle.FOE_CENTER + side * (4.0 + rng.randf() * 7.0) * (1.0 if i % 2 == 0 else -1.0) + f * rng.randf_range(-3.0, 6.0)
		_add(batches, "lily/%d" % (i % 3), Vector3(at.x, -0.13, at.z), rng.randf() * TAU, rng.randf_range(0.8, 1.3))
	_flush(battle, batches)


## Extra detail over a green land's trees and bushes: flower patches, ferns, fallen logs, mushrooms and grass.
static func dress_green(battle: Node3D, rng: RandomNumberGenerator) -> void:
	var batches := {}
	var land := String(battle.biome["id"])
	var shore: bool = land in ["coast", "quarter", "island", "river", "reef"]
	# scorched, gloomy and worked ground grows no flowers
	if land in ["volcano", "moor", "steampunk"]:
		_dress_bare(battle, rng, land)
		return
	for i in 26:
		var angle := TAU * (i + rng.randf_range(-0.35, 0.35)) / 26.0
		var at := _on_arc(angle, rng.randf_range(STAGE_CLEAR, 19.0))
		if shore and at.z < -15.0:
			continue
		match i % 5:
			0:
				_add(batches, "log/0" if i % 2 == 0 else "boulder/%d/grey" % (i % 2), at, rng.randf() * TAU, rng.randf_range(0.8, 1.15))
				_add(batches, "mushrooms/%d" % (i % 2), at + Vector3(rng.randf_range(-1.2, 1.2), 0, 1.0), rng.randf() * TAU, 1.1)
			1, 3:
				_add(batches, "fern/0", at, rng.randf() * TAU, rng.randf_range(0.8, 1.3))
			_:
				_add(batches, "tuft/0/green", at, rng.randf() * TAU, rng.randf_range(1.0, 1.5))
		for j in 3:
			_add(batches, "flowers/%d" % ((i + j / 2) % 4), at + Vector3(rng.randf_range(-2.0, 2.0), 0, rng.randf_range(-1.6, 1.6)),
				rng.randf() * TAU, rng.randf_range(0.8, 1.2))
	_litter(battle, batches, rng, ["tuft/0/green", "tuft/0/green", "flowers/0", "flowers/1", "flowers/2", "pebbles/0/grey"], 46, 0.75)
	_flush(battle, batches)


static func _dress_bare(battle: Node3D, rng: RandomNumberGenerator, land: String) -> void:
	var batches := {}
	var keys: Array = {
		"volcano": ["crystals/2", "rubble/0", "boulder/0/grey", "brush/0", "crystals/2"],
		"moor": ["mushrooms/0", "brush/0", "log/0", "tuft/0/western", "boulder/1/grey"],
		"steampunk": ["rubble/0", "brazier/0", "boulder/1/grey", "tuft/0/green", "column/1"]}[land]
	for i in 26:
		var angle := TAU * (i + rng.randf_range(-0.35, 0.35)) / 26.0
		var at := _on_arc(angle, rng.randf_range(STAGE_CLEAR + 0.4, 19.0))
		_add(batches, keys[i % keys.size()], at, rng.randf() * TAU, rng.randf_range(0.8, 1.2))
		_add(batches, "pebbles/0/grey", at + Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5)), rng.randf() * TAU, 1.0)
	_litter(battle, batches, rng, ["pebbles/0/grey"], 46, 0.8)
	_flush(battle, batches)


## An arena: stands full of onlookers all round, columns, banners and braziers about the fighting floor.
static func dress_arena(battle: Node3D, rng: RandomNumberGenerator) -> void:
	var batches := {}
	for i in 22:
		var angle := TAU * (i + 0.5) / 22.0
		_add(batches, "stand/%d" % (i % 4), _on_arc(angle, 25.4), -angle - PI / 2.0, 1.0)
	for i in 12:
		var angle := TAU * (i + 0.5) / 12.0
		var behind := sin(angle) < 0.15
		var at := _on_arc(angle, 12.0 if behind else 15.0)
		_add(batches, "column/%d" % (1 if i % 4 == 1 else 0), at, rng.randf_range(-0.2, 0.2), 1.0)
		var between := angle + TAU / 24.0
		if i % 2 == 0:
			_add(batches, "banner/%d" % (i / 2 % 4), _on_arc(between, 13.2), -between - PI / 2.0, 1.1)
		else:
			_add(batches, "brazier/0", _on_arc(between, 11.6 if sin(between) < 0.15 else 14.0), rng.randf() * TAU, 1.05)
	for i in 20:
		var angle := TAU * (i + 0.5) / 20.0
		_add(batches, "banner/%d" % (i % 2), _on_arc(angle, 22.8), -angle - PI / 2.0, 1.25)
	_litter(battle, batches, rng, ["pebbles/0/grey", "pebbles/0/grey", "tuft/0/green"], 30, 0.7)
	_flush(battle, batches)


## A hall or temple: arched buttresses along its walls, crystal clusters, braziers and fallen stone.
static func dress_hall(battle: Node3D, rng: RandomNumberGenerator) -> void:
	var batches := {}
	for i in 7:
		var x := -18.0 + i * 6.0
		_add(batches, "pilaster/%d" % (i % 2), Vector3(x, 0, -20.9), 0.0, 1.0)
		_add(batches, "pilaster/%d" % (i % 2), Vector3(x, 0, 23.9), PI, 1.0)
		var z := -16.5 + i * 6.0
		_add(batches, "pilaster/%d" % ((i + 1) % 2), Vector3(-22.9, 0, z), PI / 2.0, 1.0)
		_add(batches, "pilaster/%d" % ((i + 1) % 2), Vector3(22.9, 0, z), -PI / 2.0, 1.0)
	for i in 14:
		var angle := TAU * (i + rng.randf_range(-0.2, 0.2)) / 14.0
		var at := _on_arc(angle, rng.randf_range(12.0, 17.0) if sin(angle) > 0.15 else rng.randf_range(STAGE_CLEAR + 0.4, 15.0))
		var key: String = ["crystals/%d" % (i % 3), "rubble/0", "brazier/0", "column/1"][i % 4]
		_add(batches, key, at, rng.randf() * TAU, rng.randf_range(0.85, 1.15))
		_add(batches, "pebbles/0/grey", at + Vector3(rng.randf_range(-1.4, 1.4), 0, rng.randf_range(-1.4, 1.4)), rng.randf() * TAU, 1.0)
	_litter(battle, batches, rng, ["pebbles/0/grey"], 40, 0.8)
	_flush(battle, batches)
