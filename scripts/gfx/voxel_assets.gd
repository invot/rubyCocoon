extends RefCounted
## Loads the scenery models listed in voxel_manifest.gd (baked by the tools/import_psx_*.gd importers).

const Manifest = preload("res://scripts/data/voxel_manifest.gd")
const VT = preload("res://scripts/gfx/voxel_textures.gd")

static var _meshes := {}
## Pack models asked for ahead of time (preload_async) and still loading on worker threads: name -> path.
static var _loading := {}


## Starts loading pack models on worker threads, for a map that knows it will use them shortly (its build keeps the
## main thread busy while they come in). mesh() takes them as usual, waiting only for one that is not ready yet.
static func preload_async(names: Array) -> void:
	for key in names:
		var name := String(key)
		if _meshes.has(name) or _loading.has(name):
			continue
		var path: String = Manifest.ASSETS.get(name, "")
		if path != "" and ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK:
			_loading[name] = path


static func has(name: String) -> bool:
	return Manifest.ASSETS.has(name) or PROCEDURAL.has(name) or BARE.has(name)


static func names_with(prefix: String) -> Array:
	var out := []
	for k in Manifest.ASSETS:
		if String(k).begins_with(prefix):
			out.append(k)
	return out


## Models drawn in code rather than loaded (nothing in the packs fits): name -> [builder, variant].
const PROCEDURAL := {"cactus_1": ["cactus", 0], "cactus_2": ["cactus", 1], "cactus_3": ["cactus", 2]}
## Models stripped of their leaves (the triangles painted green): name -> the model it is made from. The pack's dead
## tree keeps a few leafy tufts on its branch tips; a dry land's dead trees (world.gd "dead_groves") stand bare.
const BARE := {"dead_tree_bare": "dead_tree"}


## The model's mesh (with the materials it was baked with).
static func mesh(name: String) -> Mesh:
	if _meshes.has(name):
		return _meshes[name]
	if PROCEDURAL.has(name):
		var VP = load("res://scripts/gfx/voxel_props.gd")
		var p: Array = PROCEDURAL[name]
		_meshes[name] = VP.call(p[0], p[1])
		return _meshes[name]
	if BARE.has(name):
		_meshes[name] = _bare(mesh(BARE[name]))
		return _meshes[name]
	var path: String = Manifest.ASSETS.get(name, "")
	if path == "" or not ResourceLoader.exists(path):
		push_warning("voxel asset missing: " + name)
		var bm := BoxMesh.new()
		bm.size = Vector3(0.5, 0.5, 0.5)
		_meshes[name] = bm
		return bm
	var loaded: Mesh = null
	if _loading.has(name):
		var pending: String = _loading[name]
		_loading.erase(name)
		loaded = ResourceLoader.load_threaded_get(pending) as Mesh
	if loaded == null:
		loaded = load(path)
	var m: Mesh = _recentered(loaded)
	if FOLIAGE.any(func(prefix: String) -> bool: return name.begins_with(prefix)):
		var wind_strength := 0.0
		if name.begins_with("grass_leaf_"):
			wind_strength = WIND_GRASS
		elif name.begins_with("tree_") or name.begins_with("palm"):
			wind_strength = WIND_TREES
		else:
			wind_strength = WIND_BUSHES
		_leafy(m, wind_strength, name in BOTH_SIDES)
	if name in WOODEN:
		m = _wooden(m)
	_meshes[name] = m
	return m


