extends RefCounted
## Kelpwick's Sky Tower studies: the village's supplied tribal hut raised three times as tall, its thatched roof
## replaced by a fully flat plank deck with a Hoobertus on top. Three ways to raise it, all built from the same hut
## walls, timber and paint:
##   stacked  - three bare hut drums stacked flush, windows only above the ground floor, and a bracketed spiral stair
##   lantern  - one tall hut drum braced with timber, its eaves flaring under the flat top, a ship's ladder up the front
##   terraced - three hut drums stepping in (the arena's terraces in hut timber), a switchback stair up the east side
## The node's local origin is the centre of the footprint at ground level; the front (door) faces +Z, like every
## building in the game. `Bird` is the Hoobertus waiting on the roof (voxel_buildings.gd's Sky Tower keeps the name).

const VB = preload("res://scripts/gfx/voxel_buildings.gd")
const VT = preload("res://scripts/gfx/voxel_textures.gd")
const VA = preload("res://scripts/gfx/voxel_assets.gd")
const HM = preload("res://scripts/gfx/house_models.gd")
const VP = preload("res://scripts/gfx/voxel_props.gd")
const BeastModel = preload("res://scripts/gfx/beast_model.gd")
const BeastRig = preload("res://scripts/gfx/beast_rig.gd")
const RaceDB = preload("res://scripts/data/race_db.gd")
const DOOR_MAT = preload("res://scripts/gfx/house_models.gd")

## A Kelpwick hut stands 3.70 from its deck to the top of its roof; the tower is three of those, bird and all.
const HUT_HEIGHT := 3.70
const TOWER_HEIGHT := HUT_HEIGHT * 3.0
const VERSIONS := ["stacked", "lantern", "terraced"]
const NAMES := {"stacked": "Stacked Huts", "lantern": "Lantern Lookout", "terraced": "Terraced Aerie"}
## The flat top's height above the tower's foot, for framing a camera on it.
static func deck_height(version: String) -> float:
	match version:
		"lantern":
			return 9.60
		"terraced":
			return 11.52
	return 10.02

## The hut's deck height (island_buildings.gd HUT_LIFT) and the timber of its deck, stairs and posts.
const LIFT := 0.30
const TIMBER := Color("#98683f")
const STONE := Color("#8e887c")
const PAINT := Color("#dfa08e")
## The roof is cut at this height in the source mesh: the wall (to y 48.2) plus enough of the thatch above it for the
## eaves to flare out from under each storey's rim.
const CUT := 150.0
## A top storey keeps only its wall and the eave hanging just over it.
const WALL_CUT := 49.0
## A whole hut, roof and all (the height of a Kelpwick hut).
const HUT_TOP := HUT_HEIGHT
const BIRD_SCALE := 1.62
## The Hoobertus hovers 0.42 above its rig origin at scale 1 (beast_model.gd bounds).
const BIRD_LIFT := 0.42

static var _source: ArrayMesh
static var _rings := {}
static var _timber: StandardMaterial3D
static var _atlas: Texture2D
static var _shader: Shader


## The hut's shared timber finish for decks, stairs and posts (island_buildings.gd timber_material).
static func timber_material() -> StandardMaterial3D:
	if _timber == null:
		_timber = StandardMaterial3D.new()
		_timber.roughness = 0.95
		VT.apply_wood(_timber, "wood_deck", 0.0)
	return _timber


static func build(version := "stacked", paint := PAINT) -> Node3D:
	var node := Node3D.new()
	node.name = "SkyTower_" + String(version)
	var k := VB.Kit.new()
	match version:
		"lantern":
			_lantern(node, k, paint)
		"terraced":
			_terraced(node, k, paint)
		_:
			_stacked(node, k, paint)
	_kit(node, k)
	return node


## Kelpwick's working tower. The same tread centres drive its exterior and the two shots.
const QUAY := 0.18
const ROOF_Y := 8.70
const RUN_RADIUS := 2.08
const TREADS := 50
const FLIGHT_ARC := TAU * 1.75
const SHOT_TREADS := 6
const SEA_GREEN := Color("#3d8280")
const SEA_BLUE := Color("#246064")
const CORAL := Color("#d98970")
const ENTRY_Z := 1.54

const PERCH := Vector3(1, ROOF_Y, -1)
const DECK_RADIUS := 2.64

static func kelpwick() -> Node3D:
	var node := Node3D.new()
	node.name = "KelpwickSkyTower"
	var k := VB.Kit.new()
	var foot := VB._loop(Vector2.ZERO, 1.66, 1.66, 8, PI / 8.0)
	VB._plinth(k, foot, Vector2.ZERO, QUAY, Color("#7c8178"))
	_tower_band(k, 1.67, QUAY, 0.27, Color("#9b9a84"), "stone")
	_tower_band(k, 1.69, QUAY + 0.27, 0.085, Color("#c4b193"), "stone")
	var base := QUAY
	for storey in 3:
		var radius := 1.65 - float(storey) * 0.15
		var top := [2.86, 5.63, ROOF_Y - 0.18][storey] as float
		var wall := VB._loop(Vector2.ZERO, radius, radius, 8, PI / 8.0)
		VB._skirt(k, "adobe", wall, base, top - base, Color("#f1d4ae").lerp(CORAL, float(storey) * 0.23), Vector2.ZERO)
		_tower_band(k, radius + 0.045, top - 0.13, 0.15, SEA_BLUE)
		_tower_band(k, radius + 0.058, top - 0.16, 0.036, Color("#dfad65"))
		_tower_band(k, radius + 0.025, top - 0.37, 0.09, SEA_GREEN)
		for i in 8:
			var p: Vector2 = wall[i]
			VB._column(k, "wood_beam_v", Vector3(p.x, base, p.y), 0.065, top - base - 0.1, 5, TIMBER.darkened(0.11))
		for angle: float in [-PI / 2.0, 0.0, PI / 2.0, PI]:
			var face := radius * cos(PI / 8.0)
			if storey > 0 or not is_zero_approx(angle):
				_tower_window(k, angle, face, base + 1.28, storey == 2)
			if storey == 2:
				_fretwork(k, angle, face, top - 0.75)
		base = top
	_tower_entry(node, k)
	_tower_spiral(k)
	_roof_deck(k)
	k.box("planks", Vector3(0.08, ROOF_Y - 0.07, 2.01), Vector3(1.03, 0.14, 0.88), TIMBER, true)
	VB._column(k, "planks", Vector3(0.58, ROOF_Y, 2.39), 0.052, 0.85, 4, TIMBER)
	VB._beam(k, "color", Vector3(0.58, ROOF_Y + 0.83, 2.39), Vector3(0.57, ROOF_Y + 0.83, 1.73), 0.07, SEA_BLUE)
	_tower_windsock(k)
	_nest(node, k, PERCH, 0.0)
	var nest_centre := Vector2(PERCH.x, PERCH.z)
	VB._band(k, "thatch", VB._loop(nest_centre, 0.5, 0.5, 16), VB._fill(nest_centre, 16), ROOF_Y + 0.07, Color("#ccb47c"))
	_bird(node, PERCH, -PI / 2.0)
	var hoobertus := node.get_node_or_null("Bird") as BeastRig
	if hoobertus != null:
		hoobertus.perch()
		hoobertus.position.y = PERCH.y + 0.09
	_kit(node, k)
	return node

