extends RefCounted
## What is laid over Cocoon Cove's kit houses (cove_buildings.gd): a Caribbean harbour village after Popeye Village in
## Malta. The detail is in the textures (clapboard, shingles, tin, stone, brick); the geometry here is only what gives
## a shape: painted boards on the roof edges, ridge caps, a stone footing, a chimney, a little roof over a door and
## lanterns. Read off the warped kit mesh, so it follows each roof and wall. World units, one surface per material.

const CLAY_NAME := "Cove roof clay"
const Shade = preload("res://scripts/gfx/cove_detail.gdshader")
const RoofShade = preload("res://scripts/gfx/cove_roof.gdshader")
const TEX := "res://assets/exteriors/cove_detail/"
## surface name: [texture, repeats per unit, bump, roughness, glow]
const SURFACES := {
	"detail_trim": ["grain", 0.8, 0.3, 0.8, 0.0],
	"detail_stone": ["ashlar", 1.3, 1.0, 0.95, 0.0],
	"detail_brick": ["brick", 1.6, 0.9, 0.95, 0.0],
	"detail_wood": ["wood", 0.9, 0.8, 0.9, 0.0],
	"detail_iron": ["grain", 1.0, 0.2, 0.5, 0.0],
	"detail_glow": ["grain", 1.0, 0.0, 0.3, 1.6],
}
## Each house's roof and the paint on its window frames and roof edges, by its wall paint.
const ROOF := {"red": Color("#6d5d56"), "butter": Color("#ad4b37"), "sage": Color("#a14533"), "coral": Color("#ab4a38"),
	"sky": Color("#76625a"), "rose": Color("#9e4636"), "lavender": Color("#6b4d3d"), "shrine": Color("#ab4a38")}
const TRIM := {"red": Color("#f1e7cc")}
const TRIM_RED := Color("#9c2f27")

static var _materials := {}
static var _roofs := {}


static func trim(paint: String) -> Color:
	return TRIM.get(paint, TRIM_RED)


## The roof shader's material: shingles in the house's roof paint (or `tin` for the dock shacks), over the kit's
## palette `atlas` where the roof surface is coloured from one.
static func roof_material(paint: String, atlas: Texture2D = null, tin := false) -> ShaderMaterial:
	var key := [paint, atlas, tin]
	if not _roofs.has(key):
		var mat := ShaderMaterial.new()
		mat.resource_name = "Cove roof tin" if tin else "Cove roof shingles"
		mat.shader = RoofShade
		mat.set_shader_parameter("use_atlas", atlas != null)
		if atlas != null:
			mat.set_shader_parameter("atlas", atlas)
		var finish := "tin" if tin else "shingle"
		mat.set_shader_parameter("albedo_tex", load(TEX + finish + ".png"))
		mat.set_shader_parameter("normal_tex", load(TEX + finish + "_n.png"))
		mat.set_shader_parameter("clay", Color(0.93, 0.93, 0.93) if tin else ROOF.get(paint, ROOF["coral"]))
		_roofs[key] = mat
	return _roofs[key]


static func material(surface: String) -> ShaderMaterial:
	if not _materials.has(surface):
		var s: Array = SURFACES[surface]
		var mat := ShaderMaterial.new()
		mat.resource_name = surface
		mat.shader = Shade
		mat.set_shader_parameter("albedo_tex", load(TEX + s[0] + ".png"))
		mat.set_shader_parameter("normal_tex", load(TEX + s[0] + "_n.png"))
		mat.set_shader_parameter("uv_scale", s[1])
		mat.set_shader_parameter("bump", s[2])
		mat.set_shader_parameter("rough", s[3])
		mat.set_shader_parameter("glow", s[4])
		_materials[surface] = mat
	return _materials[surface]


