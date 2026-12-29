extends Node3D
## The state of world.gd: its signals, constants, variables, inner classes and static functions, and stand-ins for
## the functions that one part calls and a later part defines. The parts extend each other in this order:
## world_base.gd -> world_landscape.gd -> world_scenery.gd -> world_characters.gd -> world_movement.gd -> world_roaming.gd -> world.gd.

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
const DockBuilder = preload("res://scripts/gfx/dock_builder.gd")
const Creole = preload("res://scripts/gfx/creole_builder.gd")
const Frontier = preload("res://scripts/gfx/frontier_builder.gd")
const AdobeTown = preload("res://scripts/gfx/adobe_town.gd")
const CastleExterior = preload("res://scripts/gfx/castle_exterior.gd")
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
## Rugs are woven kilims from the seamless pattern sheet (tools/bake/build_patterns.py): each room gets the one closest to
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


static func clear_scenery_cache() -> void:
	for state in _scenery_cache.values():
		(state["root"] as Node3D).free()
	_scenery_cache.clear()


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


## The healing spring (a room's "hot_tub" fixtures, hotel_spa.gd): you stand in it this far down, the water round your
## middle, and climb in and out only by its front steps, over its rim (SPA_RIM above the floor).
const SPA_SINK := 0.2
const SPA_RIM := 0.54


## How far tile p's ground stands above its level: Terrain.LIFT on the grass (the turf is a pillow on the ground), 0 on
## paths, sand, paving and ramps. (`_lifts`: per tile, from _build_terrain.)
var _lifts := PackedByteArray()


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


## Outdoors, batches are split into CHUNK x CHUNK tile squares so the camera (and each shadow pass) only draws the
## squares it can see. One map-wide batch would be drawn in full every frame, however little of it is on screen.
const CHUNK := 8


## The colour of the Dune Road's sandstorm.
const STORM_SAND := Color("#d2a86a")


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


# ================================================================ backdrop
## What lies past the edge of the map, so no edge or corner of it ever shows: the ground running on (the terrain
## itself carries on Terrain.MARGIN tiles), and a ring of scenery nobody can reach, dressed to suit the edge it borders:
##   land edges: a deep wood of the biome's trees to the north and the sides (lower detail: no shadows past the first
##   row), only shrubs, bushes and rocks to the south, between the camera and the map, so nothing hides the player;
##   beaches: a few palms or rocks; water and lava: nothing (the sea runs on); exits: kept clear, so the road leads on.
## Around towns, a few larger houses of the town's style stand among the trees beyond the edge (house_models.gd).
## Then big hills on the horizon to the north, softened by the fog.
const RING := 15


## How far the open sea runs past the terrain's margin: far enough that its edge sits less than a pixel under the
## horizon (any nearer and a strip of the sky's grass-tinted lower half shows between them), inside the camera's 4000 far.
const OPEN_SEA := 3000.0
## Coastal towns and paths (world_db.gd biomes): the open sea all round, past their woods and cliffs too.
const COASTAL_BIOMES := ["coast", "quarter", "island"]


## A dry land's scrub ("dead_groves"): its trees, mostly dead, and its bushes.
const DEAD_GROVE_TREES := [["dead_tree_bare", 5], ["cactus_1", 1]]
const DEAD_GROVE_SCRUB := ["bush_2"]


## Two or three small stones lying together on the ground at c.
const PEBBLES := ["stone_1", "stone_2", "stone_3", "stone_4", "field_rock"]


## A map that runs on into open country ("natural_edges"): past the terrain's margin the land carries on at the
## map's own rim level, rather than dropping to the backdrop's low plain, out to where the fog has taken it. It is
## strewn with rocks, scrub and cacti like the ring nearer in, and ringed by far mesas standing in the haze
## (_build_environment's depth fog fades all of it into the sky behind). A skirt runs down from its inner edge where
## the margin runs out lower (a road or a river's way out).
const FAR_LAND := 420.0


