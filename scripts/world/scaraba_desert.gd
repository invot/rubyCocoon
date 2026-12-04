extends RefCounted
## The Scaraba Desert (route5): one large map whose world coordinates survive doors, battles and saves, laid out as a
## GRID of 32x32 sections. Most sections are open dunes: one of desert_tiles.gd's few saved tiles, laid in one of eight
## orientations. The set pieces (POIS) each have a section of their own, with at least one open section between any
## two, so the desert is mostly a long walk over blank sand. terrain_stream.gd builds each section's ground and scatter
## only while the hero is near it, and every section that lays the same tile the same way shares its meshes.
##
## A pale trail always runs from the Mesa Trail gate past Bever's Cliff Cave and the Dune Supply Stop to the five
## plates, and stops there. Once the plates are pressed (SOLVED) it runs on north to Scaraba's gate. (Valkoog, the air
## temple, is not out in the dunes at all: it stands on a map of its own west of the town, scripts/world/valkoog_road.gd,
## laid from this map's old valkoog section.)
const Old = preload("res://scripts/world/desert_layout.gd")
const Tiles = preload("res://scripts/data/maps/desert_tiles.gd")
const SECTION := 32
const GRID := Vector2i(7, 9)
const SIZE := Vector2i(224, 288)
const SOUTH := Vector2i(144, 287)
const NORTH := Vector2i(112, 0)
const STAR := Vector2i(144, 141)
## The carved clue tablet beside the end of the trail.
const STAR_TABLET := STAR + Vector2i(7, 7)
## Where Valkoog stood while it was out in the dunes. The temple is on its own map now (valkoog_road.gd); this only
## keeps its building's slot in the desert's saved order (route5#0), so the others keep route5#1 to route5#3.
const TEMPLE := Vector2i(32, 35)
const SHOP := Vector2i(110, 201)
const HIDEOUT := Vector2i(206, 141)
const BEVER_CAVE := Vector2i(83, 271)
## Scaraba's south wall along the desert's north edge once the trail runs to it (open): its end tiles, and the two
## tiles of its gateway, where the trail goes through to the town (adobe_town.gd town_front).
const TOWN_SPAN := Vector2i(98, 126)
const GATEWAY := Vector2i(NORTH.x - 1, NORTH.x)
const TOWN_WALL_TALL := 1.9
const COIN_MACHINE := SOUTH + Vector2i(12, -6)
const COIN_PERFORMERS := [COIN_MACHINE + Vector2i(1, -1), COIN_MACHINE + Vector2i(3, -1), COIN_MACHINE + Vector2i(5, -1)]
const COIN_CLEARING := Rect2i(COIN_MACHINE + Vector2i(-2, -3), Vector2i(10, 7))
const COIN_APPROACH := Rect2i(SOUTH + Vector2i(1, -4), Vector2i(COIN_MACHINE.x - SOUTH.x, 2))
const PUZZLE_AREA := Rect2i(STAR - Vector2i(8, 8), Vector2i(17, 17))
const SOLVED := "desert_star_open"
const ENTRY := "desert_entry"
const PROGRESS := "desert_path_progress"
## Set on saves made since the desert was laid out in sections (GameState moves an older save's hero to its gate).
const LAYOUT_FLAG := "desert_sections"
## The lone palm first: its caravan chest holds the diamond. desert_sights.gd's GUIDES stand at these in this order.
const OASES := [Vector2i(80, 142), Vector2i(175, 79), Vector2i(17, 110), Vector2i(47, 208), Vector2i(208, 268)]
const DIAMOND := Vector2i(80, 145)
const DIAMOND_CHEST_FLAG := "chest_route5_0"
const SHRINE := Vector2i(208, 18)
const SINGING_CACTUS := Vector2i(176, 208)
const STATUES := [Vector2i(14, 270), Vector2i(16, 270), Vector2i(18, 270)]
## Green grass at each pool's edge (desert_sights.gd's guide stands at OASIS_GUIDE): a pool is never bare sand.
const OASIS_GRASS := [Vector2i(-3, -1), Vector2i(-3, 1), Vector2i(3, 0), Vector2i(3, -2), Vector2i(-1, 2),
	Vector2i(2, 2), Vector2i(-2, 3)]
