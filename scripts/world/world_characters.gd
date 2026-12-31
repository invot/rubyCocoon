extends "res://scripts/world/world_scenery.gd"
## Part of world.gd: the people and beasts standing on the map.



# ================================================================ characters
## A beast standing in the world, its model named "Model": the new beasts animated (beast_rig.gd: _beast_gait()
## walks them), the legendaries' PSX models and the robots bobbed by hand.
func _beast_node(genes: Dictionary, scale := 1.0) -> Node3D:
	var root := Node3D.new()
	# the beasts are slim next to the old chunky ones: a little larger, so they read from the overworld camera
	var mi: Node3D = BeastModel.rig(genes, scale * 1.3)
	if mi == null and genes.has("model"):
		mi = VA.instance(String(genes["model"]), 1.7 * scale)
	elif mi == null:
		var m := MeshInstance3D.new()
		m.mesh = VB.mesh(genes)
		var k := scale * (1.3 if genes.has("form") else 1.0)
		m.scale = Vector3(k, k, k)
		mi = m
	mi.name = "Model"
	root.add_child(mi)
	return root


## A temple guardian's nest (beast_nest.gd), round the tile `p`, on the floor of that tile, and its hoard of gold
## (dragon_hoard.gd) in the nest's corners and on the room's "hoard" tiles. None of their tiles can be walked on.
func _build_nest(p: Vector2i) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Nest"
	mi.mesh = BeastNest.mesh()
	# (on a round chamber's dais, round_chamber.gd)
	mi.position = tile_pos(p) + Vector3(0, RoundChamber.dais_top(map["room"]), 0)
	add_child(mi)
	for t in BeastNest.tiles(map["room"]):
		nest_tiles[p + t] = true
	var spots := []
	for t: Vector2i in map["room"].get("hoard", []):
		spots.append(tile_pos(t))
		nest_tiles[t] = true
	var corners := []
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		corners.append(tile_pos(p) + Vector3(c.x * 1.2, 0.0, c.y * 1.2))
	var hoard := MeshInstance3D.new()
	hoard.name = "Hoard"
	hoard.mesh = DragonHoard.mesh(spots, corners, hash(map_id))
	hoard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hoard)


## A temple guardian at rest in its nest (tools/summon_rest.gd): lying in the bowl, turned a little from the camera.
## Its speech bubbles hang over it (dialog_box.gd "speech_bounds").
func _resting_guardian(temple: String) -> Node3D:
	var root := Node3D.new()
	var mi := BeastRig.new()
	mi.name = "Model"
	mi.setup("generated_temple_" + temple)
	mi.state = "lie"
	mi.settle()
	var bb := mi.bounds()
	var span := maxf(bb.size.x, bb.size.z)
	mi.scale = Vector3.ONE * float(RESTING_LENGTH.get(temple, 2.9)) / maxf(span, 0.01)
	mi.position.y = BeastNest.FLOOR_H + RoundChamber.dais_top(map["room"])
	mi.rotation.y = -PI / 2.0 + 0.55
	root.add_child(mi)
	root.set_meta("speech_bounds", AABB(Vector3(-0.4, 0.0, -0.4), Vector3(0.8, mi.position.y + bb.end.y * mi.scale.y, 0.8)))
	return root


## Puts soft shade on the ground under `to`, `at` from its feet. Outdoors only (and on roofs open to the sky): rooms
## have their own lamps and shadows.
func _ground_shadow(to: Node3D, radius: float, at := Vector3.ZERO) -> ContactShadow:
	if interior and not map["room"].get("open", false):
		return null
	var s := ContactShadow.new(radius)
	to.add_child(s)
	s.position = at + Vector3(0, ContactShadow.LIFT, 0)
	_lay_ground_shadow(s)
	return s


## Lays a shadow on the tile it's over: flat, or along a ramp's slope.
func _lay_ground_shadow(s: ContactShadow) -> void:
	var at := s.global_position
	s.lay(_on_slope(Vector2i(floori(at.x), floori(at.z)), 0.0).basis)


