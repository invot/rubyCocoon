extends "res://scripts/gfx/room_builder_dressing.gd"

const JailProps = preload("res://scripts/gfx/jail_props.gd")



## The rooms that build themselves another way (a round chamber, an open deck, a cavern): built here, and true.
func _special() -> bool:
	var room: Dictionary = map.get("room", {})
	if room.has("round"):
		# a round chamber builds itself (round_chamber.gd): only its doorways' stone portals here, in its round wall
		for e: Vector2i in map.get("exits", {}):
			_portal(e.x, e.y, e.y == 0 or e.y == h - 1)
		for y in _row_meshers:
			var rmi := MeshInstance3D.new()
			rmi.mesh = (_row_meshers[y] as Mesher).mesh()
			(rows[y] as Node3D).add_child(rmi)
		return true
	if room.get("open", false):
		# Open decks keep their existing floor and railings; only add the shared stairwell.
		_stairs()
		var stairs := MeshInstance3D.new()
		stairs.mesh = floor_mesher.mesh()
		parent.add_child(stairs)
		return true
	if room.get("cavern", false):
		_cavern()
		# (DunGen's props in a cave: barrels, kegs, crates, candles, bones … stand on the cave floor's own level)
		_furniture()
		# (a cave's own railings, scenes a rope bridge won't do for: the cave's builder has no rails of its own)
		_rails()
		_stairs()
		var rail_mesh := floor_mesher.mesh()
		if rail_mesh.get_surface_count() > 0:
			var rails_node := MeshInstance3D.new()
			rails_node.mesh = rail_mesh
			parent.add_child(rails_node)
		return true
	return false


## An ordinary room's steps, in order.
func _build_steps() -> Array[Callable]:
	var room: Dictionary = map.get("room", {})
	var out: Array[Callable] = [_floors, _levels, _daises, _rails, _stairs, _plan_cubbies, _window_boxes, _walls, _furniture, _rugs,
		_stalls, _counters]
	if scaraba_textiles and not parlour and not room.get("art_walls", false):
		out.append(_scaraba_wall_textiles)
	if room.has("stage_gear"):
		out.append(ConcertHall.dress_stage.bind(self))
	if room.get("jail", false):
		out.append(JailProps.dress.bind(self))
	elif room.get("art_walls", false):
		out.append(_art_walls)
	elif parlour:
		out.append(_parlour_decor)
	else:
		out.append(_wall_decor)
	if mission:
		out.append(_mission_decor)
	if adobe:
		out.append(_adobe_decor)
	if ancient:
		out.append(_pilasters)
	if room.has("air_emblems"):
		out.append(_air_emblems)
	out.append(_hotel_details)
	out.append(_lights)
	if room.has("wood"):
		out.append(_one_wood.bind(parent))
	return out


## The floor and each row's walls, made into meshes once every step has added to them.
func _finish_meshes() -> void:
	var fm := MeshInstance3D.new()
	fm.mesh = floor_mesher.mesh()
	parent.add_child(fm)
	for y in _row_meshers:
		var mi := MeshInstance3D.new()
		mi.mesh = (_row_meshers[y] as Mesher).mesh()
		(rows[y] as Node3D).add_child(mi)
	if map["room"].get("mirror_wall", false):
		_build_mirror_wall(fm)