## Gathers triangles by surface.
class Batch:
	var data := {}

	func _of(surface: String) -> Array:
		if not data.has(surface):
			data[surface] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
		return data[surface]

	## A triangle facing `out` (any winding given), with one normal per corner when `normals` is given.
	func tri(surface: String, a: Vector3, b: Vector3, c: Vector3, out: Vector3, colour: Color, normals: Array = []) -> void:
		var cross := (c - a).cross(b - a)
		if cross.length_squared() < 1e-12:
			return
		var flat := cross.normalized()
		if flat.dot(out) < 0.0:
			var swap := b
			b = c
			c = swap
			flat = -flat
			if not normals.is_empty():
				normals = [normals[0], normals[2], normals[1]]
		var d := _of(surface)
		var points := [a, b, c]
		for i in 3:
			d[0].append(points[i])
			d[1].append(flat if normals.is_empty() else normals[i])
			d[2].append(colour)

	func quad(surface: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, colour: Color) -> void:
		tri(surface, a, b, c, out, colour)
		tri(surface, a, c, d, out, colour)

	## A box along the axes of `basis`, its edges chamfered by `bevel` on the faces that look outwards.
	func box(surface: String, centre: Vector3, size: Vector3, colour: Color, basis := Basis.IDENTITY, bevel := 0.015) -> void:
		var h := size / 2.0
		var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.6)
		for axis in 3:
			for sign_ in [-1.0, 1.0]:
				var u := (axis + 1) % 3
				var v := (axis + 2) % 3
				var corners := []
				var rim := []
				for p in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var inner := Vector3.ZERO
					inner[axis] = sign_ * h[axis]
					inner[u] = p.x * (h[u] - b)
					inner[v] = p.y * (h[v] - b)
					var outer := inner
					outer[axis] = sign_ * (h[axis] - b)
					outer[u] = p.x * h[u]
					outer[v] = p.y * h[v]
					corners.append(centre + basis * inner)
					rim.append(centre + basis * outer)
				var out := Vector3.ZERO
				out[axis] = sign_
				out = basis * out
				quad(surface, corners[0], corners[1], corners[2], corners[3], out, colour)
				for i in 4:
					var j := (i + 1) % 4
					var side: Vector3 = (corners[i] + corners[j]) / 2.0 - (centre + out * h[axis])
					quad(surface, corners[i], corners[j], rim[j], rim[i], (out + side.normalized()).normalized(), colour)

	## A soft round clump (leaves, flower heads).
	func blob(surface: String, centre: Vector3, radii: Vector3, colour: Color, sides := 8, rings := 4) -> void:
		var at := func(i: int, j: int) -> Vector3:
			var a := TAU * i / sides
			var b := PI * j / rings - PI / 2.0
			return Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b))
		for i in sides:
			for j in rings:
				var n := [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
				var p := n.map(func(v: Vector3) -> Vector3: return centre + v * radii)
				var out: Vector3 = n[0] + n[1] + n[2] + n[3]
				tri(surface, p[0], p[1], p[2], out, colour, [n[0], n[1], n[2]])
				tri(surface, p[0], p[2], p[3], out, colour, [n[0], n[2], n[3]])

	## A rounded tube from `a` to `b`.
	func tube(surface: String, a: Vector3, b: Vector3, radius: float, colour: Color, sides := 7, cap := true) -> void:
		var along := (b - a).normalized()
		var x := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
		var y := along.cross(x)
		for i in sides:
			var n0 := x * cos(TAU * i / sides) + y * sin(TAU * i / sides)
			var n1 := x * cos(TAU * (i + 1) / sides) + y * sin(TAU * (i + 1) / sides)
			var out := (n0 + n1).normalized()
			tri(surface, a + n0 * radius, b + n0 * radius, b + n1 * radius, out, colour, [n0, n0, n1])
			tri(surface, a + n0 * radius, b + n1 * radius, a + n1 * radius, out, colour, [n0, n1, n1])
			if cap:
				tri(surface, a, a + n0 * radius, a + n1 * radius, -along, colour)
				tri(surface, b, b + n0 * radius, b + n1 * radius, along, colour)

	func mesh() -> ArrayMesh:
		var out := ArrayMesh.new()
		for surface in data:
			if data[surface][0].is_empty():
				continue
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = data[surface][0]
			arr[Mesh.ARRAY_NORMAL] = data[surface][1]
			arr[Mesh.ARRAY_COLOR] = data[surface][2]
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			out.surface_set_name(out.get_surface_count() - 1, surface)
		return out


## The kit's triangles in the building's units, each with its kind: "wall", "roof", "wood", "door" or "other".
class Shell:
	var tris := PackedVector3Array()
	var kinds := PackedStringArray()

	## The first thing met by a segment: [distance, kind], or [] for nothing.
	func hit(from: Vector3, to: Vector3) -> Array:
		var near := INF
		var kind := ""
		var lo := from.min(to)
		var hi := from.max(to)
		for t in kinds.size():
			var a := tris[t * 3]
			var b := tris[t * 3 + 1]
			var c := tris[t * 3 + 2]
			var tlo := a.min(b).min(c)
			var thi := a.max(b).max(c)
			if thi.x < lo.x or tlo.x > hi.x or thi.y < lo.y or tlo.y > hi.y or thi.z < lo.z or tlo.z > hi.z:
				continue
			var at = Geometry3D.segment_intersects_triangle(from, to, a, b, c)
			if at != null and from.distance_to(at) < near:
				near = from.distance_to(at)
				kind = kinds[t]
		return [] if kind == "" else [near, kind]

	## Whether there is wall (or timber on it) at `p`, facing `n`, with nothing standing further out than `proud`.
	func open(p: Vector3, n: Vector3, proud := 0.2) -> bool:
		var got := hit(p + n * 0.6, p - n * 0.3)
		return not got.is_empty() and got[1] in ["wall", "wood"] and got[0] > 0.6 - proud and got[0] < 0.75


static func _shell(mesh: Mesh, xf: Transform3D, hut: bool) -> Shell:
	var shell := Shell.new()
	for si in mesh.get_surface_count():
		var mat := mesh.surface_get_material(si)
		var std := mat as StandardMaterial3D
		var arr := mesh.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx = arr[Mesh.ARRAY_INDEX]
		if idx == null or (idx as PackedInt32Array).is_empty():
			idx = PackedInt32Array(range(vs.size()))
		var atlas: Image = null
		if std != null and std.resource_name == "" and std.albedo_texture != null:
			atlas = std.albedo_texture.get_image()
			if atlas.is_compressed():
				atlas.decompress()
		for t in range(0, idx.size() - 2, 3):
			var a: Vector3 = xf * vs[idx[t]]
			var b: Vector3 = xf * vs[idx[t + 1]]
			var c: Vector3 = xf * vs[idx[t + 2]]
			var n := (c - a).cross(b - a).normalized()
			var kind := "other"
			var name := "" if mat == null else mat.resource_name
			if name == "cove_stucco":
				kind = "wall"
			elif name == "door":
				kind = "door"
			elif name == "Cove painted wood":
				kind = "wood"
				if hut and n.y > 0.3 and (a.y + b.y + c.y) / 3.0 > 2.2:
					kind = "roof"
			elif name == CLAY_NAME:
				kind = "roof"
			elif std != null and name == "":
				var colour := std.albedo_color
				if atlas != null:
					var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
					var at := ((uv[idx[t]] + uv[idx[t + 1]] + uv[idx[t + 2]]) / 3.0).posmod(1.0)
					colour = atlas.get_pixel(int(at.x * (atlas.get_width() - 1)), int(at.y * (atlas.get_height() - 1)))
				if colour.r > maxf(colour.g, colour.b) * 1.35:
					kind = "roof"
			shell.tris.append_array([a, b, c])
			shell.kinds.append(kind)
	return shell


## Everything for one house: `door` is the foot of the front door's middle on its wall; the rest say what kind.
static func make(mesh: Mesh, xf: Transform3D, door: Vector3, key: String, hut: bool, temple: bool, shop: bool,
		porch: bool, paint: String) -> ArrayMesh:
	var shell := _shell(mesh, xf, hut)
	var batch := Batch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key + paint)
	var planes := _roof_planes(shell)
	# the kit's one flat roof (the apothecary's) gets a low hip of its own
	var flat := _flat_roof(shell)
	if flat.size != Vector3.ZERO:
		planes.append_array(_hip(batch, flat))
	if hut:
		# corrugated sheets just over the shack's roof boards
		for plane in planes:
			for t in plane["world"]:
				var lift: Vector3 = plane["n"] * 0.01
				batch.tri("detail_tinroof", t[0] + lift, t[1] + lift, t[2] + lift, plane["n"], Color.WHITE)
	_roof_edges(batch, shell, planes, hut, temple, trim(paint))
	if not hut:
		_footings(batch, shell, door, rng)
		if not temple:
			_chimney(batch, planes)
	if not temple:
		_door_dressing(batch, shell, door, shop or porch or hut, porch, trim(paint))
	if not hut and not temple:
		_window_dressing(batch, mesh.get_meta("windows", []), xf, door, paint, not shop and not porch, rng)
	return batch.mesh()


