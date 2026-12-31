extends "res://scripts/world/world_characters.gd"

const Batwings = preload("res://scripts/gfx/batwing_doors.gd")
## what to do once a map arrived at through batwing doors is revealed (begin_door_arrival)
var _door_arrival := Callable()
## Part of world.gd: walking, collision and what the player can reach and use, and fishing.



# ================================================================ movement
func _walkable(p: Vector2i) -> bool:
	if _npc_departing(p):
		return false
	if map.has("beached_hull") and map["beached_hull"].has_point(p):
		return false
	# (scenery that stands in the way: the large rocks on the well's cave floors, well_cave.gd _floor_rocks)
	if map.get("scenery_blocks", {}).has(p):
		return false
	if npc_footprints.has(p) or nest_tiles.has(p):
		return false
	if p.x < 0 or p.y < 0 or p.x >= map["w"] or p.y >= map["h"]:
		return false
	if not MapGen.walkable(MapGen.get_t(map, p.x, p.y)):
		return false
	# (a spell mark that draws nothing, like the lake's rock shelf, is walked on like the square it marks)
	if (npcs.has(p) and not npcs[p].get("walk_over", false)) or items.has(p) or opened_chests.has(p) or shards.has(p) or pushables.has(p):
		return false
	return true


## True if you can step from `from` onto its neighbour `to`: free to walk on, and no cliff between (elevation.gd); onto
## a house's stairs only at their open end, never through the handrail or the wall beside them.
func _can_step(from: Vector2i, to: Vector2i) -> bool:
	if not _spa_way(from, to):
		return false
	if diagonal_movement:
		var diagonal := from.x != to.x and from.y != to.y
		return _walker_can_step(from, to, _hero_diagonal_free if diagonal else _walkable) and (not stair_ways.has(to) or from in stair_ways[to])
	var d := to - from
	if absi(d.x) == 1 and absi(d.y) == 1:
		# All four edges must be traversable. Keep ramps, doors, push puzzles and encounters cardinal;
		# neither a blocked corner nor a stair rail can be crossed diagonally.
		var x := from + Vector2i(d.x, 0)
		var y := from + Vector2i(0, d.y)
		for p in [from, x, y, to]:
			if not _walkable(p) or stair_ways.has(p) or doors.has(p) or map["exits"].has(p) or _beast_at(p) != null or Elev.ramp_dir(map, p) != Vector2i.ZERO:
				return false
		return _can_step(from, x) and _can_step(from, y) and _can_step(x, to) and _can_step(y, to)
	return _walkable(to) and Elev.joined(map, from, to) and (not stair_ways.has(to) or from in stair_ways[to])


func _walker_can_step(from: Vector2i, to: Vector2i, free: Callable) -> bool:
	return WalkerStep.clear(map, from, to, free, _cardinal_approach)


func _cardinal_approach(p: Vector2i) -> bool:
	return stair_ways.has(p) or doors.has(p) or map["exits"].has(p)


func _hero_diagonal_free(p: Vector2i) -> bool:
	return _walkable(p) and _beast_at(p) == null


func _process(delta: float) -> void:
	_time += delta
	if is_instance_valid(courier_employee) and is_instance_valid(courier_bird):
		courier_employee.position = BeastModel.mounted_seat(courier_bird) - Vector3(0, 0.36, 0)
		VPer.animate(courier_employee, 0.0, 0.0)
	for m in water_mats:
		if m is BaseMaterial3D:
			m.uv1_offset = Vector3(sin(_time * 0.5) * 0.04, _time * 0.025, 0)
	for sp in spinners:
		if is_instance_valid(sp) and sp.is_visible_in_tree():
			sp.rotation.y = _time * 1.4
	for b in bobbers:
		if is_instance_valid(b[0]) and b[0].is_visible_in_tree():
			var n: Node3D = b[0]
			n.position.y = float(b[1]) + sin(_time * float(b[2])) * (float(b[3]) if b.size() > 3 else 0.08)
	for rp in ripples:
		# each ring spreads out and fades, one after another
		for k in (rp[0] as Array).size():
			var ring: MeshInstance3D = rp[0][k]
			if is_instance_valid(ring):
				var f := fposmod(_time * 0.45 + float(rp[1]) + k / 3.0, 1.0)
				ring.scale = Vector3.ONE * lerpf(0.25, 1.15, f) * float(rp[2])
				ring.transparency = lerpf(0.25, 1.0, f)
	if demo:
		_demo_t += delta
		cam_target = Vector3(map["w"] / 2.0 + sin(_demo_t * 0.15) * 6.0, 0, map["h"] / 2.0 + 2.0)
		_place_camera()
		_fade_buildings(delta)
		return
	if player == null:
		return
	if map.has("streamed_desert"):
		(_ground_mesh as DesertTerrain).stream_at(self, player_pos)
		_update_edge_veil(delta)
	_courier_tick(delta)
	_animate_npcs(delta)
	if interior and room_walls != null:
		room_walls.fade(player.position, delta)
		if not room_walls.shut_leaves.is_empty():
			room_walls.unlock_doors(GameState.flag)
	_update_wild_grace(delta)
	_update_wilds(delta)
	_note_keys()
	if not _climb.is_empty():
		# on the stairs (even with the room fading out round you)
		_climb_on(delta)
	elif moving:
		# the legs keep pace with the ground (a step every half turn of the phase; on a ladder, with the climb instead)
		if not _on_ladder:
			anim_t += VPer.phase_for(delta * move_speed, move_speed)
		move_t += delta * move_speed / _move_length
		if move_t >= 1.0:
			# a step always lands on the middle of its tile, whatever was let go of or pressed on the way
			var spill := (move_t - 1.0) * _move_length
			player.position = tile_pos(player_pos)
			moving = false
			_on_step_done()
			_courier_tick(0.0)
			# keep walking without a stop between tiles when the next step is ready right away (keys or a tapped path)
			if not moving and not busy and not frozen and not UI.busy() and _next_step():
				move_t = minf(spill / _move_length, 0.5)
				player.position = _along(move_from, move_to, move_t)
		else:
			player.position = _along(move_from, move_to, move_t)
			# easing into the pace (_stride is the speed the legs show)
			_stride = move_toward(_stride, move_speed, delta * 30.0)
	elif not busy and not frozen and not UI.busy():
		_read_input()
	if not moving and _climb.is_empty():
		# easing back to standing, then breathing and looking about
		_stride = move_toward(_stride, 0.0, delta * 25.0)
	_shaft_climb(delta)
	_climb_ladder()
	_soak(delta)
	VPer.animate(player, anim_t, _stride)
	if fishing != null:
		_aim_line()
	if not rod_lines.is_empty():
		_aim_npc_lines()
	cam_target = player.position
	_place_camera()
	_fade_buildings(delta)
	_update_hole()


func _soak(delta: float) -> void:
	var in_spa := _in_spa(player_pos) and _climb.is_empty()
	if not in_spa:
		_soaked = false
	var still := in_spa and not moving and not busy and not frozen
	if moving or not in_spa:
		_soak_t = 0.0
	elif still and not UI.busy():
		_soak_t += delta
	var want := 0.0
	if still and not _soaked:
		want = SOAK_HAZE + (SOAK_THICK - SOAK_HAZE) * smoothstep(SOAK_WAIT, SOAK_WAIT + SOAK_THICKEN, _soak_t)
	if want > 0.0 and _soak_haze == null:
		var layer := CanvasLayer.new()
		layer.layer = 9
		add_child(layer)
		_soak_haze = ColorRect.new()
		_soak_haze.color = Color(SOAK_TINT, 0.0)
		_soak_haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_soak_haze.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(_soak_haze)
	if _soak_haze != null:
		_soak_haze.color.a = move_toward(_soak_haze.color.a, want, delta * (0.35 if want > _soak_haze.color.a else 0.5))
	if still and not _soaked and _soak_t >= SOAK_WAIT + SOAK_THICKEN:
		_soaked = true
		GameState.heal_party()
		Sfx.play("heal")
		var steam: Texture2D = load("res://assets/ui/icons/glyphs/spa_steam.png")
		if GameState.party.is_empty():
			UI.toast("A lovely warm soak.", steam)
		else:
			UI.toast("Your beasts' HP and MP were fully restored, and their ailments washed away.", steam)


## The point `t` of the way from one tile's middle (a) to the next one's (b), on the ground: onto or off a ramp, along
## its slope rather than straight across the bend at its end.
func _along(a: Vector3, b: Vector3, t: float) -> Vector3:
	var p := a.lerp(b, t)
	var ta := Vector2i(floori(a.x), floori(a.z))
	var tb := Vector2i(floori(b.x), floori(b.z))
	# the grass pillow is stepped up onto (or down off) round the tiles' edge: eased in and out over the middle of the
	# step rather than all at once, so the body rises or settles onto it instead of jolting
	var la := _grass_lift(ta)
	var lb := _grass_lift(tb)
	if la != lb:
		p.y += lerpf(la, lb, smoothstep(0.2, 0.8, t)) - lerpf(la, lb, t)
	if map.has("shoreline"):
		p.y += Shoreline.bottom(map, p.x, p.z) - lerpf(Shoreline.bottom(map, a.x, a.z), Shoreline.bottom(map, b.x, b.z), t)
	if Elev.has(map):
		if Elev.ramp_dir(map, ta) != Vector2i.ZERO or Elev.ramp_dir(map, tb) != Vector2i.ZERO:
			p.y += Elev.height_at(map, p.x, p.z) - lerpf(Elev.surface(map, ta), Elev.surface(map, tb), t)
	if _in_spa(ta) != _in_spa(tb):
		# up the spring's steps to its rim and down the steps inside: a climb, not a straight slide through the wall
		var u := pow(sin(PI * t), 0.55)
		var rim := (b.y if _in_spa(ta) else a.y) + SPA_RIM
		p.y = lerpf(a.y if t < 0.5 else b.y, rim, u)
	return p


