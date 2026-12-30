extends "res://scripts/world/world_landscape.gd"

const GroundDetails = preload("res://scripts/world/ground_details.gd")
const DetailedWood = preload("res://scripts/gfx/detailed_wood.gd")
## Part of world.gd: the grass, trees, rocks and props, and the buildings and bridges.



# ================================================================ scatter: grass, trees, rocks, props
func _pick_weighted(list: Array, rng: RandomNumberGenerator) -> String:
	var total := 0
	for e in list:
		total += int(e[1])
	var r := rng.randi_range(1, maxi(1, total))
	for e in list:
		r -= int(e[1])
		if r <= 0:
			return e[0]
	return list[0][0]


## True if anyone could walk within `r` tiles of (x, y).
## Whether any of tile (x, y)'s eight neighbours is water.
func _water_near(x: int, y: int) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if (dx != 0 or dy != 0) and MapGen.get_t(map, x + dx, y + dy) == MapGen.WATER:
				return true
	return false


func _open_ground_near(x: int, y: int, r: int) -> bool:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if (dx != 0 or dy != 0) and MapGen.walkable(MapGen.get_t(map, x + dx, y + dy)):
				return true
	return false


## True for a tile on the edge of a quay: the water, a pier or lower ground just south of it (the balustrade's line).
func _on_quay(p: Vector2i) -> bool:
	var south := p + Vector2i(0, 1)
	var c := MapGen.get_t(map, south.x, south.y)
	return c in [MapGen.WATER, MapGen.BRIDGE] or Elev.surface(map, south) < Elev.surface(map, p) - 0.4


## The ground actually drawn under a tile; planted beds retain soil/grass, even in a stone town.
func _ground_tile(p: Vector2i) -> int:
	if map.get("rope_bridge_tiles", {}).has(p):
		return MapGen.ROCK
	var c := MapGen.get_t(map, p.x, p.y)
	# A beach-edge rock sits in the lawn; it must not bring a separate bare rock pad into the sand transition.
	# Its authored rock tile continues to block movement.
	if c == MapGen.ROCK and _beach_verge(p.x, p.y) and not map.has("puzzle_area"):
		return MapGen.GRASS
	# (open country's rocks lie on the sand round them, with no bare pad of their own: _natural_rock)
	if c == MapGen.ROCK and map.get("natural_edges", false):
		return MapGen.SAND
	if c == MapGen.LEDGE:
		return map["ledges"][p]
	if c in [MapGen.LAMP, MapGen.SIGN]:
		return MapLoader._infer_floor(map, p)
	if c in [MapGen.BUILDING, MapGen.DOOR] and map.get("over_water", {}).has(p):
		return MapGen.BRIDGE
	if _scenery_doorway(p):
		return MapGen.DOOR
	if biome.get("stone_streets", false):
		if c == MapGen.BUILDING or (c == MapGen.FENCE and _on_quay(p)):
			return MapGen.PLAZA
		if c == MapGen.FENCE:
			return MapLoader._infer_floor(map, p)
	return c


## Whether p is the doorway of a scenery home (the map's "scenery_houses": no door you can open) that a path leads up
## to: its ground is drawn as a doorstep like an enterable building's door tile, so the path runs right up to the door.
## (Only the ground: the tile stays solid woodland under the house.)
func _scenery_doorway(p: Vector2i) -> bool:
	if not MapGen.get_t(map, p.x, p.y + 1) in [MapGen.PATH, MapGen.PLAZA]:
		return false
	for entry in map.get("scenery_houses", []):
		if entry.has("kind"):
			continue  # a market arcade or the like has no door
		var door := Vector2i(floori(float(entry["x"]) + float(entry["w"]) / 2.0 + float(entry.get("cove_door_dx", 0.0))),
			int(entry["y"]) + int(entry["d"]) - 1)
		if door == p:
			return true
	return false


## Test full foliage bounds, so an offset or rotated canopy cannot spill onto paving.
func _plant_on_paving(bounds: AABB, xf: Transform3D) -> bool:
	var box := xf * bounds
	for y in range(maxi(0, floori(box.position.z)), mini(map["h"], ceili(box.end.z))):
		for x in range(maxi(0, floori(box.position.x)), mini(map["w"], ceili(box.end.x))):
			if _ground_tile(Vector2i(x, y)) in [MapGen.PATH, MapGen.PLAZA, MapGen.DOOR, MapGen.STATUE]:
				return true
	return false


func _plants_off_paving(mesh: Mesh, placements: Array) -> Array:
	var clear := []
	if mesh == null:
		return clear
	var bounds := mesh.get_aabb()
	for xf: Transform3D in placements:
		if not _plant_on_paving(bounds, xf):
			clear.append(xf)
	return clear


func _add_plant(by_asset: Dictionary, name: String, xf: Transform3D) -> void:
	var asset := name.trim_suffix(SHADOWLESS)
	var bounds := VA.aabb(asset)
	if asset.begins_with("shrub_") or asset.begins_with("bush_"):
		# Bushes belong to solid planted ground. A decorative bush on lawn otherwise looks solid but lets
		# the hero walk straight through it; an overhanging hedge creates the same mismatch at a path edge.
		xf.origin = _off_cliff_edge(xf.origin)
		var tile := Vector2i(floori(xf.origin.x), floori(xf.origin.z))
		if MapGen.walkable(MapGen.get_t(map, tile.x, tile.y)):
			return
		if _plant_on_walkable(bounds, xf):
			# Keep the bush visible on its blocking tile, fitting its full rotated foliage inside that tile.
			var box := xf * bounds
			var fit := minf(1.0, 0.9 / maxf(box.size.x, box.size.z))
			xf.basis = xf.basis.scaled(Vector3(fit, 1.0, fit))
			box = xf * bounds
			xf.origin.x += tile.x + 0.5 - box.get_center().x
			xf.origin.z += tile.y + 0.5 - box.get_center().z
		if _plant_on_walkable(bounds, xf):
			return
	if not _plant_on_paving(bounds, xf):
		_add_asset(by_asset, name, xf)


## Solid foliage must not occupy any of the traversable ground types, including unpaved grass and sand.
func _plant_on_walkable(bounds: AABB, xf: Transform3D) -> bool:
	var box := xf * bounds
	for y in range(maxi(0, floori(box.position.z)), mini(map["h"], ceili(box.end.z))):
		for x in range(maxi(0, floori(box.position.x)), mini(map["w"], ceili(box.end.x))):
			if MapGen.walkable(MapGen.get_t(map, x, y)):
				return true
	return false


func _add_asset(by_asset: Dictionary, name: String, xf: Transform3D) -> void:
	if not by_asset.has(name):
		by_asset[name] = []
	xf.origin = _off_cliff_edge(xf.origin)
	by_asset[name].append(xf)


## Fit a beach-edge rock wholly on its own grassy tile, and anchor its actual mesh base to the drawn ground.
func _beach_rock_transform(name: String, tile: Vector2i, scale: float, yaw: float) -> Transform3D:
	var bounds := VA.aabb(name)
	var xf := _xf(tile_pos(tile), yaw, scale)
	var box := xf * bounds
	# A chamfered grass corner leaves the middle diamond intact; keep the complete rock inside it.
	var cut := _ground_mesh.corners[tile.x + tile.y * int(map["w"])] != 0
	var fit := minf(1.0, (0.45 if cut else 0.9) / maxf(box.size.x, box.size.z))
	xf.basis = xf.basis.scaled(Vector3.ONE * fit)
	box = xf * bounds
	xf.origin.x += tile.x + 0.5 - box.get_center().x
	xf.origin.z += tile.y + 0.5 - box.get_center().z
	box = xf * bounds
	var ground := _ground_mesh.ground_y(tile.x + 0.5, tile.y + 0.5)
	if not is_finite(ground):
		ground = tile_pos(tile).y
	xf.origin.y += ground - 0.025 - box.position.y
	return xf


## Something set down on a diagonal cliff's tile (elevation.gd) stands on its high half, a little back from the edge.
func _off_cliff_edge(o: Vector3) -> Vector3:
	var p := Vector2i(floori(o.x), floori(o.z))
	var code := Elev.diagonal(map, p)
	if code == 0:
		return o
	var mid := Vector2(p.x + 0.5, p.y + 0.5)
	# the way from the diagonal (through the tile's middle) towards the high corner
	var up := (Elev.high_spot(code) - Vector2(0.5, 0.5)).normalized()
	var at := Vector2(o.x, o.z)
	var s := (at - mid).dot(up)
	if s < 0.22:
		at += up * (0.22 - s)
	return Vector3(at.x, o.y, at.y)


