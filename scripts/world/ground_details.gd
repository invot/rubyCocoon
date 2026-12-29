extends RefCounted
## The small things lying about that make each map its own place: shells on one beach, fallen petals on a city's
## setts, mushrooms under a wood's trees, sherds in a desert town. Only to look at: nothing here blocks, can be picked
## up or casts a shadow. Each piece is a little cluster (one mesh of several things), scattered in drifts and leaning
## against the tile edges (a path's verge, a tree's foot) so the edges stop reading as a grid.

const MapGen = preload("res://scripts/world/map_gen.gd")
const Elev = preload("res://scripts/world/elevation.gd")
const LP = preload("res://scripts/gfx/lp_builder.gd")

## how many shapes of each cluster there are
const VARIANTS := 3

## Each map's own mix. Per zone: [share of its tiles, kinds...]; a kind is "name" or "name:#colour".
## Zones: lawn (open ground), verge (ground beside a path or square), foot (beside a tree, rock or hedge), bank
## (land beside water), shore (sand beside water), sand (other sand), path, paving.
const RECIPES := {
	"caccoon": {
		"lawn": [0.14, "daisy", "clover", "clover", "bloom:#f58fb8", "bloom:#fbf3f0"],
		"verge": [0.4, "pebbles:#cabb9e", "clover", "daisy"],
		"foot": [0.4, "mushroom:#d9a86c", "fern:#4f9a3c", "pebbles:#b9ad98"],
		"shore": [0.3, "shell:#f6d9c4", "shell:#f2b8a8", "starfish:#f08a52", "driftwood", "pebbles:#d8ccb0"],
		"path": [0.08, "pebbles:#b39a74"],
	},
	"route1": {
		"lawn": [0.14, "bloom:#f4d23c", "bloom:#9b7be0", "clover", "daisy", "twigs"],
		"verge": [0.4, "pebbles:#c4b393", "clover", "bloom:#f4d23c"],
		"foot": [0.55, "mushroom:#d8483a", "fern:#3f8c36", "leaves:#b9883c", "mushroom:#d9a86c", "twigs"],
		"shore": [0.25, "shell:#f6d9c4", "driftwood", "pebbles:#d8ccb0"],
		"path": [0.1, "pebbles:#a8916c", "leaves:#b9883c"],
	},
	"tidewater": {
		"lawn": [0.12, "daisy", "petals:#f7c9da", "clover"],
		"verge": [0.3, "moss:#6f9648", "pebbles:#b6aea2", "petals:#fbf1ea"],
		"foot": [0.45, "moss:#5f8a40", "fern:#4a9040", "leaves:#a9a04a", "petals:#f7c9da"],
		"paving": [0.07, "petals:#f7c9da", "petals:#fbf1ea", "leaves:#a9883c", "moss:#7a9450"],
		"path": [0.05, "leaves:#a9883c", "petals:#f7c9da"],
		"shore": [0.3, "shell:#efe2d0", "pebbles:#c8bca8"],
	},
	"shellhaven": {
		"lawn": [0.12, "bloom:#f2486a", "bloom:#ff9a3c", "clover", "frond:#8fae3c"],
		"verge": [0.45, "shell:#fbe4d8", "pebbles:#f1e8da", "bloom:#f2486a"],
		"foot": [0.45, "frond:#a98a44", "fern:#2f9a48", "shell:#f2b8a8"],
		"shore": [0.45, "shell:#fbe4d8", "shell:#f2b8a8", "shell:#d8b8e8", "starfish:#f06a4a", "kelp:#5c7a30", "pebbles:#f1e8da"],
		"sand": [0.14, "shell:#fbe4d8", "pebbles:#e6dcc4", "frond:#a98a44"],
		"path": [0.08, "shell:#fbe4d8", "pebbles:#e6dcc4"],
	},
	"route2": {
		"lawn": [0.16, "fern:#2f9a48", "bloom:#f2486a", "frond:#8fae3c", "clover"],
		"verge": [0.45, "pebbles:#e6dcc4", "fern:#3aa050", "bloom:#ffd040"],
		"foot": [0.6, "frond:#a98a44", "fern:#238a40", "mushroom:#e8c890", "twigs"],
		"shore": [0.35, "shell:#fbe4d8", "driftwood", "kelp:#5c7a30", "starfish:#f08a52"],
		"path": [0.1, "leaves:#8fa83c", "pebbles:#c8ac80"],
	},
	"kelpwick": {
		"lawn": [0.13, "clover", "bloom:#6aa8f0", "daisy", "twigs"],
		"verge": [0.4, "pebbles:#9ea8a4", "clover", "bloom:#6aa8f0"],
		"foot": [0.45, "mushroom:#8a6a4a", "fern:#3c8c50", "moss:#4f8448"],
		"shore": [0.45, "kelp:#4f6e2c", "kelp:#7a6a28", "starfish:#d8603a", "driftwood", "shell:#c8d8e0", "pebbles:#8e9a98"],
		"sand": [0.12, "driftwood", "pebbles:#c8c0a8"],
		"path": [0.08, "pebbles:#a89878"],
	},
	"reef": {
		"lawn": [0.14, "bloom:#f2486a", "frond:#8fae3c", "fern:#2f9a48"],
		"verge": [0.4, "coral:#f07a8a", "pebbles:#f1e8da", "shell:#fbe4d8"],
		"foot": [0.45, "fern:#2a9460", "frond:#a98a44"],
		"shore": [0.55, "coral:#f0607a", "coral:#f59a3c", "coral:#b070e0", "starfish:#f06a4a", "starfish:#6a8ae0", "shell:#fbe4d8"],
		"sand": [0.2, "coral:#f07a8a", "shell:#f2b8a8", "pebbles:#e6dcc4", "starfish:#f5a04a"],
		"path": [0.1, "shell:#fbe4d8", "pebbles:#e6dcc4"],
	},
	"route3": {
		"lawn": [0.14, "ripples:#d8b880", "pebbles:#b8966a", "twigs", "bones", "cracks:#8a6a44"],
		"sand": [0.14, "ripples:#d8bc84", "pebbles:#b8966a", "bones", "twigs"],
		"shore": [0.2, "shell:#efe2d0", "pebbles:#c8b490"],
		"verge": [0.35, "pebbles:#a88a62", "twigs", "cracks:#8a6a44"],
		"foot": [0.4, "tumbleweed", "pebbles:#9a7e5a", "twigs", "bones"],
		"path": [0.08, "pebbles:#9a7a54", "cracks:#84623e"],
	},
	"dustwell": {
		"lawn": [0.13, "pebbles:#b08a60", "cracks:#8a6440", "twigs", "ripples:#d4b078"],
		"sand": [0.13, "ripples:#d4b078", "pebbles:#b08a60", "shards:#b86a40"],
		"shore": [0.3, "reeds:#8a9a48", "pebbles:#b0a080", "clover"],
		"bank": [0.45, "reeds:#7f9444", "reeds:#9aa050", "pebbles:#a89870"],
		"verge": [0.35, "pebbles:#9a7a54", "shards:#b86a40", "twigs"],
		"foot": [0.4, "tumbleweed", "shards:#a85a38", "pebbles:#8e7050"],
		"path": [0.08, "cracks:#80603c", "pebbles:#9a7a54"],
	},
	"sundown": {
		"lawn": [0.12, "pebbles:#c09a68", "shards:#c0643c", "ripples:#dcb87c", "twigs"],
		"sand": [0.12, "ripples:#dcb87c", "pebbles:#c09a68", "shards:#c0643c"],
		"verge": [0.3, "pebbles:#a8845a", "shards:#c0643c", "shards:#3f8a94", "clover"],
		"foot": [0.4, "frond:#8a9a40", "shards:#b85a38", "tumbleweed", "bloom:#e8486a"],
		"paving": [0.05, "shards:#c0643c", "frond:#a89048", "petals:#e8587a", "pebbles:#b89a74"],
		"path": [0.06, "pebbles:#9a7a54", "shards:#c0643c"],
		"bank": [0.4, "reeds:#7f9444", "pebbles:#a89870"],
	},
	"dustwell_channel": {
		"lawn": [0.16, "pebbles:#a8603e", "cracks:#7a3e28", "twigs", "bones"],
		"sand": [0.14, "ripples:#d09870", "pebbles:#a8603e"],
		"shore": [0.35, "reeds:#98964c", "pebbles:#b07a58", "driftwood"],
		"bank": [0.4, "reeds:#98964c", "pebbles:#a8603e"],
		"verge": [0.35, "pebbles:#944e32", "cracks:#7a3e28"],
		"foot": [0.45, "tumbleweed", "pebbles:#8a4a30", "twigs"],
		"path": [0.08, "cracks:#7a3e28", "pebbles:#944e32"],
	},
	"route4": {
		"lawn": [0.16, "pebbles:#a8603e", "cracks:#7a3e28", "bones", "twigs"],
		"sand": [0.14, "ripples:#d09870", "pebbles:#a8603e", "bones"],
		"verge": [0.35, "pebbles:#944e32", "cracks:#7a3e28", "twigs"],
		"foot": [0.45, "tumbleweed", "pebbles:#8a4a30", "shards:#a85a3a", "twigs"],
		"path": [0.09, "cracks:#7a3e28", "pebbles:#944e32"],
	},
	"route5": {
		"lawn": [0.1, "ripples:#dcb87c", "pebbles:#b8966a", "bones", "cracks:#8a6a44"],
		"sand": [0.1, "ripples:#dcb87c", "bones", "pebbles:#b8966a", "shards:#b86a40"],
		"verge": [0.25, "pebbles:#a88a62", "twigs"],
		"foot": [0.35, "tumbleweed", "bones", "pebbles:#9a7e5a"],
		"bank": [0.4, "reeds:#7f9444", "pebbles:#a89870"],
		"shore": [0.3, "reeds:#8a9a48", "clover"],
	},
	"valkoog_road": {
		"lawn": [0.13, "pebbles:#8a7260", "cracks:#5e4634", "bones", "ripples:#cca874"],
		"sand": [0.13, "ripples:#cca874", "bones", "shards:#8a5a48", "pebbles:#8a7260"],
		"verge": [0.35, "pebbles:#76604e", "shards:#4a6a7a", "twigs"],
		"foot": [0.45, "tumbleweed", "bones", "shards:#8a5a48", "pebbles:#76604e"],
		"path": [0.09, "cracks:#5e4634", "shards:#8a5a48"],
	},
	"route5b": {
		"lawn": [0.2, "bloom:#f4d23c", "bloom:#e8584a", "bloom:#9b7be0", "bloom:#fbf3f0", "daisy", "clover", "twigs"],
		"verge": [0.45, "pebbles:#bfae8c", "clover", "bloom:#f4d23c", "daisy"],
		"foot": [0.55, "mushroom:#c88a4a", "fern:#4f9a3c", "leaves:#c8943c", "twigs", "mushroom:#d8483a"],
		"sand": [0.12, "pebbles:#c0a878", "twigs", "ripples:#d8c088"],
		"bank": [0.4, "reeds:#6f9a48", "bloom:#6aa8f0", "pebbles:#a8a08a"],
		"shore": [0.3, "reeds:#7f9a48", "pebbles:#c0b090", "driftwood"],
		"path": [0.08, "pebbles:#a08c68", "leaves:#c8943c"],
	},
}