## What makes the front windows homely: tied curtains behind the glazing bars, a planted box under each, painted
## shutters upstairs, and on a house with an upstairs window over its door, a little balcony there.
static func _window_dressing(batch: Batch, windows: Array, xf: Transform3D, door: Vector3, paint: String, home: bool,
		rng: RandomNumberGenerator) -> void:
	var scale := xf.basis.get_scale().x
	var accent := trim(paint)
	var shutter: Color = accent if paint in ["red", "sage"] else Color("#3d7f86")
	var cloth := Color("#f3e2bc")
	var blooms := [Color("#d8243f"), Color("#f2a900"), Color("#fff4e0"), Color("#b4328f")]
	for window in windows:
		if (window["n"] as Vector3).z < 0.7:
			continue
		var c: Vector3 = xf * (window["p"] as Vector3)
		var w: float = window["w"] * scale
		var h: float = window["h"] * scale
		# the door's own little light takes none
		if c.y < 2.0 and absf(c.x - door.x) < 0.6:
			continue
		var pane := c.z + 0.125 * scale
		for side in [-1.0, 1.0]:
			var x: float = c.x + side * w / 2.0
			batch.tri("detail_trim", Vector3(x, c.y + h / 2.0, pane), Vector3(x - side * w * 0.36, c.y + h / 2.0, pane),
				Vector3(x, c.y - h * 0.2, pane), Vector3.BACK, cloth)
		var upstairs := c.y > 3.0
		if upstairs:
			var sw := w * 0.34
			for side in [-1.0, 1.0]:
				var at := Vector3(c.x + side * (w / 2.0 + 0.15 + sw / 2.0), c.y, c.z + 0.04)
				if home and absf(c.x - door.x) < 0.2:
					continue
				batch.box("detail_trim", at, Vector3(sw, h + 0.12, 0.05), shutter)
				for i in 4:
					batch.box("detail_trim", at + Vector3(0, (i - 1.5) * h / 4.4, 0.035), Vector3(sw - 0.08, 0.05, 0.025), shutter.lightened(0.14))
		if home and upstairs and absf(c.x - door.x) < 0.2:
			_balcony(batch, Vector3(c.x, c.y - h / 2.0 - 0.16, c.z), w + 0.6, accent, rng, blooms)
			continue
		var box := Vector3(c.x, c.y - h / 2.0 - 0.26, c.z + 0.16)
		batch.box("detail_trim", box, Vector3(w + 0.14, 0.17, 0.2), Color("#8a4a30"), Basis.IDENTITY, 0.03)
		_plants(batch, box + Vector3(0, 0.12, 0), w + 0.04, rng, blooms)