## Small native beach rocks, some submerged. Stay beyond the wading row and clear of both ends of the beach.
## They share the scenery batches; no new collision, shadow casters, or per-frame nodes.
func _shore_rocks(by_asset: Dictionary) -> void:
	if not map.has("shoreline"):
		return
	var r: Array = map["shoreline"]
	var offshore := float(r[3]) + (3.0 if r.size() == 5 else 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = map_id.hash() + 815
	var x := float(r[0]) + 4.0
	while x < float(r[2]) - 3.0:
		var z := offshore - rng.randf_range(0.6, 1.7)
		var p := Vector2i(floori(x), floori(z))
		if MapGen.get_t(map, p.x, p.y) == MapGen.WATER:
			var name := "beach_rock" if rng.randf() > 0.4 else "rock_small"
			var sc := VA.fit_scale(name, -1.0, rng.randf_range(0.7, 1.5))
			var yaw := rng.randf() * TAU
			var size := VA.aabb(name).size * sc
			var half_depth := (absf(sin(yaw)) * size.x + absf(cos(yaw)) * size.z) * 0.5
			z = maxf(z, ceilf(offshore - 2.5) + half_depth + 0.08)
			var y := _lift(Vector2i(floori(x), floori(z))) + Shoreline.bottom(map, x, z)
			_add_asset(by_asset, name + SHADOWLESS, _xf(Vector3(x, y - 0.04, z), yaw, sc))
		x += rng.randf_range(3.5, 5.5)


## A map's "rocky_beach" rectangles ([x, y, width, depth]): a strip of sand at the water's level, out of the player's
## reach, strewn with native beach rocks of mixed sizes, some at the water's edge. Scenery only, in the shared batches
## (no collision, no shadows); the sand tiles under them stay as authored.
func _rocky_beaches(by_asset: Dictionary) -> void:
	if not map.has("rocky_beach"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = map_id.hash() + 977
	for r in map["rocky_beach"]:
		for y in range(int(r[1]), int(r[1]) + int(r[3])):
			for x in range(int(r[0]), int(r[0]) + int(r[2])):
				if MapGen.get_t(map, x, y) != MapGen.SAND:
					continue
				for k in rng.randi_range(1, 3):
					var name := "beach_rock" if rng.randf() > 0.35 else "rock_small"
					var big := k == 0 and rng.randf() < 0.5
					var sc := VA.fit_scale(name, -1.0, rng.randf_range(0.85, 1.2) if big else rng.randf_range(0.45, 0.9))
					var at := Vector2(x + rng.randf_range(0.2, 0.85), y + rng.randf_range(0.15, 0.85))
					var ground := _ground_mesh.ground_y(at.x, at.y) if _ground_mesh else _lift(Vector2i(x, y))
					var sink := VA.aabb(name).position.y * sc
					_add_asset(by_asset, name + SHADOWLESS, _xf(Vector3(at.x, ground - sink - 0.05, at.y), rng.randf() * TAU, sc))


func _cliff_rocks() -> void:
	if cliff_look.is_empty() or not Elev.has(map):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = map_id.hash() + 2311
	var clear := {}
	for b in map.get("boats", []):
		var r := ceili(float(b[4]) / 2.0) + 2
		for y in range(floori(b[1]) - r, floori(b[1]) + r + 1):
			for x in range(floori(b[0]) - r, floori(b[0]) + r + 1):
				clear[Vector2i(x, y)] = true
	var by_name := {}
	for y in map["h"]:
		for x: int in _span_cols(y):
			var p := Vector2i(x, y)
			if MapGen.get_t(map, x, y) != MapGen.WATER or Elev.diagonal(map, p) != 0 or clear.has(p) \
					or map.get("fish_spots", {}).has(p) or map.get("over_water", {}).has(p) or Shoreline.contains(map, x + 0.5, y + 0.5):
				continue
			var toward := Vector2i.ZERO
			for d in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
				var q: Vector2i = p + d
				var c := MapGen.get_t(map, q.x, q.y)
				# (water with a bridge, a dock or a shallow beside it is a way through: no rocks there)
				if c in [MapGen.BRIDGE, MapGen.SHALLOWS] or map.get("over_water", {}).has(q):
					toward = Vector2i(-99, -99)
					break
				if c in [MapGen.WATER, MapGen.LAVA]:
					continue
				if Elev.surface(map, q) - Elev.surface(map, p) >= 0.5:
					toward = d
			if toward == Vector2i.ZERO or toward.x == -99 or rng.randf() >= CLIFF_ROCK_SHARE:
				continue
			# (only in open water: a tile-wide boulder in a narrow creek would dam half of it)
			var open := true
			for k in range(1, 4):
				var o: Vector2i = p - toward * k
				if MapGen.get_t(map, o.x, o.y) != MapGen.WATER:
					open = false
					break
			if not open:
				continue
			var name: String = CLIFF_ROCKS[rng.randi_range(0, CLIFF_ROCKS.size() - 1)]
			# about a tile across, standing a little out of the water and reaching well down into it
			var bb := VA.aabb(name)
			var sc := VA.fit_scale(name, -1.0, rng.randf_range(0.9, 1.35))
			var rise := rng.randf_range(0.15, 0.45)
			var tall := maxf(bb.size.y * sc, rise + 0.8)
			var side := Vector2(toward.y, -toward.x) * rng.randf_range(-0.25, 0.25)
			var at := Vector2(x + 0.5, y + 0.5) + Vector2(toward) * rng.randf_range(0.12, 0.3) + side
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, tall / maxf(bb.size.y, 0.001), sc))
			if not by_name.has(name):
				by_name[name] = []
			by_name[name].append(Transform3D(basis, Vector3(at.x, _lift(p) + rise - tall - bb.position.y * tall / maxf(bb.size.y, 0.001), at.y)))
	if by_name.is_empty():
		return
	var mat := _cliff_rock_mat()
	for name in by_name:
		# (no shadows: they stand in deep water, where a shadow barely shows)
		_multimesh(VA.mesh(name), _wander_all(by_name[name]), mat, false)


## A rock in the cliffs' own stone: their texture (CLIFF_LOOKS), laid on from every side, in their colour.
func _cliff_rock_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = VT.texture("cliff_" + String(cliff_look.get("tex", "rock")))
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_triplanar = true
	var sc2: Array = cliff_look.get("scale", [0.5, 0.5])
	mat.uv1_scale = Vector3(sc2[0], sc2[1], sc2[0])
	# the texture averages Terrain.TEX_LEVEL grey: lift the tint by as much, as the cliff does. A rock's top takes the
	# full sun a cliff's face never does, so it is darkened and deepened a little to come out the cliff's colour.
	var tint := Color(cliff_look.get("tint", "#a08a70")).srgb_to_linear()
	var lin := Vector3(tint.r, tint.g, tint.b) / Terrain.TEX_LEVEL
	lin = Vector3(pow(minf(lin.x, 1.0), 1.3), pow(minf(lin.y, 1.0), 1.3), pow(minf(lin.z, 1.0), 1.3)) * 0.75
	mat.albedo_color = Color(lin.x, lin.y, lin.z).linear_to_srgb()
	mat.roughness = 1.0
	return mat


func _cliff_dressing(by_asset: Dictionary) -> void:
	# (the streamed Scaraba Desert keeps its own rocks and scrub, and its mesas' puzzles clear)
	# (the gently weathered green and grey cliffs go without: their fallen rock and dry grass are the dry country's)
	var wanted: bool = float(cliff_look.get("rugged", 0.0)) >= 0.9 and not map.has("streamed_desert")
	if not map.get("cliff_dressing", wanted) or not Elev.has(map):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = map_id.hash() + 4127
	var fallen := {}
	var dry := [[], []]
	var grass_h := [VA.dry_grass(0).get_aabb().size.y, VA.dry_grass(1).get_aabb().size.y]
	var ground := func(at: Vector2, p: Vector2i) -> float:
		var y := _ground_mesh.ground_y(at.x, at.y) if _ground_mesh else INF
		return y if is_finite(y) else _lift(p)
	var tuft := func(at: Vector2, p: Vector2i, lo: float, hi: float) -> void:
		var v := rng.randi_range(0, 1)
		dry[v].append(_xf(Vector3(at.x, ground.call(at, p), at.y), rng.randf() * TAU, rng.randf_range(lo, hi) / float(grass_h[v])))
	for y in range(2, map["h"]):
		for x: int in _span_cols(y):
			var p := Vector2i(x, y)
			var t := MapGen.get_t(map, x, y)
			var rock := t == MapGen.ROCK
			if Elev.diagonal(map, p) != 0 or not (rock or t == MapGen.GRASS) or Elev.ramp_dir(map, p) != Vector2i.ZERO:
				continue
			var mid := Vector2(x + 0.5, y + 0.5)
			var at_foot := false
			for d: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
				var q: Vector2i = p + d
				# (a cliff to the south looks away from the camera: whatever lay at its foot would be hidden by it)
				if d == Vector2i.DOWN or q.x < 0 or q.y < 0 or q.x >= map["w"] or q.y >= map["h"]:
					continue
				if Elev.edge(map, q, -d) - Elev.edge(map, p, d) < 0.9:
					continue
				at_foot = true
				# along the cliff's foot, somewhere along this side of the tile
				var along := Vector2(-d.y, d.x) * rng.randf_range(-0.32, 0.32)
				if rock:
					if rng.randf() < 0.55:
						var name: String = CLIFF_FALLEN[rng.randi_range(0, CLIFF_FALLEN.size() - 1)]
						var bb := VA.aabb(name)
						var sc := VA.fit_scale(name, -1.0, rng.randf_range(0.4, 0.85))
						var squat := minf(1.0, 0.5 / maxf(0.001, bb.size.y * sc))
						var at := mid + Vector2(d) * rng.randf_range(0.12, 0.28) + along
						var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * squat, sc))
						var sink := bb.size.y * sc * squat * 0.25
						if not fallen.has(name):
							fallen[name] = []
						fallen[name].append(Transform3D(basis, Vector3(at.x, ground.call(at, p) - bb.position.y * sc * squat - sink, at.y)))
					if rng.randf() < 0.5:
						var at2 := mid + Vector2(d) * rng.randf_range(-0.1, 0.15) - along
						_pebbles(by_asset, Vector3(at2.x, ground.call(at2, p), at2.y), rng)
					for k in rng.randi_range(0, 2):
						var at3 := mid + Vector2(d) * rng.randf_range(0.0, 0.3) + Vector2(-d.y, d.x) * rng.randf_range(-0.4, 0.4)
						tuft.call(at3, p, 0.3, 0.55)
				elif rng.randf() < 0.35:
					# walkable ground: a tuft or two of dry grass right in against the rock
					for k in rng.randi_range(1, 2):
						var at4 := mid + Vector2(d) * rng.randf_range(0.36, 0.42) + Vector2(-d.y, d.x) * rng.randf_range(-0.4, 0.4)
						tuft.call(at4, p, 0.25, 0.42)
			if at_foot or not rock or Elev.surface(map, p) < 0.5:
				continue
			# up on a terrace (on the front rows, which the camera looks over, only low things)
			var front: bool = y >= int(map["h"]) - 2
			var roll := rng.randf()
			var c := mid + Vector2(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.25, 0.25))
			var c3 := Vector3(c.x, ground.call(c, p), c.y)
			if roll < 0.24:
				var many := rng.randi_range(1, 2) if front else rng.randi_range(2, 3)
				for k in many:
					var at5 := mid + Vector2(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.35, 0.35))
					tuft.call(at5, p, 0.25 if front else 0.3, 0.4 if front else 0.55)
			elif roll < 0.36:
				_pebbles(by_asset, c3, rng)
			elif front:
				continue
			elif roll < 0.42:
				_ring_shrub(by_asset, ["bush_2"], c3, rng, 0.35, 0.55)
			elif roll < 0.46:
				_cactus(by_asset, c3, rng, 0.6, 1.1, true)
	for v in dry.size():
		_multimesh(VA.dry_grass(v), _wander_all(dry[v]), null, false, VA.WIND_CULL_MARGIN)
	if not fallen.is_empty():
		var mat := _cliff_rock_mat()
		for name in fallen:
			_multimesh(VA.mesh(name), _wander_all(fallen[name]), mat, true)


