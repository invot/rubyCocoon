extends RefCounted
## Scaraba's old walled adobe town (a town map's "town_wall", with "style": "adobe" for its houses and shops: the
## house pack's pueblos and riads, house_models.gd, and voxel_buildings.gd's flat-roofed adobe shops with vigas).
##
## The town wall stands on the map's W tiles (world.gd _build_terrain): thick sun-dried mud walls in a warm sand colour,
## a lighter rounded coping along the top, a row of rounded merlons along its outer edge, and log beam ends (vigas)
## jutting from the town side under the walk. Where a road passes through, square gate towers stand either side, a
## little taller, with curtained square windows; the gateway between them is open to the sky (an arch would hide
## whoever walks through). The camera looks north, so the wall is tall only behind and beside the town: from the row
## "low_from" south it is a knee-high parapet with broad gateposts, low enough that nobody on the street beside it is
## hidden (tools/town_check.py). "low_at" [(x, y, w, h) areas] does the same for a stretch of wall elsewhere: the town's
## west wall south of a gate in it, which would otherwise stand between the camera and whoever is in the gateway.
##
## The street props (world.gd _street_mesh "adobe_*") are the market's: a stall under a striped cloth awning on poles
## with baskets of fruit on its counter, a cluster of clay jars, and a round stone well with a timber frame and bucket.

const Finish = preload("res://scripts/gfx/town_finish.gd")
const VBld = preload("res://scripts/gfx/voxel_buildings.gd")
const Elev = preload("res://scripts/world/elevation.gd")
const MapGen = preload("res://scripts/world/map_gen.gd")
const VA = preload("res://scripts/gfx/voxel_assets.gd")
const Trim = preload("res://scripts/gfx/scaraba_trim.gd")
const Windows = preload("res://scripts/gfx/cartoon_windows.gd")

const MUD := Color("#d9b386")
const COPING := Color("#e8c9a0")
const VIGA := Color("#6e4a2e")
const GATE_WINDOW := 0.48
const CLAY := Color("#c4703f")
## the wall's height above its tile, the low south parapet's, and how much higher a gate tower rises
const TALL := 3.2
const LOW := 0.45
const TOWER_UP := 1.0

static var _props := {}


## The town wall along every W tile of `map` (with its "town_wall" settings); `lift` gives a tile's ground height.
## Settings: "low_from" (the row the low south parapet starts), "area" (only the W tiles in this Rect2i: the Scaraba
## Desert's view of the town's south wall), "outside" (the wall's outer face, when the town lies off the map), "tall"
## (the wall's height, where it isn't the low parapet).
static func wall(map: Dictionary, lift: Callable) -> Mesh:
	var cfg: Dictionary = map.get("town_wall", {})
	var low_from := int(cfg.get("low_from", map["h"]))
	var low_at: Array = cfg.get("low_at", [])
	var k := VBld.Kit.new()
	k.soft = true
	var windows: Array[Transform3D] = []
	var w: int = map["w"]
	var h: int = map["h"]
	var area: Rect2i = cfg.get("area", Rect2i(0, 0, w, h))
	var outside: Vector2i = cfg.get("outside", Vector2i.ZERO)
	var tall := float(cfg.get("tall", TALL))
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var p := Vector2i(x, y)
			if MapGen.get_t(map, x, y) != MapGen.WALL:
				continue
			var g: float = lift.call(p)
			# down to the lowest ground beside it, so no step or cliff shows a gap under it
			var base := g
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = p + d
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h:
					base = minf(base, float(lift.call(q)))
			base -= 0.3
			var low := y >= low_from or low_at.any(func(r: Array) -> bool:
				return Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])).has_point(p))
			var top := g + (LOW if low else tall)
			var c := Vector3(x + 0.5, 0, y + 0.5)
			# the town side: towards whichever neighbour is open ground (not wall, not off the map)
			var inward := -outside if outside != Vector2i.ZERO else _inward(map, p)
			var gate := _gate_side(map, p)
			if gate != Vector2i.ZERO:
				_tower(k, c, base, top, low, inward, windows)
				continue
			_segment(k, c, base, top, _along(map, p), inward, low)
	return _wall_mesh(k, windows)


static func _wall_mesh(k: VBld.Kit, windows: Array[Transform3D]) -> ArrayMesh:
	var mesh := k.mesh()
	for xf in windows:
		Windows.curtained(mesh, GATE_WINDOW, xf)
	return mesh


