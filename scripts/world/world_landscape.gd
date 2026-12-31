extends "res://scripts/world/world_base.gd"
## Part of world.gd: the light and sky, the desert rim, the ground and the backdrop.



# ================================================================ environment
func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = OutdoorLight.sky(biome)
	OutdoorLight.ambient(env, biome)
	OutdoorLight.grade(env)
	env.ssao_enabled = RenderingServer.get_current_rendering_method() != "mobile"
	env.ssao_radius = 0.8
	env.ssao_intensity = 1.6
	env.fog_enabled = true
	env.fog_light_color = Color(biome["sky_hz"])
	env.fog_density = float(biome.get("fog", 0.0015))
	env.fog_sky_affect = 0.0
	if map.get("natural_edges", false):
		# (a map that runs on into open country, _build_far_land: past everything the play camera reaches, the land
		# fades into the sky behind it, so the ground and the far mesas meet the horizon without a line; thin enough
		# that the mesas still stand out in it)
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_density = 0.85
		env.fog_aerial_perspective = 0.7
		env.fog_depth_begin = 50.0
		env.fog_depth_end = 260.0
		env.fog_depth_curve = 1.4
		# and the sky over open country its own clear blue, carried well down towards the horizon, rather than the
		# warm grey mixed into it elsewhere (it is in view behind the hero in the Torrent film, story.gd)
		var sm := env.sky.sky_material as ProceduralSkyMaterial
		if sm != null:
			sm.sky_top_color = Color(biome["sky_top"])
			sm.sky_horizon_color = Color(biome["sky_hz"]).lerp(Color("#8cbcdf"), 0.7)
			sm.sky_curve = 0.6
	if map.get("sandstorm", false):
		# the Dune Road's sandstorm (story.gd): thick, sand-coloured air, the road fading out a few tiles off
		env.fog_light_color = STORM_SAND
		env.fog_density = 0.045
		env.fog_sky_affect = 1.0
		env.ambient_light_color = STORM_SAND
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	elif map.get("haze", false):
		# Valkoog's storm-haze: the pyramid dull through the dust, not lost in it
		env.fog_light_color = Color(biome["sky_hz"]).lerp(STORM_SAND, 0.55)
		env.fog_density = 0.02
		env.fog_sky_affect = 0.6
		env.ambient_light_color = Color(biome["sun"]).lerp(STORM_SAND, 0.35)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var we := WorldEnvironment.new()
	we.name = "OutdoorEnvironment"
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(biome["sun"])
	sun.light_energy = OutdoorLight.sun_energy(biome)
	OutdoorLight.aim(sun)
	# two shadow splits over what the camera can actually see (four splits out to 45 drew every tree five times)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 30.0
	if map.get("sandstorm", false):
		# the sun a dull glow through the dust
		sun.light_energy *= 0.45
		sun.light_color = Color(biome["sun"]).lerp(STORM_SAND, 0.5)
	elif map.get("haze", false):
		sun.light_energy *= 0.8
		sun.light_color = Color(biome["sun"]).lerp(STORM_SAND, 0.25)
	add_child(sun)


## The sandstorm's blowing sand, carried along by the camera so it's always round you: fine grit streaming past, and
## big soft puffs of dust rolling through. `light` is Valkoog's storm-haze over its own approach (valkoog_road): fewer
## grains, slower, so the pyramid stays readable through it.


func _build_sandstorm(light := false, parent: Node3D = null) -> void:
	for kind in ["grit", "puff"]:
		var grit: bool = kind == "grit"
		var p := CPUParticles3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.2, 0.035) if grit else Vector2(3.2, 2.2)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.vertex_color_use_as_albedo = true
		# (the fog is the sand's own colour: through it they'd vanish)
		mat.disable_fog = true
		if not grit:
			mat.albedo_texture = _puff_texture()
		qm.material = mat
		p.mesh = qm
		p.amount = (150 if light else 420) if grit else (22 if light else 40)
		p.lifetime = 1.6 if grit else 4.0
		p.preprocess = p.lifetime
		p.local_coords = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		# a slab round the player, seen from the camera (13 units back), reaching off both sides of the screen
		p.emission_box_extents = Vector3(14.0, 5.0, 6.0)
		p.position = Vector3(-6.0, 0.0, -13.0)
		# blowing from the west, a little downwards
		p.direction = Vector3(1.0, -0.15, 0.0)
		p.spread = 6.0 if grit else 12.0
		p.gravity = Vector3.ZERO
		p.initial_velocity_min = (4.0 if light else 11.0) if grit else 4.0
		p.initial_velocity_max = (7.0 if light else 16.0) if grit else 6.0
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.5
		# pale grit, and puffs a shade darker than the air, fading in and out
		var col := STORM_SAND.lightened(0.55) if grit else STORM_SAND.darkened(0.25)
		var a := 0.85 if grit else 0.3
		var ramp := Gradient.new()
		ramp.set_color(0, Color(col, 0.0))
		ramp.set_color(1, Color(col, 0.0))
		ramp.add_point(0.2, Color(col, a))
		ramp.add_point(0.8, Color(col, a))
		p.color_ramp = ramp
		(cam if parent == null else parent).add_child(p)
		p.emitting = parent == null


## A soft round blob for the dust puffs: opaque in the middle, fading to nothing at the edge.
func _puff_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 64
	t.height = 64
	return t


## The veil over the desert's rim: a warm yellow wash with the sand's own texture tiled over it, drawn over the ground
## and under every window and control.
func _build_edge_veil() -> void:
	_edge_veil = CanvasLayer.new()
	_edge_veil.name = "EdgeVeil"
	_edge_veil.layer = 1
	add_child(_edge_veil)
	_edge_veil_tint = ColorRect.new()
	_edge_veil_tint.color = Color(EDGE_VEIL_TINT, 0.0)
	_edge_veil_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge_veil_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edge_veil.add_child(_edge_veil_tint)
	_edge_veil_sand = TextureRect.new()
	_edge_veil_sand.texture = VT.terrain("top_sand", String(biome["sand"]))
	_edge_veil_sand.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_edge_veil_sand.stretch_mode = TextureRect.STRETCH_TILE
	_edge_veil_sand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_edge_veil_sand.modulate = Color(1, 1, 1, 0)
	_edge_veil_sand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge_veil_sand.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edge_veil.add_child(_edge_veil_sand)
	_edge_veil.visible = false


## How near the hero is to a way out of the desert's open sand: 0 on the sand, 1 at the rim. The two gates (the Mesa
## Trail's, south, and Scaraba's, north) are the path, so the veil keeps clear of them.
func _desert_edge_nearness() -> float:
	var p := player_pos
	var w: int = map["w"]
	var h: int = map["h"]
	var nearest := INF
	# (nor along Scaraba's wall once it stands there: the town, not open sand)
	var walled: bool = map.has("town_front") and p.x >= ScarabaDesert.TOWN_SPAN.x - 1 and p.x <= ScarabaDesert.TOWN_SPAN.y + 1
	if absi(p.x - ScarabaDesert.NORTH.x) > 3 and not walled:
		nearest = minf(nearest, float(p.y))
	if absi(p.x - ScarabaDesert.SOUTH.x) > 3:
		nearest = minf(nearest, float(h - 1 - p.y))
	nearest = minf(nearest, float(p.x))
	nearest = minf(nearest, float(w - 1 - p.x))
	return clampf(1.0 - nearest / EDGE_VEIL_FAR, 0.0, 1.0)