## `m` without its green triangles (judged by its texture at each triangle's middle), on the same materials.
static func _bare(m: Mesh) -> Mesh:
	var out := ArrayMesh.new()
	for si in m.get_surface_count():
		var arrays := m.surface_get_arrays(si)
		var mat := m.surface_get_material(si)
		var img: Image = null
		if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture:
			img = (mat as BaseMaterial3D).albedo_texture.get_image()
			if img and img.is_compressed():
				img.decompress()
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		if img == null or uv.is_empty():
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			out.surface_set_material(out.get_surface_count() - 1, mat)
			continue
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			for i in uv.size():
				idx.append(i)
		var kept := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var mid := (uv[idx[t]] + uv[idx[t + 1]] + uv[idx[t + 2]]) / 3.0
			var c := img.get_pixel(clampi(int(fposmod(mid.x, 1.0) * img.get_width()), 0, img.get_width() - 1),
				clampi(int(fposmod(mid.y, 1.0) * img.get_height()), 0, img.get_height() - 1))
			if c.g > c.r * 1.15 and c.g > c.b * 1.1:
				continue
			kept.append_array([idx[t], idx[t + 1], idx[t + 2]])
		arrays[Mesh.ARRAY_INDEX] = kept
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	return out


## The plants: their leaves wear the painted leaf texture, each plant a shade of its own (foliage.gdshader).
const FOLIAGE := ["tree_", "palm", "shrub_", "bush_", "grass_leaf_"]
const FoliageShader = preload("res://scripts/gfx/foliage.gdshader")
const LEAVES := "res://assets/textures/surfaces/foliage.png"
## How far a plant's top leans downwind at the strongest gust, as a share of its height (foliage.gdshader).
const WIND_TREES := 0.12
const WIND_GRASS := 0.2
const WIND_BUSHES := 0.06
## Room past a plant's bounds for its lean: the old woods' tallest trees (5.8 high) lean about 0.7 at the top.
const WIND_CULL_MARGIN := 0.75
static var _two_sided: Shader = null
const DRY_GRASS_COLORS := [Color("#c9a267"), Color("#b68a55")]


## The two lighter blade meshes use the same painted texture and wind as green grass.
static func dry_grass(variant: int) -> Mesh:
	var key := "dry_grass_%d" % variant
	if not _meshes.has(key):
		var grass: Mesh = mesh("grass_leaf_%d" % (variant + 1)).duplicate()
		for i in grass.get_surface_count():
			var mat: ShaderMaterial = grass.surface_get_material(i).duplicate()
			mat.set_shader_parameter("straw", DRY_GRASS_COLORS[variant])
			grass.surface_set_material(i, mat)
		_meshes[key] = grass
	return _meshes[key]


## Grass blade mesh `variant` (grass_leaf_0..2) in a dry land's straw colour instead of green: a biome's "straw"
## (WorldDB.BIOMES), for its tall grass and tufts.
static func straw_grass(variant: int, col: Color) -> Mesh:
	var key := "straw_grass_%d_%s" % [variant, col.to_html(false)]
	if not _meshes.has(key):
		var grass: Mesh = mesh("grass_leaf_%d" % variant).duplicate()
		for i in grass.get_surface_count():
			var mat: ShaderMaterial = grass.surface_get_material(i).duplicate()
			mat.set_shader_parameter("straw", col)
			grass.surface_set_material(i, mat)
		_meshes[key] = grass
	return _meshes[key]


## The foliage shader drawn from both sides: one shared Shader object, so the title's Compatibility precompile
## (shader_precompile.gd) and the plants compile and keep the same program.
static func two_sided_foliage() -> Shader:
	if _two_sided == null:
		_two_sided = Shader.new()
		_two_sided.code = FoliageShader.code.replace("render_mode cull_back;", "render_mode cull_disabled;")
	return _two_sided


## Plants whose far faces are seen: flat leaf cards (shrub_4) and a crown with an opening that shows its inside
## (bush_1). The packs call every plant two-sided; the rest hold their shape drawn from the front alone, which is
## much cheaper on a phone.
const BOTH_SIDES := ["shrub_4", "bush_1"]


## Supplied models of plain wood that wear the game's shared wood (voxel_textures.gd WOOD) instead of their pack's own
## grain, so they match the kit-built stairs, stalls, signs and benches around them.
const WOODEN := ["fence"]


