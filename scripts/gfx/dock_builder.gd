extends RefCounted
## Every plank deck over water (MapGen.BRIDGE tiles): separate boards with gaps and nail heads, joists and edge beams,
## round pilings standing in the water with weed at the waterline, and, in the harbours (a map with "water_drop"),
## rope-swagged mooring posts, lamps, gulls, life rings, fenders, ladders, rope coils and buoys. The deck's top stays
## DECK_TOP above the walking level, so nothing that stands on it moves; the water under it is what stands low
## (shoreline.gd drop).

const MapGen = preload("res://scripts/world/map_gen.gd")
const Shoreline = preload("res://scripts/world/shoreline.gd")
const VBld = preload("res://scripts/gfx/voxel_buildings.gd")

const DECK_TOP := 0.08
const BOARD := 0.25
const GAP := 0.028
## tiles a side of one mesh, so the harbour behind the camera is culled
const CHUNK := 12
const FOUR: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const TONES: Array[Color] = [Color("#b0845a"), Color("#9c724c"), Color("#bd9468"), Color("#8e6a48"), Color("#ab8a64")]
const BEAM := Color("#6e4c32")
const PILE := Color("#80604a")
const WEED := Color("#56683c")
const WET := Color("#43352a")
const ROPE := Color("#e0c690")
const IRON := Color("#3a3d46")
const RED := Color("#d8584a")
const CREAM := Color("#f4ead4")
const LAMP := Color("#ffd98a")


## `decks` is {tile: walking level} of the plank tiles; `lift` gives any other tile's level.
static func build(map: Dictionary, decks: Dictionary, lift: Callable) -> Node3D:
	var root := Node3D.new()
	root.name = "Docks"
	if decks.is_empty():
		return root
	var rng := RandomNumberGenerator.new()
	rng.seed = String(map.get("id", "")).hash() + 977
	var kits := {}
	# what the pilings and edge beams run under: the planks, and the floors of buildings standing over the water
	var under := decks.duplicate()
	for p: Vector2i in map.get("over_water", {}):
		if not under.has(p):
			under[p] = float(lift.call(p))
	_boards(kits, decks, under, rng)
	_structure(kits, map, decks, under, rng)
	for key: Vector2i in kits:
		var mi := MeshInstance3D.new()
		mi.mesh = kits[key].mesh()
		root.add_child(mi)
	return root


static func _kit(kits: Dictionary, x: float, z: float) -> VBld.Kit:
	var key := Vector2i(floori(x / CHUNK), floori(z / CHUNK))
	if not kits.has(key):
		kits[key] = VBld.Kit.new()
	return kits[key]


## How many tiles of deck run through p along `step`, both ways.
static func _run(decks: Dictionary, p: Vector2i, step: Vector2i) -> int:
	var n := 1
	for way: int in [1, -1]:
		var q := p + step * way
		while decks.has(q) and n < 64:
			n += 1
			q += step * way
	return n


## The boards lie across the way the deck runs (east-west on a pier, north-south on the boardwalk), in long strips that
## carry over from tile to tile and are cut into uneven lengths.
static func _boards(kits: Dictionary, decks: Dictionary, under: Dictionary, rng: RandomNumberGenerator) -> void:
	var along_x := {}
	for p: Vector2i in decks:
		along_x[p] = _run(decks, p, Vector2i.DOWN) >= _run(decks, p, Vector2i.RIGHT)
	var order: Array = decks.keys()
	order.sort()
	for p: Vector2i in order:
		var lie: bool = along_x[p]
		var step := Vector2i.RIGHT if lie else Vector2i.DOWN
		var level: float = decks[p]
		if _joins(decks, along_x, p - step, lie, level):
			continue
		var length := 1
		while _joins(decks, along_x, p + step * length, lie, level):
			length += 1
		var from := float(p.x if lie else p.y)
		var to := from + length
		# a board hangs a little past the last beam where the deck ends over water
		var open_from := not under.has(p - step)
		var open_to := not under.has(p + step * length)
		for k in int(1.0 / BOARD):
			var across := float(p.y if lie else p.x) + (k + 0.5) * BOARD
			var at := from
			var cut := rng.randf_range(0.5, 2.4)
			while at < to - 0.01:
				var end := minf(to, at + cut)
				if to - end < 0.45:
					end = to
				var a := at
				var b := end
				if at == from and open_from:
					a -= rng.randf_range(0.0, 0.07)
				if end == to and open_to:
					b += rng.randf_range(0.0, 0.07)
				_board(kits, lie, a + 0.008, b - 0.008, across, level + DECK_TOP + rng.randf_range(-0.009, 0.003),
					TONES[rng.randi() % TONES.size()].lightened(rng.randf_range(0.0, 0.08)))
				at = end
				cut = rng.randf_range(1.1, 2.4)