## Where the person in the large hat stands at each pool, on the sand just south of the water.
const OASIS_GUIDE := Vector2i(1, 3)
## The set pieces, by section. (Valkoog is not one of them: the temple has its own map west of Scaraba, so its old
## section, (1, 1), is open dunes like the rest.)
const POIS := {
	Vector2i(3, 0): "gate", Vector2i(6, 0): "shrine",
	Vector2i(5, 2): "oasis",
	Vector2i(0, 3): "oasis", Vector2i(2, 4): "oasis", Vector2i(4, 4): "star", Vector2i(6, 4): "hideout",
	Vector2i(1, 6): "oasis", Vector2i(3, 6): "store", Vector2i(5, 6): "cactus",
	Vector2i(0, 8): "statues", Vector2i(2, 8): "bever", Vector2i(4, 8): "entrance", Vector2i(6, 8): "oasis",
}
## The trail's own sections between the set pieces: [section, tile, orientation] (desert_tiles.gd turn_point). TRAIL is
## always there; OPEN_TRAIL, the way on north to Scaraba, only once the plates are pressed.
const TRAIL := [[Vector2i(3, 8), "trail_straight", 1], [Vector2i(2, 7), "trail_straight", 0],
	[Vector2i(2, 6), "trail_bend", 0], [Vector2i(4, 6), "trail_bend", 2], [Vector2i(4, 5), "trail_straight", 0]]
const OPEN_TRAIL := [[Vector2i(4, 3), "trail_bend", 1], [Vector2i(3, 3), "trail_bend", 3],
	[Vector2i(3, 2), "trail_straight", 0], [Vector2i(3, 1), "trail_straight", 0]]
## The trail across each set piece's section, in section units, from the middle of one side to another's.
const POI_TRAILS := {
	"entrance": [[[16, 32], [16, 23], [11, 17], [5, 15], [0, 16]]],
	"bever": [[[32, 16], [27, 19], [19, 19.5], [10, 19], [5.5, 13], [8, 6], [16, 2], [16, 0]]],
	"store": [[[0, 16], [8, 17], [16, 14.5], [24, 17], [32, 16]]],
	"star": [[[16, 32], [16, 26], [16.5, 21]]],
}
const POI_OPEN_TRAILS := {
	"star": [[[16.5, 6], [16, 0]]],
	"gate": [[[16, 32], [16, 0]]],
}
const MESAS := [
	# Bever's: taller terraces rise behind the cave while its opening stays at the foot of the mesa, on the trail.
	[Vector2(84, 264.5), Vector2(8.5, 6.5), Vector3i(6, 4, 2)],
	# a low shelf of rock behind the Jackals' hideout
	[Vector2(208, 135), Vector2(6.5, 4.5), Vector3i(2, 1, 1)],
]
const TRAIL_DEPTH := 0.17
const TRAIL_RESOLUTION := 2
static var _layouts := {}
static var _trail_images := {}
static var _trail_textures := {}
static var _trail_profile: Image


static func open(flags: Dictionary) -> bool:
	return bool(flags.get(SOLVED, false)) or bool(flags.get("desert_crossed", false)) or bool(flags.get("met_sheriff", false))


static func platform(i: int) -> Vector2i:
	return STAR + Old.STAR_POINTS[i + 1] * 2