static var _meshes := {}
static var _material: StandardMaterial3D


## The map's details as mesh -> transforms (in authored, unwandered space; the caller bends them with the ground).
## ground: the terrain mesh (ground_y). Fewer on the lowest graphics setting.
static func place(map: Dictionary, map_id: String, ground, thin := false) -> Dictionary:
	var out := {}
	var recipe: Dictionary = RECIPES.get(map_id.get_slice("#", 0), {})
	if recipe.is_empty() or ground == null or not map.has("grid"):
		return out
	var w: int = map["w"]
	var h: int = map["h"]
	var taken := _taken(map)
	var rng := RandomNumberGenerator.new()
	rng.seed = map_id.hash() + 5081
	var drift := FastNoiseLite.new()
	drift.seed = map_id.hash() % 100000
	drift.frequency = 0.17
	var rects: Array = map.get("detail_rects", [Rect2i(0, 0, w, h)])
	for r: Rect2i in rects:
		for y in range(maxi(1, r.position.y), mini(h - 1, r.end.y)):
			for x in range(maxi(1, r.position.x), mini(w - 1, r.end.x)):
				var p := Vector2i(x, y)
				if taken.has(p) or Elev.diagonal(map, p) != 0 or Elev.ramp_dir(map, p) != Vector2i.ZERO:
					continue
				var spot := _zone(map, p)
				var zone: String = spot[0]
				if not recipe.has(zone):
					continue
				var mix: Array = recipe[zone]
				# thick in drifts, thin between them
				var share: float = float(mix[0]) * (2.4 if drift.get_noise_2d(x, y) > 0.1 else 0.8)
				if thin:
					share *= 0.4
				if rng.randf() >= share:
					continue
				var toward := Vector2(spot[1])
				var at := Vector2(x + 0.5, y + 0.5)
				if toward == Vector2.ZERO:
					at += Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3))
				else:
					# leaning against that side, somewhere along it
					var reach := rng.randf_range(0.38, 0.52) if zone == "verge" else rng.randf_range(0.2, 0.36)
					at += toward * reach + Vector2(-toward.y, toward.x) * rng.randf_range(-0.35, 0.35)
				var height: float = ground.ground_y(x + 0.5 + toward.x * 0.3, y + 0.5 + toward.y * 0.3)
				if zone == "verge":
					# (grass stands a little proud of paving: sit on the lower of the two)
					height = minf(height, ground.ground_y(x + 0.5 + toward.x, y + 0.5 + toward.y))
				if not is_finite(height):
					continue
				var kind: String = mix[rng.randi_range(1, mix.size() - 1)]
				var mesh := cluster(kind, rng.randi_range(0, VARIANTS - 1))
				if not out.has(mesh):
					out[mesh] = []
				var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.2, 1.65))
				out[mesh].append(Transform3D(basis, Vector3(at.x, height, at.y)))
	return out


