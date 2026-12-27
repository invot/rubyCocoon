extends Node3D
signal build_progress(value: float)
const TrainerCell = preload("res://scripts/story/trainer_cell.gd")
## The voxel overworld: block terrain, voxel trees/props from the asset pack, procedural voxel
## buildings, people and beasts. Also renders building interiors (map kind "interior").

const MapGen = preload("res://scripts/world/map_gen.gd")
const MapLoader = preload("res://scripts/world/map_loader.gd")
const DesertCrossing = preload("res://scripts/world/desert_crossing.gd")
const Rubywave = preload("res://scripts/story/rubywave.gd")
const Terrain = preload("res://scripts/world/terrain_mesh.gd")
const RopeBridge = preload("res://scripts/gfx/rope_bridge.gd")
const DesertTerrain = preload("res://scripts/world/terrain_stream.gd")
const ScarabaDesert = preload("res://scripts/world/scaraba_desert.gd")
const Elev = preload("res://scripts/world/elevation.gd")
const HotelSpa = preload("res://scripts/gfx/hotel_spa.gd")
const WalkerStep = preload("res://scripts/world/walker_step.gd")
const OutdoorLight = preload("res://scripts/gfx/outdoor_light.gd")
const WorldDB = preload("res://scripts/data/world_db.gd")
const RaceDB = preload("res://scripts/data/race_db.gd")
const ItemDB = preload("res://scripts/data/item_db.gd")
const MoveDB = preload("res://scripts/data/move_db.gd")
const VA = preload("res://scripts/gfx/voxel_assets.gd")
const VB = preload("res://scripts/gfx/voxel_beast.gd")
const BeastNest = preload("res://scripts/gfx/beast_nest.gd")
const DragonHoard = preload("res://scripts/gfx/dragon_hoard.gd")
const RoundChamber = preload("res://scripts/gfx/round_chamber.gd")
const BeastModel = preload("res://scripts/gfx/beast_model.gd")
const BeastRig = preload("res://scripts/gfx/beast_rig.gd")
const VP = preload("res://scripts/gfx/voxel_props.gd")
const FieldMist = preload("res://scripts/gfx/field_mist.gd")
const RoomFog = preload("res://scripts/gfx/room_fog.gd")
const VPer = preload("res://scripts/gfx/voxel_person.gd")
const Townfolk = preload("res://scripts/gfx/townfolk.gd")
const PLAYER_GRACE_SHADER = preload("res://scripts/gfx/townfolk_grace.gdshader")
const VBld =preload("res://scripts/gfx/voxel_buildings.gd")
const Fishing = preload("res://scripts/world/fishing.gd")
const WeaponObstacles = preload("res://scripts/world/weapon_obstacles.gd")
const Courier = preload("res://scripts/core/sky_courier.gd")
const Phone = preload("res://scripts/world/phone.gd")
const HouseModels = preload("res://scripts/gfx/house_models.gd")
const CoveBuildings = preload("res://scripts/gfx/cove_buildings.gd")
const CoveDetails = preload("res://scripts/gfx/cove_details.gd")
const Creole = preload("res://scripts/gfx/creole_builder.gd")
const Frontier = preload("res://scripts/gfx/frontier_builder.gd")
const AdobeTown = preload("res://scripts/gfx/adobe_town.gd")
## the trees of a desert town's palm groves (map "palm_groves")
const PALMS := [["palm", 3], ["palm_bent", 2]]
const BeastTemple = preload("res://scripts/gfx/beast_temple.gd")
const BarnBuilder = preload("res://scripts/gfx/barn_builder.gd")
const HarborBoats = preload("res://scripts/gfx/harbor_boats.gd")
const RoomBuilder = preload("res://scripts/gfx/room_builder.gd")
const VT = preload("res://scripts/gfx/voxel_textures.gd")
const SurfaceFinish = preload("res://scripts/gfx/surface_finish.gd")
const PixelArt = preload("res://scripts/gfx/pixel_art.gd")
const TempleProps = preload("res://scripts/gfx/temple_props.gd")
const HouseBuilder = preload("res://scripts/gfx/house_builder.gd")
const WaterShader = preload("res://scripts/gfx/water.gdshader")
const TideWater = preload("res://scripts/gfx/tide_water.gd")
## The water mages' fountain.
const Sanctuary = preload("res://scripts/gfx/sanctuary.gd")
const Shoreline = preload("res://scripts/world/shoreline.gd")
const UIKit = preload("res://scripts/ui/ui_kit.gd")
const CompanyBrand = preload("res://scripts/gfx/company_brand.gd")

## The camera sits behind and above the player, looking down at about 32 degrees outdoors and 29 indoors (lower and
## closer than a top-down view, so walls and buildings are seen from the front, as in the PS2 games).
const SkyTower = preload("res://scripts/gfx/skytower_hut.gd")
const CAM_OFFSET := Vector3(0, 7.0, 11.0)
const CAM_OFFSET_ROOM := Vector3(0, 4.6, 8.2)
## the point the camera looks at, above the player's feet
const CAM_LOOK_Y := 1.0
## Rugs are woven kilims from the seamless pattern sheet (tools/build_patterns.py): each room gets the one closest to
## its rug colour.
const RUG_PATTERNS := {"rug_red": "#c8283a", "rug_wine": "#7a2030", "rug_gold": "#d8901a", "rug_tribal": "#a83020",
	"rug_blue": "#2a7ac0", "rug_navy": "#2a2a48", "rug_green": "#4a8a3a", "rug_teal": "#1a8a7a"}
const PROP_CODES := [MapGen.ALTAR, MapGen.BOARD, MapGen.TERMINAL, MapGen.EXHIBIT, MapGen.BOOKSHELF, MapGen.SHELF,
	MapGen.ORGAN, MapGen.CRYSTAL, MapGen.BED, MapGen.FIREPLACE, MapGen.FOUNTAIN, MapGen.PLANT, MapGen.COUNTER, MapGen.TABLE,
	MapGen.HEALER, MapGen.INCUBATOR, MapGen.KENNEL, MapGen.FURN, MapGen.LOCKED]

var map: Dictionary
var map_id := ""
var biome: Dictionary
var demo := false
## A bare set (the character creator's bedroom): the room alone, with no people, story objects (the journal and its
## marker) or pickups in it.
var bare := false
## Furniture kinds a set leaves out of its room (the character creator's own mirror stands in for the bedroom's).
var set_without: Array = []
var interior := false

var player: Node3D
var _player_meshes: Array[Node] = []
var _player_material: ShaderMaterial
var _player_shadow: ContactShadow
var _player_grace_material: ShaderMaterial
var player_pos := Vector2i.ZERO
var facing := Vector2i(0, 1)
var moving := false
## Test fixtures may pin the core; ordinary worlds follow the live preference.
var _diagonal_override := 1 if "--diagonal_core=1" in OS.get_cmdline_user_args() else -1
var diagonal_movement: bool:
	get:
		return Prefs.diagonal_movement if _diagonal_override < 0 else _diagonal_override == 1
	set(value):
		_diagonal_override = 1 if value else 0
var move_from := Vector3.ZERO
var move_to := Vector3.ZERO
var move_t := 0.0
var move_speed := 4.5
var anim_t := 0.0
## 0..1: how far into the walk cycle the limbs are swinging (eases in instead of snapping)
var _stride := 0.0
var cam: Camera3D
var cam_target := Vector3.ZERO
var busy := false
var frozen := false
var courier_bird: Node3D
var courier_employee: Node3D

var npcs := {}
## Additional occupied tiles share one actor and one interaction; visual placement can sit between tiles.
var npc_footprints := {}
## the tiles a temple guardian's nest and hoard stand on (beast_nest.gd, dragon_hoard.gd): never walked on, the
## guardian there or not
var nest_tiles := {}
var _door_speakers := {}
var items := {}
## Chests whose item has been taken: they stay where they are, lid open, and stand in the way like any prop.
var opened_chests := {}
var shards := {}
## the ducks floating by the banks (tile -> duck.gd); A beside one makes it quack
var ducks := {}
var doors := {}
var obstacle_nodes := {}
var weapon_obstacles: Node3D
## push-puzzle blocks: tile -> {"kind": "boulder" / "ice", "node"}
var pushables := {}
var rock_tops := {}
## Tiles a house from the PSX pack leans over (trees and hedges beside or behind its plot): nothing grows there.
var house_cover := {}
## Test harness: the camera is placed by hand (main.gd --overview) and stops following the player.
var cam_free := false
## The menu shot (menu_shot_begin): while you talk with someone (_talk) or use a phone (Phone.call_home), a menu that
## opens swings the camera round to a close shot of them, over your shoulder, on the left of the screen with the menu
## on the right. A phone call holds its shot until hangup. shot_subject is who (or what) it's on; shot_phone: a phone,
## seen from further off, more of you in it.
var shot_subject: Node3D = null
var shot_phone := false
var phone_call_active := false
var phone_receiver: Node3D = null
var _phone_base: Node3D = null
## 0..1: how far the camera has swung into the shot; whether a menu holds it now, and how long until it lets go
var _shot_w := 0.0
var _shot_on := false
var _shot_release := 0.0
## where the follow camera would be (kept apart from cam.position while the shot moves the camera)
var _cam_follow := Vector3.ZERO
## what the shot is on (kept while it eases out, after the talk's over)
var _shot_node: Node3D = null
var _shot_is_phone := false
## the shot changed the lens (put back once it's over)
var _shot_lens := false
## seconds to swing into the shot (slow, so the zoom reads as a gentle move) and back out of it
const SHOT_IN := 1.2
const SHOT_OUT := 0.6
const SHOT_HOLD := 0.2
const SHOT_FOV := 32.0
const SHOT_FOV_PHONE := 44.0
var building_fades: Array = []
var water_mats: Array = []
var spinners: Array = []
## the rippling fishing spots: [ring nodes, phase] (see _build_ripples)
var ripples: Array = []
## the line out while you fish (see fishing_line), or null
var fishing: Node3D = null
## the people fishing (npc "rod"), each with their "Line"
var rod_lines: Array = []
var bobbers: Array = []
## The boats moored in the water (see _build_boats), for a scene that has to lift one with a rising lake
## (Story._lake_fill_scene).
var boat_nodes: Array = []
## Beast Center relics: "healer" / "incubator" -> {"node", "glass", "slots", "light", "ring", "egg"}
var machines := {}
## the healing chamber's glow
const HEAL_GLOW := Color("#7affd0")
var _time := 0.0
var _demo_t := 0.0
var _hole_position := Vector3.INF
## Construction can yield during a transition; ordinary play must never process a half-built map.
var _cooperative_build := false
var _build_slice := 0
## How long to work between frames while building a map behind the black screen. There's nothing on view to keep smooth,
## and every frame given up is time spent staring at black. (On the web, music is mixed on this thread: stay under a frame.)
var _build_slice_us := 12000 if OS.has_feature("web") else 50000
## Every building is built behind the arrival fade (prepare_arrival_view) and kept, hidden while its base is off-screen,
## so walking up to one never builds it in the middle of play (a building takes 10-150 ms). The bound only matters for a
## map with more buildings than any town has.
const HIDDEN_BUILDING_CACHE := 64
## (off only for measuring: --scene=field-perf --prebuild=0)
static var prebuild := true
var _building_tick := 0
var _building_camera := Transform3D()
var _building_view_size := Vector2.ZERO
## Keep the last outdoor set when entering a room. Actors, items, puzzles and their
## world references are rebuilt; only the expensive, unchanged scenery is retained.
const SCENERY_CACHE_LIMIT := 1
const SCENERY_FIELDS := ["map", "ground_h", "_lifts", "house_cover", "water_mats", "terrain_mats", "building_fades", "spinners", "bobbers"]
static var _scenery_cache := {}
var _scenery_root: Node3D
var _scenery_key := ""
var _scenery_state := {}
var _roof_ground := {}
var _roof_bird: Node3D
var _roof_environment: Environment


func build(id: String, cooperative := false) -> void:
	set_process(false)
	_cooperative_build = cooperative
	_build_slice = Time.get_ticks_usec()
	_hole_position = Vector3.INF
	map_id = id
	ground_h = {}
	_lifts = PackedByteArray()
	map = MapLoader.load_map(id, GameState.flags)
	build_progress.emit(0.05)
	biome = map["biome"].duplicate(true)
	if map_id.get_slice("#", 0) in ["kelpwick", "shellhaven"]:
		biome["style"] = "roundwood" if map_id.begins_with("kelpwick") else "resort"
	elif map.has("style"):
		# a town of its own look among its biome's (Dustwell's western main street: frontier_builder.gd)
		biome["style"] = map["style"]
	interior = map["kind"] == "interior"
	_add_map_people()
	if interior:
		if map.has("spiral_building"):
			await _build_spiral_roof()
		else:
			await _build_room()
			refresh_kennel()
	else:
		await _build_outdoor_scenery()
		if map.has("streamed_desert"):
			Rubywave.build(self)
			_build_edge_veil()
		_build_obstacles()
		weapon_obstacles = WeaponObstacles.new()
		add_child(weapon_obstacles)
		weapon_obstacles.build(self)
		_build_pushables()
		_build_ripples()
		_build_boats()
		if map_id == "shellhaven":
			load("res://scripts/gfx/island_buildings.gd").beach(self)
	await _build_npcs()
	build_progress.emit(0.9)
	_build_items()
	_build_player()
	if room_walls != null and map.get("room", {}).get("mirror_wall", false):
		room_walls.add_mirror_actor(player)
		for resident in npcs.values():
			room_walls.add_mirror_actor(resident["node"])
	_build_camera()
	build_progress.emit(1.0)
	if map.get("sandstorm", false):
		_build_sandstorm()
	elif map.get("haze", false):
		# Valkoog's approach: the pyramid's storm-haze, thinner than the Dune Road's (it lifts with the air guardian)
		_build_sandstorm(true)
	if not cooperative:
		_spawn_wilds.call_deferred()
		set_process(true)


func _add_map_people() -> void:
	if bare:
		map["npcs"] = []
		map["items"] = []
	if not set_without.is_empty():
		var furniture: Dictionary = map.get("furniture", {})
		for t in furniture.keys():
			if furniture[t] in set_without:
				furniture.erase(t)
				MapGen.set_t(map, t.x, t.y, MapGen.IFLOOR)
	else:
		for n in Story.extra_npcs(map):
			map["npcs"].append(n)
	if map_id.get_slice("#", 0) == "kelpwick":
		for n in map["npcs"]:
			if n.has("look"):
				n["look"] = n["look"].duplicate()
				n["look"]["islander"] = true
				n["look"]["glasses"] = false
				n["look"].erase("hat")


func _build_outdoor_scenery() -> void:
	# Fingerprint the fresh story-adjusted layout and door paint. Unrelated
	# inventory/phone flags must not throw away an otherwise unchanged town.
	for b in map["buildings"]:
		b["locked"] = Places.door_locked(b)
	_scenery_key = map_id + ":" + str(hash(map))
	if map.has("streamed_desert") or not _restore_scenery():
		_build_environment()
		await _build_terrain()
		build_progress.emit(0.3)
		await _build_checkpoint()
		await _plan_round_huts()
		await _plan_houses()
		build_progress.emit(0.45)
		await _build_checkpoint()
		await _build_scatter()
		build_progress.emit(0.6)
		await _build_checkpoint()
		await _build_backdrop()
		build_progress.emit(0.7)
		await _build_checkpoint()
		_build_buildings()
		if map["kind"] == "town":
			await _build_street_props()
		await _build_checkpoint()
		_build_statue()
		_build_payphone()
		_capture_scenery()


## Use the actual outdoor map for the roof view and return its scenery to the street cache.
func _build_spiral_roof() -> void:
	var roof := map
	var roof_id := map_id
	map_id = roof["parent"]
	map = MapLoader.load_map(map_id, GameState.flags)
	interior = false
	_add_map_people()
	await _build_outdoor_scenery()
	var street_origin := _spiral_origin()
	for f in building_fades:
		_load_building(f)
		_set_building_opacity(f, 1.0)
		var node: Node3D = f["node"]
		node.show()
		node.process_mode = Node.PROCESS_MODE_INHERIT
		f["opacity"] = 1.0
		if f["b"].get("exterior_spiral", false):
			_roof_bird = node.get_node_or_null("Bird")
			if _roof_bird != null:
				_roof_bird.hide()
		await _build_checkpoint()
	_roof_ground = {"ground_h": ground_h, "_lifts": _lifts}
	map = roof
	map_id = roof_id
	interior = true
	doors.clear()
	ground_h = {}
	_lifts = PackedByteArray()
	_scenery_root.position = _spiral_origin() - street_origin
	var outdoor: WorldEnvironment = _scenery_root.get_node("OutdoorEnvironment")
	_roof_environment = outdoor.environment
	var vista := _roof_environment.duplicate() as Environment
	vista.sky = SkyTower.rooftop_sky()
	vista.fog_light_color = Color("#bcdce4")
	outdoor.environment = vista
	var cays := SkyTower.offshore_cays()
	cays.position = Vector3(0, _scenery_root.position.y, 0)
	add_child(cays)


func _capture_scenery() -> void:
	_scenery_root = Node3D.new()
	_scenery_root.name = "Scenery"
	var children := get_children()
	add_child(_scenery_root)
	for child in children:
		child.reparent(_scenery_root)
	if map.has("streamed_desert"):
		return
	# The live map is subsequently mutated by NPCs, pickups and puzzles. Save the
	# static construction result now, without any actor nodes or interaction state.
	_scenery_state["map"] = map.duplicate(true)


func _restore_scenery() -> bool:
	if not _scenery_cache.has(_scenery_key):
		return false
	var state: Dictionary = _scenery_cache[_scenery_key]
	_scenery_cache.erase(_scenery_key)
	_scenery_root = state["root"]
	_scenery_state["map"] = state["map"]
	for field in SCENERY_FIELDS:
		set(field, state[field].duplicate(true) if field == "map" else state[field])
	add_child(_scenery_root)
	_scenery_root.process_mode = Node.PROCESS_MODE_INHERIT
	for f in building_fades:
		f.erase("base_visible")
		if f["b"].get("knockable", false):
			doors[f["b"]["door"]] = f["b"]
	for b in map["buildings"]:
		if b["shop"] != "decor":
			doors[b["door"]] = b
	return true


## Called before this world is freed. Detached sets cannot process or retain an old World.
func retain_scenery() -> void:
	if map.has("streamed_desert") or not is_instance_valid(_scenery_root):
		return
	var state := {"root": _scenery_root}
	for field in SCENERY_FIELDS:
		state[field] = _scenery_state["map"] if field == "map" else get(field)
	if not _roof_ground.is_empty():
		state.merge(_roof_ground, true)
		_scenery_root.position = Vector3.ZERO
		(_scenery_root.get_node("OutdoorEnvironment") as WorldEnvironment).environment = _roof_environment
		if is_instance_valid(_roof_bird):
			_roof_bird.show()
	state["spinners"] = spinners.filter(func(n): return is_instance_valid(n) and _scenery_root.is_ancestor_of(n))
	state["bobbers"] = bobbers.filter(func(b): return is_instance_valid(b[0]) and _scenery_root.is_ancestor_of(b[0]))
	remove_child(_scenery_root)
	_scenery_root.process_mode = Node.PROCESS_MODE_DISABLED
	_scenery_cache[_scenery_key] = state
	_scenery_root = null
	while _scenery_cache.size() > SCENERY_CACHE_LIMIT:
		var oldest: String = _scenery_cache.keys()[0]
		(_scenery_cache[oldest]["root"] as Node3D).free()
		_scenery_cache.erase(oldest)


static func clear_scenery_cache() -> void:
	for state in _scenery_cache.values():
		(state["root"] as Node3D).free()
	_scenery_cache.clear()


## Share the main thread with rendering and UI on single-threaded web exports too.
func _build_checkpoint() -> void:
	if _cooperative_build and Time.get_ticks_usec() - _build_slice >= _build_slice_us:
		await get_tree().process_frame
		_build_slice = Time.get_ticks_usec()


## Before this map goes (VT.keep_shaders). Buildings' see-through copies are on no mesh once they've faded in.
func keep_shaders() -> void:
	var extra := []
	for f in building_fades:
		if f.has("fade_materials"):
			extra.append_array(f["fade_materials"]["copies"].values())
	VT.keep_shaders(self, extra)


## Build the buildings while the screen is still dark: the ones the arrival camera can see first, then all the rest
## (hidden until their base comes into view), so none is built during play.
func prepare_arrival_view() -> void:
	_build_slice = Time.get_ticks_usec()
	for i in building_fades.size():
		_fade_buildings(0.0)
		if visible_buildings_ready():
			break
		await _build_checkpoint()
	for f in building_fades if prebuild else []:
		if is_instance_valid(f["node"]):
			continue
		_load_building(f)
		var node: Node3D = f["node"]
		node.hide()
		node.process_mode = Node.PROCESS_MODE_DISABLED
		await _build_checkpoint()
	_warm_shaders()


## Compatibility (the web) compiles a shader the first time something is drawn with it: a stall of up to a second
## when a building or prop first comes into view. While the screen is still black, every kind of mesh and material on
## the map is drawn once, shrunk to a speck in front of the camera, and taken away again after a few frames.
## Both it and Mobile (phones) also compile a variant for anything first lit by a lamp: each kind of object walking into
## a street lantern's light stalled mid-walk (up to 330-440 ms each, a dozen or more on a first walk round Cocoon Cove,
## 2026-11-21), so a second set of specks stands in a tiny lamp's light. Instanced batches (grass, trees) get specks
## that are batches of one. Forward+ lights through clusters without such variants, and skips this.
const WARM_LIMIT := 400
const WARM_RENDERERS := ["gl_compatibility", "mobile"]
## Opt-in cost experiment; ordinary gameplay keeps the existing warm-up path.
var cost_warmup_shared := false
var cost_warmup_stats := {}
## the lamp-lit specks (off only to measure without them: tools/debug/first_walk.gd --warm_lit=0)
static var cost_warm_lit := true


func _warm_shaders() -> void:
	if not RenderingServer.get_current_rendering_method() in WARM_RENDERERS or cam == null:
		return
	# Compile the isolated fade copies behind the arrival screen as well as the
	# opaque materials. First approaching a house must not compile them mid-step.
	var fade_bindings := {}
	for f in building_fades:
		if not is_instance_valid(f["node"]):
			continue
		_set_building_opacity(f, 0.5)
		_set_building_opacity(f, 1.0)
		for binding in f["fade_materials"]["bindings"]:
			var mesh: MeshInstance3D = binding["mesh"]
			if not fade_bindings.has(mesh):
				fade_bindings[mesh] = []
			fade_bindings[mesh].append(binding)
	var seen := {}
	var mesh_keys := {}
	var candidates := 0
	var warm := Node3D.new()
	warm.name = "ShaderWarmup"
	cam.add_child(warm)
	warm.position = Vector3(0, 0, -2.0)
	var specks := Node3D.new()
	warm.add_child(specks)
	specks.position = Vector3(-0.3, 0, 0)
	specks.scale = Vector3.ONE * 0.0005
	for gi in find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		if gi is MeshInstance3D:
			mesh = gi.mesh
		elif gi is MultiMeshInstance3D and gi.multimesh != null:
			mesh = gi.multimesh.mesh
		if mesh == null or gi.get_parent() == specks:
			continue
		candidates += 1
		var mats := [gi.material_override]
		if gi is MeshInstance3D:
			for i in gi.get_surface_override_material_count():
				mats.append(gi.get_surface_override_material(i))
		var key := [mesh.get_rid(), mats]
		if cost_warmup_shared:
			# Keep exact material identities and geometry formats. Only geometry data is interchangeable;
			# do not use the coarse material-feature inventory as shader equivalence.
			var rid := mesh.get_rid()
			if not mesh_keys.has(rid):
				var surfaces := []
				for surface in mesh.get_surface_count():
					if mesh is ArrayMesh:
						surfaces.append([mesh.surface_get_format(surface), mesh.surface_get_primitive_type(surface),
							mesh.surface_get_material(surface)])
					elif mesh is PrimitiveMesh:
						# Built-in primitives share one vertex layout (plus an optional UV2) and draw triangles.
						surfaces.append([mesh.add_uv2, mesh.surface_get_material(surface)])
					else:
						surfaces.append(rid)  # unknown layout: never shared
				mesh_keys[rid] = [mesh.get_class(), mesh.get_blend_shape_count() if mesh is ArrayMesh else 0, surfaces]
			key = [mesh_keys[rid], mats]
		# (an instanced batch draws with its own shader variant: its speck is a batch of one in the same format)
		var batch: MultiMesh = gi.multimesh if gi is MultiMeshInstance3D else null
		if batch != null:
			key.append([batch.transform_format, batch.use_colors, batch.use_custom_data])
		if seen.has(key):
			continue
		seen[key] = true
		var speck: GeometryInstance3D
		if batch != null:
			var one := MultiMesh.new()
			one.transform_format = batch.transform_format
			one.use_colors = batch.use_colors
			one.use_custom_data = batch.use_custom_data
			one.mesh = mesh
			one.instance_count = 1
			one.set_instance_transform(0, Transform3D.IDENTITY)
			if one.use_colors:
				one.set_instance_color(0, Color.WHITE)
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = one
			speck = mmi
		else:
			speck = MeshInstance3D.new()
			speck.mesh = mesh
		speck.material_override = gi.material_override
		speck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		specks.add_child(speck)
		if gi is MeshInstance3D:
			for i in gi.get_surface_override_material_count():
				(speck as MeshInstance3D).set_surface_override_material(i, gi.get_surface_override_material(i))
		if fade_bindings.has(gi):
			var fading_speck := speck.duplicate() as MeshInstance3D
			fading_speck.material_override = null
			for binding in fade_bindings[gi]:
				fading_speck.set_surface_override_material(binding["surface"], binding["faded"])
			specks.add_child(fading_speck)
		if seen.size() >= WARM_LIMIT:
			break
	if cost_warm_lit:
		# the same specks again, in a lamp's light (no shadow, as the street lanterns have none), out of reach of the first
		var lit := specks.duplicate() as Node3D
		lit.position = Vector3(0.3, 0, 0)
		warm.add_child(lit)
		var lamp := OmniLight3D.new()
		lamp.position = lit.position
		lamp.omni_range = 0.2
		lamp.light_energy = 0.05
		warm.add_child(lamp)
	cost_warmup_stats = {"shared": cost_warmup_shared, "candidates_scanned": candidates,
		"representatives": seen.size(), "hit_limit": seen.size() >= WARM_LIMIT}
	_drop_warmup(warm)


func _drop_warmup(specks: Node3D) -> void:
	for i in 3:
		await get_tree().process_frame
	if is_instance_valid(specks):
		specks.queue_free()


func spawn_at(key, face := Vector2i.ZERO) -> void:
	var p := Vector2i(-1, -1)
	if typeof(key) == TYPE_VECTOR2I:
		p = key
	elif map["spawns"].has(key):
		p = map["spawns"][key]
	# Older saves can land on a cliff or prop after a Mesa Trail or desert layout change.
	if (map_id == "route4" or map.has("streamed_desert")) and Rect2i(0, 0, map["w"], map["h"]).has_point(p) and not _walkable(p):
		p = _free_tile_near(p, false)
	if p.x < 0 or not _walkable(p):
		p = map["spawns"].get("start", map["spawns"].values()[0] if map["spawns"].size() > 0 else Vector2i(map["w"] / 2, map["h"] / 2))
	player_pos = p
	match str(key):
		"north":
			facing = Vector2i(0, 1)
		"south":
			facing = Vector2i(0, -1)
		"west":
			facing = Vector2i(1, 0)
		"east":
			facing = Vector2i(-1, 0)
		"entry":
			facing = Vector2i(0, -1)
		"wake":
			facing = Vector2i(0, 1)
		_:
			facing = GameState.facing if typeof(key) == TYPE_VECTOR2I else Vector2i(0, 1)
	# through a door in a stage room's side wall: facing into the room
	if map.get("spawn_face", {}).has(str(key)):
		facing = map["spawn_face"][str(key)]
	if face != Vector2i.ZERO:
		facing = face
	# (a game saved while walking eight ways may still face a diagonal)
	facing = _four_way(facing)
	player.position = tile_pos(player_pos)
	VPer.face(player, facing)
	cam_target = player.position
	if map.has("streamed_desert"):
		(_ground_mesh as DesertTerrain).stream_at(self, player_pos, true)
	_place_camera(true)
	# Set the arrival pose before the viewport wakes. Main releases the walk with the fade-in.
	if typeof(key) == TYPE_STRING and key == "from_spiral" and map.has("spiral_building"):
		busy = true
		var points := _spiral_points(false)
		player.position = points[0]
		var heading: Vector3 = points[1] - points[0]
		VPer.face_yaw(player, atan2(heading.x, heading.z))
		cam_target = player.position
		_place_camera(true)
	# come in by a door, it swings shut behind you as the room fades in
	if room_walls != null and typeof(key) == TYPE_STRING and (key == "entry" or String(key).begins_with("from_")):
		for d in [-facing, Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]:
			if room_walls.door_leaves.has(p + d) and map["exits"].has(p + d):
				room_walls.shut_door(p + d)
				break
	# come by a house's stairs, you're seen walking the last of them
	# ("from_below": up out of a stairwell in a building whose floors go down, map_loader.gd "descends")
	if typeof(key) == TYPE_STRING and key in ["entry", "from_above", "from_below"]:
		_arrive_by_stairs(key, p)
	# come down the well's entrance ladder: you're seen climbing down it to the cave's floor, not standing at its foot
	if typeof(key) == TYPE_STRING and key in ["entry", "start"]:
		var shaft := _shaft_way(player_pos + Vector2i(0, -1))
		if not shaft.is_empty() and player_pos == shaft["foot"]:
			_climb_shaft(shaft, false, _shaft_landed)


## The middle of tile p, on the ground: its level or ramp (elevation.gd), and a porch's deck on top.
func tile_pos(p: Vector2i) -> Vector3:
	var trail_floor := ScarabaDesert.trail_floor(p) if map.get("desert_trail_open", false) and _ground_mesh != null else 0.0
	return Vector3(p.x + 0.5, _lift(p) + float(ground_h.get(p, 0.0)) + Shoreline.bottom(map, p.x + 0.5, p.y + 0.5) + trail_floor - (SPA_SINK if _in_spa(p) else 0.0), p.y + 0.5)


## The healing spring (a room's "hot_tub" fixtures, hotel_spa.gd): you stand in it this far down, the water round your
## middle, and climb in and out only by its front steps, over its rim (SPA_RIM above the floor).
const SPA_SINK := 0.2
const SPA_RIM := 0.54


func _in_spa(p: Vector2i) -> bool:
	return interior and map.get("furniture", {}).get(p, "") == "hot_tub"


## Into the spring only by its step (hotel_spa.gd _steps): onto its front-right tile from the tile below, walking
## north; out of it only back down that way.
func _spa_way(from: Vector2i, to: Vector2i) -> bool:
	if _in_spa(from) == _in_spa(to):
		return true
	var door := _spa_door()
	return (to == door and from == door + Vector2i.DOWN) or (from == door and to == door + Vector2i.DOWN)


## The spring's front-right tile, the one its step leads into.
func _spa_door() -> Vector2i:
	var best := Vector2i(-1, -1)
	for p: Vector2i in map.get("furniture", {}):
		if map["furniture"][p] == "hot_tub" and (p.y > best.y or (p.y == best.y and p.x > best.x)):
			best = p
	return best


## How high tile p's ground stands (its level, or the middle of its ramp, and the grass pillow on it); off the map,
## the nearest tile's.
func _lift(p: Vector2i) -> float:
	return Elev.surface(map, p) + _grass_lift(p)


## How far tile p's ground stands above its level: Terrain.LIFT on the grass (the turf is a pillow on the ground), 0 on
## paths, sand, paving and ramps. (`_lifts`: per tile, from _build_terrain.)
var _lifts := PackedByteArray()
func _grass_lift(p: Vector2i) -> float:
	if _lifts.is_empty():
		return 0.0
	return Terrain.LIFT if _lifts[clampi(p.x, 0, int(map["w"]) - 1) + clampi(p.y, 0, int(map["h"]) - 1) * int(map["w"])] == 1 else 0.0


## Whether open grass tile (x, y) lies in one of the lawn's lush patches: darker grass with tufts of long grass
## sprouting from it (only to look at: you walk through them as over any grass). Patches a few tiles across, about a
## sixth of the grass, placed by the map's own noise so they're the same on every visit.
func _lush(x: int, y: int) -> bool:
	if MapGen.get_t(map, x, y) != MapGen.GRASS:
		return false
	var s := map_id.hash()
	return _patch_noise(x / 3.4, y / 3.4, s) * 0.7 + _patch_noise(x / 1.3 + 9.0, y / 1.3 + 4.0, s) * 0.3 > 0.64


func _patch_noise(x: float, y: float, s: int) -> float:
	var ix := floori(x)
	var iy := floori(y)
	var fx := x - ix
	var fy := y - iy
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var at := func(a: int, b: int) -> float: return float(((a * 73856093) ^ (b * 19349663) ^ s) & 0xffff) / 65535.0
	return lerpf(lerpf(at.call(ix, iy), at.call(ix + 1, iy), fx), lerpf(at.call(ix, iy + 1), at.call(ix + 1, iy + 1), fx), fy)


## Whether tile (x, y) lies in the shade of a tree or hedge beside it: its grass is the darker kind.
func _shaded(x: int, y: int) -> bool:
	for d in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		if MapGen.get_t(map, x + d.x, y + d.y) in [MapGen.TREE, MapGen.BUSH]:
			return true
	return false


## A bright lawn buffer keeps the dark woodland layer and its blending clear of beach sand.
func _beach_verge(x: int, y: int) -> bool:
	if not map.has("shoreline"):
		return false
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			if MapGen.get_t(map, x + dx, y + dz) in [MapGen.SAND, MapGen.SHALLOWS]:
				return true
	return false


## a Temple of Tides room's water and falls (tide_water.gd), or null
var tide: Node3D = null
## Tiles raised off the ground, by how much: a porch's deck or a stoop (see house_models.gd steps()), stepped up onto.
var ground_h := {}
## the ground's materials (terrain_mesh.gd), told every frame where the see-through patch goes (_update_hole)
var terrain_mats: Array = []
## the built ground (terrain_mesh.gd), kept so scenery can ask its exact height (ground_y)
var _ground_mesh: Terrain = null
## the cliffs' look (WorldDB.CLIFF_LOOKS, as the terrain was built with it), for the rocks at their feet
var cliff_look := {}


# ================================================================ helpers
func _tex_mat(t: Texture2D, world_triplanar := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = t
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 1.0
	if world_triplanar:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
	return m


## Outdoors, batches are split into CHUNK x CHUNK tile squares so the camera (and each shadow pass) only draws the
## squares it can see. One map-wide batch would be drawn in full every frame, however little of it is on screen.
const CHUNK := 8


func _multimesh(mesh: Mesh, xforms: Array, mat: Material = null, shadows := true, cull_margin := 0.0,
		holder: Node3D = null) -> MultiMeshInstance3D:
	if xforms.is_empty():
		return null
	if interior:
		return _multimesh_one(mesh, xforms, mat, shadows, cull_margin, holder)
	var groups := {}
	for xf in xforms:
		var o: Vector3 = (xf as Transform3D).origin
		var key := Vector2i(floori(o.x / CHUNK), floori(o.z / CHUNK))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(xf)
	var first: MultiMeshInstance3D = null
	for key in groups:
		var mi := _multimesh_one(mesh, groups[key], mat, shadows, cull_margin, holder)
		if first == null:
			first = mi
	return first


func _multimesh_one(mesh: Mesh, xforms: Array, mat: Material, shadows: bool, cull_margin: float,
		holder: Node3D) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.extra_cull_margin = cull_margin
	if mat:
		mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(self if holder == null else holder).add_child(mi)
	return mi


## The columns of row y that are built tile by tile: all of them, except on the streamed desert, where only its set
## pieces' "detail_rects" are; the open sand between them is laid section by section (terrain_stream.gd).
func _span_cols(y: int) -> Array:
	if not map.has("detail_rects"):
		return range(map["w"])
	var cols := []
	for r: Rect2i in map["detail_rects"]:
		if y >= r.position.y and y < r.end.y:
			cols.append_array(range(r.position.x, r.end.x))
	return cols


func _xf(pos: Vector3, rot_y := 0.0, s := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rot_y).scaled(Vector3(s, s, s)), pos)