static func _joins(decks: Dictionary, along_x: Dictionary, q: Vector2i, lie: bool, level: float) -> bool:
	return decks.has(q) and along_x[q] == lie and is_equal_approx(decks[q], level)


static func _board(kits: Dictionary, lie: bool, a: float, b: float, across: float, top: float, col: Color) -> void:
	var mid := (a + b) * 0.5
	var c := Vector3(mid, top - 0.035, across) if lie else Vector3(across, top - 0.035, mid)
	var size := Vector3(b - a, 0.07, BOARD - GAP) if lie else Vector3(BOARD - GAP, 0.07, b - a)
	var k := _kit(kits, c.x, c.z)
	k.box("wood_beam", c, size, col, false, Vector3.RIGHT if lie else Vector3.BACK)
	# two nail heads at each end
	for end: float in [a + 0.07, b - 0.07]:
		for side: float in [-0.055, 0.055]:
			var n := Vector3(end, top + 0.002, across + side) if lie else Vector3(across + side, top + 0.002, end)
			k.poly("color", [n + Vector3(-0.014, 0, -0.014), n + Vector3(0.014, 0, -0.014), n + Vector3(0.014, 0, 0.014),
				n + Vector3(-0.014, 0, 0.014)], Vector3.UP, Color("#4a3a30"))


static func _structure(kits: Dictionary, map: Dictionary, decks: Dictionary, under: Dictionary, rng: RandomNumberGenerator) -> void:
	var harbour := map.has("water_drop")
	# Cocoon Cove keeps its own rails and rail posts on the deck (cove_buildings.gd docks)
	var railed: bool = String(map.get("style", "")) == "pirate_cove" or bool(map.get("bridge_rails", false))
	# corner -> {"out": the ways the water lies from it, "level": the deck's}
	var corners := {}
	var order: Array = under.keys()
	order.sort()
	for p: Vector2i in order:
		var level: float = under[p]
		var mid := Vector3(p.x + 0.5, level, p.y + 0.5)
		var k := _kit(kits, mid.x, mid.z)
		if decks.has(p):
			# joists under the boards, seen through the gaps and from the side
			var lie := _run(decks, p, Vector2i.DOWN) >= _run(decks, p, Vector2i.RIGHT)
			for off: float in [-0.29, 0.29]:
				var c := mid + (Vector3(off, DECK_TOP - 0.13, 0) if lie else Vector3(0, DECK_TOP - 0.13, off))
				k.box("wood_beam", c, Vector3(0.1, 0.11, 1.0) if lie else Vector3(1.0, 0.11, 0.1), BEAM.darkened(0.15), false,
					Vector3.BACK if lie else Vector3.RIGHT)
		for d: Vector2i in FOUR:
			var q := p + d
			if under.has(q) or not _wet(map, q):
				continue
			var out := Vector3(d.x, 0, d.y)
			var side := Vector3(absf(out.z), 0, absf(out.x))
			var face := mid + out * 0.465 + Vector3(0, DECK_TOP - 0.15, 0)
			k.box("wood_beam", face, side * 1.0 + Vector3(absf(out.x), 0, absf(out.z)) * 0.09 + Vector3(0, 0.16, 0), BEAM, true, side)
			for way: float in [-0.5, 0.5]:
				var at := Vector2(mid.x + out.x * 0.5 + side.x * way, mid.z + out.z * 0.5 + side.z * way)
				var key := Vector2i(roundi(at.x), roundi(at.y))
				if not corners.has(key):
					corners[key] = {"out": [], "level": level}
				if not d in corners[key]["out"]:
					corners[key]["out"].append(d)
	_pilings(kits, map, corners, harbour, railed, rng)


