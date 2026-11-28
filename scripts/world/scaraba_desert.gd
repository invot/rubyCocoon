extends RefCounted
## The continuous desert's map data and navigation. World coordinates survive
## chunk changes, doors, battles and saves.
const Old = preload("res://scripts/world/desert_layout.gd")
const SIZE := Vector2i(112, 128)
const SOUTH := Vector2i(52, SIZE.y - 1)
const NORTH := Vector2i(62, 0)
const STAR := Vector2i(52, 99)
const TEMPLE := Vector2i(42, 27)
const SHOP := Vector2i(54, 71)
const COIN_MACHINE := SOUTH + Vector2i(15, -5)
const COIN_PERFORMERS := [COIN_MACHINE + Vector2i(1, -1), COIN_MACHINE + Vector2i(3, -1), COIN_MACHINE + Vector2i(5, -1)]
const COIN_CLEARING := Rect2i(COIN_MACHINE + Vector2i(-2, -3), Vector2i(10, 7))
const COIN_APPROACH := Rect2i(SOUTH + Vector2i(1, -4), Vector2i(COIN_MACHINE.x - SOUTH.x, 2))
const HIDEOUT := Vector2i(94, 100)
const DIAMOND := Vector2i(31, 108)
const PUZZLE_AREA := Rect2i(44, 91, 17, 17)
const TEMPLE_AREA := Rect2i(47, 28, 22, 22)
const SOLVED := "desert_star_open"
const ENTRY := "desert_entry"
const PROGRESS := "desert_path_progress"
const ROUTE := [
	SOUTH, Vector2i(52, 96), Vector2i(70, 96), Vector2i(70, 76),
	Vector2i(34, 76), Vector2i(34, 59), Vector2i(59, 59), Vector2i(59, 50),
	Vector2i(86, 50), Vector2i(86, 25), Vector2i(62, 25), NORTH,
]
const OASES := [
	Vector2i(31, 105), Vector2i(20, 45), Vector2i(93, 78),
	Vector2i(81, 112), Vector2i(29, 21), Vector2i(99, 34), Vector2i(14, 91),
]
const LANDMARKS := [Vector2i(78, 104), Vector2i(24, 87), Vector2i(10, 55)]
const MESAS := [
	[Vector2(40, 118), Vector2(7, 6)], [Vector2(65, 112), Vector2(8, 9)],
	[Vector2(22, 101), Vector2(7, 5)], [Vector2(81, 89), Vector2(7, 6)],
	[Vector2(61, 87), Vector2(5, 6)], [Vector2(76, 66), Vector2(9, 7)],
	[Vector2(45, 66), Vector2(8, 4)], [Vector2(27, 57), Vector2(5, 8)],
	[Vector2(72, 57), Vector2(7, 4)], [Vector2(96, 47), Vector2(7, 8)],
	[Vector2(71, 38), Vector2(5, 7)], [Vector2(77, 19), Vector2(7, 5)],
	[Vector2(53, 14), Vector2(6, 8)], [Vector2(40, 12), Vector2(5, 4)],
]
const TRAIL_DEPTH := 0.17
const TRAIL_RESOLUTION := 4
static var _trail_profile: Image
static var _trail_texture: ImageTexture


static func open(flags: Dictionary) -> bool:
	return bool(flags.get(SOLVED, false)) or bool(flags.get("desert_crossed", false)) or bool(flags.get("met_sheriff", false))


static func platform(i: int) -> Vector2i:
	return STAR + Old.STAR_POINTS[i + 1] * 2