static func _tower_band(k: VB.Kit, radius: float, y: float, height: float, paint: Color, grain := "wood_board") -> void:
	VB._ledge(k, grain, VB._loop(Vector2.ZERO, radius, radius, 8, PI / 8.0),
		VB._loop(Vector2.ZERO, radius - 0.11, radius - 0.11, 8, PI / 8.0), Vector2.ZERO, y, height, paint)

## Taper the deck along the upper stair, leaving air above the last visible treads.
static func _roof_deck(k: VB.Kit) -> void:
	const SIDES := 32
	var rim := []
	for i in SIDES:
		var theta := TAU * float(i) / SIDES
		var a := wrapf(theta, -PI, PI)
		var clear := smoothstep(0.30, 0.78, a) + 1.0 - smoothstep(-2.16, -1.57, a)
		var radius := lerpf(1.70, DECK_RADIUS, clampf(clear, 0.0, 1.0))
		rim.append(Vector2(sin(theta), cos(theta)) * radius)
	VB._ledge(k, "wood_deck", rim, VB._fill(Vector2.ZERO, SIDES), Vector2.ZERO, ROOF_Y - 0.21, 0.21, Color("#b17f55"))
	VB._skirt(k, "wood_beam", rim, ROOF_Y - 0.22, 0.075, SEA_BLUE, Vector2.ZERO)
	var rails := VB._scaled(rim, Vector2.ZERO, 0.92)
	for i in SIDES:
		var a: Vector2 = rails[i]
		var b: Vector2 = rails[(i + 1) % SIDES]
		if absf(atan2(a.x + b.x, a.y + b.y)) < 0.29:
			continue
		var p := Vector3(a.x, ROOF_Y, a.y)
		var q := Vector3(b.x, ROOF_Y, b.y)
		for height: float in [0.43, 0.87]:
			var lift := Vector3.UP * height
			var paint := SEA_BLUE if height > 0.5 else TIMBER
			VB._beam(k, "wood_beam", p + lift, q + lift, 0.075, paint)
		if i % 2 == 0 or i in [1, 3, SIDES - 1]:
			VB._column(k, "wood_beam_v", p, 0.062, 0.94, 4, TIMBER)
			VB._column(k, "wood_beam_v", p + Vector3.UP * 0.85, 0.065, 0.075, 4, SEA_GREEN)
			if a.length() > 1.9:
				VB._beam(k, "wood_beam", p * Vector3(0.48, 1.0, 0.48) - Vector3.UP * 0.99, p - Vector3.UP * 0.18, 0.16, TIMBER)


static func _fretwork(k: VB.Kit, angle: float, face: float, y: float) -> void:
	var normal := Vector3(sin(angle), 0, cos(angle))
	var axis := Vector3(normal.z, 0, -normal.x)
	var mid := normal * (face + 0.029) + Vector3.UP * y
	for i in range(-3, 4):
		var crest := mid + axis * float(i) * 0.11
		var height := Vector3.UP * 0.08
		var width := axis * 0.044
		k.poly("bamboo", [crest + height, crest + width, crest - height, crest - width],
			normal, SEA_GREEN if i % 2 == 0 else Color("#d39b5f"), axis)


static func _tower_windsock(k: VB.Kit) -> void:
	var pole := Vector3(1.70, ROOF_Y, 1.28)
	VB._column(k, "wood_beam_v", pole, 0.055, 2.04, 6, TIMBER)
	var head := pole + Vector3.UP * 1.89
	var tail := Vector3(1.17, -0.18, -0.42)
	var across := tail.cross(Vector3.UP).normalized()
	var corners := 8
	for segment in 4:
		var t := float(segment) / 4.0
		var t_next := float(segment + 1) / 4.0
		var col := Color("#d8754b") if segment % 2 == 0 else Color("#f8dfaf")
		for i in corners:
			var a := TAU * float(i) / corners
			var b := TAU * float(i + 1) / corners
			var u := Vector3.UP * cos(a) + across * sin(a)
			var v := Vector3.UP * cos(b) + across * sin(b)
			var neck := head + tail * t
			var end := head + tail * t_next
			var r := lerpf(0.20, 0.085, t)
			var r_end := lerpf(0.20, 0.085, t_next)
			var points := [neck + u * r, neck + v * r, end + v * r_end, end + u * r_end]
			var direction := (u + v).normalized()
			k.poly("fabric", points, direction, col, tail)
			k.poly("fabric", points, -direction, col.darkened(0.24), tail)


