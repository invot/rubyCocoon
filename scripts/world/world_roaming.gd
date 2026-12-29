extends "res://scripts/world/world_movement.gd"
## Part of world.gd: tap to move, the wild beasts and the Beast Center machines and kennel.



func _note_keys() -> void:
	for a in DIR_ACTIONS:
		var d: Vector2i = DIR_ACTIONS[a]
		# The lookout faces back over the village, so screen-up is south there.
		if not _roof_ground.is_empty():
			d = -d
		if not Input.is_action_pressed(a):
			_held.erase(d)
		elif not d in _held:
			_held.append(d)


## Held directions combine only with the option on; off retains cardinal priority.
func _key_dir() -> Vector2i:
	if _held.is_empty():
		var stick := _stick_dir()
		return stick if _roof_ground.is_empty() else -stick
	if Prefs.diagonal_movement:
		var combined := Vector2i.ZERO
		for d: Vector2i in _held:
			combined += d
		return Vector2i(signi(combined.x), signi(combined.y))
	if _walk_dir in _held:
		return _walk_dir
	return _held.back()


## Read the active controller, including pads whose device ID is not zero.
func _stick_dir() -> Vector2i:
	if Prefs.diagonal_movement:
		return Controllers.direction()
	var stick := Controllers.stick()
	if stick == Vector2.ZERO:
		return Vector2i.ZERO
	return Vector2i(int(signf(stick.x)), 0) if absf(stick.x) > absf(stick.y) else Vector2i(0, int(signf(stick.y)))


func _clear_path() -> void:
	_path = []
	_path_goal = Vector2i(-999, -999)
	if _tap_ring:
		_tap_ring.visible = false


## Screen point -> the tile under it (on the ground plane).
func _tile_under(screen: Vector2) -> Vector2i:
	if cam == null:
		return Vector2i(-999, -999)
	var o := cam.project_ray_origin(screen)
	var n := cam.project_ray_normal(screen)
	if absf(n.y) < 0.001:
		return Vector2i(-999, -999)
	if Elev.has(map):
		# over cliffs and ramps: along the ray until it meets the ground
		var p := o
		for i in 1200:
			p += n * 0.05
			if p.y <= Elev.height_at(map, p.x, p.z) + Shoreline.bottom(map, p.x, p.z) + _grass_lift(Vector2i(floori(p.x), floori(p.z))):
				return Vector2i(floori(p.x), floori(p.z))
	var t := -o.y / n.y
	var hit := o + n * t
	return Vector2i(int(floor(hit.x)), int(floor(hit.z)))


## A prop floating on the water rather than standing on its tile (Dale's rowboat, Story.rowboat_scene): its tile is a
## gap with the water's surface over it, so it's used from the bank or step beside it whatever the drop beneath.
func _floats(t: Vector2i) -> bool:
	return bool(npcs.get(t, {}).get("float", false))


## Is there something to use on this tile? Returns "npc", "beast", "door", "item", "thing" or "".
func _usable(t: Vector2i) -> String:
	if not _spiral_exit(t).is_empty():
		return "spiral"
	if room_walls != null and room_walls.shelf_doors.has(t):
		return "thing"
	if npc_footprints.has(t):
		return "npc"
	if map.get("weapon_targets", {}).has(t):
		return "weapon"
	if npcs.has(t):
		return "npc"
	if _beast_at(t) != null:
		return "beast"
	if not _well_at(t).is_empty():
		return "well"
	if doors.has(t):
		return "door"
	if items.has(t) or shards.has(t):
		return "item"
	var c := MapGen.get_t(map, t.x, t.y)
	if map.get("obstacles", {}).has(t) or map["signs"].has(t) or c == MapGen.STATUE or (interior and c in PROP_CODES and c not in [MapGen.TABLE]):
		return "thing"
	return ""


func tap_at(screen: Vector2) -> void:
	if player == null or busy or frozen or UI.busy() or cam == null:
		return
	var t := _tile_under(screen)
	var now := Time.get_ticks_msec()
	var double := now - _last_tap_ms < int(DOUBLE_TAP * 1000.0) and Vector2(t - _last_tap_tile).length() <= 1.5
	_last_tap_ms = now
	_last_tap_tile = t
	# people, beasts, items and buildings stand up out of the ground: test the ray against their shapes first
	var hit := _pick(screen)
	if not hit.is_empty():
		_go_use(hit["tile"], hit["kind"], double)
		return
	if t.x < 0 or t.y < 0 or t.x >= map["w"] or t.y >= map["h"]:
		return
	var kind := _usable(t)
	if kind != "":
		_go_use(t, kind, double)
		return
	if MapGen.walkable(MapGen.get_t(map, t.x, t.y)):
		_walk_to([t], Vector2i(-999, -999), double)