## One tile of wall at c (its centre at ground level), from base to top, running `along`, its town side `inward`:
## the coping, and unless it is the low parapet, merlons along its outer edge and vigas on its town side.
static func _segment(k: VBld.Kit, c: Vector3, base: float, top: float, along: Vector2i, inward: Vector2i, low: bool) -> void:
	k.box(Trim.CLAY, Vector3(c.x, (base + top) / 2.0, c.z), Vector3(1.0, top - base, 1.0), MUD)
	# the coping: a lighter rounded cap, a little proud of the wall
	k.box("adobe", Vector3(c.x, top + 0.05, c.z), Vector3(1.04, 0.1, 1.04), COPING)
	if low:
		return
	# merlons along the outer edge (the side away from town), rounded mud blocks
	var out := -inward
	for i in 2:
		var off := -0.25 + i * 0.5
		var mc := c + Vector3(along.x, 0, along.y) * off + Vector3(out.x, 0, out.y) * 0.32
		k.box("adobe", Vector3(mc.x, top + 0.3, mc.z), Vector3(0.3 if along.x != 0 else 0.32, 0.4, 0.32 if along.x != 0 else 0.3), MUD)
		k.box("adobe", Vector3(mc.x, top + 0.52, mc.z), Vector3(0.24 if along.x != 0 else 0.26, 0.06, 0.26 if along.x != 0 else 0.24), COPING)
	# vigas: two log ends on the town side under the walk
	if inward != Vector2i.ZERO:
		for i in 2:
			var off := -0.25 + i * 0.5
			var vc := c + Vector3(along.x, 0, along.y) * off + Vector3(inward.x, 0, inward.y) * 0.6
			k.box("planks", Vector3(vc.x, top - 0.45, vc.z), Vector3(0.14 if along.x != 0 else 0.22, 0.14, 0.22 if along.x != 0 else 0.14), VIGA)


## Which way the wall runs at p (along x or along z), from its wall neighbours.
static func _along(map: Dictionary, p: Vector2i) -> Vector2i:
	var ew := MapGen.get_t(map, p.x - 1, p.y) == MapGen.WALL or MapGen.get_t(map, p.x + 1, p.y) == MapGen.WALL
	var ns := MapGen.get_t(map, p.x, p.y - 1) == MapGen.WALL or MapGen.get_t(map, p.x, p.y + 1) == MapGen.WALL
	return Vector2i(1, 0) if ew or not ns else Vector2i(0, 1)


## The way into town from wall tile p: the side whose neighbour is walkable (or, at a corner, the first that is).
static func _inward(map: Dictionary, p: Vector2i) -> Vector2i:
	for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		var q: Vector2i = p + d
		if q.x < 0 or q.y < 0 or q.x >= map["w"] or q.y >= map["h"]:
			continue
		var t := MapGen.get_t(map, q.x, q.y)
		if t != MapGen.WALL and t != MapGen.TREE and t != MapGen.ROCK:
			return d
	return Vector2i.ZERO


## A gate tower's side: the direction along the wall's line to the road through it (a path tile in line with the wall
## and wall on its far side of it), or zero if p isn't beside a gate.
static func _gate_side(map: Dictionary, p: Vector2i) -> Vector2i:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var q: Vector2i = p + d
		if MapGen.get_t(map, q.x, q.y) == MapGen.PATH and MapGen.get_t(map, p.x - d.x, p.y - d.y) == MapGen.WALL:
			return d
	return Vector2i.ZERO


## A gate tower on p: square, a little wider than the wall, with a curtained window on both faces; on the low south wall a
## broad gatepost no higher than the parapet, with a rounded cap.
static func _tower(k: VBld.Kit, c: Vector3, base: float, top: float, low: bool, inward: Vector2i, windows: Array[Transform3D]) -> void:
	if low:
		k.box(Trim.CLAY, Vector3(c.x, (base + top) / 2.0, c.z), Vector3(1.0, top - base, 1.12), MUD.darkened(0.03))
		VBld._column(k, "adobe", Vector3(c.x, top, c.z), 0.42, 0.08, 12, COPING)
		return
	var tt := top + TOWER_UP
	var clay := MUD.darkened(0.03)
	var mid := tt - 1.0
	var sill := mid - GATE_WINDOW / 2.0
	var head := mid + GATE_WINDOW / 2.0
	k.box(Trim.CLAY, Vector3(c.x, (base + sill) / 2.0, c.z), Vector3(1.16, sill - base, 1.16), clay)
	k.box(Trim.CLAY, Vector3(c.x, (head + tt) / 2.0, c.z), Vector3(1.16, tt - head, 1.16), clay, true)
	var face := inward if inward != Vector2i.ZERO else Vector2i.DOWN
	var n := Vector3(face.x, 0, face.y)
	var along := Vector3.UP.cross(n)
	var jamb := (1.16 - GATE_WINDOW) / 2.0
	var centre := Vector3(c.x, mid, c.z)
	var span := along.abs()
	var depth := n.abs()
	k.box(Trim.CLAY, centre, span * GATE_WINDOW + Vector3.UP * GATE_WINDOW + depth * 0.86, clay)
	for side in [-1.0, 1.0]:
		k.box(Trim.CLAY, centre + along * side * (GATE_WINDOW + jamb) / 2.0,
			span * jamb + Vector3.UP * GATE_WINDOW + depth * 1.16, clay)
		var out: Vector3 = n * side
		windows.append(Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), centre + out * 0.58))
	var gate_band := VBld._loop(Vector2(c.x, c.z), 0.58 * sqrt(2.0), 0.58 * sqrt(2.0), 4, PI / 4.0)
	Trim.ring(k, gate_band, Vector2(c.x, c.z), tt - 0.42)
	k.box("adobe", Vector3(c.x, tt + 0.06, c.z), Vector3(1.24, 0.12, 1.24), COPING)
	# merlons on the four corners and between them
	for sx in [-1, 0, 1]:
		for sz in [-1, 0, 1]:
			if sx == 0 and sz == 0:
				continue
			k.box("adobe", Vector3(c.x + sx * 0.44, tt + 0.32, c.z + sz * 0.44), Vector3(0.3, 0.42, 0.3), MUD)


