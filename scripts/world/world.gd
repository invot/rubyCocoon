extends "res://scripts/world/world_roaming.gd"

const BelleriveRoofVista = preload("res://scripts/gfx/bellerive_roof_vista.gd")



func build(id: String, cooperative := false) -> void:
	set_process(false)
	_cooperative_build = cooperative
	_build_slice = Time.get_ticks_usec()
	_hole_position = Vector3.INF
	map_id = id
	ground_h = {}
	_lifts = PackedByteArray()
	map = MapLoader.load_map(id, GameState.flags)
	build_progress.emit(0.05)
	biome = map["biome"].duplicate(true)
	if map_id.get_slice("#", 0) in ["kelpwick", "shellhaven"]:
		biome["style"] = "roundwood" if map_id.begins_with("kelpwick") else "resort"
	elif map.has("style"):
		# a town of its own look among its biome's (Dustwell's western main street: frontier_builder.gd)
		biome["style"] = map["style"]
	interior = map["kind"] == "interior"
	_add_map_people()
	if interior:
		if map.has("spiral_building"):
			await _build_spiral_roof()
		else:
			await _build_room()
			refresh_kennel()
	else:
		await _build_outdoor_scenery()
		if map.has("streamed_desert"):
			Rubywave.build(self)
			_build_edge_veil()
		_build_obstacles()
		weapon_obstacles = WeaponObstacles.new()
		add_child(weapon_obstacles)
		weapon_obstacles.build(self)
		_build_pushables()
		_build_ripples()
		_build_boats()
		if map_id == "shellhaven":
			load("res://scripts/gfx/island_buildings.gd").beach(self)
	await _build_npcs()
	build_progress.emit(0.9)
	_build_items()
	_build_player()
	if room_walls != null and map.get("room", {}).get("mirror_wall", false):
		room_walls.add_mirror_actor(player)
		for resident in npcs.values():
			room_walls.add_mirror_actor(resident["node"])
	_build_camera()
	build_progress.emit(1.0)
	if map.get("sandstorm", false):
		_build_sandstorm()
	elif map.get("haze", false):
		# Valkoog's approach: the pyramid's storm-haze, thinner than the Dune Road's (it lifts with the air guardian)
		_build_sandstorm(true)
	if not cooperative:
		_spawn_wilds.call_deferred()
		set_process(true)


func _add_map_people() -> void:
	if bare:
		map["npcs"] = []
		map["items"] = []
	if not set_without.is_empty():
		var furniture: Dictionary = map.get("furniture", {})
		for t in furniture.keys():
			if furniture[t] in set_without:
				furniture.erase(t)
				MapGen.set_t(map, t.x, t.y, MapGen.IFLOOR)
	else:
		for n in Story.extra_npcs(map):
			map["npcs"].append(n)
	if map_id.get_slice("#", 0) == "kelpwick":
		for n in map["npcs"]:
			if n.has("look"):
				n["look"] = n["look"].duplicate()
				n["look"]["islander"] = true
				n["look"]["glasses"] = false
				n["look"].erase("hat")


func _build_outdoor_scenery() -> void:
	# Fingerprint the fresh story-adjusted layout and door paint. Unrelated
	# inventory/phone flags must not throw away an otherwise unchanged town.
	for b in map["buildings"]:
		b["locked"] = Places.door_locked(b)
	_scenery_key = map_id + ":" + str(hash(map))
	if map.has("streamed_desert") or not _restore_scenery():
		_build_environment()
		await _build_terrain()
		build_progress.emit(0.3)
		await _build_checkpoint()
		await _plan_round_huts()
		await _plan_houses()
		build_progress.emit(0.45)
		await _build_checkpoint()
		await _build_scatter()
		build_progress.emit(0.6)
		await _build_checkpoint()
		await _build_backdrop()
		build_progress.emit(0.7)
		await _build_checkpoint()
		_build_buildings()
		if map["kind"] == "town":
			await _build_street_props()
		await _build_checkpoint()
		_build_statue()
		_build_payphone()
		_capture_scenery()


## Use the actual outdoor map for the roof view and return its scenery to the street cache.
func _build_spiral_roof() -> void:
	var roof := map
	var roof_id := map_id
	map_id = roof["parent"]
	map = MapLoader.load_map(map_id, GameState.flags)
	interior = false
	_add_map_people()
	await _build_outdoor_scenery()
	var street_origin := _spiral_origin()
	for f in building_fades:
		_load_building(f)
		_set_building_opacity(f, 1.0)
		var node: Node3D = f["node"]
		node.show()
		node.process_mode = Node.PROCESS_MODE_INHERIT
		f["opacity"] = 1.0
		if f["b"].get("exterior_spiral", false):
			_roof_bird = node.get_node_or_null("Bird")
			if _roof_bird != null:
				_roof_bird.hide()
		await _build_checkpoint()
	_roof_ground = {"ground_h": ground_h, "_lifts": _lifts}
	map = roof
	map_id = roof_id
	interior = true
	doors.clear()
	ground_h = {}
	_lifts = PackedByteArray()
	_scenery_root.position = _spiral_origin() - street_origin
	var outdoor: WorldEnvironment = _scenery_root.get_node("OutdoorEnvironment")
	_roof_environment = outdoor.environment
	var vista := _roof_environment.duplicate() as Environment
	vista.sky = SkyTower.rooftop_sky()
	vista.fog_light_color = Color("#bcdce4")
	outdoor.environment = vista
	var cays := SkyTower.offshore_cays()
	cays.position = Vector3(0, _scenery_root.position.y, 0)
	add_child(cays)


func _capture_scenery() -> void:
	_scenery_root = Node3D.new()
	_scenery_root.name = "Scenery"
	var children := get_children()
	add_child(_scenery_root)
	for child in children:
		child.reparent(_scenery_root)
	if map.has("streamed_desert"):
		return
	# The live map is subsequently mutated by NPCs, pickups and puzzles. Save the
	# static construction result now, without any actor nodes or interaction state.
	_scenery_state["map"] = map.duplicate(true)


func _restore_scenery() -> bool:
	if not _scenery_cache.has(_scenery_key):
		return false
	var state: Dictionary = _scenery_cache[_scenery_key]
	_scenery_cache.erase(_scenery_key)
	_scenery_root = state["root"]
	_scenery_state["map"] = state["map"]
	for field in SCENERY_FIELDS:
		set(field, state[field].duplicate(true) if field == "map" else state[field])
	add_child(_scenery_root)
	_scenery_root.process_mode = Node.PROCESS_MODE_INHERIT
	for f in building_fades:
		f.erase("base_visible")
		if f["b"].get("knockable", false):
			doors[f["b"]["door"]] = f["b"]
	for b in map["buildings"]:
		if b["shop"] != "decor":
			doors[b["door"]] = b
	return true


## Called before this world is freed. Detached sets cannot process or retain an old World.
func retain_scenery() -> void:
	if map.has("streamed_desert") or not is_instance_valid(_scenery_root):
		return
	var state := {"root": _scenery_root}
	for field in SCENERY_FIELDS:
		state[field] = _scenery_state["map"] if field == "map" else get(field)
	if not _roof_ground.is_empty():
		state.merge(_roof_ground, true)
		_scenery_root.position = Vector3.ZERO
		(_scenery_root.get_node("OutdoorEnvironment") as WorldEnvironment).environment = _roof_environment
		if is_instance_valid(_roof_bird):
			_roof_bird.show()
	state["spinners"] = spinners.filter(func(n): return is_instance_valid(n) and _scenery_root.is_ancestor_of(n))
	state["bobbers"] = bobbers.filter(func(b): return is_instance_valid(b[0]) and _scenery_root.is_ancestor_of(b[0]))
	remove_child(_scenery_root)
	_scenery_root.process_mode = Node.PROCESS_MODE_DISABLED
	_scenery_cache[_scenery_key] = state
	_scenery_root = null
	while _scenery_cache.size() > SCENERY_CACHE_LIMIT:
		var oldest: String = _scenery_cache.keys()[0]
		(_scenery_cache[oldest]["root"] as Node3D).free()
		_scenery_cache.erase(oldest)