## Leaves and flower heads along a box's soil.
static func _plants(batch: Batch, centre: Vector3, width: float, rng: RandomNumberGenerator, blooms: Array) -> void:
	var count := maxi(3, int(width / 0.14))
	var first := rng.randi() % blooms.size()
	for i in count:
		var p := centre + Vector3((float(i) / (count - 1) - 0.5) * (width - 0.14), rng.randf_range(-0.02, 0.02), rng.randf_range(-0.02, 0.04))
		batch.blob("detail_trim", p, Vector3(0.12, 0.1, 0.11), Color("#2f7a26").darkened(rng.randf() * 0.2))
		batch.blob("detail_trim", p + Vector3(rng.randf_range(-0.04, 0.04), 0.09, 0.07), Vector3.ONE * 0.062, blooms[(first + i % 2) % blooms.size()])


static func _balcony(batch: Batch, at: Vector3, width: float, paint: Color, rng: RandomNumberGenerator, blooms: Array) -> void:
	var depth := 0.45
	var front := at.z + depth
	batch.box("detail_wood", at + Vector3(0, -0.04, depth / 2.0), Vector3(width, 0.09, depth), Color("#c9956a"))
	for side in [-1.0, 1.0]:
		var x: float = at.x + side * (width / 2.0 - 0.09)
		batch.tube("detail_trim", Vector3(x, at.y - 0.36, at.z), Vector3(x, at.y - 0.08, front - 0.08), 0.035, paint)
		batch.tube("detail_trim", Vector3(at.x + side * width / 2.0, at.y + 0.44, at.z), Vector3(at.x + side * width / 2.0, at.y + 0.44, front), 0.035, paint)
	var posts := int(width / 0.17)
	for i in posts + 1:
		var x := at.x - width / 2.0 + width * i / posts
		batch.tube("detail_trim", Vector3(x, at.y, front), Vector3(x, at.y + 0.42, front), 0.028, Color("#f1e7cc"))
	batch.tube("detail_trim", Vector3(at.x - width / 2.0 - 0.03, at.y + 0.45, front), Vector3(at.x + width / 2.0 + 0.03, at.y + 0.45, front), 0.045, paint)
	for side in [-1.0, 1.0]:
		var pot := Vector3(at.x + side * (width / 2.0 - 0.18), at.y + 0.09, at.z + depth * 0.55)
		batch.box("detail_brick", pot, Vector3(0.2, 0.17, 0.2), Color("#c9714a"), Basis.IDENTITY, 0.04)
		_plants(batch, pot + Vector3(0, 0.12, 0), 0.26, rng, blooms)