static func _wooden(m: Mesh) -> Mesh:
	var VT = load("res://scripts/gfx/voxel_textures.gd")
	var Grain = load("res://scripts/gfx/detailed_wood.gd")
	# the same boards, mapped for the grain, in a mesh of their own (the loaded one stays as it was)
	var out := ArrayMesh.new()
	for si in m.get_surface_count():
		var src := m.surface_get_material(si) as BaseMaterial3D
		var mat: StandardMaterial3D = Grain.material(VT.WOOD).duplicate()
		if src != null:
			mat.disable_receive_shadows = src.disable_receive_shadows
			mat.cull_mode = src.cull_mode
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, Grain.arrays(m.surface_get_arrays(si)))
		out.surface_set_material(si, mat)
	return out


## Swap a plant's palette materials for the foliage shader, keeping each one's palette.
static func _leafy(m: Mesh, wind_strength: float, both_sides: bool) -> void:
	if not ResourceLoader.exists(LEAVES):
		return
	var bounds := m.get_aabb()
	for si in m.get_surface_count():
		var src := m.surface_get_material(si) as BaseMaterial3D
		if src == null or src.albedo_texture == null or src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var mat := ShaderMaterial.new()
		mat.resource_name = "foliage"
		mat.shader = FoliageShader
		if both_sides and src.cull_mode == BaseMaterial3D.CULL_DISABLED:
			mat.shader = two_sided_foliage()
		mat.set_shader_parameter("atlas", src.albedo_texture)
		mat.set_shader_parameter("leaves", load(LEAVES))
		mat.set_shader_parameter("wind_strength", wind_strength)
		mat.set_shader_parameter("wind_base", bounds.position.y)
		mat.set_shader_parameter("wind_height", maxf(bounds.size.y, 0.001))
		m.surface_set_material(si, mat)


## Many pack models sit far from their origin. Re-centre them: X/Z centred, standing on y = 0.
static func _recentered(m: Mesh) -> Mesh:
	var bb := m.get_aabb()
	var off := Vector3(bb.get_center().x, bb.position.y, bb.get_center().z)
	if off.length() < 0.01 or not (m is ArrayMesh):
		return m
	var src: ArrayMesh = m
	var out := ArrayMesh.new()
	for si in src.get_surface_count():
		var arrays := src.surface_get_arrays(si)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in verts.size():
			verts[i] -= off
		arrays[Mesh.ARRAY_VERTEX] = verts
		# Translation leaves every LOD's vertex indices and edge lengths valid. Copy them
		# as well as the base surface; otherwise a recentered tree always draws at full detail.
		out.add_surface_from_arrays(src.surface_get_primitive_type(si), arrays, [], surface_lods(src, si))
		out.surface_set_material(si, src.surface_get_material(si))
		out.surface_set_name(si, src.surface_get_name(si))
	return out


## Recover the public add_surface_from_arrays() LOD dictionary from renderer index buffers.
## The renderer chooses 16- or 32-bit indices independently of GDScript's PackedInt32Array.
static func surface_lods(mesh: ArrayMesh, surface: int) -> Dictionary:
	var data := RenderingServer.mesh_get_surface(mesh.get_rid(), surface)
	var lods := {}
	var stride := RenderingServer.mesh_surface_get_format_index_stride(data.format, data.vertex_count)
	for lod in data.get("lods", []):
		var bytes: PackedByteArray = lod.index_data
		var indices := PackedInt32Array()
		indices.resize(bytes.size() / stride)
		for i in indices.size():
			indices[i] = bytes.decode_u16(i * stride) if stride == 2 else bytes.decode_u32(i * stride)
		lods[lod.edge_length] = indices
	return lods


static func aabb(name: String) -> AABB:
	return mesh(name).get_aabb()