## Tells the ground where you are, so any high ground between the camera and you dissolves there (terrain.gdshader).
func _update_hole() -> void:
	if player.position == _hole_position:
		return
	_hole_position = player.position
	if _player_shadow != null:
		_lay_ground_shadow(_player_shadow)
	var on := Vector4(player.position.x, player.position.y, player.position.z, 1.0)
	for m in terrain_mats:
		(m as ShaderMaterial).set_shader_parameter("hole", on)


## Buildings enter the scene only when their ground footprint reaches the viewport.
## Testing the base prevents tall roofs south of the player appearing before their street does.
func _building_base_visible(b: Dictionary) -> bool:
	if b.get("exterior_spiral", false) and player_pos.distance_to(b["door"]) <= 4.0:
		return true
	var y := _lift(b["door"])
	var x0 := float(b["x"])
	var z0 := float(b["y"])
	var x1 := x0 + float(b["w"])
	var z1 := z0 + float(b["d"])
	var polygon := PackedVector2Array()
	for p in [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]:
		if cam.is_position_behind(p):
			return false
		polygon.append(cam.unproject_position(p))
	var size := get_viewport().get_visible_rect().size
	return not Geometry2D.intersect_polygons(polygon, PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])).is_empty()


func _fade_buildings(delta: float, load_limit := 1) -> void:
	if cam == null or interior:
		return
	var loaded := 0
	_building_tick += 1
	var view_size := get_viewport().get_visible_rect().size
	var camera_changed := not cam.global_transform.is_equal_approx(_building_camera) or view_size != _building_view_size
	_building_camera = cam.global_transform
	_building_view_size = view_size
	var hidden := []
	for f in building_fades:
		if camera_changed or not f.has("base_visible"):
			f["base_visible"] = _building_base_visible(f["b"])
		if not f["base_visible"]:
			if is_instance_valid(f["node"]):
				var node: Node3D = f["node"]
				var opacity := move_toward(float(f["opacity"]), 0.0, delta * 3.0)
				if opacity != f["opacity"]:
					f["opacity"] = opacity
					_set_building_opacity(f, opacity)
				if opacity == 0.0:
					node.hide()
					node.process_mode = Node.PROCESS_MODE_DISABLED
					hidden.append(f)
			continue
		if not is_instance_valid(f["node"]):
			# Spread newly visible construction over frames, including wide phone views.
			if loaded >= load_limit:
				continue
			_load_building(f)
			loaded += 1
		var node: Node3D = f["node"]
		node.show()
		node.process_mode = Node.PROCESS_MODE_INHERIT
		f["last_seen"] = _building_tick
		var opacity: float = move_toward(f["opacity"], 1.0, delta * 3.0)
		if opacity != f["opacity"]:
			f["opacity"] = opacity
			_set_building_opacity(f, opacity)
	if hidden.size() > HIDDEN_BUILDING_CACHE:
		hidden.sort_custom(func(a, b): return int(a.get("last_seen", 0)) < int(b.get("last_seen", 0)))
		for i in hidden.size() - HIDDEN_BUILDING_CACHE:
			var f: Dictionary = hidden[i]
			var node: Node3D = f["node"]
			spinners = spinners.filter(func(n): return is_instance_valid(n) and not node.is_ancestor_of(n))
			bobbers = bobbers.filter(func(b): return is_instance_valid(b[0]) and not node.is_ancestor_of(b[0]))
			node.queue_free()
			f["node"] = null
			f["meshes"] = []
			f.erase("fade_materials")


func visible_buildings_ready() -> bool:
	for f in building_fades:
		if f.get("base_visible", false) and not is_instance_valid(f["node"]):
			return false
	return true


## Isolated material copies fade on every renderer, including the web.
func _set_building_opacity(f: Dictionary, opacity: float) -> void:
	if not f.has("fade_materials"):
		var copies := {}
		var bindings := []
		for gi in f["meshes"]:
			if not gi is MeshInstance3D or gi.mesh == null:
				continue
			for surface in gi.mesh.get_surface_count():
				var original: Material = gi.get_active_material(surface)
				if not original is BaseMaterial3D and not (original is ShaderMaterial and original.shader.resource_path in ["res://scripts/gfx/cove_stucco.gdshader", "res://scripts/gfx/cove_roof.gdshader"]):
					continue
				if not copies.has(original):
					var faded := original.duplicate() as Material
					if faded is BaseMaterial3D:
						faded.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					copies[original] = faded
				bindings.append({"mesh": gi, "surface": surface, "original": original,
					"override": gi.get_surface_override_material(surface), "faded": copies[original]})
		# Keep material_override precedence (notably signs) while fading each mesh's active surface materials.
		var overrides := {}
		for binding in bindings:
			var mesh: MeshInstance3D = binding["mesh"]
			if mesh.material_override != null:
				overrides[mesh] = mesh.material_override
		f["fade_materials"] = {"copies": copies, "bindings": bindings, "overrides": overrides}
	var cache: Dictionary = f["fade_materials"]
	for original: Material in cache["copies"]:
		var faded: Material = cache["copies"][original]
		if faded is BaseMaterial3D:
			var colour: Color = original.albedo_color
			colour.a *= opacity
			faded.albedo_color = colour
		else:
			faded.set_shader_parameter("building_opacity", opacity)
	var fading := opacity < 1.0
	if cache.get("fading", false) == fading:
		return
	cache["fading"] = fading
	for mesh: MeshInstance3D in cache["overrides"]:
		mesh.material_override = cache["overrides"][mesh] if opacity == 1.0 else null
	for binding in cache["bindings"]:
		var mesh: MeshInstance3D = binding["mesh"]
		mesh.set_surface_override_material(binding["surface"], binding["override"] if opacity == 1.0 else binding["faded"])


func _read_input() -> void:
	if Input.is_action_just_pressed("menu"):
		_open_menu()
		return
	if Input.is_action_just_pressed("interact"):
		_interact()
		return
	_next_step()


## Starts the next step: held direction keys first, else the next tile of a tapped path.
## Returns true if the player started moving.
func _next_step() -> bool:
	var d := _key_dir()
	if d != Vector2i.ZERO:
		_clear_path()
	elif not _path.is_empty():
		return _follow_path()
	else:
		_walk_dir = Vector2i.ZERO
		return false
	return _step(d, Input.is_action_pressed("run"))


## The stick may walk to a diagonal neighbour; interactions and special tiles retain cardinal approaches.
func _step(d: Vector2i, run: bool) -> bool:
	facing = _four_way(d)
	VPer.face(player, d, true)
	_walk_dir = Vector2i.ZERO
	var target := player_pos + d
	# (the well's entrance ladder is climbed, not walked through: out of the cave you take hold of it and go up)
	var shaft := _shaft_way(target)
	if not shaft.is_empty() and player_pos == shaft["foot"]:
		_climb_out(shaft)
		return true
	if d.x != 0 and d.y != 0:
		if not _can_step(player_pos, target):
			if diagonal_movement:
				var x := Vector2i(d.x, 0)
				var y := Vector2i(0, d.y)
				var x_free := _can_step(player_pos, player_pos + x) and _beast_at(player_pos + x) == null
				var y_free := _can_step(player_pos, player_pos + y) and _beast_at(player_pos + y) == null
				if x_free != y_free:
					return _step(x if x_free else y, run)
				if x_free and y_free and map.has("streamed_desert"):
					if map["exits"].has(player_pos + x):
						return _step(x, run)
					if map["exits"].has(player_pos + y):
						return _step(y, run)
			return false
		_begin_step(target, run)
		_walk_dir = d
		return true
	# (Dustwell's well isn't walked into: it's used, from any side, like a prop; see _well_at)
	if d == Vector2i(0, -1) and doors.has(target) and not doors[target].get("well", false):
		_enter_building(doors[target])
		return false
	if room_walls != null and room_walls.door_leaves.has(target) and map["exits"].has(target):
		_through_door(target)
		return false
	if _locked_exit(target) and Elev.joined(map, player_pos, target):
		_try_locked_door(target)
		return false
	var spiral: Dictionary = _spiral_exit(target)
	if not spiral.is_empty():
		if player_pos == spiral["approach"]:
			_take_spiral(spiral)
		return false
	if stair_ways.has(target) and map["exits"].has(target) and _can_step(player_pos, target):
		_take_stairs(target)
		return false
	var wb = _beast_at(target)
	if wb != null:
		# (only a beast on your own level: one at the foot or top of a cliff just blocks the way)
		if Elev.joined(map, player_pos, target):
			_bump_wild(wb)
		return false
	# (a block up or down a cliff can't be reached to push)
	if pushables.has(target) and (not Elev.joined(map, player_pos, target) or not _push(target, d)):
		return false
	if _can_step(player_pos, target):
		_begin_step(target, run)
		_walk_dir = d
		return true
	return false