## Salt haze and small wooded cays put a horizon behind the real town and beach.
static func rooftop_sky() -> Sky:
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://scripts/gfx/skytower_sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = shader
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	return sky


static func offshore_cays() -> Node3D:
	var k := VB.Kit.new()
	var palms: Array[Transform3D] = []
	_cay(k, palms, Vector2(6, 63), Vector2(7, 4.4), 3.4, 0.5)
	_cay(k, palms, Vector2(23, 91), Vector2(16, 7.3), 7.4, 1.5)
	_cay(k, palms, Vector2(58, 112), Vector2(11.0, 5.1), 4.0, 3.7)
	var root := Node3D.new()
	root.name = "OffshoreCays"
	var land := MeshInstance3D.new()
	land.mesh = k.mesh()
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(land)
	var palms_mesh := MultiMesh.new()
	palms_mesh.transform_format = MultiMesh.TRANSFORM_3D
	palms_mesh.mesh = VA.mesh("palm_bent")
	palms_mesh.instance_count = palms.size()
	for i in palms.size():
		palms_mesh.set_instance_transform(i, palms[i])
	var trees := MultiMeshInstance3D.new()
	trees.multimesh = palms_mesh
	trees.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(trees)
	return root


static func _cay(k: VB.Kit, palms: Array[Transform3D], centre: Vector2, radii: Vector2, height: float, phase: float) -> void:
	const SIDES := 20
	var shore := []
	var coast := []
	var grove := []
	var rim := []
	for i in SIDES:
		var a := TAU * float(i) / SIDES
		var ripple := 1.0 + sin(a * 3.0 + phase) * 0.15 + cos(a * 5.0) * 0.075
		var point := radii * Vector2(sin(a), cos(a)) * ripple
		shore.append(centre + point)
		coast.append(centre + point * 0.89)
		grove.append(centre + point * 0.69)
		rim.append(centre + point * 0.38 + Vector2(-0.55, -0.7))
	VB._band(k, "color", shore, coast, 0.09, Color("#a0cfc4"))
	VB._band(k, "ground_sand", coast, grove, 0.21, Color("#d7bc89"))
	for i in SIDES:
		var j := (i + 1) % SIDES
		var side: Vector2 = ((grove[i] as Vector2) - centre).normalized()
		var low: Vector2 = grove[i]
		var next: Vector2 = grove[j]
		var high: Vector2 = rim[i]
		var next_high: Vector2 = rim[j]
		var peak := Vector3(high.x, height * (0.76 + 0.18 * sin(float(i) * 0.7 + phase)), high.y)
		var next_peak := Vector3(next_high.x, height * (0.76 + 0.18 * sin(float(j) * 0.7 + phase)), next_high.y)
		var tint := Color("#537d68").lightened(0.12 * (0.5 + side.x * 0.5))
		k.poly("foliage", [Vector3(low.x, 0.2, low.y), Vector3(next.x, 0.2, next.y), next_peak, peak],
			Vector3(side.x, 0.65, side.y).normalized(), tint)
		var summit := Vector3(centre.x, height, centre.y)
		k.poly("foliage", [peak, next_peak, summit], Vector3.UP, tint)
		if i % 2 == 0:
			var at := summit.lerp((peak + next_peak) * 0.5, 0.46 + 0.39 * absf(sin(float(i) * 2.1 + phase)))
			var scale := VA.fit_scale("palm_bent", 1.65 + 0.73 * absf(cos(float(i) * 2.0 + phase)))
			at.y -= VA.aabb("palm_bent").position.y * scale + 0.04
			var basis := Basis(Vector3.UP, float(i) * 2.4 + phase).scaled(Vector3.ONE * scale)
			palms.append(Transform3D(basis, at))


static func _tower_window(k: VB.Kit, angle: float, face: float, y: float, tall: bool) -> void:
	var outward := Vector3(sin(angle), 0, cos(angle))
	var side := Vector3(outward.z, 0, -outward.x)
	var at := outward * (face + 0.017) + Vector3.UP * y
	var half_width := 0.30
	var half_height := 0.48 if tall else 0.37
	var left := at - side * half_width
	var right := at + side * half_width
	var bottom := Vector3.UP * half_height
	k.poly("glass", [left - bottom, right - bottom, right + bottom, left + bottom], outward, Color("#49777f"))
	for edge in [left, right, at]:
		VB._beam(k, "color", edge - bottom, edge + bottom, 0.052, SEA_BLUE)
	VB._beam(k, "color", left + bottom, right + bottom, 0.065, SEA_BLUE)
	VB._beam(k, "planks", left - bottom - side * 0.09, right - bottom + side * 0.09, 0.10, TIMBER)
	for wing in [-1.0, 1.0]:
		var shutter: Vector3 = at + side * (half_width + 0.12) * wing
		VB._beam(k, "wood_board_v", shutter - bottom, shutter + bottom, 0.15, SEA_GREEN)
		for offset in [-0.24, 0.0, 0.24]:
			VB._beam(k, "color", shutter + Vector3.UP * offset - side * 0.075,
				shutter + Vector3.UP * offset + side * 0.075, 0.018, SEA_BLUE)