## Share the main thread with rendering and UI on single-threaded web exports too.
func _build_checkpoint() -> void:
	if _cooperative_build and Time.get_ticks_usec() - _build_slice >= _build_slice_us:
		await get_tree().process_frame
		_build_slice = Time.get_ticks_usec()


## Before this map goes (VT.keep_shaders). Buildings' see-through copies are on no mesh once they've faded in.
func keep_shaders() -> void:
	var extra := []
	for f in building_fades:
		if f.has("fade_materials"):
			extra.append_array(f["fade_materials"]["copies"].values())
	VT.keep_shaders(self, extra)


## Build the buildings while the screen is still dark: the ones the arrival camera can see first, then all the rest
## (hidden until their base comes into view), so none is built during play.
func prepare_arrival_view() -> void:
	_build_slice = Time.get_ticks_usec()
	for i in building_fades.size():
		_fade_buildings(0.0)
		if visible_buildings_ready():
			break
		await _build_checkpoint()
	for f in building_fades if prebuild else []:
		if is_instance_valid(f["node"]):
			continue
		_load_building(f)
		var node: Node3D = f["node"]
		node.hide()
		node.process_mode = Node.PROCESS_MODE_DISABLED
		await _build_checkpoint()
	_put_out_day_lamps()
	_warm_shaders()


## A weak phone lights no lamp under a bright sky. The glow barely shows in daylight, and everything a lamp reaches
## draws with another shader variant, which those phones' drivers compile on the spot, seconds of it on a first visit.
func _put_out_day_lamps() -> void:
	if interior or not Prefs.is_weak_phone() or float(biome.get("sun_e", 0.0)) < 1.0:
		return
	for lamp: Light3D in find_children("*", "OmniLight3D", true, false):
		lamp.hide()


func _warm_shaders() -> void:
	if not RenderingServer.get_current_rendering_method() in WARM_RENDERERS or cam == null:
		return
	# Compile the isolated fade copies behind the arrival screen as well as the
	# opaque materials. First approaching a house must not compile them mid-step.
	var fade_bindings := {}
	for f in building_fades:
		if not is_instance_valid(f["node"]):
			continue
		_set_building_opacity(f, 0.5)
		_set_building_opacity(f, 1.0)
		for binding in f["fade_materials"]["bindings"]:
			var mesh: MeshInstance3D = binding["mesh"]
			if not fade_bindings.has(mesh):
				fade_bindings[mesh] = []
			fade_bindings[mesh].append(binding)
	var seen := {}
	var mesh_keys := {}
	var candidates := 0
	var warm := Node3D.new()
	warm.name = "ShaderWarmup"
	cam.add_child(warm)
	warm.position = Vector3(0, 0, -2.0)
	var specks := Node3D.new()
	warm.add_child(specks)
	specks.position = Vector3(-0.3, 0, 0)
	specks.scale = Vector3.ONE * 0.0005
	var lamps: Array = find_children("*", "Light3D", true, false).filter(
		func(l): return (l is OmniLight3D or l is SpotLight3D) and l.visible) if cost_warm_lit else []
	var lit_specks := {}  # the specks of whatever a lamp's light falls on
	for gi in find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		if gi is MeshInstance3D:
			mesh = gi.mesh
		elif gi is MultiMeshInstance3D and gi.multimesh != null:
			mesh = gi.multimesh.mesh
		if mesh == null or gi.get_parent() == specks:
			continue
		candidates += 1
		var mats := [gi.material_override]
		if gi is MeshInstance3D:
			for i in gi.get_surface_override_material_count():
				mats.append(gi.get_surface_override_material(i))
		var key := [mesh.get_rid(), mats]
		if cost_warmup_shared:
			# Keep exact material identities and geometry formats. Only geometry data is interchangeable;
			# do not use the coarse material-feature inventory as shader equivalence.
			var rid := mesh.get_rid()
			if not mesh_keys.has(rid):
				var surfaces := []
				for surface in mesh.get_surface_count():
					if mesh is ArrayMesh:
						surfaces.append([mesh.surface_get_format(surface), mesh.surface_get_primitive_type(surface),
							mesh.surface_get_material(surface)])
					elif mesh is PrimitiveMesh:
						# Built-in primitives share one vertex layout (plus an optional UV2) and draw triangles.
						surfaces.append([mesh.add_uv2, mesh.surface_get_material(surface)])
					else:
						surfaces.append(rid)  # unknown layout: never shared
				mesh_keys[rid] = [mesh.get_class(), mesh.get_blend_shape_count() if mesh is ArrayMesh else 0, surfaces]
			key = [mesh_keys[rid], mats]
		# (an instanced batch draws with its own shader variant: its speck is a batch of one in the same format)
		var batch: MultiMesh = gi.multimesh if gi is MultiMeshInstance3D else null
		if batch != null:
			key.append([batch.transform_format, batch.use_colors, batch.use_custom_data])
		# (the hero walks past every lamp there is)
		var lamplit := not lamps.is_empty() and ((player != null and player.is_ancestor_of(gi)) or _in_lamp_light(gi, lamps))
		if seen.has(key):
			if lamplit:
				for made in seen[key]:
					lit_specks[made] = true
			continue
		var speck: GeometryInstance3D
		if batch != null:
			var one := MultiMesh.new()
			one.transform_format = batch.transform_format
			one.use_colors = batch.use_colors
			one.use_custom_data = batch.use_custom_data
			one.mesh = mesh
			one.instance_count = 1
			one.set_instance_transform(0, Transform3D.IDENTITY)
			if one.use_colors:
				one.set_instance_color(0, Color.WHITE)
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = one
			speck = mmi
		else:
			speck = MeshInstance3D.new()
			speck.mesh = mesh
		speck.material_override = gi.material_override
		speck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		specks.add_child(speck)
		if gi is MeshInstance3D:
			for i in gi.get_surface_override_material_count():
				(speck as MeshInstance3D).set_surface_override_material(i, gi.get_surface_override_material(i))
		if fade_bindings.has(gi):
			var fading_speck := speck.duplicate() as MeshInstance3D
			fading_speck.material_override = null
			for binding in fade_bindings[gi]:
				fading_speck.set_surface_override_material(binding["surface"], binding["faded"])
			specks.add_child(fading_speck)
			seen[key] = [speck, fading_speck]
		else:
			seen[key] = [speck]
		if lamplit:
			for made in seen[key]:
				lit_specks[made] = true
		if seen.size() >= WARM_LIMIT:
			break
	if not lit_specks.is_empty():
		# those a lamp reaches again, in a lamp's light (no shadow, as the street lanterns have none), out of reach of the
		# first. Lighting all of them compiled dozens of variants no screen ever drew, seconds of it on a weak phone.
		var lit := Node3D.new()
		lit.position = Vector3(0.3, 0, 0)
		lit.scale = specks.scale
		warm.add_child(lit)
		for made in lit_specks:
			lit.add_child(made.duplicate())
		var lamp := OmniLight3D.new()
		lamp.position = lit.position
		lamp.omni_range = 0.2
		lamp.light_energy = 0.05
		warm.add_child(lamp)
	cost_warmup_stats = {"shared": cost_warmup_shared, "candidates_scanned": candidates,
		"representatives": seen.size(), "hit_limit": seen.size() >= WARM_LIMIT}
	_drop_warmup(warm)