## What breaks the ruled lines where ground meets ground at another height: rubble of the cliff's own stone lying at
## its foot, turf spilling over the lip on green land, stones along a low bank. mesh -> transforms, as place().
## rock: the cliff's tint; turf: the biome's tuft colour.
static func edges(map: Dictionary, map_id: String, ground, rock: Color, turf: Color) -> Dictionary:
	var out := {}
	if ground == null or not map.has("grid") or not Elev.has(map) or map.has("streamed_desert"):
		return out
	var w: int = map["w"]
	var h: int = map["h"]
	var taken := _taken(map)
	var rng := RandomNumberGenerator.new()
	rng.seed = map_id.hash() + 9127
	var stone := "rubble:#" + rock.darkened(0.06).to_html(false)
	var spill := "overhang:#" + turf.to_html(false) if turf.g > turf.r else ""
	var shingle := "pebbles:#" + rock.lerp(Color("#d8d0c0"), 0.55).to_html(false)
	# (a town's retaining walls are kept swept)
	var swept: bool = map.get("cliffs", "") == "walls"
	var rects: Array = map.get("detail_rects", [Rect2i(0, 0, w, h)])
	for r: Rect2i in rects:
		for y in range(maxi(1, r.position.y), mini(h - 1, r.end.y)):
			for x in range(maxi(1, r.position.x), mini(w - 1, r.end.x)):
				var p := Vector2i(x, y)
				if taken.has(p) or Elev.ramp_dir(map, p) != Vector2i.ZERO:
					continue
				var t := MapGen.get_t(map, x, y)
				if not t in [MapGen.GRASS, MapGen.SAND, MapGen.PATH, MapGen.TREE, MapGen.ROCK, MapGen.BUSH]:
					continue
				var green: bool = t in [MapGen.GRASS, MapGen.TREE, MapGen.BUSH]
				var mid := Vector2(x + 0.5, y + 0.5)
				var code := Elev.diagonal(map, p)
				if code != 0:
					# along a diagonal cliff: down is the way the low half lies
					var down := Vector2.ZERO
					for s: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
						down += Vector2(s) * (-1.0 if Elev.on_high_half(code, 0.5 + s.x * 0.4, 0.5 + s.y * 0.4) else 1.0)
					down = down.normalized()
					var low := Elev.plane(map, p, 0.5 + down.x * 0.25, 0.5 + down.y * 0.25)
					var high := Elev.plane(map, p, 0.5 - down.x * 0.25, 0.5 - down.y * 0.25)
					if high - low < 0.4:
						continue
					var lift := 0.1 if green else 0.0
					var yaw := atan2(down.x, down.y)
					# (a face looking north is out of the camera's sight, and so is what lies at its foot)
					if not swept and down.y > -0.3 and rng.randf() < 0.6:
						_lay(out, rng, stone, mid + down * rng.randf_range(0.22, 0.3), low + lift, yaw)
					if green and spill != "" and rng.randf() < 0.7:
						_lay(out, rng, spill, mid - down * 0.06, high + lift, yaw)
					continue
				for d: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
					var q := p + d
					var mine := Elev.edge(map, p, d)
					var rise := Elev.edge(map, q, -d) - mine
					var along := Vector2(-d.y, d.x) * rng.randf_range(-0.2, 0.2)
					var kind := ""
					var reach := 0.0
					if rise > 0.4:
						# (a cliff to the south hides its own foot)
						if not swept and d != Vector2i.DOWN and rng.randf() < 0.55:
							kind = stone
							reach = 0.34
					elif rise < -0.4:
						if green and spill != "" and rng.randf() < 0.75:
							kind = spill
							reach = 0.43
					elif t in [MapGen.GRASS, MapGen.SAND] and MapGen.get_t(map, q.x, q.y) == MapGen.WATER and rng.randf() < 0.3:
						kind = shingle
						reach = 0.34
					if kind == "":
						continue
					var at := mid + Vector2(d) * reach + along
					# (not out over a rounded-off corner)
					var height: float = ground.ground_y(at.x, at.y)
					if not is_finite(height) or absf(height - mine) > 0.25:
						continue
					_lay(out, rng, kind, at, height, atan2(d.x, d.y))
	return out


