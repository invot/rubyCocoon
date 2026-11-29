extends "res://scripts/world/terrain_mesh.gd"
## The Scaraba Desert's ground and open-desert scatter, built only near the hero (scaraba_desert.gd lays the map out in
## sections). Terrain chunks inside a set piece's detail rectangle are generated as anywhere else; every other chunk is
## plain sand and shows one shared flat mesh. Each open section's dry grass, stones, shrubs and cacti come from its
## saved tile (desert_tiles.gd) and share their MultiMeshes with every section laying that tile the same way.
const Desert = preload("res://scripts/world/scaraba_desert.gd")
const Tiles = preload("res://scripts/data/maps/desert_tiles.gd")
const VA = preload("res://scripts/gfx/voxel_assets.gd")
const LOW_ROCKS := ["mountain_0", "mountain_2", "mountain_5", "mountain_8"]
const PEBBLES := ["stone_1", "stone_2", "stone_3", "stone_4", "field_rock"]
## How far round the hero sections are kept: west/east, north (the camera looks north), south; and the extra distance
## a section may drift before it is released.
const SECTION_REACH := Vector4i(36, 40, 36, 24)
const SECTION_KEEP := 16
## Shared section scatter, by tile name, laid as the tile was saved: [[mesh, MultiMesh, shadows, cull margin], ...].
## Each section turns it into its own orientation. Kept between visits.
static var _shared_scatter := {}


func reveal_trail() -> void:
	elev_map["desert_trail_open"] = true
	materials[0].set_shader_parameter("scaraba_trail_open", true)


func _shape(parent: Node3D, slice_us: int) -> Dictionary:
	materials[0].set_shader_parameter("scaraba_trail", Desert.trail_texture(bool(elev_map.get("desert_open", false))))
	materials[0].set_shader_parameter("scaraba_size", Vector2(Desert.SIZE))
	materials[0].set_shader_parameter("scaraba_depth", Desert.TRAIL_DEPTH)
	if elev_map["desert_trail_open"]:
		reveal_trail()
	_stream_faces = await _faces(parent, slice_us, [Time.get_ticks_usec()])
	_grids = {}
	for rec: Dictionary in elev_map.get("desert_sections", []):
		_sections[rec["cell"]] = rec
	return {"chunks": [], "water": _liquid_mesh(1), "lava": null}


var _stream_faces := {}
var _live_chunks := {}
var _stream_center := Vector2i(-999, -999)
var _pending_chunks: Array[Vector2i] = []
## The one flat chunk of plain sand, generated at _plain_at and shown (moved) wherever a chunk has nothing else.
var _plain_mesh: ArrayMesh
var _plain_at := Vector2i.ZERO
var _sections := {}
var _live_sections := {}
var _pending_sections: Array[Vector2i] = []
var _section_center := Vector2i(-999, -999)
var _own_scatter := {}


## Load near meshes first, keep a two-chunk view radius and release distant geometry; then the same for the sections'
## scatter.
func stream_at(parent: Node3D, tile: Vector2i, immediate := false) -> void:
	_stream_sections(parent, tile, immediate)
	var center := Vector2i(floori(float(tile.x) / CHUNK), floori(float(tile.y) / CHUNK))
	if center != _stream_center:
		_stream_center = center
		for key: Vector2i in _live_chunks.keys():
			var diff := (key - center).abs()
			if maxi(diff.x, diff.y) > 2:
				_live_chunks[key].queue_free()
				_live_chunks.erase(key)
		_pending_chunks.clear()
		for y in range(-2, 3):
			for x in range(-2, 3):
				var key := center + Vector2i(x, y)
				if key.x < -1 or key.y < -1 or key.x * CHUNK >= w + MARGIN or key.y * CHUNK >= h + MARGIN or _live_chunks.has(key):
					continue
				_pending_chunks.append(key)
		_pending_chunks.sort_custom(func(a: Vector2i, b: Vector2i): return a.distance_squared_to(center) < b.distance_squared_to(center))
	while not _pending_chunks.is_empty():
		var key: Vector2i = _pending_chunks[0]
		if immediate and key.distance_squared_to(center) > 2:
			return
		_pending_chunks.pop_front()
		var p := key * CHUNK
		var root := Node3D.new()
		parent.add_child(root)
		_live_chunks[key] = root
		if _plain(p):
			# (plain sand: the shared flat chunk, moved here; costs nothing to make)
			if _plain_mesh == null:
				_plain_mesh = _chunk(p.x, p.y, p.x + CHUNK, p.y + CHUNK, [])[0]
				_plain_at = p
			root.position = Vector3(p.x - _plain_at.x, 0, p.y - _plain_at.y)
			_place(root, _plain_mesh, materials[0])
			continue
		var meshes := _chunk(p.x, p.y, mini(p.x + CHUNK, w + MARGIN), mini(p.y + CHUNK, h + MARGIN), _stream_faces.get(p, []))
		_grids = {}
		_place(root, meshes[0], materials[0])
		if meshes[1] != null:
			_place(root, meshes[1], materials[1])
		if not immediate:
			return


