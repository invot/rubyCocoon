extends "res://scripts/world/terrain_mesh.gd"
## Generate only the terrain meshes near the hero on the continuous desert map.
const Desert = preload("res://scripts/world/scaraba_desert.gd")


func reveal_trail() -> void:
	elev_map["desert_trail_open"] = true
	materials[0].set_shader_parameter("scaraba_trail_open", true)


func _shape(parent: Node3D, slice_us: int) -> Dictionary:
	materials[0].set_shader_parameter("scaraba_trail", Desert.trail_texture())
	materials[0].set_shader_parameter("scaraba_size", Vector2(Desert.SIZE))
	materials[0].set_shader_parameter("scaraba_depth", Desert.TRAIL_DEPTH)
	if elev_map["desert_trail_open"]:
		reveal_trail()
	_stream_faces = await _faces(parent, slice_us, [Time.get_ticks_usec()])
	_grids = {}
	return {"chunks": [], "water": _liquid_mesh(1), "lava": null}


var _stream_faces := {}
var _live_chunks := {}
var _stream_center := Vector2i(-999, -999)
var _pending_chunks: Array[Vector2i] = []


## Load near meshes first, keep a two-chunk view radius and release distant geometry.
func stream_at(parent: Node3D, tile: Vector2i, immediate := false) -> void:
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
		var meshes := _chunk(p.x, p.y, mini(p.x + CHUNK, w + MARGIN), mini(p.y + CHUNK, h + MARGIN), _stream_faces.get(p, []))
		_grids = {}
		var root := Node3D.new()
		parent.add_child(root)
		_live_chunks[key] = root
		_place(root, meshes[0], materials[0])
		if meshes[1] != null:
			_place(root, meshes[1], materials[1])
		if not immediate:
			return