static func _lay(out: Dictionary, rng: RandomNumberGenerator, kind: String, at: Vector2, y: float, yaw: float) -> void:
	var mesh := cluster(kind, rng.randi_range(0, 1))
	if not out.has(mesh):
		out[mesh] = []
	var basis := Basis(Vector3.UP, yaw + rng.randf_range(-0.2, 0.2)).scaled(Vector3.ONE * rng.randf_range(0.9, 1.3))
	out[mesh].append(Transform3D(basis, Vector3(at.x, y, at.y)))


## [zone, the side its things lean against (ZERO: none)] of tile p; ["", ZERO] where nothing lies.
static func _zone(map: Dictionary, p: Vector2i) -> Array:
	var t := MapGen.get_t(map, p.x, p.y)
	if not t in [MapGen.GRASS, MapGen.SAND, MapGen.PATH, MapGen.PLAZA]:
		return ["", Vector2i.ZERO]
	var here := Elev.surface(map, p)
	var wet := Vector2i.ZERO
	var paved := Vector2i.ZERO
	var solid := Vector2i.ZERO
	for d: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		var c := MapGen.get_t(map, p.x + d.x, p.y + d.y)
		if c in [MapGen.WATER, MapGen.SHALLOWS]:
			wet = d
		# (only where the two lie level: nothing hangs over a drop)
		if absf(Elev.surface(map, p + d) - here) > 0.1:
			continue
		if c in [MapGen.PATH, MapGen.PLAZA]:
			paved = d
		elif c in [MapGen.TREE, MapGen.ROCK, MapGen.BUSH]:
			solid = d
	match t:
		MapGen.PATH:
			return ["path", Vector2i.ZERO]
		MapGen.PLAZA:
			return ["paving", Vector2i.ZERO]
		MapGen.SAND:
			if wet != Vector2i.ZERO or _near_water(map, p):
				return ["shore", Vector2i.ZERO]
			if solid != Vector2i.ZERO:
				return ["foot", solid]
			if paved != Vector2i.ZERO:
				return ["verge", paved]
			return ["sand", Vector2i.ZERO]
	if wet != Vector2i.ZERO:
		return ["bank", wet]
	if solid != Vector2i.ZERO:
		return ["foot", solid]
	if paved != Vector2i.ZERO:
		return ["verge", paved]
	return ["lawn", Vector2i.ZERO]


## Water two tiles off: a beach is wider than one row.
static func _near_water(map: Dictionary, p: Vector2i) -> bool:
	for d: Vector2i in [Vector2i(0, 2), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, -2), Vector2i(1, 1), Vector2i(-1, 1)]:
		if MapGen.get_t(map, p.x + d.x, p.y + d.y) in [MapGen.WATER, MapGen.SHALLOWS]:
			return true
	return false


## Tiles to leave bare: where something is found, stands, fishes or is puzzled over.
static func _taken(map: Dictionary) -> Dictionary:
	var out := {}
	for list in [map.get("items", []), map.get("npcs", [])]:
		for e in list:
			if e is Dictionary and e.has("pos"):
				out[Vector2i(e["pos"])] = true
	for key in ["signs", "fish_spots", "over_water", "cliff_openings", "rope_bridge_tiles"]:
		var found = map.get(key, {})
		if found is Dictionary:
			for p in found:
				out[p] = true
	for o: Dictionary in map.get("weapon_obstacles", []):
		for p in o.get("blocks", []):
			out[p] = true
	var puzzle: Rect2i = map.get("puzzle_area", Rect2i())
	for y in range(puzzle.position.y, puzzle.end.y):
		for x in range(puzzle.position.x, puzzle.end.x):
			out[Vector2i(x, y)] = true
	return out


# ================================================================ the clusters

