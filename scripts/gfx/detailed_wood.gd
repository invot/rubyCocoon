extends RefCounted
## Painted grain for the wooden props seen up close: the wood fences and the town benches. Every board of a mesh (each
## separate piece of it) gets its own texture coordinates, the grain running along its length, and a shade of its own.
## The texture is tools/bake/build_grain_wood.py's.

const VT := preload("res://scripts/gfx/voxel_textures.gd")
const GRAIN := "wood_grain"
## The texture covers this far across a board and this far along it.
const ACROSS := 0.5
const ALONG := 1.0
## Board to board: darker and lighter.
const SHADES := [0.0, -0.09, 0.06, -0.05, 0.09, -0.02]
## An upright board's foot is this much darker than its top.
const FOOT := 0.82

static var _mats := {}
static var _bench: ArrayMesh
static var _cove_bench: ArrayMesh


static func material(tint: Color) -> StandardMaterial3D:
	var key := tint.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.resource_name = "grain_wood"
		m.albedo_texture = VT.texture(GRAIN)
		m.albedo_color = tint
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.95
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_mats[key] = m
	return _mats[key]


## The street bench (KayKit's stool, stretched: tools/import/import_kaykit.gd) with the grain on it in place of its
## palette, each board keeping the colour it showed there. The rooms' benches use the plain model.
static func street_bench(path: String) -> Mesh:
	if _bench == null:
		var src: Mesh = load(path)
		var mat := src.surface_get_material(0) as BaseMaterial3D
		var atlas: Image = mat.albedo_texture.get_image()
		if atlas.is_compressed():
			atlas.decompress()
		var faces := arrays(src.surface_get_arrays(0), atlas)
		_seat_joints(faces)
		_bench = ArrayMesh.new()
		_bench.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, faces)
		_bench.surface_set_material(0, material(mat.albedo_color))
		_bench.resource_name = path.get_file().get_basename()
	return _bench


## Cocoon Cove's painted bench (cove_details.gd) with the grain along its slats; its red frame stays as it is.
static func cove_bench(src: ArrayMesh) -> Mesh:
	if _cove_bench == null:
		_cove_bench = ArrayMesh.new()
		for s in src.get_surface_count():
			var surface := src.surface_get_name(s)
			var faces := src.surface_get_arrays(s)
			var mat := src.surface_get_material(s)
			if surface == "detail_wood":
				faces = arrays(faces)
				# the Cove's shader takes a vertex colour as linear light, a StandardMaterial here as sRGB
				var colours: PackedColorArray = faces[Mesh.ARRAY_COLOR]
				for i in colours.size():
					colours[i] = colours[i].linear_to_srgb()
				faces[Mesh.ARRAY_COLOR] = colours
				mat = material(Color.WHITE)
			_cove_bench.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, faces)
			_cove_bench.surface_set_name(s, surface)
			_cove_bench.surface_set_material(s, mat)
	return _cove_bench


## The stool's seat is one slab: paint its joints on the top, three planks between two end boards pinned with nails.
static func _seat_joints(faces: Array) -> void:
	var pos: PackedVector3Array = faces[Mesh.ARRAY_VERTEX]
	var colours: PackedColorArray = faces[Mesh.ARRAY_COLOR]
	var box := AABB(pos[0], Vector3.ZERO)
	var seat := 0
	for i in pos.size():
		box = box.expand(pos[i])
		if pos[i].y > pos[seat].y:
			seat = i
	var top := box.end.y
	var half := box.size.z * 0.46
	var joint := box.size.x * 0.33
	var dark := colours[seat].darkened(0.55)
	var lip := colours[seat].lightened(0.22)
	for z: float in [-box.size.z / 6.0, box.size.z / 6.0]:
		_flat(faces, Rect2(-joint, z - 0.017, joint * 2.0, 0.031), top + 0.001, dark)
		_flat(faces, Rect2(-joint, z + 0.014, joint * 2.0, 0.016), top + 0.001, lip)
	for side: float in [-1.0, 1.0]:
		_flat(faces, Rect2(side * joint - 0.011, -half, 0.022, half * 2.0), top + 0.002, dark)
		for z: float in [-box.size.z / 3.0, 0.0, box.size.z / 3.0]:
			var x := side * (joint + box.size.x * 0.085)
			_flat(faces, Rect2(x - 0.024, z - 0.024, 0.048, 0.048), top + 0.002, dark)
			_flat(faces, Rect2(x - 0.012, z - 0.016, 0.022, 0.018), top + 0.003, lip)