## The map source for MapLoader: the whole grid's rows and heights (open sand almost everywhere).
static func source(flags: Dictionary) -> Dictionary:
	var built := layout(open(flags))
	var oases := []
	for pool: Vector2i in OASES:
		oases.append([pool.x - 2, pool.y - 2, 5, 3])
	var looks := {"2": {"name": "Dune Supply Stop", "paint": "ochre"},
		"3": {"name": "Bever's Cliff Cave", "rooms": ["scaraba_bever_cave", "scaraba_bever_gallery", "scaraba_bever_dig"], "cliff_cave": true}}
	return {"rows": (built["rows"] as Array).duplicate(), "heights": (built["heights"] as Array).duplicate(),
		"anchors": {"1": "chest:desert_diamond#0"}, "desert_dry_grass": [], "palm_groves": oases,
		"signs": built["signs"], "keep_order_ids": true, "sand_fill": true,
		# (the temple's slot is kept: Valkoog has its own map now, valkoog_road.gd, and the three buildings still here
		# keep route5#1 to route5#3, so their saved rooms and shards stay where they were)
		"building_order": [[TEMPLE.x + 13, TEMPLE.y + 2], [HIDEOUT.x, HIDEOUT.y], [SHOP.x, SHOP.y],
			[BEVER_CAVE.x, BEVER_CAVE.y]],
		"building_looks": looks}


## Everything about the desert's layout before or after the plates are pressed: its rows and heights, its sections
## (what tile each lays, which way, and its scatter), the trails and the set pieces' detail rectangles.
static func layout(is_open: bool) -> Dictionary:
	if _layouts.has(is_open):
		return _layouts[is_open]
	var rows := []
	var heights := []
	for y in SIZE.y:
		rows.append("_".repeat(SIZE.x))
		heights.append("0".repeat(SIZE.x))
	var sections := []
	var trails := []
	for y in GRID.y:
		for x in GRID.x:
			var cell := Vector2i(x, y)
			var rec := {"cell": cell, "origin": cell * SECTION, "poi": String(POIS.get(cell, "")), "trails": []}
			var run := _trail_tile(cell, is_open)
			if run.is_empty():
				var h := _hash(cell)
				rec["tile"] = Tiles.BLANK[h % Tiles.BLANK.size()]
				rec["turn"] = (h >> 8) % 8
			else:
				rec["tile"] = run[0]
				rec["turn"] = run[1]
				for line in Tiles.trails(run[0], run[1]):
					rec["trails"].append(_placed(line, rec["origin"]))
			var lines: Array = POI_TRAILS.get(rec["poi"], []) + (POI_OPEN_TRAILS.get(rec["poi"], []) if is_open else [])
			for line in lines:
				var points := []
				for q in line:
					points.append(Vector2(q[0], q[1]))
				rec["trails"].append(_placed(points, rec["origin"]))
			trails.append_array(rec["trails"])
			sections.append(rec)
	var signs := []
	var clear: Array[Rect2i] = []
	for rec: Dictionary in sections:
		var o: Vector2i = rec["origin"]
		match rec["poi"]:
			"entrance":
				_write(rows, SOUTH + Vector2i(-1, 0), ",,,")
				signs.append([SOUTH + Vector2i(2, -8), "Mesa Trail lies behind you. Follow the pale track west, then north to the five stone plates."])
				clear.append_array([COIN_CLEARING, COIN_APPROACH])
			"gate":
				if is_open:
					# the town's wall, its gateway on the trail
					_write(rows, Vector2i(TOWN_SPAN.x, 0), "W".repeat(TOWN_SPAN.y - TOWN_SPAN.x + 1))
					_write(rows, Vector2i(GATEWAY.x, 0), ",,")
					clear.append(Rect2i(TOWN_SPAN.x - 1, 0, TOWN_SPAN.y - TOWN_SPAN.x + 3, 4))
				else:
					_write(rows, NORTH + Vector2i(-1, 0), ",,,")
			"bever":
				_shape_mesas(rows, heights, [MESAS[0]], rec["trails"])
				_bever_cave(rows, heights)
				signs.append([BEVER_CAVE + Vector2i(3, 1), "Bever's Cliff Cave. Knock first. Beavers bite."])
			"hideout":
				_shape_mesas(rows, heights, [MESAS[1]], rec["trails"])
				for dy in 3:
					_write(rows, HIDEOUT + Vector2i(0, dy), "JJJJ")
			"store":
				for dy in 4:
					_write(rows, SHOP + Vector2i(0, dy), "AAAAA")
				_write(rows, SHOP + Vector2i(-3, 1), "T")
				_write(rows, SHOP + Vector2i(7, 2), "T")
			"star":
				clear.append_array([PUZZLE_AREA.grow(2), Rect2i(STAR_TABLET - Vector2i(2, 2), Vector2i(5, 5))])
			"oasis":
				for pool: Vector2i in OASES:
					if Rect2i(o, Vector2i(SECTION, SECTION)).has_point(pool):
						_pool(rows, heights, pool)
						clear.append(Rect2i(pool - Vector2i(5, 4), Vector2i(11, 9)))
				if Rect2i(o, Vector2i(SECTION, SECTION)).has_point(DIAMOND):
					_write(rows, DIAMOND, "1")
			"shrine":
				clear.append(Rect2i(SHRINE - Vector2i(3, 3), Vector2i(7, 7)))
			"cactus":
				clear.append(Rect2i(SINGING_CACTUS - Vector2i(3, 3), Vector2i(7, 7)))
			"statues":
				clear.append(Rect2i(STATUES[0] - Vector2i(3, 3), Vector2i(11, 7)))
	for sign: Array in signs:
		_write(rows, sign[0], "+")
	# Each set piece's detail rectangle: what it changed, and a margin of sand. Only these are built tile by tile.
	var details: Array[Rect2i] = []
	for rec: Dictionary in sections:
		rec["detail"] = Rect2i()
		if rec["poi"] == "":
			continue
		var area := _changed(rows, heights, rec["origin"])
		if area.size == Vector2i.ZERO:
			continue
		_bevel_mesas(rows, heights, area)
		area = area.grow(2).intersection(Rect2i(rec["origin"], Vector2i(SECTION, SECTION)).grow(2)).intersection(
			Rect2i(Vector2i.ZERO, SIZE))
		rec["detail"] = area
		details.append(area)
	for rec: Dictionary in sections:
		_scatter(rec, rows, heights, clear)
	signs.sort_custom(func(a: Array, b: Array): return a[0].y < b[0].y or (a[0].y == b[0].y and a[0].x < b[0].x))
	var built := {"rows": rows, "heights": heights, "sections": sections, "trails": trails, "details": details,
		"signs": signs.map(func(s: Array): return s[1])}
	_layouts[is_open] = built
	return built