## Something flat lying on tile p (a rope ladder), `lift` above the ground: along a ramp's slope, its length (local z)
## running up it and stretched to cover it.
func _on_slope(p: Vector2i, lift: float) -> Transform3D:
	var d := Elev.ramp_dir(map, p)
	if d == Vector2i.ZERO:
		return _xf(tile_pos(p) + Vector3(0, lift, 0))
	var rise := Elev.edge(map, p, d) - Elev.edge(map, p, -d)
	var tilt := atan(rise)
	# (turned to run east-west first on a ramp that climbs that way)
	var b := Basis(Vector3.RIGHT, tilt * -d.y) if d.y != 0 else Basis(Vector3(0, 0, 1), tilt * d.x) * Basis(Vector3.UP, PI / 2.0)
	b = b * Basis.from_scale(Vector3(1, 1, sqrt(1.0 + rise * rise)))
	return Transform3D(b, tile_pos(p) + b.y.normalized() * lift)


func _voxel_rot(rng: RandomNumberGenerator) -> float:
	return rng.randi_range(0, 3) * PI / 2.0


func _sandy() -> bool:
	return biome["id"] in ["desert", "mesa", "western"]


# ================================================================ environment
func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = OutdoorLight.sky(biome)
	OutdoorLight.ambient(env, biome)
	OutdoorLight.grade(env)
	env.ssao_enabled = RenderingServer.get_current_rendering_method() != "mobile"
	env.ssao_radius = 0.8
	env.ssao_intensity = 1.6
	env.fog_enabled = true
	env.fog_light_color = Color(biome["sky_hz"])
	env.fog_density = float(biome.get("fog", 0.0015))
	env.fog_sky_affect = 0.0
	if map.get("natural_edges", false):
		# (a map that runs on into open country, _build_far_land: past everything the play camera reaches, the land
		# fades into the sky behind it, so the ground and the far mesas meet the horizon without a line; thin enough
		# that the mesas still stand out in it)
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_density = 0.85
		env.fog_aerial_perspective = 0.7
		env.fog_depth_begin = 50.0
		env.fog_depth_end = 260.0
		env.fog_depth_curve = 1.4
		# and the sky over open country its own clear blue, carried well down towards the horizon, rather than the
		# warm grey mixed into it elsewhere (it is in view behind the hero in the Torrent film, story.gd)
		var sm := env.sky.sky_material as ProceduralSkyMaterial
		if sm != null:
			sm.sky_top_color = Color(biome["sky_top"])
			sm.sky_horizon_color = Color(biome["sky_hz"]).lerp(Color("#8cbcdf"), 0.7)
			sm.sky_curve = 0.6
	if map.get("sandstorm", false):
		# the Dune Road's sandstorm (story.gd): thick, sand-coloured air, the road fading out a few tiles off
		env.fog_light_color = STORM_SAND
		env.fog_density = 0.045
		env.fog_sky_affect = 1.0
		env.ambient_light_color = STORM_SAND
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	elif map.get("haze", false):
		# Valkoog's storm-haze: the pyramid dull through the dust, not lost in it
		env.fog_light_color = Color(biome["sky_hz"]).lerp(STORM_SAND, 0.55)
		env.fog_density = 0.02
		env.fog_sky_affect = 0.6
		env.ambient_light_color = Color(biome["sun"]).lerp(STORM_SAND, 0.35)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var we := WorldEnvironment.new()
	we.name = "OutdoorEnvironment"
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(biome["sun"])
	sun.light_energy = OutdoorLight.sun_energy(biome)
	OutdoorLight.aim(sun)
	# two shadow splits over what the camera can actually see (four splits out to 45 drew every tree five times)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 30.0
	if map.get("sandstorm", false):
		# the sun a dull glow through the dust
		sun.light_energy *= 0.45
		sun.light_color = Color(biome["sun"]).lerp(STORM_SAND, 0.5)
	elif map.get("haze", false):
		sun.light_energy *= 0.8
		sun.light_color = Color(biome["sun"]).lerp(STORM_SAND, 0.25)
	add_child(sun)


## The colour of the Dune Road's sandstorm.
const STORM_SAND := Color("#d2a86a")


## The sandstorm's blowing sand, carried along by the camera so it's always round you: fine grit streaming past, and
## big soft puffs of dust rolling through. `light` is Valkoog's storm-haze over its own approach (valkoog_road): fewer
## grains, slower, so the pyramid stays readable through it.


func _build_sandstorm(light := false, parent: Node3D = null) -> void:
	for kind in ["grit", "puff"]:
		var grit: bool = kind == "grit"
		var p := CPUParticles3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.2, 0.035) if grit else Vector2(3.2, 2.2)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.vertex_color_use_as_albedo = true
		# (the fog is the sand's own colour: through it they'd vanish)
		mat.disable_fog = true
		if not grit:
			mat.albedo_texture = _puff_texture()
		qm.material = mat
		p.mesh = qm
		p.amount = (150 if light else 420) if grit else (22 if light else 40)
		p.lifetime = 1.6 if grit else 4.0
		p.preprocess = p.lifetime
		p.local_coords = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		# a slab round the player, seen from the camera (13 units back), reaching off both sides of the screen
		p.emission_box_extents = Vector3(14.0, 5.0, 6.0)
		p.position = Vector3(-6.0, 0.0, -13.0)
		# blowing from the west, a little downwards
		p.direction = Vector3(1.0, -0.15, 0.0)
		p.spread = 6.0 if grit else 12.0
		p.gravity = Vector3.ZERO
		p.initial_velocity_min = (4.0 if light else 11.0) if grit else 4.0
		p.initial_velocity_max = (7.0 if light else 16.0) if grit else 6.0
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.5
		# pale grit, and puffs a shade darker than the air, fading in and out
		var col := STORM_SAND.lightened(0.55) if grit else STORM_SAND.darkened(0.25)
		var a := 0.85 if grit else 0.3
		var ramp := Gradient.new()
		ramp.set_color(0, Color(col, 0.0))
		ramp.set_color(1, Color(col, 0.0))
		ramp.add_point(0.2, Color(col, a))
		ramp.add_point(0.8, Color(col, a))
		p.color_ramp = ramp
		(cam if parent == null else parent).add_child(p)
		p.emitting = parent == null


## A soft round blob for the dust puffs: opaque in the middle, fading to nothing at the edge.
func _puff_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 64
	t.height = 64
	return t


# ================================================================ the desert's rim
## Walking out of the Scaraba Desert's open sand, away from its two gates: the map's rim is blank sand, and as the hero
## nears it a wash of warm yellow and drifting sand texture folds in over the screen, a little at EDGE_VEIL_FAR tiles
## out and all the way at the rim, so the sand's end is never a bare cut. Step through and the map fades out and sets
## them down where they came in (desert_crossing.gd use_exit).
const EDGE_VEIL_FAR := 9.0
## the wash's yellow: the desert's own pale sand, warmer
const EDGE_VEIL_TINT := Color("#e8d28f")
## 0..1: how strongly the veil is drawn now (eased towards the rim's nearness each frame)
var _edge_veil_amount := 0.0
var _edge_veil: CanvasLayer
var _edge_veil_tint: ColorRect
var _edge_veil_sand: TextureRect


## The veil over the desert's rim: a warm yellow wash with the sand's own texture tiled over it, drawn over the ground
## and under every window and control.
func _build_edge_veil() -> void:
	_edge_veil = CanvasLayer.new()
	_edge_veil.name = "EdgeVeil"
	_edge_veil.layer = 1
	add_child(_edge_veil)
	_edge_veil_tint = ColorRect.new()
	_edge_veil_tint.color = Color(EDGE_VEIL_TINT, 0.0)
	_edge_veil_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge_veil_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edge_veil.add_child(_edge_veil_tint)
	_edge_veil_sand = TextureRect.new()
	_edge_veil_sand.texture = VT.terrain("top_sand", String(biome["sand"]))
	_edge_veil_sand.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_edge_veil_sand.stretch_mode = TextureRect.STRETCH_TILE
	_edge_veil_sand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_edge_veil_sand.modulate = Color(1, 1, 1, 0)
	_edge_veil_sand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge_veil_sand.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edge_veil.add_child(_edge_veil_sand)
	_edge_veil.visible = false


## How near the hero is to a way out of the desert's open sand: 0 on the sand, 1 at the rim. The two gates (the Mesa
## Trail's, south, and Scaraba's, north) are the path, so the veil keeps clear of them.
func _desert_edge_nearness() -> float:
	var p := player_pos
	var w: int = map["w"]
	var h: int = map["h"]
	var nearest := INF
	# (nor along Scaraba's wall once it stands there: the town, not open sand)
	var walled: bool = map.has("town_front") and p.x >= ScarabaDesert.TOWN_SPAN.x - 1 and p.x <= ScarabaDesert.TOWN_SPAN.y + 1
	if absi(p.x - ScarabaDesert.NORTH.x) > 3 and not walled:
		nearest = minf(nearest, float(p.y))
	if absi(p.x - ScarabaDesert.SOUTH.x) > 3:
		nearest = minf(nearest, float(h - 1 - p.y))
	nearest = minf(nearest, float(p.x))
	nearest = minf(nearest, float(w - 1 - p.x))
	return clampf(1.0 - nearest / EDGE_VEIL_FAR, 0.0, 1.0)


func _update_edge_veil(delta: float) -> void:
	if _edge_veil == null:
		return
	var want := 0.0
	if not interior and not demo and (GameState.main == null or not GameState.main.in_battle):
		want = _desert_edge_nearness()
	# (folds in as you walk up to the rim, and back out as you turn away)
	_edge_veil_amount = move_toward(_edge_veil_amount, want, delta * 0.9)
	_edge_veil.visible = _edge_veil_amount > 0.002
	if not _edge_veil.visible:
		return
	_edge_veil_tint.color.a = _edge_veil_amount * 0.8
	_edge_veil_sand.modulate.a = _edge_veil_amount * 0.6


# ================================================================ terrain
## The ground is one low-poly height field (terrain_mesh.gd): flat where people walk, sloping down into river beds
## and lava, rising into faceted rock. Town walls and push-puzzle rocks stand on it as stone blocks.
func _build_terrain() -> void:
	var w: int = map["w"]
	var h: int = map["h"]
	var t: Terrain = DesertTerrain.new() if map.has("streamed_desert") else Terrain.new()
	var terrain_map := map
	if map.has("terrain_elevation"):
		terrain_map = map.duplicate()
		terrain_map["elev"] = map["terrain_elevation"]
	t.setup(w, h, map_id.hash(), terrain_map)
	var planks := []
	var walls := []
	var puzzle_rocks := []
	var log_tiles := {}
	for tiles in map.get("log_bridges", []):
		for q in tiles:
			log_tiles[q] = true
	# an ornate stone bridge is built whole (_build_bridges), not of planks
	for r in map.get("ornate_bridges", []):
		for y in range(int(r[1]), int(r[1]) + int(r[3])):
			for x in range(int(r[0]), int(r[0]) + int(r[2])):
				log_tiles[Vector2i(x, y)] = true
	var rng := RandomNumberGenerator.new()
	rng.seed = map_id.hash()
	var lifts := PackedByteArray()
	lifts.resize(w * h)
	if map.has("detail_rects"):
		# the streamed desert: plain sand between its set pieces, laid all at once (terrain_mesh.gd "regions")
		t.layer.fill(maxi(0, VT.GROUND_LAYERS.find("sand")))
	for y in h:
		for x: int in _span_cols(y):
			var c := MapGen.get_t(map, x, y)
			var center := Vector3(x + 0.5, _lift(Vector2i(x, y)), y + 0.5)
			var top := 0.0
			var kind := "grass"
			var liquid := 0
			var craggy := false
			c = _ground_tile(Vector2i(x, y))
			match c:
				MapGen.PATH, MapGen.DOOR:
					# a town of stone (Bellerive) cobbles its streets
					kind = "paving" if biome.get("stone_streets", false) else "path"
					if map.has("streamed_desert") and (y == 0 or y == h - 1):
						kind = "sand"
				MapGen.GATE when map.get("gate", {}).get("crowd", false):
					kind = "paving" if biome.get("stone_streets", false) else "path"
				MapGen.PLAZA, MapGen.STATUE:
					kind = "plaza"
				MapGen.SAND:
					kind = "sand"
				MapGen.SHALLOWS:
					kind = "sand"
					liquid = 1
				MapGen.ICE:
					kind = "ice"
				MapGen.WATER, MapGen.BRIDGE:
					top = -0.42
					kind = "bed"
					liquid = 1
					if c == MapGen.BRIDGE and not log_tiles.has(Vector2i(x, y)):
						planks.append(_xf(center + Vector3(0, 0.03, 0)))
				MapGen.LAVA:
					top = -0.3
					kind = "lava_bed"
					liquid = 2
				MapGen.ROCK:
					# Rock silhouettes come from grounded pack meshes, never single-tile terrain peaks.
					top = 0.0
					kind = "rock"
					if map.has("puzzle_area") and (map["puzzle_area"] as Rect2i).has_point(Vector2i(x, y)):
						# a maze wall: a squared-off stone block on flat ground, so the maze reads clearly
						top = 1.0
						puzzle_rocks.append(center)
					rock_tops[Vector2i(x, y)] = top
				MapGen.WALL:
					# (Scaraba's wall seen from the desert stands on the sand)
					kind = "sand" if map.has("streamed_desert") else "paving"
					walls.append(center)
				MapGen.OBSTACLE:
					var grp: Dictionary = map["obstacles"].get(Vector2i(x, y), {})
					if grp.get("kind", "") == "broken_bridge":
						top = -0.42
						kind = "bed"
						liquid = 1
					elif grp.get("kind", "") == "chasm":
						top = -1.6
						kind = "rock"
						craggy = true
					elif grp.get("kind", "") == "sand":
						kind = "sand"
					elif grp.get("kind", "") == "rope_cliff" or map.get("weapon_obstacles", []).any(func(o): return o.get("effect", "") == "ladder" and Vector2i(x, y) in o.get("blocks", [])):
						kind = "rock"
				MapGen.ROPE:
					# the rope ladder up a cliff: bare rock under it
					kind = "rock"
			# the darker grass: the tall grass, under and round the trees and hedges, and the lawn's lush patches
			if kind == "grass" and (c in [MapGen.TALL, MapGen.TREE, MapGen.BUSH] or _shaded(x, y) or _lush(x, y)):
				kind = "grass_dark"
			if kind == "grass_dark" and _beach_verge(x, y):
				kind = "grass"
			if _sandy() and kind in VT.GRASS_LAYERS:
				kind = "sand"
			# The beach rectangle also spans its rocky headlands. Only low sand and sea receive the wash;
			# treating a raised rock as water makes a spurious waterfall off its top.
			if Shoreline.contains(map, x + 0.5, y + 0.5) and c in [MapGen.SAND, MapGen.SHALLOWS, MapGen.WATER] \
					and is_zero_approx(Elev.surface(map, Vector2i(x, y))):
				kind = "sand"
				if Shoreline.bottom(map, x + 0.5, y + 1.0) < Shoreline.WATER_Y:
					liquid = 1
			var ground_top := 0.0 if c == MapGen.WALL or puzzle_rocks.has(center) else top
			# the grass is a pillow Terrain.LIFT above its level (terrain_mesh.gd), and so is the doorstep of a house
			# standing on it (its door tile, a slab at the house's height); ramps lie on the level itself
			var lift := (kind in VT.GRASS_LAYERS or (c == MapGen.DOOR and kind == "path" and not _sandy())) \
				and Elev.ramp_dir(map, Vector2i(x, y)) == Vector2i.ZERO and Elev.diagonal(map, Vector2i(x, y)) == 0
			lifts[x + y * w] = 1 if lift else 0
			# (a building's ground rises with its lawn, but holds a firm plinth edge against lower ground, not turf)
			t.set_tile(x, y, kind, ground_top, craggy and ground_top > 0.0 or c == MapGen.OBSTACLE and kind == "rock", liquid, lift,
				MapGen.get_t(map, x, y) == MapGen.BUILDING)
	_lifts = lifts
	# the crags take on a little of the local soil: grey on the coast, ochre in the desert, near black by the volcano
	var rock_hex := Color("#8a8478").lerp(Color(biome["side"]).lightened(0.15), 0.55).to_html(false) if biome["id"] != "volcano" else "#4a3e3a"
	if map.has("streamed_desert"):
		rock_hex = "#ad764f"
	var tints := []
	for layer in VT.GROUND_LAYERS:
		tints.append(Color({"grass": biome["ground"], "path": biome["path"], "plaza": biome["plaza"], "sand": biome["sand"],
			"rock": rock_hex, "bed": Color(biome["sand"]).darkened(0.35).to_html(false), "lava_bed": "#3a2a28",
			"paving": biome.get("paving", "#9a948a"), "ice": "#cfeaf6",
			"grass_dark": Color(biome["ground"]).darkened(0.3).lerp(Color("#1e5a3a"), 0.2).to_html(false)}[layer]))
	# cliff faces: the biome's look; a town's stone retaining walls in the crags' rock, a little warmer, more of the
	# local soil in it
	var stone_walls: bool = map.get("cliffs", "") == "walls"
	var look: Dictionary = WorldDB.CLIFF_LOOKS.get(biome["id"], WorldDB.CLIFF_LOOKS["coast"]).duplicate()
	# the soil under the turf's edges: the biome's own, in shadow
	look["soil"] = Color(biome["side"]).darkened(0.3).to_html(false)
	# (a map may make its cliffs more or less weathered and uneven than its land's: terrain_mesh.gd _rugged)
	if map.has("rugged_cliffs"):
		look["rugged"] = float(map["rugged_cliffs"])
	if stone_walls:
		look["tint"] = Color(rock_hex).lerp(Color(biome["side"]), 0.3).to_html(false)
	await t.build(self, tints, Color(biome["water"]), look, stone_walls, _build_slice_us if _cooperative_build else 0)
	terrain_mats = t.materials
	_ground_mesh = t
	cliff_look = look
	# (Bellerive's quay climbs by stone stairs; Cocoon Cove's shelves by gentle earth slopes, the ramps' own ground)
	if biome["id"] == "quarter":
		var flights := {}
		for y in h:
			for x in w:
				var p := Vector2i(x, y)
				if Elev.ramp_dir(map, p) != Vector2i.UP:
					continue
				var left := Elev.ramp_dir(map, p + Vector2i.LEFT) != Vector2i.UP
				var right := Elev.ramp_dir(map, p + Vector2i.RIGHT) != Vector2i.UP
				var drop := Elev.edge(map, p, Vector2i.UP) - Elev.edge(map, p, Vector2i.DOWN)
				var mesh := Creole.quay_stair(drop, left, right)
				if not flights.has(mesh):
					flights[mesh] = []
				flights[mesh].append(_xf(Vector3(x + 0.5, Elev.edge(map, p, Vector2i.DOWN), y + 0.5)))
		for mesh in flights:
			_multimesh(mesh, flights[mesh])
	var wk := VBld.Kit.new()
	wk.box("stone", Vector3(0, 0.8, 0), Vector3(1.0, 1.6, 1.0), Color("#b8b0a0"))
	wk.box("stone", Vector3(0, 1.66, 0), Vector3(1.06, 0.12, 1.06), Color("#cfc7b6"))
	var wx := []
	for c in walls:
		wx.append(_xf(c))
	if map.has("town_wall"):
		# a walled town's wall, built whole along its W tiles (Scaraba's adobe wall and gates: adobe_town.gd)
		var tw := MeshInstance3D.new()
		tw.mesh = AdobeTown.wall(map, _lift)
		add_child(tw)
		wx.clear()
	if map.has("town_front"):
		# the rest of a walled town seen from outside it, past the map's edge (Scaraba from the desert)
		add_child(AdobeTown.town_front(map["town_front"]))
	_multimesh(wk.mesh(), wx)
	var rk := VBld.Kit.new()
	rk.box("ground_rock", Vector3(0, 0.45, 0), Vector3(0.96, 0.9, 0.96), Color(rock_hex))
	rk.box("ground_rock", Vector3(0.04, 0.95, -0.03), Vector3(0.8, 0.12, 0.8), Color(rock_hex).lightened(0.08))
	var rx := []
	for c in puzzle_rocks:
		rx.append(_xf(c, _voxel_rot(rng)))
	_multimesh(rk.mesh(), rx)
	var pb := BoxMesh.new()
	pb.size = Vector3(1.0, 0.1, 1.0)
	# docks and plank bridges in the wood family's deck boards, sun-bleached a shade lighter (voxel_textures.gd)
	_multimesh(pb, planks, VT.wood_material("wood_deck", 0.1, VT.WOOD_DRIFT), true)
	if biome.get("style", "") == "pirate_cove":
		add_child(CoveBuildings.docks(map))
	_build_bridges()
	if map.has("rope_bridge"):
		var data: Dictionary = map["rope_bridge"]
		var start: Vector2i = data["start"]
		var bridge := RopeBridge.new(data["span"], RopeBridge.State.MENDED if data["mended"] else RopeBridge.State.SNAPPED)
		bridge.position = Vector3(start.x, data["level"], start.y + 0.5)
		add_child(bridge)


## The map's ornate stone bridges ("ornate_bridges": [x, y, width, depth] each, running east-west), and, on a map with
## "bridge_rails", rails along both sides of each plank bridge (a run of bridge tiles across water).
## A map with "bridge_rise" stands an ornate bridge's deck that far above its ends, clear of the water with open air
## under its arch, and gives it a flight of stone steps up at either end: whoever walks onto them steps up a tile at a
## time (ground_h, tile_pos). A map's "bridge_camber" arches the deck that far at its crown. With neither, the bridge
## lies flat in the ground as it did.
func _build_bridges() -> void:
	# an end flight stands this many tiles out from the deck, with this many shallow treads to a tile
	const BRIDGE_RUN := 1
	const BRIDGE_TREADS := 2
	var ornate := {}
	var rise := float(map.get("bridge_rise", 0.0))
	var camber := float(map.get("bridge_camber", 0.0))
	# pale cut stone, the temple's own, with a little moss on its rails and none climbing from the water
	var stone := VBld.ruin_stone("stone", Color("#f2ead8"), 0.15, 0.0, -10.0)
	for r in map.get("ornate_bridges", []):
		var x0 := int(r[0])
		var y0 := int(r[1])
		var bw := int(r[2])
		var bd := int(r[3])
		for y in range(y0, y0 + bd):
			for x in range(x0, x0 + bw):
				ornate[Vector2i(x, y)] = true
		var ground := _lift(Vector2i(x0, y0))
		var mi := MeshInstance3D.new()
		mi.mesh = TempleProps.ornate_bridge(bw, bd, camber, rise)
		mi.material_override = stone
		mi.position = Vector3(x0 + bw / 2.0, ground + 0.03 + rise, y0 + bd / 2.0)
		add_child(mi)
		if rise <= 0.0:
			continue
		# its deck, walked over its arch
		for y in range(y0, y0 + bd):
			for x in range(x0, x0 + bw):
				ground_h[Vector2i(x, y)] = rise + TempleProps.bridge_deck_height(camber, (x - x0 + 0.5) / bw)
		# its steps, the lowest of each flight furthest from the deck
		for e: int in [-1, 1]:
			var flight := MeshInstance3D.new()
			flight.mesh = TempleProps.ornate_bridge_steps(bd, rise, BRIDGE_RUN, BRIDGE_TREADS)
			flight.material_override = stone
			flight.position = Vector3(x0 if e < 0 else x0 + bw, ground + 0.03, y0 + bd / 2.0)
			flight.rotation.y = PI if e < 0 else 0.0
			add_child(flight)
			for i in BRIDGE_RUN:
				for y in range(y0, y0 + bd):
					ground_h[Vector2i(x0 - 1 - i if e < 0 else x0 + bw + i, y)] = \
						TempleProps.bridge_step_height(rise, BRIDGE_RUN, BRIDGE_TREADS, i)
	if not map.get("bridge_rails", false):
		return
	var seen := {}
	for y in map["h"]:
		for x in map["w"]:
			var p0 := Vector2i(x, y)
			if seen.has(p0) or ornate.has(p0) or MapGen.get_t(map, x, y) != MapGen.BRIDGE:
				continue
			var lo := p0
			var hi := p0
			var q := [p0]
			seen[p0] = true
			while not q.is_empty():
				var c: Vector2i = q.pop_back()
				lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
				hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
				for d in FOUR_WAYS:
					var nb: Vector2i = c + d
					if not seen.has(nb) and not ornate.has(nb) and MapGen.get_t(map, nb.x, nb.y) == MapGen.BRIDGE:
						seen[nb] = true
						q.append(nb)
			# it runs across the water: east-west when the water lies north and south of it
			var along_x := MapGen.get_t(map, lo.x, lo.y - 1) in [MapGen.WATER, MapGen.OBSTACLE]
			var span := hi - lo + Vector2i.ONE
			var mi2 := MeshInstance3D.new()
			mi2.mesh = TempleProps.bridge_rails(span.x if along_x else span.y, span.y if along_x else span.x)
			mi2.position = Vector3(lo.x + span.x / 2.0, _lift(lo) + 0.08, lo.y + span.y / 2.0)
			if not along_x:
				mi2.rotation.y = PI / 2.0
			add_child(mi2)


# ================================================================ backdrop
## What lies past the edge of the map, so no edge or corner of it ever shows: the ground running on (the terrain
## itself carries on Terrain.MARGIN tiles), and a ring of scenery nobody can reach, dressed to suit the edge it borders:
##   land edges: a deep wood of the biome's trees to the north and the sides (lower detail: no shadows past the first
##   row), only shrubs, bushes and rocks to the south, between the camera and the map, so nothing hides the player;
##   beaches: a few palms or rocks; water and lava: nothing (the sea runs on); exits: kept clear, so the road leads on.
## Around towns, a few larger houses of the town's style stand among the trees beyond the edge (house_models.gd).
## Then big hills on the horizon to the north, softened by the fog.
const RING := 15


func _build_backdrop() -> void:
	var w: float = map["w"]
	var h: float = map["h"]
	var rng := RandomNumberGenerator.new()
	rng.seed = map_id.hash() + 99
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(w + 120.0, h + 120.0)
	ground.mesh = plane
	var layer := "top_sand" if _sandy() else "top_grass"
	var gm := _tex_mat(VT.terrain(layer, String(biome["sand"] if _sandy() else biome["ground"])), true)
	ground.material_override = gm
	# Below even the deeper offshore beds; otherwise this grass plane cuts across the transparent shallows.
	# The terrain itself carries on MARGIN tiles past the edge.
	ground.position = Vector3(w / 2.0, -4.0, h / 2.0)
	add_child(ground)
	if map.get("natural_edges", false):
		_build_far_land(gm, rng)
	_build_open_sea(gm if _sandy() else _tex_mat(VT.terrain("top_sand", String(biome.get("sand", biome["ground"]))), true))
	var trees: Array = biome["trees"]
	var shrubs: Array = biome["shrubs"]
	var rocks: Array = biome["rocks"]
	var by_asset := {}
	var taken := {}
	# where the ring's trees stand: none beside another (see _tree_near)
	var stood := {}
	# the open desert's ring: dry grass tufts only (see the sand branch below)
	var ring_dry := [[], []]
	var dry_h := [1.0, 1.0]
	if map.has("streamed_desert"):
		dry_h = [maxf(0.01, VA.dry_grass(0).get_aabb().size.y), maxf(0.01, VA.dry_grass(1).get_aabb().size.y)]
	if map["kind"] == "town":
		await _outskirt_houses(rng, taken)
	var iw := int(w)
	var ih := int(h)
	for tz in range(-RING, ih + RING):
		await _build_checkpoint()
		# (beside the map, only the ring's two ends of the row)
		for tx: int in range(-RING, iw + RING) if tz < 0 or tz >= ih else range(-RING, 0) + range(iw, iw + RING):
			if tx >= 0 and tz >= 0 and tx < iw and tz < ih:
				continue
			if taken.has(Vector2i(tx, tz)):
				continue
			var depth := maxi(maxi(-tx, tx - iw + 1), maxi(-tz, tz - ih + 1))
			var edge := MapGen.get_t(map, clampi(tx, 0, iw - 1), clampi(tz, 0, ih - 1))
			if edge in [MapGen.WATER, MapGen.LAVA, MapGen.BRIDGE]:
				continue
			# an exit: the road leads on, clear
			if MapGen.walkable(edge) and edge != MapGen.SAND:
				continue
			# behind Scaraba's wall seen from the desert: the town (adobe_town.gd town_front), no boulders
			if edge == MapGen.WALL and map.has("town_front"):
				continue
			# just south of a road leading out at the sides, low things only too, so the road stays in plain sight
			# Continue low planted borders as low planting, including beside a road out of town.
			var south := tz >= ih or _side_road_behind(tx, tz) or edge == MapGen.BUSH
			var c := Vector3(tx + 0.5 + rng.randf_range(-0.3, 0.3), _lift(Vector2i(tx, tz)), tz + 0.5 + rng.randf_range(-0.3, 0.3))
			var shadow := depth <= 1
			if map.has("streamed_desert") and edge == MapGen.SAND:
				# the open desert runs on past the map's edge: blank sand, a tuft of dry grass here and there
				if depth <= 12 and rng.randf() < 0.06:
					var tuft := (tx + tz) % 2
					ring_dry[tuft].append(_xf(c, rng.randf() * TAU, rng.randf_range(0.30, 0.56) / float(dry_h[tuft])))
				continue
			if edge == MapGen.SAND and not map.get("natural_edges", false):
				# a beach running on: a palm or a rock here and there
				if rng.randf() < 0.1:
					_ring_rock(by_asset, rocks, c, rng, 0.5, 0.9)
				elif rng.randf() < 0.12 and not south:
					_ring_tree(by_asset, trees, c, rng, 2.4, 3.4, shadow)
				continue
			if biome.has("boulders"):
				# the desert: boulders and the odd cactus, low rocks only to the south
				if map.get("backdrop_boulders", true):
					_ring_desert(by_asset, c, rng, depth, south, shadow)
				continue
			if south:
				# between the camera and the map: low things only
				if depth > 9:
					continue
				var roll := rng.randf()
				if roll < 0.5:
					_ring_shrub(by_asset, shrubs, c, rng, 0.6, 1.1)
				elif roll < 0.62:
					_ring_rock(by_asset, rocks, c, rng, 0.5, 0.8)
				continue
			if trees.is_empty():
				# open country (the desert): rocks and scrub
				if rng.randf() < 0.25:
					_ring_rock(by_asset, rocks, c, rng, 0.7, 1.4)
				elif rng.randf() < 0.2:
					_ring_shrub(by_asset, shrubs, c, rng, 0.5, 0.9)
				continue
			# a wood, never crowded: no tree beside another near the map (a tile apart at least, their crowns clear of
			# one another), a little closer deep in where the fog takes over; bushes grow in the gaps under them
			var mixed := float(biome.get("mixed", 0.0))
			if rng.randf() < (0.8 if depth <= 6 else 0.7) * (1.0 - mixed * 0.7) and not _tree_near(stood, tx, tz, depth <= 5):
				stood[Vector2i(tx, tz)] = true
				_ring_tree(by_asset, trees, c, rng, 2.0 if mixed > 0.0 else 2.4, 4.2, shadow)
			elif rng.randf() < (0.5 + mixed if depth <= 6 else 0.3):
				_ring_shrub(by_asset, shrubs, c, rng, 0.5, 1.2)
	# A trunk can stand beside the road while its canopy reaches across it. Check the
	# transformed mesh bounds, including off-centre palms, rather than just its tile.
	var roads := _backdrop_roads()
	for name in by_asset:
		var bounds := VA.aabb(String(name).trim_suffix(SHADOWLESS))
		var clear := []
		for xf: Transform3D in by_asset[name]:
			var box: AABB = xf * bounds
			var footprint := Rect2(Vector2(box.position.x, box.position.z), Vector2(box.size.x, box.size.z))
			var overlaps := false
			for road: Rect2 in roads:
				if footprint.intersects(road):
					overlaps = true
					break
			if not overlaps:
				clear.append(xf)
		_multimesh(VA.mesh(String(name).trim_suffix(SHADOWLESS)), clear, null, not String(name).ends_with(SHADOWLESS), VA.WIND_CULL_MARGIN)
	for variant in 2:
		if not ring_dry[variant].is_empty():
			_multimesh(VA.dry_grass(variant), ring_dry[variant], null, false, VA.WIND_CULL_MARGIN)
	# hills on the horizon (open country has its far mesas instead: _build_far_land)
	if map.get("natural_edges", false):
		return
	var hills :=["mountain_0", "mountain_2", "mountain_4", "mountain_6", "mountain_8"]
	var hx := -20.0
	while hx < w + 20.0:
		var name: String = hills[rng.randi_range(0, hills.size() - 1)]
		var mi := MeshInstance3D.new()
		mi.mesh = VA.mesh(name)
		if mi.mesh != null:
			var bb2: AABB = mi.mesh.get_aabb()
			var sc2 := rng.randf_range(14.0, 22.0) / maxf(bb2.size.x, 0.01)
			mi.scale = Vector3(sc2, sc2 * rng.randf_range(0.6, 1.0), sc2)
			mi.position = Vector3(hx, -bb2.position.y * mi.scale.y - 0.5, rng.randf_range(-48.0, -36.0))
			mi.rotation.y = rng.randf() * TAU
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
		hx += rng.randf_range(12.0, 18.0)


## How far the open sea runs past the terrain's margin: far enough that its edge sits less than a pixel under the
## horizon (any nearer and a strip of the sky's grass-tinted lower half shows between them), inside the camera's 4000 far.
const OPEN_SEA := 3000.0
## Coastal towns and paths (world_db.gd biomes): the open sea all round, past their woods and cliffs too.
const COASTAL_BIOMES := ["coast", "quarter", "island"]