static func _wet(map: Dictionary, q: Vector2i) -> bool:
	if q.x < 0 or q.y < 0 or q.x >= int(map["w"]) or q.y >= int(map["h"]):
		return true
	return MapGen.get_t(map, q.x, q.y) in [MapGen.WATER, MapGen.LAVA]


static func _water_y(map: Dictionary, level: float, x: float, z: float) -> float:
	return level + Shoreline.WATER_Y - Shoreline.drop(map, x, z)


static func _pilings(kits: Dictionary, map: Dictionary, corners: Dictionary, harbour: bool, railed: bool,
		rng: RandomNumberGenerator) -> void:
	var order: Array = corners.keys()
	order.sort()
	var spots := {}
	var moorings := {}
	for key: Vector2i in order:
		var info: Dictionary = corners[key]
		var out := Vector2.ZERO
		for d: Vector2i in info["out"]:
			out += Vector2(d)
		var at := Vector2(key) + (Vector2.ZERO if railed else out.normalized() * 0.055)
		spots[key] = Vector3(at.x, info["level"], at.y)
		# a mooring post at every third corner and round the pier ends
		var turn: bool = info["out"].size() > 1
		if harbour and not railed and (turn or posmod(key.x + key.y, 3) == 0):
			moorings[key] = true
	# a post each side of every ladder
	if harbour and not railed:
		for key: Vector2i in order:
			if ladder_at(map, key.x, key.y - 1):
				moorings[key] = true
				moorings[key + Vector2i.RIGHT] = true
	var boats: Array = map.get("boats", [])
	for key: Vector2i in order:
		var info: Dictionary = corners[key]
		var base: Vector3 = spots[key]
		var k := _kit(kits, base.x, base.z)
		var water := _water_y(map, base.y, base.x, base.z)
		var deck := base.y + DECK_TOP
		var r := 0.1 if railed else 0.088
		var at := Vector3(base.x, 0, base.z)
		_tube(k, "wood_beam", at + Vector3(0, water - 1.2, 0), at + Vector3(0, water - 0.02, 0), r, WET)
		_tube(k, "color", at + Vector3(0, water - 0.02, 0), at + Vector3(0, water + 0.09, 0), r * 1.07, WEED)
		_tube(k, "wood_beam", at + Vector3(0, water + 0.09, 0), at + Vector3(0, deck - 0.04, 0), r, PILE, true)
		var h := posmod((key.x * 73856093) ^ (key.y * 19349663), 7919)
		var south: bool = Vector2i.DOWN in info["out"]
		var turn: bool = info["out"].size() > 1
		# braces and a waling between this piling and the next one east, along a south face
		if south and spots.has(key + Vector2i.RIGHT) and Vector2i.DOWN in corners[key + Vector2i.RIGHT]["out"] \
				and not ladder_at(map, key.x, key.y - 1):
			var next: Vector3 = spots[key + Vector2i.RIGHT]
			var far := Vector3(next.x, 0, next.z)
			if posmod(key.x, 2) == 0 and deck - water > 0.5:
				_tube(k, "wood_beam", at + Vector3(0, water + 0.07, 0.02), far + Vector3(0, deck - 0.24, 0.02), 0.032, BEAM, false, 5)
				_tube(k, "wood_beam", at + Vector3(0, deck - 0.24, 0.05), far + Vector3(0, water + 0.07, 0.05), 0.032, BEAM, false, 5)
		if not harbour:
			continue
		if moorings.has(key):
			var top := deck + 0.36
			_tube(k, "wood_beam", at + Vector3(0, deck - 0.05, 0), at + Vector3(0, top, 0), 0.095, PILE)
			k.blob("wood_beam", at + Vector3(0, top, 0), Vector3(0.105, 0.05, 0.105), PILE.lightened(0.18), 9, 4)
			for band: float in [0.13, 0.19]:
				_tube(k, "color", at + Vector3(0, top - band, 0), at + Vector3(0, top - band + 0.045, 0), 0.11, ROPE)
			# a sagging rope to the next mooring along the same face
			for d: Vector2i in info["out"]:
				if d == Vector2i.UP:
					continue
				var step := Vector2i.RIGHT if d.y != 0 else Vector2i.DOWN
				for reach in range(1, 4):
					var other := key + step * reach
					if d == Vector2i.DOWN and ladder_at(map, other.x - 1, other.y - 1):
						break
					if not corners.has(other) or not d in corners[other]["out"]:
						break
					if moorings.has(other):
						var end: Vector3 = spots[other]
						_swag(k, at + Vector3(0, top - 0.11, 0), Vector3(end.x, end.y + DECK_TOP + 0.25, end.z), 0.14)
						break
		# the pier ends: a lamp on one corner, a gull on the other
		if turn and south and not railed:
			if Vector2i.LEFT in info["out"]:
				_lamp(k, at + Vector3(0.02, deck, -0.02))
			elif h % 2 == 0:
				_gull(k, at + Vector3(0, deck + 0.41, 0), rng.randf_range(-1.0, 1.0))
		elif moorings.has(key) and h % 13 == 4:
			_gull(k, at + Vector3(0, deck + 0.41, 0), rng.randf_range(-3.0, 3.0))
		elif moorings.has(key) and h % 17 == 2 and not south:
			_lamp(k, at + Vector3(0, deck, 0))
		if ladder_at(map, key.x, key.y - 1):
			_ladder(k, Vector3(key.x + 0.5, 0, key.y + 0.14), deck, water)
		if south:
			if h % 7 == 1 and not ladder_at(map, key.x, key.y - 1):
				var hang := at + Vector3(0.5, deck - 0.27, 0.09)
				if corners.has(key + Vector2i.RIGHT) and Vector2i.DOWN in corners[key + Vector2i.RIGHT]["out"]:
					k.ring("color", hang, 0.13, 0.045, [RED, CREAM])
					_tube(k, "color", hang + Vector3(0, 0.12, -0.02), hang + Vector3(0, 0.22, -0.04), 0.014, ROPE, false, 5)
		elif (Vector2i.LEFT in info["out"] or Vector2i.RIGHT in info["out"]) and h % 6 == 1:
			var way := -1.0 if Vector2i.LEFT in info["out"] else 1.0
			var fender := at + Vector3(way * 0.13, deck - 0.38, 0)
			_tube(k, "color", fender + Vector3(0, -0.14, 0), fender + Vector3(0, 0.12, 0), 0.075, Color("#565058"), true)
			_tube(k, "color", fender + Vector3(0, 0.12, 0), at + Vector3(way * 0.06, deck - 0.02, 0), 0.014, ROPE, false, 5)
		if moorings.has(key) and h % 5 == 0 and not turn:
			var inward := Vector3.ZERO
			for d: Vector2i in info["out"]:
				inward -= Vector3(d.x, 0, d.y)
			_coil(k, at + inward * 0.26 + Vector3(0, deck + 0.02, 0))
		if h % 19 == 6 and not turn:
			var away := Vector3.ZERO
			for d: Vector2i in info["out"]:
				away += Vector3(d.x, 0, d.y)
			var spot := at + away.normalized() * 0.85
			if _wet(map, Vector2i(floori(spot.x), floori(spot.z))) and not _near_boat(boats, spot):
				_buoy(k, Vector3(spot.x, _water_y(map, base.y, spot.x, spot.z), spot.z), h % 2 == 0)