## Moves a beast of _beast_node(): a new beast walks (at `pace`, beast_rig.gd) or stands about, and only while it's
## near enough to see (frozen as it was beyond); an old model hops (`hop` high, `spd` hops a second) or bobs.
func _beast_gait(body: Node3D, moving: bool, pace: float, hop: float, spd: float, phase: float) -> void:
	var m: Node3D = body.get_node_or_null("Model")
	if m is BeastRig:
		m.set_process(body.global_position.distance_squared_to(player.position) < 300.0)
		m.state = "walk" if moving else "idle"
		m.pace = pace
		return
	body.position.y = absf(sin(_time * spd + phase)) * hop


func _build_npcs() -> void:
	for n in map["npcs"]:
		await _build_checkpoint()
		if n.get("hidden", false):
			continue
		if n.get("kind", "") == "trainer" and n.get("vanish", false) and GameState.flag(n.get("flag", "")):
			continue
		if n.get("kind", "") == "guardian" and n.get("nest", false):
			_build_nest(n["pos"])
		# (a guardian you've befriended stays in its nest: it doesn't go anywhere, it just answers your song in battle)
		if n.has("gone_flag") and GameState.flag(n["gone_flag"]):
			continue
		var p: Vector2i = n["pos"]
		# (someone "blocking" stands right on the shut gate tile they guard, like Kelpwick's villagers; swimmers and
		# beach guests reclining on a chaise stay on their pool or chaise tile)
		if n.get("kind", "") not in ["trainer", "guardian"] and not n.get("blocking", false) and not n.get("swim", false) and not n.get("recline", false) and (not MapGen.walkable(MapGen.get_t(map, p.x, p.y)) or npcs.has(p)):
			p = _free_tile_near(p)
			n["pos"] = p
		var node: Node3D
		if n.get("nest", false):
			node = _resting_guardian(String(n["temple"]))
		elif n.get("beast_genes", null) != null:
			node = _beast_node(n["beast_genes"], 1.7 if n.get("big", false) else 1.0)
			node.rotation.y = -PI / 2.0
			if n.get("id", "") == "thunderhawk" and not _roof_ground.is_empty():
				node.rotation.y = PI * 0.70
				n["visual_offset"] = Vector3.UP * 0.09
				var bird := node.get_node("Model") as BeastRig
				if bird != null:
					bird.perch()
			# a town's mascot rests on the ground if it has wings (a swimmer still floats)
			if n.get("id", "") == "mascot" and node.get_node("Model") is BeastRig:
				(node.get_node("Model") as BeastRig).perch()
		elif n.has("robot_body"):
			node = _beast_node({"model": n["robot_body"]}, 0.95)
			node.rotation.y = -PI / 2.0
		elif n.has("scene"):
			# a story object that builds its own node (the temples' singing stones, Story.temple_objects)
			node = n["scene"]
		elif n.has("mesh"):
			node = Node3D.new()
			var mi := MeshInstance3D.new()
			mi.mesh = n["mesh"]
			node.add_child(mi)
		elif n.has("asset"):
			node = Node3D.new()
			node.add_child(VA.instance(String(n["asset"]), float(n.get("asset_h", 1.6))))
		else:
			var look: Dictionary = n.get("look", {})
			if n.get("id", "") == "mom":
				# your mother: your skin, your hair and your eyes
				look = look.duplicate()
				var yours: Dictionary = Townfolk.outfit(GameState.hero_look())["colours"]
				for k in ["skin", "hair", "eyes"]:
					if yours.has(k):
						look[k] = "#" + (yours[k] as Color).to_html(false)
			node = VPer.build(look)
			VPer.face(node, n.get("facing", Vector2i(0, 1)))
			if n.get("sit", false):
				if n.get("floor_seat", false):
					floor_seat(node, n.get("facing", Vector2i(0, 1)), n.get("cushion", true))
				else:
					seat(node, n.get("facing", Vector2i(0, 1)))
				if n.has("seat_height"):
					VPer.set_pose(node, "sit", float(n["seat_height"]))
			if n.get("rod", false):
				# someone fishing: the rod in both hands as you hold yours (fishing_line), its line from the tip down
				# into the water ahead (kept on the tip in _process: _aim_npc_lines)
				VPer.set_ready(node, "rod", true)
				VPer.animate(node, 0.0, 0.0)
				var nl := _rod_mesh(Vector3.ZERO, Vector3.UP, 0.008, Color("#e8e8e8"))
				nl.name = "Line"
				nl.visible = false
				node.add_child(nl)
				rod_lines.append(node)
		node.position = tile_pos(p) + n.get("visual_offset", Vector3.ZERO)
		if n.has("scale"):
			# (a child, such as Scaraba's twins: scaraba_town.gd)
			node.scale = Vector3.ONE * float(n["scale"])
		if n.get("recline", false):
			node.rotation.x = -PI / 2.0
			node.scale = Vector3.ONE * 0.75
		add_child(node)
		# (a guardian resting in its nest lies perfectly still)
		if not n.get("nest", false) and not n.get("swim", false) and not (n.has("scene") or n.has("mesh") or n.has("asset")):
			var beast: bool = n.get("beast_genes", null) != null or n.has("robot_body")
			n["ground_shadow"] = _ground_shadow(node, BEAST_SHADOW * (1.7 if n.get("big", false) else 1.0) if beast else PERSON_SHADOW)
		n["node"] = node
		n["home"] = p
		npcs[p] = n
		for occupied in n.get("blocks", []):
			npc_footprints[occupied] = p
		if n.has("mesh") and not n.get("still", false):
			bobbers.append([node, 0.1, 2.0])
		# (and anyone else who comes over when they spot you, like the Dune Ranger: story.gd sandstorm_stop)
		if n.get("kind", "") == "trainer" and not GameState.flag(n.get("flag", "")) or n.get("spots", false):
			var mark := Label3D.new()
			mark.font = UIKit.font_body()
			mark.text = "!"
			mark.font_size = 72
			mark.modulate = Color("#ffd040") if not n.get("legion", false) else Color("#c080ff")
			mark.outline_size = 12
			mark.pixel_size = 0.01
			mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			mark.position = Vector3(0, VPer.height() + 0.25, 0)
			mark.visible = false
			node.add_child(mark)
			n["mark"] = mark
		if n.get("story", false):
			# someone with something to tell you: a glowing crystal over their head, spinning slowly and bobbing
			var st := MeshInstance3D.new()
			st.mesh = _story_crystal()
			st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var top := VPer.height() + 0.5 if n.get("beast_genes", null) == null else 2.8
			top = float(n.get("mark_height", top))
			st.position = Vector3(0, top, 0)
			node.add_child(st)
			n["story_mark"] = st
			spinners.append(st)
			bobbers.append([st, top, 2.6])