## The map's own small things (ground_details.gd): shells, petals, mushrooms, sherds and the rest.
func _build_details() -> void:
	var placed := GroundDetails.place(map, map_id, _ground_mesh, Prefs.graphics_quality == "min")
	for mesh: Mesh in placed:
		_multimesh(mesh, _wander_all(placed[mesh]), null, false)
	if Prefs.graphics_quality == "min":
		return
	var edged := GroundDetails.edges(map, map_id, _ground_mesh, Color(String(cliff_look.get("tint", "#c09060"))),
		Color(String(biome.get("tuft", "#5aa040"))))
	for mesh: Mesh in edged:
		_multimesh(mesh, _wander_all(edged[mesh]), null, false)


## The same placements moved sideways with the ground they stand on (terrain_mesh.gd wandered), so what was set
## along a tile edge lies along the edge as it is drawn.
func _wander_all(xforms: Array) -> Array:
	if _ground_mesh == null:
		return xforms
	var out := []
	for xf: Transform3D in xforms:
		xf.origin = _ground_mesh.wandered(xf.origin)
		out.append(xf)
	return out


## Shrubs frame planted beds in single-tile lines. Keep the map's solid footprint: thinning a tutorial
## barrier into walkable lawn would let players skirt its teacher or story gate.
func _hedge_lines() -> Dictionary:
	var edge := {}
	for y in map["h"]:
		for x: int in _span_cols(y):
			if MapGen.get_t(map, x, y) != MapGen.BUSH:
				continue
			for d in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
				if MapGen.get_t(map, x + d.x, y + d.y) != MapGen.BUSH:
					edge[Vector2i(x, y)] = true
					break
	# Narrow two-tile strips can have both edges next to one another; keep just one line there.
	var outline := edge.duplicate()
	for p: Vector2i in outline:
		if outline.has(p + Vector2i.LEFT) and outline.has(p + Vector2i.UP) and outline.has(p + Vector2i(-1, -1)):
			edge.erase(p)
	return edge