static func cluster(kind: String, variant: int) -> ArrayMesh:
	var key := "%s/%d" % [kind, variant]
	if _meshes.has(key):
		return _meshes[key]
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 1.0
		_material.metallic_specular = 0.2
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var parts := kind.split(":")
	var col := Color(parts[1]) if parts.size() > 1 else Color.WHITE
	var rng := RandomNumberGenerator.new()
	rng.seed = key.hash()
	var b := LP.new()
	match parts[0]:
		"pebbles": _pebbles(b, rng, col)
		"shell": _shells(b, rng, col)
		"starfish": _starfish(b, rng, col)
		"driftwood": _driftwood(b, rng)
		"clover": _clover(b, rng)
		"daisy": _flowers(b, rng, Color("#fbf8ee"), 8, Color("#f5c332"))
		"bloom": _flowers(b, rng, col, 5, Color("#f8e070"))
		"mushroom": _mushrooms(b, rng, col)
		"leaves": _litter(b, rng, col, 9, 0.065)
		"petals": _litter(b, rng, col, 16, 0.032)
		"twigs": _twigs(b, rng)
		"fern": _fern(b, rng, col)
		"frond": _frond(b, rng, col)
		"kelp": _kelp(b, rng, col)
		"moss": _moss(b, rng, col)
		"bones": _bones(b, rng)
		"shards": _shards(b, rng, col)
		"tumbleweed": _tumbleweed(b, rng)
		"cracks": _cracks(b, rng, col)
		"ripples": _ripples(b, rng, col)
		"coral": _coral(b, rng, col)
		"reeds": _reeds(b, rng, col)
		"rubble": _rubble(b, rng, col)
		"overhang": _overhang(b, rng, col)
	var mesh: ArrayMesh = b.mesh(_material)
	_meshes[key] = mesh
	return mesh


static func _shade(rng: RandomNumberGenerator, col: Color, by := 0.1) -> Color:
	var k := rng.randf_range(-by, by)
	return col.lightened(k) if k > 0.0 else col.darkened(-k)


static func _spot(rng: RandomNumberGenerator, reach: float) -> Vector3:
	var a := rng.randf() * TAU
	var d := sqrt(rng.randf()) * reach
	return Vector3(cos(a) * d, 0.0, sin(a) * d)


static func _dir(a: float) -> Vector3:
	return Vector3(cos(a), 0.0, sin(a))


## A flat many-sided disc (or a star, where `inner` pulls in every other point).
static func _disc(b, c: Vector3, r: float, col: Color, sides := 6, inner := 1.0, turn := 0.0) -> void:
	for i in sides:
		var r0 := r if i % 2 == 0 else r * inner
		var r1 := r if (i + 1) % 2 == 0 else r * inner
		b.tri("color", c, c + _dir(turn + TAU * i / sides) * r0, c + _dir(turn + TAU * (i + 1) / sides) * r1, [Vector3.UP], col, Vector3.UP)