# ================================================================ the market's street props
## One of the market's props as a mesh (cached): "adobe_stall", "adobe_jars", "adobe_well". Its origin is its tile's
## centre on the ground; it fits within the tile.
static func prop(name: String) -> Mesh:
	if _props.has(name):
		return _props[name]
	var k := VBld.Kit.new()
	k.soft = true
	match name:
		"adobe_stall":
			_stall(k)
		"adobe_jars":
			_jars(k)
		"adobe_well":
			_well(k)
		_:
			return null
	_props[name] = k.mesh()
	return _props[name]


## A market stall: a plank counter on mud legs, four poles and a striped cloth awning, baskets of fruit on the counter.
static func _stall(k: VBld.Kit) -> void:
	var wood := Color("#8a5a36")
	k.box("adobe", Vector3(0, 0.38, -0.08), Vector3(0.86, 0.76, 0.5), MUD.darkened(0.05))
	k.box("planks", Vector3(0, 0.79, -0.06), Vector3(0.92, 0.06, 0.58), wood.lightened(0.1))
	for sx in [-0.42, 0.42]:
		k.box("planks", Vector3(sx, 0.96, -0.36), Vector3(0.06, 1.92, 0.06), wood)
		k.box("planks", Vector3(sx, 0.92, 0.3), Vector3(0.06, 1.84, 0.06), wood)
	_cloth(k, 1.04, Vector3(0, 1.93, -0.39), 0.94, 0.18, Color("#bb5b40"), 16)
	# baskets of fruit
	var fruit := [Color("#f2a33a"), Color("#d8443a"), Color("#8ab83a")]
	for i in 3:
		var bx := -0.28 + i * 0.28
		VBld._column(k, "planks", Vector3(bx, 0.82, 0.06), 0.11, 0.1, 8, Color("#b98a52"))
		for at in [Vector3(-0.05, 0.945, 0.02), Vector3(0.05, 0.945, 0.03), Vector3(0.0, 0.945, -0.05), Vector3(0.0, 1.0, 0.0)]:
			k.blob("color", Vector3(bx, 0, 0.06) + at, Vector3.ONE * 0.052, fruit[i], 10, 6)


## Three clay jars of different sizes, with a little rim on each.
static func _jars(k: VBld.Kit) -> void:
	for j in [[-0.18, -0.1, 0.2, 0.62], [0.2, -0.05, 0.16, 0.48], [0.02, 0.22, 0.13, 0.36]]:
		var c := Vector3(j[0], 0, j[1])
		var r: float = j[2]
		var hh: float = j[3]
		var col := CLAY.lerp(Color("#d89a5a"), float(absi(int(j[0] * 10.0))) * 0.15)
		VBld._column(k, "color", c, r * 0.7, hh * 0.18, 16, col.darkened(0.08))
		VBld._column(k, "color", c + Vector3.UP * hh * 0.18, r, hh * 0.52, 16, col)
		VBld._column(k, "color", c + Vector3.UP * hh * 0.7, r * 0.55, hh * 0.22, 16, col.darkened(0.05))
		VBld._column(k, "color", c + Vector3.UP * hh * 0.92, r * 0.7, hh * 0.08, 16, col.lightened(0.1))
		VBld._column(k, "color", c + Vector3.UP * hh, r * 0.48, 0.006, 14, Color("#3a2418"))