static func _tower_entry(node: Node3D, k: VB.Kit) -> void:
	# A shallow plaster entrance bay gives the door a flat wall and ties it into the octagonal shell.
	k.box("adobe", Vector3(0, QUAY + 1.16, 0.99), Vector3(2.72, 2.32, 1.06), Color("#f1d4ae"), true)
	k.box("stone", Vector3(0, QUAY + 0.135, 1.49), Vector3(2.74, 0.27, 0.092), Color("#9b9a84"), true)
	k.box("wood_beam", Vector3(0, 2.51, 1.50), Vector3(2.76, 0.10, 0.19), SEA_BLUE, true)
	var leaf := MeshInstance3D.new()
	leaf.name = "SkyTowerDoor"
	var box := BoxMesh.new()
	box.size = Vector3(0.94, 1.86, 0.067)
	leaf.mesh = box
	leaf.material_override = DOOR_MAT.door_material(false)
	leaf.position = Vector3(0, QUAY + 0.93, ENTRY_Z)
	node.add_child(leaf)
	k.box("stone", Vector3(0, QUAY / 2.0, 1.87), Vector3(1.27, QUAY, 0.74), STONE, true)
	k.box("planks", Vector3(0, QUAY + 1.92, ENTRY_Z), Vector3(1.13, 0.12, 0.13), TIMBER)
	for side in [-1.0, 1.0]:
		k.box("planks", Vector3(side * 0.52, QUAY + 0.94, ENTRY_Z), Vector3(0.09, 1.90, 0.13), TIMBER)
	var emblem := MeshInstance3D.new()
	emblem.mesh = VP.icon("skytower")
	emblem.position = Vector3(0, 2.37, ENTRY_Z + 0.07)
	emblem.scale = Vector3.ONE * 0.65
	node.add_child(emblem)
	for sx in [-1.0, 1.0]:
		k.box("color", Vector3(sx * 0.85, 1.65, 1.45), Vector3(0.20, 0.34, 0.23), SEA_BLUE, true)
		k.box("glow", Vector3(sx * 0.85, 1.65, 1.55), Vector3(0.13, 0.20, 0.065), Color("#f5bd68"), true)

static func _tread(i: int, radius := RUN_RADIUS) -> Vector3:
	var t := float(i) / float(TREADS)
	var angle := -FLIGHT_ARC * (1.0 - t)
	return Vector3(sin(angle) * radius, lerpf(QUAY, ROOF_Y, t), cos(angle) * radius)

static func _tower_spiral(k: VB.Kit) -> void:
	# Stone step, then room to line up on the east stair before the first riser.
	k.box("stone", Vector3(RUN_RADIUS, 0.045, 2.38), Vector3(1.01, 0.09, 0.43), STONE, true)
	k.box("planks", Vector3(RUN_RADIUS, QUAY - 0.06, 1.08), Vector3(0.95, 0.12, 2.28), TIMBER, true)
	for i in range(TREADS + 1):
		var at := _tread(i)
		var radial := Vector3(at.x, 0, at.z).normalized()
		var tang := Vector3(radial.z, 0, -radial.x)
		var tread := at - radial * 0.43
		var edge := at + radial * 0.47
		# Wedge-shaped treads share their side edges in plan, including at the outer edge of the turn.
		var corners := PackedVector3Array()
		for ratio in [-0.53, 0.53]:
			var twist: float = FLIGHT_ARC / TREADS * ratio
			corners.append(at.y * Vector3.UP + (tread - at.y * Vector3.UP).rotated(Vector3.UP, twist))
			corners.append(at.y * Vector3.UP + (edge - at.y * Vector3.UP).rotated(Vector3.UP, twist))
		var top := [corners[0], corners[1], corners[3], corners[2]]
		var lower := top.map(func(p: Vector3): return p - Vector3.UP * 0.12)
		k.poly("wood_deck", top, Vector3.UP, TIMBER.lightened(0.14 + 0.05 * sin(float(i) * 2.1)), tang)
		k.poly("planks", lower, Vector3.DOWN, TIMBER, tang)
		for j in 4:
			var next := (j + 1) % 4
			var normal: Vector3 = (top[j] + top[next]) * 0.5 - at
			k.poly("planks", [top[j], lower[j], lower[next], top[next]], normal.normalized(), TIMBER)
		if i > 0:
			for radius in [RUN_RADIUS - 0.41, RUN_RADIUS + 0.43]:
				var under := Vector3.DOWN * 0.15
				VB._beam(k, "planks", _tread(i - 1, radius) + under, _tread(i, radius) + under, 0.13, TIMBER)
			var from := _tread(i - 1, RUN_RADIUS + 0.47)
			for level in [0.43, 0.90]:
				var rail: Vector3 = Vector3.UP * level
				VB._beam(k, "color" if level > 0.5 else "planks", from + rail, edge + rail, 0.059, SEA_BLUE if level > 0.5 else TIMBER)
		if i % 3 == 0 or i == TREADS:
			VB._column(k, "planks", edge, 0.046, 0.93, 4, TIMBER)
		if i > 0 and i % 5 == 0:
			VB._beam(k, "planks", at - radial * 0.17 + Vector3.DOWN * 0.17,
				at - radial * 0.93 + Vector3.DOWN * 0.52, 0.13, TIMBER.darkened(0.14))

## Short clips in local tower coordinates, ordered uphill. The world reverses each for descent.
static func stair_clip(top: bool) -> Array:
	var points := []
	if top:
		for i in range(TREADS - SHOT_TREADS, TREADS + 1):
			points.append(_tread(i))
		points.append(Vector3(0.27, ROOF_Y, 2.10))
		points.append(Vector3(0.30, ROOF_Y, 1.79))
	else:
		points.append(Vector3(RUN_RADIUS, 0.09, 2.38))
		points.append(Vector3(RUN_RADIUS, QUAY, 2.10))
		points.append(Vector3(RUN_RADIUS, QUAY, 0.30))
		for i in range(SHOT_TREADS + 1):
			points.append(_tread(i))
	return points


## A version's finished timber kit, its plank surfaces in the hut's own painted wood.
static func _kit(node: Node3D, k: VB.Kit) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Timber"
	mi.mesh = k.mesh()
	var index := 0
	for kind in k.surf:
		if kind == "planks":
			mi.set_surface_override_material(index, timber_material())
		index += 1
	node.add_child(mi)


# ================================================================ the supplied hut, raised