static func _flat(b, a: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var n := (c - a).cross(d - a).normalized()
	if n.y < 0.0:
		n = -n
	b.tri("color", a, c, d, [n], col, n)


## Fallen stone along a wall: a few boulders and the chips off them, strung out along x.
static func _rubble(b, rng: RandomNumberGenerator, col: Color) -> void:
	for i in rng.randi_range(2, 3):
		var r := rng.randf_range(0.07, 0.11) * (1.35 if i == 0 else 0.85)
		var at := Vector3(rng.randf_range(-0.3, 0.3), r * 0.3, rng.randf_range(-0.07, 0.04))
		b.ellipsoid(at, Vector3(r, r * rng.randf_range(0.6, 0.85), r * rng.randf_range(0.7, 1.0)), _shade(rng, col, 0.12), 6, 4)
	for i in 4:
		var r := rng.randf_range(0.022, 0.042)
		var at := Vector3(rng.randf_range(-0.38, 0.38), r * 0.25, rng.randf_range(0.0, 0.13))
		b.ellipsoid(at, Vector3(r, r * 0.55, r * rng.randf_range(0.8, 1.2)), _shade(rng, col, 0.14), 5, 3)


## Grass spilling over a lip: blades along x that rise and droop away toward +z.
static func _overhang(b, rng: RandomNumberGenerator, col: Color) -> void:
	for i in 14:
		var foot := Vector3(-0.42 + 0.064 * i + rng.randf_range(-0.03, 0.03), -0.01, rng.randf_range(-0.06, 0.01))
		var crest := foot + Vector3(rng.randf_range(-0.04, 0.04), rng.randf_range(0.06, 0.13), 0.07)
		var tip := crest + Vector3(rng.randf_range(-0.06, 0.06), -rng.randf_range(0.14, 0.3), rng.randf_range(0.07, 0.14))
		var tone := _shade(rng, col.lightened(0.12), 0.16)
		b.tube(foot, crest, 0.026, 0.016, tone, 3, 0.75, false, false)
		b.cone(crest, tip, 0.022, tone.lightened(0.14), 3)


static func _pebbles(b, rng: RandomNumberGenerator, col: Color) -> void:
	for i in rng.randi_range(4, 7):
		var r := rng.randf_range(0.03, 0.065) * (1.6 if i == 0 else 1.0)
		var at := _spot(rng, 0.24)
		b.ellipsoid(at + Vector3(0, r * 0.22, 0), Vector3(r, r * rng.randf_range(0.45, 0.62), r * rng.randf_range(0.7, 1.2)), _shade(rng, col, 0.14), 6, 4)


static func _shells(b, rng: RandomNumberGenerator, col: Color) -> void:
	for i in rng.randi_range(2, 3):
		var at := _spot(rng, 0.22) + Vector3(0, 0.008, 0)
		var r := rng.randf_range(0.055, 0.095)
		var turn := rng.randf() * TAU
		var tone := _shade(rng, col, 0.08)
		var hinge := at - _dir(turn) * r * 0.55
		var prev := Vector3.ZERO
		for k in 8:
			var a := turn - 1.25 + 2.5 * k / 7.0
			var rim := hinge + _dir(a) * r * 1.4 + Vector3(0, 0.022 if k % 2 == 0 else 0.008, 0)
			if k > 0:
				_flat(b, hinge + Vector3(0, 0.03, 0), prev, rim, tone if k % 2 == 0 else tone.darkened(0.14))
			prev = rim


static func _starfish(b, rng: RandomNumberGenerator, col: Color) -> void:
	var at := _spot(rng, 0.12)
	var r := rng.randf_range(0.11, 0.16)
	var turn := rng.randf() * TAU
	var mid := at + Vector3(0, 0.045, 0)
	for k in 5:
		var a := turn + TAU * k / 5.0
		var tip := at + _dir(a + rng.randf_range(-0.12, 0.12)) * r + Vector3(0, 0.01, 0)
		for side in [-1.0, 1.0]:
			var foot: Vector3 = at + _dir(a + side * TAU / 10.0) * r * 0.36 + Vector3(0, 0.008, 0)
			_flat(b, mid, foot, tip, col if side < 0.0 else col.darkened(0.13))
		_disc(b, mid.lerp(tip, 0.45) + Vector3(0, 0.006, 0), 0.012, col.lightened(0.35), 5)


static func _driftwood(b, rng: RandomNumberGenerator) -> void:
	var col := _shade(rng, Color("#b8a58c"), 0.1)
	var a := Vector3(-0.3, 0.03, rng.randf_range(-0.08, 0.08))
	var m := Vector3(0.0, 0.045, rng.randf_range(-0.06, 0.06))
	var c := Vector3(0.28, 0.03, rng.randf_range(-0.1, 0.1))
	b.tube(a, m, 0.042, 0.038, col, 6, 0.9)
	b.tube(m, c, 0.038, 0.034, col, 6, 0.6)
	b.tube(m, m + Vector3(0.12, 0.05, -0.13), 0.022, 0.022, col.darkened(0.1), 5, 0.45)
	b.ellipsoid(a, Vector3(0.05, 0.045, 0.05), col.darkened(0.12), 6, 4)


static func _clover(b, rng: RandomNumberGenerator) -> void:
	for i in rng.randi_range(9, 14):
		var at := _spot(rng, 0.27) + Vector3(0, rng.randf_range(0.02, 0.07), 0)
		var col := _shade(rng, Color("#4f9e3e"), 0.18)
		var turn := rng.randf() * TAU
		var r := rng.randf_range(0.022, 0.034)
		for k in 3:
			_disc(b, at + _dir(turn + TAU * k / 3.0) * r * 0.9, r, col, 6)
		_disc(b, at + Vector3(0, 0.003, 0), r * 0.35, col.lightened(0.25), 5)


static func _flowers(b, rng: RandomNumberGenerator, col: Color, petals: int, heart: Color) -> void:
	for i in rng.randi_range(4, 7):
		var foot := _spot(rng, 0.26)
		var at := foot + Vector3(rng.randf_range(-0.02, 0.02), rng.randf_range(0.07, 0.14), rng.randf_range(-0.02, 0.02))
		b.tube(foot, at, 0.006, 0.006, Color("#4a8a34"), 3, 1.0, false, false)
		var r := rng.randf_range(0.032, 0.048)
		_disc(b, at, r, _shade(rng, col, 0.07), petals * 2, 0.5, rng.randf() * TAU)
		_disc(b, at + Vector3(0, 0.008, 0), r * 0.33, heart, 6)
		# a leaf at its foot
		var a := rng.randf() * TAU
		_flat(b, foot + Vector3(0, 0.01, 0), foot + _dir(a - 0.4) * 0.05 + Vector3(0, 0.03, 0), foot + _dir(a + 0.4) * 0.05 + Vector3(0, 0.03, 0), Color("#57983a"))


static func _mushrooms(b, rng: RandomNumberGenerator, col: Color) -> void:
	var at := _spot(rng, 0.12)
	for i in rng.randi_range(2, 4):
		var foot := at + _spot(rng, 0.13)
		var tall := rng.randf_range(0.07, 0.13) * (1.3 if i == 0 else 0.85)
		var head := foot + Vector3(rng.randf_range(-0.02, 0.02), tall, rng.randf_range(-0.02, 0.02))
		b.tube(foot, head, 0.02, 0.02, Color("#f0e6d2"), 6, 0.75)
		var r := tall * rng.randf_range(0.5, 0.65)
		var cap := _shade(rng, col, 0.08)
		b.ellipsoid(head, Vector3(r, r * 0.7, r), cap, 8, 6, func(mid: Vector3, _n: Vector3) -> bool: return mid.y >= head.y - 0.002)
		_disc(b, head + Vector3(0, -0.001, 0), r * 0.96, Color("#e8d8b8"), 8)
		if col.r > 0.7 and col.g < 0.4:
			for k in 4:
				var a := TAU * k / 4.0 + rng.randf()
				_disc(b, head + _dir(a) * r * 0.55 + Vector3(0, r * 0.62, 0), r * 0.14, Color("#fbf2e4"), 5)
		_disc(b, head + Vector3(0, r * 0.71, 0), r * 0.16, cap.lightened(0.2), 5)


## Fallen leaves or petals lying every which way.
static func _litter(b, rng: RandomNumberGenerator, col: Color, count: int, size: float) -> void:
	for i in count:
		var at := _spot(rng, 0.34) + Vector3(0, rng.randf_range(0.008, 0.022), 0)
		var a := rng.randf() * TAU
		var long := size * rng.randf_range(0.7, 1.25)
		var side := _dir(a + PI / 2.0) * long * 0.45 + Vector3(0, rng.randf_range(-0.006, 0.014), 0)
		var tip := _dir(a) * long
		var tone := _shade(rng, col, 0.16)
		_flat(b, at - tip, at + side, at + tip, tone)
		_flat(b, at - tip, at + tip, at - side, tone.darkened(0.1))


static func _twigs(b, rng: RandomNumberGenerator) -> void:
	for i in rng.randi_range(2, 4):
		var at := _spot(rng, 0.2) + Vector3(0, 0.014, 0)
		var a := rng.randf() * TAU
		var col := _shade(rng, Color("#8a6a48"), 0.15)
		var to := at + _dir(a) * rng.randf_range(0.14, 0.28) + Vector3(0, rng.randf_range(0.0, 0.03), 0)
		b.tube(at, to, 0.012, 0.012, col, 4, 0.55)
		var fork := at.lerp(to, rng.randf_range(0.35, 0.7))
		b.tube(fork, fork + _dir(a + rng.randf_range(0.5, 1.0)) * 0.09 + Vector3(0, 0.02, 0), 0.008, 0.008, col, 4, 0.4)


static func _fern(b, rng: RandomNumberGenerator, col: Color) -> void:
	var at := _spot(rng, 0.1)
	var fronds := rng.randi_range(6, 8)
	for i in fronds:
		var a := TAU * i / fronds + rng.randf_range(-0.3, 0.3)
		var long := rng.randf_range(0.2, 0.34)
		var rise := rng.randf_range(0.1, 0.2)
		var tone := _shade(rng, col, 0.14)
		var out := _dir(a)
		var side := _dir(a + PI / 2.0)
		var prev := at
		for k in range(1, 6):
			var f := k / 5.0
			var here := at + out * long * f + Vector3(0, rise * sin(f * PI * 0.8), 0)
			_flat(b, prev - side * 0.006, here, prev + side * 0.006, tone.darkened(0.2))
			var leaf := 0.075 * (1.0 - f * 0.75)
			for s in [-1.0, 1.0]:
				_flat(b, prev, here, prev.lerp(here, 0.5) + side * s * leaf + out * 0.03, tone)
			prev = here


static func _frond(b, rng: RandomNumberGenerator, col: Color) -> void:
	var bend := rng.randf_range(-0.16, 0.16)
	var tone := _shade(rng, col, 0.1)
	var prev := Vector3(-0.36, 0.02, 0)
	for k in range(1, 8):
		var f := k / 7.0
		var here := Vector3(-0.36 + 0.72 * f, 0.02 + 0.03 * sin(f * PI), bend * sin(f * PI))
		b.tube(prev, here, 0.009, 0.009, tone.darkened(0.3), 4, 0.9, false, false)
		var leaf := 0.17 * sin((f * 0.8 + 0.1) * PI)
		for s in [-1.0, 1.0]:
			var tip: Vector3 = here + Vector3(0.09, -0.012, s * leaf)
			_flat(b, prev, here, tip, tone if s < 0.0 else tone.darkened(0.12))
		prev = here


static func _kelp(b, rng: RandomNumberGenerator, col: Color) -> void:
	for i in rng.randi_range(2, 3):
		var at := _spot(rng, 0.18) + Vector3(0, 0.012 + i * 0.006, 0)
		var a := rng.randf() * TAU
		var tone := _shade(rng, col, 0.14)
		var out := _dir(a)
		var side := _dir(a + PI / 2.0)
		var phase := rng.randf() * TAU
		var prev := [at, at]
		for k in range(1, 9):
			var f := k / 8.0
			var mid := at + out * 0.45 * f + side * sin(f * 7.0 + phase) * 0.05
			var wide := 0.032 * sin(f * PI) + 0.006
			var lift := Vector3(0, absf(sin(f * 11.0 + phase)) * 0.018, 0)
			var here := [mid - side * wide + lift, mid + side * wide]
			_flat(b, prev[0], here[0], here[1], tone)
			_flat(b, prev[0], here[1], prev[1], tone.darkened(0.12))
			prev = here


static func _moss(b, rng: RandomNumberGenerator, col: Color) -> void:
	for i in rng.randi_range(2, 3):
		var at := _spot(rng, 0.16) + Vector3(0, 0.006 + i * 0.003, 0)
		var r := rng.randf_range(0.09, 0.17)
		_disc(b, at, r, _shade(rng, col, 0.1), 11, rng.randf_range(0.6, 0.8), rng.randf() * TAU)
		for k in rng.randi_range(3, 6):
			var s := rng.randf_range(0.022, 0.042)
			b.ellipsoid(at + _spot(rng, r * 0.6), Vector3(s, s * 0.55, s), _shade(rng, col.lightened(0.1), 0.14), 6, 4)


static func _bones(b, rng: RandomNumberGenerator) -> void:
	var col := _shade(rng, Color("#efe4cc"), 0.07)
	for i in rng.randi_range(1, 2):
		var at := _spot(rng, 0.18) + Vector3(0, 0.022, 0)
		var half := _dir(rng.randf() * TAU) * rng.randf_range(0.08, 0.14)
		b.tube(at - half, at + half, 0.016, 0.016, col, 5)
		for end: Vector3 in [at - half, at + half]:
			var across := Vector3(-half.z, 0, half.x).normalized() * 0.018
			b.ellipsoid(end + across, Vector3.ONE * 0.022, col, 6, 4)
			b.ellipsoid(end - across, Vector3.ONE * 0.022, col, 6, 4)
	# a few ribs standing out of the sand
	var rib := _spot(rng, 0.2)
	var turn := rng.randf() * TAU
	for i in 3:
		var base := rib + _dir(turn) * (i * 0.07)
		var up := base + _dir(turn + PI / 2.0) * 0.04 + Vector3(0, 0.11 - i * 0.02, 0)
		b.tube(base, up, 0.012, 0.012, col.darkened(0.06), 4, 0.8)
		b.tube(up, up + _dir(turn + PI / 2.0) * 0.07 + Vector3(0, -0.03, 0), 0.01, 0.01, col.darkened(0.06), 4, 0.4)


static func _shards(b, rng: RandomNumberGenerator, col: Color) -> void:
	for i in rng.randi_range(3, 6):
		var at := _spot(rng, 0.24) + Vector3(0, 0.012, 0)
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.04, 0.085)
		var tone := _shade(rng, col, 0.12)
		var p0 := at + _dir(a) * r
		var p1 := at + _dir(a + rng.randf_range(1.8, 2.4)) * r * 0.8 + Vector3(0, rng.randf_range(0.0, 0.035), 0)
		var p2 := at + _dir(a - rng.randf_range(1.8, 2.4)) * r * 0.9 + Vector3(0, rng.randf_range(0.0, 0.02), 0)
		var belly := at + Vector3(0, r * 0.35, 0)
		_flat(b, belly, p0, p1, tone)
		_flat(b, belly, p1, p2, tone.darkened(0.18))
		_flat(b, belly, p2, p0, tone.lightened(0.1))