## Whether the chunk at p is all plain sand: a whole chunk, clear of every set piece (a margin round them too).
func _plain(p: Vector2i) -> bool:
	if regions.is_empty() or _stream_faces.has(p):
		return false
	var area := Rect2i(p, Vector2i(CHUNK, CHUNK))
	for r: Rect2i in regions:
		if r.grow(1).intersects(area):
			return false
	return true


func _stream_sections(parent: Node3D, tile: Vector2i, immediate: bool) -> void:
	if _sections.is_empty():
		return
	var cell := Vector2i(floori(float(tile.x) / Desert.SECTION), floori(float(tile.y) / Desert.SECTION))
	if cell != _section_center or immediate:
		_section_center = cell
		var keep := _reach(tile, SECTION_KEEP)
		for c: Vector2i in _live_sections.keys():
			if not keep.intersects(_section_rect(c)):
				_live_sections[c].queue_free()
				_live_sections.erase(c)
		var want := _reach(tile, 0)
		_pending_sections.clear()
		for c: Vector2i in _sections:
			if not _live_sections.has(c) and want.intersects(_section_rect(c)):
				_pending_sections.append(c)
		_pending_sections.sort_custom(func(a: Vector2i, b: Vector2i): return a.distance_squared_to(cell) < b.distance_squared_to(cell))
	while not _pending_sections.is_empty():
		var c: Vector2i = _pending_sections.pop_front()
		_live_sections[c] = _build_section(parent, _sections[c])
		if not immediate:
			return


func _reach(tile: Vector2i, extra: int) -> Rect2i:
	var r := SECTION_REACH + Vector4i(extra, extra, extra, extra)
	return Rect2i(tile.x - r.x, tile.y - r.y, r.x + r.z + 1, r.y + r.w + 1)


func _section_rect(c: Vector2i) -> Rect2i:
	return Rect2i(c * Desert.SECTION, Vector2i(Desert.SECTION, Desert.SECTION))