## A round stone well: a low wall of plastered stone, a timber frame over it with a roller, a rope and a bucket.
static func _well(k: VBld.Kit) -> void:
	var wood := Color("#7a4e30")
	VBld._column(k, "adobe", Vector3(0, 0, 0), 0.42, 0.62, 14, COPING.darkened(0.05))
	VBld._column(k, "adobe", Vector3(0, 0.62, 0), 0.45, 0.08, 14, COPING)
	k.box("color", Vector3(0, 0.6, 0), Vector3(0.62, 0.01, 0.62), Color("#22303a"))
	for sx in [-0.4, 0.4]:
		k.box("planks", Vector3(sx, 0.95, 0), Vector3(0.08, 1.3, 0.08), wood)
	k.box("planks", Vector3(0, 1.5, 0), Vector3(0.92, 0.08, 0.1), wood)
	k.box("planks", Vector3(0, 1.32, 0), Vector3(0.6, 0.08, 0.08), wood.lightened(0.1))
	k.box("color", Vector3(0.05, 1.08, 0), Vector3(0.02, 0.44, 0.02), Color("#c8b088"))
	VBld._column(k, "planks", Vector3(0.05, 0.74, 0), 0.08, 0.13, 8, wood.lightened(0.15))


# ================================================================ the town's buildings
## Scaraba's houses and shops (the "adobe" style: a town map's "style", world.gd _building_node), built like Dustwell's
## (frontier_builder.gd) of the house pack's wall sections for doors and windows (HouseBuilder), laid over with sun-dried
## mud in a warm earth colour, with VBld.Kit boxes for the rest:
##   a block of thick walls with rounded corners on a low plinth; a flat roof behind a parapet, stepped up at its
##   corners, with log beam ends (vigas) on two opposing faces. The larger buildings have a smaller second storey
##   with a ladder leaning against it. Shops have wide windows under draped awnings and signs on patterned parapets.
## A building's local origin is the centre of its plot at ground level; its front faces +z.

const HouseBuilder = preload("res://scripts/gfx/house_builder.gd")
const Frontier = preload("res://scripts/gfx/frontier_builder.gd")
const VP = preload("res://scripts/gfx/voxel_props.gd")

## the walls' earth colours: sand, honey, clay, cream, apricot, whitewash
const EARTHS := ["#dcb88a", "#e6c79a", "#d2a274", "#ead6b4", "#e2b08a", "#efe2ca"]
const S := HouseBuilder.STOREY
const IN := HouseBuilder.INSET
const THICK := HouseBuilder.THICK
const PLINTH := 0.18
const PARAPET := 0.45
const BRASS := Color("#f0c850")
const WOOD := Color("#6e4a2e")


## Whether this style builds that building (the Beast Center is the temple every town has, beast_temple.gd; the arena
## and Sky Tower their own).
static func handles(shop: String) -> bool:
	return shop in ["house", "home", "decor"] or shop in VBld.COMMERCIAL