## Centre to centre, at the same ground speed for cardinal and diagonal steps.
func _begin_step(target: Vector2i, run: bool) -> void:
	moving = true
	move_t = 0.0
	move_from = tile_pos(player_pos)
	move_to = tile_pos(target)
	_move_length = Vector2(target - player_pos).length()
	var ladder := _ladder_dir(player_pos) != Vector2i.ZERO or _ladder_dir(target) != Vector2i.ZERO
	player_pos = target
	move_speed = 4.6 * (1.0 + GameState.gear_fx("speed")) * (1.7 if run else 1.0)
	if ladder:
		# onto, along or off a ladder: hand over hand at CLIMB_SPEED, up or down it (counted along the climb, so a tall
		# ladder takes longer than a short one)
		var rise := move_to.y - move_from.y
		move_speed = CLIMB_SPEED * (1.0 + GameState.gear_fx("speed")) * (1.3 if run else 1.0) * _move_length / sqrt(_move_length * _move_length + rise * rise)


## Going out by a door in the room's wall: you stop in front of it, and it swings open, away from you, as the room
## fades out (main.gd _do_goto). Unless you can't go yet (Story.can_use_exit: the phone ringing as you go to leave
## home), when you turn back into the room.
func _through_door(t: Vector2i) -> void:
	_clear_path()
	busy = true
	var ex: Dictionary = map["exits"][t]
	var ok: bool = await Story.can_use_exit(self, ex)
	if not ok:
		busy = false
		facing = -facing
		VPer.face(player, facing)
		return
	if room_walls.door_leaves[t].has("batwing"):
		# walk into the doorway: the leaves give way and flap back behind you
		var into := {0: func() -> void: room_walls.open_door(t, 0.4)}
		_walk_stairs([player.position, player.position.lerp(tile_pos(t), 0.9)], into)
		while not _climb.is_empty():
			await get_tree().process_frame
		await get_tree().create_timer(0.3).timeout
	else:
		room_walls.open_door(t)
		# (a moment of it opening before the fade starts)
		await get_tree().create_timer(0.12).timeout
	busy = false
	GameState.main.goto_map(ex["to"], ex["spawn"], ex.get("face", Vector2i.ZERO))


## The batwing doors on the building entered at tile `door` (the saloon's, frontier_builder.gd), or null.
func _batwings(door: Vector2i) -> Node3D:
	for f in building_fades:
		var b: Dictionary = f["b"]
		if b.get("door") == door and String(b.get("frontier", "")) == "saloon":
			_load_building(f)
			return (f["node"] as Node).find_child("Batwings", true, false) as Node3D
	return null


## The way between the street and the inside of batwing doors `doors`: inside them, on the boards before them, and at
## the boardwalk's edge.
func _batwing_way(doors: Node3D) -> Array:
	var at := doors.global_position
	return [at + Vector3(0, 0, -0.32), at + Vector3(0, 0, 0.45), at + Vector3(0, 0, 1.0)]


## Up onto the boardwalk and in through the batwing doors, which swing shut behind you.
func _push_through(doors: Node3D) -> void:
	_clear_path()
	var way := _batwing_way(doors)
	var push := func() -> void: Batwings.swing(doors.get_child(0), doors.get_child(1), Batwings.OPEN, 0.3)
	_walk_stairs([player.position, way[2], way[1], way[0]], {2: push})
	while not _climb.is_empty():
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout


## Arriving on the street from the saloon: you wait inside its doors until the map is revealed (begin_door_arrival),
## then push out through them to tile `p`.
func _wait_behind_batwings(doors: Node3D, p: Vector2i) -> void:
	busy = true
	var way := _batwing_way(doors)
	player.position = way[0]
	Batwings.swing(doors.get_child(0), doors.get_child(1), 0.0, 0.0)
	_door_arrival = func() -> void:
		var push := func() -> void: Batwings.swing(doors.get_child(0), doors.get_child(1), -Batwings.OPEN, 0.35)
		var done := func() -> void: busy = false
		_walk_stairs([way[0], way[1], way[2], tile_pos(p)], {0: push}, false, done)


func begin_door_arrival() -> void:
	if _door_arrival.is_valid():
		_door_arrival.call()
		_door_arrival = Callable()


## Whether tile t is a doorway still shut by its flag (map "locked_doors": Dibble's planks in the Dustwell Well). You
## can't walk into one: you stop in front of it and try it from there (_try_locked_door).
func _locked_exit(t: Vector2i) -> bool:
	var ex: Dictionary = map["exits"].get(t, {})
	return ex.has("locked_by") and not GameState.flag(String(ex["locked_by"]))


## Trying a locked door from the tile in front of it (walking into it, or pressing A at it): it stays shut and you
## stay put, unless you have its key (Story.can_use_exit), when you go on through.
func _try_locked_door(t: Vector2i) -> void:
	_clear_path()
	busy = true
	var ex: Dictionary = map["exits"][t]
	var ok: bool = await Story.can_use_exit(self, ex)
	busy = false
	if ok:
		GameState.main.goto_map(ex["to"], ex["spawn"], ex.get("face", Vector2i.ZERO))


## The way up the ladder on tile p, or ZERO if there's none: a rope ladder up a cliff (a ROPE tile on a ramp), or one of
## a cave's wooden ladders (every ramp in a "cavern" room, well_cave.gd _ladders). You climb them facing them.
func _ladder_dir(p: Vector2i) -> Vector2i:
	if not Elev.has(map) or p.x < 0 or p.y < 0 or p.x >= map["w"] or p.y >= map["h"]:
		return Vector2i.ZERO
	var d := Elev.ramp_dir(map, p)
	if d == Vector2i.ZERO:
		return d
	# (Dale's workroom has a stone stairway instead: walked like any ramp)
	if MapGen.get_t(map, p.x, p.y) == MapGen.ROPE or map.get("room", {}).get("cavern", false) \
			and not map.get("room", {}).get("stone_stairs", false):
		return d
	return Vector2i.ZERO


## A frame of the hero on a ladder, or stepping off one: on its tile you face it and climb it hand over hand (up it or
## down it, by the way you're going), its rungs passing at the pace you climb; off it, you turn back the way you go.
func _climb_ladder() -> void:
	var tile := Vector2i(floori(player.position.x), floori(player.position.z))
	var d := _ladder_dir(tile)
	var was := _on_ladder
	_on_ladder = d != Vector2i.ZERO
	if _on_ladder:
		if was:
			anim_t += VPer.climb_phase(player.position.y - _ladder_y)
		_ladder_y = player.position.y
		var going := move_to - move_from
		var up := bool(player.get_meta("climb_up", true))
		if moving and absf(going.y) > 0.001:
			up = going.y > 0.0
		VPer.set_climb(player, true, up, Elev.edge(map, tile, d) - Elev.edge(map, tile, -d))
		VPer.face(player, d, true)
	elif was:
		VPer.set_climb(player, false)
		VPer.face(player, facing, true)


## The well's entrance ladder, if t is the mat at the back of its great chamber that the rope ladder climbs out of: the
## way up to the town (every other way out of a cave room leads to another room of the cave). {"tile", "foot", "exit"},
## or {} where there's no such ladder.
func _shaft_way(t: Vector2i) -> Dictionary:
	if not interior or not map.get("room", {}).get("well", false):
		return {}
	var ex: Dictionary = map["exits"].get(t, {})
	if ex.is_empty() or String(ex.get("to", "")).contains("#"):
		return {}
	var foot := Vector2i(t.x, t.y + 1)
	if not _walkable(foot):
		return {}
	return {"tile": t, "foot": foot, "exit": ex}


## The point `k` of the way up the well's entrance ladder, 0 at its foot on the floor and 1 the height you climb to,
## just in front of its rungs and leaning in towards the rock as the ladder does.
func _shaft_point(foot: Vector2i, k: float) -> Vector3:
	var at := tile_pos(foot)
	return Vector3(at.x, at.y + k * SHAFT_CLIMB, at.z + SHAFT_STAND - k * SHAFT_LEAN)


## Take hold of the well's entrance ladder at its foot and climb it up out of the cave, or come down it into the cave,
## hand over hand at CLIMB_SPEED, facing it; `then` runs once you're at the other end (see _shaft_climb).
func _climb_shaft(shaft: Dictionary, up: bool, then: Callable) -> void:
	_clear_path()
	busy = true
	facing = Vector2i(0, -1)
	VPer.face(player, facing, true)
	player_pos = shaft["foot"]
	player.position = _shaft_point(player_pos, 0.0 if up else 1.0)
	VPer.set_climb(player, true, up, 6.0)
	_shaft = {"foot": shaft["foot"], "up": up, "k": 0.0 if up else 1.0, "then": then}


## Leaving the well's caves by their entrance ladder: you take hold of it where you stand and climb it up out of the
## cave, and the way back to the town takes you once you're up (see _climb_shaft).
func _climb_out(shaft: Dictionary) -> void:
	_clear_path()
	busy = true
	var ex: Dictionary = shaft["exit"]
	if not await Story.can_use_exit(self, ex):
		busy = false
		return
	var go := func() -> void:
		GameState.main.goto_map(ex["to"], ex["spawn"], ex.get("face", Vector2i.ZERO))
	_climb_shaft(shaft, true, go)