## A low rock (at most knee high) for the desert's southern edge and its rock lines, so you're seen over it.
const LOW_ROCKS := ["mountain_0", "mountain_2", "mountain_5", "mountain_8"]


const SHADOWLESS := "|noshadow"


## Now and then a rock stands in the deep water at the foot of a cliff, half against it, in the cliff's own rock
## (its texture and colour, CLIFF_LOOKS): rounded boulders breaking the surface. Clear of boats, docks and fishing spots.
const CLIFF_ROCKS := ["rock_big", "beach_rock"]
const CLIFF_ROCK_SHARE := 0.14


## Weathered cliffs (a rugged look, CLIFF_LOOKS "rugged", unless the map says "cliff_dressing": false): rocks fallen against the foot of its taller cliffs, in the cliffs' own
## stone, with stones and dry grass about them; and up on its terraces' rock tiles, dry grass, scrub, stones and now
## and then a small cactus. Walkable ground at a cliff's foot gets only low things, tucked right against the rock.
## Nothing on the back two rows (the map's back stays bare) or on a diagonal's tile; nothing here blocks anyone.
const CLIFF_FALLEN := ["rock_big", "beach_rock", "field_rock"]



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


const STATUE_METALS := {"bronze": Color("#b8783e"), "silver": Color("#c8ccd6"), "gold": Color("#e0b040")}


# ---------------------------------------------------------------- the log footbridge (Coastal Path)
## Logs laid across a creek side by side, each one fetched from along the path (see Story._item_obstacle).
var _log_bridge_nodes := {}


## How long each guardian lies in its nest, across its longer side (the nest's bowl is about 2 across).
const RESTING_LENGTH := {"water": 2.9, "fire": 2.9, "earth": 2.9, "air": 1.9}


## How far the soft shade under someone's feet spreads (contact_shadow.gd), for a person and a full-sized beast.
const PERSON_SHADOW := 0.62
const BEAST_SHADOW := 0.85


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


var _move_length := 1.0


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


## How fast you go up and down a house's stairs (tiles a second; a jog on the level is 4.6), and how long the screen
## takes to go dark as you start up or down them (and to come back on the other floor).
const STAIR_SPEED := 2.6
const STAIR_FADE := 0.6
const SPIRAL_FADE := 0.42
## A walk on a house's stairs (see _climb_on): {"points": where you pass, in order; "i": the last one reached;
## "on": point index -> what to do on reaching it}.
var _climb := {}


## How deep each boat model sits below the water, in tiles. The rowboats have no deck: any deeper and the sea would
## show inside them, over their floor boards, so they float right on top.
const BOAT_DEPTH := {"ferry": 0.2}
## how far a boat rises and falls on the swell (little: a rowboat dipping any lower would take on water)
const BOAT_BOB := 0.03
## How a stranded boat lies (map "beached_hull"): heeled over on her side, her stern dug in, and slewed a little off the
## line she floats on.
const BEACHED_ROLL := -0.27
const BEACHED_PITCH := -0.085
const BEACHED_SKEW := 0.26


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


## Visitors in a room (n["roam"]) walk about it: every few seconds one takes a step to a free floor tile near where it
## started. Never into a doorway, onto the mat by the door, onto the stairs, next to something you use (a counter, a
## machine, a shelf) or another person, nor onto or next to the player, so nobody stands in your way for long.
const ROAM_STEP := 0.6
const ROAM_LEASH := 4
const ROAM_FLOORS := [MapGen.IFLOOR, MapGen.ITILE, MapGen.RUG]


## The four ways anyone can step: everyone walks the grid, one whole tile at a time.
const FOUR_WAYS := [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]
const DIAGONALS := [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]


## The nearer of the four ways to `d` (down for none).
static func _four_way(d: Vector2i) -> Vector2i:
	if d == Vector2i.ZERO:
		return Vector2i(0, 1)
	return Vector2i(signi(d.x), 0) if absi(d.x) > absi(d.y) else Vector2i(0, signi(d.y))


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