func _in_lamp_light(gi: GeometryInstance3D, lamps: Array) -> bool:
	var box := gi.global_transform * gi.get_aabb()
	for l: Light3D in lamps:
		var reach: float = l.omni_range if l is OmniLight3D else (l as SpotLight3D).spot_range
		if l.global_position.clamp(box.position, box.end).distance_to(l.global_position) <= reach:
			return true
	return false


func _drop_warmup(specks: Node3D) -> void:
	for i in 3:
		await get_tree().process_frame
	if is_instance_valid(specks):
		specks.queue_free()


func spawn_at(key, face := Vector2i.ZERO) -> void:
	var p := Vector2i(-1, -1)
	if typeof(key) == TYPE_VECTOR2I:
		p = key
	elif map["spawns"].has(key):
		p = map["spawns"][key]
	# Older saves can land on a cliff or prop after a Mesa Trail or desert layout change.
	if (map_id == "route4" or map.has("streamed_desert")) and Rect2i(0, 0, map["w"], map["h"]).has_point(p) and not _walkable(p):
		p = _free_tile_near(p, false)
	if p.x < 0 or not _walkable(p):
		p = map["spawns"].get("start", map["spawns"].values()[0] if map["spawns"].size() > 0 else Vector2i(map["w"] / 2, map["h"] / 2))
	player_pos = p
	match str(key):
		"north":
			facing = Vector2i(0, 1)
		"south":
			facing = Vector2i(0, -1)
		"west":
			facing = Vector2i(1, 0)
		"east":
			facing = Vector2i(-1, 0)
		"entry":
			facing = Vector2i(0, -1)
		"wake":
			facing = Vector2i(0, 1)
		_:
			facing = GameState.facing if typeof(key) == TYPE_VECTOR2I else Vector2i(0, 1)
	# through a door in a stage room's side wall: facing into the room
	if map.get("spawn_face", {}).has(str(key)):
		facing = map["spawn_face"][str(key)]
	if face != Vector2i.ZERO:
		facing = face
	# (a game saved while walking eight ways may still face a diagonal)
	facing = _four_way(facing)
	player.position = tile_pos(player_pos)
	VPer.face(player, facing)
	cam_target = player.position
	if map.has("streamed_desert"):
		(_ground_mesh as DesertTerrain).stream_at(self, player_pos, true)
	_place_camera(true)
	# Set the arrival pose before the viewport wakes. Main releases the walk with the fade-in.
	if typeof(key) == TYPE_STRING and key == "from_spiral" and map.has("spiral_building"):
		busy = true
		var points := _spiral_points(false)
		player.position = points[0]
		var heading: Vector3 = points[1] - points[0]
		VPer.face_yaw(player, atan2(heading.x, heading.z))
		cam_target = player.position
		_place_camera(true)
	# come in by a door, it swings shut behind you as the room fades in
	if room_walls != null and typeof(key) == TYPE_STRING and (key == "entry" or String(key).begins_with("from_")):
		for d in [-facing, Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]:
			if room_walls.door_leaves.has(p + d) and map["exits"].has(p + d):
				room_walls.shut_door(p + d)
				break
	# come out of the saloon (an exit's "face" is down; a loaded game gives none), you push out through its batwing doors
	if not interior and face == Vector2i.DOWN and typeof(key) == TYPE_VECTOR2I:
		var batwings := _batwings(p + Vector2i.UP)
		if batwings != null:
			_wait_behind_batwings(batwings, p)
	# come in by batwing doors, you walk the last step in from the doorway
	if room_walls != null and typeof(key) == TYPE_STRING and key == "entry":
		var t := p - facing
		if room_walls.door_leaves.get(t, {}).has("batwing"):
			busy = true
			var done := func() -> void: busy = false
			_walk_stairs([player.position.lerp(tile_pos(t), 0.9), player.position], {}, false, done)
	# come by a house's stairs, you're seen walking the last of them
	# ("from_below": up out of a stairwell in a building whose floors go down, map_loader.gd "descends")
	if typeof(key) == TYPE_STRING and key in ["entry", "from_above", "from_below"]:
		_arrive_by_stairs(key, p)
	# come down the well's entrance ladder: you're seen climbing down it to the cave's floor, not standing at its foot
	if typeof(key) == TYPE_STRING and key in ["entry", "start"]:
		var shaft := _shaft_way(player_pos + Vector2i(0, -1))
		if not shaft.is_empty() and player_pos == shaft["foot"]:
			_climb_shaft(shaft, false, _shaft_landed)


## The middle of tile p, on the ground: its level or ramp (elevation.gd), and a porch's deck on top.
func tile_pos(p: Vector2i) -> Vector3:
	var trail_floor := ScarabaDesert.trail_floor(p) if map.get("desert_trail_open", false) and _ground_mesh != null else 0.0
	return Vector3(p.x + 0.5, _lift(p) + float(ground_h.get(p, 0.0)) + Shoreline.bottom(map, p.x + 0.5, p.y + 0.5) + trail_floor - (SPA_SINK if _in_spa(p) else 0.0), p.y + 0.5)


func _in_spa(p: Vector2i) -> bool:
	return interior and map.get("furniture", {}).get(p, "") == "hot_tub"


## Into the spring only by its step (hotel_spa.gd _steps): onto its front-right tile from the tile below, walking
## north; out of it only back down that way.
func _spa_way(from: Vector2i, to: Vector2i) -> bool:
	if _in_spa(from) == _in_spa(to):
		return true
	var door := _spa_door()
	return (to == door and from == door + Vector2i.DOWN) or (from == door and to == door + Vector2i.DOWN)


## The spring's front-right tile, the one its step leads into.
func _spa_door() -> Vector2i:
	var best := Vector2i(-1, -1)
	for p: Vector2i in map.get("furniture", {}):
		if map["furniture"][p] == "hot_tub" and (p.y > best.y or (p.y == best.y and p.x > best.x)):
			best = p
	return best


## How high tile p's ground stands (its level, or the middle of its ramp, and the grass pillow on it); off the map,
## the nearest tile's.
func _lift(p: Vector2i) -> float:
	return Elev.surface(map, p) + _grass_lift(p)
func _grass_lift(p: Vector2i) -> float:
	if _lifts.is_empty():
		return 0.0
	return Terrain.LIFT if _lifts[clampi(p.x, 0, int(map["w"]) - 1) + clampi(p.y, 0, int(map["h"]) - 1) * int(map["w"])] == 1 else 0.0


## Whether open grass tile (x, y) lies in one of the lawn's lush patches: darker grass with tufts of long grass
## sprouting from it (only to look at: you walk through them as over any grass). Patches a few tiles across, about a
## sixth of the grass, placed by the map's own noise so they're the same on every visit.
func _lush(x: int, y: int) -> bool:
	if MapGen.get_t(map, x, y) != MapGen.GRASS:
		return false
	var s := map_id.hash()
	return _patch_noise(x / 3.4, y / 3.4, s) * 0.7 + _patch_noise(x / 1.3 + 9.0, y / 1.3 + 4.0, s) * 0.3 > 0.64


func _patch_noise(x: float, y: float, s: int) -> float:
	var ix := floori(x)
	var iy := floori(y)
	var fx := x - ix
	var fy := y - iy
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var at := func(a: int, b: int) -> float: return float(((a * 73856093) ^ (b * 19349663) ^ s) & 0xffff) / 65535.0
	return lerpf(lerpf(at.call(ix, iy), at.call(ix + 1, iy), fx), lerpf(at.call(ix, iy + 1), at.call(ix + 1, iy + 1), fx), fy)