## The sea running on to the horizon instead of the backdrop's flat ground showing beyond the terrain's margin: on
## every side of a coastal town or path (COASTAL_BIOMES), and past any other edge that is mostly water (Cocoon Cove's
## south, from the elder's dock, is where it showed). The same water over a bed at the margin's
## own depth (Shoreline.DEEP_FLOOR), so the two meet without a step in colour. North and south strips run the full
## width out to OPEN_SEA; east and west strips fill between them.
func _build_open_sea(bed_mat: Material) -> void:
	var w: int = map["w"]
	var h: int = map["h"]
	var sides := {"north": [], "south": [], "west": [], "east": []}
	for x in w:
		sides["north"].append(Vector2i(x, 0))
		sides["south"].append(Vector2i(x, h - 1))
	for z in h:
		sides["west"].append(Vector2i(0, z))
		sides["east"].append(Vector2i(w - 1, z))
	var m := float(Terrain.MARGIN)
	var rects: Array[Rect2] = []
	var coastal := String(biome.get("id", "")) in COASTAL_BIOMES
	for side: String in sides:
		var wet := 0
		for p: Vector2i in sides[side]:
			if MapGen.get_t(map, p.x, p.y) == MapGen.WATER:
				wet += 1
		if not coastal and wet * 2 < sides[side].size():
			continue
		match side:
			"north": rects.append(Rect2(-m - OPEN_SEA, -m - OPEN_SEA, w + 2.0 * (m + OPEN_SEA), OPEN_SEA))
			"south": rects.append(Rect2(-m - OPEN_SEA, h + m, w + 2.0 * (m + OPEN_SEA), OPEN_SEA))
			"west": rects.append(Rect2(-m - OPEN_SEA, -m, OPEN_SEA, h + 2.0 * m))
			"east": rects.append(Rect2(w + m, -m, OPEN_SEA, h + 2.0 * m))
	if rects.is_empty():
		return
	# The sea's level and bed, read from the terrain's own water (terrain_mesh.gd _liquid_mesh, _prepare_water_bed): the
	# commonest water level, over the middle bed of the edge's water at that level (the margin copies the edge tiles,
	# so that is the bed the margin's water shows where it meets this sea).
	var t := _ground_mesh as Terrain
	var levels := {}
	var beds := {}
	for z in h:
		for x in w:
			var i := t._i(x, z)
			if t.liquid[i] != 1:
				continue
			var lv := (t.base_lo[i] + t.base_hi[i]) / 2.0
			levels[lv] = int(levels.get(lv, 0)) + 1
			if x == 0 or z == 0 or x == w - 1 or z == h - 1:
				if not beds.has(lv):
					beds[lv] = []
				beds[lv].append(t._top(i))
	if levels.is_empty():
		return
	var level := 0.0
	var best := -1
	for lv in levels:
		if int(levels[lv]) > best:
			best = levels[lv]
			level = lv
	var surface_y := level + Shoreline.WATER_Y
	var edge_beds: Array = beds.get(level, [Shoreline.DEEP_FLOOR])
	edge_beds.sort()
	var bed_y := level + float(edge_beds[edge_beds.size() / 2])
	var water := PackedVector3Array()
	var bed := PackedVector3Array()
	for r: Rect2 in rects:
		var corners := [Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y), Vector3(r.position.x, 0, r.end.y)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			water.append(corners[k] + Vector3(0, surface_y, 0))
			bed.append(corners[k] + Vector3(0, bed_y, 0))
	for pair in [[water, _open_sea_mat()], [bed, bed_mat]]:
		var verts: PackedVector3Array = pair[0]
		var normals := PackedVector3Array()
		normals.resize(verts.size())
		normals.fill(Vector3.UP)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.name = "OpenSea" if verts == water else "OpenSeaBed"
		mi.mesh = mesh
		mi.material_override = pair[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## A sheet of the map's own water, for a stand-in lake drawn before the map is rebuilt (Story._lake_fill_scene).
func water_sheet_mat() -> ShaderMaterial:
	return _open_sea_mat()


## The map's own sea water (terrain_mesh.gd _liquid), for the open sea past the margin.
func _open_sea_mat() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WaterShader
	mat.set_shader_parameter("frames", VT.frames("water"))
	mat.set_shader_parameter("frame_count", float(VT.WATER_FRAMES))
	mat.set_shader_parameter("fps", 6.0)
	mat.set_shader_parameter("tint", Color(biome["water"]))
	mat.set_shader_parameter("opacity", 0.96)
	mat.set_shader_parameter("glow", 0.0)
	mat.set_shader_parameter("drift", Vector2(0.0, 0.03))
	return mat


## True past the east or west edge within three rows south of a road leading out on that side (the camera looks north,
## so anything tall there would stand in front of it).
func _side_road_behind(tx: int, tz: int) -> bool:
	var iw: int = map["w"]
	if tx >= 0 and tx < iw:
		return false
	var ex := 0 if tx < 0 else iw - 1
	for dz in range(1, 4):
		var e := MapGen.get_t(map, ex, tz - dz)
		if tz - dz >= 0 and MapGen.walkable(e) and e != MapGen.SAND:
			return true
	return false


## Keep the complete visible continuation of each exit clear, with a small shoulder.
func _backdrop_roads() -> Array[Rect2]:
	var roads: Array[Rect2] = []
	var w: int = map["w"]
	var h: int = map["h"]
	for dir in map.get("openings", {}):
		for p: Vector2i in map["openings"][dir]:
			var road := Rect2()
			match String(dir):
				"north": road = Rect2(p.x, -RING, 1, RING)
				"south": road = Rect2(p.x, h, 1, RING)
				"west": road = Rect2(-RING, p.y, RING, 1)
				"east": road = Rect2(w, p.y, RING, 1)
			if road.has_area():
				roads.append(road.grow(0.35))
	return roads


func _ring_tree(by_asset: Dictionary, trees: Array, c: Vector3, rng: RandomNumberGenerator, lo: float, hi: float, shadow: bool) -> void:
	if trees.is_empty():
		return
	# a thin wood (the volcano's) is thin past the edge too
	if biome.has("woods") and rng.randf() >= float(biome["woods"]) * 1.5:
		return
	var name := _pick_weighted(trees, rng)
	var bb := VA.aabb(name)
	# a stump stays stump-sized
	var sc := VA.fit_scale(name, rng.randf_range(lo, hi) if name != "stump" else rng.randf_range(0.45, 0.7))
	_add_plant(by_asset, name if shadow else name + SHADOWLESS, _tree_xf(c - Vector3(0, bb.position.y * sc, 0), rng.randf() * TAU, sc, rng.randf_range(0.86, 1.16)))


## A tree's place: turned any way, `s` tall for its model and `girth` times as wide for that height, so trees of one
## kind still differ in build.
func _tree_xf(pos: Vector3, rot_y: float, s: float, girth: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rot_y).scaled(Vector3(s * girth, s, s * girth)), pos)


## Whether a tree already stands on a tile beside (x, y) in `stood` (tile -> anything): the four beside it, and with
## `corners` the four diagonal ones too. Woods are planted so this is never true: trees keep a tile between them.
func _tree_near(stood: Dictionary, x: int, y: int, corners := true) -> bool:
	for d in [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]:
		if stood.has(Vector2i(x, y) + d):
			return true
	if corners:
		for d in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
			if stood.has(Vector2i(x, y) + d):
				return true
	return false


## A low bush under the trees on wooded tile (x, y), where no tree stands: always along the wood's edge (so it still
## reads as a wall nobody walks through), now and then deeper in. Small, clear of the trunks, casting no shadow.
func _under_bush(by_asset: Dictionary, shrubs: Array, x: int, y: int, center: Vector3, rng: RandomNumberGenerator) -> void:
	if shrubs.is_empty() or (not _open_ground_near(x, y, 1) and rng.randf() >= 0.4):
		return
	var name: String = shrubs[rng.randi_range(0, shrubs.size() - 1)]
	var s := minf(VA.fit_scale(name, rng.randf_range(0.42, 0.78)), VA.fit_scale(name, -1.0, 1.05))
	_add_plant(by_asset, name + SHADOWLESS, _xf(center + Vector3(rng.randf_range(-0.18, 0.18), -VA.aabb(name).position.y * s, rng.randf_range(-0.18, 0.18)), rng.randf() * TAU, s))


func _ring_shrub(by_asset: Dictionary, shrubs: Array, c: Vector3, rng: RandomNumberGenerator, lo: float, hi: float) -> void:
	if shrubs.is_empty():
		return
	var name: String = shrubs[rng.randi_range(0, shrubs.size() - 1)]
	var sc := VA.fit_scale(name, rng.randf_range(lo, hi))
	_add_plant(by_asset, name + SHADOWLESS, _xf(c - Vector3(0, VA.aabb(name).position.y * sc, 0), rng.randf() * TAU, sc))


## The desert's ring: tumbled boulders, bigger further out, a cactus here and there; to the south, low rocks only.
func _ring_desert(by_asset: Dictionary, c: Vector3, rng: RandomNumberGenerator, depth: int, south: bool, shadow: bool) -> void:
	if map.get("natural_edges", false):
		_ring_open_desert(by_asset, c, rng, depth, south, shadow)
		return
	if south:
		if depth <= 6 and rng.randf() < 0.12:
			_low_rock(by_asset, c, rng)
		return
	var roll := rng.randf()
	var rocky := 0.6 if depth <= 4 else 0.4
	if roll < rocky:
		_boulder(by_asset, c, rng, 1.2 + depth * 0.08, 1.6 + depth * 0.15, shadow)
	elif roll < rocky + 0.015:
		_ring_tree(by_asset, biome["trees"], c, rng, 2.0, 3.0, shadow)


## The open desert's ring ("natural_edges"): rocks of every size gathered in loose clumps with bare sand between,
## scrub, cacti and the odd dead tree among them; to the south, between the camera and the map, only low things.
func _ring_open_desert(by_asset: Dictionary, c: Vector3, rng: RandomNumberGenerator, depth: int, south: bool, shadow: bool) -> void:
	var roll := rng.randf()
	if south:
		if depth > 9:
			return
		# (thickest just past the edge, so the map's last row melts into it rather than reading as a line)
		var near := 1.0 if depth <= 3 else 0.6
		if roll < (0.1 + 0.2 * _clump(c)) * near:
			_low_rock(by_asset, c, rng)
		elif roll < 0.42 * near:
			_pebbles(by_asset, c, rng)
		elif roll < 0.54 * near:
			_ring_shrub(by_asset, ["bush_2"], c, rng, 0.4, 0.7)
		elif roll < 0.58 * near and depth >= 3:
			_cactus(by_asset, c, rng, 0.7, 1.2, false)
		return
	_open_desert_thing(by_asset, c, rng, depth, shadow)


## One spot of open desert past a map's edge, at `depth` tiles out: a boulder where the rocks clump, else now and then
## a cactus, a bush, a dead tree, or pebbles; often nothing.
func _open_desert_thing(by_asset: Dictionary, c: Vector3, rng: RandomNumberGenerator, depth: int, shadow: bool) -> void:
	var roll := rng.randf()
	var rocky := (0.03 + 0.3 * _clump(c)) * (1.0 if depth <= 6 else 0.75)
	if roll < rocky:
		_boulder(by_asset, c, rng, 0.7 + minf(depth, 20) * 0.05, 1.4 + minf(depth, 20) * 0.1, shadow)
	elif roll < rocky + 0.06:
		_cactus(by_asset, c, rng, 1.2, 2.6, shadow)
	elif roll < rocky + 0.11:
		_ring_shrub(by_asset, ["bush_2"], c, rng, 0.5, 0.9)
	elif roll < rocky + 0.125:
		_ring_tree(by_asset, [["dead_tree", 1]], c, rng, 1.8, 2.8, shadow)
	elif roll < rocky + 0.2:
		_pebbles(by_asset, c, rng)


## Where open desert's rocks gather (0..1): a slow wobble over the ground, so they lie in clumps and spills with bare
## sand between rather than evenly.
func _clump(c: Vector3) -> float:
	var v := sin(c.x * 0.55 + 1.3) * cos(c.z * 0.47 - 0.4) + 0.6 * sin((c.x + c.z) * 0.31 + 2.0)
	# (squared, so the clumps are tight and the open sand between them wide)
	return pow(clampf(0.5 + v * 0.35, 0.0, 1.0), 2.0)


## A cactus of any of the three kinds, lo..hi tall, standing on the ground at c.
func _cactus(by_asset: Dictionary, c: Vector3, rng: RandomNumberGenerator, lo: float, hi: float, shadow: bool) -> void:
	var name := "cactus_%d" % rng.randi_range(1, 3)
	var s := VA.fit_scale(name, rng.randf_range(lo, hi))
	_add_plant(by_asset, name if shadow else name + SHADOWLESS, _xf(c - Vector3.UP * VA.aabb(name).position.y * s, rng.randf() * TAU, s))


## A dry land's scrub ("dead_groves"): its trees, mostly dead, and its bushes.
const DEAD_GROVE_TREES := [["dead_tree_bare", 5], ["cactus_1", 1]]
const DEAD_GROVE_SCRUB := ["bush_2"]


## How much room a rock tile has for a big rock ("big_rocks"): 0 where walkable ground lies up to three rows north of
## it, not much higher (a rock there would hide it from the camera), 1 where walkable ground lies beside it, 2 else.
func _rock_room(p: Vector2i) -> int:
	var here := Elev.surface(map, p)
	for dy in range(1, 4):
		for dx in range(-1, 2):
			var q := p + Vector2i(dx, -dy)
			if MapGen.walkable(MapGen.get_t(map, q.x, q.y)) and Elev.surface(map, q) < here + 1.5:
				return 0
	return 1 if _open_ground_near(p.x, p.y, 1) else 2


## Two or three small stones lying together on the ground at c.
const PEBBLES := ["stone_1", "stone_2", "stone_3", "stone_4", "field_rock"]


func _pebbles(by_asset: Dictionary, c: Vector3, rng: RandomNumberGenerator) -> void:
	for k in rng.randi_range(2, 3):
		var name: String = PEBBLES[rng.randi_range(0, PEBBLES.size() - 1)]
		var s := minf(VA.fit_scale(name, -1.0, rng.randf_range(0.12, 0.3)), VA.fit_scale(name, 0.14))
		var at := c + Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
		_add_asset(by_asset, name + SHADOWLESS, _xf(at - Vector3(0, VA.aabb(name).position.y * s + 0.02, 0), rng.randf() * TAU, s))


## A rock tile in open country ("natural_edges"): a rock of any size, turned any way and set anywhere in its tile, not
## one block per tile in a row. Inside the map it is always a rock you can see you can't walk through, with pebbles
## spilled round it now and then; along the map's own edge it may be a low clump, scrub or a cactus instead (only low
## things in the last rows, which the camera looks over).
func _natural_rock(by_asset: Dictionary, rocks: Array, p: Vector2i, center: Vector3, rng: RandomNumberGenerator) -> void:
	var w: int = map["w"]
	var h: int = map["h"]
	var edge := p.x == 0 or p.y == 0 or p.x == w - 1 or p.y == h - 1
	var low := p.y >= h - 2
	var off := Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
	if edge:
		off *= 1.9
	var roll := rng.randf() if edge else 0.0
	# (the map's own edge, at the front: some of it only stones on the sand, so its rocks don't stand in a row)
	if edge and p.y == h - 1 and rng.randf() < 0.35:
		_pebbles(by_asset, center + off, rng)
		return
	if roll < 0.55:
		var rn: String = rocks[rng.randi_range(0, rocks.size() - 1)]
		var s := VA.fit_scale(rn, -1.0, rng.randf_range(0.7, 1.25) if not edge else rng.randf_range(0.55, 1.2))
		if low:
			s = minf(s, VA.fit_scale(rn, 0.7))
		_add_asset(by_asset, rn, _xf(center + off - Vector3(0, 0.035 + VA.aabb(rn).position.y * s, 0), rng.randf() * TAU, s))
		if rng.randf() < 0.4:
			_pebbles(by_asset, center - off * 1.6, rng)
	elif roll < 0.78:
		_low_rock(by_asset, center + off, rng)
		_pebbles(by_asset, center - off, rng)
	elif roll < 0.9 or low:
		_ring_shrub(by_asset, ["bush_2"], center + off, rng, 0.45, 0.75)
		if rng.randf() < 0.5:
			_pebbles(by_asset, center - off, rng)
	else:
		_cactus(by_asset, center + off * 0.5, rng, 1.0, 1.9, true)


## A map that runs on into open country ("natural_edges"): past the terrain's margin the land carries on at the
## map's own rim level, rather than dropping to the backdrop's low plain, out to where the fog has taken it. It is
## strewn with rocks, scrub and cacti like the ring nearer in, and ringed by far mesas standing in the haze
## (_build_environment's depth fog fades all of it into the sky behind). A skirt runs down from its inner edge where
## the margin runs out lower (a road or a river's way out).
const FAR_LAND := 420.0


func _build_far_land(ground_mat: Material, rng: RandomNumberGenerator) -> void:
	var w: int = map["w"]
	var h: int = map["h"]
	# the commonest level along the map's own edge
	var counts := {}
	for x in w:
		for p: Vector2i in [Vector2i(x, 0), Vector2i(x, h - 1)]:
			var s := snappedf(Elev.surface(map, p), 0.5)
			counts[s] = int(counts.get(s, 0)) + 1
	for z in h:
		for p: Vector2i in [Vector2i(0, z), Vector2i(w - 1, z)]:
			var s := snappedf(Elev.surface(map, p), 0.5)
			counts[s] = int(counts.get(s, 0)) + 1
	var level := 0.0
	var best := -1
	for s in counts:
		if int(counts[s]) > best:
			best = counts[s]
			level = s
	var m := float(Terrain.MARGIN) - 0.5
	var inner := Rect2(-m, -m, w + 2.0 * m, h + 2.0 * m)
	var outer := inner.grow(FAR_LAND)
	var y := level - 0.03
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	for r: Rect2 in [Rect2(outer.position.x, outer.position.y, outer.size.x, inner.position.y - outer.position.y),
			Rect2(outer.position.x, inner.end.y, outer.size.x, outer.end.y - inner.end.y),
			Rect2(outer.position.x, inner.position.y, inner.position.x - outer.position.x, inner.size.y),
			Rect2(inner.end.x, inner.position.y, outer.end.x - inner.end.x, inner.size.y)]:
		var q := [Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			verts.append(q[k])
			normals.append(Vector3.UP)
	var ring := [Vector2(inner.position.x, inner.position.y), Vector2(inner.end.x, inner.position.y), Vector2(inner.end.x, inner.end.y), Vector2(inner.position.x, inner.end.y)]
	for k in 4:
		var a: Vector2 = ring[k]
		var b: Vector2 = ring[(k + 1) % 4]
		# (facing in, towards the map)
		var n := Vector3(-(b - a).normalized().y, 0, (b - a).normalized().x)
		var q := [Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(b.x, -4.0, b.y), Vector3(a.x, -4.0, a.y)]
		for j: int in [0, 1, 2, 0, 2, 3]:
			verts.append(q[j])
			normals.append(n)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var land := MeshInstance3D.new()
	land.name = "FarLand"
	land.mesh = mesh
	var mat: StandardMaterial3D = ground_mat.duplicate()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	land.material_override = mat
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(land)
	# strewn like the ring nearer in, thinning out, the ways out kept clear
	var by_asset := {}
	var reach := Terrain.MARGIN + 30
	for tz in range(-reach, h + reach):
		for tx in range(-reach, w + reach):
			var depth := maxi(maxi(-tx, tx - w + 1), maxi(-tz, tz - h + 1))
			if depth < Terrain.MARGIN:
				continue
			var edge := MapGen.get_t(map, clampi(tx, 0, w - 1), clampi(tz, 0, h - 1))
			if edge in [MapGen.WATER, MapGen.LAVA, MapGen.BRIDGE] or (MapGen.walkable(edge) and edge != MapGen.SAND):
				continue
			# (sparser as it goes: the fog has most of it by then)
			if rng.randf() > 0.32:
				continue
			var c := Vector3(tx + 0.5 + rng.randf_range(-0.4, 0.4), level, tz + 0.5 + rng.randf_range(-0.4, 0.4))
			_open_desert_thing(by_asset, c, rng, depth, false)
	for name in by_asset:
		_multimesh(VA.mesh(String(name).trim_suffix(SHADOWLESS)), by_asset[name], null, false, VA.WIND_CULL_MARGIN)
	_far_mesas(level, rng)


## Flat-topped mesas and buttes in the haze all round, far beyond anything you can reach: banded rock in the cliffs'
## own sandstone, one or two tiers each.
func _far_mesas(level: float, rng: RandomNumberGenerator) -> void:
	var look: Dictionary = WorldDB.CLIFF_LOOKS.get(biome["id"], WorldDB.CLIFF_LOOKS["coast"])
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = VT.texture("cliff_" + String(look.get("tex", "rock")))
	mat.albedo_color = Color(look.get("tint", "#a08a70")).lightened(0.28)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.roughness = 1.0
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.09, 0.09, 0.09)
	var mid := Vector2(float(map["w"]) / 2.0, float(map["h"]) / 2.0)
	var count := 16
	for i in count:
		var ang := TAU * (float(i) + rng.randf_range(-0.3, 0.3)) / count
		var dist := rng.randf_range(95.0, 170.0)
		# a broad flat mesa or a narrow butte
		var butte := rng.randf() < 0.45
		var r := rng.randf_range(4.5, 8.0) if butte else rng.randf_range(13.0, 26.0)
		var tall := rng.randf_range(9.0, 15.0) if butte else rng.randf_range(4.5, 9.0)
		var at := Vector3(mid.x + cos(ang) * dist, level - 0.8, mid.y + sin(ang) * dist)
		var turn := rng.randf() * TAU
		var stretch := Vector3(rng.randf_range(1.0, 1.7), 1.0, rng.randf_range(0.8, 1.1))
		var base := 0.0
		for tier in (2 if rng.randf() < 0.5 else 1):
			var cyl := CylinderMesh.new()
			cyl.radial_segments = rng.randi_range(6, 8)
			cyl.rings = 1
			cyl.cap_bottom = false
			# (a second tier steps back from the first, off its middle)
			cyl.bottom_radius = r if tier == 0 else r * rng.randf_range(0.45, 0.65)
			cyl.top_radius = cyl.bottom_radius * rng.randf_range(0.8, 0.92)
			cyl.height = tall if tier == 0 else tall * rng.randf_range(0.35, 0.6)
			var mi := MeshInstance3D.new()
			mi.mesh = cyl
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var shift := Vector3(rng.randf_range(-0.25, 0.25) * r, 0, rng.randf_range(-0.25, 0.25) * r) if tier > 0 else Vector3.ZERO
			mi.position = at + shift + Vector3(0, base + cyl.height / 2.0, 0)
			mi.rotation.y = turn + rng.randf_range(-0.3, 0.3)
			mi.scale = stretch
			add_child(mi)
			base += cyl.height


## A boulder from the biome's "boulders", lo..hi tiles across, sitting on the ground at c.
func _boulder(by_asset: Dictionary, c: Vector3, rng: RandomNumberGenerator, lo: float, hi: float, shadow: bool) -> void:
	var boulders: Array = biome["boulders"]
	var name: String = boulders[rng.randi_range(0, boulders.size() - 1)]
	var sc := VA.fit_scale(name, -1.0, rng.randf_range(lo, hi))
	_add_asset(by_asset, name if shadow else name + SHADOWLESS, _xf(c - Vector3(0, VA.aabb(name).position.y * sc + 0.05, 0), rng.randf() * TAU, sc))


## A low rock (at most knee high) for the desert's southern edge and its rock lines, so you're seen over it.
const LOW_ROCKS := ["mountain_0", "mountain_2", "mountain_5", "mountain_8"]


func _low_rock(by_asset: Dictionary, c: Vector3, rng: RandomNumberGenerator) -> void:
	var name: String = LOW_ROCKS[rng.randi_range(0, LOW_ROCKS.size() - 1)]
	var sc := minf(VA.fit_scale(name, -1.0, rng.randf_range(0.95, 1.15)), VA.fit_scale(name, 0.75))
	_add_asset(by_asset, name + SHADOWLESS, _xf(c - Vector3(0, VA.aabb(name).position.y * sc + 0.03, 0), rng.randf() * TAU, sc))


func _ring_rock(by_asset: Dictionary, rocks: Array, c: Vector3, rng: RandomNumberGenerator, lo: float, hi: float) -> void:
	if rocks.is_empty():
		return
	var name: String = rocks[rng.randi_range(0, rocks.size() - 1)]
	var sc := VA.fit_scale(name, -1.0, rng.randf_range(lo, hi))
	_add_asset(by_asset, name + SHADOWLESS, _xf(c - Vector3(0, VA.aabb(name).position.y * sc, 0), rng.randf() * TAU, sc))


## A few of the town's larger houses just past the north edge and the sides, behind the trees, so the town seems to
## carry on beyond what you can walk; their tiles are marked in `taken` so no tree grows through them.
func _outskirt_houses(rng: RandomNumberGenerator, taken: Dictionary) -> void:
	if not HouseModels.available():
		return
	var style: String = biome.get("style", "town")
	var w: int = map["w"]
	var h: int = map["h"]
	# the roads out, even one the story has fenced off for now (story.gd _close_edge)
	var ways_out := {}
	for dir in map.get("openings", {}):
		for t in map["openings"][dir]:
			ways_out[t] = true
	var spots := []
	if map.has("outskirt_houses"):
		for entry in map["outskirt_houses"]:
			spots.append(Vector2(float(entry[0]), float(entry[1])))
	else:
		# along the north, every 9 tiles or so, a few tiles back
		var x := rng.randi_range(2, 6)
		while x < w - 2:
			spots.append(Vector2(x, -rng.randf_range(5.0, 7.0)))
			x += rng.randi_range(8, 12)
		# down the sides, beside the northern half of the town
		for side in [-1, 1]:
			var z := rng.randf_range(2.0, 5.0)
			while z < h * 0.55:
				spots.append(Vector2(-5.5 if side < 0 else w + 5.5, z))
				z += rng.randf_range(9.0, 12.0)
	for p in spots:
		await _build_checkpoint()
		var made := Creole.backdrop(rng) if style == "creole" else (Frontier.backdrop(rng) if style == "frontier" else (AdobeTown.backdrop(rng) if style == "adobe" else HouseModels.backdrop(style, rng)))
		var node: Node3D = made[0]
		if node == null:
			continue
		var house_scale := float(map.get("outskirt_scale", 1.0))
		node.scale *= house_scale
		var r: float = made[1] * house_scale
		# not over the sea or a road out of town: every edge tile along the house's width (and a tile more) must be
		# woodland; down the sides, nor in front of a road leading out (the camera looks north, so a house a little south
		# of a road hides it)
		var clear := true
		var lo := int(floor((p.x if p.y < 0.0 else p.y) - r - 1.0))
		var hi := int(ceil((p.x if p.y < 0.0 else p.y) + r + 1.0))
		for i in range(lo, hi + 1):
			var et := Vector2i(clampi(i, 0, w - 1), 0) if p.y < 0.0 else Vector2i(0 if p.x < 0.0 else w - 1, clampi(i, 0, h - 1))
			var edge := MapGen.get_t(map, et.x, et.y)
			if edge in [MapGen.WATER, MapGen.LAVA, MapGen.BRIDGE, MapGen.SAND] or MapGen.walkable(edge) or ways_out.has(et):
				clear = false
		if p.y >= 0.0:
			for z in range(maxi(0, int(p.y - r - 10.0)), mini(h, int(p.y) + 1)):
				var e2t := Vector2i(0 if p.x < 0.0 else w - 1, z)
				var e2 := MapGen.get_t(map, e2t.x, e2t.y)
				if MapGen.walkable(e2) and e2 != MapGen.SAND or ways_out.has(e2t):
					clear = false
		if not clear:
			node.free()
			continue
		node.position = Vector3(p.x, _lift(Vector2i(floori(p.x), floori(p.y))), p.y)
		# facing the town
		if p.y < 0.0:
			node.rotation.y = 0.0
		else:
			node.rotation.y = PI / 2.0 if p.x < 0.0 else -PI / 2.0
		add_child(node)
		for tz in range(int(p.y - r - 1.0), int(p.y + r + 2.0)):
			for tx in range(int(p.x - r - 1.0), int(p.x + r + 2.0)):
				taken[Vector2i(tx, tz)] = true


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


const SHADOWLESS := "|noshadow"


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
	var rng := RandomNumberGenerator.new()
	rng.seed = map_id.hash() + 815
	var x := float(r[0]) + 4.0
	while x < float(r[2]) - 3.0:
		var z := float(r[3]) - rng.randf_range(0.6, 1.7)
		var p := Vector2i(floori(x), floori(z))
		if MapGen.get_t(map, p.x, p.y) == MapGen.WATER:
			var name := "beach_rock" if rng.randf() > 0.4 else "rock_small"
			var sc := VA.fit_scale(name, -1.0, rng.randf_range(0.7, 1.5))
			var yaw := rng.randf() * TAU
			var size := VA.aabb(name).size * sc
			var half_depth := (absf(sin(yaw)) * size.x + absf(cos(yaw)) * size.z) * 0.5
			z = maxf(z, ceilf(float(r[3]) - 2.5) + half_depth + 0.08)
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


## Now and then a rock stands in the deep water at the foot of a cliff, half against it, in the cliff's own rock
## (its texture and colour, CLIFF_LOOKS): rounded boulders breaking the surface. Clear of boats, docks and fishing spots.
const CLIFF_ROCKS := ["rock_big", "beach_rock"]
const CLIFF_ROCK_SHARE := 0.14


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
		_multimesh(VA.mesh(name), by_name[name], mat, false)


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


## Weathered cliffs (a rugged look, CLIFF_LOOKS "rugged", unless the map says "cliff_dressing": false): rocks fallen against the foot of its taller cliffs, in the cliffs' own
## stone, with stones and dry grass about them; and up on its terraces' rock tiles, dry grass, scrub, stones and now
## and then a small cactus. Walkable ground at a cliff's foot gets only low things, tucked right against the rock.
## Nothing on the back two rows (the map's back stays bare) or on a diagonal's tile; nothing here blocks anyone.
const CLIFF_FALLEN := ["rock_big", "beach_rock", "field_rock"]


func _cliff_dressing(by_asset: Dictionary) -> void:
	# (the streamed Scaraba Desert keeps its own rocks and scrub, and its mesas' puzzles clear)
	var wanted: bool = float(cliff_look.get("rugged", 0.0)) > 0.0 and not map.has("streamed_desert")
	if not map.get("cliff_dressing", wanted) or not Elev.has(map):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = map_id.hash() + 4127
	var fallen := {}
	var dry := [[], []]
	var grass_h := [VA.dry_grass(0).get_aabb().size.y, VA.dry_grass(1).get_aabb().size.y]
	var ground := func(at: Vector2, p: Vector2i) -> float:
		return _ground_mesh.ground_y(at.x, at.y) if _ground_mesh else _lift(p)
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
		_multimesh(VA.dry_grass(v), dry[v], null, false, VA.WIND_CULL_MARGIN)
	if not fallen.is_empty():
		var mat := _cliff_rock_mat()
		for name in fallen:
			_multimesh(VA.mesh(name), fallen[name], mat, true)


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
		_multimesh(blade, _plants_off_paving(blade, tufts[i]), null, false, VA.WIND_CULL_MARGIN)
	if map.has("desert_dry_grass") or not dry_scrub.is_empty():
		var dry := [[], []]
		var heights := [VA.dry_grass(0).get_aabb().size.y, VA.dry_grass(1).get_aabb().size.y]
		for p: Vector2i in map.get("desert_dry_grass", []) + dry_scrub:
			var center := tile_pos(p) + Vector3(rng.randf_range(-0.17, 0.17), 0, rng.randf_range(-0.17, 0.17))
			var variant := (p.x + p.y) % 2
			dry[variant].append(_xf(center, rng.randf() * TAU, rng.randf_range(0.30, 0.56) / float(heights[variant])))
		for variant in dry.size():
			_multimesh(VA.dry_grass(variant), dry[variant], null, false, VA.WIND_CULL_MARGIN)
	for i in 2:
		_multimesh(VP.flowers(i), _plants_off_paving(VP.flowers(i), flowers[i]), null, false)
	_shore_rocks(by_asset)
	_rocky_beaches(by_asset)
	_cliff_rocks()
	_cliff_dressing(by_asset)
	var pads := Shoreline.lily_pads(map, _ground_mesh.ground_y if _ground_mesh else Callable())
	if not pads.is_empty():
		_multimesh(VP.lily_pad(), pads, null, false, VP.LILY_SWELL_BOUND)
	_place_ducks(pads)
	for name in by_asset:
		_multimesh(VA.mesh(String(name).trim_suffix(SHADOWLESS)), by_asset[name], null, not String(name).ends_with(SHADOWLESS), VA.WIND_CULL_MARGIN)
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
		if style == "creole" or style == "frontier" and Frontier.handles(b["shop"]) or style == "adobe" and AdobeTown.handles(b["shop"]):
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



## Street furniture from the packs (assets/exteriors) on the open ground beside the town's buildings: benches,
## bins, planters and crates outside shops, rain barrels and flower pots by houses, crates, barrels and
## dumpsters down the sides, air conditioners on city shop walls. Each takes a grass or plaza tile that touches a
## building's front or side (never the door's own row in front of it), and only if every street, door and way out of
## town can still be reached without it; the tile then stops being walkable.
const STREET_DIR := "res://assets/exteriors/"
const STREET_FRONT_SHOP := ["bench", "bench", "trash_can", "crate", "barrel", "planter", "hydrant"]
const STREET_FRONT_HOUSE := ["planter", "barrel", "bench", "crate", "planter"]
const STREET_SIDE := ["barrel", "crate", "crate_open", "keg", "barrel"]
## street furniture longer than a tile: how many tiles east from its own it takes (Dustwell's wagon and trough, and a
## bench, which seats two)
## Plants a desert yard's street_props may name (Dustwell's cottages): stood in the middle of their tile, each turned its
## own way.
const YARD_PLANTS := {"saguaro": ["cactus", 0], "saguaro_one": ["cactus", 1], "barrel_cactus": ["cactus", 2],
	"agave": ["yard_plant", 0], "prickly_pear": ["yard_plant", 1]}
const STREET_WIDE := {"wagon": 2, "water_trough": 2, "bench": 2, "frontier_garden_bed": 2}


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
		# a two-seat bench: KayKit's stool stretched along its seat (tools/import_kaykit.gd), else the old one
		if ResourceLoader.exists(STREET_DIR + "kaykit_stool_bench.res"):
			return load(STREET_DIR + "kaykit_stool_bench.res")
		return VP.bench()
	if name == "planter":
		return load("res://assets/interiors/plant_tall.res") if ResourceLoader.exists("res://assets/interiors/plant_tall.res") else null
	if name in HouseBuilder.KAYKIT:
		# the crates and barrels are KayKit's (tools/import_kaykit.gd), in that pack's own warm wood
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
			mesh = CoveDetails.bench_mesh()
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
			node = BeastTemple.build(b, style == "adobe")
		elif b["shop"] == "kennel":
			# the roads' kennel barns look the same everywhere, but for a region's paint (barn_builder.gd)
			node = BarnBuilder.build(b, String(biome.get("id", "coast")))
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


const STATUE_METALS := {"bronze": Color("#b8783e"), "silver": Color("#c8ccd6"), "gold": Color("#e0b040")}


## The town's red payphone by the square (map "payphone", see map_loader.gd _add_payphone), facing the camera so its
## red face is what you see.
func _build_payphone() -> void:
	if not map.has("payphone"):
		return
	var mesh: Mesh = load("res://assets/exteriors/payphone.res")
	if mesh == null:
		push_warning("model missing: res://assets/exteriors/payphone.res")
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = tile_pos(map["payphone"])
	add_child(mi)


func _build_statue() -> void:
	var st: Dictionary = map["statue"]
	if st.is_empty():
		return
	var p: Vector2i = st["pos"]
	var center := Vector3(p.x + 1.0, _lift(p), p.y + 1.0)
	var k := VBld.Kit.new()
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


# ---------------------------------------------------------------- the log footbridge (Coastal Path)
## Logs laid across a creek side by side, each one fetched from along the path (see Story._item_obstacle).
var _log_bridge_nodes := {}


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


# ================================================================ characters
## A beast standing in the world, its model named "Model": the new beasts animated (beast_rig.gd: _beast_gait()
## walks them), the legendaries' PSX models and the robots bobbed by hand.
func _beast_node(genes: Dictionary, scale := 1.0) -> Node3D:
	var root := Node3D.new()
	# the beasts are slim next to the old chunky ones: a little larger, so they read from the overworld camera
	var mi: Node3D = BeastModel.rig(genes, scale * 1.3)
	if mi == null and genes.has("model"):
		mi = VA.instance(String(genes["model"]), 1.7 * scale)
	elif mi == null:
		var m := MeshInstance3D.new()
		m.mesh = VB.mesh(genes)
		var k := scale * (1.3 if genes.has("form") else 1.0)
		m.scale = Vector3(k, k, k)
		mi = m
	mi.name = "Model"
	root.add_child(mi)
	return root


## A temple guardian's nest (beast_nest.gd), round the tile `p`, on the floor of that tile, and its hoard of gold
## (dragon_hoard.gd) in the nest's corners and on the room's "hoard" tiles. None of their tiles can be walked on.
func _build_nest(p: Vector2i) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Nest"
	mi.mesh = BeastNest.mesh()
	# (on a round chamber's dais, round_chamber.gd)
	mi.position = tile_pos(p) + Vector3(0, RoundChamber.dais_top(map["room"]), 0)
	add_child(mi)
	for t in BeastNest.tiles(map["room"]):
		nest_tiles[p + t] = true
	var spots := []
	for t: Vector2i in map["room"].get("hoard", []):
		spots.append(tile_pos(t))
		nest_tiles[t] = true
	var corners := []
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		corners.append(tile_pos(p) + Vector3(c.x * 1.2, 0.0, c.y * 1.2))
	var hoard := MeshInstance3D.new()
	hoard.name = "Hoard"
	hoard.mesh = DragonHoard.mesh(spots, corners, hash(map_id))
	hoard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hoard)


## A temple guardian at rest in its nest (tools/summon_rest.gd): lying in the bowl, turned a little from the camera.
## Its speech bubbles hang over it (dialog_box.gd "speech_bounds").
func _resting_guardian(temple: String) -> Node3D:
	var root := Node3D.new()
	var mi := BeastRig.new()
	mi.name = "Model"
	mi.setup("generated_temple_" + temple)
	mi.state = "lie"
	mi.settle()
	var bb := mi.bounds()
	var span := maxf(bb.size.x, bb.size.z)
	mi.scale = Vector3.ONE * float(RESTING_LENGTH.get(temple, 2.9)) / maxf(span, 0.01)
	mi.position.y = BeastNest.FLOOR_H + RoundChamber.dais_top(map["room"])
	mi.rotation.y = -PI / 2.0 + 0.55
	root.add_child(mi)
	root.set_meta("speech_bounds", AABB(Vector3(-0.4, 0.0, -0.4), Vector3(0.8, mi.position.y + bb.end.y * mi.scale.y, 0.8)))
	return root


