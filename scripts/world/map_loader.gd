extends RefCounted
## Turns the hand-made ASCII maps (scripts/data/maps/) into map dictionaries the world can build.
## Map ids: "caccoon" (town), "route3" (route), "tidewater#2" (inside building 2),
## "cogsworth#4@3" (third floor of building 4).

const MapGen = preload("res://scripts/world/map_gen.gd")
const Elev = preload("res://scripts/world/elevation.gd")
const TidePuzzles = preload("res://scripts/data/tide_puzzles.gd")
const WeaponObstacles = preload("res://scripts/core/weapon_obstacles.gd")
const WorldDB = preload("res://scripts/data/world_db.gd")
const RaceDB = preload("res://scripts/data/race_db.gd")
const TownMaps = preload("res://scripts/data/maps/town_maps.gd")
const RouteMaps = preload("res://scripts/data/maps/route_maps.gd")
const InteriorMaps = preload("res://scripts/data/maps/interior_maps.gd")
const RoomBuilder = preload("res://scripts/gfx/room_builder.gd")
const ScarabaDesert = preload("res://scripts/world/scaraba_desert.gd")
const ValkoogRoad = preload("res://scripts/world/valkoog_road.gd")
const ChatterDB = preload("res://scripts/data/chatter_db.gd")

const TILE_CHARS := {
	"a": MapGen.SHALLOWS,
	".": MapGen.GRASS, ",": MapGen.PATH, ":": MapGen.PLAZA, "g": MapGen.TALL, "T": MapGen.TREE,
	"t": MapGen.BUSH, "~": MapGen.WATER, "=": MapGen.BRIDGE, "#": MapGen.ROCK, "W": MapGen.WALL,
	"f": MapGen.FLOWERS, "F": MapGen.FENCE, "_": MapGen.SAND, "L": MapGen.LAMP, "%": MapGen.LAVA,
	"z": MapGen.FENCE, "q": MapGen.FENCE, # supplied wood and stone yard boundaries
	"S": MapGen.STATUE, "+": MapGen.SIGN, "c": MapGen.ICE,
}
## Blocks you can push around: "u" a boulder (moves one tile), "e" an ice block (slides until it hits something).
const PUSHABLE_CHARS := {"u": "boulder", "e": "ice"}
const ROOM_CHARS := {
	"#": MapGen.IWALL, "w": MapGen.IWINDOW, ".": MapGen.IFLOOR, ":": MapGen.ITILE, "r": MapGen.RUG,
	"x": MapGen.RING, "C": MapGen.COUNTER, "s": MapGen.SHELF, "B": MapGen.BOOKSHELF, "t": MapGen.TABLE,
	"h": MapGen.STOOL, "p": MapGen.PLANT, "b": MapGen.BED, "q": MapGen.FIREPLACE, "A": MapGen.ALTAR,
	"G": MapGen.BOARD, "M": MapGen.TERMINAL, "o": MapGen.PILLAR, "e": MapGen.EXHIBIT, "n": MapGen.ORGAN,
	"=": MapGen.BENCH, "~": MapGen.FOUNTAIN, "Y": MapGen.CRYSTAL, "D": MapGen.MAT, "%": MapGen.LAVA,
	">": MapGen.STAIRS_UP, "<": MapGen.STAIRS_DOWN, "g": MapGen.MIST, "H": MapGen.HEALER, "I": MapGen.INCUBATOR,
	"K": MapGen.KENNEL, "d": MapGen.IDOOR, "L": MapGen.LOCKED, "Z": MapGen.LOCKED, " ": MapGen.IVOID,
	"/": MapGen.IDIAG_A, "\\": MapGen.IDIAG_B, "_": MapGen.WATER,
	# an open doorway onto a balcony: drawn open (room_builder.gd _balcony_door), but walled for walking, so it leads
	# nowhere
	"!": MapGen.IWINDOW,
	# where a coat stand stood (retired 2026-11-15: too thin to be cosy): plain floor
	"O": MapGen.IFLOOR, "R": MapGen.IFLOOR, # retired coat stands and wardrobes
	# where open cardboard boxes stood (removed from the game 2026-11-16, the user's direction): plain floor
	"X": MapGen.IFLOOR,
}
## Tiles drawn as furniture (see room_builder.gd KINDS): the furniture letters of interior_maps.gd plus the older
## room tiles that are furniture too.
const FURNITURE_CODES := {MapGen.BED: "bed", MapGen.TABLE: "table", MapGen.STOOL: "stool", MapGen.PLANT: "plant",
	MapGen.BOOKSHELF: "bookshelf", MapGen.SHELF: "shelf", MapGen.RUG: "rug", MapGen.FIREPLACE: "fireplace"}
const BUILDING_LETTERS := {
	"C": "center", "A": "apothecary", "G": "beast_gear", "O": "trainer_gear", "K": "bookstore",
	"R": "arena", "Y": "dojo", "M": "museum", "U": "music_hall", "N": "fortune", "E": "cafe",
	"H": "house", "Z": "home", "Q": "temple", "X": "electronics", "V": "skytower", "I": "ceo_tower",
	"B": "cathedral", "J": "hideout", "h": "decor", "D": "music_shop", "b": "cabin", "r": "uncle", "p": "fishery",
	"s": "shack", "?": "kennel",
}
const ENTITY_CHARS := "@v^<>$*123456789P"
const FACING := {"v": Vector2i(0, 1), "^": Vector2i(0, -1), "<": Vector2i(-1, 0), ">": Vector2i(1, 0)}
const CLEAR_TO := {"path": MapGen.PATH, "grass": MapGen.GRASS, "sand": MapGen.SAND, "bridge": MapGen.BRIDGE, "rope": MapGen.ROPE}
## Everyone who works in a shop or a Beast Center wears their workplace's uniform (see voxel_person.gd): a polo with
## a collar, short sleeves and a name badge, and usually a visor, so staff stand out from the townsfolk.
## Beast Center staff all wear the temple's robe (Townfolk.ROBES "plain"): ruby red with its gold collar and hem, and
## the pawprint from the sign over the door in gold on the chest (voxel_person.gd "emblem"); no hat, no glasses.
const CENTER_UNIFORM := {"robe": "plain", "shirt": "#b02a3a", "shoes": "#5a3424", "glasses": false,
	"emblem": "center", "emblem_colour": "#f0c050"}
const KEEPER_LOOKS := {
	"center": {"skin": "#f0c8a0", "hair": "#e88aa0", "hair_style": 1, "face_person": 0, "robe": "plain", "shirt": "#b02a3a", "shoes": "#5a3424",
		"glasses": false, "emblem": "center", "emblem_colour": "#f0c050"},
	"apothecary": {"skin": "#e0b088", "hair": "#4a3a2a", "shirt": "#5a9a6a", "trim": "#f0ece0", "pants": "#3a4a3a",
		"hat": "#3a6a4a", "hat_style": "visor", "apron": "#f0ece0", "outfit": "uniform"},
	"beast_gear": {"skin": "#c08a60", "hair": "#2a1a10", "shirt": "#d08030", "trim": "#4a3a2a", "pants": "#4a3a2a",
		"hat": "#4a3a2a", "hat_style": "visor", "badge": "#f4f4f4", "outfit": "uniform"},
	"trainer_gear": {"skin": "#f0c8a0", "hair": "#c04030", "shirt": "#4070c0", "trim": "#f4f4f4", "pants": "#2e3448",
		"hat": "#f4f4f4", "hat_style": "visor", "outfit": "uniform"},
	"bookstore": {"skin": "#f8d8c0", "hair": "#e8e8f0", "shirt": "#8050b0", "trim": "#e8d8a0", "pants": "#3a2a2a",
		"hat": "#3a8a5a", "hat_style": "visor", "outfit": "uniform"},
	"arena": {"skin": "#e0b088", "hair": "#303040", "shirt": "#c8a030", "trim": "#3a3020", "pants": "#3a3020",
		"hat": "#3a3020", "hat_style": "visor", "badge": "#f4f4f4", "outfit": "uniform"},
	"cafe": {"skin": "#f0c8a0", "hair": "#a06030", "shirt": "#f0f0e0", "trim": "#c07040", "pants": "#6a4a3a",
		"hat": "#c07040", "hat_style": "visor", "apron": "#6a4a3a", "outfit": "uniform"},
	"dojo": {"skin": "#d8a880", "hair": "#202020", "shirt": "#f0ece0", "trim": "#202028", "pants": "#e8e4d8",
		"hat": "#d8283a", "hat_style": "band", "badge": "#d8283a", "outfit": "uniform"},
	"museum": {"skin": "#f8d8c0", "hair": "#6a4a2a", "shirt": "#3a5a8a", "trim": "#e8c060", "pants": "#2a2a3a",
		"hat": "#2a3a5a", "hat_style": "visor", "outfit": "uniform"},
	"music_hall": {"skin": "#e0b088", "hair": "#1a1a2a", "shirt": "#a82a3a", "trim": "#e8c060", "pants": "#1a1a2a",
		"hat": "#a82a3a", "outfit": "uniform"},
	"music_shop": {"skin": "#f0c8a0", "hair": "#d8d8d8", "shirt": "#b07a30", "trim": "#f4f0e8", "pants": "#2a2a3a",
		"hat": "#6a4a20", "hat_style": "visor", "badge": "#f4f4f4", "outfit": "uniform"},
	"fortune": {"skin": "#d8b0a0", "hair": "#6a3a8a", "hair_style": 1, "shirt": "#8a3aa0", "trim": "#ffd040", "pants": "#4a2a5a",
		"hat": "#ffd040", "hat_style": "band", "outfit": "uniform"},
	"electronics": {"skin": "#f0c8a0", "hair": "#3a3a3a", "shirt": "#3a6ab0", "trim": "#ffd040", "pants": "#2a2a3a",
		"hat": "#ffd040", "hat_style": "visor", "outfit": "uniform"},
	"skytower": {"skin": "#e0b088", "hair": "#c04030", "hair_style": 1, "shirt": "#4aa8e0", "trim": "#f4f4f4", "pants": "#2a3a5a",
		"hat": "#2a3a5a", "hat_style": "visor", "outfit": "uniform"},
	"temple": {"skin": "#e8c0a0", "hair": "#a0a0a0", "shirt": "#d8c8a0", "pants": "#a08860", "outfit": "robe"},
}
const BANDIT_LOOK := {"skin": "#d8a880", "hair": "#3a2a1a", "shirt": "#7a3a2a", "pants": "#4a3a2a", "hat": "#4a3a2a"}
const GRUNT_LOOK := {"skin": "#d8b8a0", "hair": "#20182a", "shirt": "#2a2038", "pants": "#18121f", "hat": "#4a2a6a", "outfit": "armor"}


static func is_interior(id: String) -> bool:
	return "#" in id


static func parent_of(id: String) -> String:
	return id.get_slice("#", 0)