## The nearest usable thing the tap ray passes through: {"tile", "kind"} or {}.
func _pick(screen: Vector2) -> Dictionary:
	var o := cam.project_ray_origin(screen)
	var n := cam.project_ray_normal(screen)
	var best := {}
	var best_d := INF
	var boxes := []
	if room_walls != null:
		for p in room_walls.shelf_doors:
			var bounds: AABB = room_walls.shelf_doors[p].bounds
			var end_x := minf(bounds.end.x, p.x + 1.0)
			bounds.position.x = maxf(bounds.position.x, p.x)
			bounds.size.x = end_x - bounds.position.x
			boxes.append([bounds, p, "thing"])
	if interior:
		# a doorway in a side wall is tapped anywhere in its opening, not only at its sill (the ground under a tap
		# higher up is the wall beside it); whatever stands nearer, in front of it, still wins
		for p: Vector2i in map.get("exits", {}):
			if MapGen.walkable(MapGen.get_t(map, p.x, p.y - 1)) or MapGen.walkable(MapGen.get_t(map, p.x, p.y + 1)):
				continue
			var side := 1 if _walkable(p + Vector2i.RIGHT) else (-1 if _walkable(p + Vector2i.LEFT) else 0)
			if side != 0:
				var face_x := p.x + 0.5 + 0.4 * side
				boxes.append([AABB(Vector3(face_x - 0.1, _lift(p), p.y + 0.1), Vector3(0.2, 1.6, 0.8)), p, "exit"])
	for p in map.get("weapon_targets", {}):
		boxes.append([AABB(tile_pos(p) + Vector3(-0.5, 0, -0.5), Vector3(1.0, 1.8, 1.0)), p, "weapon"])
	for p in map["signs"]:
		# Test the visible board before the facade behind it, so a wall-side sign can be tapped.
		boxes.append([AABB(_sign_pos(p) + Vector3(-0.45, 0, -0.12), Vector3(0.9, 1.0, 0.24)), p, "thing"])
	if map.has("counter_phone"):
		var p: Vector2i = map["counter_phone"]
		# Pick the raised handset itself rather than the floor or attendant behind it.
		boxes.append([AABB(tile_pos(p) + Vector3(-0.4, 1.0, -0.35), Vector3(0.8, 0.5, 0.7)), p, "thing"])
	for p in map.get("furniture", {}):
		var kind: String = map["furniture"][p]
		if kind == "hot_tub_sign":
			# the small plaque on the platform's front railing (hotel_spa.gd plaque)
			var on_wall := not MapGen.walkable(MapGen.get_t(map, p.x, p.y))
			var mid := HotelSpa.wall_plaque_at(p, _lift(p + Vector2i.DOWN)) if on_wall else HotelSpa.plaque_at(p, RoomBuilder.DAIS_H)
			boxes.append([AABB(mid - Vector3(0.42, 0.22, 0.02), Vector3(0.84, 0.44, 0.12)), p, "thing"])
		elif kind == "ice_maker":
			boxes.append([AABB(tile_pos(p) + Vector3(-0.48, 0, -0.48), Vector3(0.96, 1.24, 0.96)), p, "thing"])
	for p in npcs:
		if npcs[p].get("id", "") == "tide_switch" and not (npcs[p]["node"] as Node3D).visible:
			continue
		if npcs[p].has("pick_bounds"):
			var bounds: AABB = npcs[p]["pick_bounds"]
			bounds.position += (npcs[p]["node"] as Node3D).position
			boxes.append([bounds, p, "npc"])
			continue
		var offset: Vector3 = npcs[p].get("pick_offset", npcs[p].get("visual_offset", Vector3.ZERO))
		boxes.append([AABB(Vector3(p.x + 0.15, _lift(p), p.y + 0.15) + offset, Vector3(0.7, 1.9, 0.7)), p, "npc"])
	for w in wilds:
		var wp: Vector3 = (w["node"] as Node3D).position
		boxes.append([AABB(wp - Vector3(0.4, 0, 0.4), Vector3(0.8, 1.3, 0.8)), w["pos"], "beast"])
	for p in items:
		boxes.append([AABB(Vector3(p.x + 0.2, _lift(p), p.y + 0.2), Vector3(0.6, 0.7, 0.6)), p, "item"])
	for p in shards:
		boxes.append([AABB(Vector3(p.x + 0.2, _lift(p), p.y + 0.2), Vector3(0.6, 0.9, 0.6)), p, "item"])
	if map.has("spiral_building"):
		var approach: Vector2i = map["spawns"]["from_spiral"]
		var tile := approach + (Vector2i.DOWN if interior else Vector2i.UP)
		var origin := _spiral_origin()
		var offset := Vector3(-0.56, SkyTower.ROOF_Y, 1.72) if interior else Vector3(SkyTower.RUN_RADIUS - 0.5, 0, 0.0)
		var size := Vector3(1.12, 0.95, 0.77) if interior else Vector3(1.0, 1.0, 2.58)
		boxes.append([AABB(origin + offset, size), tile, "spiral"])
	for f in building_fades:
		var b: Dictionary = f["b"]
		# Hidden buildings must not steal a tap through an invisible roof's bounds.
		if not doors.has(b["door"]) or not f.get("base_visible", false):
			continue
		boxes.append([AABB(Vector3(float(b["x"]), _lift(b["door"]), float(b["y"])), Vector3(float(b["w"]), float(b.get("height", 2.4)) + 1.2, float(b["d"]))), b["door"], "door"])
	for bx in boxes:
		var hit_p = (bx[0] as AABB).intersects_ray(o, n)
		if hit_p == null:
			continue
		var d := ((hit_p as Vector3) - o).length()
		if d < best_d:
			best_d = d
			best = {"tile": bx[1], "kind": bx[2]}
	return best


## Keep the rendered sign and its tap bounds together beside a building's front wall.
func _sign_pos(p: Vector2i) -> Vector3:
	var at := tile_pos(p)
	if MapGen.get_t(map, p.x, p.y - 1) == MapGen.BUILDING:
		at.z = p.y + 0.12
	return at


## Dustwell's well, if tile t is part of it: unlike a building it is never walked into, only used (the action button,
## or a tap) while facing any tile of it, from any side.
func _well_at(t: Vector2i) -> Dictionary:
	var b := _building_at(t)
	return b if b.get("well", false) else {}


func _building_at(t: Vector2i) -> Dictionary:
	if MapGen.get_t(map, t.x, t.y) != MapGen.BUILDING and MapGen.get_t(map, t.x, t.y) != MapGen.DOOR:
		return {}
	for b in map["buildings"]:
		if b["shop"] == "decor":
			continue
		if t.x >= int(b["x"]) and t.x < int(b["x"]) + int(b["w"]) and t.y >= int(b["y"]) and t.y < int(b["y"]) + int(b["d"]):
			return b
	return {}


## Walk next to `t` and use it (doors are walked into; wild beasts are bumped into).
func _go_use(t: Vector2i, kind: String, run: bool) -> void:
	t = npc_footprints.get(t, t)
	if kind == "exit":
		_walk_to([t], Vector2i(-999, -999), run)
		return
	# the kennel's pens are behind Pip's counter: tapping one goes to ask Pip
	if interior and MapGen.get_t(map, t.x, t.y) == MapGen.KENNEL:
		for p in npcs:
			if npcs[p].get("id", "") == "kennel_keeper":
				t = p
				kind = "npc"
	if kind == "door" and doors.get(t, {}).get("well", false):
		kind = "well"
	var spots := []
	if kind == "well":
		# any tile beside the well, on any side
		var b := _well_at(t)
		for y in range(int(b["y"]), int(b["y"]) + int(b["d"])):
			for x in range(int(b["x"]), int(b["x"]) + int(b["w"])):
				for d: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
					var q := Vector2i(x, y) + d
					if _well_at(q).is_empty() and Elev.joined(map, q, Vector2i(x, y)):
						spots.append(q)
	elif kind == "spiral":
		spots = [_spiral_exit(t)["approach"]]
	elif kind == "weapon":
		spots = [weapon_obstacles.approach(map["weapon_targets"][t])]
	elif kind == "door":
		spots = [t + Vector2i(0, 1)]
	else:
		# (something with a footprint, such as the water temple's fountain, is reached from beside any of its tiles)
		var body: Array = [t] + (npcs[t].get("blocks", []) if npcs.has(t) else [])
		for c: Vector2i in body:
			for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
				if c != t and not (c + d) in body and Elev.joined(map, c + d, c):
					spots.append(c + d)
		for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
			# (not from up or down a cliff; a boat floating on the water is reached from the bank or step beside it)
			if (Elev.joined(map, t + d, t) or (_floats(t) and _walkable(t + d))) and not (t + d) in body:
				spots.append(t + d)
			# people behind a counter are reached from the other side of it
			if _counter_like(t + d):
				spots.append(t + d * 2)
	if player_pos in spots:
		_use_from_here(t, kind)
		return
	_walk_to(spots, t, run)