## One section's scatter, from its (possibly shared) MultiMeshes, placed at the section's corner. A shared tile's are
## laid as it was saved, so the section's own transform turns (and mirrors) them into its orientation.
func _build_section(parent: Node3D, rec: Dictionary) -> Node3D:
	var key: String = rec["key"]
	var shared := not key.begins_with("cell:")
	var store: Dictionary = _shared_scatter if shared else _own_scatter
	if not store.has(key):
		store[key] = _scatter_meshes(_saved_items(key) if shared else rec["items"], key)
	var root := Node3D.new()
	root.name = "DesertSection_%d_%d" % [rec["cell"].x, rec["cell"].y]
	var o := Vector2(rec["origin"])
	if shared:
		# (where the tile's own corner and axes land, turned: desert_tiles.gd turn_point)
		var t := int(rec["turn"])
		var at := Tiles.turn_point(Vector2.ZERO, t)
		var across := Tiles.turn_point(Vector2.RIGHT, t) - at
		var down := Tiles.turn_point(Vector2.DOWN, t) - at
		root.transform = Transform3D(Basis(Vector3(across.x, 0, across.y), Vector3.UP, Vector3(down.x, 0, down.y)),
			Vector3(o.x + at.x, 0, o.y + at.y))
	else:
		root.position = Vector3(o.x, 0, o.y)
	parent.add_child(root)
	for part: Array in store[key]:
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = part[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if part[2] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = part[3]
		root.add_child(mi)
	return root


## A saved tile's scatter as it was saved: tiles by kind.
static func _saved_items(tile: String) -> Dictionary:
	var out := {}
	for kind: String in Tiles.KINDS:
		out[kind] = Tiles.TILES[tile][kind].map(func(q: Array): return Vector2i(q[0], q[1]))
	return out


## The MultiMeshes of a section's scatter (tiles inside the section, by kind), in section coordinates.
static func _scatter_meshes(items: Dictionary, key: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = key.hash()
	var by := {}
	var add := func(name: String, xf: Transform3D) -> void:
		if not by.has(name):
			by[name] = []
		by[name].append(xf)
	var dry_h := [VA.dry_grass(0).get_aabb().size.y, VA.dry_grass(1).get_aabb().size.y]
	for q: Vector2i in items.get("grass", []):
		for k in (2 if rng.randf() < 0.35 else 1):
			var at := Vector3(q.x + 0.5 + rng.randf_range(-0.3, 0.3), 0, q.y + 0.5 + rng.randf_range(-0.3, 0.3))
			var v := (q.x + q.y + k) % 2
			add.call("dry_grass_%d" % v, _xf(at, rng.randf() * TAU, rng.randf_range(0.30, 0.56) / float(dry_h[v])))
	for q: Vector2i in items.get("pebbles", []):
		_pebbles(add, Vector3(q.x + 0.5, 0, q.y + 0.5), rng)
	for q: Vector2i in items.get("rocks", []):
		var name: String = LOW_ROCKS[rng.randi_range(0, LOW_ROCKS.size() - 1)]
		var s := minf(VA.fit_scale(name, -1.0, rng.randf_range(0.85, 1.0)), VA.fit_scale(name, rng.randf_range(0.45, 0.7)))
		add.call(name, _xf(Vector3(q.x + 0.5, -VA.aabb(name).position.y * s - 0.03, q.y + 0.5), rng.randf() * TAU, s))
		if rng.randf() < 0.7:
			_pebbles(add, Vector3(q.x + 0.5 + rng.randf_range(-0.6, 0.6), 0, q.y + 1.2), rng)
	for q: Vector2i in items.get("shrubs", []):
		var s := minf(VA.fit_scale("bush_2", rng.randf_range(0.45, 0.7)), VA.fit_scale("bush_2", -1.0, 0.9))
		add.call("bush_2", _xf(Vector3(q.x + 0.5, -VA.aabb("bush_2").position.y * s, q.y + 0.5), rng.randf() * TAU, s))
	for q: Vector2i in items.get("cacti", []):
		var name := "cactus_%d" % rng.randi_range(1, 3)
		var s := minf(VA.fit_scale(name, rng.randf_range(0.9, 1.7)), VA.fit_scale(name, -1.0, 0.95))
		add.call(name + "!", _xf(Vector3(q.x + 0.5, -VA.aabb(name).position.y * s, q.y + 0.5), rng.randf() * TAU, s))
	var out := []
	for name: String in by:
		var asset := name.trim_suffix("!")
		var mesh: Mesh = VA.dry_grass(int(asset.right(1))) if asset.begins_with("dry_grass_") else VA.mesh(asset)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = by[name].size()
		for i in by[name].size():
			mm.set_instance_transform(i, by[name][i])
		out.append([mesh, mm, name.ends_with("!"), VA.WIND_CULL_MARGIN])
	return out


static func _pebbles(add: Callable, c: Vector3, rng: RandomNumberGenerator) -> void:
	for k in rng.randi_range(2, 3):
		var name: String = PEBBLES[rng.randi_range(0, PEBBLES.size() - 1)]
		var s := minf(VA.fit_scale(name, -1.0, rng.randf_range(0.12, 0.3)), VA.fit_scale(name, 0.14))
		var at := c + Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
		add.call(name, _xf(at - Vector3(0, VA.aabb(name).position.y * s + 0.02, 0), rng.randf() * TAU, s))


static func _xf(pos: Vector3, rot_y: float, s: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rot_y).scaled(Vector3(s, s, s)), pos)