func _build_scatter() -> void:
	var w: int = map["w"]
	var h: int = map["h"]
	var rng := RandomNumberGenerator.new()
	rng.seed = map_id.hash() + 7
	var tufts := [[], [], []]
	var flowers := [[], []]
	var by_asset := {}
	var fences := []
	var lamps := []
	var signs := []
	var ladders := []
	var trees: Array = biome["trees"]
	var rocks: Array = biome["rocks"]
	var shrubs: Array = biome["shrubs"]
	var hedge_lines := _hedge_lines()
	# where trees stand (tile -> [kind, height]): never beside one another, and no two near each other alike
	var stood := {}
	# old woods (the map's "tall_trees" areas, [x, y, w, d]) whose trees stand half as tall again, with wider crowns,
	# and undergrowth ("low_trees") where the trees are only thickets of shrubs, so you're seen over them
	var tall_woods := []
	for r in map.get("tall_trees", []):
		tall_woods.append(Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])))
	var low_woods := []
	for r in map.get("low_trees", []):
		low_woods.append(Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])))
	# palm groves inside a desert town's walls ("palm_groves", [x, y, w, d]): palms there, not boulders
	var groves := []
	for r in map.get("palm_groves", []):
		groves.append(Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])))
	# a dry land's scrub ("dead_groves", [x, y, w, d]): dead trees (now and then a cactus) on its tree tiles, desert
	# bushes on its hedge tiles and dry grass and stones on its open ground, in place of the boulders and rock lines
	var dead_woods := []
	for r in map.get("dead_groves", []):
		dead_woods.append(Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])))
	var in_dead := func(x: int, y: int) -> bool:
		return dead_woods.any(func(r: Rect2i) -> bool: return r.has_point(Vector2i(x, y)))
	var dry_scrub := []
	for y in h:
		await _build_checkpoint()
		for x: int in _span_cols(y):
			var c := MapGen.get_t(map, x, y)
			var center := Vector3(x + 0.5, _lift(Vector2i(x, y)), y + 0.5)
			if house_cover.has(Vector2i(x, y)):
				# a house leans over this tree or hedge
				continue
			match c:
				MapGen.TALL:
					for k in 2:
						tufts[rng.randi_range(0, 2)].append(_xf(center + Vector3(rng.randf_range(-0.22, 0.22), 0, -0.2 + k * 0.38), _voxel_rot(rng), rng.randf_range(0.9, 1.15)))
				MapGen.FLOWERS:
					flowers[rng.randi_range(0, 1)].append(_xf(center, _voxel_rot(rng)))
				MapGen.TREE:
					if in_dead.call(x, y):
						_ring_tree(by_asset, DEAD_GROVE_TREES, center + Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15)), rng, 1.9, 3.0, true)
						if rng.randf() < 0.6:
							_ring_shrub(by_asset, DEAD_GROVE_SCRUB, center + Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35)), rng, 0.35, 0.6)
						dry_scrub.append(Vector2i(x, y))
						continue
					var grove := groves.any(func(r: Rect2i) -> bool: return r.has_point(Vector2i(x, y)))
					if map.has("streamed_desert") and not grove:
						var cactus := "cactus_%d" % rng.randi_range(1, 3)
						var cactus_scale := VA.fit_scale(cactus, rng.randf_range(0.75, 1.95), 1.15)
						_add_plant(by_asset, cactus, _xf(center - Vector3.UP * VA.aabb(cactus).position.y * cactus_scale, rng.randf() * TAU, cactus_scale))
						continue
					if biome.has("boulders") and not grove:
						# the desert's walls are rock: boulders (low ones in the last rows), only now and then a cactus
						if y >= h - 3:
							# a broken line, not a carpet of rubble
							if rng.randf() < 0.4:
								_low_rock(by_asset, center + Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25)), rng)
							continue
						if rng.randf() >= float(biome.get("cacti", 0.0)):
							_boulder(by_asset, center + Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1)), rng, 1.05, 1.35, _open_ground_near(x, y, 2))
							continue
					# a mixed wood (the coast's): some of it thickets of different shrubs in place of trees
					var mix := float(biome.get("mixed", 0.0))
					var low := low_woods.any(func(r: Rect2i) -> bool: return r.has_point(Vector2i(x, y)))
					if low or (mix > 0.0 and y < h - 3 and rng.randf() < mix):
						for k in rng.randi_range(2, 3):
							var tn: String = shrubs[rng.randi_range(0, shrubs.size() - 1)]
							var s4 := VA.fit_scale(tn, rng.randf_range(0.35, 0.5) if low else rng.randf_range(0.45, 0.70))
							s4 = minf(s4, VA.fit_scale(tn, -1.0, 1.10))
							_add_plant(by_asset, tn + SHADOWLESS, _xf(center + Vector3(rng.randf_range(-0.35, 0.35), -VA.aabb(tn).position.y * s4, rng.randf_range(-0.35, 0.35)), _voxel_rot(rng), s4))
						continue
					# a thin wood (the volcano's): most of its tiles bare ground
					if biome.has("woods") and rng.randf() >= float(biome["woods"]):
						continue
					var low_row := y >= h - 3
					# never crowded: no tree stands beside another (a tile between them, their crowns clear of one
					# another); the tiles between hold low bushes under them
					var oasis_palm := grove and map.has("streamed_desert")
					if not oasis_palm and not low_row and not shrubs.is_empty() and (_tree_near(stood, x, y) or rng.randf() < 0.12):
						_under_bush(by_asset, shrubs, x, y, center, rng)
						continue
					var old := tall_woods.any(func(r: Rect2i) -> bool: return r.has_point(Vector2i(x, y)))
					# no two trees near one another alike: another kind where the wood has one, and another height
					var name := ""
					var hgt := 0.0
					for attempt in 6:
						name = _pick_weighted(PALMS if grove else trees, rng)
						hgt = rng.randf_range(2.0, 3.3) if mix <= 0.0 else rng.randf_range(1.7, 3.7)
						if name == "stump":
							hgt = rng.randf_range(0.45, 0.7)
						elif old:
							hgt = rng.randf_range(4.0, 5.8)
						var alike := false
						for dy in range(-2, 3):
							for dx in range(-2, 3):
								var other: Array = stood.get(Vector2i(x + dx, y + dy), [])
								if not other.is_empty() and (other[0] == name and attempt < 3 or absf(float(other[1]) - hgt) < 0.3):
									alike = true
						if not alike:
							break
					# a bent palm by a creek leans out over the water, its trunk hanging in the air: stand it upright
					if name == "palm_bent" and _water_near(x, y):
						name = "palm"
					if low_row:
						name = shrubs[rng.randi_range(0, shrubs.size() - 1)]
						hgt = rng.randf_range(0.7, 1.0)
					else:
						stood[Vector2i(x, y)] = [name, hgt]
					var bb := VA.aabb(name)
					var s := VA.fit_scale(name, hgt)
					# (and its build: slender or broad for its height)
					var girth := 1.0 if low_row else rng.randf_range(0.86, 1.16)
					var canopy_limit := 2.0 if _open_ground_near(x, y, 1) else 2.4
					if old:
						canopy_limit = 3.4
					if maxf(bb.size.x, bb.size.z) * s * girth > canopy_limit:
						s = canopy_limit / (maxf(bb.size.x, bb.size.z) * girth)
					# deep in a wood, a tree's shadow only falls on other trees: only trees near open ground cast one
					var key := name if _open_ground_near(x, y, 2) else name + SHADOWLESS
					_add_plant(by_asset, key, _tree_xf(center + Vector3(rng.randf_range(-0.14, 0.14), -bb.position.y * s, rng.randf_range(-0.14, 0.14)), rng.randf() * TAU, s, girth))
				MapGen.BUSH:
					if in_dead.call(x, y):
						_ring_shrub(by_asset, DEAD_GROVE_SCRUB, center + Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12)), rng, 0.55, 0.9)
						if rng.randf() < 0.5:
							dry_scrub.append(Vector2i(x, y))
						continue
					# a walled desert town's gardens (inside its "palm_groves"): low shrubs on bare earth
					var garden := groves.any(func(r: Rect2i) -> bool: return r.has_point(Vector2i(x, y)))
					# (the shrub bed behind a town well, Scaraba's, is always planted: it is what keeps you from standing
					# hidden behind the well, so it shouldn't look like open ground)
					if garden and rng.randf() < 0.6 and _well_at(Vector2i(x, y + 1)).is_empty() and _well_at(Vector2i(x, y + 2)).is_empty():
						continue
					if not garden and not hedge_lines.has(Vector2i(x, y)):
						continue
					if biome.has("boulders") and not garden:
						_low_rock(by_asset, center, rng)
						continue
					# A low continuous boundary, with several silhouettes rather than repeated green balls.
					var bn: String = shrubs[rng.randi_range(0, shrubs.size() - 1)]
					var bs := VA.fit_scale(bn, -1.0, rng.randf_range(0.86, 1.06))
					bs = minf(bs, 0.68 / maxf(0.001, VA.aabb(bn).size.y))
					_add_plant(by_asset, bn, _xf(center + Vector3(rng.randf_range(-0.06, 0.06), 0, rng.randf_range(-0.06, 0.06)), rng.randf() * TAU, bs))
				MapGen.ROCK:
					if map.has("streamed_desert") and center.y > 0.0:
						continue # The mesa is the rock, with no mesh on each tile.
					if map.has("rock_scatter") and rng.randf() >= float(map["rock_scatter"]):
						continue
					if map.get("natural_edges", false):
						_natural_rock(by_asset, rocks, Vector2i(x, y), center, rng)
						continue
					if not (map.has("puzzle_area") and (map["puzzle_area"] as Rect2i).has_point(Vector2i(x, y))):
						var rn: String = rocks[rng.randi_range(0, rocks.size() - 1)]
						var top := -0.035
						var s2 := VA.fit_scale(rn, -1.0, rng.randf_range(0.88, 1.14))
						if map.has("big_rocks"):
							# (bigger rocks only where nothing walkable lies beside them or just north, which they would hide)
							var room := _rock_room(Vector2i(x, y))
							if room == 0:
								_low_rock(by_asset, center, rng)
								continue
							if room == 2:
								s2 = VA.fit_scale(rn, -1.0, rng.randf_range(float(map["big_rocks"][0]), float(map["big_rocks"][1])))
						var yaw := _voxel_rot(rng)
						var xf := _beach_rock_transform(rn, Vector2i(x, y), s2, yaw) if _beach_verge(x, y) else _xf(center + Vector3(0, top - VA.aabb(rn).position.y * s2, 0), yaw, s2)
						_add_asset(by_asset, rn, xf)
				MapGen.SAND when map.get("natural_edges", false):
					# open country: a few pebbles lying about on the sand (off the ramps), only to look at
					if rng.randf() < 0.08 and Elev.ramp_dir(map, Vector2i(x, y)) == Vector2i.ZERO:
						_pebbles(by_asset, center + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)), rng)
				MapGen.GRASS:
					if not dead_woods.is_empty() and in_dead.call(x, y):
						# the scrub's open ground: dry grass now and then, a few stones
						var roll := rng.randf()
						if roll < 0.2:
							dry_scrub.append(Vector2i(x, y))
						elif roll < 0.28:
							_pebbles(by_asset, center + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)), rng)
					elif _lush(x, y) and not _sandy():
						# a lush patch: tufts of long grass sprouting from the darker ground, lower and thinner than
						# the tall grass beasts hide in
						for k in rng.randi_range(1, 2):
							tufts[rng.randi_range(1, 2)].append(_xf(center + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)), rng.randf() * TAU, rng.randf_range(0.5, 0.78)))
					# town lawns: a patch of flowers here and there (only to look at; you can walk through them)
					elif map["kind"] == "town" and rng.randf() < float(map.get("flower_share", 0.07)) and not _sandy():
						flowers[rng.randi_range(0, 1)].append(_xf(center + Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2)), _voxel_rot(rng), rng.randf_range(0.6, 0.9)))
					elif rng.randf() < 0.05 and not biome.has("boulders"):
						# Open lawn gets soft grass, never a walk-through shrub.
						tufts[2].append(_xf(center + Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25)), _voxel_rot(rng), rng.randf_range(0.5, 0.7)))
				MapGen.FENCE:
					fences.append(Vector2i(x, y))
				MapGen.LAMP:
					lamps.append(center)
				MapGen.ROPE:
					ladders.append(_on_slope(Vector2i(x, y), 0.01))
				MapGen.SIGN:
					signs.append(center)
	var straws: Array = biome.get("straw", [])
	for i in 3:
		# grass tufts are too small to need shadows; a dry land's grass (its "straw") is brown, not green
		var blade: Mesh = VA.straw_grass(i, Color(straws[i % straws.size()])) if not straws.is_empty() else VA.mesh("grass_leaf_%d" % i)
		_multimesh(blade, _wander_all(_plants_off_paving(blade, tufts[i])), null, false, VA.WIND_CULL_MARGIN)
	if map.has("desert_dry_grass") or not dry_scrub.is_empty():
		var dry := [[], []]
		var heights := [VA.dry_grass(0).get_aabb().size.y, VA.dry_grass(1).get_aabb().size.y]
		for p: Vector2i in map.get("desert_dry_grass", []) + dry_scrub:
			var center := tile_pos(p) + Vector3(rng.randf_range(-0.17, 0.17), 0, rng.randf_range(-0.17, 0.17))
			var variant := (p.x + p.y) % 2
			dry[variant].append(_xf(center, rng.randf() * TAU, rng.randf_range(0.30, 0.56) / float(heights[variant])))
		for variant in dry.size():
			_multimesh(VA.dry_grass(variant), _wander_all(dry[variant]), null, false, VA.WIND_CULL_MARGIN)
	for i in 2:
		_multimesh(VP.flowers(i), _wander_all(_plants_off_paving(VP.flowers(i), flowers[i])), null, false)
	_shore_rocks(by_asset)
	_rocky_beaches(by_asset)
	_cliff_rocks()
	_cliff_dressing(by_asset)
	var pads := _wander_all(Shoreline.lily_pads(map, _ground_mesh.ground_y if _ground_mesh else Callable()))
	if not pads.is_empty():
		_multimesh(VP.lily_pad(), pads, null, false, VP.LILY_SWELL_BOUND)
	_place_ducks(pads)
	for name in by_asset:
		_multimesh(VA.mesh(String(name).trim_suffix(SHADOWLESS)), _wander_all(by_asset[name]), null, not String(name).ends_with(SHADOWLESS), VA.WIND_CULL_MARGIN)
	var FenceModels = load("res://scripts/gfx/fence_models.gd")
	var fence_name := "iron_fence" if biome["id"] in ["moor", "quarter"] else "fence"
	var quay: bool = biome["id"] == "quarter"
	var garden_fences := {}
	var balusters := []
	var piers := []
	for p in fences:
		var runs := [MapGen.FENCE, MapGen.LAMP] if quay else [MapGen.FENCE]
		var horiz: bool = MapGen.get_t(map, p.x - 1, p.y) in runs or MapGen.get_t(map, p.x + 1, p.y) in runs
		if quay and _on_quay(p):
			# Bellerive's promenade: a stone balustrade along the quay's edge, a pier wherever a run of it ends
			balusters.append(_xf(tile_pos(p), 0.0 if horiz else PI / 2.0))
			for side in [-1, 1]:
				var q: Vector2i = p + (Vector2i(side, 0) if horiz else Vector2i(0, side))
				if not MapGen.get_t(map, q.x, q.y) in runs:
					piers.append(_xf(tile_pos(p) + (Vector3(side * 0.5, 0, 0) if horiz else Vector3(0, 0, side * 0.5))))
			continue
		var style: String = map.get("fence_styles", {}).get(p, fence_name)
		var mask := 0
		var dirs := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
		for i in 4:
			var q: Vector2i = p + dirs[i]
			# a run carries on only where the ground meets level; at a cliff's edge it ends, closed, on each side
			if MapGen.get_t(map, q.x, q.y) in runs and absf(Elev.edge(map, p, dirs[i]) - Elev.edge(map, q, -dirs[i])) < 0.01:
				mask |= 1 << i
		var key := "%s:%d" % [style, mask]
		if not garden_fences.has(key):
			garden_fences[key] = {"style": style, "mask": mask, "transforms": []}
		var at := tile_pos(p)
		if FenceModels.PLINTHS.has(style) and Elev.ramp_dir(map, p) == Vector2i.ZERO:
			# a plinthed run stays level across paving and the raised grass: it stands at the grass's height everywhere,
			# its sunk foot reaching down to the paving
			at.y += Terrain.LIFT - _grass_lift(p)
		garden_fences[key]["transforms"].append(_xf(at))
	for entry in garden_fences.values():
		_multimesh(FenceModels.tile(entry["style"], entry["mask"]), entry["transforms"], null, false)
	var lx := []
	# gas lamps a head and more above the people
	var ls := VA.fit_scale("lamp", 2.8)
	for c in lamps:
		var at := Vector2i(floori(c.x), floori(c.z))
		if quay and _on_quay(at):
			# The wall continues beneath each lamp; its pier alone leaves a tile-wide gap.
			balusters.append(_xf(c))
			piers.append(_xf(c))
			c += Vector3(0, 0.87, 0)
		lx.append(_xf(c, 0.0, ls))
		var l := OmniLight3D.new()
		l.name = "StreetLampLight_%d_%d" % [at.x, at.y]
		l.light_color = Color("#ffd090")
		l.light_energy = 0.7
		l.omni_range = 3.4
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 18.0
		l.distance_fade_length = 6.0
		l.position = c + Vector3(0, 2.89 * ls, 0)
		add_child(l)
	_multimesh(VA.street_lamp(), lx)
	_multimesh(Creole.balustrade(), balusters)
	_multimesh(Creole.pier(), piers)
	var sx := []
	for c in signs:
		sx.append(_xf(_sign_pos(Vector2i(floori(c.x), floori(c.z)))))
	_multimesh(VP.signpost(), sx)
	_multimesh(VP.obstacle("rope_ladder"), ladders, null, false)
	_build_details()


# ================================================================ buildings
## Plans every house (and scenery building) as a house from the PSX pack (house_models.gd), before the trees go in:
## a house may lean a little over the hedges and trees beside its plot and further over the wood behind it, so its
## L-plan, porch or wing has room, but never over a tile anyone can walk on. Those tiles stay clear of trees.
func _plan_round_huts() -> void:
	if biome.get("style", "") != "roundwood":
		return
	for b in map["buildings"]:
		await _build_checkpoint()
		if b.get("exterior_spiral", false):
			continue
		var w := float(b["w"])
		var d := float(b["d"])
		var dx := float(b["door"].x) + 0.5 - float(b["x"]) - w / 2.0
		var face: float = d / 2.0 - load("res://scripts/gfx/island_buildings.gd").hut_face_inset(b)
		var origin := Vector2(float(b["x"]) + w / 2.0, float(b["y"]) + d / 2.0)
		var radius := minf(maxf(2.15, w * 0.45), (float(b["door"].y) + 0.84) / 2.0)
		var footprint := Rect2(dx - radius, face - radius * 2.0, radius * 2.0, radius * 2.0)
		while not _house_fits(footprint, origin, b) and radius > 1.4:
			radius -= 0.1
			footprint = Rect2(dx - radius, face - radius * 2.0, radius * 2.0, radius * 2.0)
		b["hut_radius"] = radius
		# The supplied arena is fitted at one horizontal scale around its existing door.
		if b["shop"] == "arena":
			footprint = load("res://scripts/gfx/island_buildings.gd").arena_footprint(b)

		for y in range(floori(origin.y + footprint.position.y), ceili(origin.y + footprint.end.y)):
			for x in range(floori(origin.x + footprint.position.x), ceili(origin.x + footprint.end.x)):
				if MapGen.get_t(map, x, y) in [MapGen.TREE, MapGen.BUSH]:
					house_cover[Vector2i(x, y)] = true