## How long each guardian lies in its nest, across its longer side (the nest's bowl is about 2 across).
const RESTING_LENGTH := {"water": 2.9, "fire": 2.9, "earth": 2.9, "air": 1.9}


## How far the soft shade under someone's feet spreads (contact_shadow.gd), for a person and a full-sized beast.
const PERSON_SHADOW := 0.62
const BEAST_SHADOW := 0.85


## Puts soft shade on the ground under `to`, `at` from its feet. Outdoors only (and on roofs open to the sky): rooms
## have their own lamps and shadows.
func _ground_shadow(to: Node3D, radius: float, at := Vector3.ZERO) -> ContactShadow:
	if interior and not map["room"].get("open", false):
		return null
	var s := ContactShadow.new(radius)
	to.add_child(s)
	s.position = at + Vector3(0, ContactShadow.LIFT, 0)
	_lay_ground_shadow(s)
	return s


## Lays a shadow on the tile it's over: flat, or along a ramp's slope.
func _lay_ground_shadow(s: ContactShadow) -> void:
	var at := s.global_position
	s.lay(_on_slope(Vector2i(floori(at.x), floori(at.z)), 0.0).basis)


## Moves a beast of _beast_node(): a new beast walks (at `pace`, beast_rig.gd) or stands about, and only while it's
## near enough to see (frozen as it was beyond); an old model hops (`hop` high, `spd` hops a second) or bobs.
func _beast_gait(body: Node3D, moving: bool, pace: float, hop: float, spd: float, phase: float) -> void:
	var m: Node3D = body.get_node_or_null("Model")
	if m is BeastRig:
		m.set_process(body.global_position.distance_squared_to(player.position) < 300.0)
		m.state = "walk" if moving else "idle"
		m.pace = pace
		return
	body.position.y = absf(sin(_time * spd + phase)) * hop


func _build_npcs() -> void:
	for n in map["npcs"]:
		await _build_checkpoint()
		if n.get("hidden", false):
			continue
		if n.get("kind", "") == "trainer" and n.get("vanish", false) and GameState.flag(n.get("flag", "")):
			continue
		if n.get("kind", "") == "guardian" and n.get("nest", false):
			_build_nest(n["pos"])
		# (a guardian you've befriended stays in its nest: it doesn't go anywhere, it just answers your song in battle)
		if n.has("gone_flag") and GameState.flag(n["gone_flag"]):
			continue
		var p: Vector2i = n["pos"]
		# (someone "blocking" stands right on the shut gate tile they guard, like Kelpwick's villagers; swimmers and
		# beach guests reclining on a chaise stay on their pool or chaise tile)
		if n.get("kind", "") not in ["trainer", "guardian"] and not n.get("blocking", false) and not n.get("swim", false) and not n.get("recline", false) and (not MapGen.walkable(MapGen.get_t(map, p.x, p.y)) or npcs.has(p)):
			p = _free_tile_near(p)
			n["pos"] = p
		var node: Node3D
		if n.get("nest", false):
			node = _resting_guardian(String(n["temple"]))
		elif n.get("beast_genes", null) != null:
			node = _beast_node(n["beast_genes"], 1.7 if n.get("big", false) else 1.0)
			node.rotation.y = -PI / 2.0
			if n.get("id", "") == "thunderhawk" and not _roof_ground.is_empty():
				node.rotation.y = PI * 0.70
				n["visual_offset"] = Vector3.UP * 0.09
				var bird := node.get_node("Model") as BeastRig
				if bird != null:
					bird.perch()
			# a town's mascot rests on the ground if it has wings (a swimmer still floats)
			if n.get("id", "") == "mascot" and node.get_node("Model") is BeastRig:
				(node.get_node("Model") as BeastRig).perch()
		elif n.has("robot_body"):
			node = _beast_node({"model": n["robot_body"]}, 0.95)
			node.rotation.y = -PI / 2.0
		elif n.has("scene"):
			# a story object that builds its own node (the temples' singing stones, Story.temple_objects)
			node = n["scene"]
		elif n.has("mesh"):
			node = Node3D.new()
			var mi := MeshInstance3D.new()
			mi.mesh = n["mesh"]
			node.add_child(mi)
		elif n.has("asset"):
			node = Node3D.new()
			node.add_child(VA.instance(String(n["asset"]), float(n.get("asset_h", 1.6))))
		else:
			var look: Dictionary = n.get("look", {})
			if n.get("id", "") == "mom":
				# your mother: your skin, your hair and your eyes
				look = look.duplicate()
				var yours: Dictionary = Townfolk.outfit(GameState.hero_look())["colours"]
				for k in ["skin", "hair", "eyes"]:
					if yours.has(k):
						look[k] = "#" + (yours[k] as Color).to_html(false)
			node = VPer.build(look)
			VPer.face(node, n.get("facing", Vector2i(0, 1)))
			if n.get("sit", false):
				if n.get("floor_seat", false):
					floor_seat(node, n.get("facing", Vector2i(0, 1)), n.get("cushion", true))
				else:
					seat(node, n.get("facing", Vector2i(0, 1)))
				if n.has("seat_height"):
					VPer.set_pose(node, "sit", float(n["seat_height"]))
			if n.get("rod", false):
				# someone fishing: the rod in both hands as you hold yours (fishing_line), its line from the tip down
				# into the water ahead (kept on the tip in _process: _aim_npc_lines)
				VPer.set_ready(node, "rod", true)
				VPer.animate(node, 0.0, 0.0)
				var nl := _rod_mesh(Vector3.ZERO, Vector3.UP, 0.008, Color("#e8e8e8"))
				nl.name = "Line"
				nl.visible = false
				node.add_child(nl)
				rod_lines.append(node)
		node.position = tile_pos(p) + n.get("visual_offset", Vector3.ZERO)
		if n.has("scale"):
			# (a child, such as Scaraba's twins: scaraba_town.gd)
			node.scale = Vector3.ONE * float(n["scale"])
		if n.get("recline", false):
			node.rotation.x = -PI / 2.0
			node.scale = Vector3.ONE * 0.75
		add_child(node)
		# (a guardian resting in its nest lies perfectly still)
		if not n.get("nest", false) and not n.get("swim", false) and not (n.has("scene") or n.has("mesh") or n.has("asset")):
			var beast: bool = n.get("beast_genes", null) != null or n.has("robot_body")
			n["ground_shadow"] = _ground_shadow(node, BEAST_SHADOW * (1.7 if n.get("big", false) else 1.0) if beast else PERSON_SHADOW)
		n["node"] = node
		n["home"] = p
		npcs[p] = n
		for occupied in n.get("blocks", []):
			npc_footprints[occupied] = p
		if n.has("mesh") and not n.get("still", false):
			bobbers.append([node, 0.1, 2.0])
		# (and anyone else who comes over when they spot you, like the Dune Ranger: story.gd sandstorm_stop)
		if n.get("kind", "") == "trainer" and not GameState.flag(n.get("flag", "")) or n.get("spots", false):
			var mark := Label3D.new()
			mark.font = UIKit.font_body()
			mark.text = "!"
			mark.font_size = 72
			mark.modulate = Color("#ffd040") if not n.get("legion", false) else Color("#c080ff")
			mark.outline_size = 12
			mark.pixel_size = 0.01
			mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			mark.position = Vector3(0, VPer.height() + 0.25, 0)
			mark.visible = false
			node.add_child(mark)
			n["mark"] = mark
		if n.get("story", false):
			# someone with something to tell you: a glowing crystal over their head, spinning slowly and bobbing
			var st := MeshInstance3D.new()
			st.mesh = _story_crystal()
			st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var top := VPer.height() + 0.5 if n.get("beast_genes", null) == null else 2.8
			top = float(n.get("mark_height", top))
			st.position = Vector3(0, top, 0)
			node.add_child(st)
			n["story_mark"] = st
			spinners.append(st)
			bobbers.append([st, top, 2.6])


func _free_tile_near(p: Vector2i, same_level := true) -> Vector2i:
	for r in range(1, 7 if same_level else 12):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var q := p + Vector2i(dx, dy)
				# (on the same level, not a ramp)
				if MapGen.walkable(MapGen.get_t(map, q.x, q.y)) and not npcs.has(q) and not map["exits"].has(q) and not doors.has(q - Vector2i(0, 1)) \
						and Elev.ramp_dir(map, q) == Vector2i.ZERO and (not same_level or absf(Elev.surface(map, q) - Elev.surface(map, p)) < 0.01):
					return q
	return p


func _build_items() -> void:
	for it in map["items"]:
		var swap = GameState.flags.get("bag_swap:" + String(it["flag"]), null)
		var taken := GameState.flag(it["flag"])
		if it["item"] == "bridge_log":
			if taken and swap == null:
				continue
			var log := MeshInstance3D.new()
			log.mesh = VP.log_mesh(15, 2.8)
			log.position = tile_pos(it["pos"])
			log.rotation.y = 0.5 + (it["pos"].x * 7 + it["pos"].y * 3) % 5 * 0.4
			add_child(log)
			it["node"] = log
			items[it["pos"]] = it
			continue
		# everything else lies in a chest (KayKit, temple_props.gd), facing the camera; once opened it stays open
		var chest := TempleProps.chest(taken)
		chest.position = tile_pos(it["pos"])
		add_child(chest)
		it["node"] = chest
		if taken:
			if swap == null:
				opened_chests[it["pos"]] = chest
				continue
			# a stack you left in it when your bag was full
			it["item"] = swap["item"]
			it["count"] = int(swap["count"])
		items[it["pos"]] = it
	for sh in map.get("shards", []):
		if GameState.flag(sh["flag"]):
			continue
		var node := Node3D.new()
		var mi2 := MeshInstance3D.new()
		mi2.mesh = VP.shard()
		node.add_child(mi2)
		node.position = tile_pos(sh["pos"])
		var l := OmniLight3D.new()
		l.light_color = Color("#7af0ff")
		l.light_energy = 0.6
		l.omni_range = 2.2
		l.position = Vector3(0, 0.5, 0)
		node.add_child(l)
		add_child(node)
		sh["node"] = node
		shards[sh["pos"]] = sh
		spinners.append(mi2)


func _build_player() -> void:
	player = VPer.build(GameState.hero_look())
	_player_meshes = player.find_children("*", "MeshInstance3D", true, false)
	_player_material = (_player_meshes[0] as MeshInstance3D).material_override
	_player_grace_material = _player_material.duplicate()
	_player_grace_material.shader = PLAYER_GRACE_SHADER
	add_child(player)
	_player_shadow = _ground_shadow(player, PERSON_SHADOW)
	_update_wild_grace(0.0)


## New clothes from the bedroom mirror (Places.prop): the hero dressed again where they stand.
func redress_player() -> void:
	if player == null:
		return
	VPer.dress(player, GameState.hero_look())
	_player_meshes = player.find_children("*", "MeshInstance3D", true, false)
	_player_material = (_player_meshes[0] as MeshInstance3D).material_override
	_player_grace_material = _player_material.duplicate()
	_player_grace_material.shader = PLAYER_GRACE_SHADER
	_update_wild_grace(0.0)


func _build_camera() -> void:
	cam = Camera3D.new()
	cam.fov = 36 if not interior else 44
	# Only distant outdoor scenery softens; rooms, the hero and nearby interactions stay sharp.
	var focus := CameraAttributesPractical.new()
	focus.dof_blur_far_enabled = not interior and RenderingServer.get_current_rendering_method() != "gl_compatibility"
	focus.dof_blur_amount = 0.045
	focus.dof_blur_far_distance = CAM_OFFSET.length() + 4.0
	focus.dof_blur_far_transition = 10.0
	cam.attributes = focus
	add_child(cam)
	cam.current = true


func _place_camera(instant := false) -> void:
	# a battle can take the world out of the tree halfway through a frame
	if cam_free or not cam.is_inside_tree():
		return
	var w: float = map["w"]
	var h: float = map["h"]
	var t := cam_target
	if interior and map.has("spiral_building"):
		var off := Vector3(-3.8, 4.4, -10.4)
		t = t.lerp(Vector3(map["w"] * 0.5, 0.0, map["h"] * 0.5), 0.65)
		_aim_camera(t + off, off, 0.14, instant)
		return
	if interior:
		# a stage room stands still, all of it in view; elsewhere the camera follows the player round the room, but
		# stops short of showing much beyond its walls
		var still_w := 13.0 if map.get("stage", false) else 11.0
		var still_h := 8.0 if map.get("stage", false) else 7.0
		t.x = w / 2.0 if w <= still_w else clampf(t.x, 5.5, w - 5.5)
		t.z = h / 2.0 if h <= still_h else clampf(t.z, 3.0, h - 2.0)
		var off := CAM_OFFSET_ROOM
		if map.get("stage", false) and w <= still_w:
			off *= _stage_pull(w, h, t)
		_aim_camera(t + off, off, 0.15, instant)
		return
	t.x = clampf(t.x, 7.0, maxf(7.0, w - 7.0))
	t.z = clampf(t.z, 4.0, maxf(4.0, h - 2.5))
	_aim_camera(t + CAM_OFFSET, CAM_OFFSET, 0.12, instant)
	# Track the hero's view-space depth even when the follow camera stops at a map boundary.
	var subject := player.position if is_instance_valid(player) else cam_target
	if _shot_w > 0.5 and is_instance_valid(_shot_node):
		subject = _shot_node.global_position
	cam.attributes.dof_blur_far_distance = maxf(1.0, (subject - cam.position).dot(-cam.basis.z)) + 4.0


## The follow camera easing (by `rate` a frame) towards `want`, looking back along `off`; blended with the menu shot
## while one is on (or easing out).
func _aim_camera(want: Vector3, off: Vector3, rate: float, instant: bool) -> void:
	var dt := get_process_delta_time()
	if _shot_on:
		_shot_w = minf(1.0, _shot_w + dt / SHOT_IN)
	elif _shot_release > 0.0:
		_shot_release -= dt
	else:
		_shot_w = maxf(0.0, _shot_w - dt / SHOT_OUT)
	if not is_instance_valid(_shot_node) or not is_instance_valid(player):
		_shot_w = 0.0
	var from := cam.position if _shot_w <= 0.0 else _cam_follow
	_cam_follow = want if instant else from.lerp(want, rate)
	var follow := Transform3D(Basis.looking_at(-off + Vector3(0, CAM_LOOK_Y, 0), Vector3.UP), _cam_follow)
	var lens := 36.0 if not interior else 44.0
	if _shot_w <= 0.0:
		cam.transform = follow
		if _shot_lens:
			cam.fov = lens
			_shot_lens = false
		return
	var k := smoothstep(0.0, 1.0, _shot_w)
	# a longer lens for a person, closer in on them; a phone keeps more of the room
	cam.fov = lerpf(lens, SHOT_FOV_PHONE if _shot_is_phone else SHOT_FOV, k)
	_shot_lens = true
	cam.transform = follow.interpolate_with(_shot_transform(), k)


## Swings the camera into the menu shot, if someone's being talked to or a phone used (and the world's on screen);
## true if it did, and the menu should open on the right. Ends with menu_shot_end.
func menu_shot_begin() -> bool:
	if cam_free or not is_inside_tree() or not is_instance_valid(shot_subject) or not is_instance_valid(player) or demo:
		return false
	_shot_on = true
	_shot_release = 0.0
	_shot_node = shot_subject
	_shot_is_phone = shot_phone
	return true


## The menu's closed: the camera eases back, unless another menu opens straight away (a shop's next screen).
func menu_shot_end() -> void:
	if phone_call_active:
		return
	_shot_on = false
	_shot_release = SHOT_HOLD


## A call owns the close-up across dialogue, menus and save cards.
func begin_phone_call() -> void:
	if phone_call_active or not is_instance_valid(player):
		return
	aim_phone_shot()
	_phone_base = shot_subject
	var body: Node3D = player.get_node("Body")
	var local_phone := body.to_local(_phone_base.global_position)
	var side := "l" if local_phone.x >= 0.0 else "r"
	phone_receiver = VPer.begin_phone(player, side, _phone_base.global_position)
	phone_call_active = true
	if is_instance_valid(phone_receiver):
		shot_subject = phone_receiver
	menu_shot_begin()
	await get_tree().create_timer(0.6).timeout


func end_phone_call() -> void:
	if not phone_call_active:
		return
	VPer.end_phone(player)
	await get_tree().create_timer(0.45).timeout
	if not is_instance_valid(self):
		return
	phone_call_active = false
	var receiver := phone_receiver
	phone_receiver = null
	get_tree().create_timer(SHOT_HOLD + SHOT_OUT + 0.1).timeout.connect(receiver.queue_free)
	shot_subject = null
	shot_phone = false
	menu_shot_end()


## Points the menu shot at the phone you're using: the telephone nearest the tile you face (a table's or a counter's),
## else a mark where you're facing, at a payphone's handset height. Clear it with shot_subject = null.
func aim_phone_shot() -> void:
	var at := tile_pos(_facing_tile())
	var best: Node3D = null
	for p in get_tree().get_nodes_in_group("phones"):
		var n := p as Node3D
		if n == null or not n.is_inside_tree() or not is_ancestor_of(n):
			continue
		var gap := Vector2(n.global_position.x - at.x, n.global_position.z - at.z).length()
		if gap < 1.6 and (best == null or gap < Vector2(best.global_position.x - at.x, best.global_position.z - at.z).length()):
			best = n
	if best == null:
		best = get_node_or_null("PhoneShot") as Node3D
		if best == null:
			best = Node3D.new()
			best.name = "PhoneShot"
			add_child(best)
		best.position = at + Vector3(0, 1.1, 0)
	shot_subject = best
	shot_phone = true


## Over your shoulder towards whoever you're talking to, framed on the left third of the screen (the menu takes the
## right). A phone is seen from further off and more to the side, so the hero stands in the shot beside it.
func _shot_transform() -> Transform3D:
	var me := player.global_position
	var them := _shot_node.global_position
	var direction_target := _phone_base.global_position if _shot_node.has_meta("speech_origin") and is_instance_valid(_phone_base) else them
	var d := Vector3(direction_target.x - me.x, 0.0, direction_target.z - me.z)
	if d.length() < 0.05:
		d = Vector3(facing.x, 0.0, facing.y)
	d = d.normalized()
	var right := d.cross(Vector3.UP)
	var back := 2.3 if _shot_is_phone else 1.8
	var side := 1.5 if _shot_is_phone else 0.62
	var pos := me - d * back + right * side + Vector3(0, 1.75 if _shot_is_phone else 2.0, 0)
	var look := them if _shot_node.has_meta("speech_origin") else ((me + Vector3(0, 0.85, 0)).lerp(them, 0.55) if _shot_is_phone else them + Vector3(0, 1.0, 0))
	if interior:
		# never behind the room's walls: inside the faces of the walls round you (the open front aside). Beside a side
		# wall the shot looks over your other shoulder instead.
		var room := _room_box()
		var other := pos - right * side * 2.0
		if not room.has_point(Vector2(pos.x, pos.z)) and room.has_point(Vector2(other.x, other.z)):
			pos = other
		pos.x = clampf(pos.x, room.position.x, room.end.x)
		pos.z = maxf(pos.z, room.position.y)
	var basis := Basis.looking_at(look - pos, Vector3.UP)
	# turn right, so what's looked at sits on the left of the screen
	var size := get_viewport().get_visible_rect().size
	var half := tan(deg_to_rad(cam.fov / 2.0)) * size.x / maxf(size.y, 1.0)
	if not _shot_node.has_meta("speech_origin"):
		basis = Basis(Vector3.UP, -atan(0.45 * half)) * basis
	return Transform3D(basis, pos)


## Where the menu shot's camera may stand in a room: between the faces of the walls left and right of you and in front
## of the back wall behind you, a little clear of each (x across, y along the map's z); open towards the front.
func _room_box() -> Rect2:
	const CLEAR := 0.3
	var t := player_pos
	var lo := t.x
	while lo > 0 and not _room_wall(Vector2i(lo - 1, t.y)):
		lo -= 1
	var hi := t.x
	while hi < int(map["w"]) - 1 and not _room_wall(Vector2i(hi + 1, t.y)):
		hi += 1
	var top := t.y
	while top > 0 and not _room_wall(Vector2i(t.x, top - 1)):
		top -= 1
	return Rect2(lo + CLEAR, top + CLEAR, hi + 1 - lo - CLEAR * 2.0, float(map["h"]) + 20.0)


func _room_wall(p: Vector2i) -> bool:
	return room_walls.wallish(p.x, p.y) if room_walls != null else not MapGen.walkable(MapGen.get_t(map, p.x, p.y))


## How much further back than usual the camera stands so a stage room's whole width, both side walls and their doors,
## fits across the screen (at its front edge, the widest part in view), whatever the screen's shape.
func _stage_pull(w: float, h: float, t: Vector3) -> float:
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(size.y, 1.0)
	var half := tan(deg_to_rad(cam.fov / 2.0)) * aspect
	var dir := -CAM_OFFSET_ROOM.normalized()
	# the front edge's distance along the view, from the target: negative, it's nearer the camera
	var front := (Vector3(t.x, 0.0, h - 0.5) - t).dot(dir)
	var need := (w + 1.2) / 2.0 / half - front
	return maxf(1.0, need / CAM_OFFSET_ROOM.length())


# ================================================================ movement
func _walkable(p: Vector2i) -> bool:
	if _npc_departing(p):
		return false
	if map.has("beached_hull") and map["beached_hull"].has_point(p):
		return false
	# (scenery that stands in the way: the large rocks on the well's cave floors, well_cave.gd _floor_rocks)
	if map.get("scenery_blocks", {}).has(p):
		return false
	if npc_footprints.has(p) or nest_tiles.has(p):
		return false
	if p.x < 0 or p.y < 0 or p.x >= map["w"] or p.y >= map["h"]:
		return false
	if not MapGen.walkable(MapGen.get_t(map, p.x, p.y)):
		return false
	# (a spell mark that draws nothing, like the lake's rock shelf, is walked on like the square it marks)
	if (npcs.has(p) and not npcs[p].get("walk_over", false)) or items.has(p) or opened_chests.has(p) or shards.has(p) or pushables.has(p):
		return false
	return true


## True if you can step from `from` onto its neighbour `to`: free to walk on, and no cliff between (elevation.gd); onto
## a house's stairs only at their open end, never through the handrail or the wall beside them.
func _can_step(from: Vector2i, to: Vector2i) -> bool:
	if not _spa_way(from, to):
		return false
	if diagonal_movement:
		var diagonal := from.x != to.x and from.y != to.y
		return _walker_can_step(from, to, _hero_diagonal_free if diagonal else _walkable) and (not stair_ways.has(to) or from in stair_ways[to])
	var d := to - from
	if absi(d.x) == 1 and absi(d.y) == 1:
		# All four edges must be traversable. Keep ramps, doors, push puzzles and encounters cardinal;
		# neither a blocked corner nor a stair rail can be crossed diagonally.
		var x := from + Vector2i(d.x, 0)
		var y := from + Vector2i(0, d.y)
		for p in [from, x, y, to]:
			if not _walkable(p) or stair_ways.has(p) or doors.has(p) or map["exits"].has(p) or _beast_at(p) != null or Elev.ramp_dir(map, p) != Vector2i.ZERO:
				return false
		return _can_step(from, x) and _can_step(from, y) and _can_step(x, to) and _can_step(y, to)
	return _walkable(to) and Elev.joined(map, from, to) and (not stair_ways.has(to) or from in stair_ways[to])


func _walker_can_step(from: Vector2i, to: Vector2i, free: Callable) -> bool:
	return WalkerStep.clear(map, from, to, free, _cardinal_approach)


func _cardinal_approach(p: Vector2i) -> bool:
	return stair_ways.has(p) or doors.has(p) or map["exits"].has(p)


func _hero_diagonal_free(p: Vector2i) -> bool:
	return _walkable(p) and _beast_at(p) == null


func _process(delta: float) -> void:
	_time += delta
	if is_instance_valid(courier_employee) and is_instance_valid(courier_bird):
		courier_employee.position = BeastModel.mounted_seat(courier_bird) - Vector3(0, 0.36, 0)
		VPer.animate(courier_employee, 0.0, 0.0)
	for m in water_mats:
		if m is BaseMaterial3D:
			m.uv1_offset = Vector3(sin(_time * 0.5) * 0.04, _time * 0.025, 0)
	for sp in spinners:
		if is_instance_valid(sp) and sp.is_visible_in_tree():
			sp.rotation.y = _time * 1.4
	for b in bobbers:
		if is_instance_valid(b[0]) and b[0].is_visible_in_tree():
			var n: Node3D = b[0]
			n.position.y = float(b[1]) + sin(_time * float(b[2])) * (float(b[3]) if b.size() > 3 else 0.08)
	for rp in ripples:
		# each ring spreads out and fades, one after another
		for k in (rp[0] as Array).size():
			var ring: MeshInstance3D = rp[0][k]
			if is_instance_valid(ring):
				var f := fposmod(_time * 0.45 + float(rp[1]) + k / 3.0, 1.0)
				ring.scale = Vector3.ONE * lerpf(0.25, 1.15, f) * float(rp[2])
				ring.transparency = lerpf(0.25, 1.0, f)
	if demo:
		_demo_t += delta
		cam_target = Vector3(map["w"] / 2.0 + sin(_demo_t * 0.15) * 6.0, 0, map["h"] / 2.0 + 2.0)
		_place_camera()
		_fade_buildings(delta)
		return
	if player == null:
		return
	if map.has("streamed_desert"):
		(_ground_mesh as DesertTerrain).stream_at(self, player_pos)
		_update_edge_veil(delta)
	_courier_tick(delta)
	_animate_npcs(delta)
	if interior and room_walls != null:
		room_walls.fade(player.position, delta)
	_update_wild_grace(delta)
	_update_wilds(delta)
	_note_keys()
	if not _climb.is_empty():
		# on the stairs (even with the room fading out round you)
		_climb_on(delta)
	elif moving:
		# the legs keep pace with the ground (a step every half turn of the phase; on a ladder, with the climb instead)
		if not _on_ladder:
			anim_t += VPer.phase_for(delta * move_speed, move_speed)
		move_t += delta * move_speed / _move_length
		if move_t >= 1.0:
			# a step always lands on the middle of its tile, whatever was let go of or pressed on the way
			var spill := (move_t - 1.0) * _move_length
			player.position = tile_pos(player_pos)
			moving = false
			_on_step_done()
			_courier_tick(0.0)
			# keep walking without a stop between tiles when the next step is ready right away (keys or a tapped path)
			if not moving and not busy and not frozen and not UI.busy() and _next_step():
				move_t = minf(spill / _move_length, 0.5)
				player.position = _along(move_from, move_to, move_t)
		else:
			player.position = _along(move_from, move_to, move_t)
			# easing into the pace (_stride is the speed the legs show)
			_stride = move_toward(_stride, move_speed, delta * 30.0)
	elif not busy and not frozen and not UI.busy():
		_read_input()
	if not moving and _climb.is_empty():
		# easing back to standing, then breathing and looking about
		_stride = move_toward(_stride, 0.0, delta * 25.0)
	_shaft_climb(delta)
	_climb_ladder()
	_soak(delta)
	VPer.animate(player, anim_t, _stride)
	if fishing != null:
		_aim_line()
	if not rod_lines.is_empty():
		_aim_npc_lines()
	cam_target = player.position
	_place_camera()
	_fade_buildings(delta)
	_update_hole()


## Standing still in the healing spring: the screen takes a faint pinkish-white haze at once, and after SOAK_WAIT
## seconds without moving it thickens for SOAK_THICKEN more, then your beasts' HP and MP are restored and their
## ailments cleared (Beast.heal_full), with a notice in the top bar, and the haze lifts. Once per visit to the water:
## step out and back in to soak again. A whole soak takes SOAK_WAIT + SOAK_THICKEN (2.5 s).
const SOAK_WAIT := 1.6
const SOAK_THICKEN := 0.9
const SOAK_HAZE := 0.14
const SOAK_THICK := 0.42
const SOAK_TINT := Color(1.0, 0.9, 0.94)
var _soak_t := 0.0
var _soaked := false
var _soak_haze: ColorRect


func _soak(delta: float) -> void:
	var in_spa := _in_spa(player_pos) and _climb.is_empty()
	if not in_spa:
		_soaked = false
	var still := in_spa and not moving and not busy and not frozen
	if moving or not in_spa:
		_soak_t = 0.0
	elif still and not UI.busy():
		_soak_t += delta
	var want := 0.0
	if still and not _soaked:
		want = SOAK_HAZE + (SOAK_THICK - SOAK_HAZE) * smoothstep(SOAK_WAIT, SOAK_WAIT + SOAK_THICKEN, _soak_t)
	if want > 0.0 and _soak_haze == null:
		var layer := CanvasLayer.new()
		layer.layer = 9
		add_child(layer)
		_soak_haze = ColorRect.new()
		_soak_haze.color = Color(SOAK_TINT, 0.0)
		_soak_haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_soak_haze.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(_soak_haze)
	if _soak_haze != null:
		_soak_haze.color.a = move_toward(_soak_haze.color.a, want, delta * (0.35 if want > _soak_haze.color.a else 0.5))
	if still and not _soaked and _soak_t >= SOAK_WAIT + SOAK_THICKEN:
		_soaked = true
		GameState.heal_party()
		Sfx.play("heal")
		var steam: Texture2D = load("res://assets/ui/icons/glyphs/spa_steam.png")
		if GameState.party.is_empty():
			UI.toast("A lovely warm soak.", steam)
		else:
			UI.toast("Your beasts' HP and MP were fully restored, and their ailments washed away.", steam)


## The point `t` of the way from one tile's middle (a) to the next one's (b), on the ground: onto or off a ramp, along
## its slope rather than straight across the bend at its end.
func _along(a: Vector3, b: Vector3, t: float) -> Vector3:
	var p := a.lerp(b, t)
	var ta := Vector2i(floori(a.x), floori(a.z))
	var tb := Vector2i(floori(b.x), floori(b.z))
	# the grass pillow is stepped up onto (or down off) round the tiles' edge: eased in and out over the middle of the
	# step rather than all at once, so the body rises or settles onto it instead of jolting
	var la := _grass_lift(ta)
	var lb := _grass_lift(tb)
	if la != lb:
		p.y += lerpf(la, lb, smoothstep(0.2, 0.8, t)) - lerpf(la, lb, t)
	if map.has("shoreline"):
		p.y += Shoreline.bottom(map, p.x, p.z) - lerpf(Shoreline.bottom(map, a.x, a.z), Shoreline.bottom(map, b.x, b.z), t)
	if Elev.has(map):
		if Elev.ramp_dir(map, ta) != Vector2i.ZERO or Elev.ramp_dir(map, tb) != Vector2i.ZERO:
			p.y += Elev.height_at(map, p.x, p.z) - lerpf(Elev.surface(map, ta), Elev.surface(map, tb), t)
	if _in_spa(ta) != _in_spa(tb):
		# up the spring's steps to its rim and down the steps inside: a climb, not a straight slide through the wall
		var u := pow(sin(PI * t), 0.55)
		var rim := (b.y if _in_spa(ta) else a.y) + SPA_RIM
		p.y = lerpf(a.y if t < 0.5 else b.y, rim, u)
	return p


## Tells the ground where you are, so any high ground between the camera and you dissolves there (terrain.gdshader).
func _update_hole() -> void:
	if player.position == _hole_position:
		return
	_hole_position = player.position
	if _player_shadow != null:
		_lay_ground_shadow(_player_shadow)
	var on := Vector4(player.position.x, player.position.y, player.position.z, 1.0)
	for m in terrain_mats:
		(m as ShaderMaterial).set_shader_parameter("hole", on)


## Buildings enter the scene only when their ground footprint reaches the viewport.
## Testing the base prevents tall roofs south of the player appearing before their street does.
func _building_base_visible(b: Dictionary) -> bool:
	if b.get("exterior_spiral", false) and player_pos.distance_to(b["door"]) <= 4.0:
		return true
	var y := _lift(b["door"])
	var x0 := float(b["x"])
	var z0 := float(b["y"])
	var x1 := x0 + float(b["w"])
	var z1 := z0 + float(b["d"])
	var polygon := PackedVector2Array()
	for p in [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]:
		if cam.is_position_behind(p):
			return false
		polygon.append(cam.unproject_position(p))
	var size := get_viewport().get_visible_rect().size
	return not Geometry2D.intersect_polygons(polygon, PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])).is_empty()


func _fade_buildings(delta: float, load_limit := 1) -> void:
	if cam == null or interior:
		return
	var loaded := 0
	_building_tick += 1
	var view_size := get_viewport().get_visible_rect().size
	var camera_changed := not cam.global_transform.is_equal_approx(_building_camera) or view_size != _building_view_size
	_building_camera = cam.global_transform
	_building_view_size = view_size
	var hidden := []
	for f in building_fades:
		if camera_changed or not f.has("base_visible"):
			f["base_visible"] = _building_base_visible(f["b"])
		if not f["base_visible"]:
			if is_instance_valid(f["node"]):
				var node: Node3D = f["node"]
				var opacity := move_toward(float(f["opacity"]), 0.0, delta * 3.0)
				if opacity != f["opacity"]:
					f["opacity"] = opacity
					_set_building_opacity(f, opacity)
				if opacity == 0.0:
					node.hide()
					node.process_mode = Node.PROCESS_MODE_DISABLED
					hidden.append(f)
			continue
		if not is_instance_valid(f["node"]):
			# Spread newly visible construction over frames, including wide phone views.
			if loaded >= load_limit:
				continue
			_load_building(f)
			loaded += 1
		var node: Node3D = f["node"]
		node.show()
		node.process_mode = Node.PROCESS_MODE_INHERIT
		f["last_seen"] = _building_tick
		var opacity: float = move_toward(f["opacity"], 1.0, delta * 3.0)
		if opacity != f["opacity"]:
			f["opacity"] = opacity
			_set_building_opacity(f, opacity)
	if hidden.size() > HIDDEN_BUILDING_CACHE:
		hidden.sort_custom(func(a, b): return int(a.get("last_seen", 0)) < int(b.get("last_seen", 0)))
		for i in hidden.size() - HIDDEN_BUILDING_CACHE:
			var f: Dictionary = hidden[i]
			var node: Node3D = f["node"]
			spinners = spinners.filter(func(n): return is_instance_valid(n) and not node.is_ancestor_of(n))
			bobbers = bobbers.filter(func(b): return is_instance_valid(b[0]) and not node.is_ancestor_of(b[0]))
			node.queue_free()
			f["node"] = null
			f["meshes"] = []
			f.erase("fade_materials")


func visible_buildings_ready() -> bool:
	for f in building_fades:
		if f.get("base_visible", false) and not is_instance_valid(f["node"]):
			return false
	return true


## Isolated material copies fade on every renderer, including the web.
func _set_building_opacity(f: Dictionary, opacity: float) -> void:
	if not f.has("fade_materials"):
		var copies := {}
		var bindings := []
		for gi in f["meshes"]:
			if not gi is MeshInstance3D or gi.mesh == null:
				continue
			for surface in gi.mesh.get_surface_count():
				var original: Material = gi.get_active_material(surface)
				if not original is BaseMaterial3D and not (original is ShaderMaterial and original.shader.resource_path in ["res://scripts/gfx/cove_stucco.gdshader", "res://scripts/gfx/cove_roof.gdshader"]):
					continue
				if not copies.has(original):
					var faded := original.duplicate() as Material
					if faded is BaseMaterial3D:
						faded.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					copies[original] = faded
				bindings.append({"mesh": gi, "surface": surface, "original": original,
					"override": gi.get_surface_override_material(surface), "faded": copies[original]})
		# Keep material_override precedence (notably signs) while fading each mesh's active surface materials.
		var overrides := {}
		for binding in bindings:
			var mesh: MeshInstance3D = binding["mesh"]
			if mesh.material_override != null:
				overrides[mesh] = mesh.material_override
		f["fade_materials"] = {"copies": copies, "bindings": bindings, "overrides": overrides}
	var cache: Dictionary = f["fade_materials"]
	for original: Material in cache["copies"]:
		var faded: Material = cache["copies"][original]
		if faded is BaseMaterial3D:
			var colour: Color = original.albedo_color
			colour.a *= opacity
			faded.albedo_color = colour
		else:
			faded.set_shader_parameter("building_opacity", opacity)
	var fading := opacity < 1.0
	if cache.get("fading", false) == fading:
		return
	cache["fading"] = fading
	for mesh: MeshInstance3D in cache["overrides"]:
		mesh.material_override = cache["overrides"][mesh] if opacity == 1.0 else null
	for binding in cache["bindings"]:
		var mesh: MeshInstance3D = binding["mesh"]
		mesh.set_surface_override_material(binding["surface"], binding["override"] if opacity == 1.0 else binding["faded"])