## Reflected meshes share the actual room and clothing resources in the same view.
func _build_mirror_wall(floor_mesh: MeshInstance3D) -> void:
	_mirror_space = Node3D.new()
	_mirror_space.name = "StudioReflection"
	var sources := [floor_mesh]
	for node in parent.get_children():
		if node is MeshInstance3D and node.has_meta("furniture_origin"):
			sources.append(node)
	_mirror_space.transform = Transform3D(Basis.from_scale(Vector3(1.0, 1.0, -1.0)), Vector3(0.0, 0.0, 2.0 * MIRROR_Z))
	parent.add_child(_mirror_space)
	for source in sources:
		var copy := source.duplicate(0) as MeshInstance3D
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mirror_space.add_child(copy)
	var span := float(w - 1)
	var depth := float(h) - MIRROR_Z
	var frame := wall_surface("wall_wood", Color("#8c624b"))
	_mirror_panel(Vector3(w * 0.5, H * 0.5, MIRROR_Z - depth), Vector3(span, H, 0.12), frame)
	var mask := StandardMaterial3D.new()
	mask.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mask.albedo_color = Color("#0d0a10")
	_mirror_panel(Vector3(w * 0.5, H + 0.01, MIRROR_Z - depth * 0.5), Vector3(span + 0.18, 0.022, depth), mask)
	for x in [0.5, float(w) - 0.5]:
		_mirror_panel(Vector3(x, H * 0.5, MIRROR_Z - depth * 0.5), Vector3(0.18, H, depth), frame)
	for y in [0.045, H - 0.045]:
		_mirror_panel(Vector3(w * 0.5, y, MIRROR_Z + 0.015), Vector3(span, 0.09, 0.12), frame)
	for x in range(1, w - 1, 2):
		_mirror_panel(Vector3(x + 0.5, H * 0.5, MIRROR_Z + 0.015), Vector3(0.035, H, 0.035), frame)
	var glass := StandingMirror.silvered().duplicate() as StandardMaterial3D
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_color = Color(0.83, 0.94, 1.0, 0.20)
	_mirror_panel(Vector3(w * 0.5, H * 0.5, MIRROR_Z), Vector3(span - 0.18, H - 0.15, 0.01), glass)


func _mirror_panel(at: Vector3, size: Vector3, material: Material) -> void:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = material
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func add_mirror_actor(actor: Node3D) -> void:
	if _mirror_space == null or not actor.has_meta("skeleton"):
		return
	var body := actor.get_node("Body") as Node3D
	var copy := body.duplicate(0) as Node3D
	var skeleton := actor.get_meta("skeleton") as Skeleton3D
	var copy_skeleton := copy.get_node(body.get_path_to(skeleton)) as Skeleton3D
	for mesh: MeshInstance3D in copy.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mirror_space.add_child(copy)
	_mirror_actors.append({"actor": actor, "body": body, "copy": copy, "skeleton": skeleton, "copy_skeleton": copy_skeleton})


## How opaque something `dx` tiles to the side of the player and `dz` ahead of them (towards the camera) should be.
func _cone(dx: float, dz: float) -> float:
	var a := clampf(1.0 - (dz - 0.4) / 0.5, 0.0, 1.0)
	var half := CONE_BASE + maxf(dz, 0.0) * CONE_SLOPE
	return lerpf(a, 1.0, clampf((dx - half) / CONE_SOFT, 0.0, 1.0))


## Moves each tall piece's opacity towards where the player at `p` wants it (call every frame).
func fade(p: Vector3, delta: float) -> void:
	for reflection in _mirror_actors:
		if not is_instance_valid(reflection["actor"]):
			reflection["copy"].hide()
			continue
		reflection["copy"].transform = reflection["actor"].transform * reflection["body"].transform
		var source: Skeleton3D = reflection["skeleton"]
		var reflected: Skeleton3D = reflection["copy_skeleton"]
		for i in source.get_bone_count():
			reflected.set_bone_pose(i, source.get_bone_pose(i))
	# the first call (on entering) sets them straight away
	var step := 1.0 if _snap else delta * FADE_SPEED
	_snap = false
	for prop: Dictionary in _props:
		var dx := maxf(0.0, absf(float(prop["x"]) - p.x) - float(prop["half_w"]))
		var target := _cone(dx, float(prop["z"]) - p.z)
		var pa: float = prop["a"]
		if pa == target:
			continue
		pa = move_toward(pa, target, step)
		prop["a"] = pa
		for gi in prop["nodes"]:
			if is_instance_valid(gi):
				(gi as GeometryInstance3D).transparency = 1.0 - pa
				(gi as GeometryInstance3D).visible = pa > 0.02


## Makes a tall piece standing on tiles `lo` .. `lo + size` (with the things on it, `nodes`) fade (see fade).
func add_prop(nodes: Array, lo: Vector2i, size: Vector2) -> void:
	_props.append({"nodes": nodes, "x": lo.x + size.x / 2.0, "z": lo.y + size.y / 2.0, "half_w": size.x / 2.0 - 0.5, "a": 1.0})