static func build(b: Dictionary) -> Node3D:
	var node := Node3D.new()
	var shop: String = b["shop"]
	var w: float = b["w"]
	var d: float = b["d"]
	var door_lx: float = float(b["door"].x) + 0.5 - (float(b["x"]) + w / 2.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = ("adobe:%s:%d:%d:%d" % [shop, int(b.get("seed", 0)), int(b["x"]), int(b["y"])]).hash()
	var col := Color(EARTHS[absi(int(b["x"]) * 7 + int(b["y"]) * 3) % EARTHS.size()])
	var store := shop in VBld.COMMERCIAL
	# (no storey set back on the roof where people walk not far behind it, world.gd "low": the camera looks over it)
	var two := ((w >= 5) if store else (w >= 4 and rng.randf() < 0.6)) and not bool(b.get("low", false))
	var o := {"col": col, "locked": bool(b.get("locked", false)), "door_lx": door_lx, "store": store,
		"ornate": store or bool(b.get("public", false)), "floors": 2 if two else 1}
	if store:
		o["icon"] = shop
		o["awning"] = Color(VBld.SHOP_ROOF.get(shop, "#c84040"))
	if b.has("words"):
		o["words"] = b["words"]
	b["height"] = _block(node, w, d, rng, o)
	return node


## A house for the outskirts, past the map's edge: [node, radius].
static func backdrop(rng: RandomNumberGenerator) -> Array:
	var w := float(rng.randi_range(4, 6))
	var d := 4.0
	# the door in the middle of its front (a map tile, in the same coordinates as x)
	var x := rng.randi_range(0, 60)
	var b := {"shop": "decor", "x": x, "y": rng.randi_range(0, 9), "w": w, "d": d, "door": Vector2i(x + int(w) / 2, 3), "seed": rng.randi()}
	var node := build(b)
	for c in node.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return [node, maxf(w, d) * 0.5]


## Scaraba seen from the desert (scaraba_desert.gd TOWN_FRONT): the town's south wall stands on the desert map's W tiles
## along row "y" (wall() with "outside" south, its gateway's towers either side of the trail); this adds the rest,
## off the map's north edge: a corner tower at each end of the wall ("span", its end tiles), the side walls running
## back from them, a street of packed earth carrying the trail on through the gateway ("gate", its two tiles), houses
## either side of the street with more behind, one across its far end, and palms over the wall from the gardens.
static func town_front(spec: Dictionary) -> Node3D:
	var y := int(spec["y"])
	var x0 := int(spec["span"][0])
	var x1 := int(spec["span"][1])
	var g0 := int(spec["gate"][0])
	var g1 := int(spec["gate"][1])
	var depth := int(spec.get("depth", 14))
	var tall := float(spec.get("tall", TALL))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(spec.get("seed", 7))
	var root := Node3D.new()
	root.name = "ScarabaFront"
	var k := VBld.Kit.new()
	k.soft = true
	var windows: Array[Transform3D] = []
	var base := -0.3
	for end in [[x0, Vector2i(1, 0)], [x1, Vector2i(-1, 0)]]:
		var ex: int = end[0]
		var inward: Vector2i = end[1]
		_tower(k, Vector3(ex + 0.5, 0, y + 0.5), base, tall, false, Vector2i(0, -1), windows)
		for i in range(1, depth + 1):
			_segment(k, Vector3(ex + 0.5, 0, y - i + 0.5), base, tall, Vector2i(0, 1), inward, false)
	# the street on from the gateway, a little paler than the sand, to the house across its end
	var street := Color("#ead7a8")
	k.box("adobe", Vector3((g0 + g1 + 1) / 2.0, 0.015, y - depth / 2.0 + 0.5), Vector3(g1 - g0 + 1.6, 0.05, depth), street)
	var wall_mi := MeshInstance3D.new()
	wall_mi.mesh = _wall_mesh(k, windows)
	root.add_child(wall_mi)
	# the houses: a row along each side of the street a few tiles in, a second row behind it, set off from each other
	var spots := []
	for row in 2:
		var back := 2.6 + row * 5.0
		var x := float(x0) + 2.0 + row * 2.5
		while x < x1 - 2.0:
			var r := rng.randf_range(2.0, 3.0)
			var cx := x + r
			# (clear of the street and a tile of its sides, so the gateway shows the street running on)
			if cx + r > g0 - 1.0 and cx - r < g1 + 2.0:
				x = g1 + 2.5
				continue
			if cx + r > x1 - 1.0:
				break
			spots.append(Vector3(cx, 0, y - back - rng.randf_range(0.0, 0.8)))
			x = cx + r + rng.randf_range(0.6, 1.6)
	spots.append(Vector3((g0 + g1 + 1) / 2.0, 0, y - depth - 2.0))
	for at: Vector3 in spots:
		var made := backdrop(rng)
		var house: Node3D = made[0]
		house.position = at
		root.add_child(house)
	# palms in the gardens between the wall and the first houses, their crowns over the wall
	for i in 6:
		var px := rng.randf_range(x0 + 2.0, x1 - 1.0)
		if px > g0 - 1.5 and px < g1 + 2.5:
			continue
		var name := "palm" if rng.randf() < 0.65 else "palm_bent"
		if not VA.has(name):
			continue
		var palm := VA.instance(name, rng.randf_range(4.2, 5.6))
		palm.position += Vector3(px, 0, y - rng.randf_range(1.2, 2.0))
		palm.rotation.y = rng.randf() * TAU
		root.add_child(palm)
	return root


## The building: its ground storey with the door, the flat roof, and the storey set back above. Returns its top.
static func _block(node: Node3D, w: float, d: float, rng: RandomNumberGenerator, o: Dictionary) -> float:
	var k := VBld.Kit.new()
	k.soft = true
	var col: Color = o["col"]
	var mat: Material = HouseBuilder.wall_material(Trim.CLAY, col)
	var ornate: bool = o["ornate"]
	var door_lx: float = o["door_lx"]
	var hb = HouseBuilder.new()
	hb.node = node
	hb.w = w
	hb.d = d
	hb.curtained_windows = true
	hb.rng.seed = rng.randi()
	var zf := d / 2.0 - IN
	var x0 := -w / 2.0 + IN + THICK
	var x1 := w / 2.0 - IN - THICK
	# the plinth, and a step at the door
	k.box(Trim.CLAY, Vector3(0, PLINTH / 2.0, 0), Vector3(w - 0.08, PLINTH, d - 0.08), col.darkened(0.12))
	k.box(Trim.CLAY, Vector3(door_lx, PLINTH / 4.0, zf + 0.12), Vector3(1.3, PLINTH / 2.0, 0.24), col.darkened(0.18))
	var y := PLINTH
	# ---- the ground storey
	var dw := 1.5
	var door: String = "door_1" if o["locked"] else String(VBld.PACK_DOORS[rng.randi_range(0, VBld.PACK_DOORS.size() - 1)])
	hb.place(door, Vector2i(0, 1), door_lx, dw, y, mat)
	if o["locked"]:
		VBld._door_lock(k, Vector3(door_lx, y + 1.0, zf + 0.02), 0.8, 1.9)
	else:
		k.box("color", Vector3(door_lx + 0.27, y + 0.95, zf + 0.05), Vector3(0.07, 0.07, 0.07), BRASS)
	var kind := "wide" if o["store"] else "cottage"
	Frontier._openings(hb, x0, door_lx - dw / 2.0, y, mat, kind)
	Frontier._openings(hb, door_lx + dw / 2.0, x1, y, mat, kind)
	Frontier._walls(hb, x0, x1, d, y, mat)
	_round_corners(k, w, d, y, S, col, ornate)
	var top := y + S
	_roof(k, w, d, top, col, rng, true, ornate, o["store"])
	var peak := top + 0.16 + PARAPET + 0.4
	if o["store"]:
		_awning(k, w, zf, y, o["awning"])
		_sign(node, k, w, zf, top, o)
	# ---- the storey set back on the roof: at the back, to one side or in the middle
	if int(o["floors"]) == 2:
		var uw := maxf(3.0, roundf(w * 0.62))
		var ud := maxf(2.2, roundf(d * 0.55 * 2.0) / 2.0)
		var ux: float = [-(w - uw) / 2.0, 0.0, (w - uw) / 2.0][rng.randi_range(0, 2)]
		var up := Node3D.new()
		up.position = Vector3(ux, 0, -d / 2.0 + ud / 2.0)
		node.add_child(up)
		var hu = HouseBuilder.new()
		hu.node = up
		hu.w = uw
		hu.d = ud
		hu.curtained_windows = true
		hu.rng.seed = rng.randi()
		var uy := top + 0.16
		var ux0 := -uw / 2.0 + IN + THICK
		var ux1 := uw / 2.0 - IN - THICK
		Frontier._openings(hu, ux0, ux1, uy, mat, "house")
		Frontier._walls(hu, ux0, ux1, ud, uy, mat)
		var uk := VBld.Kit.new()
		uk.soft = true
		_round_corners(uk, uw, ud, uy, S, col, ornate)
		_roof(uk, uw, ud, uy + S, col, rng, false, ornate, o["store"])
		# a ladder leaning on its front from the roof below, at the end nearer the middle of the building
		var lx := ux1 - 0.3 if ux <= 0.0 else ux0 + 0.3
		var zu := ud / 2.0 - IN
		_ladder(uk, Vector3(lx, uy, zu + 0.55), Vector3(lx, uy + S + 0.5, zu + 0.06))
		hu.finish()
		var um := MeshInstance3D.new()
		um.mesh = uk.mesh()
		up.add_child(um)
		peak = uy + S + 0.16 + PARAPET + 0.4
	hb.finish()
	var km := MeshInstance3D.new()
	km.mesh = k.mesh()
	node.add_child(km)
	return peak


## Rounded clay buttresses seal the corners. Public facades get tiered feet and glazed capital bands.
static func _round_corners(k: VBld.Kit, w: float, d: float, y0: float, h: float, col: Color, ornate: bool) -> void:
	var radius := 0.32 if ornate else 0.25
	var lime := col.lightened(0.23)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var foot := Vector3(sx * (w / 2.0 - IN - THICK / 2.0), y0, sz * (d / 2.0 - IN - THICK / 2.0))
			VBld._column(k, Trim.CLAY, foot, radius, h, 12, col)
			VBld._column(k, Trim.CLAY, foot, radius + 0.07, 0.23, 12, col.darkened(0.12))
			VBld._column(k, Trim.CLAY, foot + Vector3.UP * 0.23, radius + 0.035, 0.07, 12, lime)
			VBld._column(k, Trim.CLAY, foot + Vector3.UP * (h - 0.20), radius + 0.06, 0.20, 12, lime)
			if ornate:
				VBld._column(k, Trim.CLAY, foot + Vector3.UP * (h - 0.43), radius + 0.035, 0.23, 12, col.darkened(0.14))
				VBld._column(k, Trim.CLAY, foot + Vector3.UP * (h - 0.39), radius + 0.05, 0.10, 12, Color("#64847a"))
				VBld._column(k, Trim.CLAY, foot + Vector3.UP * 0.32, radius + 0.025, 0.10, 12, lime)


## A flat roof and capped parapet. The exposed viga ends share one axis, clear of shop awnings.
static func _roof(k: VBld.Kit, w: float, d: float, top: float, col: Color, rng: RandomNumberGenerator, spouts: bool, ornate: bool, side_vigas: bool) -> void:
	var cope := col.lightened(0.12)
	k.box(Trim.CLAY, Vector3(0, top + 0.08, 0), Vector3(w - 0.12, 0.16, d - 0.12), col.darkened(0.06))
	var yp := top + 0.16
	var t := 0.24
	var hx := w / 2.0 - 0.06 - t / 2.0
	var hz := d / 2.0 - 0.06 - t / 2.0
	for sz in [-1.0, 1.0]:
		k.box(Trim.CLAY, Vector3(0, yp + PARAPET / 2.0, sz * hz), Vector3(w - 0.12, PARAPET, t), col)
		k.box(Trim.CLAY, Vector3(0, yp + PARAPET + 0.04, sz * hz), Vector3(w - 0.08, 0.08, t + 0.06), cope)
	for sx in [-1.0, 1.0]:
		k.box(Trim.CLAY, Vector3(sx * hx, yp + PARAPET / 2.0, 0), Vector3(t, PARAPET, d - 0.12), col)
		k.box(Trim.CLAY, Vector3(sx * hx, yp + PARAPET + 0.04, 0), Vector3(t + 0.06, 0.08, d - 0.08), cope)
	if ornate:
		var px := w / 2.0 - 0.06
		var pz := d / 2.0 - 0.06
		Trim.ring(k, [Vector2(-px, -pz), Vector2(px, -pz), Vector2(px, pz), Vector2(-px, pz)], Vector2.ZERO, yp + 0.065)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var cap := Vector3(sx * (hx - 0.06), yp + PARAPET, sz * (hz - 0.06))
			var size := 0.58 if ornate else 0.48
			k.box(Trim.CLAY, cap + Vector3.UP * 0.07, Vector3(size + 0.1, 0.14, size + 0.1), cope)
			k.box(Trim.CLAY, cap + Vector3.UP * 0.22, Vector3(size, 0.24, size), col)
			k.box(Trim.CLAY, cap + Vector3.UP * 0.37, Vector3(size + 0.04, 0.08, size + 0.04), cope)
	var span := d if side_vigas else w
	var reach := (w if side_vigas else d) / 2.0 - IN
	var axis := Vector3.RIGHT if side_vigas else Vector3.BACK
	var along := Vector3.BACK if side_vigas else Vector3.RIGHT
	var beam_size := Vector3(0.29, 0.14, 0.14) if side_vigas else Vector3(0.14, 0.14, 0.29)
	var n := maxi(2, int((span - 0.8) / 0.76))
	for side in [-1.0, 1.0]:
		for i in n:
			var p := (span - 1.15) * ((float(i) + 0.5) / n - 0.5)
			# Embed just the heel of each viga in the wall skin.
			var at: Vector3 = along * p + axis * side * (reach + 0.115) + Vector3.UP * (top - 0.18)
			k.box("wood_dark", at, beam_size, WOOD, true, axis)
	if spouts:
		var sides := [-1.0, 1.0] if w >= 5 else [1.0 if rng.randf() < 0.5 else -1.0]
		var size := Vector3(0.33, 0.10, 0.19) if side_vigas else Vector3(0.19, 0.10, 0.33)
		for side in sides:
			var at: Vector3 = axis * side * (reach + 0.16) + along * (span / 2.0 - 0.82) + Vector3.UP * (yp + 0.12)
			k.box("wood_dark", at, size, WOOD.lightened(0.1), true, axis)


## The storefront's dyed cloth hangs from the wall rod and two outer ties.
static func _awning(k: VBld.Kit, w: float, zf: float, y: float, colour: Color) -> void:
	var anchor := Vector3(0, y + 2.78, zf + 0.035)
	var span := w - 0.64
	var depth := 1.30
	var drop := 0.36
	var dye := colour.lerp(Color("#93663f"), 0.3)
	_cloth(k, span, anchor, depth, drop, dye, 36)
	k.box("wood_dark", anchor, Vector3(span + 0.10, 0.056, 0.06), WOOD)
	for s in [-1.0, 1.0]:
		var wall := anchor + Vector3(s * span * 0.5, 0.31, 0)
		var tie := wall + Vector3(0, -0.55, depth * 0.8)
		k.box("wood_dark", wall, Vector3(0.10, 0.08, 0.10), WOOD)
		VBld._beam(k, "fabric", wall, tie, 0.021, Color("#cba77b"))


## A single piece of cloth with a sag between the ties, folds through the span and a loose, dipped hem.
static func _cloth(k: VBld.Kit, span: float, anchor: Vector3, depth: float, drop: float, dye: Color, columns: int) -> void:
	var hem := dye.lerp(Color("#e0ae73"), 0.58)
	var points := func(u: float, v: float) -> Vector3:
		var sag := sin(PI * u)
		var edge := smoothstep(0.74, 1.0, v)
		var folds := sin(u * TAU * 5.0 + v * 0.65) * sin(PI * u)
		var z := depth * (v - 0.12 * edge + 0.035 * folds * edge)
		var y := -drop * (0.62 * v + (0.40 + 0.35 * sag) * edge + 0.42 * sag * sin(PI * v))
		y += drop * 0.12 * folds * v
		return anchor + Vector3((u - 0.5) * span, y, z)
	var rows := 12
	for i in columns:
		var u0 := float(i) / columns
		var u1 := float(i + 1) / columns
		for j in rows:
			var v0 := float(j) / rows
			var v1 := float(j + 1) / rows
			var a: Vector3 = points.call(u0, v0)
			var b: Vector3 = points.call(u1, v0)
			var c: Vector3 = points.call(u1, v1)
			var d: Vector3 = points.call(u0, v1)
			var normal := (d - a).cross(b - a).normalized()
			var colour := hem if j == rows - 2 or i in [1, columns - 2] else dye
			k.poly("fabric", [a, b, c, d], normal, colour)
			k.poly("fabric", [a, b, c, d], -normal, colour.darkened(0.16))


## A shop's sign: a board on the front parapet with its icon, or words, painted on it.
static func _sign(node: Node3D, k: VBld.Kit, w: float, zf: float, top: float, o: Dictionary) -> void:
	var z := zf + 0.04
	var sy := top + 0.16 + PARAPET * 0.5 + 0.1
	var brand: Color = o.get("awning", Color("#5a3424"))
	var board := Finish.board(String(o["icon"]), VBld.SIGN_SIZE) if o.has("icon") and not o.has("words") else null
	if o.has("words"):
		var text := String(o["words"])
		var bw := minf(w - 0.6, maxf(VBld.SIGN_SIZE.x, 0.42 * text.length() + 0.5))
		k.box("planks", Vector3(0, sy, z + 0.04), Vector3(bw, VBld.SIGN_SIZE.y, 0.16), Color("#f4ecdc"), true)
		k.box("color", Vector3(0, sy, z + 0.125), Vector3(bw - 0.14, 0.5, 0.02), brand.darkened(0.3))
		Finish.frame(k, Vector3(0, sy, z + 0.135), Vector2(bw, VBld.SIGN_SIZE.y))
		Frontier._words(node, text, Vector3(0, sy, z + 0.14), Color("#ffe7a8"))
	elif board != null:
		board.position = Vector3(0, sy, z + 0.07)
		node.add_child(board)
	elif o.has("icon"):
		k.box("planks", Vector3(0, sy, z), Vector3(VBld.SIGN_SIZE.x, VBld.SIGN_SIZE.y, 0.06), Color("#f4ecdc"))
		k.box("color", Vector3(0, sy, z + 0.035), Vector3(1.5, 0.42, 0.02), brand.darkened(0.25))
		var icon := MeshInstance3D.new()
		icon.mesh = VP.icon(String(o["icon"]))
		icon.position = Vector3(0, sy - 0.02, VBld._on_face(icon.mesh, z + 0.05))
		node.add_child(icon)


## A wooden ladder from its foot `a` to its top `b`: two rails (short boxes stepped up the slope) and rungs.
static func _ladder(k: VBld.Kit, a: Vector3, b: Vector3) -> void:
	var wood := Color("#8a5a36")
	var len := a.distance_to(b)
	var n := int(len / 0.2)
	for sx in [-0.2, 0.2]:
		for i in n:
			var p := a.lerp(b, (float(i) + 0.5) / n)
			k.box("planks", Vector3(a.x + sx, p.y, p.z), Vector3(0.06, len / n + 0.03, 0.06), wood)
	var rungs := int(len / 0.38)
	for i in rungs:
		var p := a.lerp(b, (float(i) + 0.7) / (float(rungs) + 0.4))
		k.box("planks", Vector3(a.x, p.y, p.z), Vector3(0.4, 0.05, 0.05), wood.lightened(0.1))