func _update_edge_veil(delta: float) -> void:
	if _edge_veil == null:
		return
	var want := 0.0
	if not interior and not demo and (GameState.main == null or not GameState.main.in_battle):
		want = _desert_edge_nearness()
	# (folds in as you walk up to the rim, and back out as you turn away)
	_edge_veil_amount = move_toward(_edge_veil_amount, want, delta * 0.9)
	_edge_veil.visible = _edge_veil_amount > 0.002
	if not _edge_veil.visible:
		return
	_edge_veil_tint.color.a = _edge_veil_amount * 0.8
	_edge_veil_sand.modulate.a = _edge_veil_amount * 0.6


# ================================================================ terrain
## The ground is one low-poly height field (terrain_mesh.gd): flat where people walk, sloping down into river beds
## and lava, rising into faceted rock. Town walls and push-puzzle rocks stand on it as stone blocks.
func _build_terrain() -> void:
	var w: int = map["w"]
	var h: int = map["h"]
	var t: Terrain = DesertTerrain.new() if map.has("streamed_desert") else Terrain.new()
	var terrain_map := map
	if map.has("terrain_elevation"):
		terrain_map = map.duplicate()
		terrain_map["elev"] = map["terrain_elevation"]
	t.setup(w, h, map_id.hash(), terrain_map)
	var planks := {}
	var walls := []
	var puzzle_rocks := []
	var log_tiles := {}
	for tiles in map.get("log_bridges", []):
		for q in tiles:
			log_tiles[q] = true
	# an ornate stone bridge is built whole (_build_bridges), not of planks
	for r in map.get("ornate_bridges", []):
		for y in range(int(r[1]), int(r[1]) + int(r[3])):
			for x in range(int(r[0]), int(r[0]) + int(r[2])):
				log_tiles[Vector2i(x, y)] = true
	var rng := RandomNumberGenerator.new()
	rng.seed = map_id.hash()
	var lifts := PackedByteArray()
	lifts.resize(w * h)
	if map.has("detail_rects"):
		# the streamed desert: plain sand between its set pieces, laid all at once (terrain_mesh.gd "regions")
		t.layer.fill(maxi(0, VT.GROUND_LAYERS.find("sand")))
	for y in h:
		for x: int in _span_cols(y):
			var c := MapGen.get_t(map, x, y)
			var center := Vector3(x + 0.5, _lift(Vector2i(x, y)), y + 0.5)
			var top := 0.0
			var kind := "grass"
			var liquid := 0
			var craggy := false
			c = _ground_tile(Vector2i(x, y))
			match c:
				MapGen.PATH, MapGen.DOOR:
					# a town of stone (Bellerive) cobbles its streets
					kind = "paving" if biome.get("stone_streets", false) else "path"
					if map.has("streamed_desert") and (y == 0 or y == h - 1):
						kind = "sand"
				MapGen.GATE when map.get("gate", {}).get("crowd", false):
					kind = "paving" if biome.get("stone_streets", false) else "path"
				MapGen.PLAZA, MapGen.STATUE:
					kind = "plaza"
				MapGen.SAND:
					kind = "sand"
				MapGen.SHALLOWS:
					kind = "sand"
					liquid = 1
				MapGen.ICE:
					kind = "ice"
				MapGen.WATER, MapGen.BRIDGE:
					top = -0.42
					kind = "bed"
					liquid = 1
					if c == MapGen.BRIDGE and not log_tiles.has(Vector2i(x, y)):
						planks[Vector2i(x, y)] = center.y
				MapGen.LAVA:
					top = -0.3
					kind = "lava_bed"
					liquid = 2
				MapGen.ROCK:
					# Rock silhouettes come from grounded pack meshes, never single-tile terrain peaks.
					top = 0.0
					kind = "rock"
					if map.has("puzzle_area") and (map["puzzle_area"] as Rect2i).has_point(Vector2i(x, y)):
						# a maze wall: a squared-off stone block on flat ground, so the maze reads clearly
						top = 1.0
						puzzle_rocks.append(center)
					rock_tops[Vector2i(x, y)] = top
				MapGen.WALL:
					# (Scaraba's wall seen from the desert stands on the sand)
					kind = "sand" if map.has("streamed_desert") else "paving"
					walls.append(center)
				MapGen.OBSTACLE:
					var grp: Dictionary = map["obstacles"].get(Vector2i(x, y), {})
					if grp.get("kind", "") == "broken_bridge":
						top = -0.42
						kind = "bed"
						liquid = 1
					elif grp.get("kind", "") == "chasm":
						top = -1.6
						kind = "rock"
						craggy = true
					elif grp.get("kind", "") == "sand":
						kind = "sand"
					elif grp.get("kind", "") == "rope_cliff" or map.get("weapon_obstacles", []).any(func(o): return o.get("effect", "") == "ladder" and Vector2i(x, y) in o.get("blocks", [])):
						kind = "rock"
				MapGen.ROPE:
					# the rope ladder up a cliff: bare rock under it
					kind = "rock"
			# the darker grass: the tall grass, under and round the trees and hedges, and the lawn's lush patches
			if kind == "grass" and (c in [MapGen.TALL, MapGen.TREE, MapGen.BUSH] or _shaded(x, y) or _lush(x, y)):
				kind = "grass_dark"
			if kind == "grass_dark" and _beach_verge(x, y):
				kind = "grass"
			if _sandy() and kind in VT.GRASS_LAYERS:
				kind = "sand"
			# The beach rectangle also spans its rocky headlands. Only low sand and sea receive the wash;
			# treating a raised rock as water makes a spurious waterfall off its top.
			if Shoreline.contains(map, x + 0.5, y + 0.5) and c in [MapGen.SAND, MapGen.SHALLOWS, MapGen.WATER] \
					and is_zero_approx(Elev.surface(map, Vector2i(x, y))):
				kind = "sand"
				# The wash can reach an island tile from any side. Its dry part clips against the sand.
				if map["shoreline"].size() == 5 or Shoreline.bottom(map, x + 0.5, y + 1.0) < Shoreline.WATER_Y:
					liquid = 1
			var ground_top := 0.0 if c == MapGen.WALL or puzzle_rocks.has(center) else top
			# the grass is a pillow Terrain.LIFT above its level (terrain_mesh.gd), and so is the doorstep of a house
			# standing on it (its door tile, a slab at the house's height); ramps lie on the level itself.
			# A map whose doors open onto their own stairs ("flush_doorsteps") has no slab there: it showed as a lip of soil.
			var lift: bool = (kind in VT.GRASS_LAYERS or (c == MapGen.DOOR and kind == "path" and not _sandy() and not map.get("flush_doorsteps", false))) \
				and Elev.ramp_dir(map, Vector2i(x, y)) == Vector2i.ZERO and Elev.diagonal(map, Vector2i(x, y)) == 0
			lifts[x + y * w] = 1 if lift else 0
			# (a building's ground rises with its lawn, but holds a firm plinth edge against lower ground, not turf)
			t.set_tile(x, y, kind, ground_top, craggy and ground_top > 0.0 or c == MapGen.OBSTACLE and kind == "rock", liquid, lift,
				MapGen.get_t(map, x, y) == MapGen.BUILDING)
	_lifts = lifts
	# the crags take on a little of the local soil: grey on the coast, ochre in the desert, near black by the volcano
	var rock_hex := Color("#8a8478").lerp(Color(biome["side"]).lightened(0.15), 0.55).to_html(false) if biome["id"] != "volcano" else "#4a3e3a"
	if map.has("streamed_desert"):
		rock_hex = "#ad764f"
	var tints := []
	for layer in VT.GROUND_LAYERS:
		tints.append(Color({"grass": biome["ground"], "path": biome["path"], "plaza": biome["plaza"], "sand": biome["sand"],
			"rock": rock_hex, "bed": Color(biome["sand"]).darkened(0.16).to_html(false), "lava_bed": "#3a2a28",
			"paving": biome.get("paving", "#9a948a"), "ice": "#cfeaf6",
			"grass_dark": Color(biome["ground"]).darkened(0.3).lerp(Color("#1e5a3a"), 0.2).to_html(false)}[layer]))
	# cliff faces: the biome's look; a town's stone retaining walls in the crags' rock, a little warmer, more of the
	# local soil in it
	var stone_walls: bool = map.get("cliffs", "") == "walls"
	var look: Dictionary = WorldDB.CLIFF_LOOKS.get(biome["id"], WorldDB.CLIFF_LOOKS["coast"]).duplicate()
	# the soil under the turf's edges: the biome's own, in shadow
	look["soil"] = Color(biome["side"]).darkened(0.3).to_html(false)
	# (a map may make its cliffs more or less weathered and uneven than its land's: terrain_mesh.gd _rugged)
	if map.has("rugged_cliffs"):
		look["rugged"] = float(map["rugged_cliffs"])
	if stone_walls:
		look["tint"] = Color(rock_hex).lerp(Color(biome["side"]), 0.3).to_html(false)
	await t.build(self, tints, Color(biome["water"]), look, stone_walls, _build_slice_us if _cooperative_build else 0)
	terrain_mats = t.materials
	_ground_mesh = t
	cliff_look = look
	# (Bellerive's quay climbs by stone stairs; Cocoon Cove's shelves by gentle earth slopes, the ramps' own ground)
	if biome["id"] == "quarter":
		var flights := {}
		for y in h:
			for x in w:
				var p := Vector2i(x, y)
				if Elev.ramp_dir(map, p) != Vector2i.UP:
					continue
				var left := Elev.ramp_dir(map, p + Vector2i.LEFT) != Vector2i.UP
				var right := Elev.ramp_dir(map, p + Vector2i.RIGHT) != Vector2i.UP
				var drop := Elev.edge(map, p, Vector2i.UP) - Elev.edge(map, p, Vector2i.DOWN)
				var mesh := Creole.quay_stair(drop, left, right)
				if not flights.has(mesh):
					flights[mesh] = []
				flights[mesh].append(_xf(Vector3(x + 0.5, Elev.edge(map, p, Vector2i.DOWN), y + 0.5)))
		for mesh in flights:
			_multimesh(mesh, flights[mesh])
	var wk := VBld.Kit.new()
	wk.box("stone", Vector3(0, 0.8, 0), Vector3(1.0, 1.6, 1.0), Color("#b8b0a0"))
	wk.box("stone", Vector3(0, 1.66, 0), Vector3(1.06, 0.12, 1.06), Color("#cfc7b6"))
	var wx := []
	for c in walls:
		wx.append(_xf(c))
	if map.has("town_wall"):
		# a walled town's wall, built whole along its W tiles (Scaraba's adobe wall and gates: adobe_town.gd)
		var tw := MeshInstance3D.new()
		tw.mesh = AdobeTown.wall(map, _lift)
		add_child(tw)
		wx.clear()
	if map.has("town_front"):
		# the rest of a walled town seen from outside it, past the map's edge (Scaraba from the desert)
		add_child(AdobeTown.town_front(map["town_front"]))
	_multimesh(wk.mesh(), wx)
	var rk := VBld.Kit.new()
	rk.box("ground_rock", Vector3(0, 0.45, 0), Vector3(0.96, 0.9, 0.96), Color(rock_hex))
	rk.box("ground_rock", Vector3(0.04, 0.95, -0.03), Vector3(0.8, 0.12, 0.8), Color(rock_hex).lightened(0.08))
	var rx := []
	for c in puzzle_rocks:
		rx.append(_xf(c, _voxel_rot(rng)))
	_multimesh(rk.mesh(), rx)
	# docks and plank bridges: boards on pilings, and the harbours' posts, ropes and lamps (dock_builder.gd)
	add_child(DockBuilder.build(map, planks, _lift))
	if biome.get("style", "") == "pirate_cove":
		add_child(CoveBuildings.docks(map))
	_build_bridges()
	if map.has("rope_bridge"):
		var data: Dictionary = map["rope_bridge"]
		var start: Vector2i = data["start"]
		var bridge := RopeBridge.new(data["span"], RopeBridge.State.MENDED if data["mended"] else RopeBridge.State.SNAPPED)
		bridge.position = Vector3(start.x, data["level"], start.y + 0.5)
		add_child(bridge)