## A frame of a climb up or down the well's entrance ladder (_climb_shaft): you climb it facing the rock, the rungs
## passing under your hands and feet at the pace you climb, and at either end you let go and do what the climb was for.
func _shaft_climb(delta: float) -> void:
	if _shaft.is_empty():
		return
	# (nothing else may take the hero over halfway up or down it)
	busy = true
	var up := bool(_shaft["up"])
	var way := 1.0 if up else -1.0
	var step := CLIMB_SPEED * delta * (1.0 + GameState.gear_fx("speed"))
	var foot: Vector2i = _shaft["foot"]
	var k := clampf(float(_shaft["k"]) + way * step / SHAFT_CLIMB, 0.0, 1.0)
	_shaft["k"] = k
	player.position = _shaft_point(foot, k)
	anim_t += VPer.climb_phase(way * step)
	_stride = 0.0
	VPer.set_climb(player, true, up, 6.0)
	VPer.face(player, facing, true)
	if (up and k < 1.0) or (not up and k > 0.0):
		return
	var then: Callable = _shaft["then"]
	_shaft = {}
	VPer.set_climb(player, false)
	if not up:
		# (down at the foot: you step off the ladder onto the floor before turning from it into the cave)
		var off := create_tween()
		off.tween_property(player, "position", tile_pos(foot), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await off.finished
	busy = false
	then.call()


## Coming down the well's entrance ladder into its caves: at its foot you turn from it into the cave.
func _shaft_landed() -> void:
	facing = Vector2i(0, 1)
	VPer.face(player, facing, true)
	GameState.pos = player_pos
	GameState.facing = facing


## Onto a house's stairs, at their open end (stair_ways): you walk on up the flight from its foot, or down into the
## stairwell from beside its top step and on down it, and the room starts to fade as you start up (or down) them. On
## the other floor you're seen coming the rest of the way (_arrive_by_stairs).
func _take_stairs(t: Vector2i) -> void:
	_clear_path()
	busy = true
	var ex: Dictionary = map["exits"][t]
	if not await Story.can_use_exit(self, ex):
		busy = false
		return
	var f := RoomBuilder.flight(map, t)
	var n: int = f["n"]
	var go := func() -> void:
		busy = false
		GameState.main.goto_map(ex["to"], ex["spawn"], ex.get("face", Vector2i.ZERO), STAIR_FADE)
	if MapGen.get_t(map, t.x, t.y) == MapGen.STAIRS_UP:
		# to the bottom step (the fade starts there), and on up the flight
		_walk_stairs([tile_pos(player_pos), _on_flight(f, 0.0 if player_pos == t - f["up"] else 0.5), _on_flight(f, n - 0.5)], {1: go})
	else:
		# down onto the top step (the fade starts as you step down), and on down
		_walk_stairs([tile_pos(player_pos), _on_flight(f, n - 0.5), _on_flight(f, 0.5)], {0: go})


## The exterior's stair flights are the same mesh on street and roof.
func _spiral_origin() -> Vector3:
	if interior:
		return Vector3(map["w"] * 0.5, -SkyTower.ROOF_Y, map["h"] * 0.5)
	var b: Dictionary = map["spiral_building"]
	return Vector3(b["x"] + b["w"] * 0.5, _lift(b["door"]), b["y"] + b["d"] * 0.5)


func _spiral_exit(tile: Vector2i) -> Dictionary:
	var ex: Dictionary = map["exits"].get(tile, {})
	return ex if ex.get("spiral", false) else {}


func _spiral_points(leaving: bool) -> Array:
	var origin := _spiral_origin()
	var clip := SkyTower.stair_clip(interior)
	var points := clip.map(func(p: Vector3) -> Vector3: return origin + p)
	var landing := tile_pos(player_pos)
	if interior:
		points.append(landing)
	else:
		points.push_front(landing)
	if interior == leaving:
		points.reverse()
	return points


func _take_spiral(ex: Dictionary) -> void:
	_clear_path()
	busy = true
	if not await Story.can_use_exit(self, ex):
		busy = false
		return
	var points := _spiral_points(true)
	# Keep moving on the last few treads as the screen goes dark.
	var cut := points.size() - 4
	var go := func() -> void:
		busy = false
		GameState.main.goto_map(ex["to"], ex["spawn"], Vector2i.ZERO, SPIRAL_FADE)
	_walk_stairs(points, {cut: go}, true)


func begin_spiral_arrival() -> void:
	busy = true
	var done := func() -> void:
		facing = Vector2i.UP if interior else Vector2i.DOWN
		VPer.face(player, facing, true)
		busy = false
	_walk_stairs(_spiral_points(false), {}, true, done)


## Arriving at `p` from the other floor by a house's stairs (spawn key "from_above": at the foot of a flight; "entry":
## beside the top step of a stairwell): you come down the last of the flight and step off its foot, or up out of the
## stairwell onto the floor, as the room fades in (see _take_stairs).
func _arrive_by_stairs(key: String, p: Vector2i) -> void:
	for t in stair_ways:
		var flight_up := MapGen.get_t(map, t.x, t.y) == MapGen.STAIRS_UP
		if not p in stair_ways[t] or flight_up != (key == "from_above"):
			continue
		var f := RoomBuilder.flight(map, t)
		var n: int = f["n"]
		busy = true
		var done := func() -> void: busy = false
		if flight_up:
			_walk_stairs([_on_flight(f, n - 1.0), _on_flight(f, 0.0), tile_pos(p)], {2: done})
		else:
			_walk_stairs([_on_flight(f, n - 1.5), _on_flight(f, n - 0.5), tile_pos(p)], {2: done})
		return


## The point `s` tiles along a house's stairs (RoomBuilder.flight `f`), from the bottom end of their foot, on their
## treads: up from the floor on a flight, down below it in a stairwell (see RoomBuilder _flight and _well).
func _on_flight(f: Dictionary, s: float) -> Vector3:
	var foot: Vector2i = f["foot"]
	var up: Vector2i = f["up"]
	var n: int = f["n"]
	var tread := RoomBuilder.H / (n * 4.0)
	var at := Vector3(foot.x + 0.5, 0.0, foot.y + 0.5) + Vector3(up.x, 0, up.y) * (s - 0.5)
	if MapGen.get_t(map, foot.x, foot.y) == MapGen.STAIRS_UP:
		at.y = s * RoomBuilder.H / n + tread / 2.0 if s > 0.0 else 0.0
	else:
		at.y = -((n - s) * RoomBuilder.H / n + tread / 2.0)
	return at


## Starts a walk on the stairs through `points` (see _climb_on), doing on[i] as you reach point i.
func _walk_stairs(points: Array, on := {}, curve := false, done := Callable()) -> void:
	_climb = {"points": points, "i": 0, "on": on, "curve": curve, "done": done}
	player.position = points[0]


## A frame of a walk on the stairs: on through its points at STAIR_SPEED (counted across the ground, so the legs keep
## pace), turning to face each new way. It ends at the last point.
func _climb_on(delta: float) -> void:
	var pts: Array = _climb["points"]
	var left := delta * STAIR_SPEED
	anim_t += VPer.phase_for(left, STAIR_SPEED)
	_stride = move_toward(_stride, STAIR_SPEED, delta * 30.0)
	while true:
		var i: int = _climb["i"]
		var act = _climb["on"].get(i)
		if act != null:
			_climb["on"].erase(i)
			(act as Callable).call()
		if i >= pts.size() - 1:
			var done: Callable = _climb["done"]
			_climb = {}
			if done.is_valid():
				done.call()
			return
		var to: Vector3 = pts[i + 1] - player.position
		var flat := Vector2(to.x, to.z).length()
		var way := Vector2i(int(signf(to.x)) if absf(to.x) > 0.01 else 0, int(signf(to.z)) if absf(to.z) > 0.01 else 0)
		if _climb["curve"] and flat > 0.001:
			VPer.face_yaw(player, atan2(to.x, to.z), true)
		elif way != Vector2i.ZERO and way != facing:
			facing = way
			VPer.face(player, facing, true)
		if left < flat:
			player.position += to * (left / flat)
			return
		left -= flat
		player.position = pts[i + 1]
		_climb["i"] = i + 1


func _on_step_done() -> void:
	GameState.steps += 1
	_check_puzzle_solved()
	var under := MapGen.get_t(map, player_pos.x, player_pos.y)
	var wet_step := Shoreline.step_sound(map, player_pos)
	Sfx.play(wet_step if wet_step != "" else ("step_grass" if under in [MapGen.GRASS, MapGen.TALL, MapGen.FLOWERS, MapGen.SAND, MapGen.MIST] else "step_stone"), 0.12)
	if GameState.incense_steps > 0:
		GameState.incense_steps -= 1
		if GameState.incense_steps == 0:
			UI.toast("The incense wore off.", "pouch")
	if map.has("streamed_desert") and await DesertCrossing.on_step(self):
		return
	if map["exits"].has(player_pos):
		var ex: Dictionary = map["exits"][player_pos].duplicate()
		busy = true
		var ok: bool = await Story.can_use_exit(self, ex)
		busy = false
		if not ok:
			var back := player_pos - facing
			if _walkable(back):
				player_pos = back
				player.position = tile_pos(back)
				facing = -facing
				VPer.face(player, facing)
			return
		# (out past the open sand at the desert's rim: a longer fade, so the step through the edge is seen)
		GameState.main.goto_map(ex["to"], ex["spawn"], ex.get("face", Vector2i.ZERO), 0.7 if ex.get("desert_edge", false) else 0.25)
		return
	if map.get("sandstorm", false):
		# a step into the Dune Road's sandstorm is as far as you get
		_clear_path()
		busy = true
		await Story.sandstorm_stop(self)
		busy = false
		return
	if await _check_trainer_sight():
		return
	if await Story.field_guide_on_step(self):
		return


## A trainer who can see you (straight ahead, up to their sight, and to either side up to their "side_sight", 0 for
## most) comes over and battles. lessons_only: just the teachers (see spot_you). A teacher whose lesson needs another
## one first doesn't notice you yet. Nobody spots you mid-climb on a ladder: they wait until you step off it.
func _check_trainer_sight(lessons_only := false) -> bool:
	if GameState.party.is_empty():
		return false
	if _ladder_dir(player_pos) != Vector2i.ZERO:
		return false
	for p in npcs.keys():
		var n: Dictionary = npcs[p]
		# (someone with something to tell you watches for you the same way, until "notice_flag" is set: Slim)
		var waiting := not lessons_only and n.has("notice_flag") and not GameState.flag(String(n["notice_flag"]))
		if not waiting and (n.get("kind", "") != "trainer" or GameState.flag(n.get("flag", ""))):
			continue
		if n.get("manual_only", false):
			continue
		if (lessons_only and not n.has("lesson")) or (n.has("needs") and not GameState.flag(String(n["needs"]))):
			continue
		var f: Vector2i = n.get("facing", Vector2i(0, 1))
		var side := int(n.get("side_sight", 0))
		var looks := [[f, int(n.get("sight", 4))], [Vector2i(f.y, -f.x), side], [Vector2i(-f.y, f.x), side]]
		for look in looks:
			var d: Vector2i = look[0]
			var i := _sight_reach(p, d, int(look[1]))
			if i == 0:
				continue
			# they stop you: a tapped walk ends here. Spotted from the side, they turn to you first.
			_clear_path()
			busy = true
			if d != f:
				n["facing"] = d
				var node: Node3D = n.get("node", null)
				if node != null and node.has_node("Body"):
					VPer.face(node, d)
			await _trainer_approach(n, p, i)
			busy = false
			return true
	return false


## How many tiles from p along d you stand (0 if you're not within `reach` of it, or a wall, cliff edge or someone
## else is in the way).
func _sight_reach(p: Vector2i, d: Vector2i, reach: int) -> int:
	for i in range(1, reach + 1):
		var q: Vector2i = p + d * i
		# nobody looks past a cliff's edge (they couldn't come over to you)
		if not Elev.joined(map, q - d, q):
			return 0
		if q == player_pos:
			return i
		if not MapGen.walkable(MapGen.get_t(map, q.x, q.y)) or npcs.has(q):
			return 0
	return 0


## The shortest walk from p to a tile that passes `done`, up to `limit` steps, never through you; empty if there's none.
func _npc_path(p: Vector2i, done: Callable, limit: int) -> Array:
	var came := {p: p}
	var steps := {p: 0}
	var queue: Array[Vector2i] = [p]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if done.call(c):
			var way := [c]
			while c != p:
				c = came[c]
				way.push_front(c)
			return way
		if steps[c] >= limit:
			continue
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var q: Vector2i = c + d
			if came.has(q) or q == player_pos or not _walkable(q) or not Elev.joined(map, c, q):
				continue
			came[q] = c
			steps[q] = steps[c] + 1
			queue.append(q)
	return []


## Walks an NPC along `way` (from where they stand), at the trainers' jog.
func _walk_npc(n: Dictionary, way: Array) -> void:
	var node: Node3D = n["node"]
	node.set_meta("posed", true)
	var per_tile := VPer.phase_for(1.0, 1.0 / 0.22)
	for i in range(1, way.size()):
		if node.has_node("Body"):
			VPer.face(node, way[i] - way[i - 1])
		var tw := create_tween()
		tw.tween_property(node, "position", tile_pos(way[i]), 0.22)
		if node.has_node("Body"):
			tw.parallel().tween_method(func(ph: float): VPer.animate(node, ph, 1.0 / 0.22), (i - 1) * per_tile, i * per_tile, 0.22)
		await tw.finished
	node.remove_meta("posed")
	if node.has_node("Body"):
		VPer.animate(node, 0.0, 0.0)
	npcs.erase(way.front())
	npcs[way.back()] = n
	n["pos"] = way.back()


## Walks an NPC out of the way to `to` once they've had their say.
func step_aside(n: Dictionary, to: Vector2i) -> void:
	var way := _npc_path(n["pos"], func(c: Vector2i): return c == to, 12)
	if way.size() > 1:
		await _walk_npc(n, way)


## The teachers don't wait for you to take a step: arriving on a map (Youngster Kit as you come through his door, the
## Bellerive arena's Coach Rory at its entrance), or after another teacher's lesson, automatic teachers who can see
## you come over. Manual teachers stay at their posts.
## Other trainers only notice you once you walk into their sight.
func spot_you() -> void:
	if frozen or player == null or (GameState.main != null and GameState.main.in_battle):
		return
	await _check_trainer_sight(true)


func _trainer_approach(n: Dictionary, p: Vector2i, dist: int) -> void:
	var mark: Label3D = n.get("mark", null)
	if mark:
		mark.visible = true
	Sfx.play("encounter")
	await get_tree().create_timer(0.6).timeout
	if mark:
		mark.visible = false
	var f: Vector2i = n["facing"]
	var node: Node3D = n["node"]
	var cur := p
	node.set_meta("posed", true)
	# a jog: a tile every 0.22 s, the legs keeping pace
	var per_tile := VPer.phase_for(1.0, 1.0 / 0.22)
	for i in dist - 1:
		var nxt := cur + f
		var tw := create_tween()
		tw.tween_property(node, "position", tile_pos(nxt), 0.22)
		if node.has_node("Body"):
			tw.parallel().tween_method(func(ph: float): VPer.animate(node, ph, 1.0 / 0.22), i * per_tile, (i + 1) * per_tile, 0.22)
		await tw.finished
		cur = nxt
	node.remove_meta("posed")
	if node.has_node("Body"):
		VPer.animate(node, 0.0, 0.0)
	npcs.erase(p)
	npcs[cur] = n
	n["pos"] = cur
	facing = -f
	VPer.face(player, facing)
	await Story.talk(self, n)


func _interact() -> void:
	# (standing on a spell mark that draws nothing, like the lake's rock shelf: its square is cast from on the spot)
	var on_mark: Dictionary = npcs.get(player_pos, {})
	if not on_mark.is_empty() and on_mark.get("walk_over", false):
		busy = true
		_clear_path()
		await _talk(on_mark)
		busy = false
		return
	if weapon_obstacles != null:
		var fixture: Dictionary = weapon_obstacles.from_facing()
		if not fixture.is_empty():
			busy = true
			_clear_path()
			await weapon_obstacles.use(fixture)
			busy = false
			return
	var t := _facing_tile()
	var spiral: Dictionary = _spiral_exit(t)
	if not spiral.is_empty() and player_pos == spiral["approach"]:
		_take_spiral(spiral)
		return
	if _locked_exit(t) and Elev.joined(map, player_pos, t):
		await _try_locked_door(t)
		return
	# (the spa's sign hangs on the platform's railing, read from the floor below it as well as from the platform)
	var hung: bool = interior and map.get("furniture", {}).get(t, "") == "hot_tub_sign"
	if hung:
		busy = true
		await Places.prop(MapGen.get_t(map, t.x, t.y), map, self, t)
		busy = false
		return
	# nothing up or down a cliff is in reach (but you can cast a line down into the water, and take a boat that floats at
	# the water's surface from the bank or step beside it)
	if not Elev.joined(map, player_pos, t) and MapGen.get_t(map, t.x, t.y) != MapGen.WATER and not _floats(t):
		return
	t = npc_footprints.get(t, t)
	var wb = _beast_at(t)
	if wb != null:
		_bump_wild(wb)
		return
	if ducks.has(t):
		# a duck only ever quacks: each press the next note up the scale, so pressing on makes it sing
		var duck: Node3D = ducks[t]
		duck.face(Vector3(player_pos.x - t.x, 0, player_pos.y - t.y))
		duck.quack()
		return
	busy = true
	if room_walls != null and room_walls.shelf_doors.has(t):
		_clear_path()
		await room_walls.shelf_doors[t].use(self)
	elif npcs.has(t):
		var n: Dictionary = npcs[t]
		_face_npc(n, -facing, true)
		await _talk(n)
	elif not _well_at(t).is_empty():
		await _enter_building(_well_at(t))
	elif doors.has(t):
		await _enter_building(doors[t])
	elif items.has(t):
		await _pickup(items[t])
	elif shards.has(t):
		_pickup_shard(shards[t])
	elif map.get("obstacles", {}).has(t):
		await Story.field_move(self, map["obstacles"][t])
	elif map.get("counter_phone", Vector2i(-1, -1)) == t:
		await Phone.call_home(self)
	elif _counter_like(t) and _across_counter(t) != Vector2i(-999, -999):
		var n2: Dictionary = npcs[_across_counter(t)]
		_face_npc(n2, -facing, true)
		await _talk(n2)
	elif map["signs"].has(t):
		await UI.say([map["signs"][t]])
	elif map.get("payphone", Vector2i(-1, -1)) == t:
		await Phone.call_home(self, Phone.FEE)
	elif MapGen.get_t(map, t.x, t.y) == MapGen.STATUE:
		var race: int = map["statue"]["race"]
		var lines := ["A %s statue of %s, guardian of %s." % [WorldDB.statue_metal(map_id), RaceDB.race_name(race), map["name"]],
			WorldDB.TOWNS.get(map_id, {}).get("blurb", "")]
		var mv: String = WorldDB.TOWNS.get(map_id, {}).get("signature", "")
		if mv != "":
			var kin := RaceDB.race_name(RaceDB.first_form(race))
			lines.append("The plaque reads: \"Our own %s, who roams the town, knows %s: the mightiest %s move its kind can ever know.\"" % [RaceDB.race_name(race), MoveDB.get_move(mv)["name"], MoveDB.get_move(mv)["el"]])
			lines.append("\"It will teach it to any %s (or one grown from one) of Lv %d or more, and only those, and only here. Bring yours to meet it!\"" % [kin, MoveDB.SIGNATURE_LEVEL])
		await UI.say(lines)
	elif interior and MapGen.get_t(map, t.x, t.y) in PROP_CODES:
		await Places.prop(MapGen.get_t(map, t.x, t.y), map, self, t)
	elif map.get("fall_spots", {}).has(t) and MapGen.get_t(map, t.x, t.y) == MapGen.WATER:
		await UI.say(["The path has sunk under the water here, with the fall pouring in over it."])
	elif map.get("basins", {}).has(t):
		pass
	elif MapGen.get_t(map, t.x, t.y) == MapGen.WATER:
		await Fishing.cast(self, t)
	busy = false


## Jared's kind of company: a few ducks floating by the banks of freshwater roads (Shoreline.duck_spots).
func _place_ducks(pads: Array) -> void:
	ducks.clear()
	for p in Shoreline.duck_spots(map, pads):
		var duck: Node3D = preload("res://scripts/gfx/duck.gd").new()
		duck.floating = true
		duck.wander = true
		duck.size = 1.6
		duck.position = Vector3(p.x + 0.5, Elev.surface(map, p) + Shoreline.WATER_Y - Shoreline.drop(map, p.x + 0.5, p.y + 0.5), p.y + 0.5)
		duck.rotation.y = float(posmod(p.x * 7 + p.y * 13, 12)) * TAU / 12.0
		add_child(duck)
		ducks[p] = duck


# ---------------------------------------------------------------- fishing (see fishing.gd)
## The rippling water where fish bite best: over each spot's 4-tile-square patch, a scatter of ripples of different
## sizes, each three rings spreading out one after another, out of step with the others.
func _build_ripples() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 1, 1, 0.7)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.34
	torus.outer_radius = 0.4
	torus.rings = 24
	torus.ring_segments = 4
	torus.material = m
	var rng := RandomNumberGenerator.new()
	rng.seed = map_id.hash() + 41
	var n := MapLoader.FISH_AREA
	for p in map.get("fish_spots", {}):
		var c: Vector2i = p
		# the patch's corner and far corner, in the world
		var lo := Vector2(c.x - 1, c.y - 1)
		for e in 7:
			var at := lo + Vector2(rng.randf_range(0.4, n - 0.4), rng.randf_range(0.4, n - 0.4))
			var q := Vector2i(floori(at.x), floori(at.y))
			# only over water (the patch can run past the map's edge, where the sea carries on)
			var inside: bool = q.x >= 0 and q.y >= 0 and q.x < map["w"] and q.y < map["h"]
			if inside and MapGen.get_t(map, q.x, q.y) != MapGen.WATER:
				continue
			var rings := []
			for k in 3:
				var mi := MeshInstance3D.new()
				mi.mesh = torus
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.position = Vector3(at.x, _lift(q) - 0.1 - Shoreline.drop(map, at.x, at.y), at.y)
				add_child(mi)
				rings.append(mi)
			ripples.append([rings, rng.randf(), rng.randf_range(0.55, 1.7)])