## The trail as one line of points, in tiles, from where it leaves the Mesa Trail gate to the plates; once they are
## pressed (is_open) on from the plates' far side to Scaraba's gate. `from` starts it elsewhere on a trail's end
## instead (spur: Valkoog's branch, from the fork).
static func route(is_open: bool, from := Vector2(SOUTH.x, SIZE.y)) -> Array:
	var lines: Array = layout(is_open)["trails"].duplicate()
	var points := [from]
	while true:
		var next := -1
		var flip := false
		for i in lines.size():
			if (lines[i][0] as Vector2).distance_to(points.back()) < 0.01:
				next = i
			elif (lines[i].back() as Vector2).distance_to(points.back()) < 0.01:
				next = i
				flip = true
			if next >= 0:
				break
		if next < 0:
			# (across the pentagon to where the way on leaves it)
			var beyond := Vector2(STAR.x + 0.5, STAR.y - 7)
			if is_open and (points.back() as Vector2).distance_to(Vector2(STAR) + Vector2(0.5, 8)) < 0.01:
				points.append(beyond)
				continue
			return points
		var line: Array = lines[next].duplicate()
		lines.remove_at(next)
		if flip:
			line.reverse()
		points.append_array(line.slice(1))
	return points


## Where Valkoog's branch leaves the trail, just south of Scaraba's gate.
static func fork() -> Vector2:
	return Vector2(3 * SECTION + 16, SECTION + 18)


## The trail tile laid in `cell`, as [tile, orientation], or [] where none is.
static func _trail_tile(cell: Vector2i, is_open: bool) -> Array:
	for run in TRAIL + (OPEN_TRAIL if is_open else []):
		if run[0] == cell:
			return [run[1], run[2]]
	return []


## A line of points in section units, placed on the map at `origin`.
static func _placed(points: Array, origin: Vector2i) -> Array:
	var out := []
	for q: Vector2 in points:
		out.append(q + Vector2(origin))
	return out