func _free_tile_near(p: Vector2i, same_level := true) -> Vector2i:
	for r in range(1, 7 if same_level else 12):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var q := p + Vector2i(dx, dy)
				# (on the same level, not a ramp)
				if MapGen.walkable(MapGen.get_t(map, q.x, q.y)) and not npcs.has(q) and not map["exits"].has(q) and not doors.has(q - Vector2i(0, 1)) \
						and Elev.ramp_dir(map, q) == Vector2i.ZERO and (not same_level or absf(Elev.surface(map, q) - Elev.surface(map, p)) < 0.01):
					return q
	return p


func _build_items() -> void:
	for it in map["items"]:
		var swap = GameState.flags.get("bag_swap:" + String(it["flag"]), null)
		var taken := GameState.flag(it["flag"])
		if it["item"] == "bridge_log":
			if taken and swap == null:
				continue
			var log := MeshInstance3D.new()
			log.mesh = VP.log_mesh(15, 2.8)
			log.position = tile_pos(it["pos"])
			log.rotation.y = 0.5 + (it["pos"].x * 7 + it["pos"].y * 3) % 5 * 0.4
			add_child(log)
			it["node"] = log
			items[it["pos"]] = it
			continue
		# everything else lies in a chest (KayKit, temple_props.gd), facing the camera; once opened it stays open
		var chest := TempleProps.chest(taken)
		chest.position = tile_pos(it["pos"])
		add_child(chest)
		it["node"] = chest
		if taken:
			if swap == null:
				opened_chests[it["pos"]] = chest
				continue
			# a stack you left in it when your bag was full
			it["item"] = swap["item"]
			it["count"] = int(swap["count"])
		items[it["pos"]] = it
	for sh in map.get("shards", []):
		if GameState.flag(sh["flag"]):
			continue
		var node := Node3D.new()
		var mi2 := MeshInstance3D.new()
		mi2.mesh = VP.shard()
		node.add_child(mi2)
		node.position = tile_pos(sh["pos"])
		var l := OmniLight3D.new()
		l.light_color = Color("#7af0ff")
		l.light_energy = 0.6
		l.omni_range = 2.2
		l.position = Vector3(0, 0.5, 0)
		node.add_child(l)
		add_child(node)
		sh["node"] = node
		shards[sh["pos"]] = sh
		spinners.append(mi2)