## One hut drum: the supplied mesh's walls and straw eaves, the thatched roof cut away at `CUT`, stretched to
## `height` above its base and `radius` (the wall's width). Cached by size.
static func ring(body_radius: float, height: float, cut := CUT) -> ArrayMesh:
	var key := Vector3(snappedf(body_radius, 0.001), snappedf(height, 0.001), cut)
	if _rings.has(key):
		return _rings[key]
	var src := _hut_source()
	# clip every triangle to the wall top, keeping the straw fringe hanging underneath the cut
	var surfaces := []
	var verts := []
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		var faces := _clip_surface(arrays, cut)
		surfaces.append(faces)
		for f in faces:
			for v in f:
				verts.append(v[0])
	# the wall's own middle, and its width: the eaves flare past it, as on the hut
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for v in verts:
		lo = lo.min(v)
		hi = hi.max(v)
	var cx := 0.0
	var cz := 0.0
	var wall_radius := 0.0
	var count := 0
	for v in verts:
		if v.y < 40.0:
			cx += v.x
			cz += v.z
			count += 1
	if count > 0:
		cx /= float(count)
		cz /= float(count)
	for v in verts:
		if v.y < 40.0:
			wall_radius = maxf(wall_radius, Vector2(v.x - cx, v.z - cz).length())
	wall_radius = maxf(wall_radius, 0.1)
	var scale_xz := body_radius / wall_radius
	var scale_y := height / maxf(0.001, hi.y - lo.y)
	var mesh := ArrayMesh.new()
	for s in src.get_surface_count():
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		var out_v := PackedVector3Array()
		var out_n := PackedVector3Array()
		var out_uv := PackedVector2Array()
		for f in surfaces[s]:
			for corner in f:
				var p: Vector3 = corner[0]
				var n: Vector3 = corner[1]
				var uv: Vector2 = corner[2]
				out_v.append(Vector3((p.x - cx) * scale_xz, (p.y - lo.y) * scale_y, (p.z - cz) * scale_xz))
				out_n.append(Vector3(n.x / scale_xz, n.y / scale_y, n.z / scale_xz).normalized())
				out_uv.append(uv)
		if out_v.is_empty():
			continue
		out[Mesh.ARRAY_VERTEX] = out_v
		out[Mesh.ARRAY_NORMAL] = out_n
		out[Mesh.ARRAY_TEX_UV] = out_uv
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _hut_material(src.surface_get_material(s)))
		mesh.surface_set_name(mesh.get_surface_count() - 1, src.surface_get_name(s))
	_rings[key] = mesh
	return mesh


static func _hut_source() -> ArrayMesh:
	if _source == null:
		_source = load("res://assets/exteriors/tribal_hut.res")
	return _source


## Every triangle of one source surface below `CUT`, as arrays of [vertex, normal, uv] corners.
static func _clip_surface(arrays: Array, cut := CUT) -> Array:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var count := idx.size() / 3 if not idx.is_empty() else verts.size() / 3
	var out := []
	for t in count:
		var ids := [idx[t * 3], idx[t * 3 + 1], idx[t * 3 + 2]] if not idx.is_empty() else [t * 3, t * 3 + 1, t * 3 + 2]
		var poly := []
		for i in ids:
			poly.append([verts[i], norms[i], uvs[i]])
		var clipped := _clip_poly(poly, cut)
		if clipped.size() < 3:
			continue
		for i in range(1, clipped.size() - 1):
			out.append([clipped[0], clipped[i], clipped[i + 1]])
	return out


## Sutherland-Hodgman against the plane y = CUT (only the part below the roof line is kept).
static func _clip_poly(poly: Array, cut := CUT) -> Array:
	var out := []
	for i in poly.size():
		var a: Array = poly[i]
		var b: Array = poly[(i + 1) % poly.size()]
		var a_in: float = (a[0] as Vector3).y
		var b_in: float = (b[0] as Vector3).y
		if a_in <= cut:
			out.append(a)
		if (a_in <= cut) != (b_in <= cut):
			var t := (cut - a_in) / (b_in - a_in)
			out.append([(a[0] as Vector3).lerp(b[0], t), (a[1] as Vector3).lerp(b[1], t).normalized(), (a[2] as Vector2).lerp(b[2], t)])
	return out