func _use_from_here(t: Vector2i, kind: String) -> void:
	var d := t - player_pos
	if kind == "weapon":
		var target: Vector2i = map["weapon_targets"][t]["targets"][0]
		d = Vector2i(signi(target.x - player_pos.x), signi(target.y - player_pos.y))
	elif kind == "well":
		# face whichever tile of the well is beside you
		var b := _well_at(t)
		for side in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]:
			if _well_at(player_pos + side) == b:
				d = side
				break
	elif absi(d.x) + absi(d.y) != 1 and npcs.has(t) and npcs[t].has("blocks") and _footprint_side(t) != Vector2i.ZERO:
		# face whichever tile of the footprint is beside you
		d = _footprint_side(t)
	elif absi(d.x) + absi(d.y) == 2:
		d /= 2
	facing = d
	VPer.face(player, facing)
	_clear_path()
	if kind == "door" or kind == "beast":
		_step(d, false)
	else:
		_interact()


## The direction from the hero to a tile of `anchor`'s footprint right beside them, or zero if none is.
func _footprint_side(anchor: Vector2i) -> Vector2i:
	for side in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]:
		if npc_footprints.get(player_pos + side, Vector2i(-999, -999)) == anchor:
			return side
	return Vector2i.ZERO


## Finds a path to the nearest of `goals` and starts following it.
func _walk_to(goals: Array, use_tile: Vector2i, run: bool) -> void:
	var goal_set := {}
	for g in goals:
		if g == player_pos or _walkable(g):
			goal_set[g] = true
	if goal_set.is_empty():
		return
	var prev := {player_pos: player_pos}
	var queue := [player_pos]
	var found := Vector2i(-999, -999)
	var qi := 0
	while qi < queue.size() and qi < 2500:
		var p: Vector2i = queue[qi]
		qi += 1
		if goal_set.has(p):
			found = p
			break
		for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
			var q: Vector2i = p + d
			if prev.has(q) or not _can_step(p, q) or _beast_at(q) != null or (map["exits"].has(q) and not goal_set.has(q)):
				continue
			prev[q] = p
			queue.append(q)
	if found.x == -999:
		return
	var path := []
	var cur := found
	while cur != player_pos:
		path.push_front(cur)
		cur = prev[cur]
	_path = path
	_path_run = run
	_path_goal = use_tile
	_show_tap_ring(found if use_tile.x == -999 else use_tile)
	if _path.is_empty() and use_tile.x != -999:
		_use_from_here(use_tile, _usable(use_tile) if _usable(use_tile) != "" else "door")
	elif not moving:
		_follow_path()


func _follow_path() -> bool:
	if _path.is_empty():
		return false
	var nxt: Vector2i = _path.pop_front()
	var d := nxt - player_pos
	if absi(d.x) + absi(d.y) != 1:
		_clear_path()
		return false
	var ok := _step(d, _path_run)
	if not ok:
		_clear_path()
		return false
	if _path.is_empty():
		var goal := _path_goal
		if goal.x != -999:
			# use it once this last step lands
			_path_goal = Vector2i(-999, -999)
			_arrive_use.call_deferred(goal)
		elif _tap_ring:
			_tap_ring.visible = false
	return true


func _arrive_use(goal: Vector2i) -> void:
	while moving:
		await get_tree().process_frame
	if busy or frozen or UI.busy():
		return
	var kind := _usable(goal)
	if kind == "" and not _building_at(goal).is_empty():
		kind = "door"
	if kind != "":
		_use_from_here(goal, kind)
	if _tap_ring:
		_tap_ring.visible = false


func _show_tap_ring(t: Vector2i) -> void:
	if _tap_ring == null:
		_tap_ring = MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.28
		tm.outer_radius = 0.4
		tm.rings = 12
		tm.ring_segments = 6
		_tap_ring.mesh = tm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("#ffd040")
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tap_ring.material_override = m
		_tap_ring.scale = Vector3(1, 0.3, 1)
		add_child(_tap_ring)
	_tap_ring.position = tile_pos(t) + Vector3(0, 0.05, 0)
	_tap_ring.visible = true


## Pause the grace period with field interactions and map transitions, so all three seconds are usable.
## GameState holds only the transient countdown, allowing it to follow the player onto another map.
func _update_wild_grace(delta: float) -> void:
	if GameState.wild_grace_left > 0.0 and not busy and not frozen and not UI.busy() \
			and GameState.main != null and not GameState.main.in_battle and not GameState.main._transitioning:
		GameState.wild_grace_left = maxf(0.0, GameState.wild_grace_left - delta)
	var material := _player_material
	if GameState.wild_grace_left > 0.0 and GameState.wild_grace_pulse:
		var elapsed := GameState.WILD_BATTLE_GRACE - GameState.wild_grace_left
		var pulse := (cos(elapsed * TAU / WILD_PULSE_PERIOD) + 1.0) * 0.5
		_player_grace_material.set_shader_parameter("opacity", lerpf(WILD_OPACITY_MIN, WILD_OPACITY_MAX, pulse))
		material = _player_grace_material
	# Material alpha also works on Mobile and Compatibility, where GeometryInstance3D.transparency is ignored.
	for mesh: MeshInstance3D in _player_meshes:
		if mesh.material_override != material:
			mesh.material_override = material