func _plan_houses() -> void:
	if not HouseModels.available():
		return
	var style: String = biome.get("style", "town")
	var used := {}
	for b in map["buildings"]:
		await _build_checkpoint()
		if style == "pirate_cove":
			b["cove_plan"] = CoveBuildings.plan(b)
			b["height"] = b["cove_plan"]["height"]
			continue
		var shop: bool = b["shop"] in VBld.COMMERCIAL or b["shop"] in VBld.SIGNED_HOUSES
		if not b["shop"] in ["house", "home", "decor", "cabin", "shack", "uncle"] and not shop:
			continue
		var x0: int = b["x"]
		var y0: int = b["y"]
		var w: int = b["w"]
		var d: int = b["d"]
		var room := {"left": _lean_room(x0 - 1, -1, y0, y0 + d - 1), "right": _lean_room(x0 + w, 1, y0, y0 + d - 1), "back": 0.0}
		var back := 0
		while back < 3 and _leanable_row(y0 - back - 1, x0, x0 + w - 1):
			back += 1
		room["back"] = float(back)
		# somewhere people walk not far behind it: the camera (CAM_OFFSET, behind and above whoever's there) looks over
		# the house, so it leans no further back and stands no taller than the line from the camera down to them
		var gap := _walk_gap_behind(x0, y0, w)
		var max_h := INF
		if gap < CAM_OFFSET.z + 1.0:
			room["back"] = 0.0
			b["low"] = true
			# (never lower than a one-storey house: it's those that are wanted there)
			max_h = maxf(4.6, CAM_LOOK_Y + (CAM_OFFSET.y - CAM_LOOK_Y) * (float(gap) + 0.5) / CAM_OFFSET.z)
		if style in ["roundwood", "resort"]:
			continue
		if style == "creole" or style == "frontier" and Frontier.handles(b["shop"]) or style == "adobe" and AdobeTown.handles(b["shop"]) or b.has("shut_text"):
			# Bellerive's and Dustwell's buildings are their own (creole_builder.gd, frontier_builder.gd): only whether
			# it's kept low matters here
			continue
		var o := Vector2(float(x0) + float(w) / 2.0, float(y0) + float(d) / 2.0)
		max_h = minf(max_h, float(b.get("house_max_height", INF)))
		var plan := {}
		# the house must stand only on its plot and on trees, hedges and rocks: if it would reach a path or another
		# building (leaning sideways and back at once), plan again with less room
		for attempt in 4:
			# Road cabins use the log-cabin kit; Cocoon Cove uses its own supplied kit above.
			plan = HouseModels.plan(b, "cabin" if b["shop"] in ["cabin", "shack"] else style, room, shop, used, max_h)
			if plan.is_empty() or _house_fits(plan["rect"], o, b):
				break
			room["back"] = maxf(0.0, float(room["back"]) - 1.0)
			room["left"] = minf(float(room["left"]), 0.45)
			room["right"] = minf(float(room["right"]), 0.45)
			plan = {}
		if plan.is_empty():
			continue
		b["house_plan"] = plan
		used[plan["key"]] = int(used.get(plan["key"], 0)) + 1
		# a porch's deck or a stoop lifts the tiles it covers: people step up onto it
		var pc: Dictionary = plan.get("steps", {})
		if not pc.is_empty():
			var pr: Rect2 = pc["rect"]
			# A very shallow stoop can disappear when inset; never pass a negative rect to has_point.
			var inset := minf(0.05, minf(pr.size.x, pr.size.y) * 0.5)
			var deck := pr.grow(-inset)
			for ty in range(floori(o.y + pr.position.y), ceili(o.y + pr.end.y)):
				for tx in range(floori(o.x + pr.position.x), ceili(o.x + pr.end.x)):
					var tc := Vector2(tx + 0.5, ty + 0.5) - o
					if deck.has_point(tc) and MapGen.walkable(MapGen.get_t(map, tx, ty)):
						ground_h[Vector2i(tx, ty)] = float(pc["y"])
		var r: Rect2 = plan["rect"]
		for ty in range(floori(o.y + r.position.y + 0.15), ceili(o.y + r.end.y - 0.15)):
			for tx in range(floori(o.x + r.position.x + 0.15), ceili(o.x + r.end.x - 0.15)):
				var c := MapGen.get_t(map, tx, ty)
				if c in [MapGen.TREE, MapGen.BUSH]:
					house_cover[Vector2i(tx, ty)] = true
	# Authored scenery uses the same fitted houses, with solid woodland footprints and no interactive doors.
	for entry in map.get("scenery_houses", []):
		var b: Dictionary = entry.duplicate()
		# These houses have no interior. Their door paint must never promise an entrance.
		b["locked"] = true
		b["door"] = Vector2i(int(b["x"]) + int(b["w"]) / 2, int(b["y"]) + int(b["d"]) - 1)
		b["seed"] = (map_id + String(b["name"])).hash()
		var footprint: Rect2
		var plan := {}
		if style == "pirate_cove":
			b["cove_plan"] = CoveBuildings.plan(b)
			footprint = b["cove_plan"]["rect"]
		elif style == "creole":
			b["low"] = true
			footprint = Rect2(-float(b["w"]) / 2.0, -float(b["d"]) / 2.0, float(b["w"]), float(b["d"]))
		else:
			plan = HouseModels.plan(b, b.get("style", style), {}, false)
			if plan.is_empty():
				continue
			footprint = plan["rect"]
		var origin := Vector2(float(b["x"]) + float(b["w"]) / 2.0, float(b["y"]) + float(b["d"]) / 2.0)
		b["shop"] = "decor"
		if b.get("knockable", false):
			b["door"].x = roundi(origin.x + float(b.get("cove_door_dx", 0.0)) - 0.5)
			doors[b["door"]] = b
		building_fades.append({"b": b, "scenery": true, "plan": plan, "node": null, "meshes": [], "opacity": 0.0})
		for y in range(floori(origin.y + footprint.position.y) - 1, ceili(origin.y + footprint.end.y) + 1):
			for x in range(floori(origin.x + footprint.position.x) - 1, ceili(origin.x + footprint.end.x) + 1):
				# (a garden fence round it stays: it's solid, so it must show)
				if MapGen.get_t(map, x, y) != MapGen.FENCE:
					house_cover[Vector2i(x, y)] = true


## True if a planned house (rect: local to the plot's centre o) covers only its own plot and leanable tiles.
func _house_fits(r: Rect2, o: Vector2, b: Dictionary) -> bool:
	var plot := Rect2i(int(b["x"]), int(b["y"]), int(b["w"]), int(b["d"]))
	for ty in range(floori(o.y + r.position.y + 0.15), ceili(o.y + r.end.y - 0.15)):
		for tx in range(floori(o.x + r.position.x + 0.15), ceili(o.x + r.end.x - 0.15)):
			if plot.has_point(Vector2i(tx, ty)):
				continue
			# the door row's front edge may poke a step out over the street
			if ty >= plot.end.y:
				continue
			if not _leanable(tx, ty):
				return false
	return true


## How far a house may lean sideways from column x outwards (step -1 or 1) over trees and hedges: the whole run of
## leanable columns if open country lies beyond, but only half of it if another building stands there.
func _lean_room(x: int, step: int, y0: int, y1: int) -> float:
	var n := 0
	while n < 3 and _leanable_cols(x + n * step, y0, y1):
		n += 1
	if n == 0:
		return 0.0
	var beyond := x + n * step
	var next_is_building := false
	for y in range(y0, y1 + 1):
		if MapGen.get_t(map, beyond, y) in [MapGen.BUILDING, MapGen.DOOR]:
			next_is_building = true
	return float(n) * 0.5 - 0.1 if next_is_building else float(n) - 0.3


## True if nobody can walk on any tile of column x from row y0 to y1 (trees, hedges, rocks, or off the map).
func _leanable_cols(x: int, y0: int, y1: int) -> bool:
	for y in range(y0, y1 + 1):
		if not _leanable(x, y):
			return false
	return true


func _leanable_row(y: int, x0: int, x1: int) -> bool:
	for x in range(x0, x1 + 1):
		if not _leanable(x, y):
			return false
	return true