func _build_player() -> void:
	player = VPer.build(GameState.hero_look())
	_player_meshes = player.find_children("*", "MeshInstance3D", true, false)
	_player_material = (_player_meshes[0] as MeshInstance3D).material_override
	_player_grace_material = _player_material.duplicate()
	_player_grace_material.shader = PLAYER_GRACE_SHADER
	add_child(player)
	_player_shadow = _ground_shadow(player, PERSON_SHADOW)
	_update_wild_grace(0.0)


## New clothes from the bedroom mirror (Places.prop): the hero dressed again where they stand.
func redress_player() -> void:
	if player == null:
		return
	VPer.dress(player, GameState.hero_look())
	_player_meshes = player.find_children("*", "MeshInstance3D", true, false)
	_player_material = (_player_meshes[0] as MeshInstance3D).material_override
	_player_grace_material = _player_material.duplicate()
	_player_grace_material.shader = PLAYER_GRACE_SHADER
	_update_wild_grace(0.0)


func _build_camera() -> void:
	cam = Camera3D.new()
	cam.fov = 36 if not interior else 44
	# Only distant outdoor scenery softens; rooms, the hero and nearby interactions stay sharp.
	var focus := CameraAttributesPractical.new()
	focus.dof_blur_far_enabled = not interior and RenderingServer.get_current_rendering_method() != "gl_compatibility"
	focus.dof_blur_amount = 0.045
	focus.dof_blur_far_distance = CAM_OFFSET.length() + 4.0
	focus.dof_blur_far_transition = 10.0
	cam.attributes = focus
	add_child(cam)
	cam.current = true


## The gap kept between the follow camera's view and the outer rim of the edge band (tiles).
const EDGE_CLEAR := 14.0
## How far the band's lava surface and rock chasms lie below a tile's level (tiles): terrain_mesh.gd _liquid_mesh y0
## for lava, world_landscape.gd _build_terrain for a chasm's top.
const LAVA_DROP := 0.16
const CHASM_DROP := 1.6
## The rim heights of the outdoor map now standing (tiles): the ground the edge band copies beyond its north and south
## rows and its west and east columns, in map order. Kept from the map dictionary they were taken from (_rim_src).
var _rim_src: Dictionary = {}
var _rim_n := PackedFloat32Array()
var _rim_s := PackedFloat32Array()
var _rim_w := PackedFloat32Array()
var _rim_e := PackedFloat32Array()


## How high the ground beside tile p stands (tiles), as the edge band draws it: the tile's level and grass pillow
## (_lift in world.gd), with the band's water surfaces (terrain_mesh.gd _liquid_mesh, Shoreline.WATER_Y below the
## level), lava beds and rock chasms as low as they are drawn. Bridges count as water even where planks cover them:
## lower ground only holds the camera back a little more.
func _rim_ground(p: Vector2i) -> float:
	var g := _lift(p)
	match MapGen.get_t(map, p.x, p.y):
		MapGen.WATER, MapGen.BRIDGE, MapGen.SHALLOWS:
			g += Shoreline.WATER_Y
		MapGen.LAVA:
			g -= LAVA_DROP
		MapGen.OBSTACLE:
			var kind: String = map.get("obstacles", {}).get(p, {}).get("kind", "")
			if kind == "chasm":
				g -= CHASM_DROP
			elif kind == "broken_bridge":
				g += Shoreline.WATER_Y
	return g