## The map's ornate stone bridges ("ornate_bridges": [x, y, width, depth] each, running east-west), and, on a map with
## "bridge_rails", rails along both sides of each plank bridge (a run of bridge tiles across water).
## A map with "bridge_rise" stands an ornate bridge's deck that far above its ends, clear of the water with open air
## under its arch, and gives it a flight of stone steps up at either end: whoever walks onto them steps up a tile at a
## time (ground_h, tile_pos). A map's "bridge_camber" arches the deck that far at its crown. With neither, the bridge
## lies flat in the ground as it did.
func _build_bridges() -> void:
	# an end flight stands this many tiles out from the deck, with this many shallow treads to a tile
	const BRIDGE_RUN := 1
	const BRIDGE_TREADS := 2
	var ornate := {}
	var rise := float(map.get("bridge_rise", 0.0))
	var camber := float(map.get("bridge_camber", 0.0))
	for r in map.get("ornate_bridges", []):
		var x0 := int(r[0])
		var y0 := int(r[1])
		var bw := int(r[2])
		var bd := int(r[3])
		for y in range(y0, y0 + bd):
			for x in range(x0, x0 + bw):
				ornate[Vector2i(x, y)] = true
		var ground := _lift(Vector2i(x0, y0))
		var mi := MeshInstance3D.new()
		mi.mesh = TempleProps.ornate_bridge(bw, bd, camber, rise)
		mi.position = Vector3(x0 + bw / 2.0, ground + 0.03 + rise, y0 + bd / 2.0)
		add_child(mi)
		if rise <= 0.0:
			continue
		# its deck, walked over its arch
		for y in range(y0, y0 + bd):
			for x in range(x0, x0 + bw):
				ground_h[Vector2i(x, y)] = rise + TempleProps.bridge_deck_height(camber, (x - x0 + 0.5) / bw)
		# its steps, the lowest of each flight furthest from the deck
		for e: int in [-1, 1]:
			var flight := MeshInstance3D.new()
			flight.mesh = TempleProps.ornate_bridge_steps(bd, rise, BRIDGE_RUN, BRIDGE_TREADS)
			flight.position = Vector3(x0 if e < 0 else x0 + bw, ground + 0.03, y0 + bd / 2.0)
			flight.rotation.y = PI if e < 0 else 0.0
			add_child(flight)
			for i in BRIDGE_RUN:
				for y in range(y0, y0 + bd):
					ground_h[Vector2i(x0 - 1 - i if e < 0 else x0 + bw + i, y)] = \
						TempleProps.bridge_step_height(rise, BRIDGE_RUN, BRIDGE_TREADS, i)
	if not map.get("bridge_rails", false):
		return
	var seen := {}
	for y in map["h"]:
		for x in map["w"]:
			var p0 := Vector2i(x, y)
			if seen.has(p0) or ornate.has(p0) or MapGen.get_t(map, x, y) != MapGen.BRIDGE:
				continue
			var lo := p0
			var hi := p0
			var q := [p0]
			seen[p0] = true
			while not q.is_empty():
				var c: Vector2i = q.pop_back()
				lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
				hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
				for d in FOUR_WAYS:
					var nb: Vector2i = c + d
					if not seen.has(nb) and not ornate.has(nb) and MapGen.get_t(map, nb.x, nb.y) == MapGen.BRIDGE:
						seen[nb] = true
						q.append(nb)
			# it runs across the water: east-west when the water lies north and south of it
			var along_x := MapGen.get_t(map, lo.x, lo.y - 1) in [MapGen.WATER, MapGen.OBSTACLE]
			var span := hi - lo + Vector2i.ONE
			var mi2 := MeshInstance3D.new()
			mi2.mesh = TempleProps.bridge_rails(span.x if along_x else span.y, span.y if along_x else span.x)
			mi2.position = Vector3(lo.x + span.x / 2.0, _lift(lo) + 0.08, lo.y + span.y / 2.0)
			if not along_x:
				mi2.rotation.y = PI / 2.0
			add_child(mi2)