func _read_input() -> void:
	if Input.is_action_just_pressed("menu"):
		_open_menu()
		return
	if Input.is_action_just_pressed("interact"):
		_interact()
		return
	_next_step()


## Starts the next step: held direction keys first, else the next tile of a tapped path.
## Returns true if the player started moving.
func _next_step() -> bool:
	var d := _key_dir()
	if d != Vector2i.ZERO:
		_clear_path()
	elif not _path.is_empty():
		return _follow_path()
	else:
		_walk_dir = Vector2i.ZERO
		return false
	return _step(d, Input.is_action_pressed("run"))


## The stick may walk to a diagonal neighbour; interactions and special tiles retain cardinal approaches.
func _step(d: Vector2i, run: bool) -> bool:
	facing = _four_way(d)
	VPer.face(player, d, true)
	_walk_dir = Vector2i.ZERO
	var target := player_pos + d
	# (the well's entrance ladder is climbed, not walked through: out of the cave you take hold of it and go up)
	var shaft := _shaft_way(target)
	if not shaft.is_empty() and player_pos == shaft["foot"]:
		_climb_out(shaft)
		return true
	if d.x != 0 and d.y != 0:
		if not _can_step(player_pos, target):
			if diagonal_movement:
				var x := Vector2i(d.x, 0)
				var y := Vector2i(0, d.y)
				var x_free := _can_step(player_pos, player_pos + x) and _beast_at(player_pos + x) == null
				var y_free := _can_step(player_pos, player_pos + y) and _beast_at(player_pos + y) == null
				if x_free != y_free:
					return _step(x if x_free else y, run)
				if x_free and y_free and map.has("streamed_desert"):
					if map["exits"].has(player_pos + x):
						return _step(x, run)
					if map["exits"].has(player_pos + y):
						return _step(y, run)
			return false
		_begin_step(target, run)
		_walk_dir = d
		return true
	# (Dustwell's well isn't walked into: it's used, from any side, like a prop; see _well_at)
	if d == Vector2i(0, -1) and doors.has(target) and not doors[target].get("well", false):
		_enter_building(doors[target])
		return false
	if room_walls != null and room_walls.door_leaves.has(target) and map["exits"].has(target):
		_through_door(target)
		return false
	if _locked_exit(target) and Elev.joined(map, player_pos, target):
		_try_locked_door(target)
		return false
	var spiral: Dictionary = _spiral_exit(target)
	if not spiral.is_empty():
		if player_pos == spiral["approach"]:
			_take_spiral(spiral)
		return false
	if stair_ways.has(target) and map["exits"].has(target) and _can_step(player_pos, target):
		_take_stairs(target)
		return false
	var wb = _beast_at(target)
	if wb != null:
		# (only a beast on your own level: one at the foot or top of a cliff just blocks the way)
		if Elev.joined(map, player_pos, target):
			_bump_wild(wb)
		return false
	# (a block up or down a cliff can't be reached to push)
	if pushables.has(target) and (not Elev.joined(map, player_pos, target) or not _push(target, d)):
		return false
	if _can_step(player_pos, target):
		_begin_step(target, run)
		_walk_dir = d
		return true
	return false


var _move_length := 1.0


## Centre to centre, at the same ground speed for cardinal and diagonal steps.
func _begin_step(target: Vector2i, run: bool) -> void:
	moving = true
	move_t = 0.0
	move_from = tile_pos(player_pos)
	move_to = tile_pos(target)
	_move_length = Vector2(target - player_pos).length()
	var ladder := _ladder_dir(player_pos) != Vector2i.ZERO or _ladder_dir(target) != Vector2i.ZERO
	player_pos = target
	move_speed = 4.6 * (1.0 + GameState.gear_fx("speed")) * (1.7 if run else 1.0)
	if ladder:
		# onto, along or off a ladder: hand over hand at CLIMB_SPEED, up or down it (counted along the climb, so a tall
		# ladder takes longer than a short one)
		var rise := move_to.y - move_from.y
		move_speed = CLIMB_SPEED * (1.0 + GameState.gear_fx("speed")) * (1.3 if run else 1.0) * _move_length / sqrt(_move_length * _move_length + rise * rise)


## Going out by a door in the room's wall: you stop in front of it, and it swings open, away from you, as the room
## fades out (main.gd _do_goto). Unless you can't go yet (Story.can_use_exit: the phone ringing as you go to leave
## home), when you turn back into the room.
func _through_door(t: Vector2i) -> void:
	_clear_path()
	busy = true
	var ex: Dictionary = map["exits"][t]
	var ok: bool = await Story.can_use_exit(self, ex)
	if not ok:
		busy = false
		facing = -facing
		VPer.face(player, facing)
		return
	room_walls.open_door(t)
	# (a moment of it opening before the fade starts)
	await get_tree().create_timer(0.12).timeout
	busy = false
	GameState.main.goto_map(ex["to"], ex["spawn"], ex.get("face", Vector2i.ZERO))


## Whether tile t is a doorway still shut by its flag (map "locked_doors": Dibble's planks in the Dustwell Well). You
## can't walk into one: you stop in front of it and try it from there (_try_locked_door).
func _locked_exit(t: Vector2i) -> bool:
	var ex: Dictionary = map["exits"].get(t, {})
	return ex.has("locked_by") and not GameState.flag(String(ex["locked_by"]))


## Trying a locked door from the tile in front of it (walking into it, or pressing A at it): it stays shut and you
## stay put, unless you have its key (Story.can_use_exit), when you go on through.
func _try_locked_door(t: Vector2i) -> void:
	_clear_path()
	busy = true
	var ex: Dictionary = map["exits"][t]
	var ok: bool = await Story.can_use_exit(self, ex)
	busy = false
	if ok:
		GameState.main.goto_map(ex["to"], ex["spawn"], ex.get("face", Vector2i.ZERO))


## How fast you climb a ladder, up or down (game units a second along it; a jog on the level is 4.6).
const CLIMB_SPEED := 1.6
## Whether you're on a ladder (_ladder_dir) this frame, and how high you were on it the frame before (the hands and feet
## keep pace with the climb, VPer.climb_phase).
var _on_ladder := false
var _ladder_y := 0.0
## How high the well's entrance ladder is climbed to get out of its caves (a little under well_cave.gd SHAFT_H), how far
## in front of its rungs you climb it (never in them), and how far it leans back towards the rock over that climb
## (well_cave.gd _doorways).
const SHAFT_CLIMB := 3.4
const SHAFT_STAND := 0.45
const SHAFT_LEAN := 0.2
## A climb up or down the well's entrance ladder going on now (see _climb_shaft): {} otherwise.
var _shaft := {}


## The way up the ladder on tile p, or ZERO if there's none: a rope ladder up a cliff (a ROPE tile on a ramp), or one of
## a cave's wooden ladders (every ramp in a "cavern" room, well_cave.gd _ladders). You climb them facing them.
func _ladder_dir(p: Vector2i) -> Vector2i:
	if not Elev.has(map) or p.x < 0 or p.y < 0 or p.x >= map["w"] or p.y >= map["h"]:
		return Vector2i.ZERO
	var d := Elev.ramp_dir(map, p)
	if d == Vector2i.ZERO:
		return d
	# (Dale's workroom has a stone stairway instead: walked like any ramp)
	if MapGen.get_t(map, p.x, p.y) == MapGen.ROPE or map.get("room", {}).get("cavern", false) \
			and not map.get("room", {}).get("stone_stairs", false):
		return d
	return Vector2i.ZERO


## A frame of the hero on a ladder, or stepping off one: on its tile you face it and climb it hand over hand (up it or
## down it, by the way you're going), its rungs passing at the pace you climb; off it, you turn back the way you go.
func _climb_ladder() -> void:
	var tile := Vector2i(floori(player.position.x), floori(player.position.z))
	var d := _ladder_dir(tile)
	var was := _on_ladder
	_on_ladder = d != Vector2i.ZERO
	if _on_ladder:
		if was:
			anim_t += VPer.climb_phase(player.position.y - _ladder_y)
		_ladder_y = player.position.y
		var going := move_to - move_from
		var up := bool(player.get_meta("climb_up", true))
		if moving and absf(going.y) > 0.001:
			up = going.y > 0.0
		VPer.set_climb(player, true, up, Elev.edge(map, tile, d) - Elev.edge(map, tile, -d))
		VPer.face(player, d, true)
	elif was:
		VPer.set_climb(player, false)
		VPer.face(player, facing, true)


## The well's entrance ladder, if t is the mat at the back of its great chamber that the rope ladder climbs out of: the
## way up to the town (every other way out of a cave room leads to another room of the cave). {"tile", "foot", "exit"},
## or {} where there's no such ladder.
func _shaft_way(t: Vector2i) -> Dictionary:
	if not interior or not map.get("room", {}).get("well", false):
		return {}
	var ex: Dictionary = map["exits"].get(t, {})
	if ex.is_empty() or String(ex.get("to", "")).contains("#"):
		return {}
	var foot := Vector2i(t.x, t.y + 1)
	if not _walkable(foot):
		return {}
	return {"tile": t, "foot": foot, "exit": ex}


## The point `k` of the way up the well's entrance ladder, 0 at its foot on the floor and 1 the height you climb to,
## just in front of its rungs and leaning in towards the rock as the ladder does.
func _shaft_point(foot: Vector2i, k: float) -> Vector3:
	var at := tile_pos(foot)
	return Vector3(at.x, at.y + k * SHAFT_CLIMB, at.z + SHAFT_STAND - k * SHAFT_LEAN)


## Take hold of the well's entrance ladder at its foot and climb it up out of the cave, or come down it into the cave,
## hand over hand at CLIMB_SPEED, facing it; `then` runs once you're at the other end (see _shaft_climb).
func _climb_shaft(shaft: Dictionary, up: bool, then: Callable) -> void:
	_clear_path()
	busy = true
	facing = Vector2i(0, -1)
	VPer.face(player, facing, true)
	player_pos = shaft["foot"]
	player.position = _shaft_point(player_pos, 0.0 if up else 1.0)
	VPer.set_climb(player, true, up, 6.0)
	_shaft = {"foot": shaft["foot"], "up": up, "k": 0.0 if up else 1.0, "then": then}


## Leaving the well's caves by their entrance ladder: you take hold of it where you stand and climb it up out of the
## cave, and the way back to the town takes you once you're up (see _climb_shaft).
func _climb_out(shaft: Dictionary) -> void:
	_clear_path()
	busy = true
	var ex: Dictionary = shaft["exit"]
	if not await Story.can_use_exit(self, ex):
		busy = false
		return
	var go := func() -> void:
		GameState.main.goto_map(ex["to"], ex["spawn"], ex.get("face", Vector2i.ZERO))
	_climb_shaft(shaft, true, go)


## A frame of a climb up or down the well's entrance ladder (_climb_shaft): you climb it facing the rock, the rungs
## passing under your hands and feet at the pace you climb, and at either end you let go and do what the climb was for.
func _shaft_climb(delta: float) -> void:
	if _shaft.is_empty():
		return
	# (nothing else may take the hero over halfway up or down it)
	busy = true
	var up := bool(_shaft["up"])
	var way := 1.0 if up else -1.0
	var step := CLIMB_SPEED * delta * (1.0 + GameState.gear_fx("speed"))
	var foot: Vector2i = _shaft["foot"]
	var k := clampf(float(_shaft["k"]) + way * step / SHAFT_CLIMB, 0.0, 1.0)
	_shaft["k"] = k
	player.position = _shaft_point(foot, k)
	anim_t += VPer.climb_phase(way * step)
	_stride = 0.0
	VPer.set_climb(player, true, up, 6.0)
	VPer.face(player, facing, true)
	if (up and k < 1.0) or (not up and k > 0.0):
		return
	var then: Callable = _shaft["then"]
	_shaft = {}
	VPer.set_climb(player, false)
	if not up:
		# (down at the foot: you step off the ladder onto the floor before turning from it into the cave)
		var off := create_tween()
		off.tween_property(player, "position", tile_pos(foot), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await off.finished
	busy = false
	then.call()


## Coming down the well's entrance ladder into its caves: at its foot you turn from it into the cave.
func _shaft_landed() -> void:
	facing = Vector2i(0, 1)
	VPer.face(player, facing, true)
	GameState.pos = player_pos
	GameState.facing = facing


## How fast you go up and down a house's stairs (tiles a second; a jog on the level is 4.6), and how long the screen
## takes to go dark as you start up or down them (and to come back on the other floor).
const STAIR_SPEED := 2.6
const STAIR_FADE := 0.6
const SPIRAL_FADE := 0.42
## A walk on a house's stairs (see _climb_on): {"points": where you pass, in order; "i": the last one reached;
## "on": point index -> what to do on reaching it}.
var _climb := {}


## Onto a house's stairs, at their open end (stair_ways): you walk on up the flight from its foot, or down into the
## stairwell from beside its top step and on down it, and the room starts to fade as you start up (or down) them. On
## the other floor you're seen coming the rest of the way (_arrive_by_stairs).
func _take_stairs(t: Vector2i) -> void:
	_clear_path()
	busy = true
	var ex: Dictionary = map["exits"][t]
	if not await Story.can_use_exit(self, ex):
		busy = false
		return
	var f := RoomBuilder.flight(map, t)
	var n: int = f["n"]
	var go := func() -> void:
		busy = false
		GameState.main.goto_map(ex["to"], ex["spawn"], ex.get("face", Vector2i.ZERO), STAIR_FADE)
	if MapGen.get_t(map, t.x, t.y) == MapGen.STAIRS_UP:
		# to the bottom step (the fade starts there), and on up the flight
		_walk_stairs([tile_pos(player_pos), _on_flight(f, 0.0 if player_pos == t - f["up"] else 0.5), _on_flight(f, n - 0.5)], {1: go})
	else:
		# down onto the top step (the fade starts as you step down), and on down
		_walk_stairs([tile_pos(player_pos), _on_flight(f, n - 0.5), _on_flight(f, 0.5)], {0: go})


## The exterior's stair flights are the same mesh on street and roof.
func _spiral_origin() -> Vector3:
	if interior:
		return Vector3(map["w"] * 0.5, -SkyTower.ROOF_Y, map["h"] * 0.5)
	var b: Dictionary = map["spiral_building"]
	return Vector3(b["x"] + b["w"] * 0.5, _lift(b["door"]), b["y"] + b["d"] * 0.5)


func _spiral_exit(tile: Vector2i) -> Dictionary:
	var ex: Dictionary = map["exits"].get(tile, {})
	return ex if ex.get("spiral", false) else {}


func _spiral_points(leaving: bool) -> Array:
	var origin := _spiral_origin()
	var clip := SkyTower.stair_clip(interior)
	var points := clip.map(func(p: Vector3) -> Vector3: return origin + p)
	var landing := tile_pos(player_pos)
	if interior:
		points.append(landing)
	else:
		points.push_front(landing)
	if interior == leaving:
		points.reverse()
	return points


func _take_spiral(ex: Dictionary) -> void:
	_clear_path()
	busy = true
	if not await Story.can_use_exit(self, ex):
		busy = false
		return
	var points := _spiral_points(true)
	# Keep moving on the last few treads as the screen goes dark.
	var cut := points.size() - 4
	var go := func() -> void:
		busy = false
		GameState.main.goto_map(ex["to"], ex["spawn"], Vector2i.ZERO, SPIRAL_FADE)
	_walk_stairs(points, {cut: go}, true)


func begin_spiral_arrival() -> void:
	busy = true
	var done := func() -> void:
		facing = Vector2i.UP if interior else Vector2i.DOWN
		VPer.face(player, facing, true)
		busy = false
	_walk_stairs(_spiral_points(false), {}, true, done)


## Arriving at `p` from the other floor by a house's stairs (spawn key "from_above": at the foot of a flight; "entry":
## beside the top step of a stairwell): you come down the last of the flight and step off its foot, or up out of the
## stairwell onto the floor, as the room fades in (see _take_stairs).
func _arrive_by_stairs(key: String, p: Vector2i) -> void:
	for t in stair_ways:
		var flight_up := MapGen.get_t(map, t.x, t.y) == MapGen.STAIRS_UP
		if not p in stair_ways[t] or flight_up != (key == "from_above"):
			continue
		var f := RoomBuilder.flight(map, t)
		var n: int = f["n"]
		busy = true
		var done := func() -> void: busy = false
		if flight_up:
			_walk_stairs([_on_flight(f, n - 1.0), _on_flight(f, 0.0), tile_pos(p)], {2: done})
		else:
			_walk_stairs([_on_flight(f, n - 1.5), _on_flight(f, n - 0.5), tile_pos(p)], {2: done})
		return


## The point `s` tiles along a house's stairs (RoomBuilder.flight `f`), from the bottom end of their foot, on their
## treads: up from the floor on a flight, down below it in a stairwell (see RoomBuilder _flight and _well).
func _on_flight(f: Dictionary, s: float) -> Vector3:
	var foot: Vector2i = f["foot"]
	var up: Vector2i = f["up"]
	var n: int = f["n"]
	var tread := RoomBuilder.H / (n * 4.0)
	var at := Vector3(foot.x + 0.5, 0.0, foot.y + 0.5) + Vector3(up.x, 0, up.y) * (s - 0.5)
	if MapGen.get_t(map, foot.x, foot.y) == MapGen.STAIRS_UP:
		at.y = s * RoomBuilder.H / n + tread / 2.0 if s > 0.0 else 0.0
	else:
		at.y = -((n - s) * RoomBuilder.H / n + tread / 2.0)
	return at


## Starts a walk on the stairs through `points` (see _climb_on), doing on[i] as you reach point i.
func _walk_stairs(points: Array, on := {}, curve := false, done := Callable()) -> void:
	_climb = {"points": points, "i": 0, "on": on, "curve": curve, "done": done}
	player.position = points[0]


## A frame of a walk on the stairs: on through its points at STAIR_SPEED (counted across the ground, so the legs keep
## pace), turning to face each new way. It ends at the last point.
func _climb_on(delta: float) -> void:
	var pts: Array = _climb["points"]
	var left := delta * STAIR_SPEED
	anim_t += VPer.phase_for(left, STAIR_SPEED)
	_stride = move_toward(_stride, STAIR_SPEED, delta * 30.0)
	while true:
		var i: int = _climb["i"]
		var act = _climb["on"].get(i)
		if act != null:
			_climb["on"].erase(i)
			(act as Callable).call()
		if i >= pts.size() - 1:
			var done: Callable = _climb["done"]
			_climb = {}
			if done.is_valid():
				done.call()
			return
		var to: Vector3 = pts[i + 1] - player.position
		var flat := Vector2(to.x, to.z).length()
		var way := Vector2i(int(signf(to.x)) if absf(to.x) > 0.01 else 0, int(signf(to.z)) if absf(to.z) > 0.01 else 0)
		if _climb["curve"] and flat > 0.001:
			VPer.face_yaw(player, atan2(to.x, to.z), true)
		elif way != Vector2i.ZERO and way != facing:
			facing = way
			VPer.face(player, facing, true)
		if left < flat:
			player.position += to * (left / flat)
			return
		left -= flat
		player.position = pts[i + 1]
		_climb["i"] = i + 1


func _on_step_done() -> void:
	GameState.steps += 1
	_check_puzzle_solved()
	var under := MapGen.get_t(map, player_pos.x, player_pos.y)
	var wet_step := Shoreline.step_sound(map, player_pos)
	Sfx.play(wet_step if wet_step != "" else ("step_grass" if under in [MapGen.GRASS, MapGen.TALL, MapGen.FLOWERS, MapGen.SAND, MapGen.MIST] else "step_stone"), 0.12)
	if GameState.incense_steps > 0:
		GameState.incense_steps -= 1
		if GameState.incense_steps == 0:
			UI.toast("The incense wore off.", "pouch")
	if map.has("streamed_desert") and await DesertCrossing.on_step(self):
		return
	if map["exits"].has(player_pos):
		var ex: Dictionary = map["exits"][player_pos].duplicate()
		busy = true
		var ok: bool = await Story.can_use_exit(self, ex)
		busy = false
		if not ok:
			var back := player_pos - facing
			if _walkable(back):
				player_pos = back
				player.position = tile_pos(back)
				facing = -facing
				VPer.face(player, facing)
			return
		# (out past the open sand at the desert's rim: a longer fade, so the step through the edge is seen)
		GameState.main.goto_map(ex["to"], ex["spawn"], ex.get("face", Vector2i.ZERO), 0.7 if ex.get("desert_edge", false) else 0.25)
		return
	if map.get("sandstorm", false):
		# a step into the Dune Road's sandstorm is as far as you get
		_clear_path()
		busy = true
		await Story.sandstorm_stop(self)
		busy = false
		return
	if await _check_trainer_sight():
		return
	if await Story.field_guide_on_step(self):
		return


## A trainer who can see you (straight ahead, up to their sight, and to either side up to their "side_sight", 0 for
## most) comes over and battles. lessons_only: just the teachers (see spot_you). A teacher whose lesson needs another
## one first doesn't notice you yet. Nobody spots you mid-climb on a ladder: they wait until you step off it.
func _check_trainer_sight(lessons_only := false) -> bool:
	if GameState.party.is_empty():
		return false
	if _ladder_dir(player_pos) != Vector2i.ZERO:
		return false
	for p in npcs.keys():
		var n: Dictionary = npcs[p]
		if n.get("kind", "") != "trainer" or GameState.flag(n.get("flag", "")):
			continue
		if n.get("manual_only", false):
			continue
		if (lessons_only and not n.has("lesson")) or (n.has("needs") and not GameState.flag(String(n["needs"]))):
			continue
		var f: Vector2i = n.get("facing", Vector2i(0, 1))
		var side := int(n.get("side_sight", 0))
		var looks := [[f, int(n.get("sight", 4))], [Vector2i(f.y, -f.x), side], [Vector2i(-f.y, f.x), side]]
		for look in looks:
			var d: Vector2i = look[0]
			var i := _sight_reach(p, d, int(look[1]))
			if i == 0:
				continue
			# they stop you: a tapped walk ends here. Spotted from the side, they turn to you first.
			_clear_path()
			busy = true
			if d != f:
				n["facing"] = d
				var node: Node3D = n.get("node", null)
				if node != null and node.has_node("Body"):
					VPer.face(node, d)
			await _trainer_approach(n, p, i)
			busy = false
			return true
	return false


## How many tiles from p along d you stand (0 if you're not within `reach` of it, or a wall, cliff edge or someone
## else is in the way).
func _sight_reach(p: Vector2i, d: Vector2i, reach: int) -> int:
	for i in range(1, reach + 1):
		var q: Vector2i = p + d * i
		# nobody looks past a cliff's edge (they couldn't come over to you)
		if not Elev.joined(map, q - d, q):
			return 0
		if q == player_pos:
			return i
		if not MapGen.walkable(MapGen.get_t(map, q.x, q.y)) or npcs.has(q):
			return 0
	return 0


## The teachers don't wait for you to take a step: arriving on a map (Youngster Kit as you come through his door, the
## Bellerive arena's Coach Rory at its entrance), or after another teacher's lesson, automatic teachers who can see
## you come over. Manual teachers stay at their posts.
## Other trainers only notice you once you walk into their sight.
func spot_you() -> void:
	if frozen or player == null or (GameState.main != null and GameState.main.in_battle):
		return
	await _check_trainer_sight(true)


func _trainer_approach(n: Dictionary, p: Vector2i, dist: int) -> void:
	var mark: Label3D = n.get("mark", null)
	if mark:
		mark.visible = true
	Sfx.play("encounter")
	await get_tree().create_timer(0.6).timeout
	if mark:
		mark.visible = false
	var f: Vector2i = n["facing"]
	var node: Node3D = n["node"]
	var cur := p
	node.set_meta("posed", true)
	# a jog: a tile every 0.22 s, the legs keeping pace
	var per_tile := VPer.phase_for(1.0, 1.0 / 0.22)
	for i in dist - 1:
		var nxt := cur + f
		var tw := create_tween()
		tw.tween_property(node, "position", tile_pos(nxt), 0.22)
		if node.has_node("Body"):
			tw.parallel().tween_method(func(ph: float): VPer.animate(node, ph, 1.0 / 0.22), i * per_tile, (i + 1) * per_tile, 0.22)
		await tw.finished
		cur = nxt
	node.remove_meta("posed")
	if node.has_node("Body"):
		VPer.animate(node, 0.0, 0.0)
	npcs.erase(p)
	npcs[cur] = n
	n["pos"] = cur
	facing = -f
	VPer.face(player, facing)
	await Story.talk(self, n)


func _interact() -> void:
	# (standing on a spell mark that draws nothing, like the lake's rock shelf: its square is cast from on the spot)
	var on_mark: Dictionary = npcs.get(player_pos, {})
	if not on_mark.is_empty() and on_mark.get("walk_over", false):
		busy = true
		_clear_path()
		await _talk(on_mark)
		busy = false
		return
	if weapon_obstacles != null:
		var fixture: Dictionary = weapon_obstacles.from_facing()
		if not fixture.is_empty():
			busy = true
			_clear_path()
			await weapon_obstacles.use(fixture)
			busy = false
			return
	var t := _facing_tile()
	var spiral: Dictionary = _spiral_exit(t)
	if not spiral.is_empty() and player_pos == spiral["approach"]:
		_take_spiral(spiral)
		return
	if _locked_exit(t) and Elev.joined(map, player_pos, t):
		await _try_locked_door(t)
		return
	# (the spa's sign hangs on the platform's railing, read from the floor below it as well as from the platform)
	var hung: bool = interior and map.get("furniture", {}).get(t, "") == "hot_tub_sign"
	if hung:
		busy = true
		await Places.prop(MapGen.get_t(map, t.x, t.y), map, self, t)
		busy = false
		return
	# nothing up or down a cliff is in reach (but you can cast a line down into the water, and take a boat that floats at
	# the water's surface from the bank or step beside it)
	if not Elev.joined(map, player_pos, t) and MapGen.get_t(map, t.x, t.y) != MapGen.WATER and not _floats(t):
		return
	t = npc_footprints.get(t, t)
	var wb = _beast_at(t)
	if wb != null:
		_bump_wild(wb)
		return
	if ducks.has(t):
		# a duck only ever quacks: each press the next note up the scale, so pressing on makes it sing
		var duck: Node3D = ducks[t]
		duck.face(Vector3(player_pos.x - t.x, 0, player_pos.y - t.y))
		duck.quack()
		return
	busy = true
	if room_walls != null and room_walls.shelf_doors.has(t):
		_clear_path()
		await room_walls.shelf_doors[t].use(self)
	elif npcs.has(t):
		var n: Dictionary = npcs[t]
		_face_npc(n, -facing, true)
		await _talk(n)
	elif not _well_at(t).is_empty():
		await _enter_building(_well_at(t))
	elif doors.has(t):
		await _enter_building(doors[t])
	elif items.has(t):
		await _pickup(items[t])
	elif shards.has(t):
		_pickup_shard(shards[t])
	elif map.get("obstacles", {}).has(t):
		await Story.field_move(self, map["obstacles"][t])
	elif map.get("counter_phone", Vector2i(-1, -1)) == t:
		await Phone.call_home(self)
	elif _counter_like(t) and _across_counter(t) != Vector2i(-999, -999):
		var n2: Dictionary = npcs[_across_counter(t)]
		_face_npc(n2, -facing, true)
		await _talk(n2)
	elif map["signs"].has(t):
		await UI.say([map["signs"][t]])
	elif map.get("payphone", Vector2i(-1, -1)) == t:
		await Phone.call_home(self, Phone.FEE)
	elif MapGen.get_t(map, t.x, t.y) == MapGen.STATUE:
		var race: int = map["statue"]["race"]
		var lines := ["A %s statue of %s, guardian of %s." % [WorldDB.statue_metal(map_id), RaceDB.race_name(race), map["name"]],
			WorldDB.TOWNS.get(map_id, {}).get("blurb", "")]
		var mv: String = WorldDB.TOWNS.get(map_id, {}).get("signature", "")
		if mv != "":
			var kin := RaceDB.race_name(RaceDB.first_form(race))
			lines.append("The plaque reads: \"Our own %s, who roams the town, knows %s: the mightiest %s move its kind can ever know.\"" % [RaceDB.race_name(race), MoveDB.get_move(mv)["name"], MoveDB.get_move(mv)["el"]])
			lines.append("\"It will teach it to any %s (or one grown from one) of Lv %d or more, and only those, and only here. Bring yours to meet it!\"" % [kin, MoveDB.SIGNATURE_LEVEL])
		await UI.say(lines)
	elif interior and MapGen.get_t(map, t.x, t.y) in PROP_CODES:
		await Places.prop(MapGen.get_t(map, t.x, t.y), map, self, t)
	elif map.get("fall_spots", {}).has(t) and MapGen.get_t(map, t.x, t.y) == MapGen.WATER:
		await UI.say(["The path has sunk under the water here, with the fall pouring in over it."])
	elif map.get("basins", {}).has(t):
		pass
	elif MapGen.get_t(map, t.x, t.y) == MapGen.WATER:
		await Fishing.cast(self, t)
	busy = false


## Jared's kind of company: a few ducks floating by the banks of freshwater roads (Shoreline.duck_spots).
func _place_ducks(pads: Array) -> void:
	ducks.clear()
	for p in Shoreline.duck_spots(map, pads):
		var duck: Node3D = preload("res://scripts/gfx/duck.gd").new()
		duck.floating = true
		duck.wander = true
		duck.size = 1.6
		duck.position = Vector3(p.x + 0.5, Elev.surface(map, p) + Shoreline.WATER_Y, p.y + 0.5)
		duck.rotation.y = float(posmod(p.x * 7 + p.y * 13, 12)) * TAU / 12.0
		add_child(duck)
		ducks[p] = duck


# ---------------------------------------------------------------- fishing (see fishing.gd)
## The rippling water where fish bite best: over each spot's 4-tile-square patch, a scatter of ripples of different
## sizes, each three rings spreading out one after another, out of step with the others.
func _build_ripples() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 1, 1, 0.7)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.34
	torus.outer_radius = 0.4
	torus.rings = 24
	torus.ring_segments = 4
	torus.material = m
	var rng := RandomNumberGenerator.new()
	rng.seed = map_id.hash() + 41
	var n := MapLoader.FISH_AREA
	for p in map.get("fish_spots", {}):
		var c: Vector2i = p
		# the patch's corner and far corner, in the world
		var lo := Vector2(c.x - 1, c.y - 1)
		for e in 7:
			var at := lo + Vector2(rng.randf_range(0.4, n - 0.4), rng.randf_range(0.4, n - 0.4))
			var q := Vector2i(floori(at.x), floori(at.y))
			# only over water (the patch can run past the map's edge, where the sea carries on)
			var inside: bool = q.x >= 0 and q.y >= 0 and q.x < map["w"] and q.y < map["h"]
			if inside and MapGen.get_t(map, q.x, q.y) != MapGen.WATER:
				continue
			var rings := []
			for k in 3:
				var mi := MeshInstance3D.new()
				mi.mesh = torus
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.position = Vector3(at.x, _lift(q) - 0.1, at.y)
				add_child(mi)
				rings.append(mi)
			ripples.append([rings, rng.randf(), rng.randf_range(0.55, 1.7)])


## How deep each boat model sits below the water, in tiles. The rowboats have no deck: any deeper and the sea would
## show inside them, over their floor boards, so they float right on top.
const BOAT_DEPTH := {"ferry": 0.2}
## how far a boat rises and falls on the swell (little: a rowboat dipping any lower would take on water)
const BOAT_BOB := 0.03


## Boats moored in the water (map "boats": x, z, yaw, model, length), rocking gently.
func _build_boats() -> void:
	for bt in map.get("boats", []):
		var name := String(bt[3])
		# Bellerive's own (harbor_boats.gd), or one of the PSX pack's
		var own := HarborBoats.has(name)
		var mi := MeshInstance3D.new()
		mi.mesh = HarborBoats.mesh(name) if own else VA.mesh(name)
		var bb := mi.mesh.get_aabb() if own else VA.aabb(name)
		var s := float(bt[4]) / maxf(0.01, maxf(bb.size.x, bb.size.z))
		mi.scale = Vector3(s, s, s)
		var holder := Node3D.new()
		# on the water's surface (terrain_mesh.gd _liquid)
		var at := Vector2i(floori(float(bt[0])), floori(float(bt[1])))
		var beached := map.has("beached_hull")
		holder.name = "Boat"
		holder.position = Vector3(float(bt[0]), _lift(at) - (0.0 if beached else 0.12), float(bt[1]))
		holder.rotation.y = deg_to_rad(float(bt[2]))
		# (the harbour's own boats are drawn with their waterline at 0)
		mi.position.y = 0.0 if own else -float(BOAT_DEPTH.get(name, 0.0)) - bb.position.y * s
		holder.add_child(mi)
		add_child(holder)
		boat_nodes.append(holder)
		if not beached:
			bobbers.append([holder, holder.position.y, 1.3 + float(bt[0]) * 0.01, BOAT_BOB])


## The fishing line cast into water tile `t`: a red-and-white float bobbing there, and the line out to it from your
## rod. Free it once you're done.
func fishing_line(t: Vector2i) -> Node3D:
	VPer.face(player, t - player_pos)
	var holder := Node3D.new()
	add_child(holder)
	var fl := Node3D.new()
	fl.name = "Float"
	var top := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	var red := StandardMaterial3D.new()
	red.albedo_color = Color("#e03030")
	sm.material = red
	top.mesh = sm
	top.position.y = 0.05
	fl.add_child(top)
	var low := MeshInstance3D.new()
	var sm2 := SphereMesh.new()
	sm2.radius = 0.08
	sm2.height = 0.12
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("#f4f0e8")
	sm2.material = white
	low.mesh = sm2
	low.position.y = -0.03
	fl.add_child(low)
	fl.position = tile_pos(t) + Vector3(0, -0.08, 0)
	holder.add_child(fl)
	bobbers.append([fl, fl.position.y, 3.0])
	# the rod in your hands, cast out over the water; the line runs from its tip down to the float (see _aim_line)
	VPer.set_ready(player, "rod")
	VPer.set_action(player, "cast")
	var line := _rod_mesh(Vector3.ZERO, Vector3.UP, 0.008, Color("#e8e8e8"))
	line.name = "Line"
	line.visible = false
	holder.add_child(line)
	holder.set_meta("float", fl)
	fishing = holder
	return holder


## Done fishing: the line comes in and the rod is put away.
func reel_in(holder: Node3D) -> void:
	if fishing == holder:
		fishing = null
	if is_instance_valid(holder):
		holder.queue_free()
	VPer.set_ready(player, "")


## The fishing line now: a slight sag from the rod's tip to the float, which bobs and dips under it.
func _aim_line() -> void:
	if not is_instance_valid(fishing):
		fishing = null
		return
	var line := fishing.get_node_or_null("Line") as MeshInstance3D
	var fl: Node3D = fishing.get_meta("float")
	var tip = VPer.rod_tip(player)
	if line == null or tip == null or not is_instance_valid(fl):
		if line != null:
			line.visible = false
		return
	_string_line(line, tip, fl.global_position + Vector3(0, 0.1, 0))


## The lines of the people fishing, near enough to see: from each one's rod tip down into the water ahead of them.
func _aim_npc_lines() -> void:
	for node in rod_lines.duplicate():
		if not is_instance_valid(node):
			rod_lines.erase(node)
			continue
		if not node.is_visible_in_tree() or node.position.distance_squared_to(player.position) >= 300.0:
			continue
		var line := node.get_node_or_null("Line") as MeshInstance3D
		var tip = VPer.rod_tip(node)
		if line == null or tip == null:
			continue
		_string_line(line, tip, (node.get_node("Body") as Node3D).to_global(Vector3(0, -0.1, 2.1)))