## Takes the rim heights of the outdoor map now standing, once its ground is laid (_lifts, world_landscape.gd
## _build_terrain). The band repeats the border tiles outward (terrain_mesh.gd _i clamps every margin tile to the
## nearest border tile), so a rim is the lowest of the border tile and those beside it: the corners of its margin copy
## sample them too. The west and east rims keep the lowest of their row and every row north of it, since a top-edge
## ray just inside the corner crosses their border further north than the corner ray does.
func _cache_rims() -> void:
	if is_same(_rim_src, map) or _lifts.is_empty():
		return
	_rim_src = map
	var w: int = map["w"]
	var h: int = map["h"]
	_rim_n.resize(w)
	_rim_s.resize(w)
	_rim_w.resize(h)
	_rim_e.resize(h)
	for x in w:
		_rim_n[x] = INF
		_rim_s[x] = INF
		for dx: int in [-1, 0, 1]:
			var cx := clampi(x + dx, 0, w - 1)
			_rim_n[x] = minf(_rim_n[x], _rim_ground(Vector2i(cx, 0)))
			_rim_s[x] = minf(_rim_s[x], _rim_ground(Vector2i(cx, h - 1)))
	for y in h:
		_rim_w[y] = INF
		_rim_e[y] = INF
		for dy: int in [-1, 0, 1]:
			var cy := clampi(y + dy, 0, h - 1)
			_rim_w[y] = minf(_rim_w[y], _rim_ground(Vector2i(0, cy)))
			_rim_e[y] = minf(_rim_e[y], _rim_ground(Vector2i(w - 1, cy)))
		if y > 0:
			_rim_w[y] = minf(_rim_w[y], _rim_w[y - 1])
			_rim_e[y] = minf(_rim_e[y], _rim_e[y - 1])


## One end of a rim height list, or level ground when the rims are not taken yet.
func _rim_at(rims: PackedFloat32Array, i: int) -> float:
	return 0.0 if rims.is_empty() else rims[clampi(i, 0, rims.size() - 1)]


## Where the follow camera's look point (raw) must stand so the top edge of the screen never sees past the edge band's
## outer rim (EDGE_CLEAR tiles inside it) on the north, west or east side. The camera stands CAM_OFFSET above the look
## point, looks down at the point CAM_LOOK_Y above it through the 36 degree follow lens (_aim_camera): a ray off the
## top of the screen falls 0.187 tiles per tile north whatever its sideways fan, so higher ground lifts the whole view
## and looks further over a low rim. The look point is pulled further from that border by how far the screen's shape
## fans sideways at the distance the top corners need to land: the north row is checked across the whole span the top
## edge reaches, the west and east rims where the top corner's ray crosses them (and north of that row). A high hero
## looking over a low rim backs the camera away from that border instead, even past the map's far edge, as far as the
## bottom edge of the screen can still land inside the band behind: the old stop of 2.5 tiles short of the map only
## gives way that far. Where the view is wider or deeper than the whole map and its band, as on Valkoog's pyramid top,
## the camera stops at that limit and the ring's cliffs and trees behind the band close the corners. Never into the 7
## tile margin of a map too small to hold it.
func _clamp_follow(raw: Vector3, w: float, h: float) -> Vector2:
	if OS.has_environment("CAM_DEBUG_FREE"):
		return Vector2(clampf(raw.x, 0.5, w - 0.5), clampf(raw.z, 0.5, h - 0.5))
	var pitch := atan2(CAM_OFFSET.y - CAM_LOOK_Y, CAM_OFFSET.z)
	var sp := sin(pitch)
	var cp := cos(pitch)
	var t := tan(deg_to_rad(18.0))
	var size := get_viewport().get_visible_rect().size
	var wide := maxf(0.05, size.x / maxf(size.y, 1.0))
	# per tile north: a top-edge ray falls `slope`; the top edge fans `fan` sideways (already times the screen's shape)
	var slope := (sp - t * cp) / (cp + t * sp)
	var fan := t * wide / (cp + t * sp)
	# a bottom-edge ray falls `back` per tile north and fans `back_fan`
	var back := (sp + t * cp) / (cp - t * sp)
	var back_fan := t * wide / (cp - t * sp)
	var eye := raw.y + CAM_OFFSET.y
	var edge_x := minf(7.0, w * 0.5)
	var tx := clampf(raw.x, edge_x, w - edge_x)
	var tz := maxf(raw.z, 7.0)
	var base := maxf(h - 2.5, h * 0.5)
	for _pass in 8:
		var from_x := tx
		var from_z := tz
		# north: the columns of the north rim the top edge can reach by z = -EDGE_CLEAR
		var reach := fan * (tz + CAM_OFFSET.z + EDGE_CLEAR)
		var lo := floori(tx - reach)
		var hi := floori(tx + reach)
		var rim_n := INF
		for c in range(lo, hi + 1):
			rim_n = minf(rim_n, _rim_at(_rim_n, c))
		var north := maxf(7.0, (eye - rim_n) / slope - CAM_OFFSET.z - EDGE_CLEAR)
		# south: the bottom edge must land by z = h + EDGE_CLEAR, across the columns it fans over there; the look point
		# only leaves the base stop 2.5 tiles short of the map when the north's need pulls it further
		var pad := ceili(back_fan * maxf(0.0, eye + 2.0))
		var rim_s := INF
		for c in range(floori(tx) - pad, floori(tx) + pad + 1):
			rim_s = minf(rim_s, _rim_at(_rim_s, c))
		var limit := h + EDGE_CLEAR - CAM_OFFSET.z + (eye - rim_s) / back
		var south := maxf(base, minf(north, limit))
		tz = clampf(tz, minf(north, south), south)
		# west and east: the column each top corner's ray crosses x = -EDGE_CLEAR / w + EDGE_CLEAR at
		var row_w := clampi(floori(tz + CAM_OFFSET.z - (tx + EDGE_CLEAR) / fan), 0, _rim_w.size() - 1)
		var west := maxf(7.0, (eye - _rim_at(_rim_w, row_w)) * fan / slope - EDGE_CLEAR)
		var row_e := clampi(floori(tz + CAM_OFFSET.z - (w + EDGE_CLEAR - tx) / fan), 0, _rim_e.size() - 1)
		var east := maxf(7.0, (eye - _rim_at(_rim_e, row_e)) * fan / slope - EDGE_CLEAR)
		tx = w * 0.5 if west > w - east else clampf(tx, minf(west, w * 0.5), maxf(w - east, w * 0.5))
		tx = clampf(tx, edge_x, w - edge_x)
		if absf(tx - from_x) < 0.01 and absf(tz - from_z) < 0.01:
			break
	return Vector2(tx, tz)