## A map's "exit_woods": {side: [from, to]} closes that side's road out past the map edge at those depth ranges.
## "plants": ring tiles (outside the map) where a tree stands across the road, or on the desert lands (biomes with
## "boulders") a fallen boulder, each value the depth it stands at. "solid": band tiles the boulders fill from the
## ground up at least EDGE_COVER high (their width reaches a tile either side of the road), which the follow camera
## counts as cover (world_characters.gd _cache_rims); the woods leave gaps low down and are never counted on.
func _exit_cover() -> Dictionary:
	var w: int = map["w"]
	var h: int = map["h"]
	var cover: Dictionary = map.get("exit_woods", {})
	var plants := {}
	var solid := {}
	var rocky: bool = biome.has("boulders")
	for side: String in cover:
		var span: Array = cover[side]
		for t: Vector2i in map.get("openings", {}).get(side, []):
			var along := t.x if side in ["north", "south"] else t.y
			for depth in range(int(span[0]), int(span[1]) + 1):
				var cell := Vector2i(along, 0)
				match side:
					"north": cell.y = -depth
					"south": cell.y = h - 1 + depth
					"west": cell.x = -depth
					"east": cell.x = w - 1 + depth
				plants[cell] = depth
				if rocky:
					for d in 3:
						solid[cell + (Vector2i(d - 1, 0) if side in ["north", "south"] else Vector2i(0, d - 1))] = true
	return {"plants": plants, "solid": solid}


func _build_backdrop() -> void:
	var w: float = map["w"]
	var h: float = map["h"]
	var rng := RandomNumberGenerator.new()
	rng.seed = map_id.hash() + 99
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(w + 120.0, h + 120.0)
	ground.mesh = plane
	var layer := "top_sand" if _sandy() else "top_grass"
	var gm := _tex_mat(VT.terrain(layer, String(biome["sand"] if _sandy() else biome["ground"])), true)
	ground.material_override = gm
	# Below even the deeper offshore beds; otherwise this grass plane cuts across the transparent shallows.
	# The terrain itself carries on MARGIN tiles past the edge.
	ground.position = Vector3(w / 2.0, -4.0, h / 2.0)
	add_child(ground)
	if map.get("natural_edges", false):
		_build_far_land(gm, rng)
	_build_open_sea(gm if _sandy() else _tex_mat(VT.terrain("top_sand", String(biome.get("sand", biome["ground"]))), true))
	var trees: Array = biome["trees"]
	var shrubs: Array = biome["shrubs"]
	var rocks: Array = biome["rocks"]
	var by_asset := {}
	var taken := {}
	# a map's "exit_woods" stands a wood (or on the desert lands a rockfall of boulders) across the far end of a road
	# out, past the map's edge (tidewater's Dune Road approach), so the road's end is hidden; _exit_cover names the
	# tiles to plant and the cells the follow camera counts as cover, and the cover is kept clear of the road filter
	var plants: Dictionary = _exit_cover()["plants"]
	var by_wood := {}
	# where the ring's trees stand: none beside another (see _tree_near)
	var stood := {}
	# the open desert's ring: dry grass tufts only (see the sand branch below)
	var ring_dry := [[], []]
	var dry_h := [1.0, 1.0]
	if map.has("streamed_desert"):
		dry_h = [maxf(0.01, VA.dry_grass(0).get_aabb().size.y), maxf(0.01, VA.dry_grass(1).get_aabb().size.y)]
	if map["kind"] == "town":
		await _outskirt_houses(rng, taken)
	var iw := int(w)
	var ih := int(h)
	for tz in range(-RING, ih + RING):
		await _build_checkpoint()
		# (beside the map, only the ring's two ends of the row)
		for tx: int in range(-RING, iw + RING) if tz < 0 or tz >= ih else range(-RING, 0) + range(iw, iw + RING):
			if tx >= 0 and tz >= 0 and tx < iw and tz < ih:
				continue
			if taken.has(Vector2i(tx, tz)):
				continue
			var depth := maxi(maxi(-tx, tx - iw + 1), maxi(-tz, tz - ih + 1))
			var edge := MapGen.get_t(map, clampi(tx, 0, iw - 1), clampi(tz, 0, ih - 1))
			if plants.has(Vector2i(tx, tz)):
				var cw := Vector3(tx + 0.5 + rng.randf_range(-0.22, 0.22), _lift(Vector2i(tx, tz)), tz + 0.5 + rng.randf_range(-0.22, 0.22))
				if biome.has("boulders"):
					# (the desert lands: fallen sandstone boulders pile up across the road, growing further out)
					_boulder(by_wood, cw, rng, 4.0 + depth * 0.15, 5.0 + depth * 0.2, depth <= 2)
				else:
					_ring_tree(by_wood, trees, cw, rng, 2.6, 4.2, depth <= 2)
				continue
			if edge in [MapGen.WATER, MapGen.LAVA, MapGen.BRIDGE]:
				continue
			# an exit: the road leads on, clear
			if MapGen.walkable(edge) and edge != MapGen.SAND:
				continue
			# behind Scaraba's wall seen from the desert: the town (adobe_town.gd town_front), no boulders
			if edge == MapGen.WALL and map.has("town_front"):
				continue
			# just south of a road leading out at the sides, low things only too, so the road stays in plain sight
			# Continue low planted borders as low planting, including beside a road out of town.
			var south := tz >= ih or _side_road_behind(tx, tz) or edge == MapGen.BUSH
			var c := Vector3(tx + 0.5 + rng.randf_range(-0.3, 0.3), _lift(Vector2i(tx, tz)), tz + 0.5 + rng.randf_range(-0.3, 0.3))
			var shadow := depth <= 1
			if map.has("streamed_desert") and edge == MapGen.SAND:
				# the open desert runs on past the map's edge: blank sand, a tuft of dry grass here and there
				if depth <= 12 and rng.randf() < 0.06:
					var tuft := (tx + tz) % 2
					ring_dry[tuft].append(_xf(c, rng.randf() * TAU, rng.randf_range(0.30, 0.56) / float(dry_h[tuft])))
				continue
			if edge == MapGen.SAND and not map.get("natural_edges", false):
				# a beach running on: a palm or a rock here and there
				if rng.randf() < 0.1:
					_ring_rock(by_asset, rocks, c, rng, 0.5, 0.9)
				elif rng.randf() < 0.12 and not south:
					_ring_tree(by_asset, trees, c, rng, 2.4, 3.4, shadow)
				continue
			if biome.has("boulders"):
				# the desert: boulders and the odd cactus, low rocks only to the south
				if map.get("backdrop_boulders", true):
					_ring_desert(by_asset, c, rng, depth, south, shadow)
				continue
			if south:
				# between the camera and the map: low things only
				if depth > 9:
					continue
				var roll := rng.randf()
				if roll < 0.5:
					_ring_shrub(by_asset, shrubs, c, rng, 0.6, 1.1)
				elif roll < 0.62:
					_ring_rock(by_asset, rocks, c, rng, 0.5, 0.8)
				continue
			if trees.is_empty():
				# open country (the desert): rocks and scrub
				if rng.randf() < 0.25:
					_ring_rock(by_asset, rocks, c, rng, 0.7, 1.4)
				elif rng.randf() < 0.2:
					_ring_shrub(by_asset, shrubs, c, rng, 0.5, 0.9)
				continue
			# a wood, never crowded: no tree beside another near the map (a tile apart at least, their crowns clear of
			# one another), a little closer deep in where the fog takes over; bushes grow in the gaps under them
			var mixed := float(biome.get("mixed", 0.0))
			if rng.randf() < (0.8 if depth <= 6 else 0.7) * (1.0 - mixed * 0.7) and not _tree_near(stood, tx, tz, depth <= 5):
				stood[Vector2i(tx, tz)] = true
				_ring_tree(by_asset, trees, c, rng, 2.0 if mixed > 0.0 else 2.4, 4.2, shadow)
			elif rng.randf() < (0.5 + mixed if depth <= 6 else 0.3):
				_ring_shrub(by_asset, shrubs, c, rng, 0.5, 1.2)
	# A trunk can stand beside the road while its canopy reaches across it. Check the
	# transformed mesh bounds, including off-centre palms, rather than just its tile.
	var roads := _backdrop_roads()
	for name in by_asset:
		var bounds := VA.aabb(String(name).trim_suffix(SHADOWLESS))
		var clear := []
		for xf: Transform3D in by_asset[name]:
			var box: AABB = xf * bounds
			var footprint := Rect2(Vector2(box.position.x, box.position.z), Vector2(box.size.x, box.size.z))
			var overlaps := false
			for road: Rect2 in roads:
				if footprint.intersects(road):
					overlaps = true
					break
			if not overlaps:
				clear.append(xf)
		_multimesh(VA.mesh(String(name).trim_suffix(SHADOWLESS)), clear, null, not String(name).ends_with(SHADOWLESS), VA.WIND_CULL_MARGIN)
	for name in by_wood:
		_multimesh(VA.mesh(String(name).trim_suffix(SHADOWLESS)), by_wood[name], null, not String(name).ends_with(SHADOWLESS), VA.WIND_CULL_MARGIN)
	for variant in 2:
		if not ring_dry[variant].is_empty():
			_multimesh(VA.dry_grass(variant), ring_dry[variant], null, false, VA.WIND_CULL_MARGIN)
	# hills on the horizon (open country has its far mesas instead: _build_far_land)
	if map.get("natural_edges", false):
		return
	var hills :=["mountain_0", "mountain_2", "mountain_4", "mountain_6", "mountain_8"]
	var hx := -20.0
	while hx < w + 20.0:
		var name: String = hills[rng.randi_range(0, hills.size() - 1)]
		var mi := MeshInstance3D.new()
		mi.mesh = VA.mesh(name)
		if mi.mesh != null:
			var bb2: AABB = mi.mesh.get_aabb()
			var sc2 := rng.randf_range(14.0, 22.0) / maxf(bb2.size.x, 0.01)
			mi.scale = Vector3(sc2, sc2 * rng.randf_range(0.6, 1.0), sc2)
			mi.position = Vector3(hx, -bb2.position.y * mi.scale.y - 0.5, rng.randf_range(-48.0, -36.0))
			mi.rotation.y = rng.randf() * TAU
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
		hx += rng.randf_range(12.0, 18.0)