## Puts `node` on wall tile (x, y), in its row.
func _attach(_x: int, y: int, node: Node3D) -> void:
	_wall_used[Vector2i(_x, y)] = true
	_row(y)
	(rows[y] as Node3D).add_child(node)


# ---------------------------------------------------------------- rooms
func code(x: int, y: int) -> int:
	return MapGen.get_t(map, x, y)


func wallish(x: int, y: int) -> bool:
	return _walled(map, Vector2i(x, y))


## The kind of room a tile is in, or "" for walls and the outside.
func zone(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= w or y >= h or wallish(x, y) or code(x, y) == MapGen.IVOID:
		return ""
	var zr: Array = map.get("zone_rows", [])
	if y < zr.size() and x < String(zr[y]).length():
		var ch: String = String(zr[y])[x]
		if ZONE_CHARS.has(ch):
			return ZONE_CHARS[ch]
	return default_zone


## The room on side `d` of wall tile (x, y), towards `half` (the other way along the wall) if straight across is
## another wall.
func zone_side(x: int, y: int, d: Vector2i, half: Vector2i) -> String:
	var z := zone(x + d.x, y + d.y)
	if z == "":
		z = zone(x + d.x + half.x, y + d.y + half.y)
	if z == "":
		z = zone(x + half.x, y + half.y)
	return z if z != "" else default_zone


## This building's pick of a zone's textures: the template's own choice, else one of the zone's, by the building.
func _pick(z: String, what: String) -> String:
	if map.get("parent", "") == "kelpwick" and what == "wall":
		return "kelpwood"
	var own: String = map.get("room", {}).get(what + "_tex", {}).get(z, "")
	if own == "":
		# ("*" lays one finish in every zone of the room)
		own = map.get("room", {}).get(what + "_tex", {}).get("*", "")
	if own != "":
		return own
	var opts: Array = ZONES.get(z, ZONES["shop"])[what]
	return opts[absi(hash(z + what) + pick_seed) % opts.size()]


func floor_mat(z: String) -> Material:
	return floor_surface("floor_ancient" if ancient else _pick(z, "floor"), floor_tint)


## All natural caves use Dustwell's continuous rock walls and dirt floors.
func _cavern() -> void:
	preload("res://scripts/gfx/well_cave.gd").build(self)


func wall_mat(z: String) -> Material:
	if ancient:
		return wall_surface("blocks" if blocks else "ashlar", stone)
	if home and not adobe and not mission:
		return _home_wall(_pick(z, "wall"))
	if adobe or z in ["shop", "hall", "back", "office", "diner"]:
		return wall_surface(_pick(z, "wall"), tint)
	# a room that names its own wall texture (a dungeon's bricks, boards or plaster, "wall_tex": DunGen's wall
	# material) wears its "wall" colour, so the material and the colour picked there both show
	var own_walls: Dictionary = map.get("room", {}).get("wall_tex", {})
	if own_walls.has(z) or own_walls.has("*"):
		var tex := _pick(z, "wall")
		var colour := Color.WHITE.lerp(Color(str(map["room"].get("wall", "#ffffff"))), 0.7)
		# (a material picked by name shows its pattern: bricks, tiles or boards; the towns' rooms stay smooth)
		if PATTERNED_WALLS.has(tex):
			return _patterned(PATTERNED_WALLS[tex], Color(WALL_COLOURS[tex]) * colour)
		return wall_surface(tex, colour)
	return wall_surface(_pick(z, "wall"), Color.WHITE)


## Whether (x, y) is part of a stage room's stairwell down: open, with no floor over it.
func _stairwell_at(x: int, y: int) -> bool:
	return has_flights(map) and code(x, y) == MapGen.STAIRS_DOWN


## Whether the point (px, pz) is over a stairwell down: in one of its tiles, or where it reaches on into the walls
## beside it and at its end (see _stair_fit).
func _over_well(px: float, pz: float) -> bool:
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var x: int = floori(px) + dx
			var y: int = floori(pz) + dy
			if not _stairwell_at(x, y):
				continue
			var run := _stair_run(x, y)
			var fit := _stair_fit(x, y, run)
			var d := Vector3(px - x - 0.5, 0, pz - y - 0.5)
			var across := d.dot(run[3])
			var up := d.dot(run[2])
			if across > float(fit[0]) and across < float(fit[1]) and up > -0.5 and up < 0.5 + float(fit[2]):
				return true
	return false


func _floors() -> void:
	var edge := surface("cut", Color("#2a221e"))
	for y in h:
		for x in w:
			var c := code(x, y)
			# (a pool of water is sunk below the floor: world.gd _build_room)
			# (in a room of several levels there's a floor under its water: tide_water.gd draws the water)
			if c in [MapGen.RING, MapGen.LAVA, MapGen.IVOID] or (c == MapGen.WATER and (not Elev.has(map) or map.get("room", {}).has("dais"))):
				continue
			if sunk_basin(map, Vector2i(x, y)):
				# (a wall fall's basin, sunk to the pool's floor: its water is the pool's)
				_floor_quad(x, y, 0.0, 0.0, 1.0, 1.0, zone(x, y), _lowest())
				continue
			if _sunk_detail(x, y):
				if map.get("room", {}).has("dais") and Elev.ramp_dir(map, Vector2i(x, y)) != Vector2i.ZERO:
					# (a platform's steps stand on the floor below; _steps builds them up from it)
					_floor_quad(x, y, 0.0, 0.0, 1.0, 1.0, zone(x, y), Elev.edge(map, Vector2i(x, y), -Elev.ramp_dir(map, Vector2i(x, y))))
				continue
			if y == h - 1:
				# the open front: the floor stops half way across the row, in a dark edge (under the end of a side
				# wall, only on the room's side of it)
				var z0 := zone(x, y) if not c in WALLISH else zone(x, y - 1)
				var x0 := 0.0
				var x1 := 1.0
				if z0 == "" and c in WALLISH:
					if zone(x + 1, y - 1) != "":
						z0 = zone(x + 1, y - 1)
						x0 = 0.5
					elif zone(x - 1, y - 1) != "":
						z0 = zone(x - 1, y - 1)
						x1 = 0.5
				if z0 == "":
					continue
				var front := Elev.surface(map, Vector2i(x, y))
				_floor_quad(x, y, x0, 0.0, x1 - x0, 0.5, z0, front)
				floor_mesher.quad("edge", edge, [Vector3(x + x0, front, y + 0.5), Vector3(x + x1, front, y + 0.5), Vector3(x + x1, _lowest() - EDGE, y + 0.5),
					Vector3(x + x0, _lowest() - EDGE, y + 0.5)], Vector3.BACK, Vector3.RIGHT, Vector3.DOWN)
				continue
			if _stairwell_at(x, y):
				# a hole in the floor: the stairs down go down into it (see world.gd _stairwell)
				continue
			if not c in WALLISH:
				var lv := Elev.surface(map, Vector2i(x, y))
				if map.get("room", {}).has("dais") and Elev.ramp_dir(map, Vector2i(x, y)) != Vector2i.ZERO:
					# (a platform's steps stand on the floor below; _steps builds them up from it)
					lv = Elev.edge(map, Vector2i(x, y), -Elev.ramp_dir(map, Vector2i(x, y)))
				_floor_quad(x, y, 0.0, 0.0, 1.0, 1.0, zone(x, y), lv)
				continue
			if c in DIAGS:
				# each half of the tile takes the floor of the room on its side of the diagonal
				for side in _diag_sides(x, y):
					var zz: String = side[1]
					if zz != "":
						_floor_tri(side[0], zz, _foot(x, y))
				continue
			# under a wall: each quarter takes the floor of the room beside it (none where a stairwell runs on up to
			# the wall)
			for q in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
				if _over_well(x + 0.5 + q.x * 0.25, y + 0.5 + q.y * 0.25):
					continue
				if code(x + q.x, y + q.y) in DIAGS and _diag_joins(x + q.x, y + q.y, x, y):
					# a diagonal wall carries on from this tile's centre to its corner: the quarter is cut in two
					var c0 := Vector3(x + 0.5, 0, y + 0.5)
					var k := c0 + Vector3(q.x, 0, q.y) * 0.5
					var za := zone(x + q.x, y)
					var zb := zone(x, y + q.y)
					if za != "":
						_floor_tri([c0, c0 + Vector3(q.x * 0.5, 0, 0), k], za)
					if zb != "":
						_floor_tri([c0, c0 + Vector3(0, 0, q.y * 0.5), k], zb)
					continue
				var from := Vector2i(x + q.x, y)
				var z := zone(from.x, from.y)
				if z == "":
					from = Vector2i(x, y + q.y)
					z = zone(from.x, from.y)
				if z == "":
					from = Vector2i(x + q.x, y + q.y)
					z = zone(from.x, from.y)
				if z == "":
					continue
				_floor_quad(x, y, 0.0 if q.x < 0 else 0.5, 0.0 if q.y < 0 else 0.5, 0.5, 0.5, z, Elev.surface(map, from))


func _floor_quad(x: int, y: int, ox: float, oz: float, sx: float, sz: float, z: String, lv := 0.0) -> void:
	var x0 := x + ox
	var z0 := y + oz
	# The hearth's two occupied squares replace the room finish with tile, never an overlay on wood.
	var hearth := code(x, y) == MapGen.FIREPLACE
	var key := "floor_hearth_tiles" if hearth else "floor_" + z
	var material := floor_surface("floor_tiles") if hearth else floor_mat(z)
	floor_mesher.quad(key, material, [Vector3(x0, lv, z0), Vector3(x0 + sx, lv, z0), Vector3(x0 + sx, lv, z0 + sz),
		Vector3(x0, lv, z0 + sz)], Vector3.UP, Vector3.RIGHT, Vector3.BACK)


func _floor_tri(pts: Array, z: String, lv := 0.0) -> void:
	var up := Vector3(0, lv, 0)
	floor_mesher.tri("floor_" + z, floor_mat(z), pts.map(func(q: Vector3) -> Vector3: return q + up), Vector3.UP, Vector3.RIGHT, Vector3.BACK)


# ---------------------------------------------------------------- rooms of several levels (a room's "heights")
## True for a tile _levels draws itself, not _floors: a flight of steps, or a metal lattice (and a stretch of path
## that sinks under a wall fall: tide_water.gd draws it).
func _sunk_detail(x: int, y: int) -> bool:
	var p := Vector2i(x, y)
	return Elev.ramp_dir(map, p) != Vector2i.ZERO or map.get("lattices", {}).has(p) or rising_path(map, p)


## The lowest floor in the room.
func _lowest() -> float:
	if _low_y == INF:
		_low_y = 0.0
		for y in h:
			for x in w:
				_low_y = minf(_low_y, Elev.plane(map, Vector2i(x, y), 0.5, 0.5))
	return _low_y if Elev.has(map) else 0.0


## How far down the wall in tile (x, y) has to reach: the lowest floor next to it.
func _foot(x: int, y: int) -> float:
	if not Elev.has(map):
		return 0.0
	var foot := Elev.surface(map, Vector2i(x, y))
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var q := Vector2i(x + dx, y + dy)
			if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or code(q.x, q.y) in WALLISH or code(q.x, q.y) == MapGen.IVOID:
				continue
			var low := Elev.surface(map, q)
			if Elev.ramp_dir(map, q) != Vector2i.ZERO:
				low = minf(Elev.edge(map, q, Elev.ramp_dir(map, q)), Elev.edge(map, q, -Elev.ramp_dir(map, q)))
			if sunk_tile(map, q):
				low = _lowest()
			foot = minf(foot, low)
	return foot


## Where a room's levels meet: the stone faces of each drop with a pale coping along its top, flights of steps on its
## ramps, and metal lattices.
func _levels() -> void:
	if not Elev.has(map):
		return
	var face: Material = surface("drop", stone.darkened(0.2))
	var coping: Material = surface("coping", stone.lightened(0.14))
	var tread: Material = surface("tread", stone.lightened(0.04))
	if map.get("room", {}).has("dais"):
		# a platform's sides and steps are wood, its lip painted trim
		face = _rail_mat()
		coping = _trim_mat()
		tread = _rail_mat()
	var iron := surface("lattice", Color("#6f7f86"))
	var rim := surface("lattice_rim", Color("#b08840"))
	for y in h:
		for x in w:
			var p := Vector2i(x, y)
			if code(x, y) in WALLISH or code(x, y) == MapGen.IVOID:
				continue
			var c := Vector3(x + 0.5, 0, y + 0.5)
			if Elev.ramp_dir(map, p) != Vector2i.ZERO:
				_steps(p, c, tread)
				continue
			if map.get("lattices", {}).has(p):
				_lattice(p, c, iron, rim)
				continue
			if sunk_tile(map, p):
				continue
			var top := Elev.surface(map, p)
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = p + d
				if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or code(q.x, q.y) in WALLISH or code(q.x, q.y) == MapGen.IVOID:
					continue
				# (a lattice is open underneath, so the walkway it joins shows its end; so is the shaft a rising path
				# moves in, with no coping across the path where its slab meets it)
				var open_under: bool = map.get("lattices", {}).has(q) or rising_path(map, q)
				var low := _lowest() if open_under or sunk_basin(map, q) else Elev.edge(map, q, -d)
				# (the sides of steps inset into a platform run down to the floor they start from)
				if map.get("room", {}).has("dais") and Elev.ramp_dir(map, q) != Vector2i.ZERO:
					# (nothing where the steps arrive at the top, the user's direction: no trim on that threshold)
					if Elev.ramp_dir(map, q) == -d:
						continue
					low = Elev.edge(map, q, -Elev.ramp_dir(map, q))
				if low >= top - 0.01:
					continue
				var out := Vector3(d.x, 0, d.y)
				var along := Vector3(absf(d.y), 0, absf(d.x))
				# (carried on to the face of a wall it runs into)
				var a := c + out * 0.5 - along * (0.5 + _into_wall(p, q, -Vector2i(along.x, along.z)))
				var b := c + out * 0.5 + along * (0.5 + _into_wall(p, q, Vector2i(along.x, along.z)))
				if map.get("room", {}).get("balcony", false):
					low = maxf(low, top - 0.18)
				floor_mesher.quad("drop", face, [a + Vector3(0, low, 0), b + Vector3(0, low, 0), b + Vector3(0, top, 0), a + Vector3(0, top, 0)], out, along, Vector3.DOWN)
				if not open_under:
					floor_mesher.box("coping", coping, c + out * 0.47 + Vector3(0, top + 0.02, 0), Vector3(0.1, 0.05, 0.1) + along * 0.96)


## How far a drop between tiles p and q runs on past their side `s`: to the wall's face if both have a wall there.
func _into_wall(p: Vector2i, q: Vector2i, s: Vector2i) -> float:
	return 0.4 if code(p.x + s.x, p.y + s.y) in WALLISH and code(q.x + s.x, q.y + s.y) in WALLISH else 0.0


## A ramp's flight of steps, solid down to the floor below it, reaching back to the wall on either side.
func _steps(p: Vector2i, c: Vector3, tread: Material) -> void:
	var d := Elev.ramp_dir(map, p)
	var up := Vector3(d.x, 0, d.y)
	var across := Vector2i(absi(d.y), absi(d.x))
	var side := Vector3(across.x, 0, across.y)
	var lo := Elev.edge(map, p, -d)
	var hi := Elev.edge(map, p, d)
	var a := 0.5 + (0.4 if code(p.x - across.x, p.y - across.y) in WALLISH else 0.0)
	var b := 0.5 + (0.4 if code(p.x + across.x, p.y + across.y) in WALLISH else 0.0)
	if map.get("room", {}).has("dais"):
		# a platform's steps (the user's direction, 2026-11-15: steep, two big treads): rising over the middle of the tile, so whoever stands on its middle is level with them, with a short
		# landing at the top
		# (2026-11-15: larger still, the user's direction: two big steps up)
		var run := 0.6
		var k := 2
		# (the same boards as the floor, the user's direction)
		tread = floor_mat(zone(p.x, p.y))
		for i in k:
			var top := lerpf(lo, hi, float(i + 1) / k)
			var at := c + up * (-run / 2.0 + (i + 0.5) * run / k) + side * (b - a) / 2.0
			floor_mesher.box("tread", tread, at + Vector3(0, (top + lo) / 2.0, 0), up.abs() * (run / k) + side * (a + b) + Vector3(0, top - lo, 0))
		floor_mesher.box("tread", tread, c + up * (run / 2.0 + (0.5 - run / 2.0) / 2.0) + side * (b - a) / 2.0 + Vector3(0, (hi + lo) / 2.0, 0),
			up.abs() * (0.5 - run / 2.0) + side * (a + b) + Vector3(0, hi - lo, 0))
		return
	var n := 4
	for i in n:
		var t := lerpf(lo, hi, float(i + 1) / n)
		var at := c + up * (-0.5 + (i + 0.5) / n) + side * (b - a) / 2.0
		var height := t - _lowest()
		floor_mesher.box("tread", tread, at + Vector3(0, _lowest() + height / 2.0, 0), up.abs() * (1.0 / n) + side * (a + b) + Vector3(0, height, 0))


## A metal lattice in a walkway: a brass rim and crossed iron bars, the water showing through.
func _lattice(p: Vector2i, c: Vector3, iron: Material, rim: Material) -> void:
	var y := Elev.surface(map, p) - 0.03
	_floor_quad(p.x, p.y, 0.0, 0.0, 1.0, 1.0, zone(p.x, p.y), _lowest())
	for s in [-1.0, 1.0]:
		floor_mesher.box("lattice_rim", rim, c + Vector3(s * 0.45, y, 0), Vector3(0.1, 0.06, 1.0))
		floor_mesher.box("lattice_rim", rim, c + Vector3(0, y, s * 0.45), Vector3(1.0, 0.06, 0.1))
	for i in 5:
		var o := -0.32 + i * 0.16
		floor_mesher.box("lattice", iron, c + Vector3(o, y - 0.005, 0), Vector3(0.05, 0.05, 0.84))
		floor_mesher.box("lattice", iron, c + Vector3(0, y - 0.005, o), Vector3(0.84, 0.05, 0.05))


## A diagonal tile's two halves: [[three corners], the room's kind on that side]. "/" (IDIAG_A) splits the tile from
## its bottom-left to its top-right corner, "\\" (IDIAG_B) from its top-left to its bottom-right.
func _diag_sides(x: int, y: int) -> Array:
	var a := Vector3(x, 0, y)
	var b := Vector3(x + 1, 0, y)
	var c := Vector3(x + 1, 0, y + 1)
	var d := Vector3(x, 0, y + 1)
	if code(x, y) == MapGen.IDIAG_A:
		return [[[a, b, d], _first_zone([Vector2i(x - 1, y), Vector2i(x, y - 1)])],
			[[b, c, d], _first_zone([Vector2i(x + 1, y), Vector2i(x, y + 1)])]]
	return [[[a, b, c], _first_zone([Vector2i(x + 1, y), Vector2i(x, y - 1)])],
		[[a, c, d], _first_zone([Vector2i(x - 1, y), Vector2i(x, y + 1)])]]


func _first_zone(tiles: Array) -> String:
	for t in tiles:
		var z := zone(t.x, t.y)
		if z != "":
			return z
	return ""


## Whether the diagonal wall in tile (dx, dy) runs on into the wall tile (wx, wy) next to it corner to corner.
func _diag_joins(dx: int, dy: int, wx: int, wy: int) -> bool:
	if not wallish(wx, wy) or code(wx, wy) in DIAGS:
		return false
	var o := Vector2i(wx - dx, wy - dy)
	if code(dx, dy) == MapGen.IDIAG_A:
		return o == Vector2i(1, -1) or o == Vector2i(-1, 1)
	return o == Vector2i(1, 1) or o == Vector2i(-1, -1)