func _leanable(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= map["w"] or y >= map["h"]:
		return true
	return MapGen.get_t(map, x, y) in [MapGen.TREE, MapGen.BUSH, MapGen.ROCK]


## How many rows behind (north of) a plot it is to the nearest outdoor tile anyone can walk on, across the plot's width
## (99 if there's none for a long way).
func _walk_gap_behind(x0: int, y0: int, w: int) -> int:
	for k in range(1, 15):
		var y := y0 - k
		if y < 0:
			return 99
		for x in range(x0, x0 + w):
			var c := MapGen.get_t(map, x, y)
			if MapGen.walkable(c) and c != MapGen.DOOR and not c in [MapGen.WATER, MapGen.BRIDGE]:
				return k - 1
	return 99


func _build_buildings() -> void:
	var style: String = biome.get("style", "town")
	for b in map["buildings"]:
		if b["shop"] != "decor":
			doors[b["door"]] = b
		if b["shop"] in VBld.COMMERCIAL and style != "pirate_cove":
			b["height"] = VBld.shop_height(style)
		building_fades.append({"b": b, "node": null, "meshes": [], "opacity": 0.0})


func _load_building(f: Dictionary) -> void:
	if is_instance_valid(f["node"]):
		return
	var b: Dictionary = f["b"]
	var style: String = biome.get("style", "town")
	var node: Node3D
	if f.get("scenery", false):
		node = CoveBuildings.build(b) if style == "pirate_cove" else (Creole.scenery(b) if style == "creole" else HouseModels.build(f["plan"]))
		node.name = b["name"]
		node.position = Vector3(float(b["x"]) + float(b["w"]) / 2.0, _lift(b["door"]), float(b["y"]) + float(b["d"]) / 2.0)
		_scenery_root.add_child(node)
	else:
		node = _building_node(b, style)
	f["node"] = node
	f["meshes"] = node.find_children("*", "GeometryInstance3D", true, false)
	f["opacity"] = 0.0
	# (textured before the arrival fade copies its materials)
	SurfaceFinish.apply(node)
	_set_building_opacity(f, 0.0)
	if b["shop"] == "skytower" and node.has_node("Bird") and not node.get_node("Bird") is BeastRig:
		bobbers.append([node.get_node("Bird"), (node.get_node("Bird") as Node3D).position.y, 1.3])
	for c in node.get_children():
		if c.has_meta("spin"):
			spinners.append(c)


func _street_mesh(name: String) -> Mesh:
	if YARD_PLANTS.has(name):
		# a desert yard's cacti (voxel_props.gd) and succulents (frontier_builder.gd yard_plant)
		var plant: Array = YARD_PLANTS[name]
		return VP.cactus(plant[1]) if plant[0] == "cactus" else Frontier.yard_plant(plant[1])
	if name == "frontier_garden_bed":
		return Frontier.garden_bed()
	if name.begins_with("adobe_"):
		# Scaraba's market: stalls, clay jars, the well (adobe_town.gd)
		return AdobeTown.prop(name)
	if name == "bench":
		# a two-seat bench: KayKit's stool stretched along its seat (tools/import/import_kaykit.gd), else the old one
		if ResourceLoader.exists(STREET_DIR + "kaykit_stool_bench.res"):
			return DetailedWood.street_bench(STREET_DIR + "kaykit_stool_bench.res")
		return VP.bench()
	if name == "planter":
		return load("res://assets/interiors/plant_tall.res") if ResourceLoader.exists("res://assets/interiors/plant_tall.res") else null
	if name in ["crate", "crate_open"]:
		# one painted crate with rounded edges, as Cocoon Cove's cargo
		return CoveDetails.crate_mesh()
	if name in HouseBuilder.KAYKIT:
		# the crates and barrels are KayKit's (tools/import/import_kaykit.gd), in that pack's own warm wood
		name = "kaykit_" + name
	if not ResourceLoader.exists(STREET_DIR + name + ".res"):
		push_warning("model missing: " + STREET_DIR + name + ".res")
		return null
	return load(STREET_DIR + name + ".res")


## Tiles anyone can reach from the town's start, walking.
func _reachable(start: Vector2i) -> Dictionary:
	var seen := {start: true}
	var stack := [start]
	while not stack.is_empty():
		var q: Vector2i = stack.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var r: Vector2i = q + d
			if not seen.has(r) and r.x >= 0 and r.y >= 0 and r.x < map["w"] and r.y < map["h"] and MapGen.walkable(MapGen.get_t(map, r.x, r.y)) 					and Elev.joined(map, q, r):
				seen[r] = true
				stack.append(r)
	return seen


func _build_street_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_id.hash() + 31
	var style: String = biome.get("style", "town")
	var city: bool = WorldDB.TOWNS.get(map_id, {}).get("size", "") in ["town", "city"]
	var start: Vector2i = map["spawns"].get("start", map["spawns"].get("center", Vector2i(map["w"] / 2, map["h"] / 2)))
	if not MapGen.walkable(MapGen.get_t(map, start.x, start.y)):
		return
	var before := _reachable(start)
	# what must stay reachable: the tile in front of every door, every exit, every person and item
	var keep := []
	for b in map["buildings"]:
		keep.append(Vector2i(b["door"]) + Vector2i(0, 1))
	for t in map["exits"]:
		keep.append(t)
	for n in map["npcs"]:
		keep.append(n["pos"])
	for it in map["items"]:
		keep.append(it["pos"])
	keep = keep.filter(func(q): return before.has(q))
	var taken := {}
	for q in keep:
		taken[q] = true
	# Authored clear lanes protect walking width as well as basic reachability.
	for clear in map.get("prop_clearance", []):
		for y in range(int(clear[1]), int(clear[1])+int(clear[3])):
			for x in range(int(clear[0]), int(clear[0])+int(clear[2])):
				taken[Vector2i(x,y)] = true
	var placed := []
	# Authored cargo shares the street furniture meshes, collision and wall-facing placement.
	for entry in map.get("street_props", []):
		var t := Vector2i(int(entry[0]), int(entry[1]))
		var span := int(STREET_WIDE.get(String(entry[2]), 1))
		var free := true
		for i in span:
			var q := t + Vector2i(i, 0)
			if taken.has(q) or not MapGen.walkable(MapGen.get_t(map, q.x, q.y)):
				free = false
		if not free:
			continue
		var previous := []
		var removed := 0
		for i in span:
			var q := t+Vector2i(i,0)
			previous.append(MapGen.get_t(map,q.x,q.y))
			removed += 1 if before.has(q) else 0
			MapGen.set_t(map,q.x,q.y,MapGen.STREET_PROP)
		# Use the procedural furniture's local proof, with its full-flood fallback.
		# Cargo must not cut off a route or leave a formerly reachable floor island.
		if span == 1 and t != start and _prop_neighbours_join(t,before):
			before.erase(t)
		else:
			var after := _reachable(start)
			if after.size() != before.size()-removed or not keep.all(func(q): return after.has(q)):
				for i in span:
					MapGen.set_t(map,t.x+i,t.y,previous[i])
				continue
			before = after
		for i in span:
			taken[t+Vector2i(i,0)] = true
		placed.append([t, Vector2i.DOWN, String(entry[2]), int(entry[3])])
	before = _reachable(start)
	for b in map["buildings"]:
		# (a yard dressed by hand, Dustwell's cottages, takes no random clutter)
		if b["shop"] in ["decor", "hideout", "temple"] or b.get("yard", false):
			continue
		await _build_checkpoint()
		var commercial: bool = b["shop"] in VBld.COMMERCIAL or b["shop"] in ["center", "electronics", "arena", "museum", "music_hall", "dojo"]
		var bx: int = b["x"]
		var by: int = b["y"]
		var bw: int = b["w"]
		var bd: int = b["d"]
		var door: Vector2i = b["door"]
		var cands := []
		var door_clearance := 2 if map_id == "caccoon" else 1
		# along the front, either side of the door's own column
		for x in range(bx, bx + bw):
			if absi(x - door.x) >= door_clearance:
				cands.append([Vector2i(x, by + bd), Vector2i(0, 1), "front"])
		# down both sides
		for y in range(by, by + bd):
			cands.append([Vector2i(bx - 1, y), Vector2i(-1, 0), "side"])
			cands.append([Vector2i(bx + bw, y), Vector2i(1, 0), "side"])
		var n_front := 0
		for c in cands:
			await _build_checkpoint()
			var t: Vector2i = c[0]
			if taken.has(t) or not MapGen.get_t(map, t.x, t.y) in [MapGen.GRASS, MapGen.PLAZA, MapGen.SAND]:
				continue
			if rng.randf() > (0.55 if c[2] == "front" else 0.35):
				continue
			if c[2] == "front" and n_front >= 2:
				continue
			# would it cut anything off?
			var was := MapGen.get_t(map, t.x, t.y)
			MapGen.set_t(map, t.x, t.y, MapGen.STREET_PROP)
			# Most props sit beside a wall: their neighbours still join within the surrounding 3x3 square.
			# Proving that locally avoids a full-map flood fill for every barrel, with the exact old fallback
			# for a possible chokepoint. Keep the same RNG calls, collision and placement decisions.
			var after: Dictionary
			var ok := t != start and _prop_neighbours_join(t, before)
			if ok:
				after = before
				after.erase(t)
			else:
				after = _reachable(start)
				ok = after.size() == before.size() - 1 if before.has(t) else after.size() == before.size()
				for q in keep:
					if not after.has(q):
						ok = false
						break
			if not ok:
				MapGen.set_t(map, t.x, t.y, was)
				continue
			before = after
			taken[t] = true
			var list: Array = STREET_SIDE if c[2] == "side" else (STREET_FRONT_SHOP if commercial else STREET_FRONT_HOUSE)
			var name: String = list[rng.randi_range(0, list.size() - 1)]
			if name == "planter" and was == MapGen.PLAZA:
				name = "barrel"
			if name == "hydrant" and not city:
				name = "trash_can"
			if c[2] == "side" and commercial and city and rng.randf() < 0.3:
				name = "dumpster"
			if style == "adobe" and name in ["trash_can", "hydrant", "dumpster", "bench"]:
				# an old adobe town's clutter: clay jars, not bins and benches
				name = "adobe_jars"
			if name == "bench" and not _claim_bench_seat(t, bx + bw, door, door_clearance, taken, keep, start, before):
				# no room along the front for a second seat: a planter instead
				name = "barrel" if was == MapGen.PLAZA else "planter"
			if name == "bench":
				before = _reachable(start)
				taken[t + Vector2i(1, 0)] = true
			placed.append([t, c[1], name])
			if c[2] == "front":
				n_front += 1
	for e in placed:
		var t: Vector2i = e[0]
		var face: Vector2i = e[1]
		var mesh := _street_mesh(e[2])
		# Cocoon Cove's own painted cargo and plank benches
		if style == "pirate_cove" and e[2] == "cove_crate":
			mesh = CoveDetails.crate_mesh()
		elif style == "pirate_cove" and e[2] == "bench":
			mesh = DetailedWood.cove_bench(CoveDetails.bench_mesh())
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var bb := mesh.get_aabb()
		# its back to the building, a little away from the wall
		mi.rotation.y = atan2(float(face.x), float(face.y)) + (rng.randf_range(-0.25, 0.25) if e[2] in ["barrel", "crate", "crate_open", "keg", "planter", "cove_crate", "cove_barrel"] else 0.0)
		if e[2] in ["cove_crate","cove_barrel"]:
			# Cargo stays square to its spare tile, without corners overhanging a clear lane.
			mi.rotation.y = 0.0
		var span := int(STREET_WIDE.get(String(e[2]), 1))
		var fit := minf(1.0, (0.92 + span - 1) / maxf(bb.size.x, bb.size.z))
		mi.scale = Vector3.ONE * fit
		mi.position = tile_pos(t) - Vector3(face.x, 0, face.y) * maxf(0.0, 0.5 - (minf(bb.size.x, bb.size.z) if span > 1 else bb.size.z) * fit / 2.0 - 0.05)
		if YARD_PLANTS.has(e[2]):
			mi.position = tile_pos(t)
			mi.rotation.y = float(posmod(t.x * 37 + t.y * 11, 8)) * TAU / 8.0
		if span > 1:
			# lengthwise along its tiles
			mi.position.x += (span - 1) / 2.0
			if bb.size.z > bb.size.x:
				mi.rotation.y += PI / 2.0
		if style == "pirate_cove" and e[2] == "cove_crate":
			mi.material_override = CoveDetails.crate_material(t.x + t.y)
		add_child(mi)
		# a second crate on top now and then
		if e[2] in ["crate", "crate_open", "cove_crate"] and (int(e[3]) > 1 if e.size() > 3 else rng.randf() < 0.4):
			var top := MeshInstance3D.new()
			top.mesh = _street_mesh("cove_crate" if e[2] == "cove_crate" else "crate")
			if style == "pirate_cove" and e[2] == "cove_crate":
				top.mesh = mesh
				top.material_override = CoveDetails.crate_material(t.x + t.y + 1)
			top.scale = mi.scale * 0.85
			top.rotation.y = mi.rotation.y + rng.randf_range(-0.6, 0.6)
			if e[2] == "cove_crate":
				top.rotation.y = 0.0
			top.position = mi.position + Vector3(0, bb.size.y * fit, 0)
			add_child(top)
	# air conditioners on the side walls of shops in bigger towns
	if city:
		var ac := _street_mesh("ac_unit")
		for b in map["buildings"]:
			# (never on a Beast Center: a temple has no machines)
			if ac == null or not (b["shop"] in VBld.COMMERCIAL or b["shop"] == "electronics") or rng.randf() < 0.4:
				continue
			for sx in [-1, 1]:
				if rng.randf() < 0.5:
					continue
				var mi2 := MeshInstance3D.new()
				mi2.mesh = ac
				mi2.rotation.y = sx * PI / 2.0
				var x: float = float(b["x"]) + (float(b["w"]) + 0.02 if sx > 0 else -0.02) - sx * 0.1
				mi2.position = Vector3(x + sx * ac.get_aabb().size.z / 2.0, _lift(b["door"]) + 1.9 + rng.randf_range(0, 2.4), float(b["y"]) + float(b["d"]) * rng.randf_range(0.3, 0.7))
				add_child(mi2)


## A bench takes the front tile east of `t` too (it seats two): that tile must be free open ground along the same front
## (east of it the building ends at `end_x`), clear of the door's column, and leave every street, door and way out
## reachable. Claims it (a street prop tile) when it can.
func _claim_bench_seat(t: Vector2i, end_x: int, door: Vector2i, door_clearance: int, taken: Dictionary, keep: Array,
		start: Vector2i, reach: Dictionary) -> bool:
	var q := t + Vector2i(1, 0)
	if q.x >= end_x or absi(q.x - door.x) < door_clearance or taken.has(q) or q == start:
		return false
	var was := MapGen.get_t(map, q.x, q.y)
	if not was in [MapGen.GRASS, MapGen.PLAZA, MapGen.SAND] or not Elev.joined(map, t, q):
		return false
	MapGen.set_t(map, q.x, q.y, MapGen.STREET_PROP)
	var after := _reachable(start)
	var lost := after.size() != reach.size() - (1 if reach.has(q) else 0)
	for k in keep:
		if lost or not after.has(k):
			MapGen.set_t(map, q.x, q.y, was)
			return false
	taken[q] = true
	return true


## Builds and places one building; a locked door gets painted differently.
## Removing t cannot split the reachable area if all of its connected neighbours still join without it.
## Only claim the cheap proof inside a 3x3 patch; narrow passages use the full flood fill above.
func _prop_neighbours_join(t: Vector2i, reachable: Dictionary) -> bool:
	if not reachable.has(t):
		return true
	var neighbours: Array[Vector2i] = []
	for d in FOUR_WAYS:
		var q: Vector2i = t + d
		if reachable.has(q) and Elev.joined(map, t, q):
			neighbours.append(q)
	if neighbours.size() <= 1:
		return true
	var seen := {neighbours[0]: true}
	var pending: Array[Vector2i] = [neighbours[0]]
	while not pending.is_empty():
		var p: Vector2i = pending.pop_back()
		for d in FOUR_WAYS:
			var q: Vector2i = p + d
			if q == t or absi(q.x - t.x) > 1 or absi(q.y - t.y) > 1 or seen.has(q):
				continue
			if reachable.has(q) and Elev.joined(map, p, q):
				seen[q] = true
				pending.append(q)
	for q in neighbours:
		if not seen.has(q):
			return false
	return true


func _building_node(b: Dictionary, style: String) -> Node3D:
	var node: Node3D
	if b["shop"] == "decor":
		node = _decor_building(b, style)
	else:
		b["locked"] = Places.door_locked(b)
		if b["shop"] == "center":
			# every town's Beast Center is the same little temple (beast_temple.gd); its step reaches down to the ground
			# in front of its raised doorstep
			b["step_drop"] = _lift(b["door"]) - _lift(b["door"] + Vector2i(0, 1))
			node = BeastTemple.build(b)
		elif b["shop"] == "kennel":
			# the roads' kennel barns look the same everywhere, but for a region's paint (barn_builder.gd)
			node = BarnBuilder.build(b, String(biome.get("id", "coast")))
		elif b.get("castle", false) or b.get("jackal_base", false):
			# Scaraba's castle museum and the Jackals' yard (castle_exterior.gd)
			node = CastleExterior.build(b)
		elif style == "creole" and not b["shop"] in ["center", "fishery"]:
			node = Creole.build(b)
		elif style == "frontier" and Frontier.handles(b["shop"]):
			node = Frontier.build(b)
		elif style == "adobe" and AdobeTown.handles(b["shop"]):
			# Scaraba's flat-roofed mud-brick houses and shops (adobe_town.gd)
			node = AdobeTown.build(b)
		elif style == "frontier":
			node = VBld.build(b, "western")
		else:
			node = VBld.build(b, style)
	# (a building stands on one level: its door's, see tools/check_maps.gd)
	node.position = Vector3(float(b["x"]) + float(b["w"]) / 2.0, _lift(b["door"]), float(b["y"]) + float(b["d"]) / 2.0)
	_scenery_root.add_child(node)
	return node


## Rebuilds any building whose door was unlocked since the map was built (the cathedral, once its guard falls).
func refresh_locks() -> void:
	if interior:
		return
	var style: String = biome.get("style", "town")
	for f in building_fades:
		var b: Dictionary = f["b"]
		if b["shop"] == "decor" or Places.door_locked(b) == bool(b.get("locked", false)):
			continue
		if not is_instance_valid(f["node"]):
			continue
		(f["node"] as Node3D).queue_free()
		var node := _building_node(b, style)
		f["node"] = node
		f["meshes"] = node.find_children("*", "GeometryInstance3D", true, false)
		f.erase("fade_materials")
		f["opacity"] = 1.0


## Scenery houses nobody lives in: built like every other house in the town's style.
func _decor_building(b: Dictionary, style: String) -> Node3D:
	var bb := b.duplicate()
	bb["shop"] = "house"
	if style == "creole":
		return Creole.build(bb)
	if style == "frontier":
		return Frontier.build(b.merged({"shop": "decor"}))
	if style == "adobe":
		return AdobeTown.build(b.merged({"shop": "decor"}))
	return VBld.build(bb, style)


## The town's red payphone by the square (map "payphone", see map_loader.gd _add_payphone), facing the camera so its
## red face is what you see.
func _build_payphone() -> void:
	if not map.has("payphone"):
		return
	var mi := MeshInstance3D.new()
	VP.fit_phone(mi, true)
	mi.position = tile_pos(map["payphone"])
	add_child(mi)


func _build_statue() -> void:
	var st: Dictionary = map["statue"]
	if st.is_empty():
		return
	var p: Vector2i = st["pos"]
	var center := Vector3(p.x + 1.0, _lift(p), p.y + 1.0)
	var k := VBld.Kit.new()
	k.soft = true
	k.box("stone", Vector3(0, 0.3, 0), Vector3(1.8, 0.6, 1.8), Color("#c8c0b0"))
	k.box("stone", Vector3(0, 0.65, 0), Vector3(1.5, 0.1, 1.5), Color("#e8c060"))
	var ped := MeshInstance3D.new()
	ped.mesh = k.mesh()
	ped.position = center
	add_child(ped)
	var genes := RaceDB.genes(int(st["race"]))
	# cast in the town's metal (WorldDB.statue_metal), all one shining colour (a new beast standing still in it)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = STATUE_METALS[WorldDB.statue_metal(map_id)]
	metal.metallic = 0.85
	metal.roughness = 0.32
	metal.metallic_specular = 0.7
	var mi: Node3D = BeastModel.rig(genes, 1.5)
	if mi != null:
		# (a winged mascot stands on its pedestal, as it rests in the plaza)
		(mi as BeastRig).perch()
		BeastModel.cast(mi, metal)
	else:
		var m := MeshInstance3D.new()
		m.mesh = VB.mesh(genes)
		m.scale = Vector3(1.5, 1.5, 1.5)
		m.material_override = metal
		mi = m
	mi.rotation.y = -PI / 2.0 + 0.4
	mi.position = center + Vector3(0, 0.7, 0)
	add_child(mi)


func _build_obstacles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_id.hash() + 3
	for p in map["obstacles"]:
		var grp: Dictionary = map["obstacles"][p]
		var kind: String = grp["kind"]
		if kind == "broken_bridge":
			continue
		if kind == "fog":
			if p != grp["tiles"][0]:
				continue
			var placements := []
			for tile: Vector2i in grp["tiles"]:
				placements.append(_xf(tile_pos(tile)))
			var fog := FieldMist.build(placements)
			add_child(fog)
			obstacle_nodes[p] = fog
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = VP.obstacle(kind, rng.randi_range(0, 1))
		mi.position = tile_pos(p) + (Vector3(0, -1.6, 0) if kind == "chasm" else (Vector3(0, -0.13, 0) if kind == "broken_bridge" else Vector3.ZERO))
		if kind == "rope_cliff":
			mi.transform = _on_slope(p, 0.035)
		if kind in ["boulder", "driftwood", "sand"]:
			mi.rotation.y = _voxel_rot(rng)
		if kind == "dust":
			spinners.append(mi)
		add_child(mi)
		obstacle_nodes[p] = mi
	_build_log_bridges()
	# a crowd gate is people standing in the way (Story places them), not a barrier
	if map.get("gate", {}).get("crowd", false):
		return
	for p in map.get("gate_tiles", []):
		var g := MeshInstance3D.new()
		g.mesh = VP.obstacle("gate")
		g.position = tile_pos(p)
		add_child(g)
		obstacle_nodes[p] = g


func _build_log_bridges() -> void:
	# mended: the finished footbridge, its logs under the deck
	for tiles in map.get("log_bridges", []):
		_lay_logs(tiles, _logs_needed(), "", true)
	var seen := {}
	for p in map["obstacles"]:
		var grp: Dictionary = map["obstacles"][p]
		if grp["kind"] == "broken_bridge" and not seen.has(grp["flag"]):
			seen[grp["flag"]] = true
			_lay_logs(grp["tiles"], int(GameState.flags.get(grp["flag"] + "_logs", 0)), grp["flag"])


func _logs_needed() -> int:
	return int(WorldDB.OBSTACLES["n"].get("need", 5))


func _bridge_rect(tiles: Array) -> Rect2i:
	var r := Rect2i(tiles[0], Vector2i.ONE)
	for q in tiles:
		r = r.expand(q).expand(q + Vector2i.ONE)
	return r


## Log `i`: logs span the creek in the direction you cross it and lie side by side. Returns [transform, length].
func _log_slot(tiles: Array, i: int) -> Array:
	var r := _bridge_rect(tiles)
	var n := _logs_needed()
	var y := -0.38
	if MapGen.get_t(map, r.position.x - 1, r.position.y) != MapGen.WATER:
		# crossed east-west: each log runs along x
		var step := float(r.size.y) / n
		return [Transform3D(Basis.IDENTITY, Vector3(r.position.x + r.size.x / 2.0, y, r.position.y + step * (i + 0.5))), r.size.x * 16 + 2]
	var step2 := float(r.size.x) / n
	return [Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(r.position.x + step2 * (i + 0.5), y, r.position.y + r.size.y / 2.0)), r.size.y * 16 + 2]