## The sea running on to the horizon instead of the backdrop's flat ground showing beyond the terrain's margin: on
## every side of a coastal town or path (COASTAL_BIOMES), and past any other edge that is mostly water (Cocoon Cove's
## south, from the elder's dock, is where it showed). The same water over a bed at the margin's
## own depth (Shoreline.DEEP_FLOOR), so the two meet without a step in colour. North and south strips run the full
## width out to OPEN_SEA; east and west strips fill between them.
func _build_open_sea(bed_mat: Material) -> void:
	var w: int = map["w"]
	var h: int = map["h"]
	var sides := {"north": [], "south": [], "west": [], "east": []}
	for x in w:
		sides["north"].append(Vector2i(x, 0))
		sides["south"].append(Vector2i(x, h - 1))
	for z in h:
		sides["west"].append(Vector2i(0, z))
		sides["east"].append(Vector2i(w - 1, z))
	var m := float(Terrain.MARGIN)
	var rects: Array[Rect2] = []
	var coastal := String(biome.get("id", "")) in COASTAL_BIOMES
	for side: String in sides:
		var wet := 0
		for p: Vector2i in sides[side]:
			if MapGen.get_t(map, p.x, p.y) == MapGen.WATER:
				wet += 1
		if not coastal and wet * 2 < sides[side].size():
			continue
		match side:
			"north": rects.append(Rect2(-m - OPEN_SEA, -m - OPEN_SEA, w + 2.0 * (m + OPEN_SEA), OPEN_SEA))
			"south": rects.append(Rect2(-m - OPEN_SEA, h + m, w + 2.0 * (m + OPEN_SEA), OPEN_SEA))
			"west": rects.append(Rect2(-m - OPEN_SEA, -m, OPEN_SEA, h + 2.0 * m))
			"east": rects.append(Rect2(w + m, -m, OPEN_SEA, h + 2.0 * m))
	if rects.is_empty():
		return
	# The sea's level and bed, read from the terrain's own water (terrain_mesh.gd _liquid_mesh, _prepare_water_bed): the
	# commonest water level, over the middle bed of the edge's water at that level (the margin copies the edge tiles,
	# so that is the bed the margin's water shows where it meets this sea).
	var t := _ground_mesh as Terrain
	var levels := {}
	var beds := {}
	for z in h:
		for x in w:
			var i := t._i(x, z)
			if t.liquid[i] != 1:
				continue
			var lv := (t.base_lo[i] + t.base_hi[i]) / 2.0
			levels[lv] = int(levels.get(lv, 0)) + 1
			if x == 0 or z == 0 or x == w - 1 or z == h - 1:
				if not beds.has(lv):
					beds[lv] = []
				beds[lv].append(t._top(i))
	if levels.is_empty():
		return
	var level := 0.0
	var best := -1
	for lv in levels:
		if int(levels[lv]) > best:
			best = levels[lv]
			level = lv
	var surface_y := level + Shoreline.WATER_Y - float(map.get("water_drop", 0.0))
	var edge_beds: Array = beds.get(level, [Shoreline.DEEP_FLOOR])
	edge_beds.sort()
	var bed_y := level + float(edge_beds[edge_beds.size() / 2])
	var water := PackedVector3Array()
	var bed := PackedVector3Array()
	for r: Rect2 in rects:
		var corners := [Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y), Vector3(r.position.x, 0, r.end.y)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			water.append(corners[k] + Vector3(0, surface_y, 0))
			bed.append(corners[k] + Vector3(0, bed_y, 0))
	for pair in [[water, _open_sea_mat()], [bed, bed_mat]]:
		var verts: PackedVector3Array = pair[0]
		var normals := PackedVector3Array()
		normals.resize(verts.size())
		normals.fill(Vector3.UP)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.name = "OpenSea" if verts == water else "OpenSeaBed"
		mi.mesh = mesh
		mi.material_override = pair[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## A sheet of the map's own water, for a stand-in lake drawn before the map is rebuilt (Story._lake_fill_scene).
func water_sheet_mat() -> ShaderMaterial:
	return _open_sea_mat()


## The map's own sea water (terrain_mesh.gd _liquid), for the open sea past the margin.
func _open_sea_mat() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WaterShader
	mat.set_shader_parameter("frames", VT.frames("water"))
	mat.set_shader_parameter("frame_count", float(VT.WATER_FRAMES))
	mat.set_shader_parameter("fps", 6.0)
	mat.set_shader_parameter("tint", Color(biome["water"]))
	mat.set_shader_parameter("opacity", 0.96)
	mat.set_shader_parameter("glow", 0.0)
	mat.set_shader_parameter("drift", Vector2(0.0, 0.03))
	return mat


## True past the east or west edge within three rows south of a road leading out on that side (the camera looks north,
## so anything tall there would stand in front of it).
func _side_road_behind(tx: int, tz: int) -> bool:
	var iw: int = map["w"]
	if tx >= 0 and tx < iw:
		return false
	var ex := 0 if tx < 0 else iw - 1
	for dz in range(1, 4):
		var e := MapGen.get_t(map, ex, tz - dz)
		if tz - dz >= 0 and MapGen.walkable(e) and e != MapGen.SAND:
			return true
	return false


## Keep the complete visible continuation of each exit clear, with a small shoulder.
func _backdrop_roads() -> Array[Rect2]:
	var roads: Array[Rect2] = []
	var w: int = map["w"]
	var h: int = map["h"]
	for dir in map.get("openings", {}):
		for p: Vector2i in map["openings"][dir]:
			var road := Rect2()
			match String(dir):
				"north": road = Rect2(p.x, -RING, 1, RING)
				"south": road = Rect2(p.x, h, 1, RING)
				"west": road = Rect2(-RING, p.y, RING, 1)
				"east": road = Rect2(w, p.y, RING, 1)
			if road.has_area():
				roads.append(road.grow(0.35))
	return roads


func _ring_tree(by_asset: Dictionary, trees: Array, c: Vector3, rng: RandomNumberGenerator, lo: float, hi: float, shadow: bool) -> void:
	if trees.is_empty():
		return
	# a thin wood (the volcano's) is thin past the edge too
	if biome.has("woods") and rng.randf() >= float(biome["woods"]) * 1.5:
		return
	var name := _pick_weighted(trees, rng)
	var bb := VA.aabb(name)
	# a stump stays stump-sized
	var sc := VA.fit_scale(name, rng.randf_range(lo, hi) if name != "stump" else rng.randf_range(0.45, 0.7))
	_add_plant(by_asset, name if shadow else name + SHADOWLESS, _tree_xf(c - Vector3(0, bb.position.y * sc, 0), rng.randf() * TAU, sc, rng.randf_range(0.86, 1.16)))


## A tree's place: turned any way, `s` tall for its model and `girth` times as wide for that height, so trees of one
## kind still differ in build.
func _tree_xf(pos: Vector3, rot_y: float, s: float, girth: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rot_y).scaled(Vector3(s * girth, s, s * girth)), pos)