static func load_map(id: String, flags: Dictionary) -> Dictionary:
	if is_interior(id):
		return _interior(id, flags)
	if id == "route5":
		var source := ScarabaDesert.source(flags)
		var desert := _parse(id, source, flags)
		desert["desert_dry_grass"] = source["desert_dry_grass"]
		ScarabaDesert.finish_map(desert, flags)
		return desert
	if id == "valkoog_road":
		# Valkoog's own map, west of Scaraba: the temple, its pyramid and the track in to its stair (valkoog_road.gd)
		var approach := _parse(id, ValkoogRoad.source(flags), flags)
		ValkoogRoad.finish_map(approach, flags)
		return approach
	var src = TownMaps.MAPS.get(id, RouteMaps.MAPS.get(id, null))
	if src == null:
		return MapGen.generate(id, flags)
	return _parse(id, src, flags)


## Interior id of the first building of `shop` type in a map ("" if none).
static func interior_of(map_id: String, shop: String) -> String:
	var m := load_map(map_id, {})
	for b in m["buildings"]:
		if b["shop"] == shop:
			return b["interior"]
	return ""


## The room of building `interior` you wake up in on the first morning (the one whose template says "wake").
## Map m's building with interior number idx ("<map>#idx"), or {}. Usually the idx-th, but a slot left empty keeps its
## number ("keep_order_ids": the Scaraba Desert's first, where Valkoog's temple stood), so the later ones are found by it.
static func building_of(m: Dictionary, idx: int) -> Dictionary:
	var list: Array = m.get("buildings", [])
	if idx >= 0 and idx < list.size() and int(list[idx].get("index", idx)) == idx:
		return list[idx]
	for b: Dictionary in list:
		if int(b.get("index", -1)) == idx:
			return b
	return {}


static func wake_room(interior: String) -> String:
	var base := interior.get_slice("@", 0)
	var pm := load_map(parent_of(base), {})
	var b := building_of(pm, int(base.get_slice("#", 1)))
	if b.is_empty():
		return base
	var rooms := room_set(b)
	for i in rooms.size():
		if InteriorMaps.ROOMS[rooms[i]].has("wake"):
			return floor_id(base, i + 1)
	return base


# ================================================================ floods, levers and chests
## A map's (or a room's) "floods": tiles of water that drain when a lever's flag is set, or dry channels that fill.
##   "floods": {char: {"flag": flag, "wet": char, "dry": char, "rises": false}}
## Each flood character in the rows stands for its "wet" character (water: "~" outdoors, "_" in a room) until the flag
## is set, then for its "dry" one (ground, floor, or a way on, like stairs); with "rises" it's the other way round.
## Returns {"rows": the rows as they are now, "wet": the tiles under water now that will drain}.
static func _flooded(src: Dictionary, flags: Dictionary) -> Dictionary:
	var floods: Dictionary = src.get("floods", {})
	if floods.is_empty():
		return {"rows": src["rows"], "wet": {}}
	var out := []
	var wet := {}
	for y in src["rows"].size():
		var row := String(src["rows"][y])
		for ch in floods:
			var f: Dictionary = floods[ch]
			var rises: bool = f.get("rises", false)
			var under: bool = bool(flags.get(f["flag"], false)) == rises
			if under and not rises:
				var at := row.find(ch)
				while at >= 0:
					wet[Vector2i(at, y)] = f["flag"]
					at = row.find(ch, at + 1)
			row = row.replace(ch, String(f["wet"]) if under else String(f["dry"]))
		out.append(row)
	return {"rows": out, "wet": wet}


## Remembers a map's floods for the checks (tools/check_maps.gd) and the levers that work them.
static func _keep_floods(m: Dictionary, src: Dictionary, flood: Dictionary) -> void:
	m["flood_wet"] = flood["wet"]
	m["flood_flags"] = []
	for ch in src.get("floods", {}):
		var f: String = src["floods"][ch]["flag"]
		if not f in m["flood_flags"]:
			m["flood_flags"].append(f)
	m["lever_info"] = src.get("levers", {})
	m["levers"] = []
	m["chests"] = []
	m["switches"] = []


## An anchor that places a fixture rather than marking a spot (Story.extra_npcs builds them):
##   "lever:<flag>"   a lever that sets the flag (its words: the map's "levers"[flag]), draining or filling floods
##   "chest:<item>"   a treasure chest holding the item, opened once (its own flag); "chest:<item>@<flag>" lies hidden
##                    until the flag is set (under water that drains). Its flag counts the map's chests in reading
##                    order; a "#<n>" on the end gives it number n instead (to keep a moved chest's save flag), and
##                    the others count without it.
##   "switch:<n>"     lever n of the room's "puzzle" (tide_puzzles.gd)
## Returns true if it was one.
static func _fixture(m: Dictionary, an: String, p: Vector2i, id: String) -> bool:
	if an.begins_with("lever:"):
		var flag := an.substr(6)
		m["levers"].append({"pos": p, "flag": flag, "info": m.get("lever_info", {}).get(flag, {})})
		return true
	if an.begins_with("chest:"):
		var spec := an.substr(6).get_slice("#", 0)
		var counted: int = m["chests"].filter(func(c: Dictionary) -> bool: return not c.get("numbered", false)).size()
		var numbered := an.contains("#")
		# (an "@flag" keeps it hidden until that flag is set; without one it's there from the start)
		m["chests"].append({"pos": p, "item": spec.get_slice("@", 0), "hidden_until": spec.get_slice("@", 1) if spec.contains("@") else "", "numbered": numbered,
			"flag": "chest_%s_%d" % [id, int(an.get_slice("#", 1)) if numbered else counted]})
		return true
	if an.begins_with("switch:"):
		m["switches"].append({"pos": p, "index": int(an.substr(7))})
		return true
	return false