static func _hash(cell: Vector2i) -> int:
	var n := (cell.x * 73856093) ^ (cell.y * 19349663) ^ 0x2f6b1
	n = (n ^ (n >> 13)) * 1274126177
	return (n ^ (n >> 16)) & 0x7fffffff


## Section rec's scatter from its tile, in its orientation, as tiles inside the section (rec "items", by kind). A
## section where nothing had to be left out (off a set piece, its clearings and its trail) has its tile's name as its
## "key": it shares its meshes with every section laying that tile, whichever way round (terrain_stream.gd turns them).
## Blocking scatter is written into the rows.
static func _scatter(rec: Dictionary, rows: Array, heights: Array, clear: Array[Rect2i]) -> void:
	var o: Vector2i = rec["origin"]
	var tile: Dictionary = Tiles.TILES[rec["tile"]]
	var detail: Rect2i = rec["detail"]
	var dropped := false
	var items := {}
	for kind: String in Tiles.KINDS:
		var blocking := kind in Tiles.BLOCKING
		var kept := []
		for q in tile[kind]:
			var local := Tiles.turn_cell(Vector2i(q[0], q[1]), rec["turn"])
			var p := o + local
			var keep := not (detail.size != Vector2i.ZERO and detail.grow(1).has_point(p))
			if keep:
				for zone in clear:
					if zone.has_point(p):
						keep = false
						break
			if keep and not rec["trails"].is_empty():
				keep = _trail_distance(Vector2(p) + Vector2(0.5, 0.5), rec["trails"]) >= (4.0 if blocking else 2.6)
			if keep and blocking:
				keep = rows[p.y][p.x] == "_" and heights[p.y][p.x] == "0"
			if not keep:
				dropped = true
				continue
			kept.append(local)
			if blocking:
				_write(rows, p, "t")
		items[kind] = kept
	rec["items"] = items
	rec["key"] = "cell:%d,%d" % [rec["cell"].x, rec["cell"].y] if dropped else String(rec["tile"])


## The tiles of the section at `origin` that a set piece changed (not open sand on the ground), as one rectangle.
static func _changed(rows: Array, heights: Array, origin: Vector2i) -> Rect2i:
	var lo := Vector2i(SECTION, SECTION)
	var hi := Vector2i(-1, -1)
	for y in SECTION:
		var row: String = rows[origin.y + y]
		var level: String = heights[origin.y + y]
		for x in SECTION:
			if row[origin.x + x] != "_" or level[origin.x + x] != "0":
				lo = lo.min(Vector2i(x, y))
				hi = hi.max(Vector2i(x, y))
	if hi.x < 0:
		return Rect2i()
	return Rect2i(origin + lo, hi - lo + Vector2i.ONE)


static func _pool(rows: Array, heights: Array, pool: Vector2i) -> void:
	for dy in range(-1, 2):
		_write(rows, pool + Vector2i(-2, dy), "~~~~~" if dy == 0 else "_~~~_")
	_write(rows, pool + Vector2i(2, -2), "T")
	# Green grass on the bank
	for offset: Vector2i in OASIS_GRASS:
		var bank := pool + offset
		if rows[bank.y][bank.x] == "_" and heights[bank.y][bank.x] == "0":
			_write(rows, bank, "g")


static func _bever_cave(rows: Array, heights: Array) -> void:
	# The door is on the sand directly below the mesa's south face.
	var bluff := BEVER_CAVE + Vector2i(-3, -1)
	_write(rows, bluff, "########")
	_write(heights, bluff, "23333332")
	for y in range(5):
		var foot := BEVER_CAVE + Vector2i(-3, y)
		_write(rows, foot, "________")
		_write(heights, foot, "00000000")
	for y in range(5, 8):
		var approach := BEVER_CAVE + Vector2i(-2, y)
		_write(rows, approach, "_____")
		_write(heights, approach, "00000")
	_write(rows, BEVER_CAVE, "J")