## Whether a ladder hangs off the south face of the deck tile at (x, y): the rails and ropes leave that span open.
static func ladder_at(map: Dictionary, x: int, y: int) -> bool:
	if not map.has("water_drop"):
		return false
	if MapGen.get_t(map, x, y) != MapGen.BRIDGE or not _wet(map, Vector2i(x, y + 1)):
		return false
	var h := posmod((x * 73856093) ^ ((y + 1) * 19349663), 7919)
	return h % 11 == 3


static func _near_boat(boats: Array, spot: Vector3) -> bool:
	for bt: Array in boats:
		if Vector2(spot.x, spot.z).distance_to(Vector2(bt[0], bt[1])) < float(bt[4]) * 0.6 + 0.8:
			return true
	return false


## A round member from a to b, with a flat top on its b end when `cap`.
static func _tube(k: VBld.Kit, mat: String, a: Vector3, b: Vector3, r: float, col: Color, cap := false, sides := 8) -> void:
	var axis := (b - a).normalized()
	var u := axis.cross(Vector3.RIGHT if absf(axis.y) > 0.9 else Vector3.UP).normalized()
	var v := axis.cross(u)
	for i in sides:
		var n0 := u * cos(TAU * i / sides) + v * sin(TAU * i / sides)
		var n1 := u * cos(TAU * (i + 1) / sides) + v * sin(TAU * (i + 1) / sides)
		k._tri(mat, [a + n0 * r, a + n1 * r, b + n1 * r], [n0, n1, n1], col)
		k._tri(mat, [a + n0 * r, b + n1 * r, b + n0 * r], [n0, n1, n0], col)
		if cap:
			k._tri(mat, [b, b + n0 * r, b + n1 * r], [axis, axis, axis], col.lightened(0.12))