## Whether a tree already stands on a tile beside (x, y) in `stood` (tile -> anything): the four beside it, and with
## `corners` the four diagonal ones too. Woods are planted so this is never true: trees keep a tile between them.
func _tree_near(stood: Dictionary, x: int, y: int, corners := true) -> bool:
	for d in [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]:
		if stood.has(Vector2i(x, y) + d):
			return true
	if corners:
		for d in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
			if stood.has(Vector2i(x, y) + d):
				return true
	return false


## A low bush under the trees on wooded tile (x, y), where no tree stands: always along the wood's edge (so it still
## reads as a wall nobody walks through), now and then deeper in. Small, clear of the trunks, casting no shadow.
func _under_bush(by_asset: Dictionary, shrubs: Array, x: int, y: int, center: Vector3, rng: RandomNumberGenerator) -> void:
	if shrubs.is_empty() or (not _open_ground_near(x, y, 1) and rng.randf() >= 0.4):
		return
	var name: String = shrubs[rng.randi_range(0, shrubs.size() - 1)]
	var s := minf(VA.fit_scale(name, rng.randf_range(0.42, 0.78)), VA.fit_scale(name, -1.0, 1.05))
	_add_plant(by_asset, name + SHADOWLESS, _xf(center + Vector3(rng.randf_range(-0.18, 0.18), -VA.aabb(name).position.y * s, rng.randf_range(-0.18, 0.18)), rng.randf() * TAU, s))


func _ring_shrub(by_asset: Dictionary, shrubs: Array, c: Vector3, rng: RandomNumberGenerator, lo: float, hi: float) -> void:
	if shrubs.is_empty():
		return
	var name: String = shrubs[rng.randi_range(0, shrubs.size() - 1)]
	var sc := VA.fit_scale(name, rng.randf_range(lo, hi))
	_add_plant(by_asset, name + SHADOWLESS, _xf(c - Vector3(0, VA.aabb(name).position.y * sc, 0), rng.randf() * TAU, sc))


## The desert's ring: tumbled boulders, bigger further out, a cactus here and there; to the south, low rocks only.
func _ring_desert(by_asset: Dictionary, c: Vector3, rng: RandomNumberGenerator, depth: int, south: bool, shadow: bool) -> void:
	if map.get("natural_edges", false):
		_ring_open_desert(by_asset, c, rng, depth, south, shadow)
		return
	if south:
		if depth <= 6 and rng.randf() < 0.12:
			_low_rock(by_asset, c, rng)
		return
	var roll := rng.randf()
	var rocky := 0.6 if depth <= 4 else 0.4
	if roll < rocky:
		_boulder(by_asset, c, rng, 1.2 + depth * 0.08, 1.6 + depth * 0.15, shadow)
	elif roll < rocky + 0.015:
		_ring_tree(by_asset, biome["trees"], c, rng, 2.0, 3.0, shadow)


## The open desert's ring ("natural_edges"): rocks of every size gathered in loose clumps with bare sand between,
## scrub, cacti and the odd dead tree among them; to the south, between the camera and the map, only low things.
func _ring_open_desert(by_asset: Dictionary, c: Vector3, rng: RandomNumberGenerator, depth: int, south: bool, shadow: bool) -> void:
	var roll := rng.randf()
	if south:
		if depth > 9:
			return
		# (thickest just past the edge, so the map's last row melts into it rather than reading as a line)
		var near := 1.0 if depth <= 3 else 0.6
		if roll < (0.1 + 0.2 * _clump(c)) * near:
			_low_rock(by_asset, c, rng)
		elif roll < 0.42 * near:
			_pebbles(by_asset, c, rng)
		elif roll < 0.54 * near:
			_ring_shrub(by_asset, ["bush_2"], c, rng, 0.4, 0.7)
		elif roll < 0.58 * near and depth >= 3:
			_cactus(by_asset, c, rng, 0.7, 1.2, false)
		return
	_open_desert_thing(by_asset, c, rng, depth, shadow)


## One spot of open desert past a map's edge, at `depth` tiles out: a boulder where the rocks clump, else now and then
## a cactus, a bush, a dead tree, or pebbles; often nothing.
func _open_desert_thing(by_asset: Dictionary, c: Vector3, rng: RandomNumberGenerator, depth: int, shadow: bool) -> void:
	var roll := rng.randf()
	var rocky := (0.03 + 0.3 * _clump(c)) * (1.0 if depth <= 6 else 0.75)
	if roll < rocky:
		_boulder(by_asset, c, rng, 0.7 + minf(depth, 20) * 0.05, 1.4 + minf(depth, 20) * 0.1, shadow)
	elif roll < rocky + 0.06:
		_cactus(by_asset, c, rng, 1.2, 2.6, shadow)
	elif roll < rocky + 0.11:
		_ring_shrub(by_asset, ["bush_2"], c, rng, 0.5, 0.9)
	elif roll < rocky + 0.125:
		_ring_tree(by_asset, [["dead_tree", 1]], c, rng, 1.8, 2.8, shadow)
	elif roll < rocky + 0.2:
		_pebbles(by_asset, c, rng)


## Where open desert's rocks gather (0..1): a slow wobble over the ground, so they lie in clumps and spills with bare
## sand between rather than evenly.
func _clump(c: Vector3) -> float:
	var v := sin(c.x * 0.55 + 1.3) * cos(c.z * 0.47 - 0.4) + 0.6 * sin((c.x + c.z) * 0.31 + 2.0)
	# (squared, so the clumps are tight and the open sand between them wide)
	return pow(clampf(0.5 + v * 0.35, 0.0, 1.0), 2.0)