static func _shape_mesas(rows: Array, heights: Array, mesas: Array, lines: Array) -> void:
	for mesa in mesas:
		var center: Vector2 = mesa[0]
		var radius: Vector2 = mesa[1]
		var levels: Vector3i = mesa[2]
		for y in range(floori(center.y - radius.y - 1), ceili(center.y + radius.y + 1)):
			for x in range(floori(center.x - radius.x - 1), ceili(center.x + radius.x + 1)):
				var p := Vector2i(x, y)
				if rows[y][x] != "_" or heights[y][x] != "0" or _trail_distance(Vector2(p) + Vector2(0.5, 0.5), lines) < 4.0:
					continue
				var offset := (Vector2(p) - center) / radius
				var edge := offset.length() + sin(offset.angle() * 3.0 + center.x) * 0.13 + cos(offset.angle() * 5.0) * 0.09
				if edge < 0.99:
					_write(rows, p, "#")
					_write(heights, p, str(levels.x if edge < 0.43 else (levels.y if edge < 0.74 else levels.z)))


static func _bevel_mesas(rows: Array, heights: Array, area: Rect2i) -> void:
	# Cut exposed rock corners only where two equal steps meet. Keeping neighboring
	# sides intact lets Elevation resolve each half without guessing its level.
	for y in range(maxi(1, area.position.y), mini(SIZE.y - 1, area.end.y)):
		for x in range(maxi(1, area.position.x), mini(SIZE.x - 1, area.end.x)):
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


## How far point p (in tiles) is from the nearest of these trails.
static func _trail_distance(p: Vector2, lines: Array) -> float:
	var distance := INF
	for line: Array in lines:
		for i in range(1, line.size()):
			var nearest := Geometry2D.get_closest_point_to_segment(p, line[i - 1], line[i])
			distance = minf(distance, p.distance_squared_to(nearest))
	return sqrt(distance)


## The trail's tint (red) and dip (green) across the whole map, before or after the plates are pressed. Built once a
## session for each; trail_floor reads the one the shader was last given.
static func trail_texture(is_open: bool) -> ImageTexture:
	if not _trail_textures.has(is_open):
		var image := Image.create(SIZE.x * TRAIL_RESOLUTION, SIZE.y * TRAIL_RESOLUTION, false, Image.FORMAT_RG8)
		var noise := FastNoiseLite.new()
		noise.seed = 6810
		noise.frequency = 0.48
		for line: Array in layout(is_open)["trails"]:
			for i in range(1, line.size()):
				_paint_trail(image, noise, line[i - 1], line[i])
		_trail_images[is_open] = image
		_trail_textures[is_open] = ImageTexture.create_from_image(image)
	_trail_profile = _trail_images[is_open]
	return _trail_textures[is_open]


static func _paint_trail(image: Image, noise: FastNoiseLite, start: Vector2, end: Vector2) -> void:
	var first := Vector2i((start.min(end) - Vector2(3, 3)) * TRAIL_RESOLUTION).max(Vector2i.ZERO)
	var last := Vector2i((start.max(end) + Vector2(3, 3)) * TRAIL_RESOLUTION).min(SIZE * TRAIL_RESOLUTION)
	var star := Vector2(STAR) + Vector2(0.5, 0.5)
	for y in range(first.y, last.y):
		for x in range(first.x, last.x):
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / TRAIL_RESOLUTION
			var distance := p.distance_to(Geometry2D.get_closest_point_to_segment(p, start, end))
			if distance > 2.9:
				continue
			distance += noise.get_noise_2dv(p) * 0.55
			var color := image.get_pixel(x, y)
			var tint := 1.0 - smoothstep(1.1, 2.3, distance)
			# Feather the dip out under the stone platform so it stays seated.
			var clears_star := smoothstep(6.5, 9.0, p.distance_to(star))
			var depth := (1.0 - smoothstep(0.25, 2.2, distance)) * clears_star
			image.set_pixel(x, y, Color(maxf(color.r, tint), maxf(color.g, depth), 0))