## Stretches a thin line made by _rod_mesh(Vector3.ZERO, Vector3.UP, ...) from `a` to `b` (world space).
func _string_line(line: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var span := a.distance_to(b)
	if span < 0.01:
		return
	var up := (b - a) / span
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	line.global_transform = Transform3D(Basis(side, up * span, side.cross(up)), (a + b) / 2.0)
	line.visible = true


## Something nibbles: the float bobs under.
func dip_line(holder: Node3D) -> void:
	if not is_instance_valid(holder):
		return
	var fl := holder.get_node_or_null("Float") as Node3D
	if fl == null:
		return
	for b in bobbers:
		if b[0] == fl:
			bobbers.erase(b)
			break
	var tw := create_tween().set_loops(4)
	var water := fl.position.y + 0.08
	tw.tween_property(fl, "position:y", water - 0.3, 0.12)
	tw.tween_property(fl, "position:y", water - 0.12, 0.18)


## The rod in your hands moves with the fight: "strike" as you hook it, "reel" with each turn of the reel.
func rod_action(kind: String) -> void:
	VPer.set_action(player, kind)


## A thin pole from `a` to `b` (a fishing rod, or its line).
func _rod_mesh(a: Vector3, b: Vector3, r := 0.025, col := Color("#6a4a2a")) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r * 0.6
	cyl.bottom_radius = r
	cyl.height = a.distance_to(b)
	cyl.radial_segments = 6
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	cyl.material = m
	mi.mesh = cyl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(side, up, side.cross(up)).orthonormalized(), (a + b) / 2.0)
	return mi


func _facing_tile() -> Vector2i:
	return player_pos + facing


## The person standing behind a counter tile: straight across, or one step to either side.
func _across_counter(t: Vector2i) -> Vector2i:
	var f := t - player_pos
	if f.x != 0 and f.y != 0:
		return Vector2i(-999, -999)
	var side := Vector2i(f.y, f.x)
	for q in [t + f, t + f + side, t + f - side]:
		if npcs.has(q):
			return q
	return Vector2i(-999, -999)


func _counter_like(t: Vector2i) -> bool:
	# (Rosa is spoken to across her desk)
	return MapGen.get_t(map, t.x, t.y) in [MapGen.COUNTER, MapGen.CRYSTAL, MapGen.TABLE] or map.get("furniture", {}).get(t, "") == "cash_desk"


func _enter_building(b: Dictionary) -> void:
	var was_busy := busy
	busy = true
	if Places.door_locked(b):
		await Places.knock(b, self)
		busy = was_busy
		return
	if not await Story.can_enter(self, b):
		busy = was_busy
		return
	if b.get("exterior_spiral", false):
		_clear_path()
		var origin := _spiral_origin()
		_walk_stairs([player.position, origin + Vector3(0, SkyTower.QUAY, 2.10),
			origin + Vector3(0, SkyTower.QUAY, SkyTower.ENTRY_Z + 0.15)])
		while not _climb.is_empty():
			await get_tree().process_frame
	elif biome.get("style", "") == "roundwood":
		_clear_path()
		var stairs: Array = load("res://scripts/gfx/island_buildings.gd").hut_stairs(b, _lift(b["door"]))
		stairs[0] = player.position
		_walk_stairs(stairs)
		while not _climb.is_empty():
			await get_tree().process_frame
	busy = was_busy
	GameState.facing = Vector2i(0, -1)
	GameState.main.goto_map(b["interior"], "entry")


## A stable source for someone speaking through a closed door. Match fitted exteriors to their actual leaf;
## stage-room doors share RoomBuilder's height. Markers belong to the world and are reused between knocks.
func door_speaker(tile: Vector2i) -> Node3D:
	if _door_speakers.has(tile):
		return _door_speakers[tile]
	var source := Node3D.new()
	source.name = "DoorVoice_%d_%d" % [tile.x, tile.y]
	source.position = tile_pos(tile)
	var height := RoomBuilder.DOOR_H if interior else 2.3
	if doors.has(tile):
		var b: Dictionary = doors[tile]
		var plan: Dictionary = b.get("cove_plan", b.get("house_plan", {}))
		if not plan.is_empty():
			var centre: Vector3 = plan["door_at"]
			height = plan["door_size"].y
			source.position = Vector3(float(b["x"]) + float(b["w"]) / 2.0, _lift(tile), float(b["y"]) + float(b["d"]) / 2.0) + centre - Vector3(0, height / 2.0, 0)
		else:
			source.position.z += 0.45
	source.set_meta("speech_bounds", AABB(Vector3(-0.45, 0, 0), Vector3(0.9, height, 0)))
	add_child(source)
	_door_speakers[tile] = source
	return source


## Talking with someone (Story.talk): they gesture as they speak (see VPer.set_talking), then stop.
## Named world dialogue attaches to people; through-door replies explicitly use door_speaker().
func speaker_node(speaker: String) -> Node3D:
	if speaker == "":
		return null
	for npc in npcs.values():
		var node: Node3D = npc.get("node", null)
		var matches := String(npc.get("name", "")) == speaker
		if npc.get("kind", "") == "keeper":
			matches = matches or speaker in Places.keeper_names(npc["building"])
		if matches and is_instance_valid(node) and (node.has_meta("skeleton") or node.has_meta("speech_bounds")):
			return node
		if matches and node is TrainerCell:
			return node.person
	return null


func _talk(n: Dictionary) -> void:
	var node: Node3D = n.get("node", null)
	var person: bool = node != null and node.has_meta("skeleton")
	if person:
		VPer.set_talking(node, true)
	# a menu they open (a shop's, a Beast Center's...) is shot over your shoulder at them
	var subject: Node3D = node.person if node is TrainerCell else node
	shot_subject = subject if is_instance_valid(subject) else null
	shot_phone = false
	await Story.talk(self, n)
	if shot_subject == subject:
		shot_subject = null
	if person and is_instance_valid(node):
		VPer.set_talking(node, false)


## How tall the chairs people sit on at tables are (to the top of the back): the KayKit chair at its room size.
const CHAIR_H := 0.86
## The seat's height, for that size of chair (kk_chair_A's seat is about 0.4 of the way up).
const CHAIR_SEAT := 0.34


## Sits a person down on a chair (one put under them), facing `facing`: someone at a table, the chair's back away
## from it.
static func seat(node: Node3D, facing: Vector2i) -> void:
	var mesh := RoomBuilder.piece("kk_chair_A")
	if mesh != null:
		var bb := mesh.get_aabb()
		var s := CHAIR_H / maxf(0.01, bb.size.y)
		var chair := MeshInstance3D.new()
		chair.name = "Chair"
		chair.mesh = mesh
		var c := Vector3(bb.position.x + bb.size.x / 2.0, bb.position.y, bb.position.z + bb.size.z / 2.0) * s
		var yaw := atan2(float(facing.x), float(facing.y))
		chair.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), -c.rotated(Vector3.UP, yaw))
		RoomBuilder.tint_fabric(chair, Color(RoomBuilder.CLOTH[absi(hash(String(node.name))) % RoomBuilder.CLOTH.size()]))
		node.add_child(chair)
	VPer.face(node, facing)
	VPer.set_pose(node, "sit", CHAIR_SEAT, true)


## Sits a person down on a floor cushion (a pouf under them), facing `facing`: someone on a raised platform. Without
## the cushion they sit on the bare floor (the Rubywave Five beside their bedrolls).
static func floor_seat(node: Node3D, facing: Vector2i, cushion := true) -> void:
	var mesh := RoomBuilder.piece("home/pouf") if cushion else null
	if mesh != null:
		var pouf := MeshInstance3D.new()
		pouf.name = "Cushion"
		pouf.mesh = mesh
		pouf.scale = Vector3(1.0, 0.5, 1.0)
		var made := load("res://scripts/gfx/home_decor.gd").make("pouf", "rose_moss") as MeshInstance3D
		if made != null:
			pouf.set_surface_override_material(0, made.get_surface_override_material(0))
			made.free()
		node.add_child(pouf)
	VPer.face(node, facing)
	VPer.set_pose(node, "sit", 0.16, true)


func _face_npc(n: Dictionary, f: Vector2i, smooth := false) -> void:
	var node: Node3D = n.get("node", null)
	if node == null or not node.has_node("Body") or n.get("fixed_facing", false):
		return
	# someone sitting at a table stays turned to it
	if VPer.pose_of(node) == "sit":
		return
	# someone lying back on a beach chaise stays lying on it (turning a rig laid flat swings it off the chair)
	if n.get("recline", false):
		return
	# a runner on a treadmill keeps running toward its console
	if n.get("treadmill", false):
		return
	# the nearer of the four ways
	n["facing"] = _four_way(f)
	VPer.face(node, n["facing"], smooth)


## An item lying about in a chest: its lid swings open, then the item goes into the bag, with its sound and its name
## in the top bar (no dialogue, so you walk on). The emptied chest stays, open.
func _pickup(it: Dictionary) -> void:
	var incoming: String = it["item"]
	var quantity := int(it.get("count", 1))
	var chest: bool = it.get("node") is Node3D and (it["node"] as Node3D).has_node("Lid")
	# the chest's sound rings out as the lid swings, not after it lands
	var sound := "item"
	if chest and not is_equal_approx((it["node"] as Node3D).get_node("Lid").rotation.x, TempleProps.LID_OPEN):
		Sfx.play(sound)
		sound = ""
		await TempleProps.open_chest(it["node"])
	if GameState.item_room(incoming) < quantity:
		if not await UI.ask("Your bag is full. Swap a stack for %s?" % ItemDB.item_name(incoming)):
			return
		var stacks := []
		var choices := []
		for id in GameState.inventory:
			if GameState.bag_exempt(id):
				continue
			var count: int = GameState.item_count(id)
			while count > 0:
				var amount := mini(count, GameState.ITEM_STACK_SIZE)
				stacks.append({"id": id, "count": amount})
				choices.append("Leave %s x%d" % [ItemDB.item_name(id), amount])
				count -= amount
		var c: int = await UI.choose("Swap out a stack", choices)
		if c < 0:
			return
		var swap: Dictionary = stacks[c]
		if not await UI.ask("Leave %s x%d here for %s?" % [ItemDB.item_name(swap["id"]), swap["count"], ItemDB.item_name(incoming)]):
			return
		GameState.remove_item(swap["id"], int(swap["count"]))
		GameState.add_item(incoming, quantity)
		GameState.set_flag(it["flag"])
		GameState.flags["bag_swap:" + String(it["flag"])] = {"item": swap["id"], "count": swap["count"]}
		it["item"] = swap["id"]
		it["count"] = swap["count"]
		UI.pickup(incoming, quantity, sound)
		return
	GameState.add_item(incoming, quantity)
	GameState.set_flag(it["flag"])
	GameState.flags.erase("bag_swap:" + String(it["flag"]))
	var node: Node3D = it["node"]
	if chest:
		opened_chests[it["pos"]] = node
	else:
		node.queue_free()
	items.erase(it["pos"])
	UI.pickup(incoming, quantity, sound)


func _pickup_shard(sh: Dictionary) -> void:
	GameState.set_flag(sh["flag"])
	GameState.shards += 1
	var node: Node3D = sh["node"]
	node.queue_free()
	shards.erase(sh["pos"])
	Sfx.play("shard")
	UI.top_bar.post("Crystal Shard", UI.Glyphs.tex("shard"), {"key": "shard", "sub": ("%d in your bag. Five buy a shield upgrade at Sparkwire Electronics in Bellerive." % GameState.shards) if GameState.shards < 5
		else "Enough for a shield upgrade at Sparkwire Electronics in Bellerive!"})


func _open_menu() -> void:
	if map.get("room_key", "") == "home_bed" and not GameState.flag("has_journal"):
		UI.toast("Your journal is by the bedroom door.")
		return
	busy = true
	GameState.pos = player_pos
	GameState.facing = facing
	await Menus.pause_menu(self)
	busy = false


func _animate_npcs(delta: float) -> void:
	var arrived := []
	for p in npcs:
		var n: Dictionary = npcs[p]
		var node: Node3D = n.get("node", null)
		if node == null:
			continue
		# (a guardian resting in its nest lies still: no bob)
		if (n.get("beast_genes", null) != null or n.has("robot_body")) and not n.get("nest", false):
			var m: Node3D = node.get_node_or_null("Model")
			if m is BeastRig:
				# (a new beast bobs on its own, while it's near enough to see)
				m.set_process(node.position.distance_squared_to(player.position) < 300.0)
			elif m:
				m.position.y = absf(sin(_time * 2.6 + p.x)) * 0.06
		if n.get("swim", false):
			n["phase"] = float(n.get("phase", 0.0)) + delta * 1.2
			node.position.y = tile_pos(p).y + float(n["visual_offset"].y) + sin(float(n["phase"])) * 0.035
			VPer.animate(node, float(n["phase"]), 0.12)
			continue
		if n.get("treadmill", false):
			n["phase"] = float(n.get("phase", 0.0)) + VPer.phase_for(delta * 3.2, 3.2)
			VPer.animate(node, n["phase"], 3.2)
			continue
		if n.has("walking"):
			# a step across the room, legs and arms swinging
			var wk: Dictionary = n["walking"]
			wk["t"] = minf(1.0, float(wk["t"]) + delta / (ROAM_STEP * float(wk.get("length", 1.0))))
			node.position = (wk["from"] as Vector3).lerp(wk["to"], wk["t"])
			# a stroll, the legs keeping pace with the ground from one tile to the next
			n["phase"] = float(n.get("phase", 0.0)) + VPer.phase_for(delta / ROAM_STEP, 1.0 / ROAM_STEP)
			n["gait"] = move_toward(float(n.get("gait", 0.0)), 1.0 / ROAM_STEP, delta * 12.0)
			VPer.animate(node, n["phase"], n["gait"])
			if float(wk["t"]) >= 1.0:
				arrived.append(n)
		elif not node.has_meta("posed") and node.position.distance_squared_to(player.position) < 300.0:
			# standing about (near enough to see): settling from a walk, then breathing, shifting weight, looking round
			n["gait"] = move_toward(float(n.get("gait", 0.0)), 0.0, delta * 8.0)
			VPer.animate(node, float(n.get("phase", 0.0)), n["gait"])
	for n in arrived:
		n.erase("walking")
		if n.get("ground_shadow") != null:
			_lay_ground_shadow(n["ground_shadow"])
		if (n["node"] as Node3D).position.distance_squared_to(player.position) >= 300.0:
			n["gait"] = 0.0
			VPer.animate(n["node"], 0.0, 0.0)
	if not busy and not frozen and not UI.busy():
		_roam(delta)
	if busy:
		return
	if randf() < delta * 0.6:
		var keys := npcs.keys()
		if keys.is_empty():
			return
		var n2: Dictionary = npcs[keys[randi() % keys.size()]]
		if n2.get("wander", false):
			var dirs := [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]
			if interior:
				# indoors people glance around the room, never at a wall or the corner behind them
				var p2: Vector2i = n2["pos"]
				var to := Vector2(map["w"] - 1, map["h"] - 1) / 2.0 - Vector2(p2)
				dirs = dirs.filter(func(d): return not MapLoader.faces_wall(map, p2, d) and Vector2(d).dot(to) >= -0.01)
			if not dirs.is_empty():
				_face_npc(n2, dirs[randi() % dirs.size()])


## Visitors in a room (n["roam"]) walk about it: every few seconds one takes a step to a free floor tile near where it
## started. Never into a doorway, onto the mat by the door, onto the stairs, next to something you use (a counter, a
## machine, a shelf) or another person, nor onto or next to the player, so nobody stands in your way for long.
const ROAM_STEP := 0.6
const ROAM_LEASH := 4
const ROAM_FLOORS := [MapGen.IFLOOR, MapGen.ITILE, MapGen.RUG]


func _roam(delta: float) -> void:
	for p in npcs.keys():
		var n: Dictionary = npcs[p]
		if not n.get("roam", false) or n.has("walking") or n.get("node", null) == null:
			continue
		n["roam_t"] = float(n.get("roam_t", randf_range(1.0, 4.0))) - delta
		if float(n["roam_t"]) > 0.0:
			continue
		n["roam_t"] = randf_range(2.0, 5.0)
		var dirs := FOUR_WAYS.duplicate()
		if diagonal_movement:
			dirs.append_array(DIAGONALS)
		dirs.shuffle()
		for d in dirs:
			var t: Vector2i = p + d
			if _roam_free(t, p, n):
				# Reserve immediately: two visitors must never pick the same destination.
				npcs.erase(p)
				npcs[t] = n
				n["pos"] = t
				_face_npc(n, d, true)
				n["walking"] = {"from": tile_pos(p), "to": tile_pos(t), "tile_from": p, "t": 0.0, "length": Vector2(d).length()}
				break


## Keep both ends occupied until a strolling person has finished their step.
func _npc_departing(t: Vector2i) -> bool:
	for n in npcs.values():
		if n.has("walking") and n["walking"].get("tile_from", Vector2i(-999, -999)) == t:
			return true
	return false


## The four ways anyone can step: everyone walks the grid, one whole tile at a time.
const FOUR_WAYS := [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]
const DIAGONALS := [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]


## The nearer of the four ways to `d` (down for none).
static func _four_way(d: Vector2i) -> Vector2i:
	if d == Vector2i.ZERO:
		return Vector2i(0, 1)
	return Vector2i(signi(d.x), 0) if absi(d.x) > absi(d.y) else Vector2i(0, signi(d.y))


func _roam_free(t: Vector2i, from: Vector2i, n: Dictionary, check_step := true) -> bool:
	if diagonal_movement and check_step:
		if not _walker_can_step(from, t, func(p: Vector2i) -> bool: return _roam_free(p, from, n, false)):
			return false
	if not MapGen.get_t(map, t.x, t.y) in ROAM_FLOORS or map["exits"].has(t):
		return false
	var home: Vector2i = n.get("home", from)
	if absi(t.x - home.x) + absi(t.y - home.y) > ROAM_LEASH:
		return false
	if not _walkable(t) or t == player_pos or (check_step and not diagonal_movement and not Elev.joined(map, from, t)):
		return false
	if moving and tile_pos(t).distance_squared_to(move_from) < 0.01:
		return false
	if map.get("spawns", {}).values().has(t):
		return false
	for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
		var q: Vector2i = t + d
		if q == player_pos or (npcs.has(q) and q != from):
			return false
		if map["exits"].has(q) or doors.has(q) or stair_ways.has(q) or MapGen.get_t(map, q.x, q.y) == MapGen.LOCKED:
			return false
		if MapGen.get_t(map, q.x, q.y) in PROP_CODES and MapGen.get_t(map, q.x, q.y) != MapGen.FURN:
			return false
	# All free neighbours must still connect around the person. A visitor may
	# stroll across an open floor, but may never occupy a corridor's only route.
	var neighbours: Array[Vector2i] = []
	for d in FOUR_WAYS:
		var q: Vector2i = t + d
		if _walkable(q) and Elev.joined(map, t, q):
			neighbours.append(q)
	if neighbours.size() < 2:
		return false
	var seen := {neighbours[0]: true}
	var pending := [neighbours[0]]
	var index := 0
	while index < pending.size():
		var p: Vector2i = pending[index]
		index += 1
		for d in FOUR_WAYS:
			var q: Vector2i = p + d
			if q != t and not seen.has(q) and _can_step(p, q):
				seen[q] = true
				pending.append(q)
	for q in neighbours:
		if not seen.has(q):
			return false
	return true


## Someone standing in the way walks off it, tile by tile along `path` (their last tile is where they then stay),
## at a stroll, and turns to `face` there; whatever they blocked is free to walk on from then. `through_player`
## lets them go by the hero's own tile, for someone leaving with the hero stood in the lane they leave by.
func walk_npc_aside(n: Dictionary, path: Array, face: Vector2i, through_player := false) -> void:
	var node: Node3D = n.get("node", null)
	if diagonal_movement:
		var previous: Vector2i = n["pos"]
		var free := func(p: Vector2i) -> bool:
			return (through_player or p != player_pos) and (p == n["pos"] or p in n.get("blocks", []) or _walkable(p))
		for t: Vector2i in path:
			if not _walker_can_step(previous, t, free):
				return
			previous = t
	for occupied in n.get("blocks", []):
		npc_footprints.erase(occupied)
	n.erase("blocks")
	n.erase("blocking")
	npcs.erase(n["pos"])
	if node != null and not path.is_empty():
		node.set_meta("posed", true)
		var step := 0.32
		var per_tile := VPer.phase_for(1.0, 1.0 / step)
		var i := 0
		var phase := 0.0
		var at: Vector3 = node.position
		for t in path:
			var to: Vector3 = tile_pos(t)
			var d := Vector3(to.x - at.x, 0, to.z - at.z)
			if node.has_node("Body") and d.length() > 0.01:
				VPer.face(node, _four_way(Vector2i(roundi(signf(d.x)), roundi(signf(d.z)))), true)
			var tw := create_tween()
			tw.tween_property(node, "position", to, step * maxf(d.length(), 0.5))
			if node.has_node("Body"):
				var phase_end := phase + per_tile * d.length() if diagonal_movement else (i + 1) * per_tile
				tw.parallel().tween_method(func(ph: float): VPer.animate(node, ph, 1.0 / step), phase if diagonal_movement else i * per_tile, phase_end, step * maxf(d.length(), 0.5))
				phase = phase_end
			await tw.finished
			at = to
			i += 1
		node.remove_meta("posed")
		if node.has_node("Body"):
			VPer.animate(node, 0.0, 0.0)
	var end: Vector2i = path.back() if not path.is_empty() else n["pos"]
	n["pos"] = end
	n["home"] = end
	n.erase("visual_offset")
	npcs[end] = n
	if n.get("ground_shadow", null) != null:
		_lay_ground_shadow(n["ground_shadow"])
	_face_npc(n, face, true)


## Someone gone from the map. With `fade` they shrink away where they stand, which suits what appears out of
## nowhere; anyone leaving on their feet is walked off first and then `fade` false, so nobody shrinks in the street.
func remove_npc(n: Dictionary, fade := true) -> void:
	for occupied in n.get("blocks", []):
		npc_footprints.erase(occupied)
	var node: Node3D = n.get("node", null)
	if node:
		if not fade:
			node.queue_free()
		else:
			var tw := create_tween()
			tw.tween_property(node, "scale", Vector3(0.05, 0.05, 0.05), 0.4)
			tw.tween_callback(node.queue_free)
	npcs.erase(n["pos"])


## The crystal over a person with news: a cut gem, four long facets tapering down to a point under a short crown,
## warm gold, a little see-through, glowing softly.
static var _crystal_mesh: ArrayMesh


static func _story_crystal() -> ArrayMesh:
	if _crystal_mesh != null:
		return _crystal_mesh
	var ring := []
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0
		ring.append(Vector3(cos(a) * 0.15, 0.0, sin(a) * 0.15))
	var crown := Vector3(0, 0.09, 0)
	var tip := Vector3(0, -0.36, 0)
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	for i in 4:
		var r0: Vector3 = ring[i]
		var r1: Vector3 = ring[(i + 1) % 4]
		# each face flat-shaded, wound to face outwards; the lower facets a shade deeper than the crown
		for tri in [[crown, r1, r0, Color(1.0, 0.96, 0.7)], [tip, r0, r1, Color(0.82, 0.58, 0.16) if i % 2 == 0 else Color(1.0, 0.8, 0.32)]]:
			var p0: Vector3 = tri[0]
			var p1: Vector3 = tri[1]
			var p2: Vector3 = tri[2]
			var nrm := (p1 - p0).cross(p2 - p0).normalized()
			if nrm.dot((p0 + p1 + p2) / 3.0) < 0.0:
				var t := p1
				p1 = p2
				p2 = t
				nrm = -nrm
			for v in [p0, p1, p2]:
				vs.append(v)
				ns.append(nrm)
				cs.append(tri[3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vs
	arrays[Mesh.ARRAY_NORMAL] = ns
	arrays[Mesh.ARRAY_COLOR] = cs
	_crystal_mesh = ArrayMesh.new()
	_crystal_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1.0, 0.9, 0.55, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic = 0.3
	m.roughness = 0.15
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	m.emission_enabled = true
	m.emission = Color("#ffcf4a")
	m.emission_energy_multiplier = 0.45
	m.rim_enabled = true
	m.rim = 0.6
	_crystal_mesh.surface_set_material(0, m)
	return _crystal_mesh


func refresh_npc_marks() -> void:
	for p in npcs:
		var n: Dictionary = npcs[p]
		if n.has("story_mark"):
			n["story_mark"].visible = Story.npc_has_news(n)


# ================================================================ tap to move
## Tap a spot to walk there, double-tap to run. Tap something you can use (a person, a door, a sign, a wild beast...)
## to walk up to it and use it; if you're already next to it, you use it straight away.
const DOUBLE_TAP := 0.35
var _path: Array = []
var _path_run := false
var _path_goal := Vector2i(-999, -999)
var _last_tap_ms := -10000
var _last_tap_tile := Vector2i(-999, -999)
var _tap_ring: MeshInstance3D


## The direction keys (or d-pad arrows) held down, oldest first: with two at once you keep walking the way you were
## going, else the newest one counts (_note_keys, _key_dir).
const DIR_ACTIONS := {"move_up": Vector2i(0, -1), "move_down": Vector2i(0, 1), "move_left": Vector2i(-1, 0), "move_right": Vector2i(1, 0)}
var _held: Array = []
## the way the last step went, while the walk goes on (zero once you stop or bump into something)
var _walk_dir := Vector2i.ZERO


func _note_keys() -> void:
	for a in DIR_ACTIONS:
		var d: Vector2i = DIR_ACTIONS[a]
		# The lookout faces back over the village, so screen-up is south there.
		if not _roof_ground.is_empty():
			d = -d
		if not Input.is_action_pressed(a):
			_held.erase(d)
		elif not d in _held:
			_held.append(d)


## Held directions combine only with the option on; off retains cardinal priority.
func _key_dir() -> Vector2i:
	if _held.is_empty():
		var stick := _stick_dir()
		return stick if _roof_ground.is_empty() else -stick
	if Prefs.diagonal_movement:
		var combined := Vector2i.ZERO
		for d: Vector2i in _held:
			combined += d
		return Vector2i(signi(combined.x), signi(combined.y))
	if _walk_dir in _held:
		return _walk_dir
	return _held.back()


## Read the active controller, including pads whose device ID is not zero.
func _stick_dir() -> Vector2i:
	if Prefs.diagonal_movement:
		return Controllers.direction()
	var stick := Controllers.stick()
	if stick == Vector2.ZERO:
		return Vector2i.ZERO
	return Vector2i(int(signf(stick.x)), 0) if absf(stick.x) > absf(stick.y) else Vector2i(0, int(signf(stick.y)))


func _clear_path() -> void:
	_path = []
	_path_goal = Vector2i(-999, -999)
	if _tap_ring:
		_tap_ring.visible = false


## Screen point -> the tile under it (on the ground plane).
func _tile_under(screen: Vector2) -> Vector2i:
	if cam == null:
		return Vector2i(-999, -999)
	var o := cam.project_ray_origin(screen)
	var n := cam.project_ray_normal(screen)
	if absf(n.y) < 0.001:
		return Vector2i(-999, -999)
	if Elev.has(map):
		# over cliffs and ramps: along the ray until it meets the ground
		var p := o
		for i in 1200:
			p += n * 0.05
			if p.y <= Elev.height_at(map, p.x, p.z) + Shoreline.bottom(map, p.x, p.z) + _grass_lift(Vector2i(floori(p.x), floori(p.z))):
				return Vector2i(floori(p.x), floori(p.z))
	var t := -o.y / n.y
	var hit := o + n * t
	return Vector2i(int(floor(hit.x)), int(floor(hit.z)))


## A prop floating on the water rather than standing on its tile (Dale's rowboat, Story.rowboat_scene): its tile is a
## gap with the water's surface over it, so it's used from the bank or step beside it whatever the drop beneath.
func _floats(t: Vector2i) -> bool:
	return bool(npcs.get(t, {}).get("float", false))


## Is there something to use on this tile? Returns "npc", "beast", "door", "item", "thing" or "".
func _usable(t: Vector2i) -> String:
	if not _spiral_exit(t).is_empty():
		return "spiral"
	if room_walls != null and room_walls.shelf_doors.has(t):
		return "thing"
	if npc_footprints.has(t):
		return "npc"
	if map.get("weapon_targets", {}).has(t):
		return "weapon"
	if npcs.has(t):
		return "npc"
	if _beast_at(t) != null:
		return "beast"
	if not _well_at(t).is_empty():
		return "well"
	if doors.has(t):
		return "door"
	if items.has(t) or shards.has(t):
		return "item"
	var c := MapGen.get_t(map, t.x, t.y)
	if map.get("obstacles", {}).has(t) or map["signs"].has(t) or c == MapGen.STATUE or (interior and c in PROP_CODES and c not in [MapGen.TABLE]):
		return "thing"
	return ""


func tap_at(screen: Vector2) -> void:
	if player == null or busy or frozen or UI.busy() or cam == null:
		return
	var t := _tile_under(screen)
	var now := Time.get_ticks_msec()
	var double := now - _last_tap_ms < int(DOUBLE_TAP * 1000.0) and Vector2(t - _last_tap_tile).length() <= 1.5
	_last_tap_ms = now
	_last_tap_tile = t
	# people, beasts, items and buildings stand up out of the ground: test the ray against their shapes first
	var hit := _pick(screen)
	if not hit.is_empty():
		_go_use(hit["tile"], hit["kind"], double)
		return
	if t.x < 0 or t.y < 0 or t.x >= map["w"] or t.y >= map["h"]:
		return
	var kind := _usable(t)
	if kind != "":
		_go_use(t, kind, double)
		return
	if MapGen.walkable(MapGen.get_t(map, t.x, t.y)):
		_walk_to([t], Vector2i(-999, -999), double)


## The nearest usable thing the tap ray passes through: {"tile", "kind"} or {}.
func _pick(screen: Vector2) -> Dictionary:
	var o := cam.project_ray_origin(screen)
	var n := cam.project_ray_normal(screen)
	var best := {}
	var best_d := INF
	var boxes := []
	if room_walls != null:
		for p in room_walls.shelf_doors:
			var bounds: AABB = room_walls.shelf_doors[p].bounds
			var end_x := minf(bounds.end.x, p.x + 1.0)
			bounds.position.x = maxf(bounds.position.x, p.x)
			bounds.size.x = end_x - bounds.position.x
			boxes.append([bounds, p, "thing"])
	for p in map.get("weapon_targets", {}):
		boxes.append([AABB(tile_pos(p) + Vector3(-0.5, 0, -0.5), Vector3(1.0, 1.8, 1.0)), p, "weapon"])
	for p in map["signs"]:
		# Test the visible board before the facade behind it, so a wall-side sign can be tapped.
		boxes.append([AABB(_sign_pos(p) + Vector3(-0.45, 0, -0.12), Vector3(0.9, 1.0, 0.24)), p, "thing"])
	if map.has("counter_phone"):
		var p: Vector2i = map["counter_phone"]
		# Pick the raised handset itself rather than the floor or attendant behind it.
		boxes.append([AABB(tile_pos(p) + Vector3(-0.4, 1.0, -0.35), Vector3(0.8, 0.5, 0.7)), p, "thing"])
	for p in map.get("furniture", {}):
		var kind: String = map["furniture"][p]
		if kind == "hot_tub_sign":
			# the small plaque on the platform's front railing (hotel_spa.gd plaque)
			var on_wall := not MapGen.walkable(MapGen.get_t(map, p.x, p.y))
			var mid := HotelSpa.wall_plaque_at(p, _lift(p + Vector2i.DOWN)) if on_wall else HotelSpa.plaque_at(p, RoomBuilder.DAIS_H)
			boxes.append([AABB(mid - Vector3(0.42, 0.22, 0.02), Vector3(0.84, 0.44, 0.12)), p, "thing"])
		elif kind == "ice_maker":
			boxes.append([AABB(tile_pos(p) + Vector3(-0.48, 0, -0.48), Vector3(0.96, 1.24, 0.96)), p, "thing"])
	for p in npcs:
		if npcs[p].get("id", "") == "tide_switch" and not (npcs[p]["node"] as Node3D).visible:
			continue
		if npcs[p].has("pick_bounds"):
			var bounds: AABB = npcs[p]["pick_bounds"]
			bounds.position += (npcs[p]["node"] as Node3D).position
			boxes.append([bounds, p, "npc"])
			continue
		var offset: Vector3 = npcs[p].get("pick_offset", npcs[p].get("visual_offset", Vector3.ZERO))
		boxes.append([AABB(Vector3(p.x + 0.15, _lift(p), p.y + 0.15) + offset, Vector3(0.7, 1.9, 0.7)), p, "npc"])
	for w in wilds:
		var wp: Vector3 = (w["node"] as Node3D).position
		boxes.append([AABB(wp - Vector3(0.4, 0, 0.4), Vector3(0.8, 1.3, 0.8)), w["pos"], "beast"])
	for p in items:
		boxes.append([AABB(Vector3(p.x + 0.2, _lift(p), p.y + 0.2), Vector3(0.6, 0.7, 0.6)), p, "item"])
	for p in shards:
		boxes.append([AABB(Vector3(p.x + 0.2, _lift(p), p.y + 0.2), Vector3(0.6, 0.9, 0.6)), p, "item"])
	if map.has("spiral_building"):
		var approach: Vector2i = map["spawns"]["from_spiral"]
		var tile := approach + (Vector2i.DOWN if interior else Vector2i.UP)
		var origin := _spiral_origin()
		var offset := Vector3(-0.56, SkyTower.ROOF_Y, 1.72) if interior else Vector3(SkyTower.RUN_RADIUS - 0.5, 0, 0.0)
		var size := Vector3(1.12, 0.95, 0.77) if interior else Vector3(1.0, 1.0, 2.58)
		boxes.append([AABB(origin + offset, size), tile, "spiral"])
	for f in building_fades:
		var b: Dictionary = f["b"]
		# Hidden buildings must not steal a tap through an invisible roof's bounds.
		if not doors.has(b["door"]) or not f.get("base_visible", false):
			continue
		boxes.append([AABB(Vector3(float(b["x"]), _lift(b["door"]), float(b["y"])), Vector3(float(b["w"]), float(b.get("height", 2.4)) + 1.2, float(b["d"]))), b["door"], "door"])
	for bx in boxes:
		var hit_p = (bx[0] as AABB).intersects_ray(o, n)
		if hit_p == null:
			continue
		var d := ((hit_p as Vector3) - o).length()
		if d < best_d:
			best_d = d
			best = {"tile": bx[1], "kind": bx[2]}
	return best


## Keep the rendered sign and its tap bounds together beside a building's front wall.
func _sign_pos(p: Vector2i) -> Vector3:
	var at := tile_pos(p)
	if MapGen.get_t(map, p.x, p.y - 1) == MapGen.BUILDING:
		at.z = p.y + 0.12
	return at


## Dustwell's well, if tile t is part of it: unlike a building it is never walked into, only used (the action button,
## or a tap) while facing any tile of it, from any side.
func _well_at(t: Vector2i) -> Dictionary:
	var b := _building_at(t)
	return b if b.get("well", false) else {}


func _building_at(t: Vector2i) -> Dictionary:
	if MapGen.get_t(map, t.x, t.y) != MapGen.BUILDING and MapGen.get_t(map, t.x, t.y) != MapGen.DOOR:
		return {}
	for b in map["buildings"]:
		if b["shop"] == "decor":
			continue
		if t.x >= int(b["x"]) and t.x < int(b["x"]) + int(b["w"]) and t.y >= int(b["y"]) and t.y < int(b["y"]) + int(b["d"]):
			return b
	return {}


## Walk next to `t` and use it (doors are walked into; wild beasts are bumped into).
func _go_use(t: Vector2i, kind: String, run: bool) -> void:
	t = npc_footprints.get(t, t)
	# the kennel's pens are behind Pip's counter: tapping one goes to ask Pip
	if interior and MapGen.get_t(map, t.x, t.y) == MapGen.KENNEL:
		for p in npcs:
			if npcs[p].get("id", "") == "kennel_keeper":
				t = p
				kind = "npc"
	if kind == "door" and doors.get(t, {}).get("well", false):
		kind = "well"
	var spots := []
	if kind == "well":
		# any tile beside the well, on any side
		var b := _well_at(t)
		for y in range(int(b["y"]), int(b["y"]) + int(b["d"])):
			for x in range(int(b["x"]), int(b["x"]) + int(b["w"])):
				for d: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
					var q := Vector2i(x, y) + d
					if _well_at(q).is_empty() and Elev.joined(map, q, Vector2i(x, y)):
						spots.append(q)
	elif kind == "spiral":
		spots = [_spiral_exit(t)["approach"]]
	elif kind == "weapon":
		spots = [weapon_obstacles.approach(map["weapon_targets"][t])]
	elif kind == "door":
		spots = [t + Vector2i(0, 1)]
	else:
		# (something with a footprint, such as the water temple's fountain, is reached from beside any of its tiles)
		var body: Array = [t] + (npcs[t].get("blocks", []) if npcs.has(t) else [])
		for c: Vector2i in body:
			for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
				if c != t and not (c + d) in body and Elev.joined(map, c + d, c):
					spots.append(c + d)
		for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
			# (not from up or down a cliff; a boat floating on the water is reached from the bank or step beside it)
			if (Elev.joined(map, t + d, t) or (_floats(t) and _walkable(t + d))) and not (t + d) in body:
				spots.append(t + d)
			# people behind a counter are reached from the other side of it
			if _counter_like(t + d):
				spots.append(t + d * 2)
	if player_pos in spots:
		_use_from_here(t, kind)
		return
	_walk_to(spots, t, run)


func _use_from_here(t: Vector2i, kind: String) -> void:
	var d := t - player_pos
	if kind == "weapon":
		var target: Vector2i = map["weapon_targets"][t]["targets"][0]
		d = Vector2i(signi(target.x - player_pos.x), signi(target.y - player_pos.y))
	elif kind == "well":
		# face whichever tile of the well is beside you
		var b := _well_at(t)
		for side in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]:
			if _well_at(player_pos + side) == b:
				d = side
				break
	elif absi(d.x) + absi(d.y) != 1 and npcs.has(t) and npcs[t].has("blocks") and _footprint_side(t) != Vector2i.ZERO:
		# face whichever tile of the footprint is beside you
		d = _footprint_side(t)
	elif absi(d.x) + absi(d.y) == 2:
		d /= 2
	facing = d
	VPer.face(player, facing)
	_clear_path()
	if kind == "door" or kind == "beast":
		_step(d, false)
	else:
		_interact()


## The direction from the hero to a tile of `anchor`'s footprint right beside them, or zero if none is.
func _footprint_side(anchor: Vector2i) -> Vector2i:
	for side in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]:
		if npc_footprints.get(player_pos + side, Vector2i(-999, -999)) == anchor:
			return side
	return Vector2i.ZERO