func _spawn_wilds() -> void:
	# (no beasts out in a sandstorm)
	if demo or map.get("encounter", {}).is_empty() or player == null or map.get("sandstorm", false):
		return
	# the Coastal Path has only its teachers until you have a flute
	if map["encounter"].get("after_flute", false) and not GameState.has_flute():
		return
	if map.has("streamed_desert"):
		_wild_target = maxi(1, roundi(5 * (1.0 + GameState.gear_fx("encounter"))))
		for i in _effective_wild_target():
			_spawn_wild(8.0)
			await _build_checkpoint()
		return
	_wild_cands = []
	for y in map["h"]:
		for x in map["w"]:
			var c := MapGen.get_t(map, x, y)
			if (interior and (c == MapGen.MIST or _roams_floor(c))) or (not interior and c in [MapGen.TALL, MapGen.GRASS, MapGen.SAND, MapGen.FLOWERS]):
				if map.has("wild_area") and not map["wild_area"].has(Vector2i(x, y)):
					continue
				_wild_cands.append(Vector2i(x, y))
	if _wild_cands.is_empty():
		return
	var target := clampi(_wild_cands.size() / 24, 3, 7)
	# (a temple's maze: a few, prowling its narrow walkways)
	if map["encounter"].get("roam", false):
		target = clampi(_wild_cands.size() / 40, 2, 4)
	target = int(round(target * (1.0 + GameState.gear_fx("encounter"))))
	_wild_target = target
	for i in _effective_wild_target():
		_spawn_wild(6.0)
		await _build_checkpoint()


## True if wild beasts can walk on a room's floor tile `c`: in a temple's maze ("roam"), the walkways between its
## channels, not just their own ground.
func _roams_floor(c: int) -> bool:
	return map.get("encounter", {}).get("roam", false) and c in [MapGen.ITILE, MapGen.IFLOOR]


func _spawn_wild(min_dist: float) -> void:
	for attempt in 40:
		var p: Vector2i
		if map.has("streamed_desert"):
			p = player_pos + Vector2i(randi_range(-20, 20), randi_range(-20, 20))
			if Vector2(p - player_pos).length() > 22.0:
				continue
		else:
			p = _wild_cands[randi() % _wild_cands.size()]
		if Vector2(p - player_pos).length() < min_dist or not _wild_free(p, {}):
			continue
		# they like the tall grass best
		if not interior and MapGen.get_t(map, p.x, p.y) != MapGen.TALL and randf() < 0.4:
			continue
		var foes: Array = Story.roll_wild(map)
		if foes.is_empty():
			return
		var dirs := [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]
		var w := {"beasts": foes, "pos": p, "home": p, "facing": dirs[randi() % 4], "state": "wander", "t": randf_range(0.5, 2.5),
			"moving": false, "from": tile_pos(p), "to": tile_pos(p), "mt": 0.0, "speed": WILD_WANDER_SPEED, "lost": 0.0, "phase": randf() * TAU}
		_make_wild_node(w)
		wilds.append(w)
		return


func _make_wild_node(w: Dictionary) -> void:
	var root := Node3D.new()
	var lead = w["beasts"][0]
	var body := _beast_node(lead.genes, 0.72)
	body.name = "Lead"
	root.add_child(body)
	var followers := []
	for i in range(1, w["beasts"].size()):
		var f := _beast_node(w["beasts"][i].genes, 0.62)
		f.position = Vector3(-0.45, 0, 0.28 if i == 1 else -0.28)
		root.add_child(f)
		followers.append(f)
	w["followers"] = followers
	var mark := Label3D.new()
	mark.font = UIKit.font_body()
	mark.font_size = 64
	mark.outline_size = 12
	mark.outline_modulate = Color("#2a1a1a")
	mark.pixel_size = 0.01
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.no_depth_test = true
	mark.position = Vector3(0, 2.2, 0)
	mark.visible = false
	root.add_child(mark)
	w["mark"] = mark
	root.position = tile_pos(w["pos"])
	add_child(root)
	w["node"] = root
	_face_wild(w, true)
	if not interior:
		# (on the root, not the beasts: an old model hops, and its shade stays on the ground)
		w["shadows"] = [_ground_shadow(root, BEAST_SHADOW * 0.72)]
		for f in followers:
			w["shadows"].append(_ground_shadow(root, BEAST_SHADOW * 0.62, (f as Node3D).position))


## Turns a wild beast to its facing: over a moment, as people turn (see _animate_wild), unless at_once.
func _face_wild(w: Dictionary, at_once := false) -> void:
	var d: Vector2i = w["facing"]
	w["yaw_to"] = atan2(-float(d.y), float(d.x))
	if at_once:
		(w["node"] as Node3D).rotation.y = float(w["yaw_to"])


## True while a wild beast is still turning to its facing.
func _wild_turning(w: Dictionary) -> bool:
	return absf(angle_difference((w["node"] as Node3D).rotation.y, float(w.get("yaw_to", 0.0)))) >= 0.02


func _set_mark(w: Dictionary, text: String, col := Color.WHITE) -> void:
	var m: Label3D = w["mark"]
	m.visible = text != ""
	m.text = text
	m.modulate = col


## The roaming wild beast on tile `q`, if any.
func _beast_at(q: Vector2i):
	for w in wilds:
		if w["pos"] == q:
			return w
	return null


## True if a wild beast could stand on p (stepping there from `from`, if given: not up or down a cliff).
func _wild_free(p: Vector2i, w: Dictionary, from := Vector2i(-999, -999)) -> bool:
	if p.x < 1 or p.y < 1 or p.x >= map["w"] - 1 or p.y >= map["h"] - 1 or p == player_pos:
		return false
	if from.x != -999:
		if diagonal_movement:
			if not _walker_can_step(from, p, _wild_free.bind(w)):
				return false
		elif not Elev.joined(map, from, p):
			return false
	var c := MapGen.get_t(map, p.x, p.y)
	if not MapGen.walkable(c) or (interior and c != MapGen.MIST and not _roams_floor(c)) or c == MapGen.DOOR or c == MapGen.ICE:
		return false
	# beasts can't climb: they never set foot on a ladder (a rope up a cliff, the Well's wooden ones)
	if _ladder_dir(p) != Vector2i.ZERO:
		return false
	# wild beasts keep out of the push puzzles, and in a town keep to its meadow
	if map.has("puzzle_area") and (map["puzzle_area"] as Rect2i).grow(1).has_point(p):
		return false
	if map.has("wild_area") and not map["wild_area"].has(p):
		return false
	if npcs.has(p) or items.has(p) or opened_chests.has(p) or shards.has(p) or pushables.has(p) or map["exits"].has(p) or doors.has(p - Vector2i(0, 1)):
		return false
	for o in wilds:
		if o != w and o["pos"] == p:
			return false
	return true


## Packs and fair fights come straight at you; only a lone, hopelessly outmatched beast runs away.
func _wild_bold(w: Dictionary) -> bool:
	return (w["beasts"] as Array).size() > 1 or int(w["beasts"][0].level) > GameState.best_level() - WILD_FLEE_GAP