static func trail_floor(tile: Vector2i) -> float:
	if _trail_profile == null or not Rect2i(Vector2i.ZERO, SIZE).has_point(tile):
		return 0.0
	# Tile centers lie midway between texels, as in the terrain shader.
	var p := tile * TRAIL_RESOLUTION + Vector2i.ONE * (TRAIL_RESOLUTION / 2 - 1)
	var depth := (_trail_profile.get_pixelv(p).g + _trail_profile.get_pixelv(p + Vector2i.RIGHT).g
		+ _trail_profile.get_pixelv(p + Vector2i.DOWN).g + _trail_profile.get_pixelv(p + Vector2i.ONE).g) * 0.25
	return -TRAIL_DEPTH * depth


static func finish_map(map: Dictionary, flags: Dictionary) -> void:
	var is_open := open(flags)
	var built := layout(is_open)
	map["streamed_desert"] = true
	map["desert_trail_open"] = true
	map["desert_open"] = is_open
	map["desert_sections"] = built["sections"]
	map["detail_rects"] = built["details"]
	map["puzzle_area"] = PUZZLE_AREA
	map["spawns"].merge({"start": SOUTH + Vector2i(0, -4),
		"south": SOUTH + Vector2i(0, -4), "north": NORTH + Vector2i(0, 3)}, true)
	var edges := []
	for x in SIZE.x:
		edges.append_array([Vector2i(x, 0), Vector2i(x, SIZE.y - 1)])
	for y in range(1, SIZE.y - 1):
		edges.append_array([Vector2i(0, y), Vector2i(SIZE.x - 1, y)])
	for p: Vector2i in edges:
		# (Scaraba's wall closes the edge either side of its gateway)
		if p.y == 0 and is_open and p.x >= TOWN_SPAN.x and p.x <= TOWN_SPAN.y and (p.x < GATEWAY.x or p.x > GATEWAY.y):
			map["exits"].erase(p)
			continue
		if map["exits"].has(p) and (p.y == 0 or p.y == SIZE.y - 1) and absi(p.x - (NORTH.x if p.y == 0 else SOUTH.x)) <= 1:
			map["exits"][p]["desert_gate"] = "north" if p.y == 0 else "south"
		else:
			map["exits"][p] = {"to": "route4", "spawn": "north", "desert_edge": true}
	map["desert_sights"] = [
		{"kind": "hot_spring", "at": [OASES[1].x, OASES[1].y + 2]},
		{"kind": "reeds", "at": [OASES[3].x, OASES[3].y + 2]},
		{"kind": "spring", "at": [OASES[4].x, OASES[4].y + 2]},
		{"kind": "cactus", "at": [SINGING_CACTUS.x, SINGING_CACTUS.y]},
		{"kind": "shrine", "at": [SHRINE.x, SHRINE.y]},
		{"kind": "statue", "beast": "owl", "at": [STATUES[0].x, STATUES[0].y]},
		{"kind": "statue", "beast": "snake", "at": [STATUES[1].x, STATUES[1].y]},
		{"kind": "statue", "beast": "cat", "at": [STATUES[2].x, STATUES[2].y]},
	]
	if not is_open:
		return
	# (lower than the town's own tall wall, so its houses and palms show over it from the trail)
	map["town_wall"] = {"area": Rect2i(TOWN_SPAN.x, 0, TOWN_SPAN.y - TOWN_SPAN.x + 1, 1), "outside": Vector2i.DOWN, "tall": TOWN_WALL_TALL}
	map["town_front"] = {"y": 0, "span": [TOWN_SPAN.x, TOWN_SPAN.y], "gate": [GATEWAY.x, GATEWAY.y], "tall": TOWN_WALL_TALL}


static func _write(rows: Array, p: Vector2i, value: String) -> void:
	var row: String = rows[p.y]
	rows[p.y] = row.substr(0, p.x) + value + row.substr(p.x + value.length())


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
	return {"map": map_id, "pos": gate_spawn(flags)}


## Where a hero comes back into the open desert when their saved spot no longer means anything: by the gate they
## came in from.
static func gate_spawn(flags: Dictionary) -> Vector2i:
	return NORTH + Vector2i(0, 3) if flags.get(ENTRY, "") == "sundown" else SOUTH + Vector2i(0, -4)