## Whether tile (x, y) lies in the shade of a tree or hedge beside it: its grass is the darker kind.
func _shaded(x: int, y: int) -> bool:
	for d in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		if MapGen.get_t(map, x + d.x, y + d.y) in [MapGen.TREE, MapGen.BUSH]:
			return true
	return false


## A bright lawn buffer keeps the dark woodland layer and its blending clear of beach sand.
func _beach_verge(x: int, y: int) -> bool:
	if not map.has("shoreline"):
		return false
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			if MapGen.get_t(map, x + dx, y + dz) in [MapGen.SAND, MapGen.SHALLOWS]:
				return true
	return false


# ================================================================ helpers
func _tex_mat(t: Texture2D, world_triplanar := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = t
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 1.0
	if world_triplanar:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
	return m


func _multimesh(mesh: Mesh, xforms: Array, mat: Material = null, shadows := true, cull_margin := 0.0,
		holder: Node3D = null) -> MultiMeshInstance3D:
	if xforms.is_empty():
		return null
	if interior:
		return _multimesh_one(mesh, xforms, mat, shadows, cull_margin, holder)
	var groups := {}
	for xf in xforms:
		var o: Vector3 = (xf as Transform3D).origin
		var key := Vector2i(floori(o.x / CHUNK), floori(o.z / CHUNK))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(xf)
	var first: MultiMeshInstance3D = null
	for key in groups:
		var mi := _multimesh_one(mesh, groups[key], mat, shadows, cull_margin, holder)
		if first == null:
			first = mi
	return first


func _multimesh_one(mesh: Mesh, xforms: Array, mat: Material, shadows: bool, cull_margin: float,
		holder: Node3D) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.extra_cull_margin = cull_margin
	if mat:
		mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(self if holder == null else holder).add_child(mi)
	return mi


## The columns of row y that are built tile by tile: all of them, except on the streamed desert, where only its set
## pieces' "detail_rects" are; the open sand between them is laid section by section (terrain_stream.gd).
func _span_cols(y: int) -> Array:
	if not map.has("detail_rects"):
		return range(map["w"])
	var cols := []
	for r: Rect2i in map["detail_rects"]:
		if y >= r.position.y and y < r.end.y:
			cols.append_array(range(r.position.x, r.end.x))
	return cols


func _xf(pos: Vector3, rot_y := 0.0, s := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rot_y).scaled(Vector3(s, s, s)), pos)


## Something flat lying on tile p (a rope ladder), `lift` above the ground: along a ramp's slope, its length (local z)
## running up it and stretched to cover it.
func _on_slope(p: Vector2i, lift: float) -> Transform3D:
	var d := Elev.ramp_dir(map, p)
	if d == Vector2i.ZERO:
		return _xf(tile_pos(p) + Vector3(0, lift, 0))
	var rise := Elev.edge(map, p, d) - Elev.edge(map, p, -d)
	var tilt := atan(rise)
	# (turned to run east-west first on a ramp that climbs that way)
	var b := Basis(Vector3.RIGHT, tilt * -d.y) if d.y != 0 else Basis(Vector3(0, 0, 1), tilt * d.x) * Basis(Vector3.UP, PI / 2.0)
	b = b * Basis.from_scale(Vector3(1, 1, sqrt(1.0 + rise * rise)))
	return Transform3D(b, tile_pos(p) + b.y.normalized() * lift)


func _voxel_rot(rng: RandomNumberGenerator) -> float:
	return rng.randi_range(0, 3) * PI / 2.0


func _sandy() -> bool:
	return biome["id"] in ["desert", "mesa", "western"]


# ================================================================ interiors
## A scenery model (voxel_manifest.gd) stretched to `size` (width, height, depth), standing on the floor at `center`.
func _room_model(name: String, center: Vector3, size: Vector3) -> Node3D:
	var m: Mesh = VA.mesh(name)
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = m
	var bb := m.get_aabb()
	mi.scale = Vector3(size.x / maxf(bb.size.x, 0.001), size.y / maxf(bb.size.y, 0.001), size.z / maxf(bb.size.z, 0.001))
	mi.position = center - Vector3(bb.get_center().x * mi.scale.x, bb.position.y * mi.scale.y, bb.get_center().z * mi.scale.z)
	add_child(mi)
	return mi


## The same for a piece of the interior pack (assets/interiors).
func _room_model_interior(name: String, center: Vector3, size: Vector3) -> Node3D:
	var m := RoomBuilder.piece(name)
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = m
	var bb := m.get_aabb()
	mi.scale = Vector3(size.x / maxf(bb.size.x, 0.001), size.y / maxf(bb.size.y, 0.001), size.z / maxf(bb.size.z, 0.001))
	mi.position = center - Vector3(bb.get_center().x * mi.scale.x, bb.position.y * mi.scale.y, bb.get_center().z * mi.scale.z)
	add_child(mi)
	return mi


## The kilim closest in colour to `col`.
func _rug_pattern(col: Color) -> String:
	var best := "rug_red"
	var best_d := INF
	for k in RUG_PATTERNS:
		var c := Color(RUG_PATTERNS[k])
		var d := Vector3(c.r - col.r, c.g - col.g, c.b - col.b).length_squared() + pow(wrapf(c.h - col.h + 0.5, 0.0, 1.0) - 0.5, 2.0) * 0.5
		if d < best_d:
			best_d = d
			best = k
	return best


## Under an open-air roof: the deck's edge, the tower dropping away beneath it, and the town far below
## (fields, rooftops and trees in the haze, with a few clouds drifting past at eye level).
func _build_tower_drop(k: VBld.Kit, w: int, h: int, deck_col: Color, rng: RandomNumberGenerator) -> void:
	var st: Dictionary = VBld.STYLES.get(biome.get("style", "town"), VBld.STYLES["town"])
	var mid := Vector3(w / 2.0, 0, h / 2.0)
	var drop := 8.0
	k.box("planks", mid + Vector3(0, -0.15, 0), Vector3(w, 0.3, h), deck_col.darkened(0.3))
	k.box(String(st["wall"][0]), mid + Vector3(0, -drop / 2.0 - 0.3, 0), Vector3(w - 3.0, drop, h - 3.0), Color(st["wall"][1]))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var corner := mid + Vector3(sx * (w - 3.0) / 2.0, -drop / 2.0 - 0.3, sz * (h - 3.0) / 2.0)
			k.box("color", corner, Vector3(0.3, drop, 0.3), Color(st["trim"]))
			# a bracket under each corner of the deck
			k.box("color", corner + Vector3(sx * 0.6, drop / 2.0 - 0.5, sz * 0.6), Vector3(1.2, 0.2, 0.2), Color(st["trim"]))
	k.box("color", mid + Vector3(0, -drop - 0.4, 0), Vector3(140, 0.2, 140), Color(biome["ground"]))
	for i in 70:
		var a := rng.randf() * TAU
		var r := rng.randf_range(8.0, 40.0)
		var p := mid + Vector3(cos(a) * r, -drop - 0.3, sin(a) * r)
		if rng.randf() < 0.45:
			var roof := Color(st["roof"][1]).lerp(Color.from_hsv(rng.randf(), 0.4, 0.7), 0.3)
			k.box("color", p + Vector3(0, 0.4, 0), Vector3(1.6, 0.8, 1.4), Color(st["wall"][1]))
			k.box("color", p + Vector3(0, 0.95, 0), Vector3(1.8, 0.3, 1.6), roof)
		else:
			k.box("color", p + Vector3(0, 0.6, 0), Vector3(1.0, 1.2, 1.0), Color(biome["ground"]).darkened(0.35))
	for i in 7:
		var a2 := rng.randf() * TAU
		var r2 := rng.randf_range(7.0, 14.0)
		var cp := mid + Vector3(cos(a2) * r2, rng.randf_range(-4.5, -1.5), sin(a2) * r2)
		for j in 3:
			k.box("color", cp + Vector3(j * 0.7 - 0.7, rng.randf_range(-0.1, 0.2), rng.randf_range(-0.3, 0.3)), Vector3(1.1, 0.45, 0.8), Color("#f4f8ff"))