## True if the beast can see (or hear) the player right now.
func _wild_sees(w: Dictionary) -> bool:
	if GameState.wild_grace_left > 0.0:
		return false
	if GameState.incense_steps > 0 and GameState.incense_kind < 0:
		return false
	var to := Vector2(player_pos - w["pos"])
	var dist := to.length()
	if dist < 0.5:
		return true
	# nothing on another level notices you, by sight or by ear (a ramp's slope counts as the level it joins)
	if not _wild_same_level(w["pos"], player_pos):
		return false
	if moving and move_speed > 6.0 and dist <= WILD_HEAR:
		return true
	var sight := WILD_SIGHT
	if MapGen.get_t(map, player_pos.x, player_pos.y) == MapGen.TALL:
		sight *= 0.5
	if dist > sight:
		return false
	if to.normalized().dot(Vector2(w["facing"]).normalized()) < 0.35:
		return false
	return _line_clear(w["pos"], player_pos)


## True if tiles a and b are on the same level for a wild beast: no cliff's height between their surfaces.
func _wild_same_level(a: Vector2i, b: Vector2i) -> bool:
	return absf(Elev.surface(map, a) - Elev.surface(map, b)) <= Elev.LEVEL_H * 0.6


func _line_clear(a: Vector2i, b: Vector2i) -> bool:
	# not up or down a cliff, nor over a rise between (a ramp climbs at most half a level a tile)
	var cliff := Elev.LEVEL_H * 0.6
	if absf(Elev.surface(map, a) - Elev.surface(map, b)) > cliff:
		return false
	var steps := int(ceil(Vector2(b - a).length() * 2.0))
	for i in range(1, steps):
		var p := Vector2(a).lerp(Vector2(b), float(i) / float(steps)).round()
		var q := Vector2i(int(p.x), int(p.y))
		if q == a or q == b:
			continue
		if MapGen.get_t(map, q.x, q.y) in SIGHT_BLOCKERS:
			return false
		if absf(Elev.surface(map, q) - Elev.surface(map, a)) > cliff and absf(Elev.surface(map, q) - Elev.surface(map, b)) > cliff:
			return false
	return true


func _wild_step(w: Dictionary, d: Vector2i, speed: float) -> bool:
	w["facing"] = d
	_face_wild(w)
	var q: Vector2i = w["pos"] + d
	if not _wild_free(q, w, w["pos"]):
		return false
	w["from"] = (w["node"] as Node3D).position
	w["to"] = tile_pos(q)
	w["pos"] = q
	w["mt"] = 0.0
	w["moving"] = true
	w["speed"] = speed
	w["length"] = Vector2(d).length() if diagonal_movement else 1.0
	return true


## Steps towards (sign 1) or away from (sign -1) the player, one of the four ways. Returns false if boxed in.
func _wild_step_rel(w: Dictionary, sgn: int, speed: float) -> bool:
	var best := []
	var best_d := INF
	var here := Vector2(player_pos - w["pos"]).length()
	var directions := FOUR_WAYS + DIAGONALS if diagonal_movement else FOUR_WAYS
	for d in directions:
		var q: Vector2i = w["pos"] + d
		if not _wild_free(q, w, w["pos"]) and not (sgn > 0 and q == player_pos and Elev.joined(map, w["pos"], q)):
			continue
		var dist := Vector2(player_pos - q).length() * float(sgn)
		if sgn < 0 and -dist <= here - 0.01:
			continue
		if dist < best_d - 0.01:
			best = [d]
			best_d = dist
		elif absf(dist - best_d) <= 0.01:
			best.append(d)
	if best.is_empty():
		return false
	var d2: Vector2i = best[randi() % best.size()]
	if w["pos"] + d2 == player_pos:
		w["facing"] = d2
		_face_wild(w)
		return false
	return _wild_step(w, d2, speed)


func _animate_wild(w: Dictionary, delta: float) -> void:
	var node: Node3D = w["node"]
	# turning to a new facing: quickly, but not all at once (as people do)
	var yaw_to := float(w.get("yaw_to", node.rotation.y))
	if absf(angle_difference(node.rotation.y, yaw_to)) < 0.02:
		node.rotation.y = yaw_to
	else:
		# (a slow frame doesn't snap it round)
		node.rotation.y = lerp_angle(node.rotation.y, yaw_to, 1.0 - exp(-clampf(delta, 0.0, 1.0 / 30.0) * 14.0))
	if w["moving"]:
		w["mt"] = float(w["mt"]) + delta * float(w["speed"]) / float(w.get("length", 1.0))
		if float(w["mt"]) >= 1.0:
			node.position = w["to"]
			w["moving"] = false
		else:
			node.position = _along(w["from"], w["to"], float(w["mt"]))
		for s in w.get("shadows", []):
			_lay_ground_shadow(s)
	var hop := 0.12 if w["moving"] else 0.04
	var spd := 9.0 if w["moving"] else 2.6
	# new beasts step along at the pace they go (a wander, a charge, a dash away)
	var pace := 1.4 * float(w["speed"]) / WILD_WANDER_SPEED
	var lead: Node3D = node.get_node("Lead")
	_beast_gait(lead, w["moving"], pace, hop, spd, float(w["phase"]))
	for i in (w["followers"] as Array).size():
		var f: Node3D = w["followers"][i]
		_beast_gait(f, w["moving"], pace, hop, spd, float(w["phase"]) + 1.3 + i)
	# a startled leap (see _wild_leap) lifts the beasts off their shades
	if w.has("leap"):
		for b in [lead] + (w["followers"] as Array):
			var bn: Node3D = b
			bn.position.y = float(w["leap"]) + (0.0 if bn.get_node_or_null("Model") is BeastRig else bn.position.y)


## Snuck up on: the beasts jump straight up in fright, still facing away (`leap` is read by _animate_wild).
func _wild_leap(w: Dictionary) -> void:
	_set_mark(w, "!", MARK_SPOTTED)
	w["leap"] = 0.0
	var tw := create_tween()
	tw.tween_method(func(v: float): w["leap"] = v, 0.0, 0.55, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float): w["leap"] = v, 0.55, 0.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	w.erase("leap")
	for b in [w["node"].get_node("Lead")] + (w["followers"] as Array):
		if (b as Node3D).get_node_or_null("Model") is BeastRig:
			(b as Node3D).position.y = 0.0
	_set_mark(w, "")


