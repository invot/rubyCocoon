extends RefCounted
## The natural wander of the ground. terrain.gdshader and water.gdshader push every vertex sideways by offset() of the
## spot it stands on, so paths, turf edges, banks and cliffs wind instead of running along the tile grid. The meshes,
## walking and collision keep their tile shapes: the wander is small (a quarter of a tile at the most) and only drawn. Where
## something is built to the grid (houses, bridges, stone walls, doorways) a mask holds the ground still.
## offset() and ground_warp.gdshaderinc are the same sum: change them together.

const MapGen = preload("res://scripts/world/map_gen.gd")
const Elev = preload("res://scripts/world/elevation.gd")

## the mask's texels per tile: one on every corner, edge middle and centre, as the ground's vertices are
const CELLS := 2
## (WALL: stone blocks; the rest stand on or are cut into the ground exactly on its tiles)
const HELD_TILES := [MapGen.BUILDING, MapGen.DOOR, MapGen.WALL, MapGen.GATE, MapGen.ROPE, MapGen.BRIDGE]


static func offset(p: Vector2) -> Vector2:
	return Vector2(sin(p.y * 1.45 + sin(p.x * 0.63) * 1.7), sin(p.x * 1.31 + 2.1 + sin(p.y * 0.57) * 1.7)) * 0.14 \
		+ Vector2(sin((p.x + p.y) * 2.6 + 0.7), sin((p.x - p.y) * 2.3 + 4.2)) * 0.035 \
		+ Vector2(sin(p.y * 0.43 + 1.3 + sin(p.x * 0.19) * 2.0), sin(p.x * 0.47 + 4.0 + sin(p.y * 0.23) * 2.0)) * 0.07


## How freely the ground wanders, a value per half tile (L8: 255 = wholly, 0 = held still), from the map's own tiles.
## stone_walls: the map's cliffs are straight masonry, so every change of level is held.
static func mask(map: Dictionary, w: int, h: int, margin: int, stone_walls: bool) -> Image:
	var img := Image.create((w + margin * 2) * CELLS + 1, (h + margin * 2) * CELLS + 1, false, Image.FORMAT_L8)
	img.fill(Color.WHITE)
	if not map.has("grid"):
		return img
	var held := {}
	var openings: Dictionary = map.get("cliff_openings", {})
	for p: Vector2i in openings:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				held[p + Vector2i(dx, dy)] = true
	for key in ["ornate_bridges"]:
		for r in map.get(key, []):
			for y in range(int(r[1]), int(r[1]) + int(r[3])):
				for x in range(int(r[0]), int(r[0]) + int(r[2])):
					held[Vector2i(x, y)] = true
	for tiles in map.get("log_bridges", []):
		for p in tiles:
			held[p] = true
	for o: Dictionary in map.get("weapon_obstacles", []):
		for p in o.get("blocks", []):
			held[p] = true
	var puzzle: Rect2i = map.get("puzzle_area", Rect2i())
	for y in range(puzzle.position.y, puzzle.end.y):
		for x in range(puzzle.position.x, puzzle.end.x):
			held[Vector2i(x, y)] = true
	var rects: Array = map.get("detail_rects", [Rect2i(0, 0, w, h)])
	for r: Rect2i in rects:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var p := Vector2i(x, y)
				var t := MapGen.get_t(map, x, y)
				if t in HELD_TILES:
					held[p] = true
				elif t == MapGen.OBSTACLE and map["obstacles"].get(p, {}).get("kind", "") in ["broken_bridge", "rope_cliff"]:
					held[p] = true
				elif stone_walls and (Elev.ramp_dir(map, p) != Vector2i.ZERO or _steps(map, p)):
					held[p] = true
	# (first the half-held ring round every held tile, then the held tiles themselves over it)
	for p: Vector2i in held:
		_fill(img, p, margin, 1, Color(0.5, 0.5, 0.5))
	for p: Vector2i in held:
		_fill(img, p, margin, 0, Color.BLACK)
	# (held still round the outside too, where the open sea and the backdrop begin)
	var size := img.get_size()
	for edge: Rect2i in [Rect2i(0, 0, size.x, 3), Rect2i(0, size.y - 3, size.x, 3), Rect2i(0, 0, 3, size.y), Rect2i(size.x - 3, 0, 3, size.y)]:
		img.fill_rect(edge, Color.BLACK)
	return img


## Whether tile p's level differs from a neighbour's.
static func _steps(map: Dictionary, p: Vector2i) -> bool:
	var here := Elev.surface(map, p)
	for d in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		if absf(Elev.surface(map, p + d) - here) > 0.3:
			return true
	return false


static func _fill(img: Image, p: Vector2i, margin: int, grow: int, col: Color) -> void:
	var at := (p + Vector2i(margin, margin)) * CELLS - Vector2i(grow, grow)
	var size := Vector2i(CELLS + 1 + grow * 2, CELLS + 1 + grow * 2)
	img.fill_rect(Rect2i(at, size).intersection(Rect2i(Vector2i.ZERO, img.get_size())), col)


## Where a thing authored at world (x, z) is drawn once the ground has wandered under it.
static func moved(img: Image, margin: int, at: Vector3) -> Vector3:
	if img == null:
		return at
	var cell := Vector2i(((Vector2(at.x, at.z) + Vector2(margin, margin)) * CELLS).round())
	cell = cell.clamp(Vector2i.ZERO, img.get_size() - Vector2i.ONE)
	var o := offset(Vector2(at.x, at.z)) * img.get_pixelv(cell).r
	return at + Vector3(o.x, 0.0, o.y)


## How dark the grass is per tile (L8), softened over its neighbours, so the darker turf lies in round drifts rather
## than in squares (terrain.gdshader). dark: 1 byte per tile of the margined map, 255 = darker grass.
static func soften(dark: PackedByteArray, width: int, depth: int) -> Image:
	var out := PackedByteArray()
	out.resize(dark.size())
	for y in depth:
		for x in width:
			var i := x + y * width
			var sum := dark[i] * 4
			var n := 4
			for dy in range(-1, 2):
				var yy := y + dy
				if yy < 0 or yy >= depth:
					continue
				for dx in range(-1, 2):
					var xx := x + dx
					if xx < 0 or xx >= width:
						continue
					var wgt := 2 if dx == 0 or dy == 0 else 1
					sum += dark[xx + yy * width] * wgt
					n += wgt
			out[i] = sum / n
	return Image.create_from_data(width, depth, false, Image.FORMAT_L8, out)