## A cactus of any of the three kinds, lo..hi tall, standing on the ground at c.
func _cactus(by_asset: Dictionary, c: Vector3, rng: RandomNumberGenerator, lo: float, hi: float, shadow: bool) -> void:
	var name := "cactus_%d" % rng.randi_range(1, 3)
	var s := VA.fit_scale(name, rng.randf_range(lo, hi))
	_add_plant(by_asset, name if shadow else name + SHADOWLESS, _xf(c - Vector3.UP * VA.aabb(name).position.y * s, rng.randf() * TAU, s))


## How much room a rock tile has for a big rock ("big_rocks"): 0 where walkable ground lies up to three rows north of
## it, not much higher (a rock there would hide it from the camera), 1 where walkable ground lies beside it, 2 else.
func _rock_room(p: Vector2i) -> int:
	var here := Elev.surface(map, p)
	for dy in range(1, 4):
		for dx in range(-1, 2):
			var q := p + Vector2i(dx, -dy)
			if MapGen.walkable(MapGen.get_t(map, q.x, q.y)) and Elev.surface(map, q) < here + 1.5:
				return 0
	return 1 if _open_ground_near(p.x, p.y, 1) else 2


func _pebbles(by_asset: Dictionary, c: Vector3, rng: RandomNumberGenerator) -> void:
	for k in rng.randi_range(2, 3):
		var name: String = PEBBLES[rng.randi_range(0, PEBBLES.size() - 1)]
		var s := minf(VA.fit_scale(name, -1.0, rng.randf_range(0.12, 0.3)), VA.fit_scale(name, 0.14))
		var at := c + Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
		_add_asset(by_asset, name + SHADOWLESS, _xf(at - Vector3(0, VA.aabb(name).position.y * s + 0.02, 0), rng.randf() * TAU, s))


## A rock tile in open country ("natural_edges"): a rock of any size, turned any way and set anywhere in its tile, not
## one block per tile in a row. Inside the map it is always a rock you can see you can't walk through, with pebbles
## spilled round it now and then; along the map's own edge it may be a low clump, scrub or a cactus instead (only low
## things in the last rows, which the camera looks over).
func _natural_rock(by_asset: Dictionary, rocks: Array, p: Vector2i, center: Vector3, rng: RandomNumberGenerator) -> void:
	var w: int = map["w"]
	var h: int = map["h"]
	var edge := p.x == 0 or p.y == 0 or p.x == w - 1 or p.y == h - 1
	var low := p.y >= h - 2
	var off := Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
	if edge:
		off *= 1.9
	var roll := rng.randf() if edge else 0.0
	# (the map's own edge, at the front: some of it only stones on the sand, so its rocks don't stand in a row)
	if edge and p.y == h - 1 and rng.randf() < 0.35:
		_pebbles(by_asset, center + off, rng)
		return
	if roll < 0.55:
		var rn: String = rocks[rng.randi_range(0, rocks.size() - 1)]
		var s := VA.fit_scale(rn, -1.0, rng.randf_range(0.7, 1.25) if not edge else rng.randf_range(0.55, 1.2))
		if low:
			s = minf(s, VA.fit_scale(rn, 0.7))
		_add_asset(by_asset, rn, _xf(center + off - Vector3(0, 0.035 + VA.aabb(rn).position.y * s, 0), rng.randf() * TAU, s))
		if rng.randf() < 0.4:
			_pebbles(by_asset, center - off * 1.6, rng)
	elif roll < 0.78:
		_low_rock(by_asset, center + off, rng)
		_pebbles(by_asset, center - off, rng)
	elif roll < 0.9 or low:
		_ring_shrub(by_asset, ["bush_2"], center + off, rng, 0.45, 0.75)
		if rng.randf() < 0.5:
			_pebbles(by_asset, center - off, rng)
	else:
		_cactus(by_asset, center + off * 0.5, rng, 1.0, 1.9, true)


func _build_far_land(ground_mat: Material, rng: RandomNumberGenerator) -> void:
	var w: int = map["w"]
	var h: int = map["h"]
	# the commonest level along the map's own edge
	var counts := {}
	for x in w:
		for p: Vector2i in [Vector2i(x, 0), Vector2i(x, h - 1)]:
			var s := snappedf(Elev.surface(map, p), 0.5)
			counts[s] = int(counts.get(s, 0)) + 1
	for z in h:
		for p: Vector2i in [Vector2i(0, z), Vector2i(w - 1, z)]:
			var s := snappedf(Elev.surface(map, p), 0.5)
			counts[s] = int(counts.get(s, 0)) + 1
	var level := 0.0
	var best := -1
	for s in counts:
		if int(counts[s]) > best:
			best = counts[s]
			level = s
	var m := float(Terrain.MARGIN) - 0.5
	var inner := Rect2(-m, -m, w + 2.0 * m, h + 2.0 * m)
	var outer := inner.grow(FAR_LAND)
	var y := level - 0.03
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	for r: Rect2 in [Rect2(outer.position.x, outer.position.y, outer.size.x, inner.position.y - outer.position.y),
			Rect2(outer.position.x, inner.end.y, outer.size.x, outer.end.y - inner.end.y),
			Rect2(outer.position.x, inner.position.y, inner.position.x - outer.position.x, inner.size.y),
			Rect2(inner.end.x, inner.position.y, outer.end.x - inner.end.x, inner.size.y)]:
		var q := [Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			verts.append(q[k])
			normals.append(Vector3.UP)
	var ring := [Vector2(inner.position.x, inner.position.y), Vector2(inner.end.x, inner.position.y), Vector2(inner.end.x, inner.end.y), Vector2(inner.position.x, inner.end.y)]
	for k in 4:
		var a: Vector2 = ring[k]
		var b: Vector2 = ring[(k + 1) % 4]
		# (facing in, towards the map)
		var n := Vector3(-(b - a).normalized().y, 0, (b - a).normalized().x)
		var q := [Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(b.x, -4.0, b.y), Vector3(a.x, -4.0, a.y)]
		for j: int in [0, 1, 2, 0, 2, 3]:
			verts.append(q[j])
			normals.append(n)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var land := MeshInstance3D.new()
	land.name = "FarLand"
	land.mesh = mesh
	var mat: StandardMaterial3D = ground_mat.duplicate()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	land.material_override = mat
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(land)
	# strewn like the ring nearer in, thinning out, the ways out kept clear
	var by_asset := {}
	var reach := Terrain.MARGIN + 30
	for tz in range(-reach, h + reach):
		for tx in range(-reach, w + reach):
			var depth := maxi(maxi(-tx, tx - w + 1), maxi(-tz, tz - h + 1))
			if depth < Terrain.MARGIN:
				continue
			var edge := MapGen.get_t(map, clampi(tx, 0, w - 1), clampi(tz, 0, h - 1))
			if edge in [MapGen.WATER, MapGen.LAVA, MapGen.BRIDGE] or (MapGen.walkable(edge) and edge != MapGen.SAND):
				continue
			# (sparser as it goes: the fog has most of it by then)
			if rng.randf() > 0.32:
				continue
			var c := Vector3(tx + 0.5 + rng.randf_range(-0.4, 0.4), level, tz + 0.5 + rng.randf_range(-0.4, 0.4))
			_open_desert_thing(by_asset, c, rng, depth, false)
	for name in by_asset:
		_multimesh(VA.mesh(String(name).trim_suffix(SHADOWLESS)), by_asset[name], null, false, VA.WIND_CULL_MARGIN)
	_far_mesas(level, rng)


## Flat-topped mesas and buttes in the haze all round, far beyond anything you can reach: banded rock in the cliffs'
## own sandstone, one or two tiers each.
func _far_mesas(level: float, rng: RandomNumberGenerator) -> void:
	var look: Dictionary = WorldDB.CLIFF_LOOKS.get(biome["id"], WorldDB.CLIFF_LOOKS["coast"])
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = VT.texture("cliff_" + String(look.get("tex", "rock")))
	mat.albedo_color = Color(look.get("tint", "#a08a70")).lightened(0.28)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.roughness = 1.0
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.09, 0.09, 0.09)
	var mid := Vector2(float(map["w"]) / 2.0, float(map["h"]) / 2.0)
	var count := 16
	for i in count:
		var ang := TAU * (float(i) + rng.randf_range(-0.3, 0.3)) / count
		var dist := rng.randf_range(95.0, 170.0)
		# a broad flat mesa or a narrow butte
		var butte := rng.randf() < 0.45
		var r := rng.randf_range(4.5, 8.0) if butte else rng.randf_range(13.0, 26.0)
		var tall := rng.randf_range(9.0, 15.0) if butte else rng.randf_range(4.5, 9.0)
		var at := Vector3(mid.x + cos(ang) * dist, level - 0.8, mid.y + sin(ang) * dist)
		var turn := rng.randf() * TAU
		var stretch := Vector3(rng.randf_range(1.0, 1.7), 1.0, rng.randf_range(0.8, 1.1))
		var base := 0.0
		for tier in (2 if rng.randf() < 0.5 else 1):
			var cyl := CylinderMesh.new()
			cyl.radial_segments = rng.randi_range(6, 8)
			cyl.rings = 1
			cyl.cap_bottom = false
			# (a second tier steps back from the first, off its middle)
			cyl.bottom_radius = r if tier == 0 else r * rng.randf_range(0.45, 0.65)
			cyl.top_radius = cyl.bottom_radius * rng.randf_range(0.8, 0.92)
			cyl.height = tall if tier == 0 else tall * rng.randf_range(0.35, 0.6)
			var mi := MeshInstance3D.new()
			mi.mesh = cyl
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var shift := Vector3(rng.randf_range(-0.25, 0.25) * r, 0, rng.randf_range(-0.25, 0.25) * r) if tier > 0 else Vector3.ZERO
			mi.position = at + shift + Vector3(0, base + cyl.height / 2.0, 0)
			mi.rotation.y = turn + rng.randf_range(-0.3, 0.3)
			mi.scale = stretch
			add_child(mi)
			base += cyl.height