func _lay_logs(tiles: Array, placed: int, key: String, mended := false) -> void:
	var holder := Node3D.new()
	holder.position.y = _lift(tiles[0])
	add_child(holder)
	if key != "":
		_log_bridge_nodes[key] = holder
	if mended:
		holder.add_child(_footbridge(tiles))
	else:
		# a stout post at each corner of the old bridge
		var r := _bridge_rect(tiles)
		var k := VBld.Kit.new()
		for cx in [r.position.x, r.end.x]:
			for cz in [r.position.y, r.end.y]:
				k.box("color", Vector3(cx, 0.0, cz), Vector3(0.22, 0.9, 0.22), Color("#5a3c22"))
		var posts := MeshInstance3D.new()
		posts.mesh = k.mesh()
		posts.name = "Posts"
		holder.add_child(posts)
	for i in mini(placed, _logs_needed()):
		var slot := _log_slot(tiles, i)
		var lg := MeshInstance3D.new()
		lg.mesh = VP.log_mesh(int(slot[1]), 3.4)
		lg.transform = slot[0]
		holder.add_child(lg)


## The mended footbridge: plank decking across the creek, level with the banks and running a little onto each, on
## two beams (the logs lie under it), with a railing of posts, a top rail and a middle rail along each side.
func _footbridge(tiles: Array) -> MeshInstance3D:
	var r := _bridge_rect(tiles)
	var along_x := MapGen.get_t(map, r.position.x - 1, r.position.y) != MapGen.WATER
	# in the bridge's own terms: a runs across the creek, b across the deck
	var len_a := float(r.size.x if along_x else r.size.y) + 0.6
	var wid := float(r.size.y if along_x else r.size.x) - 0.06
	var mid := Vector3(r.position.x + r.size.x / 2.0, 0.0, r.position.y + r.size.y / 2.0)
	var at := func(a: float, y: float, b: float) -> Vector3:
		return mid + (Vector3(a, y, b) if along_x else Vector3(b, y, a))
	var size := func(sa: float, sy: float, sb: float) -> Vector3:
		return Vector3(sa, sy, sb) if along_x else Vector3(sb, sy, sa)
	var k := VBld.Kit.new()
	var wood := Color("#a07a4c")
	var dark := Color("#6a4a2a")
	for b in [-wid / 2.0 + 0.16, wid / 2.0 - 0.16]:
		k.box("color", at.call(0.0, -0.1, b), size.call(len_a, 0.14, 0.18), dark, true)
	var n := int(len_a / 0.24)
	for i in n:
		var a := -len_a / 2.0 + (i + 0.5) * len_a / n
		k.box("color", at.call(a, 0.0, 0.0), size.call(len_a / n - 0.03, 0.07, wid), wood if i % 3 != 1 else wood.darkened(0.12), true)
	for b in [-wid / 2.0 + 0.05, wid / 2.0 - 0.05]:
		var posts := maxi(3, int(len_a) + 1)
		for i in posts:
			var a := -len_a / 2.0 + 0.08 + i * (len_a - 0.16) / (posts - 1)
			k.box("color", at.call(a, 0.34, b), size.call(0.1, 0.7, 0.1), dark)
		k.box("color", at.call(0.0, 0.68, b), size.call(len_a - 0.04, 0.07, 0.09), wood)
		k.box("color", at.call(0.0, 0.4, b), size.call(len_a - 0.08, 0.05, 0.06), wood.darkened(0.15))
	var mi := MeshInstance3D.new()
	mi.mesh = k.mesh()
	mi.name = "Footbridge"
	return mi