static func _tumbleweed(b, rng: RandomNumberGenerator) -> void:
	var r := rng.randf_range(0.12, 0.17)
	var mid := Vector3(0, r * 0.85, 0)
	var col := _shade(rng, Color("#a8844e"), 0.1)
	var point := func() -> Vector3:
		return mid + Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized() * r * rng.randf_range(0.7, 1.05)
	for i in 30:
		var from: Vector3 = point.call()
		var to: Vector3 = point.call()
		var over := (from + to) * 0.5
		over = mid + (over - mid).normalized() * r * 0.85
		var tone := _shade(rng, col, 0.2)
		b.tube(from, over, 0.0055, 0.0055, tone, 3, 1.0, false, false)
		b.tube(over, to, 0.0055, 0.0055, tone, 3, 1.0, false, false)


static func _cracks(b, rng: RandomNumberGenerator, col: Color) -> void:
	var start := _spot(rng, 0.06) + Vector3(0, 0.007, 0)
	var arms := rng.randi_range(3, 4)
	var turn := rng.randf() * TAU
	for i in arms:
		var a := turn + TAU * i / arms + rng.randf_range(-0.4, 0.4)
		var prev := start
		var wide := 0.014
		for k in rng.randi_range(2, 4):
			a += rng.randf_range(-0.7, 0.7)
			var here := prev + _dir(a) * rng.randf_range(0.07, 0.13)
			var side := _dir(a + PI / 2.0) * wide
			_flat(b, prev - side, here, prev + side, col)
			if k == 1:
				var branch := here + _dir(a + 1.2) * 0.09
				_flat(b, here - side * 0.5, branch, here + side * 0.5, col)
			prev = here
			wide *= 0.68