func _effective_wild_target() -> int:
	if GameState.incense_steps > 0:
		return 0 if GameState.incense_kind < 0 else _wild_target + 3
	return _wild_target


func _update_wilds(delta: float) -> void:
	for w in wilds:
		_animate_wild(w, delta)
		# A beast that spotted you before the battle must forget you too, including a pending alert or chase.
		# Let any started step finish, then resume ordinary roaming without a detection mark.
		if GameState.wild_grace_left > 0.0 and String(w["state"]) in WILD_AWARE_STATES:
			w["state"] = "wander"
			w["home"] = w["pos"]
			w["lost"] = 0.0
			w["t"] = randf_range(1.2, 3.4)
			_set_mark(w, "")
	if busy or frozen or UI.busy() or GameState.main == null or GameState.main.in_battle:
		return
	var streamed := map.has("streamed_desert")
	if streamed:
		for w in wilds.duplicate():
			if player_pos.distance_squared_to(w["pos"]) > 30 * 30:
				_remove_wild(w)
	var target := _effective_wild_target()
	if target > 0:
		_wild_respawn -= delta
		if _wild_respawn <= 0.0:
			_wild_respawn = 1.5 if streamed else randf_range(12.0, 20.0)
			if wilds.size() < target and (streamed or not _wild_cands.is_empty()):
				_spawn_wild(9.0)
	_wild_think -= delta
	var think := _wild_think <= 0.0
	if think:
		_wild_think = 0.12
	for w in wilds.duplicate():
		if busy:
			return
		w["t"] = float(w["t"]) - delta
		match String(w["state"]):
			"wander":
				if think and _wild_sees(w):
					_wild_spotted(w)
				elif not w["moving"] and float(w["t"]) <= 0.0:
					w["t"] = randf_range(1.2, 3.4)
					var d: Vector2i = FOUR_WAYS[randi() % FOUR_WAYS.size()]
					if randf() < 0.35:
						w["facing"] = d
						_face_wild(w)
					elif Vector2(w["pos"] + d - w["home"]).length() <= WILD_LEASH:
						_wild_step(w, d, WILD_WANDER_SPEED)
			"alert":
				if float(w["t"]) <= 0.0:
					if _wild_bold(w):
						w["state"] = "chase"
						_set_mark(w, "")
					else:
						w["state"] = "flee"
						_set_mark(w, "!", MARK_SCARED)
					w["lost"] = 0.0
			"chase":
				if not w["moving"]:
					var gap := absi(w["pos"].x - player_pos.x) + absi(w["pos"].y - player_pos.y)
					if gap == 1 and not moving and Elev.joined(map, w["pos"], player_pos):
						var to_beast: Vector2i = w["pos"] - player_pos
						_wild_encounter(w, "wild" if Vector2(facing).dot(Vector2(to_beast)) > 0.0 else "ambush")
						return
					_wild_step_rel(w, 1, WILD_CHASE_SPEED)
				if think:
					_wild_track(w, 2.5, 11.0)
			"flee":
				if not w["moving"]:
					_wild_step_rel(w, -1, WILD_FLEE_SPEED)
				if think:
					_wild_track(w, 1.6, 9.0)
			"search":
				if float(w["t"]) <= 0.0:
					w["state"] = "wander"
					w["home"] = w["pos"]
					_set_mark(w, "")
			"stunned":
				if float(w["t"]) <= 0.0:
					w["state"] = "wander"
					w["home"] = w["pos"]


func _wild_spotted(w: Dictionary) -> void:
	w["state"] = "alert"
	w["t"] = 0.6
	var d: Vector2i = player_pos - w["pos"]
	w["facing"] = Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
	_face_wild(w)
	_set_mark(w, "!", MARK_SPOTTED)
	Sfx.play("notify")


## Keeps track of whether a chasing / fleeing beast can still see you; after `give_up` seconds out of sight (or once
## you're `far` away) it loses you.
func _wild_track(w: Dictionary, give_up: float, far: float) -> void:
	var dist := Vector2(player_pos - w["pos"]).length()
	if dist <= 2.0 and _wild_same_level(w["pos"], player_pos) or _wild_sees(w) or _line_clear(w["pos"], player_pos) and dist <= WILD_SIGHT:
		w["lost"] = 0.0
	else:
		w["lost"] = float(w["lost"]) + 0.12
	if float(w["lost"]) >= give_up or dist > far:
		w["state"] = "search"
		w["t"] = 1.3
		_set_mark(w, "?", MARK_LOST)


## You walked into a beast (or pressed A at it): a sneak attack if it hadn't noticed you, else a normal battle.
func _bump_wild(w: Dictionary) -> void:
	if busy:
		return
	var unaware: bool = String(w["state"]) in ["wander", "search", "stunned"] and not _wild_sees(w)
	_wild_encounter(w, "sneak" if unaware else "wild")


func _wild_encounter(w: Dictionary, kind: String) -> void:
	if busy or GameState.wild_grace_left > 0.0:
		return
	busy = true
	_set_mark(w, "")
	if kind == "sneak":
		# caught off guard: it leaps in fright without turning round
		await _wild_leap(w)
		if not is_inside_tree():
			return
		var res_sneak: String = await Story.wild_battle(self, w["beasts"], kind)
		_after_wild_battle(w, res_sneak)
		return
	var d: Vector2i = player_pos - w["pos"]
	w["facing"] = Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
	_face_wild(w)
	if kind == "ambush":
		# you spin round in surprise
		facing = -w["facing"]
		VPer.face(player, facing, true)
	# let the beast (and you) finish turning to face each other before the battle starts
	var turn_left := 0.45
	while turn_left > 0.0 and _wild_turning(w) and is_inside_tree():
		await get_tree().process_frame
		turn_left -= get_process_delta_time()
	if not is_inside_tree():
		return
	var res: String = await Story.wild_battle(self, w["beasts"], kind)
	_after_wild_battle(w, res)


func _after_wild_battle(w: Dictionary, res: String) -> void:
	busy = false
	if not is_inside_tree():
		return
	var left: Array = (w["beasts"] as Array).filter(func(b): return b.hp > 0)
	if res == "run" and not left.is_empty():
		w["state"] = "stunned"
		w["t"] = 4.0
	else:
		_remove_wild(w)


func _remove_wild(w: Dictionary) -> void:
	wilds.erase(w)
	var node: Node3D = w["node"]
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector3(0.05, 0.05, 0.05), 0.3)
	tw.tween_callback(node.queue_free)


