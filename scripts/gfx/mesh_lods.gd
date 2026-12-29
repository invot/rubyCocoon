extends RefCounted
## Levels of detail for meshes loaded or built while the game runs. A far mesh then draws fewer triangles: the
## engine picks a level whose error stays under Viewport.mesh_lod_threshold pixels (render_quality.gd). The vertices
## are untouched, so code that reads a surface's arrays sees the whole mesh.


## `mesh` with levels of detail on its surfaces; `mesh` itself where none could be made.
static func of(mesh: ArrayMesh) -> ArrayMesh:
	if mesh == null or mesh.get_blend_shape_count() > 0:
		return mesh
	var out := ArrayMesh.new()
	var made := false
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var kind := mesh.surface_get_primitive_type(s)
		var lods := {}
		if kind == Mesh.PRIMITIVE_TRIANGLES and arrays[Mesh.ARRAY_INDEX] != null:
			var maker := ImporterMesh.new()
			maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
			maker.generate_lods(60.0, 25.0, [])
			# (a maker that split vertices would put its levels on other numbering: take those vertices too)
			if maker.get_surface_lod_count(0) > 0:
				arrays = maker.get_surface_arrays(0)
				for l in maker.get_surface_lod_count(0):
					lods[maker.get_surface_lod_size(0, l)] = maker.get_surface_lod_indices(0, l)
				made = true
		out.add_surface_from_arrays(kind, arrays, [], lods)
		out.surface_set_material(s, mesh.surface_get_material(s))
		out.surface_set_name(s, mesh.surface_get_name(s))
	if not made:
		return mesh
	out.resource_name = mesh.resource_name
	for key in mesh.get_meta_list():
		out.set_meta(key, mesh.get_meta(key))
	return out