## Wind ripples: low crests in the sand, a lit side and a shaded one.
static func _ripples(b, rng: RandomNumberGenerator, col: Color) -> void:
	var phase := rng.randf() * TAU
	for i in rng.randi_range(3, 4):
		var z := -0.27 + i * 0.17 + rng.randf_range(-0.03, 0.03)
		var half := rng.randf_range(0.22, 0.42)
		var shift := rng.randf_range(-0.12, 0.12)
		var prev := []
		for k in 9:
			var f := k / 8.0
			var x := shift - half + half * 2.0 * f
			var bow := sin(x * 6.0 + phase) * 0.04
			var wide := sin(f * PI) * 0.045
			var crest := Vector3(x, sin(f * PI) * 0.02 + 0.003, z + bow)
			var here := [crest + Vector3(0, -crest.y + 0.002, -wide), crest, crest + Vector3(0, -crest.y + 0.002, wide)]
			if not prev.is_empty():
				for s in 2:
					var tone := col.lightened(0.1) if s == 0 else col.darkened(0.1)
					_flat(b, prev[s], here[s], here[s + 1], tone)
					_flat(b, prev[s], here[s + 1], prev[s + 1], tone)
			prev = here


static func _coral(b, rng: RandomNumberGenerator, col: Color) -> void:
	var at := _spot(rng, 0.14)
	for i in rng.randi_range(4, 6):
		var foot := at + _spot(rng, 0.07)
		var tip := foot + _spot(rng, 0.09) + Vector3(0, rng.randf_range(0.08, 0.18), 0)
		var tone := _shade(rng, col, 0.12)
		b.tube(foot, tip, 0.022, 0.022, tone, 5, 0.65)
		b.ellipsoid(tip, Vector3.ONE * 0.02, tone.lightened(0.2), 6, 4)
		var fork := foot.lerp(tip, 0.55)
		var end := fork + _spot(rng, 0.07) + Vector3(0, 0.05, 0)
		b.tube(fork, end, 0.013, 0.013, tone, 4, 0.7)
		b.ellipsoid(end, Vector3.ONE * 0.013, tone.lightened(0.2), 5, 3)


static func _reeds(b, rng: RandomNumberGenerator, col: Color) -> void:
	for i in rng.randi_range(11, 16):
		var foot := _spot(rng, 0.2)
		var tall := rng.randf_range(0.2, 0.46)
		var lean := _spot(rng, 0.1)
		var tone := _shade(rng, col, 0.16)
		var bend := foot + lean * 0.35 + Vector3(0, tall * 0.65, 0)
		var tip := foot + lean + Vector3(0, tall, 0)
		b.tube(foot, bend, 0.012, 0.007, tone, 3, 0.7, false, false)
		b.cone(bend, tip, 0.0085, tone.lightened(0.15), 3)
		if i % 5 == 0:
			var head := foot + lean * 0.5 + Vector3(0, tall * 0.95, 0)
			b.tube(bend, head, 0.005, 0.005, tone, 3, 1.0, false, false)
			b.ellipsoid(head, Vector3(0.018, 0.045, 0.018), Color("#7a5230"), 6, 4)
