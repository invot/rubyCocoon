extends RefCounted
## The Scaraba Desert's saved sand tiles (scaraba_desert.gd lays them out). The open desert between its set pieces is
## made of these few 32x32 tiles, each laid in any of eight orientations (`turn`), so a handful of tiles cover the whole
## map and every section that uses a tile in the same orientation shares its meshes (terrain_stream.gd).
##   grass    dry tufts (walked through)          pebbles  a few small stones (walked through)
##   shrubs   low desert bushes (block the tile)   rocks    a knee-high rock and its spill of stones (block the tile)
##   cacti    a cactus (blocks the tile)           trails   the pale track across a trail tile, in tile units
## Blockers keep five tiles off a tile's sides, so any tile can lie beside any other or along the map's rim, and they
## keep four tiles off its trails. A trail tile's track runs from the middle of one side to the middle of another (an
## authored set piece's track does too), so neighbouring sections' tracks always meet.
const SIZE := 32
## The dunes, picked for each open section from its place (scaraba_desert.gd `_blank`).
const BLANK := ["dunes_open", "dunes_open", "dunes_scrub", "dunes_stony", "dunes_cactus"]
const TILES := {
	"dunes_open": {
		"grass": [[7, 8], [0, 13], [12, 14], [13, 14], [14, 14], [16, 14], [13, 16], [19, 17], [6, 18], [17, 18]],
		"pebbles": [[10, 12], [16, 19], [13, 20]],
		"shrubs": [[12, 15]],
		"rocks": [[16, 20]],
		"cacti": [],
	},
	"dunes_scrub": {
		"grass": [[22, 0], [13, 1], [23, 4], [21, 5], [20, 7], [25, 8], [18, 9], [28, 9], [26, 11], [30, 11], [5, 14], [23, 16], [15, 18], [22, 18], [25, 19], [22, 20], [27, 21], [24, 22], [20, 23], [31, 24], [26, 25], [3, 26], [17, 27], [3, 28], [10, 28], [24, 28]],
		"pebbles": [[24, 20], [22, 23], [21, 26]],
		"shrubs": [[20, 6], [25, 7], [17, 18], [18, 23], [23, 24]],
		"rocks": [[20, 10]],
		"cacti": [],
	},
	"dunes_stony": {
		"grass": [[4, 4], [31, 4], [10, 5], [20, 6], [23, 7], [20, 8], [21, 9], [12, 10], [21, 11], [17, 12], [6, 17], [14, 25]],
		"pebbles": [[17, 2], [18, 2], [13, 5], [19, 6], [19, 10], [22, 13], [22, 16], [21, 18], [0, 22]],
		"shrubs": [[15, 10]],
		"rocks": [[17, 6], [13, 7], [22, 8], [18, 10]],
		"cacti": [[9, 13]],
	},
	"dunes_cactus": {
		"grass": [[26, 5], [17, 10], [18, 10], [15, 11], [8, 12], [14, 12], [5, 13], [24, 18], [8, 20], [2, 21], [3, 21], [12, 21], [8, 22], [8, 25], [14, 27], [12, 28]],
		"pebbles": [[10, 2], [14, 19], [10, 24], [13, 26]],
		"shrubs": [[16, 14], [11, 21]],
		"rocks": [[7, 22]],
		"cacti": [[9, 9], [20, 10]],
	},
	# from the south side to the north (turned for east-west)
	"trail_straight": {
		"grass": [[3, 6], [15, 12], [3, 15], [9, 17], [14, 17], [14, 18], [15, 18], [25, 19], [7, 20], [8, 22], [11, 22], [12, 23], [20, 23], [20, 24], [25, 25], [12, 26]],
		"pebbles": [[22, 5], [13, 18], [9, 22], [27, 29]],
		"shrubs": [[12, 16], [5, 24]],
		"rocks": [[25, 18], [10, 19]],
		"cacti": [],
		"trails": [[[16, 32], [16, 24], [19, 19], [19, 12], [16, 7], [16, 0]]],
	},
	# from the south side round to the east
	"trail_bend": {
		"grass": [[0, 0], [21, 7], [10, 9], [24, 9], [27, 11], [21, 12], [24, 12], [20, 13], [6, 18], [7, 18], [5, 19], [26, 19], [5, 20], [6, 23], [11, 23], [23, 30]],
		"pebbles": [[13, 18], [5, 21], [8, 22], [3, 27]],
		"shrubs": [[22, 11], [11, 19]],
		"rocks": [[5, 17], [6, 21]],
		"cacti": [[25, 10]],
		"trails": [[[16, 32], [16, 25], [18.5, 20], [23, 17], [32, 16]]],
	},
	# south to north, with a branch off to the west
	"trail_fork": {
		"grass": [[6, 19], [6, 20], [10, 20], [24, 20], [4, 21], [5, 21], [7, 21], [6, 23], [10, 25], [0, 26], [4, 26], [4, 27], [5, 29], [7, 29]],
		"pebbles": [[19, 15], [27, 16], [28, 17], [11, 27]],
		"shrubs": [[22, 19], [6, 26]],
		"rocks": [[22, 10]],
		"cacti": [],
		"trails": [[[16, 32], [16, 0]], [[16, 18], [9, 17], [0, 16]]],
	},
}
const KINDS := ["grass", "pebbles", "shrubs", "rocks", "cacti"]
## The kinds that stand in the way (written into the map as bushes, MapGen.BUSH, over sand).
const BLOCKING := ["shrubs", "rocks", "cacti"]


## A tile's cell (x, y) in orientation `o`: 0-3 a quarter turn clockwise each (north to east), 4-7 mirrored east to west
## first. Cells index the tile's 32x32 tiles.
static func turn_cell(p: Vector2i, o: int) -> Vector2i:
	if o >= 4:
		p = Vector2i(SIZE - 1 - p.x, p.y)
	for i in o % 4:
		p = Vector2i(SIZE - 1 - p.y, p.x)
	return p


## A point in tile units (a trail's bends, 0..SIZE across) in orientation `o`, as turn_cell.
static func turn_point(p: Vector2, o: int) -> Vector2:
	if o >= 4:
		p = Vector2(SIZE - p.x, p.y)
	for i in o % 4:
		p = Vector2(SIZE - p.y, p.x)
	return p


## Tile `name`'s trails in orientation `o`, each a list of Vector2 points in tile units.
static func trails(name: String, o: int) -> Array:
	var out := []
	for line in TILES[name].get("trails", []):
		var points := []
		for q in line:
			points.append(turn_point(Vector2(q[0], q[1]), o))
		out.append(points)
	return out