static func _swag(k: VBld.Kit, a: Vector3, b: Vector3, sag: float) -> void:
	var last := a
	for i in range(1, 9):
		var t := i / 8.0
		var p := a.lerp(b, t) - Vector3(0, sin(PI * t) * sag, 0)
		_tube(k, "color", last, p, 0.022, ROPE, false, 5)
		last = p


static func _lamp(k: VBld.Kit, foot: Vector3) -> void:
	_tube(k, "color", foot, foot + Vector3(0, 0.09, 0), 0.075, IRON, true)
	_tube(k, "color", foot + Vector3(0, 0.09, 0), foot + Vector3(0, 1.22, 0), 0.032, IRON)
	var c := foot + Vector3(0, 1.36, 0)
	k.box("glow", c, Vector3(0.15, 0.19, 0.15), LAMP)
	for dx: float in [-0.08, 0.08]:
		for dz: float in [-0.08, 0.08]:
			_tube(k, "color", c + Vector3(dx, -0.11, dz), c + Vector3(dx, 0.11, dz), 0.013, IRON, false, 4)
	k.box("color", c + Vector3(0, -0.12, 0), Vector3(0.2, 0.04, 0.2), IRON)
	k.box("color", c + Vector3(0, 0.12, 0), Vector3(0.23, 0.04, 0.23), IRON)
	k.blob("color", c + Vector3(0, 0.14, 0), Vector3(0.09, 0.07, 0.09), IRON)
	k.blob("color", c + Vector3(0, 0.22, 0), Vector3.ONE * 0.028, IRON, 6, 4)