# ================================================================ Beast Center machines
## A black-and-white diner floor, two checks per tile.
func _checker_tex() -> Texture2D:
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	for y in 8:
		for x in 8:
			var on := (x / 4 + y / 4) % 2 == 0
			img.set_pixel(x, y, Color("#f2f2ee") if on else Color("#2a2a30"))
	return ImageTexture.create_from_image(img)


func _flat_mat(col: Color, glow := 0.0, metal := 0.0, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m


## The key of this kennel barn's pens (GameState.kennel): the road it stands on.
func kennel_town() -> String:
	return String(map.get("building", {}).get("town", map.get("parent", "")))


## Puts each kennel beast in its pen (call again after adopting or dropping one off).
func refresh_kennel() -> void:
	for n in _kennel_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_kennel_nodes = []
	if kennel_pens.is_empty():
		return
	var pens: Array = GameState.kennel(kennel_town())
	for i in mini(pens.size(), kennel_pens.size()):
		var b = pens[i].get("beast", null)
		if b == null:
			continue
		var node := _beast_node(b.genes, 0.62)
		node.position = tile_pos(kennel_pens[i]) + Vector3(0, 0.12, -0.05)
		node.rotation.y = -PI / 2.0
		add_child(node)
		_kennel_nodes.append(node)


## The Beast Center's healing font, a relic rather than a machine: a carved stone basin on a fluted pedestal, a
## crystal hovering over it that brightens while it heals, and a rune stone per party beast set round its rim.
func _build_healer(center: Vector3) -> void:
	var root := Node3D.new()
	root.position = center + Vector3(0, 0, 0.04)
	add_child(root)
	var stone := RELIC_STONE
	var k := VBld.Kit.new()
	k.box("color", Vector3(0, 0.08, 0), Vector3(0.86, 0.16, 0.86), stone.darkened(0.2))
	k.box("color", Vector3(0, 0.2, 0), Vector3(0.7, 0.08, 0.7), stone.darkened(0.1))
	k.box("color", Vector3(0, 0.5, 0), Vector3(0.36, 0.56, 0.36), stone)
	for i in 4:
		var a := i * PI / 2.0 + PI / 4.0
		k.box("color", Vector3(cos(a) * 0.19, 0.5, sin(a) * 0.19), Vector3(0.08, 0.56, 0.08), stone.lightened(0.08))
	k.box("color", Vector3(0, 0.82, 0), Vector3(0.82, 0.12, 0.82), stone.lightened(0.04))
	# the basin's rim, round a pool of glowing water
	for side in [-1, 1]:
		k.box("color", Vector3(side * 0.37, 0.93, 0), Vector3(0.08, 0.1, 0.82), stone.darkened(0.05))
		k.box("color", Vector3(0, 0.93, side * 0.37), Vector3(0.66, 0.1, 0.08), stone.darkened(0.05))
	k.box("glow", Vector3(0, 0.89, 0), Vector3(0.66, 0.02, 0.66), HEAL_GLOW.darkened(0.35))
	var body := MeshInstance3D.new()
	body.mesh = k.mesh()
	root.add_child(body)
	root.set_meta("speech_bounds", AABB(Vector3(-0.43, 0, -0.43), Vector3(0.86, 1.75, 0.86)))
	# the crystal, turning slowly over the water: lit only while it heals
	var crystal := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 0.16
	cm.height = 0.52
	cm.radial_segments = 6
	cm.rings = 2
	crystal.mesh = cm
	var glass := _flat_mat(Color("#bff4e4"), 0.0, 0.1, 0.15)
	glass.emission_enabled = true
	glass.emission = Color.BLACK
	glass.emission_energy_multiplier = 1.0
	crystal.material_override = glass
	crystal.position = Vector3(0, 1.35, 0)
	root.add_child(crystal)
	spinners.append(crystal)
	# the rune stones, set round the rim facing the room
	var slots := []
	for i in 6:
		var s := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.08, 0.07, 0.03)
		s.mesh = sb
		s.material_override = _flat_mat(RUNE_DIM)
		s.position = Vector3(-0.3 + i * 0.12, 0.82, 0.425)
		root.add_child(s)
		slots.append(s)
	var l := OmniLight3D.new()
	l.light_color = HEAL_GLOW
	l.light_energy = 0.0
	l.omni_range = 2.5
	l.position = Vector3(0, 1.2, 0.8)
	root.add_child(l)
	machines["healer"] = {"node": root, "glass": glass, "slots": slots, "light": l}


## The incubator: a warming cradle of carved stone with the egg resting in it, under a golden rune ring that turns
## slowly round it.
func _build_incubator(center: Vector3) -> void:
	var root := Node3D.new()
	# (raised on a pedestal, so the cradle shows over the nurse's counter in front of it)
	root.position = center + Vector3(0, 0.4, 0)
	add_child(root)
	var stone := RELIC_STONE
	var k := VBld.Kit.new()
	k.box("color", Vector3(0, -0.2, 0), Vector3(0.6, 0.4, 0.6), stone.darkened(0.12))
	k.box("color", Vector3(0, 0.08, 0), Vector3(0.72, 0.16, 0.72), stone.darkened(0.2))
	k.box("color", Vector3(0, 0.42, 0), Vector3(0.44, 0.52, 0.44), stone)
	k.box("color", Vector3(0, 0.72, 0), Vector3(0.68, 0.08, 0.68), stone.lightened(0.05))
	for side in [-1, 1]:
		k.box("color", Vector3(side * 0.3, 0.8, 0), Vector3(0.08, 0.1, 0.68), stone.darkened(0.05))
		k.box("color", Vector3(0, 0.8, side * 0.3), Vector3(0.52, 0.1, 0.08), stone.darkened(0.05))
	# warm embers in the cradle under the egg
	k.box("glow", Vector3(0, 0.77, 0), Vector3(0.5, 0.02, 0.5), Color("#ff9a4a"))
	k.box("glow", Vector3(0, 0.45, 0.225), Vector3(0.12, 0.16, 0.01), Color("#ffc860"))
	var egg_k := VBld.Kit.new()
	for i in 6:
		var wdt: float = [0.14, 0.22, 0.26, 0.26, 0.22, 0.14][i]
		egg_k.box("color", Vector3(0, 0.8 + i * 0.06, 0), Vector3(wdt, 0.06, wdt), Color("#fff4dc") if i % 3 != 1 else Color("#ffb070"))
	var base := MeshInstance3D.new()
	base.mesh = k.mesh()
	root.add_child(base)
	var egg := MeshInstance3D.new()
	egg.mesh = egg_k.mesh()
	root.add_child(egg)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.3
	tm.outer_radius = 0.34
	tm.rings = 24
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = _flat_mat(Color("#ffd870"), 1.6, 0.3, 0.4)
	ring.position = Vector3(0, 1.0, 0)
	ring.rotation = Vector3(0.35, 0, 0.2)
	root.add_child(ring)
	spinners.append(ring)
	machines["incubator"] = {"node": root, "ring": ring, "egg": egg}