static func source() -> Dictionary:
	var rows := []
	var heights := []
	for y in SIZE.y:
		rows.append("_".repeat(SIZE.x))
		heights.append("0".repeat(SIZE.x))
	for near in [NORTH, SOUTH]:
		for dx in range(-1, 2):
			_write(rows, near + Vector2i(dx, 0), ",")
	for pool: Vector2i in OASES:
		for dy in range(-1, 2):
			_write(rows, pool + Vector2i(-2, dy), "~~~~~" if dy == 0 else "_~~~_")
		_write(rows, pool + Vector2i(2, -2), "T")
	_write(rows, DIAMOND, "1")
	_write(rows, SOUTH + Vector2i(2, -8), "+")
	for dy in 4:
		_write(rows, SHOP + Vector2i(0, dy), "AAAAA")
	for dy in 3:
		_write(rows, HIDEOUT + Vector2i(0, dy), "JJJJ")

	# Keep Valkoog's existing terraces and entrance aligned with its interior.
	var temple: Dictionary = Old.Sections.SECTIONS["valkoog"]
	for y in range(2, 19):
		_write(rows, TEMPLE + Vector2i(6, y), String(temple["rows"][y]).substr(6, 20).replace(".", "_"))
		_write(heights, TEMPLE + Vector2i(6, y), String(temple["heights"][y]).substr(6, 20))
	_shape_mesas(rows, heights)
	_bevel_mesas(rows, heights)
	var dry_grass := _plant_verges(rows, heights)
	return {"rows": rows, "heights": heights, "anchors": {"1": "chest:desert_diamond#0"},
		"desert_dry_grass": dry_grass,
		"palm_groves": OASES.map(func(p: Vector2i): return [p.x - 2, p.y - 2, 5, 3]),
		"signs": ["Mesa Trail lies behind you. Straight ahead, five stones keep the way to Scaraba."],
		"building_order": [[TEMPLE.x + 13, TEMPLE.y + 2], [HIDEOUT.x, HIDEOUT.y], [SHOP.x, SHOP.y]],
		"building_looks": {"2": {"name": "Dune Supply Stop", "paint": "ochre"}},
	}


static func _shape_mesas(rows: Array, heights: Array) -> void:
	for mesa in MESAS:
		var center: Vector2 = mesa[0]
		var radius: Vector2 = mesa[1]
		for y in range(floori(center.y - radius.y - 1), ceili(center.y + radius.y + 1)):
			for x in range(floori(center.x - radius.x - 1), ceili(center.x + radius.x + 1)):
				var p := Vector2i(x, y)
				if rows[y][x] != "_" or heights[y][x] != "0" or COIN_CLEARING.has_point(p) or not _open_sand(p) or _route_distance(Vector2(p)) < 4.0:
					continue
				var offset := (Vector2(p) - center) / radius
				var edge := offset.length() + sin(offset.angle() * 3.0 + center.x) * 0.13 + cos(offset.angle() * 5.0) * 0.09
				if edge < 0.99:
					_write(rows, p, "#")
					_write(heights, p, "3" if edge < 0.43 else ("2" if edge < 0.74 else "1"))


static func _plant_verges(rows: Array, heights: Array) -> Array[Vector2i]:
	var grass: Array[Vector2i] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 342073
	for y in range(4, SIZE.y - 4):
		for x in range(4, SIZE.x - 4):
			if rows[y][x] != "_" or heights[y][x] != "0":
				continue
			var p := Vector2i(x, y)
			if not _open_sand(p) or OASES.any(func(pool: Vector2i): return p.distance_squared_to(pool) < 25):
				continue
			var a := rng.randf()
			if a > 0.16 or COIN_CLEARING.has_point(p):
				continue
			var distance := _route_distance(Vector2(p))
			if distance < 2.6:
				continue
			if a < 0.018 and (distance < 9.0 or a < 0.007):
				if not COIN_APPROACH.has_point(p):
					_write(rows, p, "T")
			elif a < (0.16 if distance < 9.0 else 0.055):
				grass.append(p)
	return grass


static func _bevel_mesas(rows: Array, heights: Array) -> void:
	# Cut exposed rock corners only where two equal steps meet. Keeping neighboring
	# sides intact lets Elevation resolve each half without guessing its level.
	for y in range(1, SIZE.y - 1):
		for x in range(1, SIZE.x - 1):
			if rows[y][x] != "#" or not heights[y][x].is_valid_int():
				continue
			var p := Vector2i(x, y)
			var level := int(heights[y][x])
			for a in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
				var b := Vector2i(-a.y, a.x)
				if heights[y + a.y][x + a.x] != str(level - 1) or heights[y + b.y][x + b.x] != str(level - 1):
					continue
				if heights[y - a.y][x - a.x] != str(level) or heights[y - b.y][x - b.x] != str(level):
					continue
				var corner: Vector2i = p + a + b
				if heights[corner.y][corner.x] == str(level - 1):
					_write(heights, p, "/" if (a.x + b.x) == (a.y + b.y) else "\\")
					break


