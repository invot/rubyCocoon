extends RefCounted
## Houses and shops built from the PSX house pack's own wall sections (assets/exteriors, baked by
## tools/import_psx_exterior.gd): real doors, windows with frames and glass, shutters, corner posts and railings,
## with each building's wall finish (plaster, brick, timber, adobe, planks, stone) laid over the pack's walls in world
## space, so every piece of a front carries the same wall, and a pitched, hipped, flat or false-front roof from
## voxel_buildings.gd on top.
## A building's local origin is the centre of its footprint at ground level; the front faces +Z.
##
## Fronts are laid out across each storey: the door on its tile, then the spans either side filled with windows where
## there's room and plain wall where there isn't; the sides get a window each on deep buildings; the back is plain.
## Houses have one or two storeys, shops a shop front (wide display windows, an awning and a sign board) under one
## storey of rooms.

const VT = preload("res://scripts/gfx/voxel_textures.gd")
const Windows = preload("res://scripts/gfx/cartoon_windows.gd")
const Houses = preload("res://scripts/gfx/house_models.gd")
const MeshStore = preload("res://scripts/gfx/mesh_store.gd")
const DIR := "res://assets/exteriors/"
## The crates and barrels come from KayKit's Dungeon Pack now (tools/import_kaykit.gd bakes kaykit_<name>.res beside
## the older pack's <name>.res, at its size): piece() and the street furniture (world.gd) load those instead.
const KAYKIT := ["crate", "crate_open", "barrel", "keg", "cove_crate", "cove_barrel"]
## a storey's height and how far the walls stand in from the footprint's edge
const STOREY := 2.8
const INSET := 0.1
## the pack's pieces are a 3 m storey; this squashes them to STOREY
const SY := STOREY / 3.0
## wall thickness (the pack's walls are 0.2 m)
const THICK := 0.2

static var _meshes := {}
static var _wall_mats := {}
static var _curtained_walls := {}


static func piece(name: String, stone := false, tint := Color("#eee1bf")) -> Mesh:
	var key := name + (":stone:" + tint.to_html() if stone and name.begins_with("win_") else "")
	if not _meshes.has(key):
		var file := ("kaykit_" + name) if name in KAYKIT else name
		_meshes[key] = load(DIR + file + ".res") if ResourceLoader.exists(DIR + file + ".res") else null
		var plain: Mesh = _meshes[key]
		if plain != null and name.begins_with("door_"):
			_meshes[key] = MeshStore.fetch("houses", key, func() -> Mesh: return _paint_door(plain, name == "door_1"))
		if plain != null and name.begins_with("win_"):
			_meshes[key] = MeshStore.fetch("houses", key, func() -> Mesh: return Windows.dress(plain, ["trim"], false, tint, stone))
		if _meshes[key] == null:
			push_warning("model missing: " + DIR + name + ".res")
	return _meshes[key]