## Boats moored in the water (map "boats": x, z, yaw, model, length), rocking gently.
func _build_boats() -> void:
	for bt in map.get("boats", []):
		var name := String(bt[3])
		# Bellerive's own (harbor_boats.gd), or one of the PSX pack's
		var own := HarborBoats.has(name)
		var mi := MeshInstance3D.new()
		mi.mesh = HarborBoats.mesh(name) if own else VA.mesh(name)
		var bb := mi.mesh.get_aabb() if own else VA.aabb(name)
		var s := float(bt[4]) / maxf(0.01, maxf(bb.size.x, bb.size.z))
		mi.scale = Vector3(s, s, s)
		var holder := Node3D.new()
		# on the water's surface (terrain_mesh.gd _liquid)
		var at := Vector2i(floori(float(bt[0])), floori(float(bt[1])))
		var beached := map.has("beached_hull")
		holder.name = "Boat"
		holder.position = Vector3(float(bt[0]), _lift(at) - (0.0 if beached else 0.12 + Shoreline.drop(map, bt[0], bt[1])), float(bt[1]))
		holder.rotation.y = deg_to_rad(float(bt[2]))
		# (the harbour's own boats are drawn with their waterline at 0)
		mi.position.y = 0.0 if own else -float(BOAT_DEPTH.get(name, 0.0)) - bb.position.y * s
		holder.add_child(mi)
		add_child(holder)
		boat_nodes.append(holder)
		if beached:
			# heeled over and slewed where the water left her, her stern settled, in heaps of dried mud (the river film rights her:
			# Story._lake_fill_scene)
			holder.rotation.x = BEACHED_PITCH
			holder.rotation.z = BEACHED_ROLL
			holder.rotation.y += BEACHED_SKEW
		if beached and own:
			var mud := MeshInstance3D.new()
			mud.name = "BoatMud"
			mud.mesh = HarborBoats.beached_mud()
			mud.scale = mi.scale
			mud.position = holder.position
			mud.rotation.y = holder.rotation.y
			add_child(mud)
		if not beached:
			bobbers.append([holder, holder.position.y, 1.3 + float(bt[0]) * 0.01, BOAT_BOB])