# ================================================================ outdoor maps
static func _parse(id: String, src: Dictionary, flags: Dictionary) -> Dictionary:
	var flood := _flooded(src, flags)
	var rows: Array = flood["rows"]
	var h := rows.size()
	var w := 0
	for r in rows:
		w = maxi(w, String(r).length())
	var kind := "town" if WorldDB.is_town(id) else "route"
	# (the name its items, trainers, obstacles and puzzles keep their flags under: a desert section has its own)
	var fid: String = src.get("flag_id", id)
	var m := MapGen._new_map(id, kind, w, h)
	m["anchors"] = src.get("anchor_tiles", {}).duplicate()
	m["openings"] = {}
	m["handmade"] = true
	m["obstacles"] = {}
	m["shards"] = []
	m["gate_tiles"] = []
	m["pushables"] = {}
	m["log_bridges"] = []
	m["fence_styles"] = {}
	m["haze"] = bool(src.get("haze", false))
	_keep_floods(m, src, flood)
	for key in ["ornate_bridges", "bridge_rise", "bridge_camber", "bridge_rails", "tall_trees", "low_trees", "rock_scatter",
			"natural_edges", "rugged_cliffs", "cliff_dressing", "exit_woods", "north_climb"]:
		if src.has(key):
			m[key] = src[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = fid.hash()
	var letters := {}
	var ents := []
	var obst_chars := {}
	# The map's commonest ground is laid first and its tiles skipped: grass, or sand on a map made of it (the Scaraba
	# Desert, "sand_fill").
	var fill := 95 if src.get("sand_fill", false) else 46
	if fill == 95:
		var sand: PackedByteArray = m["grid"]
		sand.fill(MapGen.SAND)
		m["grid"] = sand
	for y in h:
		var row: String = rows[y]
		var n := row.length()
		for x in w:
			if x < n and row.unicode_at(x) == fill:
				continue
			var ch := row[x] if x < n else "T"
			var p := Vector2i(x, y)
			if TILE_CHARS.has(ch):
				MapGen.set_t(m, x, y, TILE_CHARS[ch])
				if ch in ["z", "q"]:
					m["fence_styles"][p] = "fence" if ch == "z" else "stone_fence"
			elif BUILDING_LETTERS.has(ch):
				letters[p] = ch
				MapGen.set_t(m, x, y, MapGen.BUILDING)
			elif WorldDB.OBSTACLES.has(ch):
				obst_chars[p] = ch
				MapGen.set_t(m, x, y, MapGen.OBSTACLE)
			elif ch == "&":
				m["gate_tiles"].append(p)
				MapGen.set_t(m, x, y, MapGen.GATE)
			elif ch in ENTITY_CHARS:
				ents.append([ch, p])
			elif PUSHABLE_CHARS.has(ch):
				m["pushables"][p] = {"kind": PUSHABLE_CHARS[ch]}
				MapGen.set_t(m, x, y, MapGen.ICE if ch == "e" else MapGen.GRASS)
			else:
				MapGen.set_t(m, x, y, MapGen.GRASS)
	for e in ents:
		var p: Vector2i = e[1]
		MapGen.set_t(m, p.x, p.y, _infer_floor(m, p))
	# cliffs and ramps (elevation.gd)
	if src.has("heights"):
		var heights: Array = src["heights"]
		if src.has("height_states"):
			var state: Dictionary = src["height_states"]
			var symbols: Dictionary = state["wet" if flags.get(state["flag"], false) else "dry"]
			heights = heights.duplicate()
			for y in heights.size():
				for symbol in symbols:
					heights[y] = String(heights[y]).replace(symbol, symbols[symbol])
		Elev.parse(m, heights)
		_cut_ledges(m)
		if src.has("rope_bridge"):
			_rope_bridge(m, src["rope_bridge"], heights, flags)
	# "walls": the cliffs are drawn as dressed-stone retaining walls (a city's), not rock
	if src.has("cliffs"):
		m["cliffs"] = src["cliffs"]
	for setting in ["outskirt_houses", "outskirt_scale", "scenery_houses", "street_props", "prop_clearance", "shoreline", "water_drop", "rocky_beach", "style", "town_wall", "palm_groves", "backdrop_boulders", "dead_groves", "big_rocks", "flush_doorsteps"]:
		if src.has(setting):
			m[setting] = src[setting]
	for p in m["pushables"]:
		if MapGen.get_t(m, p.x, p.y) != MapGen.ICE:
			MapGen.set_t(m, p.x, p.y, _infer_floor(m, p))
	# a solved push puzzle keeps its blocks where you left them
	if not m["pushables"].is_empty() and flags.get("puzzle_" + fid, false) and typeof(flags.get("pushed_" + fid, null)) == TYPE_ARRAY:
		m["pushables"] = {}
		for e2 in flags["pushed_" + fid]:
			m["pushables"][Vector2i(int(e2[0]), int(e2[1]))] = {"kind": String(e2[2])}

	# obstacles: connected groups of the same character, each with its own "cleared" flag
	var seen_o := {}
	var gi := 0
	for y in h:
		for x in w:
			var p0 := Vector2i(x, y)
			if not obst_chars.has(p0) or seen_o.has(p0):
				continue
			var ch: String = obst_chars[p0]
			var comp := _flood(p0, func(q): return obst_chars.get(q, "") == ch, seen_o)
			var info: Dictionary = WorldDB.OBSTACLES[ch]
			var flag := "obst_%s_%d" % [fid, gi]
			var group := {"id": gi, "char": ch, "kind": info["kind"], "name": info["name"], "elements": info["elements"], "flag": flag, "tiles": comp}
			if flags.get(flag, false):
				for q in comp:
					MapGen.set_t(m, q.x, q.y, CLEAR_TO.get(info["clear"], MapGen.PATH))
				if info["kind"] == "broken_bridge":
					m["log_bridges"].append(comp)
			else:
				for q in comp:
					m["obstacles"][q] = group
			gi += 1

	# push puzzles draw their walls plain, so the maze is easy to read
	if src.has("puzzle_area"):
		var pa: Array = src["puzzle_area"]
		m["puzzle_area"] = Rect2i(int(pa[0]), int(pa[1]), int(pa[2]), int(pa[3]))
	# story gate
	var gate: Dictionary = src.get("gate", {})
	if not gate.is_empty():
		m["gate"] = gate
		if flags.get(gate["flag"], false):
			for q in m["gate_tiles"]:
				MapGen.set_t(m, q.x, q.y, MapGen.PATH)
			m["gate_tiles"] = []
		else:
			for q in m["gate_tiles"]:
				m["signs"][q] = gate["text"]

	# buildings: connected rectangles of one letter
	var hidden: Dictionary = src.get("hidden", {})
	var seen := {}
	var idx := 0
	var plots := []
	for y in h:
		for x in w:
			var p0 := Vector2i(x, y)
			if not letters.has(p0) or seen.has(p0):
				continue
			var letter: String = letters[p0]
			var comp := _flood(p0, func(q): return letters.get(q, "") == letter, seen)
			var minp: Vector2i = comp[0]
			var maxp: Vector2i = comp[0]
			for c in comp:
				minp = Vector2i(mini(minp.x, c.x), mini(minp.y, c.y))
				maxp = Vector2i(maxi(maxp.x, c.x), maxi(maxp.y, c.y))
			var sz := maxp - minp + Vector2i.ONE
			if hidden.has(letter) and not flags.get(hidden[letter], false):
				for c in comp:
					MapGen.set_t(m, c.x, c.y, MapGen.GRASS)
				m["hidden_spot"] = minp + sz / 2
				continue
			plots.append({"shop": BUILDING_LETTERS[letter], "pos": minp, "size": sz})
	# Authored ordering keeps saved interior ids and seeded room layouts stable when a town is rearranged.
	var order := {}
	if src.has("building_order"):
		for entry in src["building_order"]:
			order[Vector2i(int(entry[0]), int(entry[1]))] = order.size()
		plots.sort_custom(func(a, b): return int(order.get(a["pos"], 999)) < int(order.get(b["pos"], 999)))
	for plot in plots:
		# "keep_order_ids": an ordered slot left empty (the Scaraba Desert's first, where Valkoog's temple stood before
		# the temple had a map of its own) keeps its id and seed, so the others keep theirs
		while src.get("keep_order_ids", false) and idx < int(order.get(plot["pos"], idx)):
			rng.randi()
			idx += 1
		_add_building(m, plot["shop"], plot["pos"], plot["size"], rng, id, idx)
		var appearance: Dictionary = src.get("building_looks", {}).get(str(idx), {})
		for key in appearance:
			if key == "door":
				# an entrance placed along the front rather than in its middle (the long hotel's, at its east end)
				var was: Vector2i = m["buildings"].back()["door"]
				MapGen.set_t(m, was.x, was.y, MapGen.BUILDING)
				MapGen.set_t(m, appearance["door"].x, appearance["door"].y, MapGen.DOOR)
			m["buildings"].back()[key] = appearance[key]
		# (a home given a name of its own is still someone's: "Mira's Seaview Villa"; a hotel, or a house plot given
		# rooms of its own (Dustwell's jail and dance studio), is nobody's home)
		var nb: Dictionary = m["buildings"].back()
		if nb.get("well", false):
			# (Dustwell's is boarded over until Deputy Rusk's key opens it; a "dry" well, Scaraba's, has no lock)
			nb["well_locked"] = not nb.get("dry", false) and not bool(flags.get("well_unlocked", false))
		if nb.get("cliff_cave", false):
			var cliff: Vector2i = nb["door"] + Vector2i.UP
			if not m.has("cliff_openings"):
				m["cliff_openings"] = {}
			for dx in range(-1, 2):
				m["cliff_openings"][cliff + Vector2i(dx, 0)] = cliff.x + 0.5
		if nb.get("hotel", false) or appearance.has("rooms"):
			nb.erase("owner")
		elif appearance.has("name") and nb.has("owner") and not "'s " in String(nb["name"]):
			nb["name"] = "%s's %s" % [nb["owner"], nb["name"]]
		idx += 1
	# a town without a Beast Center (Kelpwick) uses its arena for healing and the default arrival
	if not m.has("center_front"):
		for b in m["buildings"]:
			if b["shop"] == "arena":
				m["center_front"] = b["door"] + Vector2i(0, 1)

	# statue (top-left of the 2x2 block)
	var laid: PackedByteArray = m["grid"]
	var first_statue := laid.find(MapGen.STATUE)
	if first_statue >= 0 and WorldDB.TOWNS.has(id):
		m["statue"] = {"pos": Vector2i(first_statue % w, first_statue / w), "race": WorldDB.TOWNS[id]["mascot"]}
		m["plaza"] = Vector2i(first_statue % w + 1, first_statue / w)

	# signs and lamps (reading order)
	var sign_texts: Array = src.get("signs", [])
	var si := 0
	for i in laid.size():
		var c := laid[i]
		if c != MapGen.SIGN and c != MapGen.LAMP:
			continue
		var at := Vector2i(i % w, i / w)
		if c == MapGen.SIGN:
			m["signs"][at] = sign_texts[si] if si < sign_texts.size() else "A weathered sign."
			si += 1
		else:
			m["lamps"].append(at)

	# entities (reading order)
	var anchor_names: Dictionary = src.get("anchors", {})
	var trainers := []
	var item_k := 0
	var shard_k := 0
	var fixed_k := {}
	for e in ents:
		var ch: String = e[0]
		var p: Vector2i = e[1]
		if ch == "@":
			var villager := _villager(p, rng)
			# Resolve placement after generating the look, preserving seeded identities when someone moves.
			var placement: Dictionary = src.get("villager_placements", {}).get("%d,%d" % [p.x, p.y], {})
			if placement.has("pos"):
				villager["pos"] = Vector2i(int(placement["pos"][0]), int(placement["pos"][1]))
			if placement.has("facing"):
				villager["facing"] = Vector2i(int(placement["facing"][0]), int(placement["facing"][1]))
			if placement.has("wander"):
				villager["wander"] = bool(placement["wander"])
			m["npcs"].append(villager)
		elif FACING.has(ch):
			trainers.append([p, FACING[ch]])
		elif ch == "$":
			m["items"].append({"pos": p, "item": _item_for(id, rng), "flag": "item_%s_%d" % [fid, item_k]})
			item_k += 1
		elif ch == "*":
			m["shards"].append({"pos": p, "flag": "shard_%s_%d" % [fid, shard_k]})
			shard_k += 1
		elif ch == "P":
			m["spawns"]["start"] = p
		elif anchor_names.has(ch):
			var an: String = anchor_names[ch]
			if an.begins_with("item:"):
				# a fixed item lying on the ground (e.g. the logs for the footbridge), each with its own flag
				var item_id := an.substr(5)
				var k: int = fixed_k.get(item_id, 0)
				fixed_k[item_id] = k + 1
				m["items"].append({"pos": p, "item": item_id, "flag": "item_%s_%s_%d" % [fid, item_id, k]})
			elif _fixture(m, an, p, fid):
				pass
			else:
				m["anchors"][an] = p
	if WorldDB.ROUTES.has(id):
		var r: Dictionary = WorldDB.ROUTES[id]
		var legion_idx: int = src.get("legion", -2)
		var bard: Dictionary = WorldDB.BARDS.get(id, {})
		for k in trainers.size():
			var legion: bool = legion_idx == -1 or legion_idx == k
			var t := MapGen._make_trainer(fid, k, trainers[k][0], trainers[k][1], _trainer_route(r), legion, rng)
			if not legion and not bard.is_empty() and int(bard["index"]) == k:
				_make_bard(t, bard)
			m["npcs"].append(t)
		m["encounter"] = {"races": r["races"], "lv": r["lv"], "rate": 0.11, "ghosts": r.get("ghosts", 0.0), "after_flute": r.get("after_flute", false)}
		if r.has("pack"):
			m["encounter"]["pack"] = r["pack"]
		if r.has("beasts"):
			m["encounter"]["beasts"] = r["beasts"]

	# a town's catching ground (Bellerive's park): wild beasts live only inside it, never in the streets
	if src.has("meadow"):
		var md: Dictionary = src["meadow"]
		m["encounter"] = {"races": md["races"], "lv": md["lv"], "rate": 0.11, "ghosts": 0.0, "after_flute": true, "pack": 1}
		# a ring round "center" (radius tiles), or a fenced park's "rect" [x0, y0, x1, y1]
		var mc := Vector2(float(md.get("center", [0, 0])[0]), float(md.get("center", [0, 0])[1]))
		var mr: Array = md.get("rect", [])
		var area := {}
		for y in h:
			for x in w:
				var inside := Vector2(x, y).distance_to(mc) <= float(md.get("radius", 0.0)) if mr.is_empty() else \
					(x >= int(mr[0]) and y >= int(mr[1]) and x <= int(mr[2]) and y <= int(mr[3]))
				if inside and MapGen.walkable(MapGen.get_t(m, x, y)):
					area[Vector2i(x, y)] = true
		m["wild_area"] = area
	# a building standing in the water (a fishery on the docks) stands on planks over it
	var over := {}
	for b in m["buildings"]:
		if not b["shop"] in ["decor", "fishery"] and not b.get("over_water", false):
			continue
		var wet := false
		for y in range(int(b["y"]) - 1, int(b["y"]) + int(b["d"]) + 1):
			for x in range(int(b["x"]) - 1, int(b["x"]) + int(b["w"]) + 1):
				if MapGen.get_t(m, x, y) == MapGen.WATER:
					wet = true
		if wet:
			if b["shop"] == "decor":
				b["name"] = "Fishery"
			for y in range(int(b["y"]), int(b["y"]) + int(b["d"])):
				for x in range(int(b["x"]), int(b["x"]) + int(b["w"])):
					over[Vector2i(x, y)] = true
	if not over.is_empty():
		m["over_water"] = over
	m["fish_spots"] = _fish_spots(id, m, src.get("fish_spots", []))
	# each spot's patch of water: FISH_AREA x FISH_AREA tiles round it, where the fish bite best
	var areas := {}
	for c in m["fish_spots"]:
		for dy in range(-1, FISH_AREA - 1):
			for dx in range(-1, FISH_AREA - 1):
				areas[Vector2i(c.x + dx, c.y + dy)] = true
	m["fish_areas"] = areas
	m["boats"] = src.get("boats", [])
	# a boat that crosses: while its flag is set it's moored at the far side, its crew beside it
	var moor: Dictionary = src.get("moored_across", {})
	if not moor.is_empty() and flags.get(moor["flag"], false):
		m["boats"] = moor["boats"]
		for a in moor.get("anchor_tiles", {}):
			m["anchors"][a] = moor["anchor_tiles"][a]
	if src.has("beached_hull") and not flags.get("river_restored", false):
		m["beached_hull"] = src["beached_hull"]
	# exits along each connected edge
	var edges := WorldDB.town_edges(id) if WorldDB.TOWNS.has(id) else WorldDB.route_edges(id)
	for dir in edges:
		var target: String = edges[dir]
		var tiles := _edge_tiles(m, dir)
		m["openings"][dir] = tiles
		if tiles.is_empty():
			push_warning("Map %s has no exit on its %s edge" % [id, dir])
			continue
		var arrive := WorldDB.arrival_edge(id, target, WorldDB.opposite(dir))
		for t in tiles:
			m["exits"][t] = {"to": target, "spawn": arrive}
		m["spawns"][dir] = _spawn_inside(m, tiles, dir)
	if m.has("center_front"):
		m["spawns"]["center"] = m["center_front"]
	m["spawns"]["skytower"] = m.get("skytower_front", m.get("center_front", Vector2i(-1, -1)))
	if not m["spawns"].has("start"):
		m["spawns"]["start"] = m["spawns"].get("center", m["spawns"].values()[0] if m["spawns"].size() > 0 else Vector2i(w / 2, h / 2))
	if not m.has("plaza"):
		m["plaza"] = m["spawns"]["start"]
	for a in m["anchors"]:
		if a == "dock":
			m["spawns"]["dock"] = m["anchors"][a]
	if WorldDB.TOWNS.has(id):
		_add_payphone(m)
	WeaponObstacles.place(m, src.get("weapon_obstacles", []), flags)
	return m


## An east-west rope bridge uses the bank elevation for movement and the original canyon floor for terrain.
static func _rope_bridge(m: Dictionary, bridge: Dictionary, heights: Array, flags: Dictionary) -> void:
	var start: Vector2i = bridge["start"]
	var span: int = bridge["span"]
	var mended := bool(flags.get(bridge["flag"], false))
	m["rope_bridge"] = bridge.merged({"mended": mended, "level": Elev.surface(m, start + Vector2i.LEFT)})
	m["rope_bridge_tiles"] = {}
	for x in range(start.x, start.x + span):
		m["rope_bridge_tiles"][Vector2i(x, start.y)] = true
		MapGen.set_t(m, x, start.y, MapGen.BRIDGE if mended else MapGen.OBSTACLE)
	if mended:
		m["terrain_elevation"] = m["elev"]
		var deck_heights := heights.duplicate()
		var row: String = deck_heights[start.y]
		deck_heights[start.y] = row.substr(0, start.x) + row[start.x - 1].repeat(span) + row.substr(start.x + span)
		Elev.parse(m, deck_heights)


## Nobody stands on a diagonal cliff's tile (elevation.gd): open ground there becomes a LEDGE, its own ground kept in
## m["ledges"] for drawing. (Trees, hedges and rocks keep their kind and stand on the high half.)
static func _cut_ledges(m: Dictionary) -> void:
	var ledges := {}
	var w := int(m["w"])
	var dir: PackedByteArray = m["elev"]["dir"]
	# (diagonal tiles only: a quick pass over the elevation's directions finds them)
	for i in dir.size():
		if dir[i] < Elev.DIAG_NW:
			continue
		var x := i % w
		var y := i / w
		var t := MapGen.get_t(m, x, y)
		if MapGen.walkable(t):
			ledges[Vector2i(x, y)] = t
			MapGen.set_t(m, x, y, MapGen.LEDGE)
	m["ledges"] = ledges


## A red payphone a few steps from the town's square (see phone.gd), on open paving: the nearest tile to the square's
## middle, clear of the statue, with every tile round it free to walk on (so it never blocks the way) and nothing
## there that matters: a door, a sign, a person, an exit, a spawn.
static func _add_payphone(m: Dictionary) -> void:
	var mid := Vector2(m["plaza"]) + Vector2(0.0, 1.0) if not m["statue"].is_empty() else Vector2(m["plaza"])
	var taken := {}
	for b in m["buildings"]:
		taken[Vector2i(b["door"])] = true
		taken[Vector2i(b["door"]) + Vector2i(0, 1)] = true
	for n in m["npcs"]:
		taken[n["pos"]] = true
	for it in m["items"]:
		taken[it["pos"]] = true
	for t in m["exits"].keys() + m["signs"].keys() + m["spawns"].values() + m["anchors"].values():
		taken[t] = true
	var best := Vector2i(-1, -1)
	var best_d := INF
	for y in range(int(mid.y) - 6, int(mid.y) + 7):
		for x in range(int(mid.x) - 7, int(mid.x) + 8):
			var p := Vector2i(x, y)
			var d := (Vector2(p) + Vector2(0.5, 0.5)).distance_to(mid)
			if d < 2.6 or d >= best_d or not MapGen.get_t(m, x, y) in [MapGen.PLAZA, MapGen.PATH]:
				continue
			var open := true
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var q: Vector2i = p + Vector2i(dx, dy)
					if taken.has(q) or not MapGen.walkable(MapGen.get_t(m, q.x, q.y)):
						open = false
					# (all round it on the same level ground: never at a cliff's edge or on a ramp)
					elif Elev.ramp_dir(m, q) != Vector2i.ZERO or not is_equal_approx(Elev.surface(m, q), Elev.surface(m, p)):
						open = false
			if open:
				best = p
				best_d = d
	if best.x >= 0:
		MapGen.set_t(m, best.x, best.y, MapGen.STREET_PROP)
		m["payphone"] = best


## How many tiles across each fishing spot's patch of rippling water is.
const FISH_AREA := 4


## Where the water ripples and the fish bite (fishing.gd): the map's own spots, and a few more by the shore or a pier,
## well apart (the same ones every time). Each is the middle of a FISH_AREA-square patch (see "fish_areas").
static func _fish_spots(id: String, m: Dictionary, given: Array) -> Dictionary:
	var out := {}
	for g in given:
		out[Vector2i(int(g[0]), int(g[1]))] = true
	var cands := []
	for y in range(1, int(m["h"]) - 1):
		for x in range(1, int(m["w"]) - 1):
			# (not the sea in a diagonal cliff's tile: half of it is land)
			if MapGen.get_t(m, x, y) != MapGen.WATER or Elev.diagonal(m, Vector2i(x, y)) != 0:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var c := MapGen.get_t(m, x + d.x, y + d.y)
				if c != MapGen.WATER and (MapGen.walkable(c) or c == MapGen.BRIDGE):
					cands.append(Vector2i(x, y))
					break
	var rng := RandomNumberGenerator.new()
	rng.seed = (id + ":fish").hash()
	var tries := 0
	while out.size() < 3 + given.size() and not cands.is_empty() and tries < 60:
		tries += 1
		var q: Vector2i = cands[rng.randi_range(0, cands.size() - 1)]
		var far := true
		for o in out:
			if Vector2(q - o).length() < 7.0:
				far = false
		if far:
			out[q] = true
	return out


## A trainer who plays a flute song in battle.
static func _make_bard(t: Dictionary, bard: Dictionary) -> void:
	t["cls"] = "Bard"
	t["name"] = bard["name"]
	t["song"] = bard["song"]
	t["flute_skill"] = bard["skill"]
	t["encore"] = true
	t["look"]["hat"] = "#8a3aa0"
	t["look"]["outfit"] = "coat"
	t["lines"] = ["Ah, an audience! Let me play you something while my beasts do the fighting!"]
	t["defeat"] = "Bravo! You battle the way a virtuoso plays."


static func _flood(start: Vector2i, same: Callable, seen: Dictionary) -> Array:
	var comp := [start]
	seen[start] = true
	var qi := 0
	while qi < comp.size():
		var p: Vector2i = comp[qi]
		qi += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + d
			if not seen.has(q) and same.call(q):
				seen[q] = true
				comp.append(q)
	return comp


static func _trainer_route(r: Dictionary) -> Dictionary:
	var rr := r.duplicate()
	rr["trainers"] = 1
	return rr


static func _item_for(id: String, rng: RandomNumberGenerator) -> String:
	var pool := ["minor_potion", "potion", "remedy_herb", "fire_bomb", "revival_seed", "calm_incense", "haste_tonic", "mega_potion", "training_candy"]
	var tier := 0
	if WorldDB.TOWNS.has(id):
		tier = WorldDB.town_tier(id)
	else:
		var lv: Array = WorldDB.ROUTES.get(id, {"lv": [2, 5]})["lv"]
		tier = int(lv[0]) / 6
	return pool[clampi(rng.randi_range(0, 2) + tier / 2, 0, pool.size() - 1)]


static func _villager(p: Vector2i, rng: RandomNumberGenerator) -> Dictionary:
	return {"kind": "villager", "pos": p, "look": MapGen.random_look(rng),
		"facing": [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)][rng.randi_range(0, 2)],
		"name": WorldDB.TRAINER_NAMES[rng.randi_range(0, WorldDB.TRAINER_NAMES.size() - 2)], "seed": rng.randi(), "wander": true}