## The pack's leaf swatches occupy the lower-right of its shared atlas. Split
## those faces from the wall/trim, keeping the original frames and glazing.
static func _paint_door(source: Mesh, locked: bool) -> Mesh:
	var out := ArrayMesh.new()
	for s in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if indices.is_empty():
			indices = PackedInt32Array(range((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))
		var leaf := PackedInt32Array()
		var rest := PackedInt32Array()
		for t in range(0, indices.size(), 3):
			var mid := (uv[indices[t]] + uv[indices[t+1]] + uv[indices[t+2]]) / 3.0
			if source.surface_get_name(s) == "trim" and mid.x >= 0.5 and mid.y >= 0.5:
				leaf.append_array([indices[t], indices[t+1], indices[t+2]])
			else:
				rest.append_array([indices[t], indices[t+1], indices[t+2]])
		for part in [[rest, source.surface_get_name(s), source.surface_get_material(s)], [leaf, "door", Houses.door_material(locked)]]:
			if (part[0] as PackedInt32Array).is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = part[0]
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			out.surface_set_name(out.get_surface_count()-1, part[1])
			out.surface_set_material(out.get_surface_count()-1, part[2])
	return out


## A wall finish: one of the game's PSX surface textures, tinted, mapped in world space so it runs on unbroken across
## every piece of a front (and lines up with the gable ends the roof builder draws).
static func wall_material(kind: String, col: Color, uv_scale := Vector3.ONE / VT.PSX_SPAN) -> StandardMaterial3D:
	var key := "%s:%s:%s" % [kind, col.to_html(), uv_scale]
	if _wall_mats.has(key):
		return _wall_mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = VT.texture(kind)
	m.albedo_color = col
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_triplanar_sharpness = 8.0
	m.uv1_scale = uv_scale
	m.roughness = 0.95
	_wall_mats[key] = m
	return m


var node: Node3D
var w := 0.0
var d := 0.0
var rng := RandomNumberGenerator.new()
var walls: Array = []
var wall_mat: Material
var upper_mat: Material
var stone_windows := false
var curtained_windows := false
var trim_mat: Material
var _mm := {}


## Puts one piece on a wall: `side` is the wall (front +z, back -z, right +x, left -x), `along` the position of the
## piece's centre along that wall (x for front and back, z for the sides), `width` the span it fills, `y0` its foot.
## `mat` is the wall finish laid over its "wall" surface.
func place(name: String, side: Vector2i, along: float, width: float, y0: float, mat: Material, natural := 0.0) -> void:
	var line := d / 2.0 - INSET if side.y != 0 else w / 2.0 - INSET
	var face := Vector2(along, side.y * line) if side.y != 0 else Vector2(side.x * line, along)
	var yaw := atan2(float(side.x), float(side.y))
	if curtained_windows and name.begins_with("win_"):
		_add_curtained_wall(face, yaw, width, y0, STOREY, mat)
		return
	var m := _wall_piece(name, mat)
	if m == null:
		return
	var pw := m.get_aabb().size.x
	var basis := Basis(Vector3.UP, yaw).scaled_local(Vector3(width / pw, SY, 1.0))
	var origin := Vector3(face.x - side.x * THICK, y0, face.y - side.y * THICK)
	_add(m, Transform3D(basis, origin), mat)


## Puts one piece on a wall at any angle: the wall's outer face runs from `a` to `b` (x/z), its outside away from
## `centre`, `h` tall from `y0` (a storey, or less). Round towers, curved shop fronts and the arena's oval are built
## of these: neighbouring pieces meet at their outer corners, so a ring of them closes without gaps.
func span(name: String, a: Vector2, b: Vector2, y0: float, mat: Material, centre := Vector2.ZERO, h := STOREY) -> void:
	var along := b - a
	var n := Vector2(along.y, -along.x).normalized()
	var mid := (a + b) / 2.0
	if n.dot(mid - centre) < 0.0:
		n = -n
	var yaw := atan2(n.x, n.y)
	if curtained_windows and name.begins_with("win_"):
		_add_curtained_wall(mid, yaw, along.length(), y0, h, mat)
		return
	var m := _wall_piece(name, mat)
	if m == null:
		return
	var basis := Basis(Vector3.UP, yaw).scaled_local(Vector3(along.length() / m.get_aabb().size.x, h / 3.0, 1.0))
	_add(m, Transform3D(basis, Vector3(mid.x - n.x * THICK, y0, mid.y - n.y * THICK)), mat)


## Scaraba's cloth sits inside a square reveal, with a projecting stone sill and a solid wall behind it.
func _add_curtained_wall(face: Vector2, yaw: float, width: float, y0: float, height: float, mat: Material) -> void:
	var key := Vector2(width, height)
	if not _curtained_walls.has(key):
		var size := minf(1.18, minf(width * 0.74, height * 0.52))
		var mid := height * 0.52
		var sill := mid - size / 2.0
		var head := mid + size / 2.0
		var jamb := (width - size) / 2.0
		var wall := Windows.Shape.new()
		wall.block(Vector3(0, sill / 2.0, -THICK / 2.0), Vector3(width, sill, THICK), Color.WHITE, 0.0)
		wall.block(Vector3(0, (head + height) / 2.0, -THICK / 2.0), Vector3(width, height - head, THICK), Color.WHITE, 0.0)
		for side in [-1.0, 1.0]:
			wall.block(Vector3(side * (size + jamb) / 2.0, mid, -THICK / 2.0), Vector3(jamb, size, THICK), Color.WHITE, 0.0)
		wall.block(Vector3(0, mid, -THICK + 0.025), Vector3(size, size, 0.05), Color.WHITE, 0.0)
		var mesh := ArrayMesh.new()
		wall.surface(mesh, "wall")
		Windows.curtained(mesh, size, Transform3D(Basis.IDENTITY, Vector3(0, mid, 0)))
		_curtained_walls[key] = mesh
	_add(_curtained_walls[key], Transform3D(Basis(Vector3.UP, yaw), Vector3(face.x, y0, face.y)), mat)


func _wall_piece(name: String, mat: Material) -> Mesh:
	var tint := Color("#eee1bf")
	if stone_windows and mat is StandardMaterial3D:
		tint = (mat as StandardMaterial3D).albedo_color.lightened(0.08)
	return piece(name, stone_windows, tint)


func _add(m: Mesh, xf: Transform3D, mat: Material) -> void:
	# gathered by mesh and finish
	var k := "%d:%d" % [m.get_instance_id(), mat.get_instance_id() if mat != null else 0]
	if not _mm.has(k):
		_mm[k] = {"mesh": m, "mat": mat, "xf": []}
	(_mm[k]["xf"] as Array).append(xf)


func finish() -> void:
	for k in _mm:
		var e: Dictionary = _mm[k]
		var xfs: Array = e["xf"]
		for xf in xfs:
			var mi := MeshInstance3D.new()
			mi.mesh = e["mesh"]
			mi.transform = xf
			for s in mi.mesh.get_surface_count():
				var role: String = mi.mesh.surface_get_name(s)
				if role == "wall" and e["mat"] != null:
					mi.set_surface_override_material(s, e["mat"])
				elif trim_mat != null and role in ["trim", "window_frame"]:
					mi.set_surface_override_material(s, trim_mat)
			node.add_child(mi)


## Fills a span of wall [a, b] (along it) on one storey with windows where they fit, plain wall where they don't.
## `kinds`: the window pieces to use, by width in pack metres {2: [...], 3: [...]}.
func fill(side: Vector2i, a: float, b: float, y0: float, mat: Material, kinds: Dictionary, shutters: bool) -> void:
	var span := b - a
	if span < 0.05:
		return
	if span < 0.95 or kinds.is_empty():
		place("wall_2" if span > 1.4 else "wall_1", side, (a + b) / 2.0, span, y0, mat)
		return
	# as many windows as fit at about 2 m apiece (or 3 m for the wide ones), each centred in its share of the span
	var wide: bool = kinds.has(3) and span >= 2.6
	var unit := 2.7 if wide else 1.85
	var n := maxi(1, int(round(span / unit)))
	var share := span / n
	var list: Array = kinds[3] if wide else kinds[2]
	var pick: String = list[rng.randi_range(0, list.size() - 1)]
	for i in n:
		var c := a + share * (i + 0.5)
		place(pick, side, c, share, y0, mat)
		if shutters and not wide:
			_shutters(side, c, share, y0, pick.begins_with("win_small"))


## Open shutters either side of a window (the pack's own), a little in front of the wall.
func _shutters(side: Vector2i, along: float, share: float, y0: float, small: bool) -> void:
	var m := piece("shutters_small_1" if small else ["shutters_open_1", "shutters_open_2"][rng.randi_range(0, 1)])
	if m == null:
		return
	var bb := m.get_aabb()
	var yaw := atan2(float(side.x), float(side.y))
	var sx := minf(1.0, share * 0.95 / bb.size.x)
	var basis := Basis(Vector3.UP, yaw).scaled_local(Vector3(sx, SY, 1.0))
	var line := d / 2.0 - INSET if side.y != 0 else w / 2.0 - INSET
	# the shutters hang beside the window opening: about halfway up a full window, higher on a small one
	var y := y0 + (0.55 if not small else 1.45) * SY
	var origin := Vector3(side.x * line, y, side.y * line)
	if side.y != 0:
		origin.x = along
	else:
		origin.z = along
	_add(m, Transform3D(basis, origin - Basis(Vector3.UP, yaw) * Vector3(0, 0, bb.position.z)), null)


## A corner post at each corner of a storey, hiding where the walls meet: boxes in the trim colour, into `k`
## (a voxel_buildings Kit).
func corners(k, y0: float, h: float, trim: Color, kind := "planks", uv_axis := Vector3.ZERO) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := Vector3(sx * (w / 2.0 - INSET - THICK / 2.0), y0 + h / 2.0, sz * (d / 2.0 - INSET - THICK / 2.0))
			k.box(kind, p, Vector3(THICK + 0.1, h, THICK + 0.1), trim, false, uv_axis)


## One storey's four walls. `front`: true lays out the front with the door (ground floor) or windows; the spans either
## side of `door_lx` (or the whole front when there's no door here) take windows.
func storey(y0: float, mat: Material, door: String, door_lx: float, kinds: Dictionary, shutters: bool, side_windows: bool) -> void:
	var x0 := -w / 2.0 + INSET + THICK
	var x1 := w / 2.0 - INSET - THICK
	if door != "":
		var dw := minf(1.8, 2.0 * minf(door_lx - x0, x1 - door_lx))
		dw = maxf(dw, 1.15)
		place(door, Vector2i(0, 1), door_lx, dw, y0, mat)
		fill(Vector2i(0, 1), x0, door_lx - dw / 2.0, y0, mat, kinds, shutters)
		fill(Vector2i(0, 1), door_lx + dw / 2.0, x1, y0, mat, kinds, shutters)
	else:
		fill(Vector2i(0, 1), x0, x1, y0, mat, kinds, shutters)
	# the back: plain
	place("wall_2", Vector2i(0, -1), 0.0, x1 - x0, y0, mat)
	# the sides: a window in the middle of a deep side
	var z0 := -d / 2.0 + INSET + THICK
	var z1 := d / 2.0 - INSET - THICK
	for sx in [-1, 1]:
		var side := Vector2i(sx, 0)
		if side_windows and z1 - z0 >= 2.2:
			var c := (z0 + z1) / 2.0
			fill(side, z0, c - 0.8, y0, mat, {}, false)
			place("win_small_1", side, c, 1.6, y0, mat)
			fill(side, c + 0.8, z1, y0, mat, {}, false)
		else:
			place("wall_2", side, (z0 + z1) / 2.0, z1 - z0, y0, mat)