func _place_camera(instant := false) -> void:
	# a battle can take the world out of the tree halfway through a frame
	if cam_free or not cam.is_inside_tree():
		return
	var w: float = map["w"]
	var h: float = map["h"]
	var t := cam_target
	if interior and map.has("spiral_building"):
		var off := Vector3(-3.8, 4.4, -10.4)
		t = t.lerp(Vector3(map["w"] * 0.5, 0.0, map["h"] * 0.5), 0.65)
		_aim_camera(t + off, off, 0.14, instant)
		return
	if interior:
		# a stage room stands still, all of it in view; elsewhere the camera follows the player round the room, but
		# stops short of showing much beyond its walls (outdoors, world_characters.gd _clamp_follow)
		var still_w := 13.0 if map.get("stage", false) else 11.0
		var still_h := 8.0 if map.get("stage", false) else 7.0
		t.x = w / 2.0 if w <= still_w else clampf(t.x, 5.5, w - 5.5)
		t.z = h / 2.0 if h <= still_h else clampf(t.z, 3.0, h - 2.0)
		var off := CAM_OFFSET_ROOM
		if map.get("stage", false) and w <= still_w:
			off *= _stage_pull(w, h, t)
		_aim_camera(t + off, off, 0.15, instant)
		return
	# The camera stops short of the edge band's outer rim, whatever the screen's shape and the ground's height: its
	# view stays within EDGE_CLEAR tiles past the map on every side, so the band (world_landscape.gd RING,
	# terrain_mesh.gd MARGIN) always fills the screen. Near an edge the player walks off-centre (even off the screen)
	# instead of the view passing the band.
	_cache_rims()
	var stop := _clamp_follow(t, w, h)
	t.x = stop.x
	t.z = stop.y
	_aim_camera(t + CAM_OFFSET, CAM_OFFSET, 0.12, instant)
	# Track the hero's view-space depth even when the follow camera stops at a map boundary.
	var subject := player.position if is_instance_valid(player) else cam_target
	if _shot_w > 0.5 and is_instance_valid(_shot_node):
		subject = _shot_node.global_position
	cam.attributes.dof_blur_far_distance = maxf(1.0, (subject - cam.position).dot(-cam.basis.z)) + 4.0