## The hut's plaster finish, its paint colour, and the source's own painted windows and straw left alone.
static func plaster_material(paint: Color) -> ShaderMaterial:
	if _atlas == null:
		var src := _hut_source()
		var std := src.surface_get_material(0) as StandardMaterial3D if src.get_surface_count() > 0 else null
		_atlas = std.albedo_texture if std != null else null
	if _shader == null:
		_shader = load("res://scripts/gfx/hut_plaster.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("atlas", _atlas)
	m.set_shader_parameter("paint", paint)
	return m


static func _hut_material(_source: Material) -> ShaderMaterial:
	return plaster_material(PAINT)


## A whole supplied hut (roof included), for the village beside the tower in the studies.
static func hut(body_radius := 1.88) -> ArrayMesh:
	return ring(body_radius, HUT_TOP, INF)


static func _drum(node: Node3D, c: Vector2, radius: float, height: float, y: float, paint: Color, cut := CUT) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "HutDrum"
	mi.mesh = ring(radius, height, cut)
	mi.position = Vector3(c.x, y, c.y)
	var mat := _hut_material(null)
	mat.set_shader_parameter("paint", paint)
	for s in mi.mesh.get_surface_count():
		mi.set_surface_override_material(s, mat)
	node.add_child(mi)


# ================================================================ the three studies

## A - three bare hut drums stacked flush to three times the hut's height: no roof, no eaves, no balconies, a front
## door on the ground floor only and painted windows above it, under a flat plank deck with a bracketed spiral stair.
static func _stacked(node: Node3D, k: VB.Kit, paint: Color) -> void:
	var c := Vector2.ZERO
	var radii: Array[float] = [1.86, 1.80, 1.72]
	var storey := 3.24
	_plinth(k, c, radii[0] + 0.04)
	_entry(k, node, radii[0])
	var y := LIFT
	for i in 3:
		# only the wall, cut below the source roof: the huts stack bare, storey on storey
		_drum(node, c, radii[i], storey, y, paint, WALL_CUT)
		var top := y + storey
		# a timber hoop and a plank floor at each joint (the next storey's floor, not a balcony)
		VB._ledge(k, "planks", VB._loop(c, radii[i] + 0.06, radii[i] + 0.06, 20),
			VB._loop(c, radii[i] - 0.10, radii[i] - 0.10, 20), c, top - 0.18, 0.18, TIMBER.darkened(0.16))
		if i < 2:
			_deck(k, c, radii[i] - 0.04, top - 0.12)
		y = top
	var deck := y
	# a flat lookout deck, its rim under the arriving stair
	var deck_r := 2.45
	_deck(k, c, deck_r, deck)
	node.set_meta("deck", deck)
	var end_angle := PI * 0.5
	_railing(k, c, deck_r - 0.16, deck + 0.16, 22, end_angle, 0.45)
	_spiral(node, k, c, 1.86, LIFT, deck + 0.16, 32, end_angle)
	_windsock(k, c, deck_r - 0.40, deck + 0.16, -0.8)
	_nest(node, k, Vector3(0, deck + 0.16, 0), 0.0)
	_bird(node, Vector3(0, deck + 0.16, 0), -PI / 2.0)
	_plaque(node, radii[0])


## B - one hut drum stretched to three times its height, bound with timber posts and hoops, a ship's ladder up the
## front, and its eaves spreading under a wide flat deck.
static func _lantern(node: Node3D, k: VB.Kit, paint: Color) -> void:
	var c := Vector2.ZERO
	var r := 1.58
	var body := 9.30
	_plinth(k, c, r + 0.12)
	_entry(k, node, r)
	# the whole hut stretched to a lookout: its wall and its straw eaves, cut flat where the deck goes
	_drum(node, c, r, body, LIFT, paint, CUT)
	# eight timber posts up the wall, and a hoop at every storey
	var ring_pts := VB._loop(c, r + 0.04, r + 0.04, 8, PI / 8.0)
	for p in ring_pts:
		var pt: Vector2 = p
		VB._column(k, "planks", Vector3(pt.x, LIFT, pt.y), 0.075, body - 2.1, 4, TIMBER)
	for h in [1.9, 3.9, 5.9]:
		VB._ledge(k, "planks", VB._loop(c, r + 0.11, r + 0.11, 20), VB._loop(c, r - 0.01, r - 0.01, 20), c, LIFT + h, 0.12, TIMBER)
	var view := LIFT + body
	var deck_r := r * 1.31 + 0.20
	_deck(k, c, deck_r, view)
	node.set_meta("deck", view)
	_railing(k, c, deck_r - 0.15, view + 0.16, 20, 0.30, 0.55)
	_ladder(k, c, r, LIFT, view, 0.55, 30, 1.02)
	_windsock(k, c, deck_r - 0.42, view + 0.16, -0.7)
	_nest(node, k, Vector3(0, view + 0.16, 0), 0.0)
	_bird(node, Vector3(0, view + 0.16, 0), -PI / 2.0)
	_plaque(node, r)


## C - three hut drums stepping in, the arena's terraces in hut timber, with a switchback stair up the east side.
static func _terraced(node: Node3D, k: VB.Kit, paint: Color) -> void:
	var c := Vector2.ZERO
	var radii: Array[float] = [2.20, 1.90, 1.60]
	_plinth(k, c, 2.26)
	_entry(k, node, 2.20)
	var y := LIFT
	var gallery := []
	for i in 3:
		_drum(node, c, radii[i], HUT_HEIGHT, y, paint, CUT)
		y += HUT_HEIGHT
		var deck_r: float = radii[i] * 1.31 + (0.38 if i < 2 else 0.18)
		_deck(k, c, deck_r, y - 0.02)
		_railing(k, c, deck_r - 0.16, y + 0.14, 20, PI * 0.5, 0.55)
		if i < 2:
			y += 0.10
		else:
			node.set_meta("deck", y - 0.02)
		gallery.append([y - 0.02, deck_r])
	# the stair climbs the east side, outside the eaves, landing on each gallery
	var flights := [[LIFT, gallery[0][0]], [gallery[0][0], gallery[1][0]], [gallery[1][0], gallery[2][0]]]
	var x_edge := 3.62
	for f in 3:
		var from: float = flights[f][0]
		var to: float = flights[f][1]
		var z_a := 1.35 if f % 2 == 0 else -1.75
		var z_b := -1.75 if f % 2 == 0 else 1.35
		_flight(k, Vector3(x_edge, from, z_a), Vector3(x_edge, to, z_b), from, to)
		# a landing platform where the next flight turns, and its plank walkway in onto the gallery
		var landing := Vector2(x_edge, z_b)
		VB._ledge(k, "planks", VB._loop(landing, 0.72, 0.72, 8, PI / 8.0), VB._fill(landing, 8), landing, to - 0.02, 0.1, TIMBER)
		k.box("planks", Vector3(2.85, to + 0.04, z_b), Vector3(1.2, 0.10, 1.2), TIMBER, true)
		for corner in [-1.0, 1.0]:
			VB._column(k, "planks", Vector3(x_edge + corner * 0.55, 0, z_b), 0.07, to - LIFT, 4, TIMBER)
	var deck_r: float = gallery[2][1]
	var deck_y: float = gallery[2][0]
	# the top landing's walkway in onto the deck, over the gap the stair stands in
	k.box("planks", Vector3(2.78, deck_y + 0.06, -1.75), Vector3(1.7, 0.12, 1.2), TIMBER, true)
	for side in [-1.0, 1.0]:
		VB._column(k, "planks", Vector3(3.55, deck_y + 0.12, -1.75 + side * 0.55), 0.05, 0.95, 4, TIMBER)
	VB._beam(k, "planks", Vector3(3.55, deck_y + 1.02, -2.3), Vector3(3.55, deck_y + 1.02, -1.2), 0.06, TIMBER)
	_windsock(k, c, deck_r - 0.42, deck_y + 0.16, -0.7)
	_nest(node, k, Vector3(0, deck_y + 0.16, 0), 0.0)
	_bird(node, Vector3(0, deck_y + 0.16, 0), -PI / 2.0)
	_plaque(node, 2.16)


# ================================================================ shared parts

static func _plinth(k: VB.Kit, c: Vector2, r: float) -> void:
	VB._plinth(k, VB._loop(c, r + 0.22, r + 0.22, 24), c, LIFT, STONE.lightened(0.22))
	VB._band(k, "stone", VB._loop(c, r + 0.22, r + 0.22, 24), VB._loop(c, r - 0.02, r - 0.02, 24), LIFT, STONE)


static func _entry(k: VB.Kit, node: Node3D, r: float) -> void:
	var front := r * 0.87
	for step in 2:
		var h := LIFT * float(step + 1) / 2.0
		k.box("planks", Vector3(0, h - 0.04, front + 0.62 - float(step) * 0.22), Vector3(1.3, 0.08, 0.3), TIMBER, true)
	# the hut's solid blue painted leaf, in its frame
	var leaf := MeshInstance3D.new()
	leaf.name = "SkyTowerDoor"
	var box := BoxMesh.new()
	box.size = Vector3(0.92, 1.84, 0.08)
	leaf.mesh = box
	leaf.material_override = DOOR_MAT.door_material(false)
	leaf.position = Vector3(0, LIFT + 0.92, front + 0.02)
	node.add_child(leaf)
	k.box("color", Vector3(0, LIFT + 1.90, front + 0.02), Vector3(1.1, 0.12, 0.10), TIMBER)
	for sx in [-1.0, 1.0]:
		k.box("color", Vector3(sx * 0.51, LIFT + 0.96, front + 0.02), Vector3(0.09, 1.96, 0.10), TIMBER)


static func _deck(k: VB.Kit, c: Vector2, r: float, y: float) -> void:
	VB._ledge(k, "planks", VB._loop(c, r, r, 20), VB._fill(c, 20), c, y, 0.16, TIMBER.lightened(0.10))
	# a joist under the deck's lip, so the flat top reads as built
	for i in 20:
		if i % 2 == 0:
			var p: Vector2 = VB._loop(c, r - 0.18, r - 0.18, 20)[i]
			VB._beam(k, "planks", Vector3(p.x, y - 0.02, p.y), Vector3(c.x + (p.x - c.x) * 0.45, y - 0.02, c.y + (p.y - c.y) * 0.45), 0.09, TIMBER)


## Posts and two rails round an outline at y, with a gap of `gap_w` radians centred on `gap_a` for the stair.
static func _railing(k: VB.Kit, c: Vector2, r: float, y: float, n: int, gap_a: float, gap_w: float, h := 0.98) -> void:
	var pts := VB._loop(c, r, r, n, PI / float(n))
	for i in n:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		var mid := (a + b) * 0.5
		var ang := atan2(mid.x - c.x, mid.y - c.y)
		if gap_w > 0.0 and absf(wrapf(ang - gap_a, -PI, PI)) < gap_w * 0.5:
			continue
		for end in [a, b]:
			var p: Vector2 = end
			VB._column(k, "color", Vector3(p.x, y, p.y), 0.045, h, 4, TIMBER.darkened(0.12))
		for level in [0.48, h]:
			VB._beam(k, "color", Vector3(a.x, y + level, a.y), Vector3(b.x, y + level, b.y), 0.07, TIMBER)


## A timber spiral stair hung on the drum from `from_y`, one turn to `to_y`, ending over `start` radians: two helical
## stringers under the treads, a bracket back into the wall every few steps, and a handrail on posts.
static func _spiral(node: Node3D, k: VB.Kit, c: Vector2, r: float, from_y: float, to_y: float, steps: int, start: float) -> void:
	var treads := MultiMesh.new()
	treads.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.size = Vector3(0.88, 0.11, 0.46)
	treads.mesh = box
	treads.instance_count = steps
	var outer := []
	var nose := []
	var inner := []
	for i in steps:
		var t := float(i + 1) / float(steps)
		var a := start + TAU * t
		var dir := Vector2(sin(a), cos(a))
		var centre := c + dir * (r + 0.44)
		var basis := Basis(Vector3.UP, a - PI / 2.0)
		var y := lerpf(from_y, to_y, t)
		treads.set_instance_transform(i, Transform3D(basis, Vector3(centre.x, y - 0.055, centre.y)))
		outer.append(Vector3(c.x + dir.x * (r + 0.86), y + 1.02, c.y + dir.y * (r + 0.86)))
		nose.append(Vector3(c.x + dir.x * (r + 0.84), y - 0.15, c.y + dir.y * (r + 0.84)))
		inner.append(Vector3(c.x + dir.x * (r + 0.01), y - 0.13, c.y + dir.y * (r + 0.01)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "SpiralTreads"
	mmi.multimesh = treads
	mmi.material_override = timber_material()
	node.add_child(mmi)
	# stringers under both edges of the treads, so the flight is a stair and not a ring of floating planks
	for i in steps - 1:
		VB._beam(k, "planks", nose[i], nose[i + 1], 0.13, TIMBER.darkened(0.14))
		VB._beam(k, "planks", inner[i], inner[i + 1], 0.10, TIMBER.darkened(0.06))
	# a bracket back into the wall under every fourth tread
	for i in range(0, steps, 4):
		var a := start + TAU * float(i + 1) / float(steps)
		var dir := Vector2(sin(a), cos(a))
		var y := lerpf(from_y, to_y, float(i + 1) / float(steps))
		VB._beam(k, "planks", Vector3(c.x + dir.x * (r - 0.26), y - 0.26, c.y + dir.y * (r - 0.26)),
			Vector3(c.x + dir.x * (r + 0.52), y - 0.22, c.y + dir.y * (r + 0.52)), 0.10, TIMBER.darkened(0.2))
	# posts and the helical handrail
	for i in steps:
		var p: Vector3 = outer[i]
		if (i % 3 == 0 or i == steps - 1) and p.y < to_y + 0.8:
			VB._column(k, "planks", Vector3(p.x, p.y - 1.02, p.z), 0.055, 1.05, 4, TIMBER)
		if i < steps - 1 and outer[i + 1].y < to_y + 0.8:
			VB._beam(k, "planks", p, outer[i + 1], 0.085, TIMBER)
	# the foot: two steps from the ground up to the first tread, on the stair's own start angle
	var a0 := start + TAU / float(steps) * 0.5
	var foot := c + Vector2(sin(a0), cos(a0)) * (r + 0.44)
	for s in 2:
		var h := LIFT * 0.5 + float(s) * LIFT * 0.5
		k.box("planks", Vector3(foot.x, h - 0.05, foot.y), Vector3(0.86, 0.10, 0.44), TIMBER, true)


## Straight flights for the terraced tower: boxes along z between two landings, with stringers and a handrail.
static func _flight(k: VB.Kit, a: Vector3, b: Vector3, from_y: float, to_y: float) -> void:
	var steps := 8
	for i in steps:
		var t := float(i + 0.5) / float(steps)
		var p := a.lerp(b, t)
		var h := lerpf(from_y, to_y, float(i + 1) / float(steps))
		var depth := absf(b.z - a.z) / float(steps) + 0.04
		k.box("planks", Vector3(p.x, h - 0.06, p.z), Vector3(1.12, 0.1, depth), TIMBER, true)
	# a rail outboard of the steps
	var side := 0.58
	for end in [0.0, 1.0]:
		var p := a.lerp(b, end)
		VB._column(k, "planks", Vector3(p.x + side, from_y if end == 0.0 else to_y, p.z), 0.06, 1.0, 4, TIMBER)
	VB._beam(k, "planks", Vector3(a.x + side, a.y + 0.95, a.z), Vector3(b.x + side, b.y + 0.95, b.z), 0.075, TIMBER)
	# a stringer under the steps
	VB._beam(k, "planks", Vector3(a.x - 0.5, a.y - 0.12, a.z), Vector3(b.x - 0.5, b.y - 0.12, b.z), 0.10, TIMBER.darkened(0.1))


## A ship's ladder up the front of the lantern tower: two rails and rungs on brackets.
static func _ladder(k: VB.Kit, c: Vector2, r: float, from_y: float, to_y: float, width: float, rungs: int, offset := 0.0) -> void:
	var z := r * 0.87 + 0.44
	for sx in [-1.0, 1.0]:
		VB._beam(k, "planks", Vector3(c.x + offset + sx * width * 0.5, from_y, z), Vector3(c.x + offset + sx * width * 0.5, to_y, z), 0.085, TIMBER)
	for i in rungs:
		var t := (float(i) + 0.5) / float(rungs)
		var y := lerpf(from_y, to_y, t)
		VB._beam(k, "planks", Vector3(c.x + offset - width * 0.5, y, z), Vector3(c.x + offset + width * 0.5, y, z), 0.065, TIMBER.lightened(0.06))


## The Sky Tower's sign over the door (the game's own icon).
static func _plaque(node: Node3D, r: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "SkyTowerSign"
	mi.mesh = VP.icon("skytower")
	mi.position = Vector3(0, LIFT + 2.55, r * 0.87 + 0.10)
	mi.scale = Vector3.ONE * 0.85
	node.add_child(mi)


## A red and cream windsock on a pole at the deck's rim.
static func _windsock(k: VB.Kit, c: Vector2, r: float, y: float, angle: float) -> void:
	var p := c + Vector2(sin(angle), cos(angle)) * r
	VB._column(k, "color", Vector3(p.x, y, p.y), 0.045, 2.45, 4, TIMBER)
	var dir := Vector2(cos(angle), -sin(angle))
	var a := Vector3(p.x, y + 2.30, p.y)
	var b := Vector3(p.x + dir.x * 1.15, y + 2.20, p.y + dir.y * 1.15)
	VB._beam(k, "color", a, b, 0.26, Color("#e84a3a"))
	VB._beam(k, "color", b, b + Vector3(dir.x * 0.4, -0.02, dir.y * 0.4), 0.20, Color("#f4f0e8"))


## A straw nest ring on the deck, where the Hoobertus waits.
static func _nest(node: Node3D, k: VB.Kit, at: Vector3, yaw: float) -> void:
	var pts := VB._loop(Vector2(at.x, at.z), 0.82, 0.82, 16)
	var inner := VB._loop(Vector2(at.x, at.z), 0.46, 0.46, 16)
	VB._band(k, "color", pts, inner, at.y + 0.16, Color("#c8a860"))
	VB._skirt(k, "color", pts, at.y, 0.16, Color("#b09050"), Vector2(at.x, at.z))
	for i in 16:
		var p: Vector2 = pts[i]
		VB._beam(k, "color", Vector3(p.x, at.y + 0.10, p.y), Vector3(p.x + sin(i * 2.1) * 0.18, at.y + 0.24, p.y + cos(i * 2.1) * 0.18), 0.035, Color("#d8bc78"))


## The Hoobertus (RaceDB's grey owl's last form), standing on the deck at `at`, facing `yaw`.
static func _bird(node: Node3D, at: Vector3, yaw: float) -> void:
	var bird := BeastModel.rig(RaceDB.genes(32), BIRD_SCALE)
	if bird == null:
		return
	bird.name = "Bird"
	bird.position = Vector3(at.x, at.y + 0.18 - BIRD_LIFT * BIRD_SCALE, at.z)
	bird.rotation.y = yaw
	node.add_child(bird)