static func _open_sand(p: Vector2i) -> bool:
	return not (PUZZLE_AREA.has_point(p) or TEMPLE_AREA.grow(3).has_point(p)
		or Rect2i(TEMPLE + Vector2i(3, 0), Vector2i(27, 24)).has_point(p)
		or Rect2i(SHOP - Vector2i(2, 2), Vector2i(16, 9)).has_point(p)
		or Rect2i(HIDEOUT - Vector2i(2, 2), Vector2i(8, 8)).has_point(p)
		or LANDMARKS.any(func(sight: Vector2i): return p.distance_squared_to(sight) < 16))


static func _route_distance(p: Vector2) -> float:
	var distance := INF
	for i in range(1, ROUTE.size()):
		var nearest := Geometry2D.get_closest_point_to_segment(p, Vector2(ROUTE[i - 1]), Vector2(ROUTE[i]))
		distance = minf(distance, p.distance_squared_to(nearest))
	return sqrt(distance)


static func trail_texture() -> ImageTexture:
	if _trail_texture != null:
		return _trail_texture
	_trail_profile = Image.create(SIZE.x * TRAIL_RESOLUTION, SIZE.y * TRAIL_RESOLUTION, false, Image.FORMAT_RG8)
	var noise := FastNoiseLite.new()
	noise.seed = 6810
	noise.frequency = 0.48
	for i in range(1, ROUTE.size()):
		var start := Vector2(ROUTE[i - 1]) + Vector2(0.5, 0.5)
		var end := Vector2(ROUTE[i]) + Vector2(0.5, 0.5)
		var first := Vector2i((start.min(end) - Vector2(3, 3)) * TRAIL_RESOLUTION).max(Vector2i.ZERO)
		var last := Vector2i((start.max(end) + Vector2(3, 3)) * TRAIL_RESOLUTION).min(SIZE * TRAIL_RESOLUTION)
		for y in range(first.y, last.y):
			for x in range(first.x, last.x):
				var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / TRAIL_RESOLUTION
				var distance := p.distance_to(Geometry2D.get_closest_point_to_segment(p, start, end))
				distance += noise.get_noise_2dv(p) * 0.55
				var color := _trail_profile.get_pixel(x, y)
				var tint := 1.0 - smoothstep(1.1, 2.3, distance)
				# Feather the dip out under the stone platforms so they stay seated.
				var clears_star := smoothstep(3.5, 7.0, p.distance_to(Vector2(STAR) + Vector2(0.5, 0.5)))
				var depth := (1.0 - smoothstep(0.25, 2.2, distance)) * clears_star
				_trail_profile.set_pixel(x, y, Color(maxf(color.r, tint), maxf(color.g, depth), 0))
	_trail_texture = ImageTexture.create_from_image(_trail_profile)
	return _trail_texture


static func trail_floor(tile: Vector2i) -> float:
	if not Rect2i(Vector2i.ZERO, SIZE).has_point(tile):
		return 0.0
	var p := tile * TRAIL_RESOLUTION + Vector2i.ONE
	# Tile centers lie midway between four texels, as in the terrain shader.
	var depth := (_trail_profile.get_pixelv(p).g + _trail_profile.get_pixelv(p + Vector2i.RIGHT).g
		+ _trail_profile.get_pixelv(p + Vector2i.DOWN).g + _trail_profile.get_pixelv(p + Vector2i.ONE).g) * 0.25
	return -TRAIL_DEPTH * depth