# ---------------------------------------------------------------- the kennel
## Pen tiles in reading order (pen i shows beast i of this barn's kennel) and the beasts standing in them.
var kennel_pens: Array = []
## The room's walls and furniture (room_builder.gd): tall furniture between the camera and the player fades out of the
## way (see its fade), and its doors swing open as you go through them (see _through_door).
var room_walls = null
## A house's stairs: where each of their tiles can be stepped onto from (RoomBuilder.stair_ways_in).
var stair_ways := {}
var _kennel_nodes: Array = []


## The relics' stone: the Beast Center's grey blocks (beast_temple.gd STONE), a shade lighter.
const RELIC_STONE := Color("#c6c2ba")


## A rune stone at rest (the healing font's, before and after it heals).
const RUNE_DIM := Color("#4a4250")


## A room's pools of water (a temple's channels and basins): sunk below the floor in stone, a pale curb round the
## edge, and the animated water of the outdoors on top. A flooded room turns the curb off ("pool_curb": false) and
## can brim its water to the floor ("pool_surface").
const POOL_DEPTH := 0.55
const POOL_SURFACE := -0.14


# ================================================================ defined in a later part

func _build_checkpoint() -> void:
	pass

func tile_pos(p: Vector2i) -> Vector3:
	return Vector3()

func _in_spa(p: Vector2i) -> bool:
	return false

func _spa_way(from: Vector2i, to: Vector2i) -> bool:
	return false

func _lift(p: Vector2i) -> float:
	return 0.0

func _grass_lift(p: Vector2i) -> float:
	return 0.0

func _lush(x: int, y: int) -> bool:
	return false

func _shaded(x: int, y: int) -> bool:
	return false

func _beach_verge(x: int, y: int) -> bool:
	return false

func _tex_mat(t: Texture2D, world_triplanar := false) -> StandardMaterial3D:
	return null

func _multimesh(mesh: Mesh, xforms: Array, mat: Material = null, shadows := true, cull_margin := 0.0,
		holder: Node3D = null) -> MultiMeshInstance3D:
	return null

func _span_cols(y: int) -> Array:
	return []

func _xf(pos: Vector3, rot_y := 0.0, s := 1.0) -> Transform3D:
	return Transform3D()

func _on_slope(p: Vector2i, lift: float) -> Transform3D:
	return Transform3D()

func _voxel_rot(rng: RandomNumberGenerator) -> float:
	return 0.0

func _sandy() -> bool:
	return false

func _pick_weighted(list: Array, rng: RandomNumberGenerator) -> String:
	return ""

func _open_ground_near(x: int, y: int, r: int) -> bool:
	return false

func _ground_tile(p: Vector2i) -> int:
	return 0

func _add_plant(by_asset: Dictionary, name: String, xf: Transform3D) -> void:
	pass

func _add_asset(by_asset: Dictionary, name: String, xf: Transform3D) -> void:
	pass

func _set_building_opacity(f: Dictionary, opacity: float) -> void:
	pass

func _place_ducks(pads: Array) -> void:
	pass

func _rod_mesh(a: Vector3, b: Vector3, r := 0.025, col := Color("#6a4a2a")) -> MeshInstance3D:
	return null

func _facing_tile() -> Vector2i:
	return Vector2i()

func _note_keys() -> void:
	pass

func _key_dir() -> Vector2i:
	return Vector2i()

func _clear_path() -> void:
	pass

func _floats(t: Vector2i) -> bool:
	return false

func _sign_pos(p: Vector2i) -> Vector3:
	return Vector3()

func _well_at(t: Vector2i) -> Dictionary:
	return {}

func _follow_path() -> bool:
	return false

func _update_wild_grace(delta: float) -> void:
	pass

func _beast_at(q: Vector2i):
	return null

func _update_wilds(delta: float) -> void:
	pass

func _bump_wild(w: Dictionary) -> void:
	pass

func _courier_tick(delta: float) -> void:
	pass