## What each town calls a home, for its houses' names ("Wren's Cottage"); elsewhere "House".
const HOME_WORDS := {
	"caccoon": "Cottage", "tidewater": "Townhouse", "shellhaven": "Villa", "kelpwick": "Hut", "dustwell": "Homestead",
	"sundown": "Adobe", "copperpick": "Cabin", "cogsworth": "Flat", "emberfall": "Lodge", "vinehollow": "Hut",
	"riverbend": "House", "gravenmoor": "Cottage",
}


## The shops' own names, town by town, in each town's flavour (map letters' generic names are MapGen.SHOP_NAMES).
const SHOP_TITLES := {
	"caccoon": {"apothecary": "Driftwood Remedies"},
	"tidewater": {"apothecary": "Fleur-de-Lis Apothecary", "beast_gear": "Quayside Beast Outfitters",
		"bookstore": "Balcony Books", "cafe": "Café du Port"},
	"dustwell": {"apothecary": "Cactus Flower Remedies", "fortune": "Madame Opal's Parlour"},
	"sundown": {"apothecary": "Sagebrush Apothecary", "trainer_gear": "Caravan Trail Outfitters",
		"bookstore": "Sun Gate Books", "cafe": "Mesa Café"},
	"copperpick": {"apothecary": "Lantern & Lode Remedies", "dojo": "Iron Peak Dojo"},
	"cogsworth": {"apothecary": "Brass Mortar Apothecary", "beast_gear": "Cog & Collar Beast Outfitters",
		"trainer_gear": "Gaslight Trainer Outfitters", "bookstore": "Gearwheel Books", "cafe": "Steam & Saucer Café",
		"museum": "Brassworks Bestiary Museum"},
	"emberfall": {"apothecary": "Hot Spring Remedies", "bookstore": "Cinder Leaf Books", "dojo": "Ember Fist Dojo"},
	"vinehollow": {"apothecary": "Rootwood Apothecary", "beast_gear": "Canopy Beast Outfitters",
		"trainer_gear": "Liana Trail Outfitters"},
	"riverbend": {"apothecary": "Willow Bank Apothecary", "beast_gear": "Ferryman's Beast Outfitters",
		"bookstore": "Lily Pad Books", "cafe": "Millwheel Café", "music_hall": "Willowsong Music Hall",
		"fortune": "Madame Opal's Parlour", "museum": "Riverstone Bestiary Museum"},
	"gravenmoor": {"apothecary": "Nightshade Apothecary", "trainer_gear": "Lantern Hollow Outfitters"},
}