func _build_room() -> void:
	var room: Dictionary = map["room"]
	var b: Dictionary = map["building"]
	var w: int = map["w"]
	var h: int = map["h"]
	var key: String = map["room_key"]
	var wall_col := Color(str(room.get("wall", "#e8d8c0")))
	var rug_col := Color(str(room.get("rug", "#a04040")))
	var dark: bool = bool(room.get("dark", false)) or key.begins_with("crypt") or key in ["hideout", "temple_fire"]
	# an open-air room (the Sky Tower's roof): sky and sunshine, railings instead of walls
	var open_air: bool = room.get("open", false)
	# Bellerive's roof looks out over a painted vista of its own (bellerive_roof_vista.gd), not the generic drop
	var roof_vista: bool = open_air and key == "skytower_top" and String(map.get("parent", "")) == "tidewater"
	if roof_vista:
		# the vista's models and textures load on worker threads while the room itself is built
		BelleriveRoofVista.preload_async()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0d0a10")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#fff0dc") if not dark else Color("#8a7aa8")
	# (a little low, so windows, lamps and wall lights shape the room: the user's 2026-11-16 direction)
	env.ambient_light_energy = 0.42 if not dark else 0.35
	# the temples are dark, lit by their torches and candles (room_builder.gd _pilasters, temple_lights.gd)
	var temple: bool = key.begins_with("temple") or room.get("temple", false)
	if temple:
		env.ambient_light_color = Color("#7c88a8")
		env.ambient_light_energy = 0.26 if not room.has("round") else 0.14
	if key.begins_with("well_") or ((key.begins_with("church_") or key.begins_with("tunnel_")) and dark):
		# the well's caves (and the church's dark undercroft) are lit by their wall torches (well_cave.gd _torches),
		# with mist over the caves' floors; the whitewashed nave keeps the day's light
		env.ambient_light_color = Color("#8e98aa")
		env.ambient_light_energy = 0.2
		preload("res://scripts/gfx/well_cave.gd").environment_fog(env, key)
	if room.get("parlour", false):
		# a fortune teller's parlour: curtains drawn, a dim violet hush, lit by its candles and the crystal ball
		env.ambient_light_color = Color("#8a74b8")
		env.ambient_light_energy = 0.2
	if open_air:
		env.background_mode = Environment.BG_SKY
		if roof_vista:
			env.sky = BelleriveRoofVista.sky()
			OutdoorLight.ambient(env, biome)
			# a long warm haze over the far town, woods and desert, leaving the deck and its people crisp
			env.fog_enabled = true
			env.fog_mode = Environment.FOG_MODE_DEPTH
			BelleriveRoofVista.apply_haze(env)
		else:
			env.sky = OutdoorLight.sky(biome)
			OutdoorLight.ambient(env, biome)
			# haze only on the town far below, not on the platform
			env.fog_enabled = true
			env.fog_mode = Environment.FOG_MODE_DEPTH
			env.fog_light_color = Color(biome["sky_hz"])
			env.fog_density = 0.75
			env.fog_depth_begin = 18.0
			env.fog_depth_end = 70.0
			env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 2.2
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_hdr_threshold = 1.15
	env.ssao_enabled = RenderingServer.get_current_rendering_method() != "mobile"
	env.ssao_intensity = 1.8
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	if open_air:
		OutdoorLight.grade(env)
	# the room's fog (DunGen's Fog, 1-10): one haze over the room, in its own wall colour, paled
	RoomFog.apply(env, room)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#ffe8c8") if not open_air else Color(biome["sun"])
	sun.light_energy = (0.45 if not dark else 0.15) if not open_air else OutdoorLight.sun_energy(biome)
	if temple:
		sun.light_energy = 0.1
	elif key.begins_with("well_"):
		sun.light_energy = 0.07
		# (a fill light: it stays out of the caves' volumetric mist, which only the torches light)
		sun.light_volumetric_fog_energy = 0.0
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-60, 20, 0)
	if open_air:
		OutdoorLight.aim(sun)
	else:
		# 008b: approved indoor coverage; 20 units clips the hero's shadow near a doorway.
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 30.0
	add_child(sun)
	# floors, walls, doors, windows, furniture and a light per room (an open-air roof keeps its deck and railings)
	room_walls = null
	if not open_air or RoomBuilder.has_flights(map):
		if _cooperative_build:
			# (a step at a time: a film set's room goes up behind the creator's swirl without stopping it turning)
			room_walls = await RoomBuilder.build_sliced(map, self, int(b["seed"]), {"checker": _checker_tex()}, _build_checkpoint)
		else:
			room_walls = RoomBuilder.build(map, self, int(b["seed"]), {"checker": _checker_tex()})
	if key == "ceo_4":
		var company_sign := CompanyBrand.sign_node(4.2)
		company_sign.position = Vector3(7.5, 1.8, 0.63)
		add_child(company_sign)
	stair_ways = RoomBuilder.stair_ways_in(map)
	if room.has("fountain_rect"):
		Sanctuary.build(self, room, _pool_water_mat(Color(room["fountain_tint"])))
	if room.has("round") and room_walls != null:
		RoundChamber.build(self, map, _pool_water_mat(), room_walls.stone, room_walls._inlay_colour())
	var k := VBld.Kit.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1, 1)
	var floors := {"wood": [], "tile": [], "rug": [], "ring": [], "lava": []}
	var stone_floor: bool = dark or key.begins_with("temple") or key == "cathedral"
	var main_floor := "tile" if map["floor"] == "tile" or stone_floor else "wood"
	var wall_tex := "plaster" if not dark else "stone_dark"
	if key.begins_with("temple") or key == "cathedral":
		wall_tex = "stone"
	elif key.begins_with("ceo"):
		wall_tex = "brick"
	var rng := RandomNumberGenerator.new()
	rng.seed = int(b["seed"])
	var pools := []
	var dk := Color("#5a3a26")
	var lw := Color("#a8784a")
	var stone := Color("#b8b0a0") if not dark else Color("#6a6670")
	# the Beast Center diner: red vinyl and chrome instead of wood
	var diner: bool = room.get("checker", false)
	var vinyl := Color("#d8283a")
	var chrome := Color("#e0e4ea")
	for y in h:
		for x in w:
			var c := MapGen.get_t(map, x, y)
			var center := Vector3(x + 0.5, 0, y + 0.5)
			var fxf := _xf(center + Vector3(0, 0.01, 0))
			match c:
				MapGen.IWALL, MapGen.IWINDOW when open_air:
					# the platform's edge: deck boards, a low curb, a post and rails to the next posts along
					floors["wood"].append(fxf)
					k.box("planks", center + Vector3(0, 0.08, 0), Vector3(1.0, 0.16, 1.0), wall_col.darkened(0.15))
					k.box("color", center + Vector3(0, 0.5, 0), Vector3(0.1, 0.8, 0.1), wall_col.darkened(0.35))
					for d in [Vector2i(1, 0), Vector2i(0, 1)]:
						if MapGen.get_t(map, x + d.x, y + d.y) in [MapGen.IWALL, MapGen.IWINDOW]:
							var along := Vector3(d.x, 0, d.y)
							for ry in [0.45, 0.85]:
								k.box("color", center + along * 0.5 + Vector3(0, ry, 0), Vector3(0.06, 0.06, 0.06) + along * 0.94, wall_col.darkened(0.35))
					continue
				MapGen.IWALL, MapGen.IWINDOW, MapGen.IDOOR, MapGen.LOCKED, MapGen.FURN, MapGen.IVOID, MapGen.IDIAG_A, MapGen.IDIAG_B:
					continue
				MapGen.RUG, MapGen.MAT:
					if not open_air:
						continue
					floors["rug"].append(fxf)
					# a dark woven border round the edge of each rug
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						if MapGen.get_t(map, x + d.x, y + d.y) != c:
							var along := Vector3(absf(d.y), 0, absf(d.x))
							k.box("color", center + Vector3(d.x * 0.45, 0.018, d.y * 0.45), Vector3(0.1, 0.02, 0.1) + along * 0.9, rug_col.darkened(0.45))
					continue
				MapGen.RING:
					floors["ring"].append(fxf)
					continue
				MapGen.IFLOOR:
					if open_air:
						floors["tile" if stone_floor else "wood"].append(fxf)
					continue
				MapGen.ITILE:
					if open_air:
						floors["tile"].append(fxf)
					continue
				MapGen.MIST:
					# (the wild beasts' tile: they hide here, the room's own "fog" hazes it with the rest of the room)
					if open_air:
						floors[main_floor].append(fxf)
					continue
				MapGen.LAVA:
					floors["lava"].append(_xf(center + Vector3(0, -0.05, 0)))
					continue
				MapGen.WATER:
					pools.append(Vector2i(x, y))
					continue
				MapGen.STAIRS_UP:
					if open_air:
						floors[main_floor].append(fxf)
					if RoomBuilder.has_flights(map):
						# a house's stairs are the room builder's (room_builder.gd _stairs)
						continue
					for i in 4:
						var sy := (i + 1) * 0.18
						k.box("stone", center + Vector3(0, sy / 2.0, 0.375 - i * 0.25), Vector3(1, sy, 0.25), stone)
					continue
				MapGen.STAIRS_DOWN:
					if RoomBuilder.has_flights(map):
						continue
					if open_air:
						floors[main_floor].append(fxf)
					if map.get("stage", false):
						continue
					k.box("color", center + Vector3(0, 0.015, 0), Vector3(0.9, 0.02, 0.9), Color("#1a1420"))
					for i in 3:
						k.box("stone", center + Vector3(0, 0.03, -0.3 + i * 0.3), Vector3(0.9, 0.04, 0.12), stone.darkened(0.4))
					continue
			# the room builder draws the floor under everything else, and the furniture
			if not open_air:
				if c in MapLoader.FURNITURE_CODES or map.get("furniture", {}).has(Vector2i(x, y)):
					continue
			else:
				# furniture stands on the floor around it
				match MapLoader.floor_around(map, Vector2i(x, y), -1):
					MapGen.RUG:
						floors["rug"].append(fxf)
					MapGen.IFLOOR:
						floors["tile" if stone_floor else "wood"].append(fxf)
					MapGen.ITILE:
						floors["tile"].append(fxf)
					_:
						floors[main_floor].append(fxf)
			match c:
				MapGen.HEALER:
					_build_healer(center)
				MapGen.INCUBATOR:
					_build_incubator(center)
				MapGen.KENNEL:
					# a straw bed behind a little picket fence; the beast in it comes from this barn's kennel
					k.box("color", center + Vector3(0, 0.05, -0.05), Vector3(0.9, 0.1, 0.8), Color("#e0c060"))
					k.box("color", center + Vector3(0, 0.11, -0.05), Vector3(0.7, 0.04, 0.6), Color("#c8a040"))
					for side in [-1, 1]:
						k.box("pat_wood", center + Vector3(side * 0.46, 0.25, 0), Vector3(0.06, 0.5, 0.9), Color.WHITE)
					for px in [-0.36, -0.12, 0.12, 0.36]:
						k.box("pat_wood", center + Vector3(px, 0.2, 0.44), Vector3(0.08, 0.4, 0.06), Color.WHITE)
					k.box("pat_wood", center + Vector3(0, 0.3, 0.44), Vector3(0.9, 0.06, 0.05), Color.WHITE)
					kennel_pens.append(Vector2i(x, y))
				MapGen.COUNTER when open_air:
					if diner:
						k.box("color", center + Vector3(0, 0.475, 0), Vector3(1.0, 0.95, 0.9), vinyl)
						k.box("color", center + Vector3(0, 0.2, 0.46), Vector3(1.0, 0.12, 0.02), chrome)
						k.box("tin", center + Vector3(0, 0.98, 0), Vector3(1.02, 0.08, 0.95), chrome)
					elif open_air:
						k.box("pat_planks", center + Vector3(0, 0.475, 0), Vector3(1.0, 0.95, 0.9), Color.WHITE)
						k.box("pat_wood", center + Vector3(0, 0.98, 0), Vector3(1.02, 0.08, 0.95), Color.WHITE)
				MapGen.SHELF:
					k.box("planks", center + Vector3(0, 0.95, -0.2), Vector3(1.0, 1.9, 0.55), dk)
					k.box("pat_shelf_%d" % rng.randi_range(0, 2), center + Vector3(0, 0.95, 0.085), Vector3(0.9, 1.8, 0.02), Color.WHITE)
				MapGen.BOOKSHELF:
					k.box("planks", center + Vector3(0, 1.15, -0.18), Vector3(1.0, 2.3, 0.6), dk)
					# rows of books from the seamless pattern sheet
					k.box("pat_books_%d" % rng.randi_range(0, 2), center + Vector3(0, 1.12, 0.125), Vector3(0.92, 2.16, 0.02), Color.WHITE)
				MapGen.TABLE:
					k.box("pat_wood" if not diner else "tin", center + Vector3(0, 0.7, 0), Vector3(0.9, 0.08, 0.9), Color.WHITE if not diner else chrome)
					k.box("color", center + Vector3(0, 0.33, 0), Vector3(0.12, 0.66, 0.12), dk if not diner else chrome.darkened(0.3))
					if rng.randf() < 0.6:
						k.box("color", center + Vector3(rng.randf_range(-0.2, 0.2), 0.83, rng.randf_range(-0.2, 0.2)), Vector3(0.16, 0.18, 0.16), Color.from_hsv(rng.randf(), 0.5, 0.9))
				MapGen.STOOL:
					k.box("pat_wood", center + Vector3(0, 0.225, 0), Vector3(0.4, 0.45, 0.4), Color.WHITE)
				MapGen.PLANT:
					k.box("color", center + Vector3(0, 0.2, 0), Vector3(0.45, 0.4, 0.45), Color("#b0603a"))
					var pm := MeshInstance3D.new()
					pm.mesh = VP.bush("#4f9a3a", 1)
					pm.scale = Vector3(0.55, 0.7, 0.55)
					pm.position = center + Vector3(0, 0.4, 0)
					add_child(pm)
				MapGen.BED:
					k.box("planks", center + Vector3(0, 0.175, 0), Vector3(0.95, 0.35, 0.95), dk)
					k.box("pat_quilt_%d" % rng.randi_range(0, 2), center + Vector3(0, 0.43, 0.08), Vector3(0.9, 0.18, 0.75), Color.WHITE)
					k.box("color", center + Vector3(0, 0.45, -0.33), Vector3(0.7, 0.14, 0.22), Color("#f4f0e8"))
				MapGen.FIREPLACE:
					continue # Approved two-tile hearths and their light are built by RoomBuilder.
				MapGen.ALTAR:
					if room.get("blocks", false):
						# the Beast Center's merge altar: a stepped plinth of its smooth grey stone
						k.box("color", center + Vector3(0, 0.1, 0), Vector3(0.95, 0.2, 0.95), RELIC_STONE.darkened(0.2))
						k.box("color", center + Vector3(0, 0.5, 0), Vector3(0.75, 0.6, 0.75), RELIC_STONE)
						k.box("color", center + Vector3(0, 0.85, 0), Vector3(0.9, 0.1, 0.9), RELIC_STONE.lightened(0.05))
					else:
						k.box("stone", center + Vector3(0, 0.45, 0), Vector3(0.95, 0.9, 0.95), stone)
					var gem := MeshInstance3D.new()
					var prism := PrismMesh.new()
					prism.size = Vector3(0.35, 0.5, 0.35)
					gem.mesh = prism
					var gc := Color(b.get("glow", "#ffd870"))
					var gmat := StandardMaterial3D.new()
					gmat.albedo_color = gc
					gmat.emission_enabled = true
					gmat.emission = gc
					gmat.emission_energy_multiplier = 3.0
					gem.material_override = gmat
					gem.position = center + Vector3(0, 1.35, 0)
					add_child(gem)
					spinners.append(gem)
					var al := OmniLight3D.new()
					al.light_color = gc
					al.light_energy = 1.2
					al.omni_range = 3.5
					al.position = center + Vector3(0, 1.4, 0.3)
					add_child(al)
				MapGen.BOARD:
					k.box("planks", center + Vector3(0, 1.3, -0.42), Vector3(1.0, 1.4, 0.1), lw)
					for i in 5:
						k.box("color", center + Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(0.8, 1.8), -0.36), Vector3(0.22, 0.26, 0.02), Color("#f4eedc"))
				MapGen.TERMINAL when room.get("ancient", false):
					_build_reliquary(center)
				MapGen.TERMINAL when open_air:
					k.box("tin", center + Vector3(0, 0.75, -0.1), Vector3(0.8, 1.5, 0.6), Color("#8a96a8"))
				MapGen.PILLAR:
					# the castle kit's round stone pillar, floor to ceiling (fading like the walls when it's in the way)
					# (in an ancient temple, of its own pale stone and engaged: set back against the wall beside it)
					var ancient: bool = room_walls != null and room_walls.ancient
					var at := center
					if ancient:
						for d in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0)]:
							if MapGen.get_t(map, x + d.x, y + d.y) == MapGen.IWALL:
								at += Vector3(d.x, 0, d.y) * 0.5
					var pil := _room_model("stone_pillar_dark" if dark else "stone_pillar", at, Vector3(0.7, 2.85, 0.7))
					if pil != null and ancient:
						_paint(pil, room_walls.stone.lightened(0.08))
					if pil != null and room_walls != null:
						room_walls.add_prop([pil], Vector2i(x, y), Vector2.ONE)
				MapGen.EXHIBIT when room.get("displays", {}).has(Vector2i(x, y)):
					# (the castle museum's placards, statue and relics stand here instead of a beast)
					add_child(preload("res://scripts/gfx/museum_displays.gd").build(room["displays"][Vector2i(x, y)], center))
				MapGen.EXHIBIT:
					# a short round stone plinth (the same pillar, cut down) with the beast on top
					_room_model("stone_pillar_dark" if dark else "stone_pillar", center, Vector3(0.72, 0.7, 0.72))
					var race: int = map["exhibits"].get(Vector2i(x, y), 0)
					# (a new beast holding still, on show)
					var ex: Node3D = BeastModel.rig(RaceDB.genes(race), 0.45)
					if ex != null:
						ex.hold()
					else:
						var em := MeshInstance3D.new()
						em.mesh = VB.mesh(RaceDB.genes(race))
						em.scale = Vector3(0.45, 0.45, 0.45)
						ex = em
					# Display beasts present their faces to the audience, like the rest of the set.
					ex.rotation.y = 0.0
					ex.position = center + Vector3(0, 0.7, 0)
					add_child(ex)
				MapGen.ORGAN:
					k.box("planks", center + Vector3(0, 0.65, -0.1), Vector3(1.0, 1.3, 0.7), Color("#2a1a1a"))
					k.box("color", center + Vector3(0, 0.9, 0.3), Vector3(1.0, 0.06, 0.25), Color("#f4f0e8"))
				MapGen.BENCH:
					if diner:
						k.box("color", center + Vector3(0, 0.225, 0), Vector3(1.0, 0.45, 0.7), vinyl)
						k.box("color", center + Vector3(0, 0.62, 0), Vector3(1.0, 0.5, 0.18), vinyl.darkened(0.1))
					else:
						k.box("pat_planks", center + Vector3(0, 0.225, 0), Vector3(1.0, 0.45, 0.7), Color.WHITE)
				MapGen.FOUNTAIN:
					k.box("stone", center + Vector3(0, 0.175, 0), Vector3(1.0, 0.35, 1.0), stone)
					k.box("glow", center + Vector3(0, 0.36, 0), Vector3(0.8, 0.05, 0.8), Color("#4aa8ff"))
				MapGen.CRYSTAL:
					# the square wooden table (the user's 2026-11-16 direction), the crystal ball glowing on a little
					# brass stand in its middle and a candle at one corner
					var top := 0.74
					var tmesh := RoomBuilder.piece("kk_table_small")
					if tmesh != null:
						var tm := MeshInstance3D.new()
						tm.mesh = tmesh
						tm.position = center
						add_child(tm)
						top = tmesh.get_aabb().end.y
					var stand := MeshInstance3D.new()
					var cyl := CylinderMesh.new()
					cyl.top_radius = 0.1
					cyl.bottom_radius = 0.13
					cyl.height = 0.07
					cyl.radial_segments = 12
					stand.mesh = cyl
					stand.material_override = RoomBuilder.surface("wall_plaster", Color("#c99a3a"))
					stand.position = center + Vector3(0, top + 0.035, 0)
					add_child(stand)
					add_child(RoomBuilder.candle(center + Vector3(0.28, top, 0.22), 0.16, 0.045))
					var ball := MeshInstance3D.new()
					var sph := SphereMesh.new()
					sph.radius = 0.16
					sph.height = 0.32
					sph.radial_segments = 16
					sph.rings = 10
					ball.mesh = sph
					var bm := StandardMaterial3D.new()
					bm.albedo_color = Color("#9affff")
					bm.emission_enabled = true
					bm.emission = Color("#5adcff")
					bm.emission_energy_multiplier = 1.6
					ball.material_override = bm
					ball.position = center + Vector3(0, top + 0.07 + 0.14, 0)
					add_child(ball)
					var cl := OmniLight3D.new()
					cl.light_color = Color("#7affff")
					cl.light_energy = 0.9
					cl.omni_range = 2.6
					cl.position = center + Vector3(0, top + 0.45, 0)
					add_child(cl)
	if open_air:
		if roof_vista:
			await BelleriveRoofVista.build(self, w, h)
		else:
			_build_tower_drop(k, w, h, wall_col, rng)
	var mi := MeshInstance3D.new()
	mi.mesh = k.mesh()
	add_child(mi)
	_multimesh(plane, floors["wood"], RoomBuilder.floor_surface("floor_wood_2"), false)
	_multimesh(plane, floors["tile"], RoomBuilder.floor_surface("checker" if diner else "floor_stone" if stone_floor else "floor_tiles"), false)
	_multimesh(plane, floors["rug"], _tex_mat(load(VT.PATTERN_DIR + _rug_pattern(rug_col) + ".png")), false)
	_multimesh(plane, floors["ring"], RoomBuilder.floor_surface("floor_ring"), false)
	var lm := _tex_mat(VT.terrain("lava", "#ff6a20"))
	lm.emission_enabled = true
	lm.emission_texture = lm.albedo_texture
	lm.emission_energy_multiplier = 1.6
	water_mats.append(lm)
	_multimesh(plane, floors["lava"], lm, false)
	if not Elev.has(map) or room.has("dais"):
		_build_pools(pools)
	elif room.has("water_levels"):
		tide = TideWater.new()
		add_child(tide)
		tide.build(map, _pool_water_mat(), GameState.flags, room_walls)