static func _gull(k: VBld.Kit, foot: Vector3, turn: float) -> void:
	var fwd := Vector3(sin(turn), 0, cos(turn))
	var body := foot + Vector3(0, 0.1, 0)
	for leg: float in [-0.03, 0.03]:
		_tube(k, "color", foot + fwd.cross(Vector3.UP) * leg, body + fwd.cross(Vector3.UP) * leg, 0.01, Color("#e8a040"), false, 4)
	k.blob("color", body, Vector3(0.085, 0.075, 0.085), CREAM)
	k.blob("color", body - fwd * 0.08 + Vector3(0, 0.012, 0), Vector3(0.06, 0.038, 0.06), Color("#a8b0bc"))
	k.blob("color", body - fwd * 0.14 + Vector3(0, 0.02, 0), Vector3(0.028, 0.018, 0.028), IRON, 6, 4)
	var head := body + fwd * 0.065 + Vector3(0, 0.09, 0)
	k.blob("color", head, Vector3.ONE * 0.052, CREAM)
	_tube(k, "color", head + fwd * 0.04, head + fwd * 0.105 - Vector3(0, 0.012, 0), 0.015, Color("#f0a838"), true, 5)
	for eye: float in [-0.032, 0.032]:
		k.blob("color", head + fwd * 0.035 + fwd.cross(Vector3.UP) * eye + Vector3(0, 0.014, 0), Vector3.ONE * 0.01, IRON, 5, 3)


## A wide timber ladder from well under the water up over the deck's edge, its rails hooped back onto the boards.
static func _ladder(k: VBld.Kit, at: Vector3, deck: float, water: float) -> void:
	var rail := BEAM.lightened(0.22)
	var top := deck + 0.42
	for dx: float in [-0.25, 0.25]:
		var x := at + Vector3(dx, 0, 0)
		_tube(k, "wood_beam", x + Vector3(0, water - 0.6, 0), x + Vector3(0, top, 0), 0.047, rail, true)
		_tube(k, "wood_beam", x + Vector3(0, top, 0), x + Vector3(0, top, -0.26), 0.047, rail, true)
		_tube(k, "wood_beam", x + Vector3(0, top, -0.26), x + Vector3(0, deck - 0.02, -0.26), 0.047, rail)
		k.blob("color", x + Vector3(0, top, 0), Vector3.ONE * 0.056, IRON, 7, 5)
	var y := deck - 0.05
	while y > water - 0.5:
		_tube(k, "wood_beam", at + Vector3(-0.25, y, 0.01), at + Vector3(0.25, y, 0.01), 0.033, rail.lightened(0.14), false, 6)
		y -= 0.17


## A rope laid in a flat coil on the boards.
static func _coil(k: VBld.Kit, c: Vector3) -> void:
	for ring: Vector2 in [Vector2(0.13, 0.0), Vector2(0.085, 0.006), Vector2(0.04, 0.012)]:
		for i in 12:
			var a := c + Vector3(cos(TAU * i / 12.0), 0, sin(TAU * i / 12.0)) * ring.x + Vector3(0, ring.y, 0)
			var b := c + Vector3(cos(TAU * (i + 1) / 12.0), 0, sin(TAU * (i + 1) / 12.0)) * ring.x + Vector3(0, ring.y, 0)
			_tube(k, "color", a, b, 0.022, ROPE, false, 5)


static func _buoy(k: VBld.Kit, at: Vector3, red: bool) -> void:
	var col := RED if red else Color("#f0b040")
	k.blob("color", at + Vector3(0, 0.06, 0), Vector3(0.17, 0.15, 0.17), col, 12, 8)
	_tube(k, "color", at + Vector3(0, 0.05, 0), at + Vector3(0, 0.1, 0), 0.174, CREAM)
	_tube(k, "color", at + Vector3(0, 0.18, 0), at + Vector3(0, 0.34, 0), 0.018, IRON, true, 5)
	k.blob("color", at + Vector3(0, 0.36, 0), Vector3.ONE * 0.045, CREAM, 7, 5)