## The follow camera easing (by `rate` a frame) towards `want`, looking back along `off`; blended with the menu shot
## while one is on (or easing out).
func _aim_camera(want: Vector3, off: Vector3, rate: float, instant: bool) -> void:
	var dt := get_process_delta_time()
	if _shot_on:
		_shot_w = minf(1.0, _shot_w + dt / SHOT_IN)
	elif _shot_release > 0.0:
		_shot_release -= dt
	else:
		_shot_w = maxf(0.0, _shot_w - dt / SHOT_OUT)
	if not is_instance_valid(_shot_node) or not is_instance_valid(player):
		_shot_w = 0.0
	var from := cam.position if _shot_w <= 0.0 else _cam_follow
	_cam_follow = want if instant else from.lerp(want, rate)
	var follow := Transform3D(Basis.looking_at(-off + Vector3(0, CAM_LOOK_Y, 0), Vector3.UP), _cam_follow)
	var lens := 36.0 if not interior else 44.0
	if _shot_w <= 0.0:
		cam.transform = follow
		if _shot_lens:
			cam.fov = lens
			_shot_lens = false
		return
	var k := smoothstep(0.0, 1.0, _shot_w)
	# a longer lens for a person, closer in on them; a phone keeps more of the room
	cam.fov = lerpf(lens, SHOT_FOV_PHONE if _shot_is_phone else SHOT_FOV, k)
	_shot_lens = true
	cam.transform = follow.interpolate_with(_shot_transform(), k)


## Swings the camera into the menu shot, if someone's being talked to or a phone used (and the world's on screen);
## true if it did, and the menu should open on the right. Ends with menu_shot_end.
func menu_shot_begin() -> bool:
	if cam_free or not is_inside_tree() or not is_instance_valid(shot_subject) or not is_instance_valid(player) or demo:
		return false
	_shot_on = true
	_shot_release = 0.0
	_shot_node = shot_subject
	_shot_is_phone = shot_phone
	return true


## The menu's closed: the camera eases back, unless another menu opens straight away (a shop's next screen).
func menu_shot_end() -> void:
	if phone_call_active:
		return
	_shot_on = false
	_shot_release = SHOT_HOLD


## A call owns the close-up across dialogue, menus and save cards.
func begin_phone_call() -> void:
	if phone_call_active or not is_instance_valid(player):
		return
	aim_phone_shot()
	_phone_base = shot_subject
	var body: Node3D = player.get_node("Body")
	var local_phone := body.to_local(_phone_base.global_position)
	var side := "l" if local_phone.x >= 0.0 else "r"
	phone_receiver = VPer.begin_phone(player, side, _phone_base.global_position, _phone_base.get_node_or_null("Handset"))
	phone_call_active = true
	if is_instance_valid(phone_receiver):
		shot_subject = phone_receiver
	menu_shot_begin()
	await get_tree().create_timer(0.6).timeout


func end_phone_call() -> void:
	if not phone_call_active:
		return
	VPer.end_phone(player)
	await get_tree().create_timer(0.45).timeout
	if not is_instance_valid(self):
		return
	VPer.finish_phone(player)
	phone_call_active = false
	var receiver := phone_receiver
	phone_receiver = null
	get_tree().create_timer(SHOT_HOLD + SHOT_OUT + 0.1).timeout.connect(receiver.queue_free)
	shot_subject = null
	shot_phone = false
	menu_shot_end()


## Points the menu shot at the phone you're using: the telephone nearest the tile you face (a table's or a counter's),
## else a mark where you're facing, at a payphone's handset height. Clear it with shot_subject = null.
func aim_phone_shot() -> void:
	var at := tile_pos(_facing_tile())
	var best: Node3D = null
	for p in get_tree().get_nodes_in_group("phones"):
		var n := p as Node3D
		if n == null or not n.is_inside_tree() or not is_ancestor_of(n):
			continue
		var gap := Vector2(n.global_position.x - at.x, n.global_position.z - at.z).length()
		if gap < 1.6 and (best == null or gap < Vector2(best.global_position.x - at.x, best.global_position.z - at.z).length()):
			best = n
	if best == null:
		best = get_node_or_null("PhoneShot") as Node3D
		if best == null:
			best = Node3D.new()
			best.name = "PhoneShot"
			add_child(best)
		best.position = at + Vector3(0, 1.1, 0)
	shot_subject = best
	shot_phone = true