static func _add_building(m: Dictionary, shop: String, pos: Vector2i, sz: Vector2i, rng: RandomNumberGenerator, map_id: String, idx: int) -> void:
	var door := Vector2i(pos.x + sz.x / 2, pos.y + sz.y - 1)
	if shop == "kennel":
		# a kennel barn is its plot's eastern five tiles, its doors in the middle of them; the rest is its paddock
		# (barn_builder.gd)
		door.x = pos.x + sz.x - 3
	var b := {"shop": shop, "name": MapGen.SHOP_NAMES.get(shop, shop), "x": pos.x, "y": pos.y, "w": sz.x, "d": sz.y, "door": door,
		"roof": MapGen.ROOF.get(shop, "#a05a40"), "town": map_id, "seed": rng.randi(), "height": 2.6 if sz.y >= 4 else 2.2,
		"index": idx, "interior": "%s#%d" % [map_id, idx]}
	# never a bare "Apothecary" or "Café": each town's shops have names of their own (SHOP_TITLES); the Beast
	# Centers and Sky Towers are chains and keep theirs, with the town under them
	b["name"] = String(SHOP_TITLES.get(map_id, {}).get(shop, b["name"]))
	match shop:
		"bookstore":
			if map_id == "caccoon":
				b["name"] = "Cocoon Cove Library"
		"home":
			b["name"] = "Your Home"
		"arena":
			b["name"] = WorldDB.map_name(map_id) + " Arena"
			b["height"] = 3.2
		"electronics":
			b["name"] = "Sparkwire Electronics"
		"skytower":
			b["name"] = "Sky Tower"
		"ceo_tower":
			b["name"] = "Gearheart Tower"
		"cathedral":
			b["name"] = "Gravenmoor Cathedral"
		"hideout":
			b["name"] = "Jackals' Hideout"
			if map_id == "route6":
				# the old way into the beavers' cave, caved in: the cave is reached down Dustwell's well now
				b["name"] = "Caved-in Tunnel"
				b["rooms"] = ["collapsed_tunnel"]
				b["sealed_tunnel"] = true
		"cabin":
			b["name"] = "Old Hal's Cabin"
		"kennel":
			b["name"] = "Pip's Kennel Barn"
		"uncle":
			b["name"] = "Uncle Rafe's House"
		"house":
			# never just "House": whose it is, in the town's own word for a home ("Wren's Cottage", "Kai's Hut"); the
			# first person you meet inside is that owner (_interior)
			var taken: Dictionary = m.get("owners", {})
			var names: Array = WorldDB.TRAINER_NAMES.slice(0, WorldDB.TRAINER_NAMES.size() - 1)
			var pick := posmod(int(b["seed"]), names.size())
			while taken.has(names[pick]) and taken.size() < names.size():
				pick = (pick + 1) % names.size()
			taken[names[pick]] = true
			m["owners"] = taken
			b["owner"] = names[pick]
			b["name"] = "%s's %s" % [names[pick], String(HOME_WORDS.get(map_id, "House"))]
			if map_id == "cogsworth" and not m.get("marlyse_home", false):
				m["marlyse_home"] = true
				b["owner"] = "Marlyse"
				b["name"] = "Marlyse's Flat"
		"fishery":
			b["name"] = "Gil's Fishing Shack"
		"shack":
			b["name"] = "Cliffside Shack"
		"temple":
			var tk := WorldDB.ROUTES.get(map_id, {}).get("temple", "water") as String
			b["temple"] = tk
			b["name"] = WorldDB.TEMPLES[tk]["name"]
			b["glow"] = WorldDB.TEMPLES[tk]["glow"]
	if shop != "decor":
		MapGen.set_t(m, door.x, door.y, MapGen.DOOR)
	m["buildings"].append(b)
	if shop == "center" and not m.has("center_front"):
		m["center_front"] = door + Vector2i(0, 1)
	if shop == "skytower":
		m["skytower_front"] = door + Vector2i.DOWN
		if map_id == "kelpwick":
			var stairs := door + Vector2i(2, 0)
			b["exterior_spiral"] = true
			MapGen.set_t(m, stairs.x, stairs.y, MapGen.PATH)
			m["exits"][stairs] = {"to": floor_id(b["interior"], 2), "spawn": "from_spiral",
				"spiral": true, "approach": stairs + Vector2i.DOWN}
			m["spawns"]["from_spiral"] = stairs + Vector2i.DOWN
			m["spiral_building"] = b


static func _infer_floor(m: Dictionary, p: Vector2i) -> int:
	var counts := {}
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var c := MapGen.get_t(m, p.x + d.x, p.y + d.y)
		if c in [MapGen.PATH, MapGen.PLAZA, MapGen.SAND, MapGen.BRIDGE, MapGen.GRASS, MapGen.FLOWERS, MapGen.TALL]:
			if c == MapGen.FLOWERS:
				c = MapGen.GRASS
			counts[c] = int(counts.get(c, 0)) + 1
	var best := MapGen.GRASS
	var best_n := 0
	for c in counts:
		if counts[c] > best_n or (counts[c] == best_n and c != MapGen.TALL):
			best = c
			best_n = counts[c]
	return best


static func _edge_tiles(m: Dictionary, dir: String) -> Array:
	var w: int = m["w"]
	var h: int = m["h"]
	var out := []
	match dir:
		"north":
			for x in range(1, w - 1):
				out.append(Vector2i(x, 0))
		"south":
			for x in range(1, w - 1):
				out.append(Vector2i(x, h - 1))
		"west":
			for y in range(1, h - 1):
				out.append(Vector2i(0, y))
		"east":
			for y in range(1, h - 1):
				out.append(Vector2i(w - 1, y))
	return out.filter(func(t): return MapGen.walkable(MapGen.get_t(m, t.x, t.y)))


static func _inward(dir: String) -> Vector2i:
	return {"north": Vector2i(0, 1), "south": Vector2i(0, -1), "west": Vector2i(1, 0), "east": Vector2i(-1, 0)}[dir]


## The way into the room from a doorway in its wall at `t`: towards the floor beside it.
static func _into_room(m: Dictionary, t: Vector2i) -> Vector2i:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var q: Vector2i = t + d
		var c := MapGen.get_t(m, q.x, q.y)
		# (a door can open onto water that later drains)
		if q.x > 0 and q.y > 0 and q.x < m["w"] - 1 and q.y < m["h"] - 1 and (MapGen.walkable(c) or m.get("flood_wet", {}).has(q)) and c != MapGen.IDOOR:
			return d
	return Vector2i(0, 1)


static func _spawn_inside(m: Dictionary, tiles: Array, dir: String) -> Vector2i:
	var mid: Vector2i = tiles[tiles.size() / 2]
	for k in [2, 1, 0]:
		var q: Vector2i = mid + _inward(dir) * k
		if MapGen.walkable(MapGen.get_t(m, q.x, q.y)):
			return q
	return mid


# ================================================================ interiors
## The room template names a building uses, one per floor.
static func room_set(b: Dictionary) -> Array:
	var shop: String = b["shop"]
	if shop == "decor":
		return []
	if b.get("town", "") == "kelpwick" and shop == "house":
		return ["studio_a"]
	if b.get("hotel", false):
		return ["hotel_lobby", "hotel_suite", "hotel_room", "hotel_hall_lower", "hotel_hall_upper", "hotel_pool", "hotel_gym", "hotel_ice_lower", "hotel_ice_upper", "hotel_room_upper"]
	if shop == "bookstore" and b.get("town", "") == "caccoon":
		return ["library"]
	if b.has("rooms"):
		return b["rooms"]
	if shop == "house":
		return InteriorMaps.HOUSES[int(b["seed"]) % InteriorMaps.HOUSES.size()]
	if shop == "temple":
		var t: Dictionary = WorldDB.TEMPLES[b.get("temple", "water")]
		return t.get("rooms", [t["room"]])
	return InteriorMaps.SHOP_ROOMS.get(shop, ["house_a"])


## A room of an adobe town's house or shop (Scaraba): warm sand plaster walls over a band of darker earth, glazed
## terracotta tiles underfoot (room_builder.gd _adobe decor). The Beast Center,
## arena and Sky Tower keep their own rooms.
static func _adobe_room(room: Dictionary) -> Dictionary:
	var r := room.duplicate(true)
	r["adobe"] = true
	r["wall"] = "#f3d6ac"
	var floors := {}
	var walls := {}
	for z in ["living", "bedroom", "kitchen", "bathroom", "hall", "shop", "back", "office", "wood", "stone", "diner"]:
		floors[z] = "floor_terracotta"
		walls[z] = "wall_plaster"
	r["floor_tex"] = floors
	r["wall_tex"] = walls
	return r


static func floor_of(id: String) -> int:
	return int(id.get_slice("@", 1)) if "@" in id else 1


static func floor_id(base: String, f: int) -> String:
	return base if f <= 1 else "%s@%d" % [base, f]


## Rooms the web dungeon builder previews (tools/debug/dungeon_export.gd): template key -> room, read in place of
## InteriorMaps' room of that key. Empty in the game.
static var preview_rooms := {}