## Replace the pack's black pane swatch with glass around a warm luminous burner.
## Every town uses this cached mesh, including daylight; ironwork keeps its original material.
static func street_lamp() -> Mesh:
	if _meshes.has("lamp_lit"):
		return _meshes["lamp_lit"]
	var source := mesh("lamp")
	var out := ArrayMesh.new()
	var glass := StandardMaterial3D.new()
	glass.resource_name = "lantern_glass"
	# (VT.texture: a runtime mipmapped copy, like the window glass's clouds, not the imported texture as it comes)
	glass.albedo_texture = VT.texture("glass_sky")
	glass.uv1_triplanar = true
	glass.uv1_scale = Vector3(2.0, 2.0, 2.0)
	glass.albedo_color = Color(0.82, 0.91, 1.0, 0.24)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.roughness = 0.12
	glass.metallic_specular = 0.8
	glass.emission_enabled = true
	glass.emission = Color("#ffdca6")
	glass.emission_energy_multiplier = 0.35
	glass.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		_taper_lantern_rails(arrays)
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var iron := PackedInt32Array()
		var panes := PackedInt32Array()
		for i in range(0, indices.size(), 3):
			var pane := true
			for j in 3:
				pane = pane and uv[indices[i + j]].x > 0.788 and uv[indices[i + j]].x < 0.794
			for j in 3:
				if pane:
					panes.append(indices[i + j])
				else:
					iron.append(indices[i + j])
		for part in [iron, panes]:
			if part.is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = part
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var si := out.get_surface_count() - 1
			out.surface_set_name(si, "lit_glass" if part == panes else "iron")
			out.surface_set_material(si, glass if part == panes else source.surface_get_material(surface))
	# The source's glass spans y=2.64..3.14; keep the burner fully inside it.
	var bulb := SphereMesh.new()
	bulb.radius = 0.055
	bulb.height = 0.23
	bulb.radial_segments = 12
	bulb.rings = 6
	var arrays := bulb.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		vertices[i] += Vector3(0, 2.89, 0)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var flame := StandardMaterial3D.new()
	flame.resource_name = "lantern_burner_glow"
	flame.albedo_color = Color("#fff1cd")
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.emission_enabled = true
	flame.emission = Color("#ffd38b")
	flame.emission_energy_multiplier = 3.0
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.surface_set_name(out.get_surface_count() - 1, "burner_glow")
	out.surface_set_material(out.get_surface_count() - 1, flame)
	_meshes["lamp_lit"] = out
	return out


## The source's four corner rails are vertical although its panes taper inward.
## Shear each rail toward its pane's lower corner, retaining its thickness and UVs.
static func _taper_lantern_rails(arrays: Array) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	const BOTTOM := 2.73998475
	const TOP := 3.05997348
	const INSET := 0.035
	for i in vertices.size():
		var p := vertices[i]
		if absf(p.x) < 0.154 or absf(p.z) < 0.154:
			continue
		if absf(p.y - BOTTOM) > 0.001 and absf(p.y - TOP) > 0.001:
			continue
		var sx := signf(p.x)
		var sz := signf(p.z)
		var inset := INSET * (1.0 - inverse_lerp(BOTTOM, TOP, p.y))
		vertices[i] = p - Vector3(sx * inset, 0, sz * inset)
		var n := normals[i]
		normals[i] = Vector3(n.x, n.y - INSET / (TOP - BOTTOM) * (sx * n.x + sz * n.z), n.z).normalized()
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals


## Uniform scale that makes the model `height` tall, or `width` wide (largest of X/Z).
static func fit_scale(name: String, height := -1.0, width := -1.0) -> float:
	var bb := aabb(name)
	if height > 0.0 and bb.size.y > 0.001:
		return height / bb.size.y
	if width > 0.0:
		return width / maxf(0.001, maxf(bb.size.x, bb.size.z))
	return 1.0


## A MeshInstance3D scaled so its footprint fits inside a w x d rectangle.
static func instance_footprint(name: String, w: float, d: float) -> MeshInstance3D:
	var bb := aabb(name)
	var s := minf(w / maxf(0.001, bb.size.x), d / maxf(0.001, bb.size.z))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(name)
	mi.scale = Vector3(s, s, s)
	mi.position.y = -bb.position.y * s
	return mi


## A MeshInstance3D standing on y=0, scaled to fit.
static func instance(name: String, height := -1.0, width := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(name)
	var s := fit_scale(name, height, width)
	mi.scale = Vector3(s, s, s)
	mi.position.y = -aabb(name).position.y * s
	return mi