static func finish_map(map: Dictionary, flags: Dictionary) -> void:
	map["streamed_desert"] = true
	map["desert_trail_open"] = open(flags)
	map["puzzle_area"] = PUZZLE_AREA
	map["valkoog_origin"] = TEMPLE
	map["desert_haze"] = not bool(flags.get("guardian_air", false))
	map["spawns"].merge({"start": TEMPLE + Vector2i(16, 20), "south": SOUTH + Vector2i(0, -4),
		"north": NORTH + Vector2i(0, 3)}, true)
	for y in SIZE.y:
		for x in SIZE.x:
			if x != 0 and x != SIZE.x - 1 and y != 0 and y != SIZE.y - 1:
				continue
			var p := Vector2i(x, y)
			if map["exits"].has(p) and absi(x - (NORTH.x if y == 0 else SOUTH.x)) <= 1:
				map["exits"][p]["desert_gate"] = "north" if y == 0 else "south"
			else:
				map["exits"][p] = {"to": "route4", "spawn": "north", "desert_edge": true}
	# The sights and the ambush use the same local offsets as the old approach.
	var temple: Dictionary = Old.Sections.SECTIONS["valkoog"]
	map["desert_sights"] = [
		{"kind": "reeds", "at": [20, 47]},
		{"kind": "spring", "at": [93, 80]},
		{"kind": "hot_spring", "at": [29, 23]},
		{"kind": "cactus", "at": [78, 104]},
		{"kind": "shrine", "at": [24, 87]},
		{"kind": "statue", "beast": "owl", "at": [8, 55]},
		{"kind": "statue", "beast": "snake", "at": [10, 55]},
		{"kind": "statue", "beast": "cat", "at": [12, 55]},
	]
	for sight in temple["sights"]:
		var at := TEMPLE + Vector2i(sight["at"][0], sight["at"][1])
		map["desert_sights"].append(sight.merged({"at": [at.x, at.y]}, true))
	if bool(flags.get("guardian_air", false)):
		map["desert_sights"].append({"kind": "conduit", "at": [TEMPLE.x + 21, TEMPLE.y + 14]})
	map["desert_pyramid"] = {"anchor": [TEMPLE.x + 15, TEMPLE.y + 3],
		"rect": [TEMPLE.x + 6, TEMPLE.y + 2, 20, 17]}


static func _write(rows: Array, p: Vector2i, value: String) -> void:
	var row: String = rows[p.y]
	rows[p.y] = row.substr(0, p.x) + value + row.substr(p.x + value.length())


static func route_from(entry: String) -> Array:
	var points := ROUTE.duplicate()
	if entry == "sundown":
		points.reverse()
	return points


static func advance(p: Vector2i, points: Array, progress: int) -> int:
	if p.distance_to(points[0]) <= 6.0:
		return 1
	if points[0] == SOUTH and p.distance_to(points[1]) <= 3.0:
		return 2
	if progress <= 0 or progress >= points.size():
		return progress
	var next: Vector2i = points[progress]
	var last: Vector2i = points[progress - 1]
	if p.distance_to(next) <= (1.5 if progress == points.size() - 1 else 3.0):
		return progress + 1
	if TEMPLE_AREA.has_point(p):
		return progress
	var nearest := Geometry2D.get_closest_point_to_segment(Vector2(p), Vector2(last), Vector2(next))
	return progress if Vector2(p).distance_to(nearest) <= 7.0 else 0


## An older save used local coordinates inside the section it last occupied.
static func migrate(flags: Dictionary, map_id: String, pos: Vector2i) -> Dictionary:
	if not flags.has(Old.KEY):
		return {"map": map_id, "pos": pos}
	var state: Dictionary = Old.state(flags)
	flags.erase(Old.KEY)
	# The hideout's crystal shard was keyed to the old shared building index.
	if bool(flags.get("shard_route5#0_0", false)):
		flags["shard_route5#1_0"] = true
	if map_id.get_slice("#", 0) != "route5":
		return {"map": map_id, "pos": pos}
	var section := Old.current(state)
	flags[ENTRY] = Old.return_to(state)
	if map_id.begins_with("route5#"):
		if section == "opening":
			map_id = map_id.replace("route5#0", "route5#1")
		return {"map": map_id, "pos": pos}
	if section == "valkoog":
		pos += TEMPLE
	else:
		pos = NORTH + Vector2i(0, 3) if flags[ENTRY] == "sundown" else SOUTH + Vector2i(0, -4)
	return {"map": map_id, "pos": pos}