static func _interior(id: String, flags: Dictionary) -> Dictionary:
	var base := id.get_slice("@", 0)
	var fl := floor_of(id)
	var parent := parent_of(base)
	var pm := load_map(parent, flags)
	var b := building_of(pm, int(base.get_slice("#", 1)))
	if b.is_empty():
		return pm
	var rooms := room_set(b)
	if rooms.is_empty():
		return pm
	var key: String = rooms[clampi(fl - 1, 0, rooms.size() - 1)]
	var room: Dictionary
	if preview_rooms.has(key):
		room = preview_rooms[key]
	elif key.begins_with("hotel_"):
		room = InteriorMaps.HOTEL_ROOMS[key]
	elif parent == "kelpwick":
		room = InteriorMaps.kelpwick_room(key)
	else:
		room = InteriorMaps.ROOMS[key]
	if parent == "shellhaven" and key in ["cafe", "apothecary"]:
		room = room.duplicate(true)
		room["floor_tex"] = {"shop": "floor_marble"}
	# ("no_adobe": a room of its own stone under an adobe house, the old dungeons under the castle museum)
	if pm.get("style", "") == "adobe" and not room.get("no_adobe", false) and not b["shop"] in ["center", "arena", "skytower", "kennel", "hideout", "temple"]:
		room = _adobe_room(room)
	if parent == "sundown" and not room.get("no_adobe", false):
		room = room.duplicate()
		room["scaraba_textiles"] = true
	# a rope bridge (the Dustwell Well's "bridges": symbol -> flag) is a gap until mended, then plain floor: a flood
	# that drains when its flag is set (room_builder.gd draws the planks or the broken ends)
	if room.has("bridges"):
		room = room.duplicate()
		var bridge_floods: Dictionary = (room.get("floods", {}) as Dictionary).duplicate()
		for ch in room["bridges"]:
			bridge_floods[ch] = {"flag": room["bridges"][ch], "wet": " ", "dry": "."}
		room["floods"] = bridge_floods
	var flood := _flooded(room, flags)
	var rows: Array = flood["rows"]
	# (a water puzzle's falls: tide_puzzles.gd)
	var puzzle: String = room.get("puzzle", "")
	var placed: Dictionary = TidePuzzles.place(puzzle, rows, flags) if puzzle != "" else {"rows": rows, "spots": {}}
	rows = placed["rows"]
	var h := rows.size()
	var w := String(rows[0]).length()
	var m := MapGen._new_map(id, "interior", w, h)
	_keep_floods(m, room, flood)
	m["puzzle"] = puzzle
	m["tide_cubby_open"] = puzzle == "maze" and TidePuzzles.cubby_open(flags)
	# (the treasure's cubby opens with the drain)
	m["tide_chest_open"] = puzzle == "maze" and TidePuzzles.solved(puzzle, flags)
	# (how far its panel stands lowered: a step for each lever already set right)
	m["tide_cubby_step"] = TidePuzzles.right_levers(puzzle, flags) if puzzle == "maze" else 0
	m["fall_spots"] = placed["spots"]
	# (the maze's falls drop through lattices; the checks see past a fall, which the levers can shift)
	m["lattices"] = {}
	for q: Vector2i in placed["spots"]:
		m["flood_wet"][q] = TidePuzzles.PUZZLES[puzzle]["flag"]
		if puzzle == "maze":
			m["lattices"][q] = true
	m["stone_doors"] = {}
	m["stone_panels"] = {}
	m["basins"] = {}
	m["bridges"] = {}
	for y in h:
		var raw := String(room["rows"][y])
		for x in w:
			if raw[x] in room.get("stone_doors", []):
				m["stone_doors"][Vector2i(x, y)] = true
				# (a stone door drawn as a flush panel in the wall: room_builder.gd _stone_panel)
				if raw[x] in room.get("stone_panels", []):
					m["stone_panels"][Vector2i(x, y)] = true
			if room.get("bridges", {}).has(raw[x]):
				m["bridges"][Vector2i(x, y)] = String(room["bridges"][raw[x]])
			# (the basins at the foot of a water puzzle's falls: not walked in, full or dry)
			if raw[x] == "_" and puzzle != "":
				m["basins"][Vector2i(x, y)] = true
	if room.has("heights"):
		Elev.parse(m, room["heights"], float(room.get("level_h", Elev.LEVEL_H)), int(room.get("top_level", 0)))
	elif room.has("dais"):
		# raised platforms (2026-11-15): their tiles one level up, their steps ramps up onto them
		Elev.parse(m, RoomBuilder.dais_heights(room, w, h), RoomBuilder.DAIS_H, 0)
	m["name"] = b["name"]
	m["building"] = b
	m["parent"] = parent
	# DunGen's prop turns, [[x, y, degrees]] by a piece's top-left tile (room_builder.gd furniture_layout)
	if room.has("prop_yaws"):
		var turns := {}
		for e in room["prop_yaws"]:
			turns[Vector2i(int(e[0]), int(e[1]))] = deg_to_rad(float(e[2]))
		room = room.duplicate()
		room["furniture_turns"] = turns
	m["room"] = room
	# (a previewed room can stand under its own name, "as_key", so story code tied to the room runs in a test)
	m["room_key"] = String(room.get("as_key", key))
	m["floor_num"] = fl
	# a stage room is one room of a building, seen whole like a stage set (no front wall, the camera still): its
	# set's other rooms are rooms, not floors
	m["stage"] = room.get("stage", false)
	m["stair_flights"] = room.get("stair_flights", false)
	m["floors"] = rooms.size() if not m["stage"] else 1
	m["biome"] = pm["biome"]
	m["anchors"] = room.get("anchor_tiles", {}).duplicate()
	# (words on a room's own pieces, tile -> text: the castle museum's placards)
	m["signs"].merge(room.get("signs", {}), true)
	# (a ladder lying fallen until its flag is set: the Dustwell Well's, down to the great chamber's floor 4)
	m["fallen_ladders"] = [m["anchors"]["fallen_ladder"]] if room.has("ladder_flag") and not flags.get(room["ladder_flag"], false) else []
	# (the Dustwell Well's ravines run with water once Dale has taught Water: well_cave.gd _ravine_water)
	m["well_flowing"] = room.get("well", false) and not room.get("dry", false) and bool(flags.get("well_restored", false))
	m["exhibits"] = {}
	m["shards"] = []
	m["furniture"] = {}
	m["staff_doors"] = {}
	m["balcony_doors"] = {}
	m["open_doors"] = {}
	# (a door built as a stone archway, the temples' portal, in any room: "arch_doors", DunGen's Stone archway)
	m["arch_doors"] = {}
	# a red telephone standing on the counter instead of on its own table (room "counter_phone": [x, y])
	if room.has("counter_phone"):
		m["counter_phone"] = Vector2i(int(room["counter_phone"][0]), int(room["counter_phone"][1]))
	m["zone_rows"] = room.get("zones", [])
	m["zone_default"] = room.get("zone", _default_zone(key, room))
	var dots := 0
	var tiles := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(b["seed"]) + fl * 101
	var npc_roles: Dictionary = room.get("npcs", {})
	# named spots the story puts its own people on (Youngster Kit in his cabin), as outdoors
	var anchor_names: Dictionary = room.get("anchors", {})
	var exhibit_k := 0
	var mats := []
	var ups := []
	var downs := []
	var item_k := 0
	var fixed_k := {}
	# doors through to the building's other rooms (each loaded on its own): symbol -> the room's template
	var door_rooms: Dictionary = room.get("doors", {})
	var links := {}
	var shut := {}
	# what's behind each locked door, in reading order
	var locked_texts: Array = room.get("locked", [])
	var locked_k := 0
	m["locked_text"] = {}
	for y in h:
		var row: String = rows[y]
		for x in w:
			var ch := row[x]
			var p := Vector2i(x, y)
			if door_rooms.has(ch):
				# (a flight of stairs can lead to another room too: down out of a drained pool, say)
				MapGen.set_t(m, x, y, MapGen.STAIRS_DOWN if ch == "<" else (MapGen.STAIRS_UP if ch == ">" else MapGen.IDOOR))
				links[p] = door_rooms[ch]
				# (a door that stays shut until its flag is set: Dibble's, in the Dustwell Well, opens with Nub's key)
				if room.get("locked_doors", {}).has(ch) and not flags.get(room["locked_doors"][ch], false):
					shut[p] = String(room["locked_doors"][ch])
				if ch in room.get("open_doors", []):
					m["open_doors"][p] = true
				if ch in room.get("arch_doors", []):
					m["arch_doors"][p] = true
				# (a staff door: room_builder.gd _doorway puts its STAFF ONLY plate on the leaf)
				if ch in room.get("staff_doors", []):
					m["staff_doors"][p] = true
			elif InteriorMaps.FURNITURE.has(ch):
				MapGen.set_t(m, x, y, MapGen.FURN)
				# (a room may dress one of its symbols as another kind: Rosa's desk is a "cash_desk")
				m["furniture"][p] = room.get("furniture_kinds", {}).get(ch, InteriorMaps.FURNITURE[ch])
			elif ROOM_CHARS.has(ch):
				MapGen.set_t(m, x, y, ROOM_CHARS[ch])
				if ch == "Z":
					m["staff_doors"][p] = true
				elif ch == "!":
					m["balcony_doors"][p] = true
				elif ch == "L" and locked_k < locked_texts.size():
					m["locked_text"][p] = locked_texts[locked_k]
					locked_k += 1
				if ch == ".":
					dots += 1
				elif ch == ":":
					tiles += 1
			elif ch == "P":
				MapGen.set_t(m, x, y, MapGen.IFLOOR)
				m["spawns"]["entry"] = p
			elif anchor_names.has(ch):
				MapGen.set_t(m, x, y, MapGen.IFLOOR)
				var an: String = anchor_names[ch]
				if an.begins_with("item:"):
					# a fixed item lying on the floor (the starter gear in the cliff shack), as outdoors
					var item_id := an.substr(5)
					var k: int = fixed_k.get(item_id, 0)
					fixed_k[item_id] = k + 1
					m["items"].append({"pos": p, "item": item_id, "flag": "item_%s_%s_%d" % [id, item_id, k]})
				elif _fixture(m, an, p, id):
					pass
				else:
					m["anchors"][an] = p
			elif npc_roles.has(ch):
				MapGen.set_t(m, x, y, MapGen.IFLOOR)
				var npc := _room_npc(npc_roles[ch], b, p, rng, id, ch, key)
				if npc.has("folk"):
					# (a named townsperson says what fits the story so far)
					npc["lines"] = ChatterDB.folk_lines(npc["folk"], flags)
				if npc.get("kind", "") == "leader":
					# (an arena master the story has rescued looks themself again)
					npc["look"] = WorldDB.arena_look(b["town"], flags, npc["look"])
					# (and one who is held somewhere isn't in the hall at all)
					# (loaded only once she is missed: it reads GameState, which the --script map checks lack)
					if b["town"] == "sundown" and flags.get("leader_missing", false) and load("res://scripts/story/scaraba_castle.gd").arena_shut():
						npc = {}
				# (the first resident on a house's ground floor is the one it's named after)
				if npc.get("kind", "") == "resident" and b.has("owner") and fl == 1 and not m.has("owner_placed"):
					npc["name"] = b["owner"]
					m["owner_placed"] = true
				elif npc.get("kind", "") == "resident" and npc.get("name", "") == b.get("owner", ""):
					# (and nobody else in it shares the owner's name)
					var others: Array = WorldDB.TRAINER_NAMES.slice(0, WorldDB.TRAINER_NAMES.size() - 1)
					npc["name"] = others[(others.find(npc["name"]) + 1 + rng.randi_range(0, others.size() - 3)) % others.size()]
				if not npc.is_empty():
					m["npcs"].append(npc)
			elif ch == "*":
				MapGen.set_t(m, x, y, MapGen.IFLOOR)
				m["shards"].append({"pos": p, "flag": "shard_%s_%d" % [id, m["shards"].size()]})
			elif ch == "$":
				MapGen.set_t(m, x, y, MapGen.IFLOOR)
				m["items"].append({"pos": p, "item": _item_for(parent, rng), "flag": "item_%s_%d" % [id, item_k]})
				item_k += 1
			else:
				MapGen.set_t(m, x, y, MapGen.IFLOOR)
			if ch == "e":
				m["exhibits"][p] = RaceDB.line_races()[(int(b["seed"]) + exhibit_k * 11 + WorldDB.town_tier(parent) * 3) % RaceDB.count()]
				exhibit_k += 1
			elif ch == "D":
				mats.append(p)
			elif door_rooms.has(ch):
				pass
			elif ch == ">":
				ups.append(p)
			elif ch == "<":
				downs.append(p)
	for fixture in room.get("fixtures", []):
		var p := Vector2i(int(fixture[0]), int(fixture[1]))
		# (the spa's sign hangs on the platform's railing, so its tile stays walkable; world.gd reads it from "furniture";
		# the healing spring itself is walked into by its front steps and soaked in, world.gd _soak)
		if not fixture[2] in ["hot_tub_sign", "hot_tub", "cell_door_open"]:
			MapGen.set_t(m, p.x, p.y, MapGen.FURN)
		m["furniture"][p] = fixture[2]
	for swimmer in room.get("swimmers", []):
		var p := Vector2i(int(swimmer[0]), int(swimmer[1]))
		m["npcs"].append(_room_npc("swimmer", b, p, rng, id, str(p), key))
	m["floor"] = "tile" if tiles > dots else "wood"
	var fcode := MapGen.ITILE if tiles > dots else MapGen.IFLOOR
	for y in h:
		for x in w:
			if MapGen.get_t(m, x, y) == MapGen.IFLOOR and String(rows[y])[x] != ".":
				MapGen.set_t(m, x, y, fcode)
	# someone standing on a rug stands ON the rug: their tile takes the floor around them
	var spots: Array = m["npcs"].filter(func(n): return not n.get("swim", false)).map(func(n): return n["pos"]) + m["anchors"].values()
	for it in m["items"] + m["shards"]:
		spots.append(it["pos"])
	if m["spawns"].has("entry"):
		spots.append(m["spawns"]["entry"])
	for q in spots:
		# (an anchor set in a wall, like the Temple of Tides' wave panel in its doorway, stays the wall; one over a gap,
		# like Dale's rowboat on its stream, stays the gap)
		if MapGen.get_t(m, q.x, q.y) in [MapGen.IWALL, MapGen.IWINDOW, MapGen.IDOOR, MapGen.LOCKED, MapGen.IVOID]:
			continue
		MapGen.set_t(m, q.x, q.y, floor_around(m, q, MapGen.get_t(m, q.x, q.y)))
	# the older furniture tiles are drawn as furniture too
	for y in h:
		for x in w:
			var fc := MapGen.get_t(m, x, y)
			var diner: bool = room.get("checker", false)
			if fc == MapGen.TABLE and diner:
				m["furniture"][Vector2i(x, y)] = "diner_table"
			elif FURNITURE_CODES.has(fc) and not m["furniture"].has(Vector2i(x, y)):
				# (dressed as the room's own kind if it names one for the letter: the concert hall's tables, the cots)
				m["furniture"][Vector2i(x, y)] = room.get("furniture_kinds", {}).get(String(rows[y])[x], FURNITURE_CODES[fc])
			# benches: the diner's are red leather booths
			elif fc == MapGen.BENCH and not room.get("open", false):
				m["furniture"][Vector2i(x, y)] = "booth" if diner else "bench"
			# (an ancient room's storage is a stone reliquary, world.gd _build_reliquary, not a computer)
			elif fc == MapGen.TERMINAL and not room.get("ancient", false):
				m["furniture"][Vector2i(x, y)] = "computer"
	# people face the middle of the room, or the table they're sitting at; never a wall
	# (staff stay facing out over their counters)
	# (a diner's patrons sit at their tables too)
	for n in m["npcs"]:
		if n.get("treadmill", false) or n.get("swim", false):
			continue # Keep runners facing their consoles; they never roam off the belt.
		var table := _table_beside(m, n["pos"])
		var raised := RoomBuilder.dais_at(m, n["pos"]) > 0.0
		if raised and n.get("kind", "") in ["villager", "resident", "patron"]:
			# on a raised platform (room "dais"), sitting on a floor cushion facing the room, with their tea or book
			n["facing"] = Vector2i(0, 1)
			n["wander"] = false
			n["sit"] = true
			n["floor_seat"] = true
			n["seat_height"] = 0.16
		elif n.get("kind", "") in ["villager", "resident", "patron"] or n.get("id", "") == "mom":
			if table != Vector2i.ZERO:
				# sitting there, on a chair (see world.gd seat), facing it or the way the room's seats all face (the
				# concert hall's face the stage)
				n["facing"] = table
				if room.has("seats_face"):
					n["facing"] = Vector2i(int(room["seats_face"][0]), int(room["seats_face"][1]))
				n["wander"] = false
				n["sit"] = true
			elif n.get("kind", "") != "patron":
				n["facing"] = room_facing(m, n["pos"])
				# visitors and people at home walk about the room (see world.gd _roam)
				if n.get("kind", "") in ["villager", "resident"]:
					n["roam"] = true
	m["spawn_face"] = {}
	m["front_doors"] = []
	for t in mats:
		m["exits"][t] = {"to": parent, "spawn": b["door"] + Vector2i(0, 1), "face": Vector2i(0, 1)}
		# a front door in a side (or back) wall is a doorway in it, and you come in facing the room
		if t.y < h - 1:
			MapGen.set_t(m, t.x, t.y, MapGen.IDOOR)
			m["front_doors"].append(t)
			m["spawn_face"]["entry"] = _into_room(m, t)
	for t in links:
		var to := rooms.find(links[t])
		if to < 0:
			push_warning("%s: a door to %s, which %s doesn't have" % [key, links[t], b["shop"]])
			continue
		m["exits"][t] = {"to": floor_id(base, to + 1), "spawn": "from_" + key, "room": links[t]}
		if shut.has(t):
			m["exits"][t]["locked_by"] = shut[t]
		m["spawns"]["from_" + String(links[t])] = t + _into_room(m, t)
		m["spawn_face"]["from_" + String(links[t])] = _into_room(m, t)
	# (a building whose floors go DOWN, "descends" in each of its rooms: the Dustwell church's undercroft, the cistern
	# under Grubb's house. Its stairwells (<) lead on to the next floor, below, and its flights (>) back up, coming out
	# of the stairwell above at "from_below")
	var descends: bool = room.get("descends", false)
	for t in ups:
		m["exits"][t] = {"to": floor_id(base, fl - 1), "spawn": "from_below"} if descends else {"to": floor_id(base, fl + 1), "spawn": "entry", "face": Vector2i(0, 1)}
	for t in downs:
		m["exits"][t] = {"to": floor_id(base, fl + 1), "spawn": "from_above"} if descends else {"to": floor_id(base, fl - 1), "spawn": "from_above"}
	if descends and not downs.is_empty() and RoomBuilder.has_flights(m):
		var well := RoomBuilder.flight(m, downs[0])
		var ways: Array = RoomBuilder.stair_ways_in(m).get(well["top"], [])
		if not ways.is_empty():
			m["spawns"]["from_below"] = ways[0]
			m["spawn_face"]["from_below"] = (ways[0] as Vector2i) - (well["top"] as Vector2i)
	# where you arrive coming back down from the floor above: in a house, stepping off the foot of the stairs (the only
	# way onto them, see RoomBuilder.stair_ways_in); elsewhere beside them, facing the room
	if not ups.is_empty():
		var u: Vector2i = ups[0]
		var run := RoomBuilder.flight(m, u)
		var off: Vector2i = run["foot"] - run["up"]
		if RoomBuilder.has_flights(m) and MapGen.walkable(MapGen.get_t(m, off.x, off.y)):
			m["spawns"]["from_above"] = off
			m["spawn_face"]["from_above"] = -run["up"]
		else:
			m["spawn_face"]["from_above"] = Vector2i(0, 1)
			for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
				var q: Vector2i = u + d
				if MapGen.walkable(MapGen.get_t(m, q.x, q.y)) and not ups.has(q):
					m["spawns"]["from_above"] = q
					break
	# (a room of pools and walkways, or a round chamber over its pit: you start at its door)
	var front_spot := Vector2i(w / 2, h - 2)
	if (room.has("water_levels") or room.has("round") or room.get("well", false)) and not links.is_empty():
		front_spot = m["spawns"].get("from_" + String(links.values()[0]), front_spot)
	# (a wind temple's plate room is crossed from its west door, and its middle may be a chasm: you start just inside
	# that door, which in the stair hall is the way in from outside)
	if String(room.get("wind", {}).get("kind", "")) == "plates":
		for t: Vector2i in mats + links.keys():
			if t.x == 0:
				front_spot = t + _into_room(m, t)
				if mats.has(t):
					m["spawns"]["entry"] = front_spot
	m["spawns"]["start"] = m["spawns"].get("entry", front_spot)
	# where you wake up on the first morning (your home)
	if b.get("exterior_spiral", false) and key == "skytower_top":
		var landing: Vector2i = m["spawns"]["entry"]
		m["exits"][landing + Vector2i.DOWN] = {"to": parent, "spawn": "from_spiral",
			"spiral": true, "approach": landing}
		m["spawns"]["from_spiral"] = landing
		m["spiral_building"] = b
	if room.has("wake"):
		m["spawns"]["wake"] = Vector2i(room["wake"][0], room["wake"][1])
	m["spawns"]["center"] = m["spawns"]["start"]
	if room.has("encounter"):
		var enc: Dictionary = room["encounter"]
		m["encounter"] = {"races": enc.get("races", []), "lv": enc["lv"], "rate": 0.13, "ghosts": 1.0 if enc.get("ghost", false) else 0.0}
		# each beast's own level range ({"race", "lv"}: the dungeon builder's), over the room's "lv"
		if enc.has("beasts"):
			m["encounter"]["beasts"] = enc["beasts"]
		# a temple's maze: its beasts prowl the corridors in plain sight (world.gd _spawn_wilds), not in mist
		if enc.get("roam", false):
			m["encounter"]["roam"] = true
		# (its beasts keep to part of the room, "area": [x, y, w, h])
		if enc.has("area"):
			m["wild_area"] = {}
			for y in range(int(enc["area"][1]), int(enc["area"][1]) + int(enc["area"][3])):
				for x in range(int(enc["area"][0]), int(enc["area"][0]) + int(enc["area"][2])):
					m["wild_area"][Vector2i(x, y)] = true
	for npc in m["npcs"]:
		if npc.get("kind", "") == "resident" and npc.get("name", "") == "Marlyse" and parent == "cogsworth":
			npc["kind"] = "story"
			npc["id"] = "marlyse"
			npc["look"] = preload("res://scripts/data/story_people.gd").LOOKS["Marlyse"].duplicate()
			npc["wander"] = false
	return m