## The room's floods or falls changed under you (a water puzzle): brings its tiles and ways out up to date, without
## reloading it, and any wild beast caught under a new fall is gone.
func refresh_tide() -> void:
	var fresh := MapLoader.load_map(map_id, GameState.flags)
	map["grid"] = fresh["grid"]
	map["exits"] = fresh["exits"]
	map["spawns"] = fresh["spawns"]
	map["spawn_face"] = fresh["spawn_face"]
	map["flood_wet"] = fresh["flood_wet"]
	for w in wilds.duplicate():
		if not _walkable(w["pos"]):
			_remove_wild(w)


## Paints every mesh under `node` one smooth colour.
func _paint(node: Node, col: Color) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.95
	for mi in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
		(mi as MeshInstance3D).material_override = m


func _build_pools(pools: Array) -> void:
	if pools.is_empty():
		return
	var wet := {}
	for p in pools:
		wet[p] = true
	var room: Dictionary = map.get("room", {})
	var k := VBld.Kit.new()
	var verts := PackedVector3Array()
	var tint: Color = Color(str(room.get("pool_tint", "#2aa0d0")))
	var surface := float(room.get("pool_surface", POOL_SURFACE))
	var curb_on := bool(room.get("pool_curb", true))
	# smooth pale stone, no grain (the temple's sandstone)
	var curb := RoomBuilder.SANDSTONE.lightened(0.12)
	for p: Vector2i in pools:
		var c := Vector3(p.x + 0.5, 0, p.y + 0.5)
		k.box("color", c + Vector3(0, -POOL_DEPTH - 0.03, 0), Vector3(1.0, 0.06, 1.0), Color("#2f5866"))
		if curb_on:
			for d in FOUR_WAYS:
				if wet.has(p + d):
					continue
				var out := Vector3(d.x, 0, d.y)
				var along := Vector3(absf(d.y), 0, absf(d.x))
				k.box("color", c + out * 0.47 + Vector3(0, -POOL_DEPTH / 2.0, 0), Vector3(0.06, POOL_DEPTH, 0.06) + along * 0.94, curb.darkened(0.3))
				k.box("color", c + out * 0.46 + Vector3(0, 0.04, 0), Vector3(0.12, 0.08, 0.12) + along * 0.98, curb)
		var y := surface
		verts.append_array([Vector3(p.x, y, p.y), Vector3(p.x + 1, y, p.y), Vector3(p.x + 1, y, p.y + 1),
			Vector3(p.x, y, p.y), Vector3(p.x + 1, y, p.y + 1), Vector3(p.x, y, p.y + 1)])
	var basin := MeshInstance3D.new()
	basin.mesh = k.mesh()
	add_child(basin)
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var wm := ArrayMesh.new()
	wm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var water := MeshInstance3D.new()
	water.mesh = wm
	water.material_override = _pool_water_mat(tint)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