## The fishing line cast into water tile `t`: a red-and-white float bobbing there, and the line out to it from your
## rod. Free it once you're done.
func fishing_line(t: Vector2i) -> Node3D:
	VPer.face(player, t - player_pos)
	var holder := Node3D.new()
	add_child(holder)
	var fl := Node3D.new()
	fl.name = "Float"
	var top := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	var red := StandardMaterial3D.new()
	red.albedo_color = Color("#e03030")
	sm.material = red
	top.mesh = sm
	top.position.y = 0.05
	fl.add_child(top)
	var low := MeshInstance3D.new()
	var sm2 := SphereMesh.new()
	sm2.radius = 0.08
	sm2.height = 0.12
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("#f4f0e8")
	sm2.material = white
	low.mesh = sm2
	low.position.y = -0.03
	fl.add_child(low)
	fl.position = tile_pos(t) + Vector3(0, -0.08, 0)
	holder.add_child(fl)
	bobbers.append([fl, fl.position.y, 3.0])
	# the rod in your hands, cast out over the water; the line runs from its tip down to the float (see _aim_line)
	VPer.set_ready(player, "rod")
	VPer.set_action(player, "cast")
	var line := _rod_mesh(Vector3.ZERO, Vector3.UP, 0.008, Color("#e8e8e8"))
	line.name = "Line"
	line.visible = false
	holder.add_child(line)
	holder.set_meta("float", fl)
	fishing = holder
	return holder


## Done fishing: the line comes in and the rod is put away.
func reel_in(holder: Node3D) -> void:
	if fishing == holder:
		fishing = null
	if is_instance_valid(holder):
		holder.queue_free()
	VPer.set_ready(player, "")


## The fishing line now: a slight sag from the rod's tip to the float, which bobs and dips under it.
func _aim_line() -> void:
	if not is_instance_valid(fishing):
		fishing = null
		return
	var line := fishing.get_node_or_null("Line") as MeshInstance3D
	var fl: Node3D = fishing.get_meta("float")
	var tip = VPer.rod_tip(player)
	if line == null or tip == null or not is_instance_valid(fl):
		if line != null:
			line.visible = false
		return
	_string_line(line, tip, fl.global_position + Vector3(0, 0.1, 0))


## The lines of the people fishing, near enough to see: from each one's rod tip down into the water ahead of them.
func _aim_npc_lines() -> void:
	for node in rod_lines.duplicate():
		if not is_instance_valid(node):
			rod_lines.erase(node)
			continue
		if not node.is_visible_in_tree() or node.position.distance_squared_to(player.position) >= 300.0:
			continue
		var line := node.get_node_or_null("Line") as MeshInstance3D
		var tip = VPer.rod_tip(node)
		if line == null or tip == null:
			continue
		_string_line(line, tip, (node.get_node("Body") as Node3D).to_global(Vector3(0, -0.1, 2.1)))


## Stretches a thin line made by _rod_mesh(Vector3.ZERO, Vector3.UP, ...) from `a` to `b` (world space).
func _string_line(line: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var span := a.distance_to(b)
	if span < 0.01:
		return
	var up := (b - a) / span
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	line.global_transform = Transform3D(Basis(side, up * span, side.cross(up)), (a + b) / 2.0)
	line.visible = true


## Something nibbles: the float bobs under.
func dip_line(holder: Node3D) -> void:
	if not is_instance_valid(holder):
		return
	var fl := holder.get_node_or_null("Float") as Node3D
	if fl == null:
		return
	for b in bobbers:
		if b[0] == fl:
			bobbers.erase(b)
			break
	var tw := create_tween().set_loops(4)
	var water := fl.position.y + 0.08
	tw.tween_property(fl, "position:y", water - 0.3, 0.12)
	tw.tween_property(fl, "position:y", water - 0.12, 0.18)


## The rod in your hands moves with the fight: "strike" as you hook it, "reel" with each turn of the reel.
func rod_action(kind: String) -> void:
	VPer.set_action(player, kind)


## A thin pole from `a` to `b` (a fishing rod, or its line).
func _rod_mesh(a: Vector3, b: Vector3, r := 0.025, col := Color("#6a4a2a")) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r * 0.6
	cyl.bottom_radius = r
	cyl.height = a.distance_to(b)
	cyl.radial_segments = 6
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	cyl.material = m
	mi.mesh = cyl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(side, up, side.cross(up)).orthonormalized(), (a + b) / 2.0)
	return mi