## A flat rectangle facing up, added to a surface's arrays.
static func _flat(faces: Array, at: Rect2, y: float, colour: Color) -> void:
	var pos: PackedVector3Array = faces[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = faces[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = faces[Mesh.ARRAY_TEX_UV]
	var colours: PackedColorArray = faces[Mesh.ARRAY_COLOR]
	for corner: Vector2 in [at.position, Vector2(at.end.x, at.position.y), at.end,
			at.position, at.end, Vector2(at.position.x, at.end.y)]:
		pos.append(Vector3(corner.x, y, corner.y))
		nrm.append(Vector3.UP)
		uvs.append(Vector2(corner.y / ACROSS, corner.x / ALONG))
		colours.append(colour)
	faces[Mesh.ARRAY_VERTEX] = pos
	faces[Mesh.ARRAY_NORMAL] = nrm
	faces[Mesh.ARRAY_TEX_UV] = uvs
	faces[Mesh.ARRAY_COLOR] = colours


## One surface's triangles again, mapped for the grain. A vertex keeps the colour it had: its own, or what it showed of
## `atlas` (a palette texture), else white for the material's tint to colour.
static func arrays(src: Array, atlas: Image = null) -> Array:
	var pos: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var uvs = src[Mesh.ARRAY_TEX_UV]
	var cols = src[Mesh.ARRAY_COLOR]
	var idx = src[Mesh.ARRAY_INDEX]
	var order: Array = range(pos.size()) if idx == null or idx.is_empty() else Array(idx)
	var boards := _boards(pos, order)
	var out_pos := PackedVector3Array()
	var out_nrm := PackedVector3Array()
	var out_uv := PackedVector2Array()
	var out_col := PackedColorArray()
	for board: Array in boards:
		var box := AABB(pos[order[board[0] * 3]], Vector3.ZERO)
		for t: int in board:
			for c in 3:
				box = box.expand(pos[order[t * 3 + c]])
		var long := box.size.max_axis_index()
		# the two half posts at a fence tile's edges share a seed, so the post they make between them matches
		var mid := box.get_center()
		var seed_of := absi(hash(Vector3i(roundi(absf(mid.x) * 50.0), roundi(mid.y * 50.0), roundi(mid.z * 50.0))))
		var shade: float = SHADES[seed_of % SHADES.size()]
		var shift := float(seed_of % 97) / 97.0
		for t: int in board:
			var face := Vector3.ZERO
			for c in 3:
				face += nrm[order[t * 3 + c]]
			var front := face.abs().max_axis_index()
			for c in 3:
				var i: int = order[t * 3 + c]
				var p := pos[i]
				# the grain runs along the board; an end face takes its two short sides
				var uv := Vector2(p[(long + 1) % 3] / ACROSS, p[(long + 2) % 3] / ALONG) if front == long \
					else Vector2(p[3 - long - front] / ACROSS, p[long] / ALONG)
				var colour := Color.WHITE
				if cols != null and not cols.is_empty():
					colour = cols[i]
				elif atlas != null and uvs != null:
					var at: Vector2 = uvs[i]
					colour = atlas.get_pixel(clampi(int(at.x * atlas.get_width()), 0, atlas.get_width() - 1),
						clampi(int(at.y * atlas.get_height()), 0, atlas.get_height() - 1))
				colour = colour.lightened(shade) if shade > 0.0 else colour.darkened(-shade)
				if long == Vector3.AXIS_Y:
					colour = colour.darkened((1.0 - FOOT) * (1.0 - clampf((p.y - box.position.y) / maxf(box.size.y, 0.001), 0.0, 1.0)))
				out_pos.append(p)
				out_nrm.append(nrm[i])
				out_uv.append(uv + Vector2(shift, 0.0))
				out_col.append(colour)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = out_pos
	out[Mesh.ARRAY_NORMAL] = out_nrm
	out[Mesh.ARRAY_TEX_UV] = out_uv
	out[Mesh.ARRAY_COLOR] = out_col
	return out


## The triangle numbers of each separate piece: triangles that share a corner position are one board.
static func _boards(pos: PackedVector3Array, order: Array) -> Array:
	var parent := {}
	var keys := []
	for t in order.size() / 3:
		var first := Vector3i.ZERO
		for c in 3:
			var key := Vector3i((pos[order[t * 3 + c]] * 2000.0).round())
			if not parent.has(key):
				parent[key] = key
			if c == 0:
				first = key
				keys.append(key)
			else:
				parent[_root(parent, key)] = _root(parent, first)
	var boards := {}
	for t in keys.size():
		var root := _root(parent, keys[t])
		if not boards.has(root):
			boards[root] = []
		boards[root].append(t)
	return boards.values()


static func _root(parent: Dictionary, key: Vector3i) -> Vector3i:
	while parent[key] != key:
		parent[key] = parent[parent[key]]
		key = parent[key]
	return key