## Whether the kit's own roof already stands over the edge from `a` to `b` (ridge tiles of its own), which a cap laid
## there would be buried in and poke through.
static func _covered(shell: Shell, a: Vector3, b: Vector3) -> bool:
	var hits := 0
	for i in 5:
		var p := a.lerp(b, (i + 0.5) / 5.0)
		var got := shell.hit(p + Vector3.UP * 0.6, p + Vector3.UP * 0.04)
		if not got.is_empty() and got[1] == "roof":
			hits += 1
	return hits >= 3


## Painted boards along the eaves and gable edges, rounded caps over the ridges and hips that have no tiles of their own.
static func _roof_edges(batch: Batch, shell: Shell, planes: Array, hut: bool, temple: bool, paint: Color) -> void:
	var edges := {}
	for index in planes.size():
		var own := {}
		for tri in planes[index]["world"]:
			for i in 3:
				var a: Vector3 = tri[i]
				var b: Vector3 = tri[(i + 1) % 3]
				var ka := a.snappedf(0.02)
				var kb := b.snappedf(0.02)
				var key := [ka, kb] if str(ka) < str(kb) else [kb, ka]
				own[key] = [a, b, 1 + (own[key][2] if own.has(key) else 0)]
		for key in own:
			if own[key][2] == 1:
				if not edges.has(key):
					edges[key] = []
				edges[key].append([index, own[key][0], own[key][1]])
	var board := Color("#e9d9a4") if temple else paint
	var cap: Color = Color("#8c7f78") if hut else Color("#8f3f31")
	for key in edges:
		var owners: Array = edges[key]
		var a: Vector3 = owners[0][1]
		var b: Vector3 = owners[0][2]
		var length := a.distance_to(b)
		var plane: Dictionary = planes[owners[0][0]]
		# little vents and dormer cheeks take no boards of their own
		if length < 0.25 or plane["area"] < 1.5:
			continue
		var mid := (a + b) / 2.0
		var v: Vector3 = plane["v"]
		var level := absf(a.y - b.y) < 0.05
		var x := (b - a).normalized()
		var basis := Basis(x, plane["n"], x.cross(plane["n"]).normalized())
		var from_middle: float = v.dot(mid - _middle(plane))
		if owners.size() > 1 or (level and from_middle < -0.05):
			if not _covered(shell, a, b):
				batch.tube("detail_trim", a + Vector3.UP * 0.05, b + Vector3.UP * 0.05, 0.09, cap)
		elif level and from_middle > 0.05:
			batch.box("detail_trim", mid + Vector3.DOWN * 0.05 + v * 0.02, Vector3(length + 0.04, 0.11, 0.07), board, basis)
		elif not level:
			batch.box("detail_trim", mid + plane["n"] * 0.02, Vector3(length + 0.08, 0.13, 0.09), board, basis)


## The roofs' flat faces, each as {n, u (along the eave), v (down the slope), o, tris: 2D, lo, hi}.
static func _roof_planes(shell: Shell) -> Array:
	var found := {}
	for t in shell.kinds.size():
		if shell.kinds[t] != "roof":
			continue
		var a := shell.tris[t * 3]
		var b := shell.tris[t * 3 + 1]
		var c := shell.tris[t * 3 + 2]
		var n := (c - a).cross(b - a).normalized()
		if n.y < 0.25 or n.y > 0.985:
			continue
		var key := [n.snappedf(0.08), snappedf(n.dot(a), 0.08)]
		if not found.has(key):
			found[key] = []
		found[key].append([a, b, c])
	var out := []
	for key in found:
		var plane := _plane(found[key])
		if plane["area"] > 0.25:
			out.append(plane)
	return out