## The kind of room a template is, if it doesn't say (see room_builder.gd ZONES).
static func _default_zone(key: String, room: Dictionary) -> String:
	if room.get("checker", false):
		return "diner"
	if key.begins_with("temple") or key.begins_with("crypt") or key in ["hideout"]:
		return "stone"
	if key in ["cathedral", "museum", "music_hall"]:
		return "grand"
	if key.begins_with("ceo") or key in ["skytower", "electronics"]:
		return "office"
	if key in ["dojo", "arena", "arena_ring", "fortune"]:
		return "wood"
	if key.begins_with("home") or key.begins_with("house") or key.begins_with("studio") or key == "uncle_home":
		return "living"
	return "shop"


## The floor a person or a piece of furniture at `p` stands on: a rug if it's in the middle of one, otherwise
## whichever of wood or tiles surrounds it.
static func floor_around(m: Dictionary, p: Vector2i, fallback: int) -> int:
	var n := {MapGen.IFLOOR: 0, MapGen.ITILE: 0, MapGen.RUG: 0}
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var c := MapGen.get_t(m, p.x + d.x, p.y + d.y)
		if n.has(c):
			n[c] += 1
	if n[MapGen.RUG] >= 2:
		return MapGen.RUG
	if n[MapGen.IFLOOR] > n[MapGen.ITILE]:
		return MapGen.IFLOOR
	if n[MapGen.ITILE] > n[MapGen.IFLOOR]:
		return MapGen.ITILE
	return fallback