## The animated water of a room's pools (a room may darken its water with "pool_tint").
func _pool_water_mat(tint := Color("#2aa0d0")) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WaterShader
	mat.set_shader_parameter("frames", VT.frames("water"))
	mat.set_shader_parameter("frame_count", float(VT.WATER_FRAMES))
	mat.set_shader_parameter("fps", 6.0)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("opacity", 0.84)
	mat.set_shader_parameter("glow", 0.0)
	mat.set_shader_parameter("drift", Vector2(0.0, 0.03))
	return mat


# ================================================================ bird courier
## Only ordinary open-air towns and roads qualify; temple/dungeon maps never do.
func courier_open_sky() -> bool:
	return not interior and map.get("kind", "") in ["town", "route"]

func courier_landing_tile() -> Vector2i:
	for direction in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		var q: Vector2i = player_pos + direction
		if not _can_step(player_pos, q) or map["exits"].has(q) or stair_ways.has(q) or Elev.ramp_dir(map, q) != Vector2i.ZERO:
			continue
		if absf(Elev.surface(map, q) - Elev.surface(map, player_pos)) > 0.01:
			continue
		var occupied := false
		for w in wilds:
			var from: Vector3 = w.get("from", Vector3.INF)
			if w["pos"] == q or (w.get("moving", false) and Vector2i(floori(from.x), floori(from.z)) == q):
				occupied = true
		if not occupied:
			return q
	return Vector2i(-1, -1)