static func _plane(tris: Array) -> Dictionary:
	var a: Vector3 = tris[0][0]
	var n: Vector3 = (tris[0][2] - a).cross(tris[0][1] - a).normalized()
	var u := Vector3.UP.cross(n).normalized()
	var v := u.cross(n).normalized()
	if v.y > 0.0:
		v = -v
		u = -u
	var flat := []
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var area := 0.0
	for tri in tris:
		var pts := PackedVector2Array()
		for p in tri:
			var q := Vector2(u.dot(p - a), v.dot(p - a))
			pts.append(q)
			lo = lo.min(q)
			hi = hi.max(q)
		area += absf((pts[1] - pts[0]).cross(pts[2] - pts[0])) / 2.0
		if Geometry2D.is_polygon_clockwise(pts):
			pts.reverse()
		flat.append(pts)
	return {"n": n, "u": u, "v": v, "o": a, "tris": flat, "lo": lo, "hi": hi, "area": area, "world": tris}


static func _at(plane: Dictionary, q: Vector2, lift: float) -> Vector3:
	return plane["o"] + plane["u"] * q.x + plane["v"] * q.y + plane["n"] * lift


static func _inside(plane: Dictionary, q: Vector2) -> bool:
	for tri in plane["tris"]:
		if Geometry2D.is_point_in_polygon(q, tri):
			return true
	return false


## The bounds of a flat roof, high up: empty where the house has none.
static func _flat_roof(shell: Shell) -> AABB:
	var box := AABB()
	var found := false
	var area := 0.0
	var top := -INF
	for t in shell.kinds.size():
		top = maxf(top, shell.tris[t * 3].y)
	for t in shell.kinds.size():
		var a := shell.tris[t * 3]
		var b := shell.tris[t * 3 + 1]
		var c := shell.tris[t * 3 + 2]
		var cross := (c - a).cross(b - a)
		if shell.kinds[t] != "roof" or cross.normalized().y < 0.985 or a.y < top - 0.25:
			continue
		if not found:
			box = AABB(a, Vector3.ZERO)
			found = true
		box = box.expand(a).expand(b).expand(c)
		area += cross.length() / 2.0
	return box if found and area > 4.0 else AABB()


## A low hip roof over `flat`'s top: its four faces, also returned as roof planes for their edges.
static func _hip(batch: Batch, flat: AABB) -> Array:
	var y := flat.end.y
	var lo := flat.position
	var hi := flat.end
	var rise := minf(flat.size.z * 0.42, 1.5)
	var inset := minf(flat.size.z, flat.size.x) * 0.5
	var mz := (lo.z + hi.z) / 2.0
	var c := [Vector3(lo.x, y, lo.z), Vector3(hi.x, y, lo.z), Vector3(hi.x, y, hi.z), Vector3(lo.x, y, hi.z)]
	var r0 := Vector3(lo.x + inset * 0.8, y + rise, mz)
	var r1 := Vector3(hi.x - inset * 0.8, y + rise, mz)
	var faces := [[[c[3], c[2], r1], [c[3], r1, r0]], [[c[1], c[0], r0], [c[1], r0, r1]], [[c[2], c[1], r1]], [[c[0], c[3], r0]]]
	var out := []
	for face in faces:
		var tris := []
		for t in face:
			var a: Vector3 = t[0]
			var b: Vector3 = t[1]
			var d: Vector3 = t[2]
			if (d - a).cross(b - a).y < 0.0:
				var swap := b
				b = d
				d = swap
			tris.append([a, b, d])
			batch.tri("detail_roof", a, b, d, Vector3.UP, Color.WHITE)
		out.append(_plane(tris))
	return out


static func _middle(plane: Dictionary) -> Vector3:
	var sum := Vector3.ZERO
	for tri in plane["world"]:
		sum += (tri[0] + tri[1] + tri[2]) / 3.0
	return sum / plane["world"].size()