## A boulder from the biome's "boulders", lo..hi tiles across, sitting on the ground at c.
func _boulder(by_asset: Dictionary, c: Vector3, rng: RandomNumberGenerator, lo: float, hi: float, shadow: bool) -> void:
	var boulders: Array = biome["boulders"]
	var name: String = boulders[rng.randi_range(0, boulders.size() - 1)]
	var sc := VA.fit_scale(name, -1.0, rng.randf_range(lo, hi))
	_add_asset(by_asset, name if shadow else name + SHADOWLESS, _xf(c - Vector3(0, VA.aabb(name).position.y * sc + 0.05, 0), rng.randf() * TAU, sc))


func _low_rock(by_asset: Dictionary, c: Vector3, rng: RandomNumberGenerator) -> void:
	var name: String = LOW_ROCKS[rng.randi_range(0, LOW_ROCKS.size() - 1)]
	var sc := minf(VA.fit_scale(name, -1.0, rng.randf_range(0.95, 1.15)), VA.fit_scale(name, 0.75))
	_add_asset(by_asset, name + SHADOWLESS, _xf(c - Vector3(0, VA.aabb(name).position.y * sc + 0.03, 0), rng.randf() * TAU, sc))


func _ring_rock(by_asset: Dictionary, rocks: Array, c: Vector3, rng: RandomNumberGenerator, lo: float, hi: float) -> void:
	if rocks.is_empty():
		return
	var name: String = rocks[rng.randi_range(0, rocks.size() - 1)]
	var sc := VA.fit_scale(name, -1.0, rng.randf_range(lo, hi))
	_add_asset(by_asset, name + SHADOWLESS, _xf(c - Vector3(0, VA.aabb(name).position.y * sc, 0), rng.randf() * TAU, sc))


## A few of the town's larger houses just past the north edge and the sides, behind the trees, so the town seems to
## carry on beyond what you can walk; their tiles are marked in `taken` so no tree grows through them.
func _outskirt_houses(rng: RandomNumberGenerator, taken: Dictionary) -> void:
	if not HouseModels.available():
		return
	var style: String = biome.get("style", "town")
	var w: int = map["w"]
	var h: int = map["h"]
	# the roads out, even one the story has fenced off for now (story.gd _close_edge)
	var ways_out := {}
	for dir in map.get("openings", {}):
		for t in map["openings"][dir]:
			ways_out[t] = true
	var spots := []
	if map.has("outskirt_houses"):
		for entry in map["outskirt_houses"]:
			spots.append(Vector2(float(entry[0]), float(entry[1])))
	else:
		# along the north, every 9 tiles or so, a few tiles back
		var x := rng.randi_range(2, 6)
		while x < w - 2:
			spots.append(Vector2(x, -rng.randf_range(5.0, 7.0)))
			x += rng.randi_range(8, 12)
		# down the sides, beside the northern half of the town
		for side in [-1, 1]:
			var z := rng.randf_range(2.0, 5.0)
			while z < h * 0.55:
				spots.append(Vector2(-5.5 if side < 0 else w + 5.5, z))
				z += rng.randf_range(9.0, 12.0)
	for p in spots:
		await _build_checkpoint()
		var made := Creole.backdrop(rng) if style == "creole" else (Frontier.backdrop(rng) if style == "frontier" else (AdobeTown.backdrop(rng) if style == "adobe" else HouseModels.backdrop(style, rng)))
		var node: Node3D = made[0]
		if node == null:
			continue
		var house_scale := float(map.get("outskirt_scale", 1.0))
		node.scale *= house_scale
		var r: float = made[1] * house_scale
		# not over the sea or a road out of town: every edge tile along the house's width (and a tile more) must be
		# woodland; down the sides, nor in front of a road leading out (the camera looks north, so a house a little south
		# of a road hides it)
		var clear := true
		var lo := int(floor((p.x if p.y < 0.0 else p.y) - r - 1.0))
		var hi := int(ceil((p.x if p.y < 0.0 else p.y) + r + 1.0))
		for i in range(lo, hi + 1):
			var et := Vector2i(clampi(i, 0, w - 1), 0) if p.y < 0.0 else Vector2i(0 if p.x < 0.0 else w - 1, clampi(i, 0, h - 1))
			var edge := MapGen.get_t(map, et.x, et.y)
			if edge in [MapGen.WATER, MapGen.LAVA, MapGen.BRIDGE, MapGen.SAND] or MapGen.walkable(edge) or ways_out.has(et):
				clear = false
		if p.y >= 0.0:
			for z in range(maxi(0, int(p.y - r - 10.0)), mini(h, int(p.y) + 1)):
				var e2t := Vector2i(0 if p.x < 0.0 else w - 1, z)
				var e2 := MapGen.get_t(map, e2t.x, e2t.y)
				if MapGen.walkable(e2) and e2 != MapGen.SAND or ways_out.has(e2t):
					clear = false
		if not clear:
			node.free()
			continue
		node.position = Vector3(p.x, _lift(Vector2i(floori(p.x), floori(p.y))), p.y)
		# facing the town
		if p.y < 0.0:
			node.rotation.y = 0.0
		else:
			node.rotation.y = PI / 2.0 if p.x < 0.0 else -PI / 2.0
		add_child(node)
		for tz in range(int(p.y - r - 1.0), int(p.y + r + 2.0)):
			for tx in range(int(p.x - r - 1.0), int(p.x + r + 2.0)):
				taken[Vector2i(tx, tz)] = true