## The storage reliquary (the Beast Center's storage, a relic rather than a terminal): a tall stone cabinet with an
## arched niche, where the spirit orbs of the beasts you've deposited float and glow.
func _build_reliquary(center: Vector3) -> void:
	var stone := RELIC_STONE
	var k := VBld.Kit.new()
	var c := center + Vector3(0, 0, -0.12)
	k.box("color", c + Vector3(0, 0.1, 0), Vector3(0.92, 0.2, 0.62), stone.darkened(0.2))
	k.box("color", c + Vector3(0, 0.95, 0), Vector3(0.8, 1.5, 0.52), stone)
	k.box("color", c + Vector3(0, 1.75, 0), Vector3(0.92, 0.14, 0.62), stone.lightened(0.05))
	k.box("color", c + Vector3(0, 1.88, 0), Vector3(0.5, 0.14, 0.4), stone.darkened(0.05))
	# the niche: dark, with a glowing arch over it
	k.box("color", c + Vector3(0, 0.95, 0.262), Vector3(0.5, 0.9, 0.01), Color("#241c2c"))
	k.box("glow", c + Vector3(0, 1.43, 0.265), Vector3(0.56, 0.05, 0.01), Color("#9ab8ff"))
	for side in [-1, 1]:
		k.box("glow", c + Vector3(side * 0.28, 0.95, 0.265), Vector3(0.04, 0.9, 0.01), Color("#9ab8ff"))
	# spirit orbs on little shelves in the niche
	for i in 3:
		k.box("color", c + Vector3(0, 0.62 + i * 0.28, 0.24), Vector3(0.46, 0.03, 0.06), stone.darkened(0.25))
		var orb := Color.from_hsv(0.55 + i * 0.12, 0.45, 1.0)
		k.box("glow", c + Vector3(-0.12 + i * 0.12, 0.7 + i * 0.28, 0.25), Vector3(0.09, 0.09, 0.05), orb)
	var mi := MeshInstance3D.new()
	mi.mesh = k.mesh()
	add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = Color("#9ab8ff")
	l.light_energy = 0.6
	l.omni_range = 2.0
	l.position = c + Vector3(0, 1.0, 0.6)
	add_child(l)


func _sparkles(at: Vector3, col: Color, amount := 60, life := 1.2, radius := 0.6) -> void:
	var p := CPUParticles3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.07, 0.07)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	qm.material = mat
	p.mesh = qm
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.75
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3(0, 1, 0)
	p.spread = 70.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0, -1.5, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var ramp := Gradient.new()
	ramp.set_color(0, col.lightened(0.4))
	ramp.set_color(1, Color(col, 0.0))
	p.color_ramp = ramp
	p.position = at
	add_child(p)
	p.emitting = true
	get_tree().create_timer(life + 0.5).timeout.connect(p.queue_free)


## Plays when an egg hatches at the counter: the incubator glows and sparkles.
func play_hatch_fx() -> void:
	if not machines.has("incubator"):
		return
	var m: Dictionary = machines["incubator"]
	var node: Node3D = m["node"]
	_sparkles(node.position + Vector3(0, 1.0, 0), Color("#ffd870"), 90, 1.4, 0.45)
	_sparkles(node.position + Vector3(0, 1.0, 0), Color("#ffffff"), 40, 0.9, 0.3)
	var l := OmniLight3D.new()
	l.light_color = Color("#ffe08a")
	l.light_energy = 3.0
	l.omni_range = 3.0
	l.position = node.position + Vector3(0, 1.2, 0.3)
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 1.2)
	tw.tween_callback(l.queue_free)
	var egg: Node3D = m["egg"]
	var tw2 := create_tween()
	for i in 4:
		tw2.tween_property(egg, "rotation:z", 0.25 if i % 2 == 0 else -0.25, 0.07)
	tw2.tween_property(egg, "rotation:z", 0.0, 0.07)


## The healing animation: a lamp lights up for each party beast, then the chamber's glass glows, swelling and ebbing
## in pulses, sparkles flying, until the beasts are well again and the glow fades away.
func play_heal_fx(count: int) -> void:
	if not machines.has("healer"):
		return
	var m: Dictionary = machines["healer"]
	var node: Node3D = m["node"]
	var slots: Array = m["slots"]
	var lit := _flat_mat(HEAL_GLOW, 2.5)
	for i in mini(count, slots.size()):
		(slots[i] as MeshInstance3D).material_override = lit
		Sfx.play_tone("blip", 1.0 + i * 0.12, 4.0)
		await get_tree().create_timer(0.22).timeout
	# the glass's own glow (its hex seams) stays under the colour poured over it
	var gm: StandardMaterial3D = m["glass"]
	var light: OmniLight3D = m["light"]
	Sfx.play("heal")
	if gm != null:
		create_tween().tween_property(gm, "emission", HEAL_GLOW, 0.35)
	for t in 3:
		var tw := create_tween().set_trans(Tween.TRANS_SINE)
		if gm != null:
			tw.tween_property(gm, "emission_energy_multiplier", 1.6, 0.3)
		tw.parallel().tween_property(light, "light_energy", 1.8, 0.3)
		if gm != null:
			tw.tween_property(gm, "emission_energy_multiplier", 0.6, 0.3)
		tw.parallel().tween_property(light, "light_energy", 0.6, 0.3)
		_sparkles(node.position + Vector3(0, 0.9, 0.45), HEAL_GLOW, 25, 0.9, 0.3)
		await tw.finished
	var down := create_tween().set_trans(Tween.TRANS_SINE)
	if gm != null:
		down.tween_property(gm, "emission", Color.BLACK, 0.6)
		down.parallel().tween_property(gm, "emission_energy_multiplier", 1.0, 0.6)
	down.parallel().tween_property(light, "light_energy", 0.0, 0.6)
	for s in slots:
		(s as MeshInstance3D).material_override = _flat_mat(RUNE_DIM)
	_sparkles(node.position + Vector3(0, 0.9, 0.45), Color("#ffffff"), 50, 1.0, 0.5)
	await down.finished