## A low stone footing round every wall, open at the front door.
static func _footings(batch: Batch, shell: Shell, door: Vector3, rng: RandomNumberGenerator) -> void:
	var walls := {}
	for t in shell.kinds.size():
		if shell.kinds[t] != "wall":
			continue
		var a := shell.tris[t * 3]
		var b := shell.tris[t * 3 + 1]
		var c := shell.tris[t * 3 + 2]
		var n := (c - a).cross(b - a).normalized()
		if absf(n.y) > 0.05 or minf(a.y, minf(b.y, c.y)) > 0.15:
			continue
		var x := Vector3.UP.cross(n).normalized()
		var key := [n.snappedf(0.1), snappedf(n.dot(a), 0.05)]
		if not walls.has(key):
			walls[key] = [n, x, n.dot(a), []]
		var us := [x.dot(a), x.dot(b), x.dot(c)]
		walls[key][3].append(Vector2(us.min(), us.max()))
	for key in walls:
		var n: Vector3 = walls[key][0]
		var x: Vector3 = walls[key][1]
		var spans: Array = walls[key][3]
		spans.sort_custom(func(p, q): return p.x < q.x)
		var merged := []
		for s in spans:
			if not merged.is_empty() and s.x <= merged.back().y + 0.05:
				merged[-1].y = maxf(merged[-1].y, s.y)
			else:
				merged.append(s)
		var basis := Basis(x, Vector3.UP, n)
		for span in merged:
			# in short lengths, so the doorway and buried stretches can be left out
			var count := maxi(1, int(ceil((span.y - span.x) / 0.3)))
			var from := INF
			for i in count + 1:
				var clear := i < count
				if clear:
					var u := lerpf(span.x, span.y, (i + 0.5) / count)
					var p: Vector3 = n * walls[key][2] + x * u
					var probe := shell.hit(p + n * 0.5 + Vector3.UP * 0.45, p - n * 0.1 + Vector3.UP * 0.45)
					clear = not (n.z > 0.7 and absf(p.x - door.x) < 0.62 and absf(p.z - door.z) < 0.7) \
						and (probe.is_empty() or probe[0] >= 0.3)
				if clear and from == INF:
					from = lerpf(span.x, span.y, float(i) / count)
				elif not clear and from != INF:
					var to := lerpf(span.x, span.y, float(i) / count)
					var p: Vector3 = n * walls[key][2] + x * (from + to) / 2.0
					batch.box("detail_stone", p + n * 0.02 + Vector3.UP * 0.17, Vector3(to - from + 0.06, 0.34, 0.12),
						Color("#d9bd8d"), basis, 0.03)
					from = INF


## A brick chimney with a cap and a pot, standing on the biggest roof face.
static func _chimney(batch: Batch, planes: Array) -> void:
	var best := {}
	for plane in planes:
		if best.is_empty() or plane["area"] > best["area"]:
			best = plane
	if best.is_empty() or best["area"] < 3.0:
		return
	var lo: Vector2 = best["lo"]
	var hi: Vector2 = best["hi"]
	for f in [0.22, 0.3, 0.4, 0.5]:
		var q := Vector2(lerpf(lo.x, hi.x, f), lerpf(lo.y, hi.y, 0.38))
		if _inside(best, q) and _inside(best, q + Vector2(0.3, 0)) and _inside(best, q - Vector2(0.3, 0)):
			var base: Vector3 = best["o"] + best["u"] * q.x + best["v"] * q.y
			batch.box("detail_brick", base + Vector3.UP * 0.25, Vector3(0.42, 1.1, 0.38), Color("#b9634a"))
			batch.box("detail_stone", base + Vector3.UP * 0.86, Vector3(0.56, 0.12, 0.5), Color("#cbb393"), Basis.IDENTITY, 0.04)
			batch.tube("detail_brick", base + Vector3.UP * 0.9, base + Vector3.UP * 1.14, 0.09, Color("#c4603c"))
			return