func _facing_tile() -> Vector2i:
	return player_pos + facing


## The person standing behind a counter tile: straight across, or one step to either side.
func _across_counter(t: Vector2i) -> Vector2i:
	var f := t - player_pos
	if f.x != 0 and f.y != 0:
		return Vector2i(-999, -999)
	var side := Vector2i(f.y, f.x)
	for q in [t + f, t + f + side, t + f - side]:
		if npcs.has(q):
			return q
	return Vector2i(-999, -999)


func _counter_like(t: Vector2i) -> bool:
	# (Rosa is spoken to across her desk)
	return MapGen.get_t(map, t.x, t.y) in [MapGen.COUNTER, MapGen.CRYSTAL, MapGen.TABLE] or map.get("furniture", {}).get(t, "") == "cash_desk"


func _enter_building(b: Dictionary) -> void:
	var was_busy := busy
	busy = true
	if Places.door_locked(b):
		await Places.knock(b, self)
		busy = was_busy
		return
	if not await Story.can_enter(self, b):
		busy = was_busy
		return
	if b.get("exterior_spiral", false):
		_clear_path()
		var origin := _spiral_origin()
		_walk_stairs([player.position, origin + Vector3(0, SkyTower.QUAY, 2.10),
			origin + Vector3(0, SkyTower.QUAY, SkyTower.ENTRY_Z + 0.15)])
		while not _climb.is_empty():
			await get_tree().process_frame
	elif _batwings(b["door"]) != null:
		await _push_through(_batwings(b["door"]))
	elif biome.get("style", "") == "roundwood":
		_clear_path()
		var stairs: Array = load("res://scripts/gfx/island_buildings.gd").hut_stairs(b, _lift(b["door"]))
		stairs[0] = player.position
		_walk_stairs(stairs)
		while not _climb.is_empty():
			await get_tree().process_frame
	busy = was_busy
	GameState.facing = Vector2i(0, -1)
	GameState.main.goto_map(b["interior"], "entry")


## A stable source for someone speaking through a closed door. Match fitted exteriors to their actual leaf;
## stage-room doors share RoomBuilder's height. Markers belong to the world and are reused between knocks.
func door_speaker(tile: Vector2i) -> Node3D:
	if _door_speakers.has(tile):
		return _door_speakers[tile]
	var source := Node3D.new()
	source.name = "DoorVoice_%d_%d" % [tile.x, tile.y]
	source.position = tile_pos(tile)
	var height := RoomBuilder.DOOR_H if interior else 2.3
	if doors.has(tile):
		var b: Dictionary = doors[tile]
		var plan: Dictionary = b.get("cove_plan", b.get("house_plan", {}))
		if not plan.is_empty():
			var centre: Vector3 = plan["door_at"]
			height = plan["door_size"].y
			source.position = Vector3(float(b["x"]) + float(b["w"]) / 2.0, _lift(tile), float(b["y"]) + float(b["d"]) / 2.0) + centre - Vector3(0, height / 2.0, 0)
		else:
			source.position.z += 0.45
	source.set_meta("speech_bounds", AABB(Vector3(-0.45, 0, 0), Vector3(0.9, height, 0)))
	add_child(source)
	_door_speakers[tile] = source
	return source


## Talking with someone (Story.talk): they gesture as they speak (see VPer.set_talking), then stop.
## Named world dialogue attaches to people; through-door replies explicitly use door_speaker().
func speaker_node(speaker: String) -> Node3D:
	if speaker == "":
		return null
	for npc in npcs.values():
		var node: Node3D = npc.get("node", null)
		var matches := String(npc.get("name", "")) == speaker
		if npc.get("kind", "") == "keeper":
			matches = matches or speaker in Places.keeper_names(npc["building"])
		if matches and is_instance_valid(node) and (node.has_meta("skeleton") or node.has_meta("speech_bounds")):
			return node
		if matches and node is TrainerCell:
			return node.person
	return null


func _talk(n: Dictionary) -> void:
	var node: Node3D = n.get("node", null)
	var person: bool = node != null and node.has_meta("skeleton")
	if person:
		VPer.set_talking(node, true)
	# a menu they open (a shop's, a Beast Center's...) is shot over your shoulder at them
	var subject: Node3D = node.person if node is TrainerCell else node
	shot_subject = subject if is_instance_valid(subject) else null
	shot_phone = false
	await Story.talk(self, n)
	if shot_subject == subject:
		shot_subject = null
	if person and is_instance_valid(node):
		VPer.set_talking(node, false)


func _face_npc(n: Dictionary, f: Vector2i, smooth := false) -> void:
	var node: Node3D = n.get("node", null)
	if node == null or not node.has_node("Body") or n.get("fixed_facing", false):
		return
	# someone sitting at a table stays turned to it
	if VPer.pose_of(node) == "sit":
		return
	# someone lying back on a beach chaise stays lying on it (turning a rig laid flat swings it off the chair)
	if n.get("recline", false):
		return
	# a runner on a treadmill keeps running toward its console
	if n.get("treadmill", false):
		return
	# the nearer of the four ways
	n["facing"] = _four_way(f)
	VPer.face(node, n["facing"], smooth)


## An item lying about in a chest: its lid swings open, then the item goes into the bag, with its sound and its name
## in the top bar (no dialogue, so you walk on). The emptied chest stays, open.
func _pickup(it: Dictionary) -> void:
	var incoming: String = it["item"]
	var quantity := int(it.get("count", 1))
	var chest: bool = it.get("node") is Node3D and (it["node"] as Node3D).has_node("Lid")
	# the chest's sound rings out as the lid swings, not after it lands
	var sound := "item"
	if chest and not is_equal_approx((it["node"] as Node3D).get_node("Lid").rotation.x, TempleProps.LID_OPEN):
		Sfx.play(sound)
		sound = ""
		await TempleProps.open_chest(it["node"])
	if GameState.item_room(incoming) < quantity:
		if not await UI.ask("Your bag is full. Swap a stack for %s?" % ItemDB.item_name(incoming)):
			return
		var stacks := []
		var choices := []
		for id in GameState.inventory:
			if GameState.bag_exempt(id):
				continue
			var count: int = GameState.item_count(id)
			while count > 0:
				var amount := mini(count, GameState.ITEM_STACK_SIZE)
				stacks.append({"id": id, "count": amount})
				choices.append("Leave %s x%d" % [ItemDB.item_name(id), amount])
				count -= amount
		var c: int = await UI.choose("Swap out a stack", choices)
		if c < 0:
			return
		var swap: Dictionary = stacks[c]
		if not await UI.ask("Leave %s x%d here for %s?" % [ItemDB.item_name(swap["id"]), swap["count"], ItemDB.item_name(incoming)]):
			return
		GameState.remove_item(swap["id"], int(swap["count"]))
		GameState.add_item(incoming, quantity)
		GameState.set_flag(it["flag"])
		GameState.flags["bag_swap:" + String(it["flag"])] = {"item": swap["id"], "count": swap["count"]}
		it["item"] = swap["id"]
		it["count"] = swap["count"]
		UI.pickup(incoming, quantity, sound)
		return
	GameState.add_item(incoming, quantity)
	GameState.set_flag(it["flag"])
	GameState.flags.erase("bag_swap:" + String(it["flag"]))
	var node: Node3D = it["node"]
	if chest:
		opened_chests[it["pos"]] = node
	else:
		node.queue_free()
	items.erase(it["pos"])
	UI.pickup(incoming, quantity, sound)


func _pickup_shard(sh: Dictionary) -> void:
	GameState.set_flag(sh["flag"])
	GameState.shards += 1
	var node: Node3D = sh["node"]
	node.queue_free()
	shards.erase(sh["pos"])
	Sfx.play("shard")
	UI.top_bar.post("Crystal Shard", UI.Glyphs.tex("shard"), {"key": "shard", "sub": ("%d in your bag. Five buy a shield upgrade at Sparkwire Electronics in Bellerive." % GameState.shards) if GameState.shards < 5
		else "Enough for a shield upgrade at Sparkwire Electronics in Bellerive!"})


func _open_menu() -> void:
	if map.get("room_key", "") == "home_bed" and not GameState.flag("has_journal"):
		UI.toast("Your journal is by the bedroom door.")
		return
	busy = true
	GameState.pos = player_pos
	GameState.facing = facing
	await Menus.pause_menu(self)
	busy = false