## The last log in: the old posts give way to the finished footbridge, dropped onto the logs.
func finish_footbridge(grp: Dictionary) -> void:
	var holder: Node3D = _log_bridge_nodes.get(grp["flag"], null)
	if holder == null:
		return
	var posts := holder.get_node_or_null("Posts")
	if posts != null:
		posts.queue_free()
	var fb := _footbridge(grp["tiles"])
	holder.add_child(fb)
	fb.position.y = 0.9
	var tw := create_tween()
	tw.tween_property(fb, "position:y", 0.0, 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## Drops log number `placed` into its place with a bounce.
func place_bridge_log(grp: Dictionary, placed: int) -> void:
	var holder: Node3D = _log_bridge_nodes.get(grp["flag"], null)
	if holder == null:
		return
	var slot := _log_slot(grp["tiles"], placed - 1)
	var lg := MeshInstance3D.new()
	lg.mesh = VP.log_mesh(int(slot[1]), 3.4)
	lg.transform = slot[0]
	lg.position.y += 1.6
	holder.add_child(lg)
	var tw := create_tween()
	tw.tween_property(lg, "position:y", (slot[0] as Transform3D).origin.y, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await tw.finished


func _build_pushables() -> void:
	for p in map.get("pushables", {}):
		var info: Dictionary = map["pushables"][p]
		var mi := MeshInstance3D.new()
		mi.mesh = VP.obstacle("boulder" if info["kind"] == "boulder" else "ice_block")
		mi.position = tile_pos(p)
		add_child(mi)
		info["node"] = mi
		pushables[p] = info


## True if a block can be pushed from `from` onto its neighbour `q`.
func _push_free(q: Vector2i, from: Vector2i) -> bool:
	if q.x < 1 or q.y < 1 or q.x >= map["w"] - 1 or q.y >= map["h"] - 1:
		return false
	if not MapGen.walkable(MapGen.get_t(map, q.x, q.y)) or not Elev.joined(map, from, q):
		return false
	return not (npcs.has(q) or items.has(q) or opened_chests.has(q) or shards.has(q) or pushables.has(q) or map["exits"].has(q) or q == player_pos or _beast_at(q) != null)


## Pushes the block at `at` one tile along `d` (ice slides until it hits something). Returns true if it moved.
func _push(at: Vector2i, d: Vector2i) -> bool:
	var info: Dictionary = pushables[at]
	var dest := at + d
	if not _push_free(dest, at):
		return false
	var ice: bool = info["kind"] == "ice"
	if ice:
		while _push_free(dest + d, dest):
			dest += d
	pushables.erase(at)
	pushables[dest] = info
	var node: Node3D = info["node"]
	var tiles := (dest - at).length()
	var tw := create_tween()
	tw.tween_property(node, "position", tile_pos(dest), 0.22 if not ice else 0.09 * tiles + 0.08).set_trans(Tween.TRANS_SINE if not ice else Tween.TRANS_LINEAR)
	Sfx.play("smash" if not ice else "ice", 0.1)
	return true


## A solved push puzzle: remember where the blocks ended up.
func _check_puzzle_solved() -> void:
	var exit_p = map.get("anchors", {}).get("puzzle_exit", null)
	if exit_p == null or player_pos != exit_p or GameState.flag("puzzle_" + map_id):
		return
	GameState.set_flag("puzzle_" + map_id)
	var arr := []
	for q in pushables:
		arr.append([q.x, q.y, pushables[q]["kind"]])
	GameState.set_flag("pushed_" + map_id, arr)
	Sfx.play("levelup")
	UI.toast("You cleared a way through!", "pin")


## Removes an obstacle group after a beast clears it.
func clear_obstacle(grp: Dictionary) -> void:
	var info: Dictionary = WorldDB.OBSTACLES[grp["char"]]
	for q in grp["tiles"]:
		map["obstacles"].erase(q)
		MapGen.set_t(map, q.x, q.y, MapLoader.CLEAR_TO.get(info["clear"], MapGen.PATH))
		if obstacle_nodes.has(q):
			var n: Node3D = obstacle_nodes[q]
			obstacle_nodes.erase(q)
			var tw := create_tween()
			tw.tween_property(n, "scale", Vector3(0.05, 0.05, 0.05), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			tw.tween_callback(n.queue_free)
		if grp["kind"] == "broken_bridge":
			pass
		elif info["clear"] == "bridge":
			var br := MeshInstance3D.new()
			br.mesh = VP.obstacle("bridge")
			br.position = tile_pos(q) + Vector3(0, -0.12, 0)
			add_child(br)
		elif info["clear"] == "rope":
			var lad := MeshInstance3D.new()
			lad.mesh = VP.obstacle("rope_ladder")
			lad.transform = _on_slope(q, 0.01)
			var full := lad.scale
			lad.scale = Vector3(full.x, full.y, full.z * 0.05)
			add_child(lad)
			var tw2 := create_tween()
			tw2.tween_property(lad, "scale", full, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