## Finds a path to the nearest of `goals` and starts following it.
func _walk_to(goals: Array, use_tile: Vector2i, run: bool) -> void:
	var goal_set := {}
	for g in goals:
		if g == player_pos or _walkable(g):
			goal_set[g] = true
	if goal_set.is_empty():
		return
	var prev := {player_pos: player_pos}
	var queue := [player_pos]
	var found := Vector2i(-999, -999)
	var qi := 0
	while qi < queue.size() and qi < 2500:
		var p: Vector2i = queue[qi]
		qi += 1
		if goal_set.has(p):
			found = p
			break
		for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
			var q: Vector2i = p + d
			if prev.has(q) or not _can_step(p, q) or _beast_at(q) != null or (map["exits"].has(q) and not goal_set.has(q)):
				continue
			prev[q] = p
			queue.append(q)
	if found.x == -999:
		return
	var path := []
	var cur := found
	while cur != player_pos:
		path.push_front(cur)
		cur = prev[cur]
	_path = path
	_path_run = run
	_path_goal = use_tile
	_show_tap_ring(found if use_tile.x == -999 else use_tile)
	if _path.is_empty() and use_tile.x != -999:
		_use_from_here(use_tile, _usable(use_tile) if _usable(use_tile) != "" else "door")
	elif not moving:
		_follow_path()


func _follow_path() -> bool:
	if _path.is_empty():
		return false
	var nxt: Vector2i = _path.pop_front()
	var d := nxt - player_pos
	if absi(d.x) + absi(d.y) != 1:
		_clear_path()
		return false
	var ok := _step(d, _path_run)
	if not ok:
		_clear_path()
		return false
	if _path.is_empty():
		var goal := _path_goal
		if goal.x != -999:
			# use it once this last step lands
			_path_goal = Vector2i(-999, -999)
			_arrive_use.call_deferred(goal)
		elif _tap_ring:
			_tap_ring.visible = false
	return true


func _arrive_use(goal: Vector2i) -> void:
	while moving:
		await get_tree().process_frame
	if busy or frozen or UI.busy():
		return
	var kind := _usable(goal)
	if kind == "" and not _building_at(goal).is_empty():
		kind = "door"
	if kind != "":
		_use_from_here(goal, kind)
	if _tap_ring:
		_tap_ring.visible = false


func _show_tap_ring(t: Vector2i) -> void:
	if _tap_ring == null:
		_tap_ring = MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.28
		tm.outer_radius = 0.4
		tm.rings = 12
		tm.ring_segments = 6
		_tap_ring.mesh = tm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("#ffd040")
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tap_ring.material_override = m
		_tap_ring.scale = Vector3(1, 0.3, 1)
		add_child(_tap_ring)
	_tap_ring.position = tile_pos(t) + Vector3(0, 0.05, 0)
	_tap_ring.visible = true


# ================================================================ wild beasts in the open
## Wild beasts roam in plain sight. Each one sees in a cone in front of it (half as far when you're in tall grass) and
## hears you running close by. Beasts about as strong as your best one or stronger (Lv >= best - 1) come running when
## they spot you; weaker ones bolt.
##   yellow "!"  it spotted you        blue "!"  it's scared and fleeing        "?"  it lost you
##   (nothing while it charges at you, and nothing once it gives up and goes back to roaming)
## Walk into one from behind before it spots you: a sneak attack (green spiral, it loses its first turn).
## Meet one face to face: a normal battle (blue). Let one catch you from behind: an ambush (red, you lose your first turn).
const WILD_SIGHT := 5.0
const WILD_HEAR := 3.0
const WILD_LEASH := 7
const WILD_WANDER_SPEED := 2.2
const WILD_CHASE_SPEED := 3.6
const WILD_FLEE_SPEED := 3.9
## A lone beast only runs from you when your best beast is at least this many levels above it.
const WILD_FLEE_GAP := 8
const WILD_PULSE_PERIOD := 0.4
const WILD_OPACITY_MIN := 0.35
const WILD_OPACITY_MAX := 0.8
const WILD_AWARE_STATES := ["alert", "chase", "flee", "search"]
const MARK_SPOTTED := Color("#ffd040")
const MARK_SCARED := Color("#4aa8ff")
const MARK_LOST := Color("#fff4d0")
const SIGHT_BLOCKERS := [MapGen.TREE, MapGen.ROCK, MapGen.WALL, MapGen.BUILDING, MapGen.BUSH, MapGen.IWALL, MapGen.OBSTACLE, MapGen.GATE]

var wilds: Array = []
var _wild_cands: Array = []
var _wild_target := 0
var _wild_respawn := 15.0
var _wild_think := 0.0


## Pause the grace period with field interactions and map transitions, so all three seconds are usable.
## GameState holds only the transient countdown, allowing it to follow the player onto another map.
func _update_wild_grace(delta: float) -> void:
	if GameState.wild_grace_left > 0.0 and not busy and not frozen and not UI.busy() \
			and GameState.main != null and not GameState.main.in_battle and not GameState.main._transitioning:
		GameState.wild_grace_left = maxf(0.0, GameState.wild_grace_left - delta)
	var material := _player_material
	if GameState.wild_grace_left > 0.0 and GameState.wild_grace_pulse:
		var elapsed := GameState.WILD_BATTLE_GRACE - GameState.wild_grace_left
		var pulse := (cos(elapsed * TAU / WILD_PULSE_PERIOD) + 1.0) * 0.5
		_player_grace_material.set_shader_parameter("opacity", lerpf(WILD_OPACITY_MIN, WILD_OPACITY_MAX, pulse))
		material = _player_grace_material
	# Material alpha also works on Mobile and Compatibility, where GeometryInstance3D.transparency is ignored.
	for mesh: MeshInstance3D in _player_meshes:
		if mesh.material_override != material:
			mesh.material_override = material


func _spawn_wilds() -> void:
	# (no beasts out in a sandstorm)
	if demo or map.get("encounter", {}).is_empty() or player == null or map.get("sandstorm", false):
		return
	# the Coastal Path has only its teachers until you have a flute
	if map["encounter"].get("after_flute", false) and not GameState.has_flute():
		return
	if map.has("streamed_desert"):
		_wild_target = maxi(1, roundi(5 * (1.0 + GameState.gear_fx("encounter"))))
		for i in _effective_wild_target():
			_spawn_wild(8.0)
			await _build_checkpoint()
		return
	_wild_cands = []
	for y in map["h"]:
		for x in map["w"]:
			var c := MapGen.get_t(map, x, y)
			if (interior and (c == MapGen.MIST or _roams_floor(c))) or (not interior and c in [MapGen.TALL, MapGen.GRASS, MapGen.SAND, MapGen.FLOWERS]):
				if map.has("wild_area") and not map["wild_area"].has(Vector2i(x, y)):
					continue
				_wild_cands.append(Vector2i(x, y))
	if _wild_cands.is_empty():
		return
	var target := clampi(_wild_cands.size() / 24, 3, 7)
	# (a temple's maze: a few, prowling its narrow walkways)
	if map["encounter"].get("roam", false):
		target = clampi(_wild_cands.size() / 40, 2, 4)
	target = int(round(target * (1.0 + GameState.gear_fx("encounter"))))
	_wild_target = target
	for i in _effective_wild_target():
		_spawn_wild(6.0)
		await _build_checkpoint()


## True if wild beasts can walk on a room's floor tile `c`: in a temple's maze ("roam"), the walkways between its
## channels, not just their own ground.
func _roams_floor(c: int) -> bool:
	return map.get("encounter", {}).get("roam", false) and c in [MapGen.ITILE, MapGen.IFLOOR]


func _spawn_wild(min_dist: float) -> void:
	for attempt in 40:
		var p: Vector2i
		if map.has("streamed_desert"):
			p = player_pos + Vector2i(randi_range(-20, 20), randi_range(-20, 20))
			if Vector2(p - player_pos).length() > 22.0:
				continue
		else:
			p = _wild_cands[randi() % _wild_cands.size()]
		if Vector2(p - player_pos).length() < min_dist or not _wild_free(p, {}):
			continue
		# they like the tall grass best
		if not interior and MapGen.get_t(map, p.x, p.y) != MapGen.TALL and randf() < 0.4:
			continue
		var foes: Array = Story.roll_wild(map)
		if foes.is_empty():
			return
		var dirs := [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]
		var w := {"beasts": foes, "pos": p, "home": p, "facing": dirs[randi() % 4], "state": "wander", "t": randf_range(0.5, 2.5),
			"moving": false, "from": tile_pos(p), "to": tile_pos(p), "mt": 0.0, "speed": WILD_WANDER_SPEED, "lost": 0.0, "phase": randf() * TAU}
		_make_wild_node(w)
		wilds.append(w)
		return


func _make_wild_node(w: Dictionary) -> void:
	var root := Node3D.new()
	var lead = w["beasts"][0]
	var body := _beast_node(lead.genes, 0.72)
	body.name = "Lead"
	root.add_child(body)
	var followers := []
	for i in range(1, w["beasts"].size()):
		var f := _beast_node(w["beasts"][i].genes, 0.62)
		f.position = Vector3(-0.45, 0, 0.28 if i == 1 else -0.28)
		root.add_child(f)
		followers.append(f)
	w["followers"] = followers
	var mark := Label3D.new()
	mark.font = UIKit.font_body()
	mark.font_size = 64
	mark.outline_size = 12
	mark.outline_modulate = Color("#2a1a1a")
	mark.pixel_size = 0.01
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.no_depth_test = true
	mark.position = Vector3(0, 2.2, 0)
	mark.visible = false
	root.add_child(mark)
	w["mark"] = mark
	root.position = tile_pos(w["pos"])
	add_child(root)
	w["node"] = root
	_face_wild(w, true)
	if not interior:
		# (on the root, not the beasts: an old model hops, and its shade stays on the ground)
		w["shadows"] = [_ground_shadow(root, BEAST_SHADOW * 0.72)]
		for f in followers:
			w["shadows"].append(_ground_shadow(root, BEAST_SHADOW * 0.62, (f as Node3D).position))


## Turns a wild beast to its facing: over a moment, as people turn (see _animate_wild), unless at_once.
func _face_wild(w: Dictionary, at_once := false) -> void:
	var d: Vector2i = w["facing"]
	w["yaw_to"] = atan2(-float(d.y), float(d.x))
	if at_once:
		(w["node"] as Node3D).rotation.y = float(w["yaw_to"])


## True while a wild beast is still turning to its facing.
func _wild_turning(w: Dictionary) -> bool:
	return absf(angle_difference((w["node"] as Node3D).rotation.y, float(w.get("yaw_to", 0.0)))) >= 0.02


func _set_mark(w: Dictionary, text: String, col := Color.WHITE) -> void:
	var m: Label3D = w["mark"]
	m.visible = text != ""
	m.text = text
	m.modulate = col


## The roaming wild beast on tile `q`, if any.
func _beast_at(q: Vector2i):
	for w in wilds:
		if w["pos"] == q:
			return w
	return null


## True if a wild beast could stand on p (stepping there from `from`, if given: not up or down a cliff).
func _wild_free(p: Vector2i, w: Dictionary, from := Vector2i(-999, -999)) -> bool:
	if p.x < 1 or p.y < 1 or p.x >= map["w"] - 1 or p.y >= map["h"] - 1 or p == player_pos:
		return false
	if from.x != -999:
		if diagonal_movement:
			if not _walker_can_step(from, p, _wild_free.bind(w)):
				return false
		elif not Elev.joined(map, from, p):
			return false
	var c := MapGen.get_t(map, p.x, p.y)
	if not MapGen.walkable(c) or (interior and c != MapGen.MIST and not _roams_floor(c)) or c == MapGen.DOOR or c == MapGen.ICE:
		return false
	# beasts can't climb: they never set foot on a ladder (a rope up a cliff, the Well's wooden ones)
	if _ladder_dir(p) != Vector2i.ZERO:
		return false
	# wild beasts keep out of the push puzzles, and in a town keep to its meadow
	if map.has("puzzle_area") and (map["puzzle_area"] as Rect2i).grow(1).has_point(p):
		return false
	if map.has("wild_area") and not map["wild_area"].has(p):
		return false
	if npcs.has(p) or items.has(p) or opened_chests.has(p) or shards.has(p) or pushables.has(p) or map["exits"].has(p) or doors.has(p - Vector2i(0, 1)):
		return false
	for o in wilds:
		if o != w and o["pos"] == p:
			return false
	return true


## Packs and fair fights come straight at you; only a lone, hopelessly outmatched beast runs away.
func _wild_bold(w: Dictionary) -> bool:
	return (w["beasts"] as Array).size() > 1 or int(w["beasts"][0].level) > GameState.best_level() - WILD_FLEE_GAP


## True if the beast can see (or hear) the player right now.
func _wild_sees(w: Dictionary) -> bool:
	if GameState.wild_grace_left > 0.0:
		return false
	if GameState.incense_steps > 0 and GameState.incense_kind < 0:
		return false
	var to := Vector2(player_pos - w["pos"])
	var dist := to.length()
	if dist < 0.5:
		return true
	# nothing on another level notices you, by sight or by ear (a ramp's slope counts as the level it joins)
	if not _wild_same_level(w["pos"], player_pos):
		return false
	if moving and move_speed > 6.0 and dist <= WILD_HEAR:
		return true
	var sight := WILD_SIGHT
	if MapGen.get_t(map, player_pos.x, player_pos.y) == MapGen.TALL:
		sight *= 0.5
	if dist > sight:
		return false
	if to.normalized().dot(Vector2(w["facing"]).normalized()) < 0.35:
		return false
	return _line_clear(w["pos"], player_pos)


## True if tiles a and b are on the same level for a wild beast: no cliff's height between their surfaces.
func _wild_same_level(a: Vector2i, b: Vector2i) -> bool:
	return absf(Elev.surface(map, a) - Elev.surface(map, b)) <= Elev.LEVEL_H * 0.6


func _line_clear(a: Vector2i, b: Vector2i) -> bool:
	# not up or down a cliff, nor over a rise between (a ramp climbs at most half a level a tile)
	var cliff := Elev.LEVEL_H * 0.6
	if absf(Elev.surface(map, a) - Elev.surface(map, b)) > cliff:
		return false
	var steps := int(ceil(Vector2(b - a).length() * 2.0))
	for i in range(1, steps):
		var p := Vector2(a).lerp(Vector2(b), float(i) / float(steps)).round()
		var q := Vector2i(int(p.x), int(p.y))
		if q == a or q == b:
			continue
		if MapGen.get_t(map, q.x, q.y) in SIGHT_BLOCKERS:
			return false
		if absf(Elev.surface(map, q) - Elev.surface(map, a)) > cliff and absf(Elev.surface(map, q) - Elev.surface(map, b)) > cliff:
			return false
	return true


func _wild_step(w: Dictionary, d: Vector2i, speed: float) -> bool:
	w["facing"] = d
	_face_wild(w)
	var q: Vector2i = w["pos"] + d
	if not _wild_free(q, w, w["pos"]):
		return false
	w["from"] = (w["node"] as Node3D).position
	w["to"] = tile_pos(q)
	w["pos"] = q
	w["mt"] = 0.0
	w["moving"] = true
	w["speed"] = speed
	w["length"] = Vector2(d).length() if diagonal_movement else 1.0
	return true


## Steps towards (sign 1) or away from (sign -1) the player, one of the four ways. Returns false if boxed in.
func _wild_step_rel(w: Dictionary, sgn: int, speed: float) -> bool:
	var best := []
	var best_d := INF
	var here := Vector2(player_pos - w["pos"]).length()
	var directions := FOUR_WAYS + DIAGONALS if diagonal_movement else FOUR_WAYS
	for d in directions:
		var q: Vector2i = w["pos"] + d
		if not _wild_free(q, w, w["pos"]) and not (sgn > 0 and q == player_pos and Elev.joined(map, w["pos"], q)):
			continue
		var dist := Vector2(player_pos - q).length() * float(sgn)
		if sgn < 0 and -dist <= here - 0.01:
			continue
		if dist < best_d - 0.01:
			best = [d]
			best_d = dist
		elif absf(dist - best_d) <= 0.01:
			best.append(d)
	if best.is_empty():
		return false
	var d2: Vector2i = best[randi() % best.size()]
	if w["pos"] + d2 == player_pos:
		w["facing"] = d2
		_face_wild(w)
		return false
	return _wild_step(w, d2, speed)


func _animate_wild(w: Dictionary, delta: float) -> void:
	var node: Node3D = w["node"]
	# turning to a new facing: quickly, but not all at once (as people do)
	var yaw_to := float(w.get("yaw_to", node.rotation.y))
	if absf(angle_difference(node.rotation.y, yaw_to)) < 0.02:
		node.rotation.y = yaw_to
	else:
		# (a slow frame doesn't snap it round)
		node.rotation.y = lerp_angle(node.rotation.y, yaw_to, 1.0 - exp(-clampf(delta, 0.0, 1.0 / 30.0) * 14.0))
	if w["moving"]:
		w["mt"] = float(w["mt"]) + delta * float(w["speed"]) / float(w.get("length", 1.0))
		if float(w["mt"]) >= 1.0:
			node.position = w["to"]
			w["moving"] = false
		else:
			node.position = _along(w["from"], w["to"], float(w["mt"]))
		for s in w.get("shadows", []):
			_lay_ground_shadow(s)
	var hop := 0.12 if w["moving"] else 0.04
	var spd := 9.0 if w["moving"] else 2.6
	# new beasts step along at the pace they go (a wander, a charge, a dash away)
	var pace := 1.4 * float(w["speed"]) / WILD_WANDER_SPEED
	var lead: Node3D = node.get_node("Lead")
	_beast_gait(lead, w["moving"], pace, hop, spd, float(w["phase"]))
	for i in (w["followers"] as Array).size():
		var f: Node3D = w["followers"][i]
		_beast_gait(f, w["moving"], pace, hop, spd, float(w["phase"]) + 1.3 + i)
	# a startled leap (see _wild_leap) lifts the beasts off their shades
	if w.has("leap"):
		for b in [lead] + (w["followers"] as Array):
			var bn: Node3D = b
			bn.position.y = float(w["leap"]) + (0.0 if bn.get_node_or_null("Model") is BeastRig else bn.position.y)


## Snuck up on: the beasts jump straight up in fright, still facing away (`leap` is read by _animate_wild).
func _wild_leap(w: Dictionary) -> void:
	_set_mark(w, "!", MARK_SPOTTED)
	w["leap"] = 0.0
	var tw := create_tween()
	tw.tween_method(func(v: float): w["leap"] = v, 0.0, 0.55, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float): w["leap"] = v, 0.55, 0.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	w.erase("leap")
	for b in [w["node"].get_node("Lead")] + (w["followers"] as Array):
		if (b as Node3D).get_node_or_null("Model") is BeastRig:
			(b as Node3D).position.y = 0.0
	_set_mark(w, "")


func _effective_wild_target() -> int:
	if GameState.incense_steps > 0:
		return 0 if GameState.incense_kind < 0 else _wild_target + 3
	return _wild_target


func _update_wilds(delta: float) -> void:
	for w in wilds:
		_animate_wild(w, delta)
		# A beast that spotted you before the battle must forget you too, including a pending alert or chase.
		# Let any started step finish, then resume ordinary roaming without a detection mark.
		if GameState.wild_grace_left > 0.0 and String(w["state"]) in WILD_AWARE_STATES:
			w["state"] = "wander"
			w["home"] = w["pos"]
			w["lost"] = 0.0
			w["t"] = randf_range(1.2, 3.4)
			_set_mark(w, "")
	if busy or frozen or UI.busy() or GameState.main == null or GameState.main.in_battle:
		return
	var streamed := map.has("streamed_desert")
	if streamed:
		for w in wilds.duplicate():
			if player_pos.distance_squared_to(w["pos"]) > 30 * 30:
				_remove_wild(w)
	var target := _effective_wild_target()
	if target > 0:
		_wild_respawn -= delta
		if _wild_respawn <= 0.0:
			_wild_respawn = 1.5 if streamed else randf_range(12.0, 20.0)
			if wilds.size() < target and (streamed or not _wild_cands.is_empty()):
				_spawn_wild(9.0)
	_wild_think -= delta
	var think := _wild_think <= 0.0
	if think:
		_wild_think = 0.12
	for w in wilds.duplicate():
		if busy:
			return
		w["t"] = float(w["t"]) - delta
		match String(w["state"]):
			"wander":
				if think and _wild_sees(w):
					_wild_spotted(w)
				elif not w["moving"] and float(w["t"]) <= 0.0:
					w["t"] = randf_range(1.2, 3.4)
					var d: Vector2i = FOUR_WAYS[randi() % FOUR_WAYS.size()]
					if randf() < 0.35:
						w["facing"] = d
						_face_wild(w)
					elif Vector2(w["pos"] + d - w["home"]).length() <= WILD_LEASH:
						_wild_step(w, d, WILD_WANDER_SPEED)
			"alert":
				if float(w["t"]) <= 0.0:
					if _wild_bold(w):
						w["state"] = "chase"
						_set_mark(w, "")
					else:
						w["state"] = "flee"
						_set_mark(w, "!", MARK_SCARED)
					w["lost"] = 0.0
			"chase":
				if not w["moving"]:
					var gap := absi(w["pos"].x - player_pos.x) + absi(w["pos"].y - player_pos.y)
					if gap == 1 and not moving and Elev.joined(map, w["pos"], player_pos):
						var to_beast: Vector2i = w["pos"] - player_pos
						_wild_encounter(w, "wild" if Vector2(facing).dot(Vector2(to_beast)) > 0.0 else "ambush")
						return
					_wild_step_rel(w, 1, WILD_CHASE_SPEED)
				if think:
					_wild_track(w, 2.5, 11.0)
			"flee":
				if not w["moving"]:
					_wild_step_rel(w, -1, WILD_FLEE_SPEED)
				if think:
					_wild_track(w, 1.6, 9.0)
			"search":
				if float(w["t"]) <= 0.0:
					w["state"] = "wander"
					w["home"] = w["pos"]
					_set_mark(w, "")
			"stunned":
				if float(w["t"]) <= 0.0:
					w["state"] = "wander"
					w["home"] = w["pos"]


func _wild_spotted(w: Dictionary) -> void:
	w["state"] = "alert"
	w["t"] = 0.6
	var d: Vector2i = player_pos - w["pos"]
	w["facing"] = Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
	_face_wild(w)
	_set_mark(w, "!", MARK_SPOTTED)
	Sfx.play("notify")


## Keeps track of whether a chasing / fleeing beast can still see you; after `give_up` seconds out of sight (or once
## you're `far` away) it loses you.
func _wild_track(w: Dictionary, give_up: float, far: float) -> void:
	var dist := Vector2(player_pos - w["pos"]).length()
	if dist <= 2.0 and _wild_same_level(w["pos"], player_pos) or _wild_sees(w) or _line_clear(w["pos"], player_pos) and dist <= WILD_SIGHT:
		w["lost"] = 0.0
	else:
		w["lost"] = float(w["lost"]) + 0.12
	if float(w["lost"]) >= give_up or dist > far:
		w["state"] = "search"
		w["t"] = 1.3
		_set_mark(w, "?", MARK_LOST)


## You walked into a beast (or pressed A at it): a sneak attack if it hadn't noticed you, else a normal battle.
func _bump_wild(w: Dictionary) -> void:
	if busy:
		return
	var unaware: bool = String(w["state"]) in ["wander", "search", "stunned"] and not _wild_sees(w)
	_wild_encounter(w, "sneak" if unaware else "wild")


func _wild_encounter(w: Dictionary, kind: String) -> void:
	if busy or GameState.wild_grace_left > 0.0:
		return
	busy = true
	_set_mark(w, "")
	if kind == "sneak":
		# caught off guard: it leaps in fright without turning round
		await _wild_leap(w)
		if not is_inside_tree():
			return
		var res_sneak: String = await Story.wild_battle(self, w["beasts"], kind)
		_after_wild_battle(w, res_sneak)
		return
	var d: Vector2i = player_pos - w["pos"]
	w["facing"] = Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
	_face_wild(w)
	if kind == "ambush":
		# you spin round in surprise
		facing = -w["facing"]
		VPer.face(player, facing, true)
	# let the beast (and you) finish turning to face each other before the battle starts
	var turn_left := 0.45
	while turn_left > 0.0 and _wild_turning(w) and is_inside_tree():
		await get_tree().process_frame
		turn_left -= get_process_delta_time()
	if not is_inside_tree():
		return
	var res: String = await Story.wild_battle(self, w["beasts"], kind)
	_after_wild_battle(w, res)


func _after_wild_battle(w: Dictionary, res: String) -> void:
	busy = false
	if not is_inside_tree():
		return
	var left: Array = (w["beasts"] as Array).filter(func(b): return b.hp > 0)
	if res == "run" and not left.is_empty():
		w["state"] = "stunned"
		w["t"] = 4.0
	else:
		_remove_wild(w)


func _remove_wild(w: Dictionary) -> void:
	wilds.erase(w)
	var node: Node3D = w["node"]
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector3(0.05, 0.05, 0.05), 0.3)
	tw.tween_callback(node.queue_free)


# ================================================================ Beast Center machines
## A black-and-white diner floor, two checks per tile.
func _checker_tex() -> Texture2D:
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	for y in 8:
		for x in 8:
			var on := (x / 4 + y / 4) % 2 == 0
			img.set_pixel(x, y, Color("#f2f2ee") if on else Color("#2a2a30"))
	return ImageTexture.create_from_image(img)


func _flat_mat(col: Color, glow := 0.0, metal := 0.0, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m


# ---------------------------------------------------------------- the kennel
## Pen tiles in reading order (pen i shows beast i of this barn's kennel) and the beasts standing in them.
var kennel_pens: Array = []
## The room's walls and furniture (room_builder.gd): tall furniture between the camera and the player fades out of the
## way (see its fade), and its doors swing open as you go through them (see _through_door).
var room_walls = null
## A house's stairs: where each of their tiles can be stepped onto from (RoomBuilder.stair_ways_in).
var stair_ways := {}
var _kennel_nodes: Array = []


## The key of this kennel barn's pens (GameState.kennel): the road it stands on.
func kennel_town() -> String:
	return String(map.get("building", {}).get("town", map.get("parent", "")))


## Puts each kennel beast in its pen (call again after adopting or dropping one off).
func refresh_kennel() -> void:
	for n in _kennel_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_kennel_nodes = []
	if kennel_pens.is_empty():
		return
	var pens: Array = GameState.kennel(kennel_town())
	for i in mini(pens.size(), kennel_pens.size()):
		var b = pens[i].get("beast", null)
		if b == null:
			continue
		var node := _beast_node(b.genes, 0.62)
		node.position = tile_pos(kennel_pens[i]) + Vector3(0, 0.12, -0.05)
		node.rotation.y = -PI / 2.0
		add_child(node)
		_kennel_nodes.append(node)


## The Beast Center's healing font, a relic rather than a machine: a carved stone basin on a fluted pedestal, a
## crystal hovering over it that brightens while it heals, and a rune stone per party beast set round its rim.
func _build_healer(center: Vector3) -> void:
	var root := Node3D.new()
	root.position = center + Vector3(0, 0, 0.04)
	add_child(root)
	var stone := RELIC_STONE
	var k := VBld.Kit.new()
	k.box("color", Vector3(0, 0.08, 0), Vector3(0.86, 0.16, 0.86), stone.darkened(0.2))
	k.box("color", Vector3(0, 0.2, 0), Vector3(0.7, 0.08, 0.7), stone.darkened(0.1))
	k.box("color", Vector3(0, 0.5, 0), Vector3(0.36, 0.56, 0.36), stone)
	for i in 4:
		var a := i * PI / 2.0 + PI / 4.0
		k.box("color", Vector3(cos(a) * 0.19, 0.5, sin(a) * 0.19), Vector3(0.08, 0.56, 0.08), stone.lightened(0.08))
	k.box("color", Vector3(0, 0.82, 0), Vector3(0.82, 0.12, 0.82), stone.lightened(0.04))
	# the basin's rim, round a pool of glowing water
	for side in [-1, 1]:
		k.box("color", Vector3(side * 0.37, 0.93, 0), Vector3(0.08, 0.1, 0.82), stone.darkened(0.05))
		k.box("color", Vector3(0, 0.93, side * 0.37), Vector3(0.66, 0.1, 0.08), stone.darkened(0.05))
	k.box("glow", Vector3(0, 0.89, 0), Vector3(0.66, 0.02, 0.66), HEAL_GLOW.darkened(0.35))
	var body := MeshInstance3D.new()
	body.mesh = k.mesh()
	root.add_child(body)
	root.set_meta("speech_bounds", AABB(Vector3(-0.43, 0, -0.43), Vector3(0.86, 1.75, 0.86)))
	# the crystal, turning slowly over the water: lit only while it heals
	var crystal := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 0.16
	cm.height = 0.52
	cm.radial_segments = 6
	cm.rings = 2
	crystal.mesh = cm
	var glass := _flat_mat(Color("#bff4e4"), 0.0, 0.1, 0.15)
	glass.emission_enabled = true
	glass.emission = Color.BLACK
	glass.emission_energy_multiplier = 1.0
	crystal.material_override = glass
	crystal.position = Vector3(0, 1.35, 0)
	root.add_child(crystal)
	spinners.append(crystal)
	# the rune stones, set round the rim facing the room
	var slots := []
	for i in 6:
		var s := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.08, 0.07, 0.03)
		s.mesh = sb
		s.material_override = _flat_mat(RUNE_DIM)
		s.position = Vector3(-0.3 + i * 0.12, 0.82, 0.425)
		root.add_child(s)
		slots.append(s)
	var l := OmniLight3D.new()
	l.light_color = HEAL_GLOW
	l.light_energy = 0.0
	l.omni_range = 2.5
	l.position = Vector3(0, 1.2, 0.8)
	root.add_child(l)
	machines["healer"] = {"node": root, "glass": glass, "slots": slots, "light": l}


## The relics' stone: the Beast Center's grey blocks (beast_temple.gd STONE), a shade lighter.
const RELIC_STONE := Color("#c6c2ba")


## A rune stone at rest (the healing font's, before and after it heals).
const RUNE_DIM := Color("#4a4250")


## The incubator: a warming cradle of carved stone with the egg resting in it, under a golden rune ring that turns
## slowly round it.
func _build_incubator(center: Vector3) -> void:
	var root := Node3D.new()
	# (raised on a pedestal, so the cradle shows over the nurse's counter in front of it)
	root.position = center + Vector3(0, 0.4, 0)
	add_child(root)
	var stone := RELIC_STONE
	var k := VBld.Kit.new()
	k.box("color", Vector3(0, -0.2, 0), Vector3(0.6, 0.4, 0.6), stone.darkened(0.12))
	k.box("color", Vector3(0, 0.08, 0), Vector3(0.72, 0.16, 0.72), stone.darkened(0.2))
	k.box("color", Vector3(0, 0.42, 0), Vector3(0.44, 0.52, 0.44), stone)
	k.box("color", Vector3(0, 0.72, 0), Vector3(0.68, 0.08, 0.68), stone.lightened(0.05))
	for side in [-1, 1]:
		k.box("color", Vector3(side * 0.3, 0.8, 0), Vector3(0.08, 0.1, 0.68), stone.darkened(0.05))
		k.box("color", Vector3(0, 0.8, side * 0.3), Vector3(0.52, 0.1, 0.08), stone.darkened(0.05))
	# warm embers in the cradle under the egg
	k.box("glow", Vector3(0, 0.77, 0), Vector3(0.5, 0.02, 0.5), Color("#ff9a4a"))
	k.box("glow", Vector3(0, 0.45, 0.225), Vector3(0.12, 0.16, 0.01), Color("#ffc860"))
	var egg_k := VBld.Kit.new()
	for i in 6:
		var wdt: float = [0.14, 0.22, 0.26, 0.26, 0.22, 0.14][i]
		egg_k.box("color", Vector3(0, 0.8 + i * 0.06, 0), Vector3(wdt, 0.06, wdt), Color("#fff4dc") if i % 3 != 1 else Color("#ffb070"))
	var base := MeshInstance3D.new()
	base.mesh = k.mesh()
	root.add_child(base)
	var egg := MeshInstance3D.new()
	egg.mesh = egg_k.mesh()
	root.add_child(egg)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.3
	tm.outer_radius = 0.34
	tm.rings = 24
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = _flat_mat(Color("#ffd870"), 1.6, 0.3, 0.4)
	ring.position = Vector3(0, 1.0, 0)
	ring.rotation = Vector3(0.35, 0, 0.2)
	root.add_child(ring)
	spinners.append(ring)
	machines["incubator"] = {"node": root, "ring": ring, "egg": egg}


## The storage reliquary (the Beast Center's storage, a relic rather than a terminal): a tall stone cabinet with an
## arched niche, where the spirit orbs of the beasts you've deposited float and glow.
func _build_reliquary(center: Vector3) -> void:
	var stone := RELIC_STONE
	var k := VBld.Kit.new()
	var c := center + Vector3(0, 0, -0.12)
	k.box("color", c + Vector3(0, 0.1, 0), Vector3(0.92, 0.2, 0.62), stone.darkened(0.2))
	k.box("color", c + Vector3(0, 0.95, 0), Vector3(0.8, 1.5, 0.52), stone)
	k.box("color", c + Vector3(0, 1.75, 0), Vector3(0.92, 0.14, 0.62), stone.lightened(0.05))
	k.box("color", c + Vector3(0, 1.88, 0), Vector3(0.5, 0.14, 0.4), stone.darkened(0.05))
	# the niche: dark, with a glowing arch over it
	k.box("color", c + Vector3(0, 0.95, 0.262), Vector3(0.5, 0.9, 0.01), Color("#241c2c"))
	k.box("glow", c + Vector3(0, 1.43, 0.265), Vector3(0.56, 0.05, 0.01), Color("#9ab8ff"))
	for side in [-1, 1]:
		k.box("glow", c + Vector3(side * 0.28, 0.95, 0.265), Vector3(0.04, 0.9, 0.01), Color("#9ab8ff"))
	# spirit orbs on little shelves in the niche
	for i in 3:
		k.box("color", c + Vector3(0, 0.62 + i * 0.28, 0.24), Vector3(0.46, 0.03, 0.06), stone.darkened(0.25))
		var orb := Color.from_hsv(0.55 + i * 0.12, 0.45, 1.0)
		k.box("glow", c + Vector3(-0.12 + i * 0.12, 0.7 + i * 0.28, 0.25), Vector3(0.09, 0.09, 0.05), orb)
	var mi := MeshInstance3D.new()
	mi.mesh = k.mesh()
	add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = Color("#9ab8ff")
	l.light_energy = 0.6
	l.omni_range = 2.0
	l.position = c + Vector3(0, 1.0, 0.6)
	add_child(l)