func _animate_npcs(delta: float) -> void:
	var arrived := []
	for p in npcs:
		var n: Dictionary = npcs[p]
		# (untyped until checked: a freed node can't even be put in a Node3D var)
		var held = n.get("node", null)
		if not is_instance_valid(held):
			continue
		var node: Node3D = held
		# (a guardian resting in its nest lies still: no bob)
		if (n.get("beast_genes", null) != null or n.has("robot_body")) and not n.get("nest", false):
			var m: Node3D = node.get_node_or_null("Model")
			if m is BeastRig:
				# (a new beast bobs on its own, while it's near enough to see)
				m.set_process(node.position.distance_squared_to(player.position) < 300.0)
			elif m:
				m.position.y = absf(sin(_time * 2.6 + p.x)) * 0.06
		if n.get("swim", false):
			n["phase"] = float(n.get("phase", 0.0)) + delta * 1.2
			node.position.y = tile_pos(p).y + float(n["visual_offset"].y) + sin(float(n["phase"])) * 0.035
			VPer.animate(node, float(n["phase"]), 0.12)
			continue
		if n.get("treadmill", false):
			n["phase"] = float(n.get("phase", 0.0)) + VPer.phase_for(delta * 3.2, 3.2)
			VPer.animate(node, n["phase"], 3.2)
			continue
		if n.has("walking"):
			# a step across the room, legs and arms swinging
			var wk: Dictionary = n["walking"]
			wk["t"] = minf(1.0, float(wk["t"]) + delta / (ROAM_STEP * float(wk.get("length", 1.0))))
			node.position = (wk["from"] as Vector3).lerp(wk["to"], wk["t"])
			# a stroll, the legs keeping pace with the ground from one tile to the next
			n["phase"] = float(n.get("phase", 0.0)) + VPer.phase_for(delta / ROAM_STEP, 1.0 / ROAM_STEP)
			n["gait"] = move_toward(float(n.get("gait", 0.0)), 1.0 / ROAM_STEP, delta * 12.0)
			VPer.animate(node, n["phase"], n["gait"])
			if float(wk["t"]) >= 1.0:
				arrived.append(n)
		elif not node.has_meta("posed") and node.position.distance_squared_to(player.position) < 300.0:
			# standing about (near enough to see): settling from a walk, then breathing, shifting weight, looking round
			n["gait"] = move_toward(float(n.get("gait", 0.0)), 0.0, delta * 8.0)
			VPer.animate(node, float(n.get("phase", 0.0)), n["gait"])
	for n in arrived:
		n.erase("walking")
		if n.get("ground_shadow") != null:
			_lay_ground_shadow(n["ground_shadow"])
		if (n["node"] as Node3D).position.distance_squared_to(player.position) >= 300.0:
			n["gait"] = 0.0
			VPer.animate(n["node"], 0.0, 0.0)
	if not busy and not frozen and not UI.busy():
		_roam(delta)
	if busy:
		return
	if randf() < delta * 0.6:
		var keys := npcs.keys()
		if keys.is_empty():
			return
		var n2: Dictionary = npcs[keys[randi() % keys.size()]]
		if n2.get("wander", false):
			var dirs := [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]
			if interior:
				# indoors people glance around the room, never at a wall or the corner behind them
				var p2: Vector2i = n2["pos"]
				var to := Vector2(map["w"] - 1, map["h"] - 1) / 2.0 - Vector2(p2)
				dirs = dirs.filter(func(d): return not MapLoader.faces_wall(map, p2, d) and Vector2(d).dot(to) >= -0.01)
			if not dirs.is_empty():
				_face_npc(n2, dirs[randi() % dirs.size()])


func _roam(delta: float) -> void:
	for p in npcs.keys():
		var n: Dictionary = npcs[p]
		if not n.get("roam", false) or n.has("walking") or n.get("node", null) == null:
			continue
		n["roam_t"] = float(n.get("roam_t", randf_range(1.0, 4.0))) - delta
		if float(n["roam_t"]) > 0.0:
			continue
		n["roam_t"] = randf_range(2.0, 5.0)
		var dirs := FOUR_WAYS.duplicate()
		if diagonal_movement:
			dirs.append_array(DIAGONALS)
		dirs.shuffle()
		for d in dirs:
			var t: Vector2i = p + d
			if _roam_free(t, p, n):
				# Reserve immediately: two visitors must never pick the same destination.
				npcs.erase(p)
				npcs[t] = n
				n["pos"] = t
				_face_npc(n, d, true)
				n["walking"] = {"from": tile_pos(p), "to": tile_pos(t), "tile_from": p, "t": 0.0, "length": Vector2(d).length()}
				break


## Keep both ends occupied until a strolling person has finished their step.
func _npc_departing(t: Vector2i) -> bool:
	for n in npcs.values():
		if n.has("walking") and n["walking"].get("tile_from", Vector2i(-999, -999)) == t:
			return true
	return false


func _roam_free(t: Vector2i, from: Vector2i, n: Dictionary, check_step := true) -> bool:
	if diagonal_movement and check_step:
		if not _walker_can_step(from, t, func(p: Vector2i) -> bool: return _roam_free(p, from, n, false)):
			return false
	if not MapGen.get_t(map, t.x, t.y) in ROAM_FLOORS or map["exits"].has(t):
		return false
	var home: Vector2i = n.get("home", from)
	if absi(t.x - home.x) + absi(t.y - home.y) > ROAM_LEASH:
		return false
	if not _walkable(t) or t == player_pos or (check_step and not diagonal_movement and not Elev.joined(map, from, t)):
		return false
	if moving and tile_pos(t).distance_squared_to(move_from) < 0.01:
		return false
	if map.get("spawns", {}).values().has(t):
		return false
	for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
		var q: Vector2i = t + d
		if q == player_pos or (npcs.has(q) and q != from):
			return false
		if map["exits"].has(q) or doors.has(q) or stair_ways.has(q) or MapGen.get_t(map, q.x, q.y) == MapGen.LOCKED:
			return false
		if MapGen.get_t(map, q.x, q.y) in PROP_CODES and MapGen.get_t(map, q.x, q.y) != MapGen.FURN:
			return false
	# All free neighbours must still connect around the person. A visitor may
	# stroll across an open floor, but may never occupy a corridor's only route.
	var neighbours: Array[Vector2i] = []
	for d in FOUR_WAYS:
		var q: Vector2i = t + d
		if _walkable(q) and Elev.joined(map, t, q):
			neighbours.append(q)
	if neighbours.size() < 2:
		return false
	var seen := {neighbours[0]: true}
	var pending := [neighbours[0]]
	var index := 0
	while index < pending.size():
		var p: Vector2i = pending[index]
		index += 1
		for d in FOUR_WAYS:
			var q: Vector2i = p + d
			if q != t and not seen.has(q) and _can_step(p, q):
				seen[q] = true
				pending.append(q)
	for q in neighbours:
		if not seen.has(q):
			return false
	return true


## Someone standing in the way walks off it, tile by tile along `path` (their last tile is where they then stay),
## at a stroll, and turns to `face` there; whatever they blocked is free to walk on from then. `through_player`
## lets them go by the hero's own tile, for someone leaving with the hero stood in the lane they leave by.
func walk_npc_aside(n: Dictionary, path: Array, face: Vector2i, through_player := false) -> void:
	var node: Node3D = n.get("node", null)
	if diagonal_movement:
		var previous: Vector2i = n["pos"]
		var free := func(p: Vector2i) -> bool:
			return (through_player or p != player_pos) and (p == n["pos"] or p in n.get("blocks", []) or _walkable(p))
		for t: Vector2i in path:
			if not _walker_can_step(previous, t, free):
				return
			previous = t
	for occupied in n.get("blocks", []):
		npc_footprints.erase(occupied)
	n.erase("blocks")
	n.erase("blocking")
	npcs.erase(n["pos"])
	if node != null and not path.is_empty():
		node.set_meta("posed", true)
		var step := 0.32
		var per_tile := VPer.phase_for(1.0, 1.0 / step)
		var i := 0
		var phase := 0.0
		var at: Vector3 = node.position
		for t in path:
			var to: Vector3 = tile_pos(t)
			var d := Vector3(to.x - at.x, 0, to.z - at.z)
			if node.has_node("Body") and d.length() > 0.01:
				VPer.face(node, _four_way(Vector2i(roundi(signf(d.x)), roundi(signf(d.z)))), true)
			var tw := create_tween()
			tw.tween_property(node, "position", to, step * maxf(d.length(), 0.5))
			if node.has_node("Body"):
				# (held weakly: they can be taken off the map in the middle of a step)
				var walker: WeakRef = weakref(node)
				var phase_end := phase + per_tile * d.length() if diagonal_movement else (i + 1) * per_tile
				tw.parallel().tween_method(func(ph: float): if walker.get_ref() != null: VPer.animate(walker.get_ref(), ph, 1.0 / step), phase if diagonal_movement else i * per_tile, phase_end, step * maxf(d.length(), 0.5))
				phase = phase_end
			await tw.finished
			# (the hero can leave the map while somebody is still walking aside, or they can be taken off it: remove_npc)
			if not is_instance_valid(node) or n.has("removed"):
				return
			at = to
			i += 1
		node.remove_meta("posed")
		if node.has_node("Body"):
			VPer.animate(node, 0.0, 0.0)
	if n.has("removed"):
		return
	var end: Vector2i = path.back() if not path.is_empty() else n["pos"]
	n["pos"] = end
	n["home"] = end
	n.erase("visual_offset")
	npcs[end] = n
	if n.get("ground_shadow", null) != null:
		_lay_ground_shadow(n["ground_shadow"])
	_face_npc(n, face, true)


## Someone gone from the map. With `fade` they shrink away where they stand, which suits what appears out of
## nowhere; anyone leaving on their feet is walked off first and then `fade` false, so nobody shrinks in the street.
func remove_npc(n: Dictionary, fade := true) -> void:
	# (somebody still walking aside doesn't come back once they're gone)
	n["removed"] = true
	for occupied in n.get("blocks", []):
		npc_footprints.erase(occupied)
	var held = n.get("node", null)
	if is_instance_valid(held):
		var node: Node3D = held
		if not fade:
			node.queue_free()
		else:
			var tw := create_tween()
			tw.tween_property(node, "scale", Vector3(0.05, 0.05, 0.05), 0.4)
			tw.tween_callback(node.queue_free)
	# (only their own entry: someone else may stand where a walker set off from)
	if is_same(npcs.get(n["pos"]), n):
		npcs.erase(n["pos"])


func refresh_npc_marks() -> void:
	for p in npcs:
		var n: Dictionary = npcs[p]
		if n.has("story_mark"):
			n["story_mark"].visible = Story.npc_has_news(n)