func _courier_tick(delta: float) -> void:
	if GameState.courier_request.is_empty() or not courier_open_sky() or busy or frozen or UI.busy() or not _climb.is_empty():
		return
	if GameState.main == null or GameState.main.in_battle:
		return
	GameState.courier_left = maxf(0.0, GameState.courier_left - delta)
	if GameState.courier_left > 0.0 or moving:
		return
	var tile := courier_landing_tile()
	if tile.x >= 0:
		_courier_arrive(tile)

func _courier_arrive(tile: Vector2i) -> void:
	busy = true
	frozen = true
	_clear_path()
	courier_bird = BeastModel.rig(RaceDB.genes(RaceDB.of_form("generated_grey_owl_air_3")), 1.9)
	add_child(courier_bird)
	BeastModel.pose_mounted(courier_bird)
	var land := tile_pos(tile)
	courier_bird.position = land + Vector3(5, 8, -4)
	courier_employee = VPer.build({"model": "tf62", "shirt": "#3a6ad8", "pants": "#303848", "hat": "#3a6ad8"})
	add_child(courier_employee)
	VPer.set_pose(courier_employee, "sit", 0.36, true)
	_courier_face(Vector2i(-1, 1))
	courier_employee.position = BeastModel.mounted_seat(courier_bird) - Vector3(0, 0.36, 0)
	Sfx.play("bird_cry")
	Sfx.play("fly")
	var swoop := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	swoop.tween_property(courier_bird, "position", land, 1.3)
	await swoop.finished
	_courier_face(player_pos - tile)
	var flying := await Courier.visit(self, courier_employee)
	if is_instance_valid(courier_bird):
		await courier_takeoff()
	busy = false
	frozen = flying

## Shared by the visitor's departure and a booked flight, which then uses Places.fly_to.
func courier_takeoff() -> void:
	if not is_instance_valid(courier_bird):
		return
	_courier_face(Vector2i(-1, -1))
	Sfx.play("fly")
	var leave := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	leave.tween_property(courier_bird, "position", courier_bird.position + Vector3(-5, 8, -4), 1.1)
	await leave.finished
	courier_bird.queue_free()
	courier_employee.queue_free()
	courier_bird = null
	courier_employee = null


## Beast meshes face +X; people face +Z. Convert the same world direction for both.
func _courier_face(direction: Vector2i) -> void:
	courier_bird.rotation.y = atan2(-float(direction.y), float(direction.x))
	VPer.face(courier_employee, direction)