func _sparkles(at: Vector3, col: Color, amount := 60, life := 1.2, radius := 0.6) -> void:
	var p := CPUParticles3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.07, 0.07)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	qm.material = mat
	p.mesh = qm
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.75
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3(0, 1, 0)
	p.spread = 70.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0, -1.5, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var ramp := Gradient.new()
	ramp.set_color(0, col.lightened(0.4))
	ramp.set_color(1, Color(col, 0.0))
	p.color_ramp = ramp
	p.position = at
	add_child(p)
	p.emitting = true
	get_tree().create_timer(life + 0.5).timeout.connect(p.queue_free)


## Plays when an egg hatches at the counter: the incubator glows and sparkles.
func play_hatch_fx() -> void:
	if not machines.has("incubator"):
		return
	var m: Dictionary = machines["incubator"]
	var node: Node3D = m["node"]
	_sparkles(node.position + Vector3(0, 1.0, 0), Color("#ffd870"), 90, 1.4, 0.45)
	_sparkles(node.position + Vector3(0, 1.0, 0), Color("#ffffff"), 40, 0.9, 0.3)
	var l := OmniLight3D.new()
	l.light_color = Color("#ffe08a")
	l.light_energy = 3.0
	l.omni_range = 3.0
	l.position = node.position + Vector3(0, 1.2, 0.3)
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 1.2)
	tw.tween_callback(l.queue_free)
	var egg: Node3D = m["egg"]
	var tw2 := create_tween()
	for i in 4:
		tw2.tween_property(egg, "rotation:z", 0.25 if i % 2 == 0 else -0.25, 0.07)
	tw2.tween_property(egg, "rotation:z", 0.0, 0.07)


## The healing animation: a lamp lights up for each party beast, then the chamber's glass glows, swelling and ebbing
## in pulses, sparkles flying, until the beasts are well again and the glow fades away.
func play_heal_fx(count: int) -> void:
	if not machines.has("healer"):
		return
	var m: Dictionary = machines["healer"]
	var node: Node3D = m["node"]
	var slots: Array = m["slots"]
	var lit := _flat_mat(HEAL_GLOW, 2.5)
	for i in mini(count, slots.size()):
		(slots[i] as MeshInstance3D).material_override = lit
		Sfx.play_tone("blip", 1.0 + i * 0.12, 4.0)
		await get_tree().create_timer(0.22).timeout
	# the glass's own glow (its hex seams) stays under the colour poured over it
	var gm: StandardMaterial3D = m["glass"]
	var light: OmniLight3D = m["light"]
	Sfx.play("heal")
	if gm != null:
		create_tween().tween_property(gm, "emission", HEAL_GLOW, 0.35)
	for t in 3:
		var tw := create_tween().set_trans(Tween.TRANS_SINE)
		if gm != null:
			tw.tween_property(gm, "emission_energy_multiplier", 1.6, 0.3)
		tw.parallel().tween_property(light, "light_energy", 1.8, 0.3)
		if gm != null:
			tw.tween_property(gm, "emission_energy_multiplier", 0.6, 0.3)
		tw.parallel().tween_property(light, "light_energy", 0.6, 0.3)
		_sparkles(node.position + Vector3(0, 0.9, 0.45), HEAL_GLOW, 25, 0.9, 0.3)
		await tw.finished
	var down := create_tween().set_trans(Tween.TRANS_SINE)
	if gm != null:
		down.tween_property(gm, "emission", Color.BLACK, 0.6)
		down.parallel().tween_property(gm, "emission_energy_multiplier", 1.0, 0.6)
	down.parallel().tween_property(light, "light_energy", 0.0, 0.6)
	for s in slots:
		(s as MeshInstance3D).material_override = _flat_mat(RUNE_DIM)
	_sparkles(node.position + Vector3(0, 0.9, 0.45), Color("#ffffff"), 50, 1.0, 0.5)
	await down.finished


# ================================================================ interiors
## A scenery model (voxel_manifest.gd) stretched to `size` (width, height, depth), standing on the floor at `center`.
func _room_model(name: String, center: Vector3, size: Vector3) -> Node3D:
	var m: Mesh = VA.mesh(name)
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = m
	var bb := m.get_aabb()
	mi.scale = Vector3(size.x / maxf(bb.size.x, 0.001), size.y / maxf(bb.size.y, 0.001), size.z / maxf(bb.size.z, 0.001))
	mi.position = center - Vector3(bb.get_center().x * mi.scale.x, bb.position.y * mi.scale.y, bb.get_center().z * mi.scale.z)
	add_child(mi)
	return mi


## The same for a piece of the interior pack (assets/interiors).
func _room_model_interior(name: String, center: Vector3, size: Vector3) -> Node3D:
	var m := RoomBuilder.piece(name)
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = m
	var bb := m.get_aabb()
	mi.scale = Vector3(size.x / maxf(bb.size.x, 0.001), size.y / maxf(bb.size.y, 0.001), size.z / maxf(bb.size.z, 0.001))
	mi.position = center - Vector3(bb.get_center().x * mi.scale.x, bb.position.y * mi.scale.y, bb.get_center().z * mi.scale.z)
	add_child(mi)
	return mi


## The kilim closest in colour to `col`.
func _rug_pattern(col: Color) -> String:
	var best := "rug_red"
	var best_d := INF
	for k in RUG_PATTERNS:
		var c := Color(RUG_PATTERNS[k])
		var d := Vector3(c.r - col.r, c.g - col.g, c.b - col.b).length_squared() + pow(wrapf(c.h - col.h + 0.5, 0.0, 1.0) - 0.5, 2.0) * 0.5
		if d < best_d:
			best_d = d
			best = k
	return best


## Under an open-air roof: the deck's edge, the tower dropping away beneath it, and the town far below
## (fields, rooftops and trees in the haze, with a few clouds drifting past at eye level).
func _build_tower_drop(k: VBld.Kit, w: int, h: int, deck_col: Color, rng: RandomNumberGenerator) -> void:
	var st: Dictionary = VBld.STYLES.get(biome.get("style", "town"), VBld.STYLES["town"])
	var mid := Vector3(w / 2.0, 0, h / 2.0)
	var drop := 8.0
	k.box("planks", mid + Vector3(0, -0.15, 0), Vector3(w, 0.3, h), deck_col.darkened(0.3))
	k.box(String(st["wall"][0]), mid + Vector3(0, -drop / 2.0 - 0.3, 0), Vector3(w - 3.0, drop, h - 3.0), Color(st["wall"][1]))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var corner := mid + Vector3(sx * (w - 3.0) / 2.0, -drop / 2.0 - 0.3, sz * (h - 3.0) / 2.0)
			k.box("color", corner, Vector3(0.3, drop, 0.3), Color(st["trim"]))
			# a bracket under each corner of the deck
			k.box("color", corner + Vector3(sx * 0.6, drop / 2.0 - 0.5, sz * 0.6), Vector3(1.2, 0.2, 0.2), Color(st["trim"]))
	k.box("color", mid + Vector3(0, -drop - 0.4, 0), Vector3(140, 0.2, 140), Color(biome["ground"]))
	for i in 70:
		var a := rng.randf() * TAU
		var r := rng.randf_range(8.0, 40.0)
		var p := mid + Vector3(cos(a) * r, -drop - 0.3, sin(a) * r)
		if rng.randf() < 0.45:
			var roof := Color(st["roof"][1]).lerp(Color.from_hsv(rng.randf(), 0.4, 0.7), 0.3)
			k.box("color", p + Vector3(0, 0.4, 0), Vector3(1.6, 0.8, 1.4), Color(st["wall"][1]))
			k.box("color", p + Vector3(0, 0.95, 0), Vector3(1.8, 0.3, 1.6), roof)
		else:
			k.box("color", p + Vector3(0, 0.6, 0), Vector3(1.0, 1.2, 1.0), Color(biome["ground"]).darkened(0.35))
	for i in 7:
		var a2 := rng.randf() * TAU
		var r2 := rng.randf_range(7.0, 14.0)
		var cp := mid + Vector3(cos(a2) * r2, rng.randf_range(-4.5, -1.5), sin(a2) * r2)
		for j in 3:
			k.box("color", cp + Vector3(j * 0.7 - 0.7, rng.randf_range(-0.1, 0.2), rng.randf_range(-0.3, 0.3)), Vector3(1.1, 0.45, 0.8), Color("#f4f8ff"))


func _build_room() -> void:
	var room: Dictionary = map["room"]
	var b: Dictionary = map["building"]
	var w: int = map["w"]
	var h: int = map["h"]
	var key: String = map["room_key"]
	var wall_col := Color(str(room.get("wall", "#e8d8c0")))
	var rug_col := Color(str(room.get("rug", "#a04040")))
	var dark: bool = bool(room.get("dark", false)) or key.begins_with("crypt") or key in ["hideout", "temple_fire"]
	# an open-air room (the Sky Tower's roof): sky and sunshine, railings instead of walls
	var open_air: bool = room.get("open", false)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0d0a10")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#fff0dc") if not dark else Color("#8a7aa8")
	# (a little low, so windows, lamps and wall lights shape the room: the user's 2026-11-16 direction)
	env.ambient_light_energy = 0.42 if not dark else 0.35
	# the temples are dark, lit by their torches and candles (room_builder.gd _pilasters, temple_lights.gd)
	var temple: bool = key.begins_with("temple") or room.get("temple", false)
	if temple:
		env.ambient_light_color = Color("#7c88a8")
		env.ambient_light_energy = 0.26 if not room.has("round") else 0.14
	if key.begins_with("well_") or (key.begins_with("church_") and dark):
		# the well's caves (and the church's dark undercroft) are lit by their wall torches (well_cave.gd _torches),
		# with mist over the caves' floors; the whitewashed nave keeps the day's light
		env.ambient_light_color = Color("#8e98aa")
		env.ambient_light_energy = 0.2
		preload("res://scripts/gfx/well_cave.gd").environment_fog(env, key)
	if room.get("parlour", false):
		# a fortune teller's parlour: curtains drawn, a dim violet hush, lit by its candles and the crystal ball
		env.ambient_light_color = Color("#8a74b8")
		env.ambient_light_energy = 0.2
	if open_air:
		env.background_mode = Environment.BG_SKY
		env.sky = OutdoorLight.sky(biome)
		OutdoorLight.ambient(env, biome)
		# haze only on the town far below, not on the platform
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_light_color = Color(biome["sky_hz"])
		env.fog_density = 0.75
		env.fog_depth_begin = 18.0
		env.fog_depth_end = 70.0
		env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 2.2
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_hdr_threshold = 1.15
	env.ssao_enabled = RenderingServer.get_current_rendering_method() != "mobile"
	env.ssao_intensity = 1.8
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	if open_air:
		OutdoorLight.grade(env)
	# the room's fog (DunGen's Fog, 1-10): one haze over the room, in its own wall colour, paled
	RoomFog.apply(env, room)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#ffe8c8") if not open_air else Color(biome["sun"])
	sun.light_energy = (0.45 if not dark else 0.15) if not open_air else OutdoorLight.sun_energy(biome)
	if temple:
		sun.light_energy = 0.1
	elif key.begins_with("well_"):
		sun.light_energy = 0.07
		# (a fill light: it stays out of the caves' volumetric mist, which only the torches light)
		sun.light_volumetric_fog_energy = 0.0
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-60, 20, 0)
	if open_air:
		OutdoorLight.aim(sun)
	else:
		# 008b: approved indoor coverage; 20 units clips the hero's shadow near a doorway.
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 30.0
	add_child(sun)
	# floors, walls, doors, windows, furniture and a light per room (an open-air roof keeps its deck and railings)
	room_walls = null
	if not open_air or RoomBuilder.has_flights(map):
		if _cooperative_build:
			# (a step at a time: a film set's room goes up behind the creator's swirl without stopping it turning)
			room_walls = await RoomBuilder.build_sliced(map, self, int(b["seed"]), {"checker": _checker_tex()}, _build_checkpoint)
		else:
			room_walls = RoomBuilder.build(map, self, int(b["seed"]), {"checker": _checker_tex()})
	if key == "ceo_4":
		var company_sign := CompanyBrand.sign_node(4.2)
		company_sign.position = Vector3(7.5, 1.8, 0.63)
		add_child(company_sign)
	stair_ways = RoomBuilder.stair_ways_in(map)
	if room.has("fountain_rect"):
		Sanctuary.build(self, room, _pool_water_mat(Color(room["fountain_tint"])))
	if room.has("round") and room_walls != null:
		RoundChamber.build(self, map, _pool_water_mat(), room_walls.stone, room_walls._inlay_colour())
	var k := VBld.Kit.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1, 1)
	var floors := {"wood": [], "tile": [], "rug": [], "ring": [], "lava": []}
	var stone_floor: bool = dark or key.begins_with("temple") or key == "cathedral"
	var main_floor := "tile" if map["floor"] == "tile" or stone_floor else "wood"
	var wall_tex := "plaster" if not dark else "stone_dark"
	if key.begins_with("temple") or key == "cathedral":
		wall_tex = "stone"
	elif key.begins_with("ceo"):
		wall_tex = "brick"
	var rng := RandomNumberGenerator.new()
	rng.seed = int(b["seed"])
	var pools := []
	var dk := Color("#5a3a26")
	var lw := Color("#a8784a")
	var stone := Color("#b8b0a0") if not dark else Color("#6a6670")
	# the Beast Center diner: red vinyl and chrome instead of wood
	var diner: bool = room.get("checker", false)
	var vinyl := Color("#d8283a")
	var chrome := Color("#e0e4ea")
	for y in h:
		for x in w:
			var c := MapGen.get_t(map, x, y)
			var center := Vector3(x + 0.5, 0, y + 0.5)
			var fxf := _xf(center + Vector3(0, 0.01, 0))
			match c:
				MapGen.IWALL, MapGen.IWINDOW when open_air:
					# the platform's edge: deck boards, a low curb, a post and rails to the next posts along
					floors["wood"].append(fxf)
					k.box("planks", center + Vector3(0, 0.08, 0), Vector3(1.0, 0.16, 1.0), wall_col.darkened(0.15))
					k.box("color", center + Vector3(0, 0.5, 0), Vector3(0.1, 0.8, 0.1), wall_col.darkened(0.35))
					for d in [Vector2i(1, 0), Vector2i(0, 1)]:
						if MapGen.get_t(map, x + d.x, y + d.y) in [MapGen.IWALL, MapGen.IWINDOW]:
							var along := Vector3(d.x, 0, d.y)
							for ry in [0.45, 0.85]:
								k.box("color", center + along * 0.5 + Vector3(0, ry, 0), Vector3(0.06, 0.06, 0.06) + along * 0.94, wall_col.darkened(0.35))
					continue
				MapGen.IWALL, MapGen.IWINDOW, MapGen.IDOOR, MapGen.LOCKED, MapGen.FURN, MapGen.IVOID, MapGen.IDIAG_A, MapGen.IDIAG_B:
					continue
				MapGen.RUG, MapGen.MAT:
					if not open_air:
						continue
					floors["rug"].append(fxf)
					# a dark woven border round the edge of each rug
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						if MapGen.get_t(map, x + d.x, y + d.y) != c:
							var along := Vector3(absf(d.y), 0, absf(d.x))
							k.box("color", center + Vector3(d.x * 0.45, 0.018, d.y * 0.45), Vector3(0.1, 0.02, 0.1) + along * 0.9, rug_col.darkened(0.45))
					continue
				MapGen.RING:
					floors["ring"].append(fxf)
					continue
				MapGen.IFLOOR:
					if open_air:
						floors["tile" if stone_floor else "wood"].append(fxf)
					continue
				MapGen.ITILE:
					if open_air:
						floors["tile"].append(fxf)
					continue
				MapGen.MIST:
					# (the wild beasts' tile: they hide here, the room's own "fog" hazes it with the rest of the room)
					if open_air:
						floors[main_floor].append(fxf)
					continue
				MapGen.LAVA:
					floors["lava"].append(_xf(center + Vector3(0, -0.05, 0)))
					continue
				MapGen.WATER:
					pools.append(Vector2i(x, y))
					continue
				MapGen.STAIRS_UP:
					if open_air:
						floors[main_floor].append(fxf)
					if RoomBuilder.has_flights(map):
						# a house's stairs are the room builder's (room_builder.gd _stairs)
						continue
					for i in 4:
						var sy := (i + 1) * 0.18
						k.box("stone", center + Vector3(0, sy / 2.0, 0.375 - i * 0.25), Vector3(1, sy, 0.25), stone)
					continue
				MapGen.STAIRS_DOWN:
					if RoomBuilder.has_flights(map):
						continue
					if open_air:
						floors[main_floor].append(fxf)
					if map.get("stage", false):
						continue
					k.box("color", center + Vector3(0, 0.015, 0), Vector3(0.9, 0.02, 0.9), Color("#1a1420"))
					for i in 3:
						k.box("stone", center + Vector3(0, 0.03, -0.3 + i * 0.3), Vector3(0.9, 0.04, 0.12), stone.darkened(0.4))
					continue
			# the room builder draws the floor under everything else, and the furniture
			if not open_air:
				if c in MapLoader.FURNITURE_CODES or map.get("furniture", {}).has(Vector2i(x, y)):
					continue
			else:
				# furniture stands on the floor around it
				match MapLoader.floor_around(map, Vector2i(x, y), -1):
					MapGen.RUG:
						floors["rug"].append(fxf)
					MapGen.IFLOOR:
						floors["tile" if stone_floor else "wood"].append(fxf)
					MapGen.ITILE:
						floors["tile"].append(fxf)
					_:
						floors[main_floor].append(fxf)
			match c:
				MapGen.HEALER:
					_build_healer(center)
				MapGen.INCUBATOR:
					_build_incubator(center)
				MapGen.KENNEL:
					# a straw bed behind a little picket fence; the beast in it comes from this barn's kennel
					k.box("color", center + Vector3(0, 0.05, -0.05), Vector3(0.9, 0.1, 0.8), Color("#e0c060"))
					k.box("color", center + Vector3(0, 0.11, -0.05), Vector3(0.7, 0.04, 0.6), Color("#c8a040"))
					for side in [-1, 1]:
						k.box("pat_wood", center + Vector3(side * 0.46, 0.25, 0), Vector3(0.06, 0.5, 0.9), Color.WHITE)
					for px in [-0.36, -0.12, 0.12, 0.36]:
						k.box("pat_wood", center + Vector3(px, 0.2, 0.44), Vector3(0.08, 0.4, 0.06), Color.WHITE)
					k.box("pat_wood", center + Vector3(0, 0.3, 0.44), Vector3(0.9, 0.06, 0.05), Color.WHITE)
					kennel_pens.append(Vector2i(x, y))
				MapGen.COUNTER when open_air:
					if diner:
						k.box("color", center + Vector3(0, 0.475, 0), Vector3(1.0, 0.95, 0.9), vinyl)
						k.box("color", center + Vector3(0, 0.2, 0.46), Vector3(1.0, 0.12, 0.02), chrome)
						k.box("tin", center + Vector3(0, 0.98, 0), Vector3(1.02, 0.08, 0.95), chrome)
					elif open_air:
						k.box("pat_planks", center + Vector3(0, 0.475, 0), Vector3(1.0, 0.95, 0.9), Color.WHITE)
						k.box("pat_wood", center + Vector3(0, 0.98, 0), Vector3(1.02, 0.08, 0.95), Color.WHITE)
				MapGen.SHELF:
					k.box("planks", center + Vector3(0, 0.95, -0.2), Vector3(1.0, 1.9, 0.55), dk)
					k.box("pat_shelf_%d" % rng.randi_range(0, 2), center + Vector3(0, 0.95, 0.085), Vector3(0.9, 1.8, 0.02), Color.WHITE)
				MapGen.BOOKSHELF:
					k.box("planks", center + Vector3(0, 1.15, -0.18), Vector3(1.0, 2.3, 0.6), dk)
					# rows of books from the seamless pattern sheet
					k.box("pat_books_%d" % rng.randi_range(0, 2), center + Vector3(0, 1.12, 0.125), Vector3(0.92, 2.16, 0.02), Color.WHITE)
				MapGen.TABLE:
					k.box("pat_wood" if not diner else "tin", center + Vector3(0, 0.7, 0), Vector3(0.9, 0.08, 0.9), Color.WHITE if not diner else chrome)
					k.box("color", center + Vector3(0, 0.33, 0), Vector3(0.12, 0.66, 0.12), dk if not diner else chrome.darkened(0.3))
					if rng.randf() < 0.6:
						k.box("color", center + Vector3(rng.randf_range(-0.2, 0.2), 0.83, rng.randf_range(-0.2, 0.2)), Vector3(0.16, 0.18, 0.16), Color.from_hsv(rng.randf(), 0.5, 0.9))
				MapGen.STOOL:
					k.box("pat_wood", center + Vector3(0, 0.225, 0), Vector3(0.4, 0.45, 0.4), Color.WHITE)
				MapGen.PLANT:
					k.box("color", center + Vector3(0, 0.2, 0), Vector3(0.45, 0.4, 0.45), Color("#b0603a"))
					var pm := MeshInstance3D.new()
					pm.mesh = VP.bush("#4f9a3a", 1)
					pm.scale = Vector3(0.55, 0.7, 0.55)
					pm.position = center + Vector3(0, 0.4, 0)
					add_child(pm)
				MapGen.BED:
					k.box("planks", center + Vector3(0, 0.175, 0), Vector3(0.95, 0.35, 0.95), dk)
					k.box("pat_quilt_%d" % rng.randi_range(0, 2), center + Vector3(0, 0.43, 0.08), Vector3(0.9, 0.18, 0.75), Color.WHITE)
					k.box("color", center + Vector3(0, 0.45, -0.33), Vector3(0.7, 0.14, 0.22), Color("#f4f0e8"))
				MapGen.FIREPLACE:
					continue # Approved two-tile hearths and their light are built by RoomBuilder.
				MapGen.ALTAR:
					if room.get("blocks", false):
						# the Beast Center's merge altar: a stepped plinth of its smooth grey stone
						k.box("color", center + Vector3(0, 0.1, 0), Vector3(0.95, 0.2, 0.95), RELIC_STONE.darkened(0.2))
						k.box("color", center + Vector3(0, 0.5, 0), Vector3(0.75, 0.6, 0.75), RELIC_STONE)
						k.box("color", center + Vector3(0, 0.85, 0), Vector3(0.9, 0.1, 0.9), RELIC_STONE.lightened(0.05))
					else:
						k.box("stone", center + Vector3(0, 0.45, 0), Vector3(0.95, 0.9, 0.95), stone)
					var gem := MeshInstance3D.new()
					var prism := PrismMesh.new()
					prism.size = Vector3(0.35, 0.5, 0.35)
					gem.mesh = prism
					var gc := Color(b.get("glow", "#ffd870"))
					var gmat := StandardMaterial3D.new()
					gmat.albedo_color = gc
					gmat.emission_enabled = true
					gmat.emission = gc
					gmat.emission_energy_multiplier = 3.0
					gem.material_override = gmat
					gem.position = center + Vector3(0, 1.35, 0)
					add_child(gem)
					spinners.append(gem)
					var al := OmniLight3D.new()
					al.light_color = gc
					al.light_energy = 1.2
					al.omni_range = 3.5
					al.position = center + Vector3(0, 1.4, 0.3)
					add_child(al)
				MapGen.BOARD:
					k.box("planks", center + Vector3(0, 1.3, -0.42), Vector3(1.0, 1.4, 0.1), lw)
					for i in 5:
						k.box("color", center + Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(0.8, 1.8), -0.36), Vector3(0.22, 0.26, 0.02), Color("#f4eedc"))
				MapGen.TERMINAL when room.get("ancient", false):
					_build_reliquary(center)
				MapGen.TERMINAL when open_air:
					k.box("tin", center + Vector3(0, 0.75, -0.1), Vector3(0.8, 1.5, 0.6), Color("#8a96a8"))
				MapGen.PILLAR:
					# the castle kit's round stone pillar, floor to ceiling (fading like the walls when it's in the way)
					# (in an ancient temple, of its own pale stone and engaged: set back against the wall beside it)
					var ancient: bool = room_walls != null and room_walls.ancient
					var at := center
					if ancient:
						for d in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0)]:
							if MapGen.get_t(map, x + d.x, y + d.y) == MapGen.IWALL:
								at += Vector3(d.x, 0, d.y) * 0.5
					var pil := _room_model("stone_pillar_dark" if dark else "stone_pillar", at, Vector3(0.7, 2.85, 0.7))
					if pil != null and ancient:
						_paint(pil, room_walls.stone.lightened(0.08))
					if pil != null and room_walls != null:
						room_walls.add_prop([pil], Vector2i(x, y), Vector2.ONE)
				MapGen.EXHIBIT:
					# a short round stone plinth (the same pillar, cut down) with the beast on top
					_room_model("stone_pillar_dark" if dark else "stone_pillar", center, Vector3(0.72, 0.7, 0.72))
					var race: int = map["exhibits"].get(Vector2i(x, y), 0)
					# (a new beast holding still, on show)
					var ex: Node3D = BeastModel.rig(RaceDB.genes(race), 0.45)
					if ex != null:
						ex.hold()
					else:
						var em := MeshInstance3D.new()
						em.mesh = VB.mesh(RaceDB.genes(race))
						em.scale = Vector3(0.45, 0.45, 0.45)
						ex = em
					# Display beasts present their faces to the audience, like the rest of the set.
					ex.rotation.y = 0.0
					ex.position = center + Vector3(0, 0.7, 0)
					add_child(ex)
				MapGen.ORGAN:
					k.box("planks", center + Vector3(0, 0.65, -0.1), Vector3(1.0, 1.3, 0.7), Color("#2a1a1a"))
					k.box("color", center + Vector3(0, 0.9, 0.3), Vector3(1.0, 0.06, 0.25), Color("#f4f0e8"))
				MapGen.BENCH:
					if diner:
						k.box("color", center + Vector3(0, 0.225, 0), Vector3(1.0, 0.45, 0.7), vinyl)
						k.box("color", center + Vector3(0, 0.62, 0), Vector3(1.0, 0.5, 0.18), vinyl.darkened(0.1))
					else:
						k.box("pat_planks", center + Vector3(0, 0.225, 0), Vector3(1.0, 0.45, 0.7), Color.WHITE)
				MapGen.FOUNTAIN:
					k.box("stone", center + Vector3(0, 0.175, 0), Vector3(1.0, 0.35, 1.0), stone)
					k.box("glow", center + Vector3(0, 0.36, 0), Vector3(0.8, 0.05, 0.8), Color("#4aa8ff"))
				MapGen.CRYSTAL:
					# the square wooden table (the user's 2026-11-16 direction), the crystal ball glowing on a little
					# brass stand in its middle and a candle at one corner
					var top := 0.74
					var tmesh := RoomBuilder.piece("kk_table_small")
					if tmesh != null:
						var tm := MeshInstance3D.new()
						tm.mesh = tmesh
						tm.position = center
						add_child(tm)
						top = tmesh.get_aabb().end.y
					var stand := MeshInstance3D.new()
					var cyl := CylinderMesh.new()
					cyl.top_radius = 0.1
					cyl.bottom_radius = 0.13
					cyl.height = 0.07
					cyl.radial_segments = 12
					stand.mesh = cyl
					stand.material_override = RoomBuilder.surface("wall_plaster", Color("#c99a3a"))
					stand.position = center + Vector3(0, top + 0.035, 0)
					add_child(stand)
					add_child(RoomBuilder.candle(center + Vector3(0.28, top, 0.22), 0.16, 0.045))
					var ball := MeshInstance3D.new()
					var sph := SphereMesh.new()
					sph.radius = 0.16
					sph.height = 0.32
					sph.radial_segments = 16
					sph.rings = 10
					ball.mesh = sph
					var bm := StandardMaterial3D.new()
					bm.albedo_color = Color("#9affff")
					bm.emission_enabled = true
					bm.emission = Color("#5adcff")
					bm.emission_energy_multiplier = 1.6
					ball.material_override = bm
					ball.position = center + Vector3(0, top + 0.07 + 0.14, 0)
					add_child(ball)
					var cl := OmniLight3D.new()
					cl.light_color = Color("#7affff")
					cl.light_energy = 0.9
					cl.omni_range = 2.6
					cl.position = center + Vector3(0, top + 0.45, 0)
					add_child(cl)
	if open_air:
		_build_tower_drop(k, w, h, wall_col, rng)
	var mi := MeshInstance3D.new()
	mi.mesh = k.mesh()
	add_child(mi)
	_multimesh(plane, floors["wood"], RoomBuilder.floor_surface("floor_wood_2"), false)
	_multimesh(plane, floors["tile"], RoomBuilder.floor_surface("checker" if diner else "floor_stone" if stone_floor else "floor_tiles"), false)
	_multimesh(plane, floors["rug"], _tex_mat(load(VT.PATTERN_DIR + _rug_pattern(rug_col) + ".png")), false)
	_multimesh(plane, floors["ring"], RoomBuilder.floor_surface("floor_ring"), false)
	var lm := _tex_mat(VT.terrain("lava", "#ff6a20"))
	lm.emission_enabled = true
	lm.emission_texture = lm.albedo_texture
	lm.emission_energy_multiplier = 1.6
	water_mats.append(lm)
	_multimesh(plane, floors["lava"], lm, false)
	if not Elev.has(map) or room.has("dais"):
		_build_pools(pools)
	elif room.has("water_levels"):
		tide = TideWater.new()
		add_child(tide)
		tide.build(map, _pool_water_mat(), GameState.flags, room_walls)


## The room's floods or falls changed under you (a water puzzle): brings its tiles and ways out up to date, without
## reloading it, and any wild beast caught under a new fall is gone.
func refresh_tide() -> void:
	var fresh := MapLoader.load_map(map_id, GameState.flags)
	map["grid"] = fresh["grid"]
	map["exits"] = fresh["exits"]
	map["spawns"] = fresh["spawns"]
	map["spawn_face"] = fresh["spawn_face"]
	map["flood_wet"] = fresh["flood_wet"]
	for w in wilds.duplicate():
		if not _walkable(w["pos"]):
			_remove_wild(w)


## Paints every mesh under `node` one smooth colour.
func _paint(node: Node, col: Color) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.95
	for mi in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
		(mi as MeshInstance3D).material_override = m


## A room's pools of water (a temple's channels and basins): sunk below the floor in stone, a pale curb round the
## edge, and the animated water of the outdoors on top. A flooded room turns the curb off ("pool_curb": false) and
## can brim its water to the floor ("pool_surface").
const POOL_DEPTH := 0.55
const POOL_SURFACE := -0.14


func _build_pools(pools: Array) -> void:
	if pools.is_empty():
		return
	var wet := {}
	for p in pools:
		wet[p] = true
	var room: Dictionary = map.get("room", {})
	var k := VBld.Kit.new()
	var verts := PackedVector3Array()
	var tint: Color = Color(str(room.get("pool_tint", "#2aa0d0")))
	var surface := float(room.get("pool_surface", POOL_SURFACE))
	var curb_on := bool(room.get("pool_curb", true))
	# smooth pale stone, no grain (the temple's sandstone)
	var curb := RoomBuilder.SANDSTONE.lightened(0.12)
	for p: Vector2i in pools:
		var c := Vector3(p.x + 0.5, 0, p.y + 0.5)
		k.box("color", c + Vector3(0, -POOL_DEPTH - 0.03, 0), Vector3(1.0, 0.06, 1.0), Color("#2f5866"))
		if curb_on:
			for d in FOUR_WAYS:
				if wet.has(p + d):
					continue
				var out := Vector3(d.x, 0, d.y)
				var along := Vector3(absf(d.y), 0, absf(d.x))
				k.box("color", c + out * 0.47 + Vector3(0, -POOL_DEPTH / 2.0, 0), Vector3(0.06, POOL_DEPTH, 0.06) + along * 0.94, curb.darkened(0.3))
				k.box("color", c + out * 0.46 + Vector3(0, 0.04, 0), Vector3(0.12, 0.08, 0.12) + along * 0.98, curb)
		var y := surface
		verts.append_array([Vector3(p.x, y, p.y), Vector3(p.x + 1, y, p.y), Vector3(p.x + 1, y, p.y + 1),
			Vector3(p.x, y, p.y), Vector3(p.x + 1, y, p.y + 1), Vector3(p.x, y, p.y + 1)])
	var basin := MeshInstance3D.new()
	basin.mesh = k.mesh()
	add_child(basin)
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var wm := ArrayMesh.new()
	wm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var water := MeshInstance3D.new()
	water.mesh = wm
	water.material_override = _pool_water_mat(tint)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


## The animated water of a room's pools (a room may darken its water with "pool_tint").
func _pool_water_mat(tint := Color("#2aa0d0")) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WaterShader
	mat.set_shader_parameter("frames", VT.frames("water"))
	mat.set_shader_parameter("frame_count", float(VT.WATER_FRAMES))
	mat.set_shader_parameter("fps", 6.0)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("opacity", 0.84)
	mat.set_shader_parameter("glow", 0.0)
	mat.set_shader_parameter("drift", Vector2(0.0, 0.03))
	return mat


# ================================================================ bird courier
## Only ordinary open-air towns and roads qualify; temple/dungeon maps never do.
func courier_open_sky() -> bool:
	return not interior and map.get("kind", "") in ["town", "route"]

func courier_landing_tile() -> Vector2i:
	for direction in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		var q: Vector2i = player_pos + direction
		if not _can_step(player_pos, q) or map["exits"].has(q) or stair_ways.has(q) or Elev.ramp_dir(map, q) != Vector2i.ZERO:
			continue
		if absf(Elev.surface(map, q) - Elev.surface(map, player_pos)) > 0.01:
			continue
		var occupied := false
		for w in wilds:
			var from: Vector3 = w.get("from", Vector3.INF)
			if w["pos"] == q or (w.get("moving", false) and Vector2i(floori(from.x), floori(from.z)) == q):
				occupied = true
		if not occupied:
			return q
	return Vector2i(-1, -1)

func _courier_tick(delta: float) -> void:
	if GameState.courier_request.is_empty() or not courier_open_sky() or busy or frozen or UI.busy() or not _climb.is_empty():
		return
	if GameState.main == null or GameState.main.in_battle:
		return
	GameState.courier_left = maxf(0.0, GameState.courier_left - delta)
	if GameState.courier_left > 0.0 or moving:
		return
	var tile := courier_landing_tile()
	if tile.x >= 0:
		_courier_arrive(tile)

func _courier_arrive(tile: Vector2i) -> void:
	busy = true
	frozen = true
	_clear_path()
	courier_bird = BeastModel.rig(RaceDB.genes(RaceDB.of_form("generated_grey_owl_air_3")), 1.9)
	add_child(courier_bird)
	BeastModel.pose_mounted(courier_bird)
	var land := tile_pos(tile)
	courier_bird.position = land + Vector3(5, 8, -4)
	courier_employee = VPer.build({"model": "tf62", "shirt": "#3a6ad8", "pants": "#303848", "hat": "#3a6ad8"})
	add_child(courier_employee)
	VPer.set_pose(courier_employee, "sit", 0.36, true)
	_courier_face(Vector2i(-1, 1))
	courier_employee.position = BeastModel.mounted_seat(courier_bird) - Vector3(0, 0.36, 0)
	Sfx.play("bird_cry")
	Sfx.play("fly")
	var swoop := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	swoop.tween_property(courier_bird, "position", land, 1.3)
	await swoop.finished
	_courier_face(player_pos - tile)
	var flying := await Courier.visit(self, courier_employee)
	if is_instance_valid(courier_bird):
		await courier_takeoff()
	busy = false
	frozen = flying

## Shared by the visitor's departure and a booked flight, which then uses Places.fly_to.
func courier_takeoff() -> void:
	if not is_instance_valid(courier_bird):
		return
	_courier_face(Vector2i(-1, -1))
	Sfx.play("fly")
	var leave := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	leave.tween_property(courier_bird, "position", courier_bird.position + Vector3(-5, 8, -4), 1.1)
	await leave.finished
	courier_bird.queue_free()
	courier_employee.queue_free()
	courier_bird = null
	courier_employee = null


## Beast meshes face +X; people face +Z. Convert the same world direction for both.
func _courier_face(direction: Vector2i) -> void:
	courier_bird.rotation.y = atan2(-float(direction.y), float(direction.x))
	VPer.face(courier_employee, direction)