## A step, a lantern either side and, on a plain home, a little shingled roof over the door.
static func _door_dressing(batch: Batch, shell: Shell, door: Vector3, plain: bool, porch: bool, paint: Color) -> void:
	var front := Vector3(0, 0, 1)
	var iron := Color("#33302f")
	if not porch:
		batch.box("detail_stone", door + Vector3(0, 0.025, 0.17), Vector3(1.12, 0.06, 0.34), Color("#cbb393"), Basis.IDENTITY, 0.02)
	for side in [-1.0, 1.0]:
		var at: Vector3 = door + Vector3(side * 0.74, 1.45, 0.0)
		if not shell.open(at, front) or not shell.open(at + Vector3(0, 0.15, 0), front):
			continue
		var lamp := at + front * 0.15
		batch.box("detail_iron", at + front * 0.04 + Vector3.UP * 0.19, Vector3(0.04, 0.04, 0.2), iron)
		batch.box("detail_glow", lamp, Vector3(0.11, 0.15, 0.11), Color("#ffd27a"))
		batch.box("detail_iron", lamp + Vector3.UP * 0.1, Vector3(0.18, 0.05, 0.18), iron)
		batch.box("detail_iron", lamp + Vector3.DOWN * 0.1, Vector3(0.12, 0.04, 0.12), iron)
	if plain:
		return
	var z0 := door.z - 0.02
	var z1 := door.z + 0.5
	for side in [-1.0, 1.0]:
		var a := Vector3(door.x, 2.42, z0)
		var b := Vector3(door.x, 2.42, z1)
		var c := Vector3(door.x + side * 0.9, 2.1, z1)
		var d := Vector3(door.x + side * 0.9, 2.1, z0)
		for t in [[a, b, c], [a, c, d]]:
			batch.tri("detail_roof", t[0], t[1], t[2], Vector3.UP, Color.WHITE)
			batch.tri("detail_wood", t[0] + Vector3.DOWN * 0.04, t[1] + Vector3.DOWN * 0.04, t[2] + Vector3.DOWN * 0.04,
				Vector3.DOWN, Color("#8a6448"))
		var along := (c - b).normalized()
		batch.box("detail_trim", (b + c) / 2.0, Vector3(b.distance_to(c) + 0.04, 0.1, 0.07), paint,
			Basis(along, along.cross(Vector3.BACK).normalized() * -side, Vector3.BACK * -side))
		var foot := Vector3(door.x + side * 0.74, 1.84, z0 + 0.04)
		batch.tube("detail_trim", foot, Vector3(foot.x, 2.14, z1 - 0.12), 0.035, paint, 5)
	batch.tube("detail_trim", Vector3(door.x, 2.45, z0), Vector3(door.x, 2.45, z1), 0.06, Color("#8f3f31"))


## Cocoon Cove's painted cargo crate, a cube of `size` standing on the ground with the painted face on every side.
static var _props := {}


static func crate_mesh() -> Mesh:
	if not _props.has("crate"):
		var box := BoxMesh.new()
		box.size = Vector3(0.72, 0.72, 0.72)
		var arr := box.get_mesh_arrays()
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var uvs := PackedVector2Array()
		for i in vs.size():
			# each face takes the whole painting; the cube stands on the ground
			var p := vs[i]
			var n := ns[i].abs()
			var u := Vector2(p.x, -p.y)
			if n.x > 0.5:
				u = Vector2(p.z, -p.y)
			elif n.y > 0.5:
				u = Vector2(p.x, p.z)
			uvs.append(u / 0.72 + Vector2(0.5, 0.5))
			vs[i] = p + Vector3(0, 0.36, 0)
		arr[Mesh.ARRAY_VERTEX] = vs
		arr[Mesh.ARRAY_TANGENT] = null
		arr[Mesh.ARRAY_TEX_UV] = uvs
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(0, crate_material())
		_props["crate"] = mesh
	return _props["crate"]


static func crate_material() -> StandardMaterial3D:
	if not _props.has("crate_wood"):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load(TEX + "crate_wood.png")
		mat.roughness = 0.9
		_props["crate_wood"] = mat
	return _props["crate_wood"]


## A plank bench with a slatted back, facing +z, two tiles long.
static func bench_mesh() -> Mesh:
	if not _props.has("bench"):
		var batch := Batch.new()
		var wood := Color("#b98a5e")
		for i in 3:
			batch.box("detail_wood", Vector3(0, 0.42, -0.14 + i * 0.14), Vector3(1.6, 0.055, 0.12), wood, Basis.IDENTITY, 0.02)
		for i in 2:
			batch.box("detail_wood", Vector3(0, 0.62 + i * 0.16, -0.23 - i * 0.03), Vector3(1.6, 0.11, 0.045), wood,
				Basis(Vector3.RIGHT, -0.16), 0.02)
		for x in [-0.66, 0.66]:
			for z in [-0.18, 0.14]:
				batch.tube("detail_trim", Vector3(x, 0.0, z), Vector3(x, 0.42 if z > 0.0 else 0.86, z - (0.0 if z > 0.0 else 0.08)), 0.04, TRIM_RED)
			batch.tube("detail_trim", Vector3(x, 0.55, -0.2), Vector3(x, 0.55, 0.18), 0.035, TRIM_RED)
			batch.tube("detail_trim", Vector3(x, 0.4, 0.17), Vector3(x, 0.57, 0.17), 0.035, TRIM_RED)
		var mesh := batch.mesh()
		for s in mesh.get_surface_count():
			mesh.surface_set_material(s, material(mesh.surface_get_name(s)))
		_props["bench"] = mesh
	return _props["bench"]