## Over your shoulder towards whoever you're talking to, framed on the left third of the screen (the menu takes the
## right). A phone is seen from further off and more to the side, so the hero stands in the shot beside it.
func _shot_transform() -> Transform3D:
	var me := player.global_position
	var them := _shot_node.global_position
	var direction_target := _phone_base.global_position if _shot_node.has_meta("speech_origin") and is_instance_valid(_phone_base) else them
	var d := Vector3(direction_target.x - me.x, 0.0, direction_target.z - me.z)
	if d.length() < 0.05:
		d = Vector3(facing.x, 0.0, facing.y)
	d = d.normalized()
	var right := d.cross(Vector3.UP)
	var back := 2.3 if _shot_is_phone else 1.8
	var side := 1.5 if _shot_is_phone else 0.62
	var pos := me - d * back + right * side + Vector3(0, 1.75 if _shot_is_phone else 2.0, 0)
	var look := them if _shot_node.has_meta("speech_origin") else ((me + Vector3(0, 0.85, 0)).lerp(them, 0.55) if _shot_is_phone else them + Vector3(0, 1.0, 0))
	if interior:
		# never behind the room's walls: inside the faces of the walls round you (the open front aside). Beside a side
		# wall the shot looks over your other shoulder instead.
		var room := _room_box()
		var other := pos - right * side * 2.0
		if not room.has_point(Vector2(pos.x, pos.z)) and room.has_point(Vector2(other.x, other.z)):
			pos = other
		pos.x = clampf(pos.x, room.position.x, room.end.x)
		pos.z = maxf(pos.z, room.position.y)
	var basis := Basis.looking_at(look - pos, Vector3.UP)
	# turn right, so what's looked at sits on the left of the screen
	var size := get_viewport().get_visible_rect().size
	var half := tan(deg_to_rad(cam.fov / 2.0)) * size.x / maxf(size.y, 1.0)
	if not _shot_node.has_meta("speech_origin"):
		basis = Basis(Vector3.UP, -atan(0.45 * half)) * basis
	return Transform3D(basis, pos)


## Where the menu shot's camera may stand in a room: between the faces of the walls left and right of you and in front
## of the back wall behind you, a little clear of each (x across, y along the map's z); open towards the front.
func _room_box() -> Rect2:
	const CLEAR := 0.3
	var t := player_pos
	var lo := t.x
	while lo > 0 and not _room_wall(Vector2i(lo - 1, t.y)):
		lo -= 1
	var hi := t.x
	while hi < int(map["w"]) - 1 and not _room_wall(Vector2i(hi + 1, t.y)):
		hi += 1
	var top := t.y
	while top > 0 and not _room_wall(Vector2i(t.x, top - 1)):
		top -= 1
	return Rect2(lo + CLEAR, top + CLEAR, hi + 1 - lo - CLEAR * 2.0, float(map["h"]) + 20.0)


func _room_wall(p: Vector2i) -> bool:
	return room_walls.wallish(p.x, p.y) if room_walls != null else not MapGen.walkable(MapGen.get_t(map, p.x, p.y))


## How much further back than usual the camera stands so a stage room's whole width, both side walls and their doors,
## fits across the screen (at its front edge, the widest part in view), whatever the screen's shape.
func _stage_pull(w: float, h: float, t: Vector3) -> float:
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(size.y, 1.0)
	var half := tan(deg_to_rad(cam.fov / 2.0)) * aspect
	var dir := -CAM_OFFSET_ROOM.normalized()
	# the front edge's distance along the view, from the target: negative, it's nearer the camera
	var front := (Vector3(t.x, 0.0, h - 0.5) - t).dot(dir)
	var need := (w + 1.2) / 2.0 / half - front
	return maxf(1.0, need / CAM_OFFSET_ROOM.length())