## The direction of a table right next to `p` (someone sitting there), or ZERO.
static func _table_beside(m: Dictionary, p: Vector2i) -> Vector2i:
	for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)]:
		if MapGen.get_t(m, p.x + d.x, p.y + d.y) == MapGen.TABLE:
			return d
	return Vector2i.ZERO


## True if someone at `p` looking along `d` would be staring at a wall.
static func faces_wall(m: Dictionary, p: Vector2i, d: Vector2i) -> bool:
	# The fourth wall is omitted: residents at the front can still face the audience.
	if m.get("kind", "") == "interior" and p.y + d.y == int(m["h"]) - 1:
		return false
	return MapGen.get_t(m, p.x + d.x, p.y + d.y) in [MapGen.IWALL, MapGen.IWINDOW]


## Stage residents open towards the audience; elsewhere face the room's middle. Never face a visible wall.
static func room_facing(m: Dictionary, p: Vector2i) -> Vector2i:
	var to := Vector2(m["w"] - 1, m["h"] - 1) / 2.0 - Vector2(p)
	var dirs := [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]
	if not m.get("stage", false):
		dirs.sort_custom(func(a, b): return Vector2(a).dot(to) > Vector2(b).dot(to))
	for d in dirs:
		if not faces_wall(m, p, d):
			return d
	return Vector2i(0, 1)


static func _room_npc(role: String, b: Dictionary, p: Vector2i, rng: RandomNumberGenerator, map_id: String, ch: String, room := "") -> Dictionary:
	var shop: String = b["shop"]
	match role:
		"keeper":
			var look: Dictionary = KEEPER_LOOKS.get(shop, MapGen.random_look(rng))
			return {"kind": "keeper", "pos": p, "look": look, "facing": Vector2i(0, 1), "name": "", "building": b}
		"leader":
			var a: Dictionary = WorldDB.ARENAS.get(b["town"], {})
			if a.is_empty():
				return {}
			var look2: Dictionary = MapGen.random_look(rng)
			for k in a.get("look", {}):
				look2[k] = a["look"][k]
			return {"kind": "leader", "pos": p, "look": look2, "facing": Vector2i(0, 1), "name": "%s %s" % [a["title"], a["leader"]], "building": b}
		"swimmer":
			var look := MapGen.random_look(rng)
			look["outfit"] = "swim"
			look.erase("hat")
			look["hair_style"] = 1 if p.x < 9 else 0
			return {"kind": "villager", "name": "Swimming Guest", "pos": p, "look": look,
				"facing": Vector2i.DOWN if p.x < 6 else Vector2i.LEFT, "swim": true, "still": true,
				"visual_offset": Vector3(0, -0.92, 0), "lines": ["A swim, then a soak in the healing spring. That's my whole afternoon!"]}
		"runner":
			return {"kind": "villager", "name": "Breathless Guest", "pos": p, "look": MapGen.random_look(rng),
				"facing": Vector2i.UP, "treadmill": true, "still": true, "visual_offset": Vector3(0, 0.2, 0),
				"lines": ["Hah... hello... can't... stop...", "They said... relaxing holiday... hah... trainer says... ten more minutes!"] if ch == "1" else ["Huff... is it... dinner yet?", "Can't... talk... and... run... tell the buffet... I'm coming..."]}
		"folk":
			# a townsperson at home with a name and a story of their own (ChatterDB.HOME_FOLK; their lines are picked from
			# the story's flags by _interior)
			var folk: Dictionary = ChatterDB.HOME_FOLK.get(room, {}).get(ch, {})
			if folk.is_empty():
				return {}
			var person := _villager(p, rng)
			person["name"] = folk["name"]
			# (dressed as they are: a hat only if they wear one)
			person["look"].erase("hat")
			person["look"].merge(folk.get("look", {}), true)
			person["folk"] = folk
			return person
		"resident":
			var n := _villager(p, rng)
			n["kind"] = "resident"
			n["building"] = b
			return n
		"deputy":
			# Dustwell Jail's deputy, in the sheriff's colours (Story._deputy)
			return {"kind": "story", "id": "deputy", "name": "Deputy Rusk", "pos": p, "facing": Vector2i(0, 1), "story": true,
				"look": {"skin": "#d8a880", "hair": "#6a4a2a", "shirt": "#c89a5a", "pants": "#4a3a2a", "hat": "#5a3a22", "outfit": "coat"}}
		"mom":
			# the kit's long-haired, smiling woman (no hat or hood); she has your skin, hair and eyes (world.gd _build_npcs)
			return {"kind": "story", "id": "mom", "name": "Mom", "pos": p, "look": {"model": "tf62", "skin": "#f0c8a0", "hair": "#8a3a20", "shirt": "#e07a5a", "pants": "#4a3a6a"}, "facing": Vector2i(0, 1)}
		"guardian":
			var tk: String = WorldDB.temple_for_room(room)
			if tk == "":
				tk = b.get("temple", "water")
			var t: Dictionary = WorldDB.TEMPLES[tk]
			var g := {"kind": "guardian", "id": "guardian_" + tk, "temple": tk, "name": RaceDB.race_name(t["guardian"]), "pos": p,
				"beast_genes": RaceDB.genes(t["guardian"]), "facing": Vector2i(0, 1), "flag": "guardian_" + tk, "big": true}
			# the temples' dragons rest in a nest of sticks round their tile (world.gd _build_nest); talking to any
			# side of it talks to them
			if ResourceLoader.exists("res://assets/beasts/generated_temple_%s.res" % tk):
				g["nest"] = true
				g["blocks"] = []
				for offset: Vector2i in load("res://scripts/gfx/beast_nest.gd").tiles(InteriorMaps.ROOMS.get(room, {})):
					if offset != Vector2i.ZERO:
						g["blocks"].append(p + offset)
			return g
		"thunderhawk":
			# the Sky Tower's giant bird, a Hoobertus, waiting on the roof (its id is from when it was a Thunderhawk)
			return {"kind": "story", "id": "thunderhawk", "name": "Hoobertus", "pos": p, "beast_genes": RaceDB.genes(32), "big": true,
				"facing": Vector2i.LEFT if b.get("exterior_spiral", false) else Vector2i.DOWN, "building": b}
		"kennel":
			# the Beast Center robe
			return {"kind": "story", "id": "kennel_keeper", "name": "Kennel Keeper Pip", "pos": p, "facing": Vector2i(0, 1),
				"look": CENTER_UNIFORM.merged({"skin": "#c8946a", "hair": "#5a3a22", "hair_style": 0}, true)}
		"guide":
			# she walks about the front of the room, ready to help (see world.gd _roam)
			return {"kind": "story", "id": "center_guide", "name": "Guide Dottie", "pos": p, "facing": Vector2i(0, 1), "roam": true,
				"look": CENTER_UNIFORM.merged({"skin": "#f0c8a0", "hair": "#f0d070", "hair_style": 1}, true)}
		"receptionist":
			# Gearheart Industries' brass-trimmed company uniform
			return {"kind": "story", "id": "receptionist", "name": "Receptionist", "pos": p, "facing": Vector2i(0, 1),
				"look": {"skin": "#f0c8a0", "hair": "#2a1a10", "hair_style": 1, "shirt": "#3a3a48", "trim": "#c8a040", "pants": "#2a2a32",
					"badge": "#c8a040", "outfit": "uniform"}}
		"robot":
			var lv := 26 + ["3", "4", "5"].find(ch) + (int(map_id.get_slice("@", 1)) if "@" in map_id else 1) * 2
			var race: int = RaceDB.ROBOTS[rng.randi_range(0, RaceDB.ROBOTS.size() - 1)]
			return {"kind": "trainer", "pos": p, "facing": Vector2i(0, 1), "sight": 3, "flag": "tr_%s_%s" % [map_id, ch],
				"name": "Unit %d" % rng.randi_range(100, 999), "cls": "Gearheart Sentry", "robot_body": RaceDB.ROBOT_MODELS[race],
				"team": [[race, lv, false], [RaceDB.ROBOTS[rng.randi_range(0, 3)], lv - 1, false]],
				"lines": ["INTRUDER DETECTED. COMMENCING REMOVAL."], "defeat": "SYSTEM... FAILURE...", "vanish": true}
		"ceo":
			return {"kind": "story", "id": "ceo", "name": "Matt Gearheart", "pos": p, "facing": Vector2i(0, 1), "story": true,
				"look": {"skin": "#e8c0a0", "hair": "#d8d8e0", "shirt": "#1a1a22", "pants": "#1a1a22", "hat": "#2a2a2a", "outfit": "coat"}}
		"bandit", "bandit_boss":
			var boss := role == "bandit_boss"
			var lv2 := 22 if boss else 18
			var team := [[36, lv2, false], [6, lv2, false]]
			if boss:
				team = [[9, 24, false], [6, 24, false], [33, 25, false]]
			return {"kind": "trainer", "pos": p, "facing": Vector2i(0, 1), "sight": 3, "flag": "tr_%s_%s" % [map_id, ch],
				"name": "Bart the Jackal" if boss else "Bandit %s" % WorldDB.TRAINER_NAMES[rng.randi_range(0, 30)], "cls": "Bandit Boss" if boss else "Bandit",
				"look": BANDIT_LOOK, "team": team, "lines": ["This here's our hideout, stranger. Turn around!"] if not boss else ["So you're the one roughin' up my boys. Let's dance!"],
				"defeat": "Alright, alright! We'll leave Scaraba alone!" if boss else "Ugh... the boss won't like this.", "vanish": not boss, "bandit_boss": boss}
		"grunt", "ghost_grunt":
			var lv3 := 44 if role == "ghost_grunt" else 40
			var team2 := []
			for i in 2:
				team2.append([RaceDB.random_race(rng), lv3 + i, true])
			return {"kind": "trainer", "pos": p, "facing": Vector2i(0, 1), "sight": 3, "flag": "tr_%s_%s" % [map_id, ch],
				"name": "Grunt " + WorldDB.TRAINER_NAMES[rng.randi_range(0, 30)], "cls": "Umbral Legion", "look": GRUNT_LOOK, "legion": true,
				"team": team2, "lines": ["None shall disturb the General's ritual!"], "defeat": "The shadows... retreat...", "vanish": true}
		"nyx":
			return {"kind": "story", "id": "nyx", "name": "Commander Nyx", "pos": p, "facing": Vector2i(0, 1), "story": true, "gone_flag": "nyx_defeated",
				"look": {"skin": "#d0b8a8", "hair": "#20182a", "shirt": "#3a1a4a", "pants": "#18121f", "hat": "#3a3a6a", "outfit": "armor"}}
		"vexmora":
			return {"kind": "story", "id": "vexmora", "name": "General Vexmora", "pos": p, "facing": Vector2i(0, 1), "story": true, "gone_flag": "game_cleared",
				"look": {"skin": "#c8b0b8", "hair": "#e0e0f0", "shirt": "#1a1024", "pants": "#120c18", "hat": "#6a2a9a", "outfit": "armor", "eyes": "#a838e0"}}
		_:
			return _villager(p, rng)
