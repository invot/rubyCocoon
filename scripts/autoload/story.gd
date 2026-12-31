extends Node
## Story events, quests, NPC conversations, field moves, trainer battles and wild encounters.
##
## Quest flags (GameState.flags):
##   intro_done, got_egg, has_starter, world_map - the first hatch and Quill’s map let Bram open the Coastal Path
##   lesson_attack/defend/potions/sling, tutorial_done   - the Coastal Path's teachers (Mae gives the Codex: has_codex)
##   flute_lesson_done                             - the first wild beast beaten after the flute (it always leaves an egg)
##   shell_heard, kelp_heard, island_peace         - the Isle of Tides: Kelpwick shut the reef against Shellhaven's
##                                                   souvenir-hunting tourists; beating Nerissa opens it (island_peace)
##   guardian_water                                - also opens the Dune Road to the desert
##   met_sheriff, bandits_cleared                  - Scaraba's bandits, the Jackals (bandits_cleared: the case closed)
##   north_road_open                               - Windcaller Sable beaten (the Spur Crest): the north-gate soldiers let
##                                                   you through to Riposo Valley
##   tower_cages_opened                            - Gearheart Tower's freight cages (trainers_freed: the Dustwell three)
##   ceo_defeated                                  - Gearheart Tower (opens Caldera Road)
##   opening_seen, missing_trainers, trainers_freed - prologue, Dustwell's missing posters (seen on arriving), Lio,
##   Bea and Orin home (the church undercroft, once built: docs/scaraba-implementation-plan.md WP8)
##   relic_quest, relic_sun, relic_moon, relic_earth, ritual_done   - the jungle ritual (raises the earth temple)
##   guardian_water/air/fire/earth                 - temple guardians beaten (legendary eggs)
##   ghost_merge, got_requiem, nyx_defeated, game_cleared   - Gravenmoor and the Umbral Legion
##   The Scaraba castle chapter (docs/scaraba-castle-plan.md §2; _castle_goal walks them in order):
##   leader_missing (Sable is held and her arena shut), museum_seen, sheriff_asked, sheriff_seen, castle_passage,
##   castle_dungeon, twins_found,
##   wind_stone_1, wind_stone_2, dragon_stone, fifth_sage_known, gust_learned, jail_ambush, sable_rescued

const Beasts = preload("res://scripts/core/beasts.gd")
const BuildEdition = preload("res://scripts/core/build_edition.gd")
const RaceDB = preload("res://scripts/data/race_db.gd")
const WorldDB = preload("res://scripts/data/world_db.gd")
const SongDB = preload("res://scripts/data/song_db.gd")
const MoveDB = preload("res://scripts/data/move_db.gd")
const MapGen = preload("res://scripts/world/map_gen.gd")
const MapLoader = preload("res://scripts/world/map_loader.gd")
const Elev = preload("res://scripts/world/elevation.gd")
const Shoreline = preload("res://scripts/world/shoreline.gd")
const TidePuzzles = preload("res://scripts/data/tide_puzzles.gd")
const VA = preload("res://scripts/gfx/voxel_assets.gd")
const VP = preload("res://scripts/gfx/voxel_props.gd")
const UIKit = preload("res://scripts/ui/ui_kit.gd")
const Codex = preload("res://scripts/ui/codex.gd")
const ChatterDB = preload("res://scripts/data/chatter_db.gd")
const SpellDB = preload("res://scripts/data/spell_db.gd")
const ItemDB = preload("res://scripts/data/item_db.gd")
const Ring = preload("res://scripts/core/ring.gd")
const Phone = preload("res://scripts/world/phone.gd")
const Desert = preload("res://scripts/world/scaraba_desert.gd")
const DesertCrossing = preload("res://scripts/world/desert_crossing.gd")
const DesertSights = preload("res://scripts/world/desert_sights.gd")
const Sanctuary = preload("res://scripts/gfx/sanctuary.gd")
const DesertCoinDraw = preload("res://scripts/world/desert_coin_draw.gd")
const Rubywave = preload("res://scripts/story/rubywave.gd")
const ScarabaTown = preload("res://scripts/story/scaraba_town.gd")
const AirTemple = preload("res://scripts/world/air_temple.gd")
const AfterValkoog = preload("res://scripts/story/after_valkoog.gd")
const ChurchChapter = preload("res://scripts/story/church_chapter.gd")
const CastleChapter = preload("res://scripts/story/castle_chapter.gd")
const ScarabaCastle = preload("res://scripts/story/scaraba_castle.gd")
const TrainerCell = preload("res://scripts/story/trainer_cell.gd")
const Frontier = preload("res://scripts/gfx/frontier_builder.gd")

## The actual person being addressed (residents and counter staff can use a generic name plate).
var _dialogue_npc: Dictionary = {}

const ELDER_LOOK := {"skin": "#e8c0a0", "hair": "#e8e8e8", "shirt": "#6a4a8a", "pants": "#3a2a4a", "outfit": "robe"}
const GUARD_LOOK := {"skin": "#d8a880", "hair": "#3a2a1a", "shirt": "#4a7a4a", "pants": "#3a3a2a", "hat": "#6a5a3a"}
## Odd Orson, the strangely dressed man at the north end of Cocoon Cove: a duck on his head, a kilt and a sack of
## oddments. One gift before the first crest and one for every crest since, each better than the last; the last is his
## own and nowhere else (flags "orson_gift_<n>": n is the number of crests it asks for).
const ORSON_LOOK := {"model": "tf29", "skin": "#e0ac84", "hair": "#3a8a6a", "shirt": "#7a4aa8", "pants": "#d8b030", "shoes": "#b93646", "hat": "#d8b030", "hat_style": 8, "pack": 1, "pack_colour": "#d8702a"}
const ORSON_GIFTS := ["cloth_band", "hiking_boots", "lucky_clover", "silver_flute", "wind_sandals", "phoenix_plume", "golden_flute", "verdant_crown", "ruby_chrysalis"]
const CAPTAIN_LOOK := {"skin": "#d8a880", "hair": "#e8e8e8", "shirt": "#2a3a6a", "pants": "#2a2a3a", "hat": "#1a1a2a", "outfit": "coat"}
const CHIEF_SHELL_LOOK := {"skin": "#c89070", "hair": "#2a1a10", "shirt": "#e0a040", "pants": "#6a4a2a", "outfit": "robe"}
const CHIEF_KELP_LOOK := {"skin": "#a87050", "hair": "#d8d8d8", "shirt": "#30a0a0", "pants": "#2a4a4a", "outfit": "robe", "hair_style": 1}
## Kelpwick villagers standing shoulder to shoulder across the reef path (the map's crowd gate) until Nerissa is beaten.
const REEF_CROWD := [
	{"name": "Villager Kai", "look": {"skin": "#c08a60", "hair": "#3a2a1a", "shirt": "#b87548", "pants": "#d6bb79", "islander": true}},
	{"name": "Villager Tamsin", "look": {"skin": "#a87050", "hair": "#2a1a10", "shirt": "#b87548", "pants": "#d6bb79", "islander": true, "hair_style": 1}},
]
## A Shellhaven resort guest on the Isle Trail, showing off a shell prised from the Temple of Tides.
const TOURIST_LOOK := {"skin": "#f0c8a8", "hair": "#d8a040", "shirt": "#f07aa0", "pants": "#f0e0b0", "hat": "#f4e8c0", "hair_style": 1}
## Captain Dalton of Scaraba's gate watch: an indigo coat, sand-pale trousers and headwrap
const SHERIFF_LOOK := {"skin": "#d8a880", "hair": "#2a1a10", "shirt": "#2f5a7a", "pants": "#e2d4b4", "hat": "#ece2cc", "outfit": "coat"}
const PROTESTER_LOOK := {"skin": "#f0c8a0", "hair": "#c86a30", "shirt": "#6a6a5a", "pants": "#3a3a3a", "outfit": "apron"}
const SHAMAN_LOOK := {"skin": "#a8704a", "hair": "#e8e0d0", "shirt": "#3a8a4a", "pants": "#6a4a2a", "hat": "#d8b040", "outfit": "robe"}
const DIGGER_LOOK := {"skin": "#c8b8a8", "hair": "#7a7a7a", "shirt": "#4a4048", "pants": "#2a2830", "hat": "#2a2a2a", "outfit": "coat"}
const GRUNT_LOOK := {"skin": "#d8b8a0", "hair": "#20182a", "shirt": "#2a2038", "pants": "#18121f", "hat": "#4a2a6a", "outfit": "armor"}
const BUILDER_LOOK := {"skin": "#d8a880", "hair": "#c8c8d0", "shirt": "#c8803a", "pants": "#4a5a7a", "hat": "#e8c040", "outfit": "coat"}
const MESA_BUILDER_LOOK := {"skin": "#aa7251", "hair": "#502e22", "shirt": "#df7f38", "trim": "#f4db6d",
	"pants": "#424e5d", "hat": "#e9b538", "hat_style": "visor", "outfit": "uniform"}
const TUCK_DEFEATED := "scaraba_bever_defeated"
const TUCK_LOOK := {"critter": "beaver"}
## The egg Old Hal gives you for mending the footbridge (a Tadlet).
const BUILDER_EGG := 27
const VBld = preload("res://scripts/gfx/voxel_buildings.gd")
const FISHER_LOOK := {"skin": "#c08a60", "hair": "#d8d8d8", "shirt": "#e8c040", "pants": "#3a4a5a", "hat": "#e8c040", "outfit": "coat"}
const Fishing = preload("res://scripts/world/fishing.gd")
const UNCLE_LOOK := {"skin": "#e0b088", "hair": "#6a3a20", "shirt": "#3a7a8a", "pants": "#3a3a48", "hat": "#e8d8a0", "outfit": "coat"}
const NEIGHBOR_LOOK := {"skin": "#c89070", "hair": "#e8e0d0", "shirt": "#d88648", "pants": "#40586a", "outfit": "apron", "hair_style": 1}
## Miss Odile, feeding the wild beasts in Bellerive's park: a long purple dress, her hair up.
const FEEDER_LOOK := {"skin": "#8a5a3c", "hair": "#2a1e18", "shirt": "#7a4a9a", "pants": "#5a3a78", "outfit": "robe", "hair_style": 1}
## The Dune Ranger, keeping folk off the Dune Road while the sandstorm blows: dusty khaki and a wide hat.
## Keeper Pell, who tends the Temple of Tides' isle and knows its old waterworks
const KEEPER_LOOK := {"skin": "#b07850", "hair": "#e0e0e0", "shirt": "#3a8ab0", "pants": "#e8dcc0", "hat": "#e8dcc0", "outfit": "robe"}
const TempleProps = preload("res://scripts/gfx/temple_props.gd")
const RANGER_LOOK := {"skin": "#c89068", "hair": "#3a2a1a", "shirt": "#c8a060", "pants": "#6a5038", "hat": "#8a6a3a", "outfit": "coat"}

## Elder Rowan's four eggs (RaceDB.STARTERS), by the line's first form.
const EGG_BLURB := {
	48: "A warm, flickering egg. Fire beasts are offensive tanks: tough and hard-hitting.",
	51: "A cool, rippling egg. Water beasts are healers who keep the team alive.",
	54: "A heavy, pebbly egg. Earth beasts are defenders who shield their friends.",
	57: "A light, breezy egg. Air beasts are tricksters of status and evasion.",
}
const RELICS := {
	"sun": {"name": "Sun Relic", "map": "vinehollow", "anchor": "relic_sun"},
	"moon": {"name": "Moon Relic", "map": "route8", "anchor": "relic_moon"},
	"earth": {"name": "Earth Relic", "map": "route9", "anchor": "relic_earth"},
}


# ================================================================ map population
func _at(map: Dictionary, name: String, fallback: Vector2i) -> Vector2i:
	return map.get("anchors", {}).get(name, fallback)


func _has_anchor(map: Dictionary, name: String) -> bool:
	return map.get("anchors", {}).has(name)


## The Coastal Path's teachers and Bellerive's arena coaches (WorldDB.LESSON_TRAINERS, ARENA_LESSONS).
const LESSON_TRAINERS = WorldDB.LESSON_TRAINERS
const ARENA_LESSONS = WorldDB.ARENA_LESSONS


## The teachers standing on this map's anchors (the Coastal Path, Kit's cabin, or Bellerive's arena).
func _lesson_trainers(map: Dictionary) -> Array:
	var out := []
	var town: String = map.get("parent", map["id"])
	for t in LESSON_TRAINERS + ARENA_LESSONS:
		if _has_anchor(map, t["anchor"]) and String(t.get("town", town)) == town:
			var lt: Dictionary = t.duplicate(true)
			lt["kind"] = "trainer"
			lt["pos"] = _at(map, t["anchor"], Vector2i.ZERO)
			lt["sight"] = int(t.get("sight", 4))
			lt["flag"] = "lesson_" + String(t["lesson"])
			lt["reward"] = 40
			out.append(lt)
	return out


## How many more logs the Coastal Path's footbridge needs than you're carrying: the builder's stack holds that many (0
## once the bridge is mended).
func logs_missing() -> int:
	var bf := _bridge_flag()
	if bf == "" or GameState.flag(bf):
		return 0
	var need := int(WorldDB.OBSTACLES["n"].get("need", 1))
	return maxi(0, need - int(GameState.flags.get(bf + "_logs", 0)) - GameState.item_count("bridge_log"))


## The flag the Coastal Path's footbridge sets once it's mended ("" if the map has none).
func _bridge_flag() -> String:
	var m := MapLoader.load_map("route1", {})
	for q in m["obstacles"]:
		if m["obstacles"][q]["kind"] == "broken_bridge":
			return m["obstacles"][q]["flag"]
	return ""


## True once a town's arena lessons are all done (always, for a town without any).
func arena_lessons_done(town: String) -> bool:
	return ARENA_LESSONS.all(func(t): return String(t["town"]) != town or GameState.flag("lesson_" + String(t["lesson"])))


func extra_npcs(map: Dictionary) -> Array:
	var out := []
	var id: String = map["id"]
	out.append_array(_water_targets(map))
	# the Scaraba Desert: a join's star ring (desert_crossing.gd)
	out.append_array(DesertSights.objects(map))
	out.append_array(DesertCoinDraw.objects(map))
	out.append_array(Rubywave.people(map))
	# Scaraba's first visit: the Jackals at the gate, Grubb, the twins, the arena's empty places (scaraba_town.gd)
	out.append_array(ScarabaTown.npcs(map))
	# and after Valkoog: the road ambush, the searched cistern, the gate wagon (after_valkoog.gd)
	out.append_array(AfterValkoog.npcs(map))
	# the Dustwell church and its undercroft (church_chapter.gd)
	out.append_array(ChurchChapter.npcs(map))
	# the castle's back rooms and dungeons (castle_chapter.gd)
	out.append_array(CastleChapter.npcs(map))
	# (the chapter has the Jackals in town: their old desert camp stands empty, and nothing in the story needs it beaten)
	if ScarabaCastle.live and String(map.get("room_key", "")) == "hideout":
		map["npcs"] = map["npcs"].filter(func(m: Dictionary) -> bool: return not String(m.get("cls", "")).begins_with("Bandit"))
	if String(map.get("room_key", "")).begins_with("well_"):
		out.append_array(_well_people(map))
		return out
	if map["kind"] == "interior":
		# a teacher at home (Youngster Kit, in his cabin), or Uncle Rafe at home
		var inside := out
		inside.append_array(_lesson_trainers(map))
		# The Rubywave Five (there are four of them, and nobody mentions it) are stuck in Dustwell's saloon until they're
		# freed (band_freed), wandering about their storeroom off the concert hall between shows, then move on to
		# Cogsworth's music shop (docs/dustwell-water-arc.md).
		var band_at_shop: bool = GameState.flag("band_freed") and DesertCrossing.Desert.open(GameState.flags) and map.get("parent", "") == "cogsworth" and map.get("room_key", "") == "music_shop"
		var band_backstage: bool = not GameState.flag("band_freed") and map.get("room_key", "") == "saloon_back"
		if band_at_shop or band_backstage:
			for i in 4:
				var member := {"kind": "story", "id": "rubywave_member", "member": i, "name": Rubywave.NAMES[i],
					"pos": _at(map, "band_%d" % i, Vector2i(2 + i * 2, 2)) if band_backstage
						else [Vector2i(1, 3), Vector2i(3, 3), Vector2i(7, 4), Vector2i(7, 3)][i],
					"look": Rubywave.look(i),
					"facing": Vector2i.DOWN, "still": true}
				if band_backstage:
					# (pacing the storeroom: world.gd _roam)
					member.erase("still")
					member.merge({"roam": true, "home": member["pos"]})
				inside.append(member)
		if map.get("room_key") == "temple_tides_sanctuary":
			inside.append({"kind": "story", "id": "water_acolyte", "name": "Brother Shoal", "pos": map["anchors"]["water_acolyte"],
				"look": DALE_LOOK.merged({"shirt": "#284d81"}, true), "still": true, "facing": Vector2i.DOWN})
			inside.append({"kind": "story", "id": "water_teacher", "name": "Keeper Nerine", "pos": map["anchors"]["water_teacher"],
				"look": DALE_LOOK.merged({"shirt": "#276d76", "hair": "#ded8c6"}, true), "facing": Vector2i.DOWN, "still": true,
				"story": not (GameState.learned_spell("torrent") and GameState.has_spell_stone("torrent"))})
			# the deep well the lesson pours from: the marker over it is the hero's turn (npc_has_news "torrent_fountain").
			# Every tile of the basin answers for it, so the hero can use the fountain from any side of the rim.
			var well_at: Vector2i = map["anchors"]["torrent_fountain"]
			var basin: Rect2i = map["room"]["fountain_rect"]
			var rim := []
			for y in range(basin.position.y, basin.end.y):
				for x in range(basin.position.x, basin.end.x):
					if Vector2i(x, y) != well_at:
						rim.append(Vector2i(x, y))
			inside.append({"kind": "story", "id": "torrent_fountain", "name": "", "pos": well_at, "blocks": rim,
				"scene": Node3D.new(), "still": true, "facing": Vector2i.DOWN, "blocking": true, "story": true, "mark_height": 1.3})
		for d in 2:
			if _has_anchor(map, "dancer_%d" % d):
				inside.append({"kind": "story", "id": "cancan_dancer", "dancer": d, "name": ["Dancer Josie", "Dancer Belle"][d],
					"pos": _at(map, "dancer_%d" % d, Vector2i.ZERO), "look": NEIGHBOR_LOOK, "facing": Vector2i.DOWN})
		if map.get("room_key", "") == "crypt_2":
			for i in 3:
				inside.append({"kind": "story", "id": "reactor", "reactor": i, "name": ["Intake Isolator", "Spirit Reservoir", "Network Shutdown"][i],
					"pos": map["anchors"]["reactor_%d" % i], "scene": _reactor_node(i), "still": true})
		if map.get("room_key", "") == "home_bed" and not GameState.flag("has_journal"):
			var journal := Node3D.new()
			var asset := MeshInstance3D.new()
			asset.mesh = load("res://scripts/gfx/room_builder.gd").piece("book")
			var bounds := asset.mesh.get_aabb()
			var fit := minf(0.72 / bounds.size.x, 0.6 / bounds.size.z)
			asset.scale = Vector3.ONE * fit
			asset.position.y = -bounds.position.y * fit + 0.02
			journal.add_child(asset)
			inside.append({"kind": "story", "id": "journal", "name": "Journal", "pos": Vector2i(9, 3),
				"scene": journal, "still": true, "story": true, "mark_height": 0.95})
		if _has_anchor(map, "dance_instructor"):
			inside.append({"kind": "story", "id": "dance_instructor", "name": "Instructor Lucille", "pos": _at(map, "dance_instructor", Vector2i.ZERO), "look": NEIGHBOR_LOOK, "facing": Vector2i(0, 1)})
		for s in 3:
			if _has_anchor(map, "dance_student_%d" % s):
				inside.append({"kind": "story", "id": "dance_student", "student": s, "name": ["Clara", "Daisy", "Hattie"][s],
					"pos": _at(map, "dance_student_%d" % s, Vector2i.ZERO), "look": STUDENT_LOOKS[s], "facing": Vector2i(0, -1)})
		# Rosa, sitting at the desk in her office counting her takings
		if _has_anchor(map, "rosa"):
			inside.append({"kind": "story", "id": "rosa", "name": "Rosa", "pos": _at(map, "rosa", Vector2i(4, 1)), "look": ROSA_LOOK, "facing": Vector2i(0, 1),
				"sit": true, "still": true, "story": GameState.item_count(Rubywave.DIAMOND) > 0 and not GameState.flag("band_freed")})
		if map.get("room_key", "") == "ceo_4":
			if not GameState.flag("tower_cages_opened"):
				for i in 3:
					var cell := TrainerCell.new()
					cell.index = i
					cell.tower = true
					inside.append({"kind": "story", "id": "captive", "name": TrainerCell.TOWER_NAMES[i], "pos": _at(map, "captive_%d" % i, Vector2i(3 + i * 4, 4)), "scene": cell, "still": true, "story": true, "captive_index": i})
			inside.append({"kind": "story", "id": "freight_control", "name": "Freight Lock Control", "pos": _at(map, "freight_control", Vector2i(7, 6)), "scene": _freight_control_node(), "still": true, "story": true})
		# Gil's spare fishing pole, leaning in his shack until you take it
		if _has_anchor(map, "rod") and not GameState.flag("got_rod"):
			inside.append({"kind": "story", "id": "rod", "name": "", "pos": _at(map, "rod", Vector2i.ZERO), "mesh": _pole_mesh(), "still": true, "facing": Vector2i(0, 1)})
		if _has_anchor(map, "builder"):
			inside.append({"kind": "story", "id": "builder", "name": "Old Hal", "pos": _at(map, "builder", Vector2i.ZERO), "look": BUILDER_LOOK, "facing": Vector2i(0, 1), "story": true})
		if _has_anchor(map, "scaraba_bever"):
			inside.append({"kind": "story", "id": "scaraba_bever", "name": "Bever Tuck", "pos": map["anchors"]["scaraba_bever"],
				"look": TUCK_LOOK, "facing": Vector2i.DOWN, "still": true, "story": true})
		if _has_anchor(map, "uncle"):
			inside.append({"kind": "story", "id": "uncle", "name": "Uncle Rafe", "pos": _at(map, "uncle", Vector2i.ZERO), "look": UNCLE_LOOK, "facing": Vector2i(0, 1), "story": true})
		inside.append_array(temple_objects(map))
		# Valkoog's star devices, its traps, the keepers and the twins (air_temple.gd)
		inside.append_array(AirTemple.objects(map))
		inside.append_array(fixtures(map))
		return inside
	var plaza: Vector2i = map.get("plaza", Vector2i(map["w"] / 2, map["h"] / 2))
	out.append_array(fixtures(map))
	if _has_anchor(map, "mesa_builder"):
		out.append({"kind": "story", "id": "mesa_builder", "name": "Bridgeman Cal", "pos": map["anchors"]["mesa_builder"],
			"look": MESA_BUILDER_LOOK, "facing": Vector2i.DOWN, "still": true, "story": true})
	for obstacle in map.get("weapon_obstacles", []):
		if not obstacle["solved"] and obstacle.has("coach_pos"):
			out.append({"kind": "story", "id": "weapon_guide", "name": "Ranger Wren", "pos": obstacle["coach_pos"], "look": RANGER_LOOK,
				"facing": Vector2i(0, 1), "story": true, "weapon_fixture": obstacle})
	if WorldDB.TOWNS.has(id):
		var race: int = WorldDB.TOWNS[id]["mascot"]
		var p := _at(map, "mascot", plaza + Vector2i(3, 3))
		if MapGen.walkable(MapGen.get_t(map, p.x, p.y)):
			out.append({"kind": "story", "id": "mascot", "name": RaceDB.race_name(race), "pos": p, "beast_genes": RaceDB.genes(race), "facing": Vector2i(-1, 0)})
	match id:
		"caccoon":
			out.append({"kind": "story", "id": "elder", "name": "Elder Rowan", "pos": _at(map, "elder", plaza), "look": ELDER_LOOK, "facing": Vector2i(0, 1), "story": true})
			# Scout Bram stands in the road out himself, across both lanes of the east exit, until he's seen you off with
			# your first beast; then he steps aside onto the verge (bram_step_aside)
			var bram := {"kind": "story", "id": "guard", "name": "Scout Bram", "pos": _at(map, "guard", plaza + Vector2i(8, 1)), "look": GUARD_LOOK, "facing": Vector2i(-1, 0)}
			var lanes := _bram_lanes(map)
			if not _bram_cleared() and lanes.size() == 2:
				bram["pos"] = lanes[0]
				bram["blocks"] = lanes
				bram["blocking"] = true
				# between the two lanes
				bram["visual_offset"] = Vector3(0, 0, 0.5)
			elif lanes.size() == 2:
				bram["pos"] = lanes[1] + Vector2i(0, 1)
			out.append(bram)
			out.append({"kind": "story", "id": "orson", "name": "Odd Orson", "pos": Vector2i(45, 7), "look": ORSON_LOOK, "facing": Vector2i(0, 1), "story": true, "still": true})
			# a little thank-you to the voxel artist StickyBizcuit, tucked away in the north-west corner
			if MapGen.walkable(MapGen.get_t(map, 3, 2)):
				out.append({"kind": "story", "id": "bizcuit", "name": "Bizcuit", "pos": Vector2i(3, 2), "facing": Vector2i(0, 1),
					"look": {"skin": "#f0c8a0", "hair": "#c8843a", "shirt": "#e8b860", "pants": "#6a4a2a", "hat": "#a0603a", "outfit": "apron"}})
		"route1":
			out.append_array(_lesson_trainers(map))
			# the logs stacked by the builder's door, until you've taken them (or mended the footbridge)
			if _has_anchor(map, "logpile") and not GameState.flag("logs_taken") and not (_bridge_flag() != "" and GameState.flag(_bridge_flag())):
				out.append({"kind": "story", "id": "logpile", "name": "", "pos": _at(map, "logpile", Vector2i.ZERO), "mesh": _log_pile(), "still": true, "facing": Vector2i(0, 1)})
		"route3":
			# a sandstorm over the whole Dune Road until the Temple of Tides is calmed (world.gd draws it): a step in, the
			# Dune Ranger runs over and sends you back to Bellerive (sandstorm_stop)
			if not GameState.flag("guardian_water"):
				map["sandstorm"] = true
				out.append({"kind": "story", "id": "ranger", "name": "Dune Ranger", "pos": map["spawns"]["south"] + Vector2i(0, -3),
					"look": RANGER_LOOK, "facing": Vector2i(0, 1), "spots": true})
		"tidewater", "shellhaven":
			if _has_anchor(map, "rafe_neighbor"):
				out.append({"kind": "story", "id": "rafe_neighbor", "name": "Neighbor Nell", "pos": _at(map, "rafe_neighbor", plaza), "look": NEIGHBOR_LOOK, "facing": Vector2i(-1, 0), "story": true})
			if _has_anchor(map, "uncle"):
				out.append({"kind": "story", "id": "uncle", "name": "Uncle Rafe", "pos": _at(map, "uncle", plaza), "look": UNCLE_LOOK, "facing": Vector2i(0, 1), "story": true})
			if _has_anchor(map, "park_feeder"):
				out.append({"kind": "story", "id": "park_feeder", "name": "Miss Odile", "pos": _at(map, "park_feeder", plaza), "look": FEEDER_LOOK, "facing": Vector2i(0, 1)})
			if _has_anchor(map, "fisher"):
				out.append({"kind": "story", "id": "fisher", "name": "Fisher Gil", "pos": _at(map, "fisher", plaza), "look": FISHER_LOOK, "facing": Vector2i(0, 1), "rod": true})
			if _has_anchor(map, "ferry"):
				out.append({"kind": "story", "id": "ferry", "name": "Captain Gull", "pos": _at(map, "ferry", plaza), "look": CAPTAIN_LOOK, "facing": Vector2i(0, 1)})
			if id == "shellhaven":
				out.append({"kind": "story", "id": "chief_shell", "name": "Chief Marlo", "pos": _at(map, "chief", plaza), "look": CHIEF_SHELL_LOOK, "facing": Vector2i(0, 1), "story": true})
		"reef":
			# Dale's rowboat, run aground on the isle's south beach, and the beachcomber whose morning it spoiled
			# (_well_boat, _boat_crash)
			if _has_anchor(map, "boat_wreck") and GameState.flag("well_boat_wrecked"):
				out.append({"kind": "story", "id": "boat_wreck", "name": "", "pos": map["anchors"]["boat_wreck"], "scene": rowboat_scene(true),
					"still": true, "blocking": true, "facing": Vector2i.DOWN})
				out.append({"kind": "story", "id": "beachcomber", "name": BEACHCOMBER, "pos": map["anchors"]["beachcomber"], "look": BEACHCOMBER_LOOK,
					"facing": Vector2i(-1, 0), "still": true})
			if _has_anchor(map, "tide_keeper") and not GameState.summons.has("water"):
				out.append({"kind": "story", "id": "tide_keeper", "name": "Keeper Pell", "pos": _at(map, "tide_keeper", plaza), "look": KEEPER_LOOK,
					"facing": Vector2i(-1, 0), "story": true})
		"kelpwick":
			out.append({"kind": "story", "id": "chief_kelp", "name": "Chief Coralie", "pos": _at(map, "chief", plaza), "look": CHIEF_KELP_LOOK, "facing": Vector2i(0, 1), "story": true})
			# villagers block the reef path, one on each gate tile (the gate tiles are gone once it opens)
			var gate_tiles: Array = map.get("gate_tiles", [])
			for i in gate_tiles.size():
				var who: Dictionary = REEF_CROWD[i % REEF_CROWD.size()]
				out.append({"kind": "story", "id": "reef_crowd", "name": who["name"], "pos": gate_tiles[i], "look": who["look"], "facing": Vector2i(-1, 0), "still": true, "blocking": true})
		"route6":
			if _has_anchor(map, "inspector") and not GameState.flag("mine_pass_ok"):
				out.append({"kind": "story", "id": "inspector", "name": "Mine Inspector", "pos": _at(map, "inspector", plaza), "story": true, "facing": Vector2i(-1, 0),
					"look": {"skin": "#d8a880", "hair": "#4a3a2a", "shirt": "#4a5a6a", "pants": "#3a3a42", "hat": "#3a4a5a", "outfit": "coat"}})
		"route9":
			if _has_anchor(map, "warden") and not GameState.flag("warden_beaten"):
				out.append({"kind": "story", "id": "warden", "name": "Warden Kato", "pos": _at(map, "warden", plaza), "story": true, "facing": Vector2i(0, -1),
					"flag": "warden_beaten", "look": SHAMAN_LOOK, "team": [[18, 41], [27, 41], [33, 42]],
					"lines": ["Stop. Beyond this crossing the jungle grows wild and old.", "Only trainers strong enough to protect it may pass. Show me!"],
					"defeat": "Your beasts fight with a good heart. Go, and tread softly."})
		"route10":
			if _has_anchor(map, "sentinel") and not GameState.flag("sentinel_beaten"):
				out.append({"kind": "story", "id": "sentinel", "name": "Sentinel Morrow", "pos": _at(map, "sentinel", plaza), "story": true, "facing": Vector2i(-1, 0),
					"flag": "sentinel_beaten", "look": GRUNT_LOOK, "team": [[21, 47, true], [33, 47, true], [0, 48, true]],
					"lines": ["No one reaches Gravenmoor. General Vexmora's orders.", "Turn back, or join the shadows!"],
					"defeat": "The General... will not be pleased..."})
		"route2":
			if _has_anchor(map, "tourist"):
				out.append({"kind": "story", "id": "tourist", "name": "Tourist Gwen", "pos": _at(map, "tourist", plaza), "look": TOURIST_LOOK, "facing": Vector2i(0, 1)})
		"dustwell_channel":
			out.append({"kind": "story", "id": "riverboat_captain", "name": "Captain Reed", "pos": _at(map, "riverboat_captain", plaza),
				"look": {"shirt": "#3e687d", "pants": "#534234", "cap": true}, "still": true, "facing": Vector2i.DOWN})
		"dustwell":
			# missing posters about town, and a friend of each missing trainer, searching
			var home := GameState.flag("trainers_freed")
			for i in 5:
				if _has_anchor(map, "poster_%d" % i):
					var who := i if i < 3 else -1
					out.append({"kind": "story", "id": "poster", "name": "", "pos": _at(map, "poster_%d" % i, plaza), "poster": who,
						"scene": Frontier.poster_board(who, home), "still": true, "facing": Vector2i(0, 1)})
			# Slim, the jail's escaped prisoner: back in town by the wagon once cleared (until then he's down the well,
			# _well_people)
			if _has_anchor(map, "convict") and GameState.flag("slim_cleared"):
				out.append({"kind": "story", "id": "convict", "name": "Slim", "pos": _at(map, "convict", plaza), "look": SLIM_LOOK,
					"facing": Vector2i(0, 1), "story": true})
			# two bandits barring the old church's door (CHURCH_BANDITS); after Grubb's report they're inside
			for i in (CHURCH_BANDITS.size() if not GameState.flag("grubb_report") else 0):
				if _has_anchor(map, "church_bandit_%d" % i):
					var cb: Dictionary = CHURCH_BANDITS[i]
					out.append({"kind": "story", "id": "church_bandit", "bandit": i, "name": cb["name"], "pos": _at(map, "church_bandit_%d" % i, plaza),
						"look": cb["look"], "facing": Vector2i(0, 1), "still": true, "story": true})
			for i in SEARCHERS.size():
				if _has_anchor(map, "searcher_%d" % i):
					var sr: Dictionary = SEARCHERS[i]
					# (they run to the church door for the reunion: church_chapter.gd)
					var spot := _at(map, "searcher_%d" % i, plaza)
					if GameState.flag("hoss_confessed") and not GameState.flag("trainers_freed"):
						spot = ChurchChapter.SEARCH_AT[i]
					out.append({"kind": "story", "id": "searcher", "searcher": i, "name": sr["name"], "pos": spot,
						"look": sr["look"], "facing": sr["facing"], "story": true})
		"sundown":
			out.append({"kind": "story", "id": "sheriff", "name": "Captain Dalton", "pos": _at(map, "sheriff", plaza), "look": SHERIFF_LOOK, "facing": Vector2i(0, 1), "story": true})
			# the gate watch's soldiers across the north gate, one on each gate tile (gone once north_road_open is set)
			var north_gate: Array = map.get("gate_tiles", [])
			for i in north_gate.size():
				var sd: Dictionary = NORTH_GUARDS[i % NORTH_GUARDS.size()]
				out.append({"kind": "story", "id": "north_guard", "name": sd["name"], "pos": north_gate[i], "look": sd["look"],
					"facing": Vector2i(0, 1), "still": true, "blocking": true})
			out.append({"kind": "story", "id": "sunwall_searcher", "name": "Tracker Inez", "pos": Vector2i(12, 22),
				"look": RANGER_LOOK, "facing": Vector2i.DOWN, "still": true})
		"cogsworth":
			out.append({"kind": "story", "id": "protester", "name": "Tinker Wren", "pos": _at(map, "protester", plaza), "look": PROTESTER_LOOK, "facing": Vector2i(0, 1), "story": true})
			if GameState.flag("tower_cages_opened"):
				for i in 3:
					out.append({"kind": "story", "id": "rescued_trainer", "name": "Rescued Trainer", "pos": _at(map, "protester", plaza) + Vector2i(-3 + i * 3, 1), "look": TrainerCell.TOWER_LOOKS[i], "facing": Vector2i(0, 1), "still": true, "captive_index": i})
		"vinehollow":
			out.append({"kind": "story", "id": "shaman", "name": "Shaman Ayo", "pos": _at(map, "shaman", plaza), "look": SHAMAN_LOOK, "facing": Vector2i(0, 1), "story": true})
			out.append({"kind": "story", "id": "shrine", "name": "Old Shrine", "pos": _at(map, "shrine", plaza + Vector2i(0, -2)), "asset": "head_totem", "asset_h": 1.9, "facing": Vector2i(0, 1)})
		"gravenmoor":
			out.append({"kind": "story", "id": "gravedigger", "name": "Old Mort", "pos": _at(map, "gravedigger", plaza), "look": DIGGER_LOOK, "facing": Vector2i(0, 1), "story": true})
			if _has_anchor(map, "grunt_a"):
				out.append({"kind": "trainer", "pos": _at(map, "grunt_a", plaza), "facing": Vector2i(0, 1), "sight": 2, "flag": "tr_gravenmoor_gate",
					"name": "Grunt Vesper", "cls": "Umbral Legion", "look": GRUNT_LOOK, "legion": true,
					"team": [[27, 44, true], [6, 44, true], [36, 45, true]], "lines": ["The cathedral is closed by order of General Vexmora!"],
					"defeat": "Fine... go in. Commander Nyx will finish you.", "vanish": true})
	for k in RELICS:
		var r: Dictionary = RELICS[k]
		if r["map"] == id and GameState.flag("relic_quest") and not GameState.flag("relic_" + k) and _has_anchor(map, r["anchor"]):
			out.append({"kind": "story", "id": "relic", "relic": k, "name": r["name"], "pos": _at(map, r["anchor"], plaza), "mesh": VP.relic(k), "facing": Vector2i(0, 1)})
	return out


## Older saves may have been sent off before a map was required.
func _bram_cleared() -> bool:
	return GameState.flag("bram_sendoff") and GameState.has_world_map()


func _bram_map_hint() -> void:
	var lines := ["Hold up! Get a map from Cocoon Cove Library first. I don't want you to get lost!",
		"Quill will give you one for free. Look for the library on the path from your house to the square."]
	if not GameState.flag("has_starter"):
		lines.append("And hatch that egg at the Beast Center before you go." if GameState.flag("got_egg") else "You'll need a beast too. Ask Elder Rowan in the plaza for an egg.")
	await say(lines, "Scout Bram")


## The two road tiles one step in from Cocoon Cove's east exit, north lane first (where Scout Bram stands guard).
func _bram_lanes(map: Dictionary) -> Array:
	var edge: Array = map.get("openings", {}).get("east", []).duplicate()
	edge.sort_custom(func(a: Vector2i, b: Vector2i): return a.y < b.y)
	var lanes := []
	for t in edge:
		lanes.append(t + Vector2i(-1, 0))
	return lanes if lanes.size() == 2 else []


## Blocks every exit on one edge of a map with a fence (until the map is reloaded with the flag set).
func _close_edge(map: Dictionary, dir: String, text: String) -> void:
	for t in map.get("openings", {}).get(dir, []):
		MapGen.set_t(map, t.x, t.y, MapGen.FENCE)
		map["signs"][t] = text
		map["exits"].erase(t)


func npc_has_news(n: Dictionary) -> bool:
	match n.get("id", ""):
		"journal":
			return not GameState.flag("has_journal")
		"weapon_guide":
			return not GameState.flag(n["weapon_fixture"]["flag"])
		"mesa_builder":
			return not GameState.flag("mesa_bridge_repaired") and (not GameState.flag("mesa_builder_asked")
				or GameState.item_count("mesa_bridge_tools") > 0)
		"scaraba_bever":
			return not GameState.flag(TUCK_DEFEATED)
		"elder":
			return not GameState.flag("got_egg")
		"orson":
			return orson_gift() >= 0
		"inspector", "warden", "sentinel":
			return true
		"uncle":
			return not _lessons_done()
		"rafe_neighbor":
			return not GameState.has_flute() and not GameState.flag("met_rafe_neighbor")
		"guard":
			return GameState.flag("has_starter") and not _bram_cleared()
		"chief_shell":
			return not GameState.flag("shell_heard") and not GameState.flag("island_peace")
		"chief_kelp":
			return (not GameState.flag("kelp_heard") and not GameState.flag("island_peace")) or _reef_earned()
		"sheriff":
			return not GameState.flag("met_sheriff") or _dalton_has_ledger() \
				or ((GameState.flag("bandits_cleared") or (ScarabaCastle.live and GameState.flag("trainers_freed"))) and not GameState.flag("sheriff_thanks"))
		"deputy":
			return deputy_waiting()
		"convict":
			return not GameState.flag("convict_found") or GameState.flag("slim_cleared") and not GameState.flag("slim_thanks")
		"church_bandit":
			return not GameState.flag("church_bandit_%d" % int(n.get("bandit", 0)))
		"grubb":
			return not GameState.flag("met_grubb")
		"twin":
			return not GameState.flag("met_twins")
		"scaraba_tamsin":
			return not GameState.flag("tamsin_lead")
		"scaraba_jackal", "scaraba_warden", "storage_shelves", "museum_clerk", "museum_guide", "museum_blank":
			return ScarabaTown.has_news(n)
		"castle_porter", "castle_grubb", "castle_twin", "castle_bever", "castle_stone", "castle_tally", "castle_memory":
			return CastleChapter.has_news(n)
		"church_guard", "church_captive", "church_home", "church_keeper":
			return bool(n.get("story", false))
		"searcher":
			# until you've heard them out (and again once their friend is home)
			var heard := "searcher_%d%s" % [int(n.get("searcher", 0)), "_home" if GameState.flag("trainers_freed") else ""]
			return not GameState.flag(heard)
		"protester":
			return not GameState.flag("ceo_defeated")
		"ceo":
			return not GameState.flag("ceo_defeated")
		"freight_control", "captive":
			return not GameState.flag("tower_cages_opened")
		"tide_keeper":
			return not GameState.flag("met_tide_keeper")
		"water_target":
			# (the lake's rock shelf: a yellow marker shows where to cast Torrent once the hero knows it and the well runs again)
			return n.get("target", "") == "river_lip" and GameState.learned_spell("torrent") and GameState.has_spell_stone("torrent") and GameState.flag("well_restored")
		"torrent_fountain":
			# (the sanctuary's well: Nerine's demonstration done, and the water still waiting for the hero's own hand)
			return GameState.flag("torrent_demoed") and not GameState.learned_spell("torrent")
		"shaman":
			return not GameState.flag("relic_quest") or (_relic_count() == 3 and not GameState.flag("ritual_done"))
		"gravedigger":
			return not GameState.flag("got_requiem")
		"nyx":
			return not GameState.flag("nyx_defeated")
		"vexmora":
			return not GameState.flag("game_cleared")
	return false


## The person beside the mechanism names its weapon even before the player owns one.
func weapon_guide(n: Dictionary) -> void:
	var o: Dictionary = n["weapon_fixture"]
	var weapon: String = o["weapon"]
	var name := ItemDB.item_name(weapon)
	var mechanism: String = {
		"bullseye": "Hit that bullseye with a Slingshot to open the gate.",
		"bell": "Ring that bell with a Slingshot to release the rope ladder.",
		"switches": "A Boomerang hits that whole line of switches in one throw, dropping the treasure chest.",
		"cracked_rock": "A Bat can break that cracked rock and clear the way to the treasure.",
		"stump": "A Bat can smash that split stump and clear the way to the treasure.",
	}.get(o["type"], "A weapon can open the way here.")
	var owned := GameState.item_count(weapon) > 0
	var status := "You've got the %s already. You're ready to try!" % name if owned else "You don't have a %s yet." % name
	if not owned:
		status += {"boomerang": " Chief Coralie in Kelpwick gives one to trainers who open the reef path.",
			"bat": " Captain Dalton in Scaraba hands one over once the missing trainers are home."}.get(weapon, "")
	await say([mechanism, status, "Face the target from clear ground and press A, or tap it to walk to the right spot and use it. Come back if you need the weapon first."], n["name"])
	GameState.set_flag(o["flag"] + "_explained")


func field_guide_on_step(world) -> bool:
	# (Valkoog's gales carry you, and its updraft lifts you: air_temple.gd)
	if await AirTemple.on_step(world):
		return true
	# (the castle dungeons' tripwires and plates: castle_chapter.gd)
	if await CastleChapter.on_step(world):
		return true
	for n in world.npcs.values():
		if n.get("id", "") != "weapon_guide":
			continue
		var o: Dictionary = n["weapon_fixture"]
		if world.player_pos == o["use_from"] and not GameState.flag(o["flag"] + "_explained"):
			world._clear_path()
			world.busy = true
			await talk(world, n)
			world.busy = false
			return true
	return false


## Dustwell's dance studio (docs/dustwell-water-arc.md): Lucille teaches the can-can, nothing else, to the girls who
## will dance at the saloon. No lesson for the hero, no level gate.
const STUDENT_LOOKS := [{"skin": "#f0c8a8", "hair": "#c84a2a", "shirt": "#e86a9a", "pants": "#e86a9a", "outfit": "dress"},
	{"skin": "#a87050", "hair": "#2a1a14", "shirt": "#f0d040", "pants": "#f0d040", "outfit": "dress"},
	{"skin": "#e8b890", "hair": "#e8d080", "shirt": "#6ab8e8", "pants": "#6ab8e8", "outfit": "dress"}]
## Rosa, who owns the Oasis Saloon: red and black, her hair up.
const ROSA_LOOK := {"skin": "#e8c0a0", "hair": "#2a1a1a", "shirt": "#a82a3a", "pants": "#1a1a22", "outfit": "dress", "hair_style": 2}


func _dance_teacher(n: Dictionary) -> void:
	await say([["Step, hop, KICK! Higher, Clara! The saloon crowd wants to see your boots, not your knees!",
		"And one, and two, and kick, kick, kick! From the top, girls!"],
		["Oh, a spectator. Lovely. Sit, don't talk. Watch the can-can and learn something.",
		"Step, hop, KICK! Daisy, your skirt flip is late again!"],
		["Can-can, can-can, can-can. There is no other dance. I don't care what they do in the cities."]][randi() % 3], n["name"])


func _dance_student(n: Dictionary) -> void:
	await say([["Kick, kick, kick... sorry, can't stop. Lucille is watching in the mirror.", "We open at the Oasis when Rosa says we're ready. She never says we're ready."],
		["My legs are going to fall off. Then I'll kick with my arms.", "Lucille says the mirror never lies. The mirror is very rude."],
		["One day I'll dance on a big stage in a city. For now, the Oasis.", "Have you heard the Oasis band? Rosa has them playing her songs every night. They've got a setlist of their own nobody's ever heard."]][int(n["student"])], n["name"])


## The well exposes what Rosa did. The lake ends her water business, and
## the diamond is what settles the musicians' debt.
func _rosa(world, n: Dictionary) -> void:
	GameState.set_flag("met_rosa")
	if GameState.flag("band_freed"):
		if not GameState.flag("river_restored"):
			await say(["The band took their instruments when they left. I expect you'll see them again once the lake fills."], n["name"])
		elif DesertCrossing.Desert.open(GameState.flags):
			await say(["The lake's full, the barrels are gathering dust, and the band took their instruments. Try Cogsworth if you're looking for them."], n["name"])
		else:
			await say(["The lake's full and my barrels are gathering dust. If you're looking for the band, try the desert."], n["name"])
		if GameState.flag("river_restored") and GameState.flag("dale_heard"):
			await say(["Rosa is folding a page from her ledger into a little paper boat."])
			await say(["It's an old page. Nothing owing on it. ...You tell anybody, it's two gold."], n["name"])
	elif not GameState.flag("well_restored"):
		await say(["Welcome to the Oasis, sugar. Water's two gold a cup.",
			"The well? It's dry. It's empty. Nobody lives down there. Why would anybody live down a well?",
			"So there's no reason to go climbing down to look. Buy a nice cup of water instead."], n["name"])
		if _needs_town_well_key():
			await say(["Besides, it's padlocked. Deputy Rusk over at the jail has the key, and that boy couldn't find his own hat."], n["name"])
	elif not GameState.flag("river_restored"):
		await say(["Yes, there's water in the well again. Until the lake fills, the far shore still needs my barrels.",
			"As for the band, they owe me three summers of rent and water. I have it all down in the ledger."], n["name"])
		if GameState.flag("dale_heard"):
			await say(["...You went down there. Is he eating?", "Never mind. Forget I asked."], n["name"])
	elif GameState.item_count(Rubywave.DIAMOND) > 0:
		await say(["The lake's full. I couldn't get two copper for a cup of water now.",
			"The Rubywave Five still owe me three summers of rent and water. Every coin of it's in my ledger, and I don't forget a coin."], n["name"])
		await Rubywave.pay_debt(world)
	else:
		await say(["Ever since the lake filled, people fetch their own water. My barrels can sit there and rot, I suppose.",
			"The Rubywave Five still owe me three summers of rent and water. Settle that ledger and I'll tear up their contract."], n["name"])


func _relic_count() -> int:
	var n := 0
	for k in RELICS:
		if GameState.flag("relic_" + k):
			n += 1
	return n


# ================================================================ map events
func on_map_enter(world) -> void:
	var id: String = world.map_id
	world.busy = true
	if world.interior and world.map.get("room_key", "") == "skytower" and not GameState.has_world_map():
		await Places.tower_map()
	if id == "cogsworth" and not GameState.flag("mothers_met"):
		await load("res://scripts/story/family_film.gd").play("friendship")
		GameState.set_flag("mothers_met")
	if world.interior and world.map["building"].get("shop", "") == "home" and not GameState.flag("intro_done"):
		# the first morning: you wake up in your bedroom, and Mom has the day's plan downstairs
		if world.map.get("room_key", "") == "home":
			await _intro()
		elif not GameState.flag("woke_up"):
			GameState.set_flag("woke_up")
			await say(["%s! Come on down before you go!" % GameState.player_name], "Mom")
	elif id == "dustwell" and not GameState.flag("missing_trainers"):
		# nobody explains it: the posters on every post say it, and the friends searching the town tell the rest
		GameState.set_flag("missing_trainers")
	elif id == "tidewater" and GameState.flag("got_rod") and not GameState.flag("fish_lesson") and not world.interior:
		await fish_lesson(world)
	elif id == "gravenmoor" and not GameState.flag("ghost_merge"):
		GameState.set_flag("ghost_merge")
		# The fog and lit lamps establish the mood. Mort and Clover explain ghost beasts when spoken to.
	elif id == "reef" and not GameState.flag("seen_reef"):
		GameState.set_flag("seen_reef")
	elif id == "route9" and GameState.flag("ritual_done") and not GameState.flag("seen_roots"):
		GameState.set_flag("seen_roots")
	elif id == "route10" and not GameState.flag("seen_moor"):
		GameState.set_flag("seen_moor")
	if id == "reef" and GameState.flag("well_boat_landing"):
		await _boat_crash(world)
	if id == "reef":
		for n in world.npcs.values():
			if n.get("id", "") == "summon_coach":
				await talk(world, n)
				break
	await ScarabaTown.on_enter(world)
	await AfterValkoog.on_enter(world)
	await ChurchChapter.on_enter(world)
	await CastleChapter.on_enter(world)
	# Valkoog's halls: the wind drawn and turning, the twins' first words in each (air_temple.gd)
	await AirTemple.on_enter(world)
	world.busy = false
	world.refresh_npc_marks()
	# a teacher who can see you where you've arrived stops you straight away
	await world.spot_you()


func _intro() -> void:
	GameState.set_flag("intro_done")
	# This short objective survives skipping the film. The hero knows nothing about the tower.
	await say(["First day of spring, %s! The beasts are waking and trainer season is officially open!" % GameState.player_name,
		"Elder Rowan has your first egg in the plaza. Hatch it at the Beast Center before you head out.",
		"Then go east along the Coastal Path to Bellerive. Uncle Rafe has your dad's flute, and he's promised to teach you."], "Mom")


## Uncle Rafe's lessons in Bellerive: the flute, then Weaken. Kept short: he plays the song once, then you play it
## back (the 30-second lesson clock, see flute_game.gd). Returns true when all are done.
func uncle_lessons() -> bool:
	var who := "Uncle Rafe"
	var b_key := "B" if Prefs.touch_enabled() else "B (the S key)"
	var lesson := {"lesson": true, "performer": who}
	if not GameState.has_flute():
		await say(["%s! Look at you, all grown up, with a beast of your own and everything!" % GameState.player_name,
			"Here's what you came for: your father's reed flute. Songs can lift your beasts and trip up a foe."], who)
		GameState.gear["flute"] = "reed_flute"
		GameState.set_flag("reed_flute")
		Sfx.play("capture")
		UI.toast("Received the Reed Flute!", "item:reed_flute")
		await say(["You can play it on your own turn in battle."], who)
	if not GameState.knows_song("weaken"):
		await say(["First song: Weaken. It makes every foe drop its guard. Here, I'll play it for you.",
			"Each line on the sheet is a button: left, right, A and %s, from the bottom up. When I stop, it's your turn: play the notes left to right." % b_key], who)
		if not await Places.learn_attempts("weaken", who, 0.0, lesson):
			await say(["No rush, kid. Come back whenever you want another go."], who)
			return false
		await say(["Ha! That's your father's knack, right there.",
			"In a battle nobody plays it for you: read the sheet and go. Finish while the bar's green for full power. Three wrong notes spoil it."], who)
		await say(["One thing no song can do is make a wild beast yours. New beasts only ever come from eggs: beat a wild one and now and then it leaves an egg behind.",
			"That's my %s! Practise your songs from the Flute page of your book." % GameState.hero_word("nephew", "niece", "star"),
			"Oh, and the Bellerive Arena only lets in trainers with a flute. Go show Captain Marina what you can do!"], who)
	return true


func _lessons_done() -> bool:
	return GameState.has_flute() and GameState.knows_song("weaken")


## Called before an exit (map edge, door mat or stairs) is used. Returning false cancels the step.
func can_use_exit(world, ex: Dictionary) -> bool:
	# A save on the far side of Bram's two occupied tiles must still pass his check.
	if world.map_id == "caccoon" and ex["to"] == "route1" and not GameState.has_world_map():
		await _bram_map_hint()
		return false
	if not BuildEdition.allows_map(ex["to"]):
		await say(["The demo's journey ends at Dustwell. You can keep exploring and battling in the places you've reached."])
		return false
	# a door kept shut until its flag is set (map_loader.gd "locked_doors"): Dibble's, in the well, takes Nub's key
	if ex.has("locked_by") and not GameState.flag(String(ex["locked_by"])):
		# (a room's own words for its shut door, "locked_lines" {room beyond: lines}: the church tunnels' gates)
		var lines: Array = world.map.get("room", {}).get("locked_lines", {}).get(String(ex.get("room", "")), [])
		if not lines.is_empty():
			await say(lines)
			return false
		return await _well_door()
	if world.map_id == "dustwell_channel" and ex["to"] == "route4" and not GameState.flag("river_restored"):
		await say(["The lake is still dry. Restore the spring so Captain Reed can take you to the Mesa Trail."])
		return false
	# the Scaraba Desert's seams and its edge (desert_crossing.gd)
	if not await DesertCrossing.use_exit(world, ex):
		return false
	if not world.interior:
		return true
	# the first time you go to leave home, the phone rings: Dad, calling from work (answer it, and the game's saved)
	if world.map["building"].get("shop", "") == "home" and not GameState.flag("called_dad") and not String(ex["to"]).contains("#"):
		if world.get_node_or_null("Ringer") != null:
			await say(["The phone's still ringing, sweetie! Go on, answer it."], "Mom")
			return false
		Phone.ring(world)
		await say(["Ring-ring! Ring-ring!"])
		await say(["Oh! The phone! Could you get that, sweetie? It's probably your father, calling from work."], "Mom")
		return false
	var key: String = world.map.get("room_key", "")
	var going_up := String(ex["to"]).contains("@") and int(String(ex["to"]).get_slice("@", 1)) > int(world.map.get("floor_num", 1))
	if not going_up:
		return true
	if key.begins_with("ceo_"):
		for p in world.npcs:
			var n: Dictionary = world.npcs[p]
			if n.has("robot_body") and not GameState.flag(n.get("flag", "")):
				await say(["A Gearheart Sentry's red eye swivels towards you. \"STAIRWELL LOCKED. DEFEAT ALL SENTRIES ON THIS FLOOR.\""])
				return false
	elif key == "cathedral" and not GameState.flag("nyx_defeated"):
		await say(["Commander Nyx blocks the way to the crypt stairs."], "Commander Nyx")
		return false
	elif key == "crypt_1" and not GameState.flag("guardian_ghost"):
		await say(["A wall of shadow seals the stairs down. Something in the crypt still stirs: its guardian, Nocthrax.",
			"Win it over first. The crypt's singing stones hold its song."])
		return false
	return true


func can_enter(world, b: Dictionary) -> bool:
	match b["shop"]:
		"arena":
			if not GameState.has_flute():
				await say(["Hold it! Arena rules: every challenger brings a flute. Songs are half the battle in here!",
					"No flute, no entry. Come back when you've got one."], "Arena Doorman")
				return false
		"hideout":
			if b.get("sealed_tunnel", false):
				await say(["The old tunnel has caved in."])
				return false
			if b.get("well", false) and b.get("dry", false):
				# Scaraba's old well (interior_maps.gd well_scaraba): no beavers, just a small cave and a chest
				return await ask("The old well is bone dry. A rope ladder hangs down into the dark. Climb down?")
			if b.get("well", false):
				if not GameState.flag("well_unlocked"):
					if GameState.item_count("town_well_key") == 0:
						await say(["The town well is bone dry, and a chain and padlock hold its hatch shut. Somebody must have the key."])
						return false
					await say(["You turn Deputy Rusk's key in the padlock, and the chain rattles loose."])
					GameState.set_flag("well_unlocked")
					GameState.remove_item("town_well_key")
				# once Dale's lesson has the spring running again, the well is full, but the ladder still hangs down its side
				# (docs/dustwell-water-arc.md)
				if GameState.flag("well_restored"):
					return await ask("Cool, clear water is running in the well again. The beavers' rope ladder still hangs down the side. Climb down?")
				return await ask("The well is bone dry. A rope ladder hangs down into the dark. Climb down?")
			if not b.get("cliff_cave", false):
				if ScarabaCastle.live:
					await say(["The Jackals' old camp. Cold ashes, and nobody home."])
				elif not GameState.flag("met_sheriff"):
					await say(["A crude wooden door in the rock. Rough voices and laughter echo from inside...",
						"Maybe you should talk to someone in Scaraba before barging in."])
					return false
	return true


# ================================================================ field moves
## The player examined an obstacle group. A party beast of the right element clears it.
func field_move(world, grp: Dictionary) -> void:
	var info: Dictionary = WorldDB.OBSTACLES.get(grp["char"], {})
	if info.has("item"):
		await _item_obstacle(world, grp, info)
		return
	if info.get("flyer", false):
		await _flyer_obstacle(world, grp)
		return
	var elements: Array = grp["elements"]
	var who = GameState.party_element(elements)
	var name: String = grp["name"]
	if who == null:
		var els := []
		for e in elements:
			els.append(e)
		var need := " or ".join(els) if els.size() < 4 else "any"
		await say(["A %s blocks the way." % name, "A healthy %s beast could clear it." % need if need != "any" else "Any healthy beast could help clear it."])
		return
	var el: String = who.element
	if el not in elements:
		el = who.element2
	var mv_name := ""
	for mv in who.moves:
		var m := MoveDB.get_move(mv)
		if m.get("el", "") == el and m.get("kind", "") == "attack":
			mv_name = m["name"]
			break
	if mv_name == "":
		mv_name = {"fire": "a burst of flame", "water": "a jet of water", "earth": "a mighty tackle", "air": "a gust of wind"}.get(el, "its power")
	if not await ask("A %s blocks the way. Should %s use %s?" % [name, who.nickname, mv_name]):
		return
	Sfx.play({"fire": "fire", "water": "ice", "earth": "smash", "air": "fly"}.get(el, "smash"))
	await UI.flash(Color({"fire": "#ff9a50", "water": "#80c8ff", "earth": "#c8a070", "air": "#e0fff0"}.get(el, "#ffffff")), 1)
	GameState.set_flag(grp["flag"])
	world.clear_obstacle(grp)
	var verb: String = WorldDB.FIELD_VERBS.get(el, "cleared it")
	if grp["kind"] == "vines":
		verb = "burned the brambles to ash" if el == "fire" else "sliced the brambles down with razor-sharp wind"
	elif grp["kind"] == "chasm":
		verb = "toppled a tree across the ravine to make a bridge"
	elif grp["kind"] == "driftwood" and el == "water":
		verb = "washed it out to sea"
	await say(["%s used %s and %s!" % [who.nickname, mv_name, verb]])


## A broken bridge (or similar) fixed with a key item.
## Fisher Gil, on the Bellerive pier: he offers you his spare pole, and once you've taken it, shows you how to fish.
func _fisher(world) -> void:
	var who := "Fisher Gil"
	if not GameState.flag("fisher_met"):
		GameState.set_flag("fisher_met")
		await say(["Ahoy! Gil's the name. Been fishing off this pier since before there was a pier.",
			"Water beasts live all round the docks. Hook one, reel it in, and it'll come out fighting. Beat it and it might leave an egg!",
			"Fancy a go? There's a spare pole in my shack, right there on the planks. Go on in and take it."], who)
		return
	if GameState.flag("got_rod") and not GameState.flag("fish_lesson"):
		await fish_lesson(world)
		return
	if not GameState.flag("got_rod"):
		await say(["The spare pole's in my shack, just along the planks. Help yourself!"], who)
		return
	await say([["They bite best where the water ripples. Cast anywhere else and you'll mostly catch your breath.",
		"No bait? They'll still bite. But put some worms on your hook and the bigger ones come up. The island folk sell them.",
		"Further on, they sell fancy lures. Shiny ones bring up beasts I've only heard about in songs."][randi() % 3]], who)


## Gil's spare pole in his shack: yours once you've asked him, and taking it without asking is stealing.
func _take_rod(world, n: Dictionary) -> void:
	if not GameState.flag("fisher_met"):
		await say(["A fishing pole, leaning in the corner. It isn't yours.",
			"Taking somebody's things without asking is stealing, and stealing is bad! Whoever owns it is probably fishing off the pier outside."])
		return
	GameState.set_flag("got_rod")
	GameState.receive_item("fishing_rod")
	world.remove_npc(n)
	UI.pickup("fishing_rod")
	await say(["You took Gil's spare fishing pole. He'll want to see you use it!"])


## Out of the shack with his pole: Gil stops you and shows you how to fish, off the deck in front of it (something
## always bites, the line is gentler, and you can't lose it for good: he has you try again).
func fish_lesson(world) -> void:
	var who := "Fisher Gil"
	await say(["Hold on there! Before you go dropping that line just anywhere, let me show you how it's done.",
		"See the water rippling? That's where they're feeding. Face the water, press A, and your line's in."], who)
	var t: Vector2i = world.player_pos + world.facing
	if MapGen.get_t(world.map, t.x, t.y) != MapGen.WATER:
		for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
			if MapGen.get_t(world.map, world.player_pos.x + d.x, world.player_pos.y + d.y) == MapGen.WATER:
				t = world.player_pos + d
				break
	world.facing = t - world.player_pos
	while true:
		var res := await Fishing.cast(world, t, true, who)
		if res == "landed":
			break
		if res == "":
			return
		await say([{"cancelled": "Patience! Don't reel in before it bites. Let's go again.",
			"too_fast": "Too eager! Steady taps, not a frenzy. Again!",
			"too_slow": "Faster than that, or it wriggles free. Again!"}.get(res, "Ah, it got away! Happens to the best of us. Again!")], who)
	GameState.set_flag("fish_lesson")
	await say(["Not bad at all for a first catch!",
		"You can fish in any water you can reach, but the ripples are where they bite. And put some bait on your hook: it stays on till something bites, and the better the bait, the bigger the beast."], who)


## The fishing pole leaning in Gil's shack: a long cane pole, its reel, and a coil of line.
func _pole_mesh() -> Mesh:
	var k := VBld.Kit.new()
	k.box("color", Vector3(0, 1.05, -0.3), Vector3(0.05, 2.1, 0.05), Color("#7a5a32"))
	k.box("color", Vector3(0, 0.55, -0.26), Vector3(0.12, 0.12, 0.08), Color("#3a3a40"))
	k.box("color", Vector3(0, 0.03, -0.3), Vector3(0.3, 0.06, 0.3), Color("#e8e0c8"))
	return k.mesh()


## Old Hal the builder, in his cabin by the washed-out footbridge: he's too tired to mend it himself, so he lends you
## the logs stacked by his door; once it's mended, he gives you an egg to hatch at the next Beast Center.
func _builder() -> void:
	var who := "Old Hal"
	var bf := _bridge_flag()
	var mended: bool = bf != "" and GameState.flag(bf)
	if mended and not GameState.flag("builder_egg"):
		await say(["You mended my footbridge? All by yourself? Well, I'll be. My knees thank you. So does my back.",
			"A deal's a deal. Here: an egg I found washed up after the storm. Have Nurse Clover at the Beast Center in Bellerive hatch it for you."], who)
		GameState.add_egg(BUILDER_EGG)
		GameState.set_flag("builder_egg")
		Sfx.play("pickup")
		UI.toast("Received a beast egg!", GameState.EggLooks.icon(GameState.eggs.back()) if not GameState.eggs.is_empty() else "notice")
		return
	if mended:
		await say(["Look after that egg! And mind the footbridge. It wobbles. It's meant to. Probably."], who)
		return
	if GameState.flag("builder_asked"):
		await say(["The logs are stacked right outside my door. Lay them across the old posts in the creek and come back.",
			"I'd do it myself, but I've done my sitting down for the day, and I'm not stopping now."], who)
		return
	GameState.set_flag("builder_asked")
	await say(["Oh! A visitor. I'm Hal, the builder round here. Built that footbridge myself, forty years ago.",
		"Then the storm took it. I've hauled the logs back from the storm trees, but these old bones are too tired to build it again.",
		"Tell you what: the logs are stacked by my door. Lay them across the old posts in the creek, and I'll give you a beast egg I found."], who)


## Cal works from the far bank. His tools open a shortcut after the player has walked around the canyon.
func _mesa_builder(world, who: String) -> void:
	var flag: String = world.map["rope_bridge"]["flag"]
	if GameState.flag(flag):
		await say(["The bridge is holding up. Saved me a long walk home last night."], who)
	elif GameState.item_count("mesa_bridge_tools") > 0:
		await say(["My tools! That's my hammer, all right. It didn't have teeth marks when I lost it.",
			"Give me a moment to bolt the new anchors in. I've got the planks and rope right here.",
			"Once I'm done, you'll be able to take the bridge straight across."], who)
		GameState.remove_item("mesa_bridge_tools")
		GameState.set_flag(flag)
		Sfx.play("item")
		await GameState.main.reload_map()
	elif GameState.flag("mesa_builder_asked"):
		await say(["I dropped my tool roll near the first mesa west of the desert entrance.",
			"There's a cave at the foot of the cliff. Have a look there if you're passing."], who)
	else:
		await say(["You came all the way around? I'm Cal. I look after this bridge.",
			"I've got the rope and planks, but my tool roll fell off the cart in the Scaraba Desert.",
			"If you're headed that way, check the first mesa west of the entrance. There's a hole in the cliff at ground level."], who)
		GameState.set_flag("mesa_builder_asked")
		world.refresh_npc_marks()


func _scaraba_bever(who: String) -> void:
	if GameState.flag(TUCK_DEFEATED):
		if GameState.flag("mesa_bridge_repaired"):
			await say(["Cal got his bridge fixed? Good. Tell him to keep that saw sharp."], who)
		else:
			await say(["Tell Cal those tooth marks mean the hammer passed inspection."], who)
		return
	if GameState.alive_party().is_empty():
		await say(["Let your beasts get some rest. I want a proper fight."], who)
		return
	var needs_tools := not GameState.flag("mesa_bridge_repaired") and GameState.item_count("mesa_bridge_tools") == 0
	var has_diamond := not GameState.flag(Desert.DIAMOND_CHEST_FLAG) and not GameState.flag("band_freed") and GameState.item_count(Rubywave.DIAMOND) == 0
	if needs_tools:
		await say(["Cal's tools? I found them outside and I've been using them to dig for treasure.",
			"I'm keeping them unless you can beat me and my Quillers."], who)
	else:
		await say(["I dug all this with Cal's tools. I'm back to using my teeth now.",
			"Since you came all the way down here, how about a battle?"], who)
	var result := await trainer_battle({"name": "Tuck", "cls": "Bever", "look": TUCK_LOOK,
		"team": [[12, 21], [12, 22]], "claws": true, "shield": BEAVER_SHIELD, "reward": 400, "boss": true})
	if result != "win":
		return
	var gift := {}
	var lines := ["All right, you win."]
	if needs_tools:
		lines.append("Take Cal's tools. I was getting better at digging with my teeth anyway.")
		gift["mesa_bridge_tools"] = 1
	if has_diamond:
		lines.append("Here, take this diamond. You could pay off a massive debt with that rock.")
		lines.append("I don't need it. Bevers don't have debt.")
		gift[Rubywave.DIAMOND] = 1
	await say(lines, who)
	# Tuck dug the diamond out of the caravan chest. Both ways of finding it use the same claim flag.
	if has_diamond:
		GameState.set_flag(Desert.DIAMOND_CHEST_FLAG)
	_give(gift)
	GameState.set_flag(TUCK_DEFEATED)
	GameState.main.world.refresh_npc_marks()


## The stack of logs by the builder's door: his to lend, once he's asked you to mend the footbridge.
func _logpile(world, n: Dictionary) -> void:
	if not GameState.flag("builder_asked"):
		await say(["A neat stack of logs, fresh from the storm trees. They must belong to whoever lives in the cabin."])
		return
	GameState.set_flag("logs_taken")
	_give({"bridge_log": 5})
	world.remove_npc(n)
	await say(["You heave the logs onto your shoulder. Oof. Now, to the old footbridge's posts in the creek."])


## The logs stacked by the builder's door, as seen in the world: three side by side, two on them, one on top, lying
## across the way you look at them.
func _log_pile() -> Mesh:
	var VPr = load("res://scripts/gfx/voxel_props.gd")
	var src: ArrayMesh = VPr.log_mesh(14, 3.0)
	var arr := src.surface_get_arrays(0)
	var sv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var sn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var sc: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var r := src.get_aabb().size.y / 2.0
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var cols := PackedColorArray()
	var turn := Basis.IDENTITY
	for sp in [[-1.0, 0], [0.0, 0], [1.0, 0], [-0.5, 1], [0.5, 1], [0.0, 2]]:
		var off := Vector3(0, float(sp[1]) * r * 1.75, float(sp[0]) * r * 2.02)
		for i in sv.size():
			verts.append(turn * sv[i] + off)
			normals.append(turn * sn[i])
			cols.append(sc[i])
	var out_arr := []
	out_arr.resize(Mesh.ARRAY_MAX)
	out_arr[Mesh.ARRAY_VERTEX] = verts
	out_arr[Mesh.ARRAY_NORMAL] = normals
	out_arr[Mesh.ARRAY_COLOR] = cols
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arr)
	out.surface_set_material(0, src.surface_get_material(0))
	return out


## The washed-out footbridge: lay the builder's logs across the creek, one after another.
func _item_obstacle(world, grp: Dictionary, info: Dictionary) -> void:
	var item: String = info["item"]
	var need := int(info.get("need", 1))
	var key: String = grp["flag"] + "_logs"
	var placed := int(GameState.flags.get(key, 0))
	if GameState.item_count(item) <= 0:
		if placed == 0:
			await say(["The footbridge has washed away. Only its four posts are left standing in the creek.",
				"Whoever lives in the log cabin just west of here might know something about it."])
		else:
			await say(["%d of %d logs are laid across the creek. The rest are by the builder's door." % [placed, need]])
		return
	if not await ask("Lay the builder's logs across the creek?"):
		return
	while GameState.item_count(item) > 0 and placed < need:
		GameState.remove_item(item)
		placed += 1
		GameState.set_flag(key, placed)
		Sfx.play("smash", 0.2)
		await world.place_bridge_log(grp, placed)
	if placed < need:
		await say(["Thunk! %d of %d logs in place. The rest must still be by the builder's door." % [placed, need]])
		return
	GameState.set_flag(grp["flag"])
	world.clear_obstacle(grp)
	world.finish_footbridge(grp)
	Sfx.play("levelup")
	await say(["The last log rolls snugly into place. The footbridge is finished!", "It wobbles a bit. Don't jump on it. Old Hal will want to hear about this!"])


## A cliff with a rope at the top: a beast with wings flies up and drops it down.
func _flyer_obstacle(world, grp: Dictionary) -> void:
	var who = GameState.party_flyer()
	if who == null:
		await say(["A sheer cliff, far too steep to climb. A rope ladder is coiled at the very top.",
			"If only something with wings could fly up there and drop it down..."])
		return
	if not await ask("A rope ladder is coiled at the top of the cliff. Should %s fly up and drop it down?" % who.nickname):
		return
	Sfx.play("fly")
	await UI.flash(Color("#e0fff0"), 1)
	GameState.set_flag(grp["flag"])
	world.clear_obstacle(grp)
	Sfx.play("levelup")
	await say(["%s flaps up the cliff, tugs the rope free with its beak and lets it tumble down. Clatter!" % who.nickname,
		"The rope ladder hangs all the way to the bottom. Up you go!"])


## The road blockers: the mine checkpoint (needs a Miner's Pass), the Jungle Warden and the Legion sentinel (battles).
func _blocker(world, n: Dictionary) -> void:
	match n["id"]:
		"inspector":
			if GameState.item_count("miner_pass") > 0:
				await say(["A Miner's Pass, signed by Foreman Gorran himself! Everything's in order.",
					"Mind the drills, keep left of the carts, and don't lick the copper. On you go!"], n["name"])
				GameState.set_flag("mine_pass_ok")
				world.remove_npc(n)
				Sfx.play("door")
				return
			await say(["Halt! This is a Copperpick Mining Co. checkpoint. Nobody passes without a Miner's Pass.",
				"Want one? Foreman Gorran hands them out. He runs the arena back in Copperpick.",
				"Beat him there and he might just sign one for you. He respects a strong trainer. And a firm handshake."], n["name"])
		"warden", "sentinel":
			var warden: bool = n["id"] == "warden"
			if GameState.alive_party().is_empty():
				await say(["Your beasts can hardly stand. Heal them first."], n["name"])
				return
			await say(n["lines"], n["name"])
			var res := await trainer_battle({"name": n["name"].get_slice(" ", 1), "cls": n["name"].get_slice(" ", 0), "team": n["team"], "boss": true,
				"look": n.get("look", {}), "defeat": n["defeat"], "reward": 2400 if warden else 3600})
			if res != "win":
				return
			GameState.set_flag(n["flag"])
			world.remove_npc(n)
			await say([("The Warden steps aside and bows. The way into the deep jungle is open." if warden else
				"The sentinel dissolves into black smoke. The road to Gravenmoor is open.")])


# ================================================================ conversations
func talk(world, n: Dictionary) -> void:
	var previous := _dialogue_npc
	_dialogue_npc = n
	match n.get("kind", ""):
		"keeper":
			await Places.open(n["building"], world)
		"leader":
			await Places.leader_talk(n["building"])
		"resident":
			await Places.house(n["building"], int(n.get("seed", 0)))
		"trainer":
			await _talk_trainer(world, n)
		"villager":
			await _talk_villager(world, n)
		"guardian":
			await _guardian(world, n)
		"story":
			await _talk_story(world, n)
	if is_instance_valid(world):
		world.refresh_npc_marks()
	_dialogue_npc = previous


func _talk_villager(world, n: Dictionary) -> void:
	var room := String(world.map.get("room_key", ""))
	if room in ["saloon", "saloon_stage"]:
		# (the band's instruments are on the stage, but the band isn't: the room is hearing Rosa's record, and every
		# set they do play is the same few songs over again)
		var pool: Array = ChatterDB.SALOON_FREE if GameState.flag("band_freed") else ChatterDB.SALOON_CONTRACT
		# each regular at their own table has their own opinion of it: the concert hall's two come after the bar's two,
		# so no neighbour in either room repeats the other
		var seats := []
		for p in world.npcs:
			var other: Dictionary = world.npcs[p]
			if String(other.get("kind", "")) == "villager":
				seats.append(other.get("pos", p))
		seats.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
		var at: int = seats.find(n.get("pos", Vector2i.ZERO))
		var first := 0 if room == "saloon" else 2
		await say(pool[posmod(first + maxi(at, 0), pool.size())], n.get("name", "Guest"))
		return
	if n.has("lines"):
		await say(n["lines"], n.get("name", "Guest"))
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(n.get("seed", 0))
	var town: Dictionary = WorldDB.TOWNS.get(world.map_id, {})
	var lines := []
	var r := rng.randi_range(0, 99)
	var quest := ""
	if world.map_id == "shellhaven" and not GameState.flag("island_peace"):
		quest = "Have you seen Kelpwick? Darling little huts! Shame they've walled off the temple. I wanted a carving for my mantelpiece."
	elif world.map_id == "kelpwick" and not GameState.flag("island_peace"):
		quest = "Resort folk carried off the temple's shell lamps as souvenirs. Now the tide comes in crooked."
	elif world.map_id == "sundown":
		# Scaraba's residents talk about what's changed (four states, scaraba_town.gd state())
		var said: Array = ChatterDB.scaraba_lines(ScarabaTown.state(), GameState.flags, GameState.crests)
		quest = said[rng.randi_range(0, said.size() - 1)]
	elif world.map_id == "cogsworth" and not GameState.flag("ceo_defeated"):
		quest = "Those freight wagons aren't carrying machinery. Wren heard people calling from inside. Gearheart's sentries guard every lift."
	if world.map_id == "gravenmoor":
		var pool: Array = ChatterDB.GRAVENMOOR_PEACE if GameState.flag("game_cleared") else ChatterDB.GRAVENMOOR_FOG
		lines = ChatterDB.pick(pool, rng)
	elif r < 10 and not town.is_empty():
		lines.append("Welcome to %s! %s" % [town["name"], town["blurb"]])
	elif r < 24 and quest != "":
		lines.append(quest)
	elif r < 36:
		lines.append(WorldDB.TIPS[rng.randi_range(0, WorldDB.TIPS.size() - 1)])
	elif r < 46 and town.has("signature"):
		# the town's mascot and the move it teaches its own kind
		var race := int(town["mascot"])
		var tip: String = ChatterDB.MASCOT_MOVE[rng.randi_range(0, ChatterDB.MASCOT_MOVE.size() - 1)]
		lines.append(tip.replace("{mascot}", RaceDB.race_name(race)).replace("{move}", MoveDB.get_move(town["signature"])["name"]).replace("{lv}", str(MoveDB.SIGNATURE_LEVEL)))
	elif r < 62 and ChatterDB.TOWNS.has(world.map_id):
		var town_pool: Array = ChatterDB.dustwell_lines(GameState.flags) if world.map_id == "dustwell" else ChatterDB.TOWNS[world.map_id]
		lines = ChatterDB.pick(town_pool, rng)
	else:
		lines = ChatterDB.pick(ChatterDB.QUIRKY, rng)
	# Dustwell's own news rides along with whoever you stop to talk to: while the sheriff is away in Scaraba over the
	# missing trainers, everyone has word of the lead he found there
	if world.map_id == "dustwell" and not GameState.flag("trainers_freed") and not GameState.flag("jail_ambush"):
		lines = lines + [ChatterDB.DUSTWELL_NEWS[rng.randi_range(0, ChatterDB.DUSTWELL_NEWS.size() - 1)]]
	# and a casual hint about what to do next (it changes once you've done it)
	var hints: Array = ChatterDB.hints(next_goal(), GameState.flags, GameState.crests)
	if not hints.is_empty():
		lines = lines + [hints[rng.randi_range(0, hints.size() - 1)]]
	await say(ChatterDB.fill(lines, GameState.player_name), n.get("name", ""))


func _castle_reached() -> bool:
	return ScarabaCastle.live and (GameState.visited.has("sundown") or GameState.flag("met_jackals") or GameState.flag("leader_missing")
		or GameState.flag("met_sheriff") or GameState.flag("north_road_open") or GameState.crests.has(WorldDB.ARENAS["sundown"]["crest"]))


## The castle chapter's next step, beats C1 to C14 (docs/scaraba-castle-plan.md); "" once the Spur Crest is won or the
## journey is already past Scaraba. Later beats are asked first, so a flag a save lacks never sends it back.
func _castle_goal() -> String:
	if GameState.flag("north_road_open") or GameState.crests.has(WorldDB.ARENAS["sundown"]["crest"]):
		return ""
	if GameState.flag("trainers_freed"):
		return "castle_crest"
	var found := GameState.flag("hoss_confessed") or GameState.flag("sable_rescued")
	if found and (GameState.flag("jail_ambush") or GameState.flag("gust_learned")):
		return "castle_square"
	for step in [["jail_ambush", "castle_tunnels"], ["gust_learned", "castle_jail"], ["fifth_sage_known", "castle_wizards"],
			["dragon_stone", "castle_pinwheel"], ["dragon_door_open", "castle_dragon"]]:
		if GameState.flag(step[0]):
			return step[1]
	if GameState.flag("wind_stone_1") and GameState.flag("wind_stone_2"):
		return "castle_temple"
	if GameState.flag("twins_found"):
		return "castle_stones"
	# (jackal_job: a save from before the sheriff thread, already past the staff door)
	for step in [["sheriff_seen", "castle_dungeon"], ["jackal_job", "castle_dungeon"], ["sheriff_asked", "castle_sheriff"]]:
		if GameState.flag(step[0]):
			return step[1]
	return "castle_gate"


## What the player should do next, for the townsfolk's hints (ChatterDB.HINTS).
func next_goal() -> String:
	if BuildEdition.is_demo() and GameState.flag("river_restored"):
		return "demo_freeplay"
	for step in [["got_egg", "egg"], ["has_starter", "hatch"]]:
		if not GameState.flag(step[0]):
			return step[1]
	if GameState.map_id.get_slice("#", 0) == "caccoon" and not GameState.has_world_map():
		return "world_map"
	if not GameState.flag("tutorial_done"):
		var bf := _bridge_flag()
		# the footbridge mended: Old Hal's egg waits in his cabin
		if bf != "" and GameState.flag(bf) and not GameState.flag("builder_egg"):
			return "builder_egg"
		# the builder's logs, still to be laid across the footbridge
		if GameState.flag("builder_asked") and bf != "" and not GameState.flag(bf):
			return "bridge"
		return "path"
	if not GameState.has_flute():
		return "flute"
	if not _lessons_done():
		return "rafe"
	# Bellerive's arena: its coaches' lessons, then Tide Captain Marina's crest (the ferry wants it)
	if not arena_lessons_done("tidewater"):
		return "arena"
	if not GameState.crests.has(WorldDB.ARENAS["tidewater"]["crest"]):
		return "marina"
	if not GameState.flag("shell_heard") and not GameState.flag("kelp_heard"):
		return "ferry"
	# Kelpwick's side of the story, then Reef Warden Nerissa, whose win gets the villagers off the reef path
	if not GameState.flag("kelp_heard") and not GameState.flag("island_peace"):
		return "chiefs"
	if GameState.flag("guardian_water") and not GameState.flag("well_restored") and not GameState.flag("met_sheriff"):
		if not GameState.flag("missing_trainers"):
			return "dustwell_arrival"
		if not GameState.flag("met_rosa") and not GameState.flag("well_beaver_0"):
			return "visit_rosa"
		if _needs_town_well_key() and not GameState.flag("well_beaver_0"):
			return "well_lock"
		# down the well, beaver by beaver, to Dale (docs/dustwell-water-arc.md)
		for step in [["well_beaver_0", "well"], ["well_bridge_1", "well_planks"], ["well_beaver_1", "well_nub"],
				["well_beaver_2", "well_door"], ["well_bridge_3", "well_rope"], ["well_beaver_3", "well_crumb"],
				["well_ladder_set", "well_ladder"], ["well_beaver_4", "well_velvet"], ["dale_met", "well_wizard"]]:
			if not GameState.flag(step[0]):
				return step[1]
		return "dale"
	if GameState.flag("well_restored") and not GameState.flag("river_restored"):
		if GameState.learned_spell("torrent") and GameState.has_spell_stone("torrent"):
			return "river"
		return "sanctuary" if GameState.flag("water_mages_found") else "torrent"
	# once Scaraba is reached, the castle chapter's steps stand where the old Scaraba and Valkoog ones did
	var castle := _castle_reached()
	if castle:
		var goal := _castle_goal()
		if goal != "":
			return goal
	if GameState.flag("river_restored") and not GameState.flag("met_sheriff") and not castle:
		if GameState.visited.has("sundown"):
			return "meet_dalton"
		if not BuildEdition.is_demo():
			if GameState.item_count(Rubywave.DIAMOND) > 0 and not GameState.flag("band_freed"):
				return "desert_debt"
			if GameState.flag("band_freed") and not DesertCrossing.Desert.open(GameState.flags):
				return "desert_band"
			if GameState.flag("desert_star_seen") and not GameState.flag("band_freed"):
				return "desert_diamond"
			if DesertCrossing.Desert.open(GameState.flags):
				return "desert_trail"
		return "board_riverboat"
	for step in [["island_peace", "warden"], ["guardian_water", "temple"], ["met_sheriff", "desert"], ["met_grubb", "grubb"], ["met_twins", "twins"],
			["bandits_cleared", "bandits"], ["guardian_air", "winds"], ["north_road_open", "north_gate"], ["mine_pass_ok", "mine"], ["ceo_defeated", "gearhart"],
			["tower_cages_opened", "rescue"],
			["guardian_fire", "flame"], ["relic_quest", "jungle"], ["ritual_done", "relics"], ["guardian_earth", "roots"],
			["nyx_defeated", "gravenmoor"], ["game_cleared", "vexmora"]]:
		if castle and step[1] in ["desert", "grubb", "twins", "bandits", "winds"]:
			continue
		if not GameState.flag(step[0]):
			return step[1]
	return "done"


func _talk_trainer(world, n: Dictionary) -> void:
	var name: String = "%s %s" % [n.get("cls", "Trainer"), n.get("name", "")]
	var song: String = n.get("song", "")
	if GameState.flag(n.get("flag", "")):
		if song != "" and n.get("encore", false) and not GameState.knows_song(song) and not GameState.alive_party().is_empty():
			if await ask("Back for an encore? Battle me again and I'll play the %s for you!" % SongDB.song_name(song), name):
				await trainer_battle({"name": n.get("name", ""), "cls": n.get("cls", "Trainer"), "team": n["team"], "defeat": "What an encore!",
					"look": n.get("look", {}), "song": song, "flute_skill": n.get("flute_skill", 0.8), "encore": true, "reward": 60})
			return
		await say([n.get("defeat", "Good battle!") if typeof(n.get("defeat")) == TYPE_STRING else "Good battle!"], name)
		# (a game saved before Kit kept the logs in his cabin: he hands over any the footbridge still needs)
		if n.get("gift", {}).has("bridge_log") and logs_missing() > 0:
			await say(["Oh! You still need logs for the footbridge? Here, I've got plenty!"], name)
			_give({"bridge_log": 1})
		return
	if GameState.party.is_empty():
		await say(["You don't have any beasts? Come back once you've hatched one!"], name)
		return
	if n.has("lesson"):
		# a lesson can't be lost: it starts with your beasts at their best
		GameState.heal_party()
	if GameState.alive_party().is_empty() and GameState.shield <= 0:
		await say(["Your beasts are too tired to battle! Heal them first."], name)
		return
	if n.has("needs") and not GameState.flag(String(n["needs"])):
		await say([String(n.get("first", "Come back once you've had the other lesson!"))], name)
		return
	await say(n.get("lines", ["Let's battle!"]), name)
	var def := {"name": n.get("name", ""), "cls": n.get("cls", "Trainer"), "team": n["team"], "defeat": n.get("defeat", ""),
		"look": n.get("look", {}), "robot_body": n.get("robot_body", ""), "song": song, "boss": n.get("bandit_boss", false), "flute_skill": n.get("flute_skill", 0.8), "encore": n.get("encore", false)}
	for k in ["lesson", "reward", "claws", "shield"]:
		if n.has(k):
			def[k] = n[k]
	var res := await trainer_battle(def)
	if res != "win":
		return
	GameState.set_flag(n["flag"])
	if n.get("id", "") == "beaver":
		await _beaver_won(n, name)
	if n.has("lesson"):
		await _lesson_done(n, name)
		# Any automatic teacher who can see you steps in; manual teachers wait to be spoken to.
		await world.spot_you()
	if n.get("vanish", false):
		world.remove_npc(n)
	if n.get("bandit_boss", false):
		GameState.set_flag("bandits_cleared")
		Sfx.play("levelup")
		await say(["\"Alright, alright! We're leavin'! The desert's all yours!\"",
			"Bart the Jackal and his gang scatter into the dunes. The Scaraba Desert is safe to cross again!"])
	elif n.get("legion", false) and not GameState.flag("met_legion"):
		GameState.set_flag("met_legion")
		await say(["So the rumours are true... The Umbral Legion is here, with beasts twisted into shadow.",
			"Those ghost beasts had no weakness at all. You'll need strong, merged beasts to stand against them."])


## After a teacher's lesson on the Coastal Path: their parting words, a gift (Mae's is the Codex), and once all four
## are done, the path's lessons are over.
func _lesson_done(n: Dictionary, name: String) -> void:
	GameState.heal_party()
	await say(n.get("after", []), name)
	_give(n.get("gift", {}))
	if n.get("codex", false) and not GameState.flag("has_codex"):
		await Codex.receive()
	if LESSON_TRAINERS.all(func(t): return GameState.flag("lesson_" + String(t["lesson"]))):
		GameState.set_flag("tutorial_done")


## A gift. The builder's logs: as many as the footbridge still needs.
func _give(gift: Dictionary) -> void:
	for item in gift:
		var k := logs_missing() if item == "bridge_log" else int(gift[item])
		if k <= 0:
			continue
		GameState.receive_item(item, k)
		UI.pickup(item, k, "pickup")


## The gift Odd Orson has waiting (its place in ORSON_GIFTS), or -1: none until you win another crest.
func orson_gift() -> int:
	for i in ORSON_GIFTS.size():
		if not GameState.flag("orson_gift_%d" % i):
			return i if GameState.crest_count() >= i else -1
	return -1


## One gift a visit; a trainer who stayed away can ask again for the ones they've earned since.
func _orson(who: String) -> void:
	var i := orson_gift()
	if i < 0:
		if GameState.flag("orson_gift_%d" % (ORSON_GIFTS.size() - 1)):
			await say(["My sack's got nothing left that's better than what I gave you. I checked twice. There was half a sandwich."], who)
		else:
			await say(["Nothing for you today. My left sock says you haven't won a new crest.",
				"Win one from an arena and come see me. I'll dig out something nicer."], who)
		return
	var item: String = ORSON_GIFTS[i]
	if i == 0:
		await say(["You're staring at the duck. Everyone stares at the duck. He's the brains of the business.",
			"I'm Orson. I collect things, and then I give them to the right people. Here, start with this."], who)
	elif i == ORSON_GIFTS.size() - 1:
		await say(["All eight crests. The duck owes me a shilling.",
			"I've carried one thing since before this cove had a pier. It's warm, it hums, and it isn't for selling.",
			"I was waiting to see who'd come back eight times. Put it on a beast you love."], who)
	else:
		await say([["A new crest! It suits you. Hold on, it's in the sack somewhere.",
				"I felt that crest from here. Well, the duck did. Rummage, rummage... aha.",
				"Another crest! Then the last thing I gave you simply won't do."][i % 3]], who)
	GameState.set_flag("orson_gift_%d" % i)
	_give({item: 1})
	if orson_gift() >= 0:
		await say(["And I still owe you for another crest. Ask me again, one thing at a time."], who)
	elif i < ORSON_GIFTS.size() - 1:
		await say(["Come back with your next crest. There's better further down the sack."], who)


## A town's mascot: it teaches its town's signature move (WorldDB.TOWNS "signature", MoveDB.SIGNATURE) to a beast of
## its own line at Lv 40 or more, and only to one of those; anyone else just gets its antics.
func _mascot(world, n: Dictionary) -> void:
	Sfx.play("growl")
	var town: Dictionary = WorldDB.TOWNS.get(world.map_id, {})
	var race := int(town.get("mascot", -1))
	var mv: String = town.get("signature", "")
	var name: String = n.get("name", "")
	var kin: Array = GameState.party.filter(func(b): return RaceDB.first_form(b.race) == RaceDB.first_form(race) and not b.ghost)
	if mv == "" or kin.is_empty():
		await say([String(ChatterDB.MASCOT[randi() % ChatterDB.MASCOT.size()]) % name])
		return
	var move_name: String = MoveDB.get_move(mv)["name"]
	var ready: Array = kin.filter(func(b): return b.level >= MoveDB.SIGNATURE_LEVEL and not b.known.has(mv))
	if ready.is_empty():
		if kin.any(func(b): return b.known.has(mv)):
			await say(["The %s and your %s trade a knowing look. They both know %s." % [name, kin[0].nickname, move_name]])
		else:
			await say(["The %s sniffs your %s from nose to tail, then puffs out its chest. It seems to want it stronger first." % [name, kin[0].nickname],
				"(A %s of Lv %d or more can learn %s here.)" % [name, MoveDB.SIGNATURE_LEVEL, move_name]])
		return
	var b = ready[0]
	if ready.size() > 1:
		var c: int = await UI.choose("Which %s learns %s?" % [name, move_name], ready.map(func(x): return {"text": x.nickname, "right": "Lv %d" % x.level}))
		if c < 0:
			return
		b = ready[c]
	if not await ask("The %s strikes a pose in front of your %s, then does it again, slower. It wants to teach it %s! Learn it?" % [name, b.nickname, move_name]):
		return
	await Menus.teach(b, mv)


func _talk_story(world, n: Dictionary) -> void:
	match n.get("id", ""):
		"well_bridge":
			await _well_bridge(world, n)
		"fallen_ladder":
			await _fallen_ladder(world, n)
		"well_boat":
			await _well_boat(world)
		"boat_wreck":
			await say(["Dale's rowboat, nose-down in the sand with a hole in its side. It won't be floating anywhere again."])
		"beachcomber":
			await say(["That's your boat, by the way. I'm not moving it.",
				"The temple's up the trail through the bushes. Keeper Pell waits by the door, if you want advice from someone who isn't me."], BEACHCOMBER)
		"water_target":
			await _water_target(world, n)
		"dale":
			await _dale(world, n)
		"water_teacher":
			await _water_teacher(world, n)
		"torrent_fountain":
			await _torrent_fountain(world, n)
		"water_acolyte":
			await say(["I heard our door move. I came running with a bucket. I thought the fountain had overflowed!", "You opened it yourself? At your age I could barely make a ripple."], n["name"])
		"riverboat_captain":
			await _riverboat(world, n["name"])
		"sunwall_searcher":
			await say(["Word came up the road. The missing trainers are on their way home. I can finally put my boots up."]
				if GameState.flag("trainers_freed") else ["I followed the missing trainers' trail from Dustwell. Their tracks end beside a set of freight wagon ruts.",
					"The wagons were headed east. See if anyone in Cogsworth remembers them."], n["name"])
		"reactor":
			await _shutdown(world, int(n["reactor"]))
		"rubywave_member":
			GameState.set_flag("met_rubywave")
			if not GameState.flag("band_freed"):
				# stuck: Rosa trapped them with the contract, the debt and the sand, and she picks every song they play
				await say([["Rosa signed us for one summer. That was three summers ago. Every time we play, the paper says we owe her another season.",
						"Walk out and she's got our instruments on her stage and our names on her bill, and Dustwell's sand in every other direction.",
						"I tried it once. I was back by supper, and she put supper on the bill."],
					["She has us play her favourites. Her whole book of them, night after night, in her order. She says our songs aren't ready, and they never will be.",
						"Please ask her for something else. Anything else. She won't allow it, but please.",
						"We sleep back here on camp cots. Rosa says rent comes out of our pay. There is no pay."],
					["I've counted the boards on this ceiling. Two hundred and twelve. I count them again every night, in case one leaves.",
						"If one of them ever gets out of here, I'm going with it. We all would. We've talked about nothing else for three years."],
					["She picks the set every night. Her music, top to bottom. Ours is in the case under my cot, and that case hasn't opened since we got here.",
						"I used to love playing. Now I'm scared I've forgotten how our own songs sound.",
						"If you ever see a way out of this saloon, tell us. We'll take it. Tonight."],
					][int(n["member"])], n["name"])
			else:
				await say(["I'm the %s member of the Rubywave Five!" % ["first", "second", "fourth", "fifth"][int(n["member"])],
					"No more Rosa, no more playing her book. Tonight we play ours!"], n["name"])
		"cancan_dancer":
			await _cancan_dancer(n)
		"marlyse":
			await say(["Your mother is such good company. She brings soup; I bring scandalously good card tricks.",
				"Jared worries about me so much. I wish he'd spend a little less time trying to save my life, and a little more time sharing it." if not GameState.flag("game_cleared") else "My boys are finally talking again. Whatever time I have, I want to spend it with them."], "Marlyse")
		"journal":
			GameState.set_flag("has_journal")
			world.remove_npc(n)
			await Menus.pause_menu(world, "trainer", true)
		"dance_instructor":
			await _dance_teacher(n)
		"dance_student":
			await _dance_student(n)
		"rosa":
			await _rosa(world, n)
		"weapon_guide":
			await weapon_guide(n)
		"freight_control":
			await _free_trainers(world)
		"captive":
			var lines := ["They took us off the desert road. The robots brought us here in freight cages. Please, get us out!",
				"The door control is on that console. Gearheart's command seal keeps it locked. Beat him and we can get out!",
				"I only left home this spring. I was supposed to send Dad a letter. Please tell me we're going home."]
			await say([lines[int(n.get("captive_index", 0))]], n["name"])
		"rescued_trainer":
			await say(["Wren helped us call our families. We're going home together. Thanks for giving us our first spring back."], n["name"])
		"poster":
			await _poster(n)
		"searcher":
			await _searcher(n)
		"deputy":
			await _deputy()
		"convict":
			await _slim(world, n)
		"church_bandit":
			await _church_bandit(n)
		"lever":
			await _lever(world, n)
		"chest":
			await _chest(n)
		"tide_switch":
			await _tide_switch(world, n)
		"tide_tablet":
			await say(["Worn carvings: three streams, and four levers beneath them. Pull one and the streams change places.",
				"Below them, a line of old writing: \"Only when the four agree does the water rest.\""])
		"tide_keeper":
			await _tide_keeper()
		"song_stone":
			await Places.song_stone(world, n)
		"desert_sight":
			await DesertSights.talk(world, n)
		"desert_coin_draw":
			await DesertCoinDraw.talk(world)
		"desert_star":
			await Rubywave.read_tablet()
		"desert_musician":
			await Rubywave.desert_dialogue(world, n)
		"air_point", "air_trap", "twin_guest", "wind_piece", "wind_curtain", "temple_mural", "temple_dragon", "temple_wizard", "temple_jackal":
			await AirTemple.talk(world, n)
		"scaraba_jackal", "grubb", "jackal_den", "twin", "junior_place", "junior", "scaraba_accuser", "scaraba_warden", "scaraba_driver", "scaraba_tamsin", \
				"museum_clerk", "museum_guide", "storage_shelves", "museum_blank":
			await ScarabaTown.talk(world, n)
		"jackal_road", "cistern_search", "gate_wagon":
			await AfterValkoog.talk(world, n)
		"church_grubb", "church_well", "church_strongbox", "church_emblem", "church_hoss", "church_clem", "church_beaver", "church_sentry", "church_trainer", "church_junior", \
				"church_guard", "church_captive", "church_home", "church_keeper":
			await ChurchChapter.talk(world, n)
		"castle_porter", "castle_grubb", "castle_twin", "castle_bever", "castle_stone", "castle_tally", "castle_memory":
			await CastleChapter.talk(world, n)
		"song_tablet":
			await Places.song_tablet(world, n)
		"elder":
			await _elder(world, n)
		"builder":
			await _builder()
		"mesa_builder":
			await _mesa_builder(world, n["name"])
		"scaraba_bever":
			await _scaraba_bever(n["name"])
		"fisher":
			await _fisher(world)
		"park_feeder":
			# the wild beasts of the park leave her be: she brings them candy corn
			await say([["Bonjour, chère! These wild beasts never lay a paw on me. Why? I feed them their favorite snack: candy corn!",
				"A handful a day, and we're the best of friends. They come running the moment they hear the bag rustle."],
				["Mind the beasts, chère. They only behave for me, and only because of the candy corn.",
				"You'd best not try it yourself. They only trust the hand that's fed them since they were hatchlings."]][1 if GameState.flag("met_park_feeder") else 0], n["name"])
			GameState.set_flag("met_park_feeder")
		"rod":
			await _take_rod(world, n)
		"logpile":
			await _logpile(world, n)
		"rafe_neighbor":
			var lines := ["Welcome to Bellerive! You must be Rafe's family. I'm Nell, an old friend of your uncle's.",
				"See the big golden flute sign above that door? That's Rafe's house, on the north side of this road, right by the west entrance."]
			if not GameState.has_flute():
				lines.append("He's been keeping your father's flute safe for you. Go on in! He's been looking forward to teaching you.")
			elif not _lessons_done():
				lines.append("I heard you trying out that flute! Rafe still has a song or two to teach you. Pop back in when you're ready.")
			else:
				lines.append("Lovely to hear a flute in that house again. Rafe's been humming all morning.")
			await say(lines, n["name"])
			GameState.set_flag("met_rafe_neighbor")
		"uncle":
			if not _lessons_done():
				await uncle_lessons()
			else:
				await say([["Practise, practise, practise! A song you can play half asleep is a song that wins battles.",
					"Captain Gull's riverboat to the Isle of Tides leaves from the steamboat pier. The islanders are funny about their fish.",
					"Your father always said: a quick tune beats a perfect one played too late. Then he'd play it perfectly AND quickly. Show-off."][randi() % 3]], "Uncle Rafe")
		"mom":
			if world.get_node_or_null("Ringer") != null:
				await say(["Quick, the phone! It's ringing!"], "Mom")
				return
			if GameState.flag("game_cleared"):
				await say(["My little hero! The whole Cove is talking about you.", "Go on, the world is waiting!"], "Mom")
			elif GameState.flag("has_starter"):
				await say(["You look tired! If your beasts need a rest, Nurse Clover at the Beast Center will look after them.", "Come home any time."], "Mom")
			elif GameState.flag("got_egg"):
				await say(["What a lovely egg! Take it to the Beast Center by the square, the little stone temple with the paw print over the door. Nurse Clover can hatch it."], "Mom")
			else:
				await say(["Elder Rowan is waiting for you in the plaza.", "I'm so proud of you, %s." % GameState.player_name], "Mom")
		"guard":
			if not GameState.has_world_map():
				await _bram_map_hint()
			elif GameState.flag("has_starter") and not GameState.flag("bram_sendoff"):
				await say(["Hey, you hatched it! Look at that little %s. It has your nose." % GameState.party[0].nickname,
					"All right, I'll get out of your way. Along the Coastal Path, the trainers will each teach you a bit of battling. Everyone who passes gets a lesson. Rules are rules. Mostly my rules.",
					"Your uncle's waiting in Bellerive at the end of the path. Off you go, champ!"], "Scout Bram")
				GameState.set_flag("bram_sendoff")
				# off the road and onto the verge south of it, then watching you go
				var lanes := _bram_lanes(world.map)
				if n.has("blocks") and lanes.size() == 2:
					var verge: Vector2i = lanes[1] + Vector2i(0, 1)
					var path := [lanes[1], verge]
					if world.player_pos == verge:
						# (you're stood on his spot: he takes the one beside it)
						path = [lanes[1], lanes[1] + Vector2i(-1, 0), verge + Vector2i(-1, 0)]
					await world.walk_npc_aside(n, path, Vector2i(-1, 0) if world.player_pos != verge else Vector2i(1, 0))
			elif GameState.flag("has_starter"):
				await say(["Off you go! The Coastal Path leads east to Bellerive.",
					"Wild beasts roam the path once you've got a flute to play them. Creep up behind one and you'll get the jump on it. Let one sneak up behind YOU and, well... don't.",
					"...I hide in the tall grass sometimes. It makes me harder to spot. Nobody knows. Now you know."], "Scout Bram")
			else:
				await say(["Whoa there! Wild beasts roam the Coastal Path. Also bees. Mostly beasts.", "I can't let you through without a beast of your own. Go see Elder Rowan in the plaza!"], "Scout Bram")
		"inspector", "warden", "sentinel":
			await _blocker(world, n)
		"center_guide":
			await say(["Hi, sugar! Welcome to the Beast Center. Every one in the land is built just like this one, so you'll never get lost.",
				"No machines in here, sugar: it's all old magic. Each relic has its own bay along the back wall. First, Nurse Clover's counter. She hatches eggs in the warm cradle stone beside her.",
				"That font with the floating crystal? It heals. Your beasts come out good as new. Free, any time! The storage reliquary's right beside it.",
				"The glowing altar on the end merges two beasts that have hit their level limit into one stronger beast. Very fancy. Very sparkly.",
				"Looking for the kennel? It's out on the roads now: look for the barns with our pawprint. Pip finds homes there for beasts other trainers couldn't keep. Adopt one, or leave one of yours.",
				"And that red phone on the nurse's counter? Call your dad on it any time. That's how you save your journey."], "Guide Dottie")
		"kennel_keeper":
			await Places.kennel(world, world.kennel_town())
		"thunderhawk":
			await Places.skytower(n["building"])
		"orson":
			await _orson(n["name"])
		"bizcuit":
			await say(["Oh! You found my hiding spot. I'm Bizcuit. Sticky Bizcuit, if you're being formal.",
				"I carve little worlds out of cubes: trees, fences, lamp posts, the odd market stall...",
				"Whatever you're making, believe in yourself like I believe in you. NEVER GIVE UPPPPPP!"], "Bizcuit")
			if not GameState.flag("bizcuit_gift"):
				GameState.set_flag("bizcuit_gift")
				GameState.receive_item("honey_cake", 3)
				UI.pickup("honey_cake", 3, "buy")
				await say(["Here, have some biscuits. Well, cakes. Close enough!"], "Bizcuit")
		"mascot":
			await _mascot(world, n)
		"ferry":
			await _ferry(world)
		"ranger":
			await _ranger()
		"chief_shell", "chief_kelp":
			await _chief(world, n)
		"tourist":
			await _tourist(n)
		"reef_crowd":
			await _reef_crowd(n)
		"north_guard":
			await _north_guard(n)
		"sheriff":
			await _sheriff()
		"protester":
			await _protester()
		"receptionist":
			if GameState.flag("ceo_defeated"):
				await say(["Mr. Gearheart has... stepped down. The new council meets on the top floor every Tuesday."], "Receptionist")
			else:
				await say(["Welcome to Gearheart Tower. Mr. Gearheart is not taking visitors.",
					"...You want to see him anyway? The sentries on each floor will have something to say about that."], "Receptionist")
		"ceo":
			await _ceo(world, n)
		"shaman":
			await _shaman(world)
		"shrine":
			await _shrine(world)
		"relic":
			await _relic(world, n)
		"gravedigger":
			await _gravedigger()
		"nyx":
			await _nyx(world, n)
		"vexmora":
			await _finale(world, n)


func _elder(_world, _n: Dictionary) -> void:
	if not GameState.flag("got_egg"):
		await say(["Ah, %s! There you are. Today you become a beast trainer." % GameState.player_name,
			"Every trainer starts the same way: with an egg, and a promise to care for what hatches.",
			"I have four eggs here, one of each element. Choose carefully, but know that any of them can become great."], "Elder Rowan")
		var pick := -1
		while pick < 0:
			var items := []
			for r in RaceDB.STARTERS:
				var el := RaceDB.element(r)
				var egg := {"race": r, "kind": el}
				items.append({"text": GameState.egg_name(egg), "right": el.to_upper(),
					"icon": GameState.EggLooks.icon(egg), "desc": EGG_BLURB[r]})
			var c: int = await UI.choose("Choose your egg", items, {"cancel": false, "width": 520, "dim": 0.4})
			var race: int = RaceDB.STARTERS[c]
			if await ask("Will you take the %s?" % GameState.egg_name({"race": race}), "Elder Rowan"):
				pick = race
		GameState.add_egg(pick)
		GameState.set_flag("got_egg")
		Sfx.play("capture")
		UI.toast("Received the %s!" % GameState.egg_name(GameState.eggs.back()), GameState.EggLooks.icon(GameState.eggs.back()), "egg")
		await say(["Take it to the Beast Center, right across the road from this square: the little stone temple with a crystal on its roof and a red paw print over the door. Nurse Clover will help it hatch.",
			"A fresh hatchling starts at level 1, so be gentle with it at first. Win battles and it will grow strong.",
			"Defeated wild beasts sometimes leave an egg behind, about one time in five. Collect them and hatch them too!",
			"Remember the elements: air is weak to fire, fire to water, water to earth, and earth to air.",
			"Look after your new friend, %s. Come back and tell me how you're getting on." % GameState.player_name], "Elder Rowan")
		return
	if not GameState.flag("has_starter"):
		await say(["Your egg won't hatch in your pocket! The Beast Center is right across the road from this square.",
			"Look for the little stone temple with the red paw print over the door. Nurse Clover is inside."], "Elder Rowan")
		return
	if GameState.flag("game_cleared"):
		await say(["You've come such a long way, %s. I'm proud of the trainer you've become." % GameState.player_name], "Elder Rowan")
		return
	var tips := [
		"Remember: air is weak to fire, fire to water, water to earth, and earth to air.",
		"You have %d of 8 arena crests. Each arena master teaches a new flute song." % GameState.crest_count(),
		"Your beasts' elemental powers work outside battle too. Vines burn, sand washes away, boulders shatter!",
		"Crystal shards glitter in hidden corners. Volt in Bellerive turns them into shield points.",
		"Merge two beasts at their level limit at a Beast Center, and the child gets stronger.",
	]
	await say([tips[randi() % tips.size()]], "Elder Rowan")


func _ferry(world) -> void:
	if not _lessons_done():
		await say(["Ahoy! The Isle of Tides is no place for a trainer without a flute.",
			"Go and see your Uncle Rafe first. Then we'll talk boats."], "Captain Gull")
		return
	var here: String = world.map_id
	var crest: String = WorldDB.ARENAS["tidewater"]["crest"]
	if here == "tidewater" and not GameState.crests.has(crest):
		await say(["Ahoy! The islanders only let proven trainers ashore. Earn the %s from Tide Captain Marina at the arena first." % crest,
			"The arena's coaches will get you ready for her. Then we'll talk boats."], "Captain Gull")
		return
	var dest := "shellhaven" if here == "tidewater" else "tidewater"
	if not await ask("All aboard! The riverboat sails to %s. Life jackets optional, dramatic sea shanties mandatory. Hop on?" % WorldDB.map_name(dest), "Captain Gull"):
		return
	GameState.main.goto_map(dest, "dock")


func _riverboat(world, captain: String) -> void:
	if not GameState.flag("river_restored"):
		await say(["She's sitting in mud. I couldn't take you across if I wanted to.",
			"The river's been gone since the well went dry. There'd have to be water in it again before she floats."], captain)
		return
	if BuildEdition.is_demo():
		if await ask("Boarding rolls the demo credits. You can stay here and keep exploring instead. Ready to board?", captain, "Board", "Stay"):
			Sfx.music("ending")
			await Menus.credits()
			Sfx.music(GameState.main.music_for("dustwell_channel"))
		return
	var west := GameState.flag("riverboat_west")
	var q := "Back across to the Dustwell side?" if west 		else "She's afloat and the channel's clear. Ready to cross? The Mesa Trail runs north from the far shore into the Scaraba Desert."
	if await ask(q, captain, "Board", "Stay"):
		GameState.set_flag("riverboat_west", not west)
		# (where you step ashore: the map's "landing_west" or "landing_east")
		var ashore: Vector2i = world.map["anchors"]["landing_" + ("east" if west else "west")]
		GameState.main.goto_map("dustwell_channel", ashore, Vector2i.UP, 0.6)


## Captain Reed's riverboat crosses the river landing's lake: from the Dustwell bank to the far (west) shore, where the
## Mesa Trail starts north to the Scaraba Desert, and back. Only she crosses between the shores, so she waits on whichever one
## you walk onto the landing from.
func riverboat_shore(map_id: String, spawn) -> void:
	if map_id == "dustwell_channel" and spawn is String and spawn in ["west", "south"]:
		GameState.set_flag("riverboat_west", spawn == "west")


## Nerine gives the temple's water stone when the hero accepts the lesson: one stone casts every water spell.
func _water_teacher(world, n: Dictionary) -> void:
	var teacher: String = n.get("name", "Keeper Nerine")
	if GameState.learned_spell("torrent") and GameState.has_spell_stone("torrent"):
		await say(["Try Torrent from the rock shelf at the lake's south end, north of Dustwell. It looks over the dry bed where the spring used to rise."], teacher)
		return
	if GameState.flag("torrent_demoed"):
		await _give_water_stone(teacher)
		await say(["The fountain's waiting. Stand at the rim with your Water Stone and call the water up."], teacher)
		return
	await say(["Dale sent you? We thought we'd lost him.",
		"He says the water leans towards you, and that you can stir a cup of it with your bare hands. That much is the gift, and no stone gave it to you.",
		"A stone is what turns the cup into a spring. Ours have waited a long time for a hand like yours."], teacher)
	if not await ask("Would you like me to teach you? Take a stone from the temple, and we'll begin.", teacher, "Yes", "No"):
		await say(["Then come back when you're ready. The fountain will be here, and so will the stone."], teacher)
		return
	await _give_water_stone(teacher)
	if not GameState.learned_spell("water"):
		await say(["Hold it close and reach for the water near you. Mean it, and the water moves.",
			"That's Water, the first of the water spells. Ask the water. Don't order it."], teacher)
		await _teach_field_spell("water")
	if not _can_stage(world):
		await _teach_field_spell("torrent")
		return
	await _torrent_demo(world, n)
	GameState.set_flag("torrent_demoed")
	world.refresh_npc_marks()
	await say(["Now you. Stand at the rim, hold up your Water Stone, and ask the whole spring to rise."], teacher)


func _give_water_stone(teacher: String) -> void:
	if GameState.has_stone("water"):
		return
	await say(["Here, take a Water Stone. It's the last the temple has, but a stone is a tool, not a treasure: it channels the gift you already carry.",
		"Every water spell you learn will answer it. Water, Ice, Torrent, Blizzard. There's no stronger stone to go looking for."], teacher)
	GameState.receive_item("water_stone")
	Sfx.play("item")
	UI.toast("Received the %s!" % ItemDB.item_name("water_stone"), "item:water_stone")


## Can the world stage the lesson? Some checks use a stand-in sanctuary.
static func _can_stage(world) -> bool:
	return is_instance_valid(world) and world.get("cam") != null and is_instance_valid(world.get("player"))


func _torrent_demo(world, n: Dictionary) -> void:
	var teacher: String = n.get("name", "Keeper Nerine")
	var node: Node3D = n.get("node", null)
	world._face_npc(n, Vector2i.LEFT, true)
	var cam: Dictionary = await _torrent_look(world)
	await say(["Keeper Nerine raises her Water Stone. Water draws tight around the fountain's mouth."], teacher)
	await _torrent_pour(world, node, 4.4)
	await say(["Look how high it rises before it falls back into the basin. At the lake, you can ask the water to keep flowing."], teacher)
	await _tide_look_back(world, cam)


func _torrent_fountain(world, n: Dictionary) -> void:
	if GameState.learned_spell("torrent") and GameState.has_spell_stone("torrent"):
		await say(["Clear water gathers in the basin. You can feel the spring moving under the floor."])
		return
	if not GameState.flag("torrent_demoed"):
		await say(["A broad stone basin is set into the floor. Water stirs around the bronze mouth at its centre."])
		return
	if not GameState.has_spell_stone("torrent"):
		await say(["Talk to Nerine. She has the stone that raises the fountain."], "Brother Shoal")
		return
	if n.has("story_mark") and is_instance_valid(n["story_mark"]):
		n["story_mark"].visible = false
	var cam: Dictionary = await _torrent_look(world)
	await say(["You hold your Water Stone above the rim and ask the spring to rise."])
	await _torrent_pour(world, world.player, 3.6)
	await _tide_look_back(world, cam)
	await _teach_field_spell("torrent")
	world.refresh_npc_marks()
	await say(["Ha! You brought the whole basin to life, %s. Torrent is yours." % GameState.player_name], "Keeper Nerine")
	await say(["Try it at the rock shelf overlooking the dry lake north of Dustwell. The spring there needs waking too."], "Brother Shoal")


## Raise the fountain and give the caster time to hold the spell before it subsides.
func _torrent_pour(world, caster: Node3D, seconds: float) -> void:
	var Person = preload("res://scripts/gfx/voxel_person.gd")
	var water := Sanctuary.lesson_water(world, world.map)
	Sfx.play("heal")
	var holding := is_instance_valid(caster)
	var stone: Node3D
	var skeleton: Skeleton3D
	var hands := []
	if holding:
		Person.set_ready(caster, "rod")
		Person.show_weapon(caster, false)
		skeleton = caster.get_meta("skeleton")
		hands = [skeleton.find_bone("l_hand"), skeleton.find_bone("r_hand")]
		stone = _glowing_stone()
		stone.get_node("Light").light_energy = 0.65
		water["root"].add_child(stone)
	var t := 0.0
	var since := 0.0
	while t < seconds and is_instance_valid(world):
		await world.get_tree().process_frame
		var dt: float = world.get_process_delta_time()
		t += dt
		var amount := smoothstep(0.0, 0.8, t) * (1.0 - smoothstep(seconds - 0.8, seconds, t))
		Sanctuary.pour(water, amount, dt)
		if holding and is_instance_valid(skeleton):
			var grip := Vector3.ZERO
			for i in hands:
				grip += (skeleton.global_transform * skeleton.get_bone_global_pose(i)).origin * 0.5
			stone.global_position = grip + Vector3.UP * 0.10
		since += dt
		if since > 0.6 and amount > 0.25:
			since = 0.0
			Sfx.play("step_water", 0.4)
	if holding and is_instance_valid(caster):
		Person.set_ready(caster, "")
		Person.show_weapon(caster, true)
	if is_instance_valid(water["root"]):
		water["root"].queue_free()


## Frame the centered fountain and the casters on its east and south sides.
func _torrent_look(world) -> Dictionary:
	var cam := {"saved": world.cam.transform, "free": world.cam_free}
	world.cam_free = true
	var basin: Rect2i = world.map["room"]["fountain_rect"]
	var centre := Vector2(basin.position) + Vector2(basin.size) * 0.5
	var focus := Vector3(centre.x + 0.35, 1.65, centre.y + 0.2)
	var eye := focus + Vector3(0.9, 5.0, 10.6)
	var view := Transform3D(Basis.looking_at(focus - eye), eye)
	var pan = world.create_tween()
	pan.tween_property(world.cam, "transform", view, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await pan.finished
	return cam


## Elemental spells need no flute: the hero learns one once, with the element's stone in hand. Learning it for the
## field is permanent. The battle loadout keeps its usual replacement choice.
func _teach_field_spell(spell: String) -> void:
	if not GameState.learned_spell(spell) and not await Menus.learn_spell(spell):
		GameState.set_flag("learned_" + spell)
		# (only water has anything in the field to use it on)
		if SpellDB.get_spell(spell)["el"] == "water":
			await say(["You can still use %s outside battle." % SpellDB.spell_name(spell)])


## Your first step into the Dune Road's sandstorm: the Dune Ranger spots you and jogs over (straight down the road, as
## a trainer would; from where the ranger stands if you're not in line), then sends you back to Bellerive.
func sandstorm_stop(world) -> void:
	for p in world.npcs:
		var n: Dictionary = world.npcs[p]
		if n.get("id", "") != "ranger":
			continue
		var d: Vector2i = world.player_pos - p
		world._face_npc(n, d)
		if (d.x == 0) != (d.y == 0) and absi(d.x + d.y) > 1:
			n["facing"] = d.sign()
			await world._trainer_approach(n, p, absi(d.x + d.y))
		else:
			await talk(world, n)
		return
	await _ranger()


func _ranger() -> void:
	await say(["Whoa, whoa! What are you doing out here? You're going to get blown away!",
		"Wait for the storm to finish. You'll never get through until then!",
		"Folk say it won't settle until things are calm at the Temple of Tides, out on the Isle of Tides. Back to town with you!"], "Dune Ranger")
	GameState.main.goto_map("tidewater", "north", Vector2i(0, 1))


## The Isle of Tides: Shellhaven's resort guests have been carrying bits of the Temple of Tides home as souvenirs, so
## Kelpwick's villagers stand across the way to the reef. Shellhaven thinks the village quaint but backwards; Kelpwick
## thinks the resort is selling off the island. The villagers step aside only to a trainer who beats Reef Warden Nerissa
## in its great hut (reef_opened), proving they're no tourist.
func _chief(_world, n: Dictionary) -> void:
	var nm: String = n["name"]
	if n["id"] == "chief_shell":
		if GameState.flag("island_peace"):
			await say(["Kelpwick's let the reef path open again? Splendid! I'll have the brochures reprinted.",
				"Coralie says guests may look but not take. Honestly, they're only pebbles... but very well. Look, don't take."], nm)
			return
		if GameState.flag("shell_heard"):
			await say(["Kelpwick still standing guard over their reef? Chief Coralie's east along the Isle Trail.",
				"Do be patient with her. They're simple folk. They don't get much sophisticated company."], nm)
			return
		GameState.set_flag("shell_heard")
		await say(["Welcome to Shellhaven, the jewel of the Isle of Tides! Do try La Perla. The chef trained on the mainland.",
			"You'll want the Temple of Tides, of course. Every guest does. And those Kelpwick villagers are standing in the road to stop anyone reaching it!",
			"Quaint people, bless them. Grass huts, fish on sticks. But backwards. That temple could be the finest attraction on the coast.",
			"So a few guests took home a carved stone or two. Little keepsakes! Hardly a crime.",
			"Go east along the Isle Trail and talk some sense into Chief Coralie, would you?"], nm)
		return
	if GameState.flag("island_peace"):
		if GameState.item_count("boomerang") <= 0:
			# her thanks for standing up for the temple: a Kelpwick boomerang (a trainer weapon, item_db.gd WEAPONS)
			await say(["Nerissa told me how you battled. You fight for your beasts, not for keepsakes.",
				"Take this, with Kelpwick's thanks. Our children learn to throw these before they can swim.",
				"Driftwood, carved here. Fling it at a crowd of foes and it sweeps through them all, then comes home to your hand."], nm)
			GameState.receive_item("boomerang")
			Sfx.play("capture")
			UI.toast("Received the Boomerang!", "item:boomerang")
			await say(["Go gently in the Temple of Tides. Take nothing but its song."], nm)
			return
		await say(["Nerissa told me how you battled. You fight for your beasts, not for keepsakes.",
			"Our folk on the reef path will let you by. Go gently in the Temple of Tides. Take nothing but its song."], nm)
		return
	if _reef_earned():
		await reef_opened(nm)
		return
	if GameState.flag("kelp_heard"):
		await say(["Nerissa waits by the ring in the great hut. Beat her, and our folk will let you through to the reef.",
			"A tourist would have given up and gone back for cocktails by now."], nm)
		return
	GameState.set_flag("kelp_heard")
	await say(["Another visitor from the resort? Let me guess. You've come for the Temple of Tides.",
		"Shellhaven's guests climb all over it. They leave trash in the temple and take anything they can carry as a keepsake.",
		"The temple keeps the tides in balance. With every stone they take, the sea grows angrier. So now we stand across the path ourselves.",
		"They call us quaint. Backwards. Meanwhile they line our beaches with deck chairs and sell the view by the night.",
		"If you want through, prove you're a trainer and not a tourist. Beat Reef Warden Nerissa in our great hut, the big one on the high street."], nm)


## Soldiers of Scaraba's gate watch across the town's north gate (town_maps.gd sundown "gate", crowd). The beasts in
## Riposo Valley are too strong for most trainers, so they let through only one who has beaten Windcaller Sable
## (north_road_open, set with her crest: Places.arena_challenge). docs/scaraba-implementation-plan.md WP1.
const NORTH_GUARDS := [
	{"name": "Soldier Hamid", "look": {"skin": "#c8946c", "hair": "#1e1610", "shirt": "#2f5a7a", "pants": "#e2d4b4", "hat": "#ece2cc", "outfit": "coat"}},
	{"name": "Soldier Nadia", "look": {"skin": "#a8704a", "hair": "#2a1a14", "shirt": "#2f5a7a", "pants": "#e2d4b4", "hat": "#ece2cc", "outfit": "coat", "body": "female"}},
]


func _north_guard(n: Dictionary) -> void:
	if GameState.crests.has(WorldDB.ARENAS["sundown"]["crest"]):
		await north_road_opened(n["name"])
		return
	# the castle chapter: Sable is held somewhere, so there is nobody to beat until she is brought home
	if GameState.flag("leader_missing") and not GameState.flag("sable_rescued"):
		await say(["Halt. The road north runs through Riposo Valley, and the beasts out there would eat a caravan for breakfast.",
			"Captain's orders: only trainers strong enough to beat Windcaller Sable go through this gate.",
			"Only Sable's missing and her arena's shut. Until she's home and you've won her crest, this gate stays closed."], n["name"])
		return
	await say(["Halt. The road north runs through Riposo Valley, and the beasts out there would eat a caravan for breakfast.",
		"Captain's orders: only trainers strong enough to beat Windcaller Sable go through this gate.",
		"Her arena's on the plaza. Win her crest, and we'll stand aside."], n["name"])


## You hold Sable's Spur Crest: the north-gate soldiers stand aside (the town map clears them when it's next loaded,
## as you leave the arena). `who` is Sable herself, just beaten, or a soldier (a save that won the crest before).
func north_road_opened(who: String) -> void:
	if GameState.flag("north_road_open"):
		return
	if who.begins_with("Soldier"):
		await say(["You beat Sable? Then the valley's beasts had better watch out for you, not the other way round.",
			"We'll stand aside. Riposo Valley runs all the way to Copperpick."], who)
	else:
		await say(["\"I'll send word to the north gate. The watch will let you through to Riposo Valley now.\"",
			"\"Mind the beasts out there. They don't hold back the way I did.\""], who)
	GameState.set_flag("north_road_open")
	Sfx.play("levelup")
	UI.toast("The north road to Riposo Valley is open!", "pin")
	if GameState.main.world != null and GameState.main.world.map_id == "sundown":
		await GameState.main.reload_map()


## True once you hold Nerissa's crest but the villagers still block the reef path (a game saved before beating her opened it).
func _reef_earned() -> bool:
	return GameState.crests.has(WorldDB.ARENAS["kelpwick"]["crest"]) and not GameState.flag("island_peace")


## You beat Reef Warden Nerissa: no tourist battles like that, so Kelpwick's villagers let you through to the reef (the
## town map clears them when it's next loaded, as you leave the great hut).
func reef_opened(who: String) -> void:
	if GameState.flag("island_peace"):
		return
	await say(["No tourist battles like that. You trust your beasts, and they trust you.",
		"I'll tell Coralie, and our folk on the reef path will let you by. Go gently in the Temple of Tides."], who)
	GameState.set_flag("island_peace")
	Sfx.play("levelup")
	UI.toast("The way to the reef is open!", "pin")
	if GameState.main.world != null and GameState.main.world.map_id == "kelpwick":
		await GameState.main.reload_map()


## Tourist Gwen on the Isle Trail, with a shell prised off the temple's altar (until Kelpwick makes her give it back).
func _reef_crowd(n: Dictionary) -> void:
	if _reef_earned():
		await reef_opened(n["name"])
		return
	await say(["Sorry, the reef path's closed. Too many tourists have been carrying the Temple of Tides home in their pockets.",
		"Beat Reef Warden Nerissa in the great hut and prove you're no tourist. Then we'll let you by."], n["name"])


func _tourist(n: Dictionary) -> void:
	if GameState.flag("island_peace"):
		await say(["Kelpwick made me give my shell back! Honestly.", "...The altar did look happier with it, I suppose."], n["name"])
		return
	await say(["Isn't the Temple of Tides divine? I got in before those villagers started standing in the road.",
		"Look: a genuine temple shell! It was stuck to an altar, but it came right off.",
		"What? Everybody takes one. It's practically a gift shop."], n["name"])


## Whether Captain Dalton has Hoss's ledger still to take (in the chapter the strongbox may be left shut).
func _dalton_has_ledger() -> bool:
	return GameState.flag("trainers_freed") and not GameState.flag("dalton_ledger") \
		and (not ScarabaCastle.live or GameState.item_count("coded_ledger") > 0)


func _sheriff() -> void:
	if _dalton_has_ledger():
		await _dalton_ledger()
		return
	if ScarabaCastle.live and (GameState.flag("trainers_freed") or GameState.flag("bandits_cleared")):
		await _dalton_bounty()
		return
	if GameState.flag("bandits_cleared"):
		if not GameState.flag("sheriff_thanks"):
			GameState.set_flag("sheriff_thanks")
			GameState.gold += 2500
			GameState.receive_item("revival_seed", 2)
			UI.pickup("revival_seed", 2, "buy")
			UI.gold(2500)
			await say(["You drove the Jackals out of the desert? The whole watch owes you.",
				"Here's the bounty: 2500 gold and a couple of Revival Seeds. Scaraba's gates are always open to you.",
				"The desert's safe to cross again. They say an old temple to the winds stands out in the dunes. Valkoog, the caravans call it."], "Captain Dalton")
		if GameState.item_count("bat") <= 0:
			# Bart the Jackal's own bat (a trainer weapon, item_db.gd WEAPONS), with the bounty or, for a game saved before,
			# the next time you call by
			await say(["And this. Bart dropped his hickory bat when he fled that hideout.",
				"It's yours now. It swings hard: walk right up to a foe and let them have it."], "Captain Dalton")
			GameState.receive_item("bat")
			Sfx.play("capture")
			UI.toast("Received the Bat!", "item:bat")
		elif GameState.flag("sheriff_thanks"):
			await say(["The caravans come and go in peace again. My watch can finally sleep at night."], "Captain Dalton")
		return
	# the briefing (WP4): the caravans and trainers, the seals and the freight tag, and why the watch can't move
	await ScarabaTown.dalton_briefing()


## Hoss's coded ledger comes home from the church (WP9): Dalton keeps the original, copies the manifest for the hero,
## pays the watch's bounty and hands over Bart's bat, and says where the evidence stops.
func _dalton_ledger() -> void:
	GameState.set_flag("dalton_ledger")
	GameState.set_flag("bandits_cleared")
	var had := GameState.item_count("coded_ledger") > 0
	if had:
		GameState.remove_item("coded_ledger")
	if GameState.item_count("freight_manifest") <= 0:
		GameState.receive_item("freight_manifest")
	await say(["Hoss's ledger. Grubb said you'd have it. Let me see."], "Captain Dalton")
	await say(["Freight cipher. Payments, dates, names. And the trainers entered as cargo. This is the first thing on this desk that Gearheart can't explain away."], "Captain Dalton")
	await say(["The manifest names Copperpick ore and a depot at Cogsworth. The law stops at Cogsworth's contracts, so I can't touch the company. But I can keep this, and I can pay the watch's bounty."], "Captain Dalton")
	if had:
		UI.toast("Dalton keeps the coded ledger. You keep the manifest copy.")
	if not GameState.flag("sheriff_thanks"):
		GameState.set_flag("sheriff_thanks")
		GameState.gold += 2500
		UI.gold(2500)
		GameState.receive_item("revival_seed", 2)
		UI.pickup("revival_seed", 2, "buy")
		await say(["Here's the bounty: 2500 gold and a couple of Revival Seeds. Scaraba's gates are always open to you."], "Captain Dalton")
	if GameState.item_count("bat") <= 0:
		await _dalton_bat()


## Bart the Jackal's own bat (a trainer weapon, item_db.gd WEAPONS).
func _dalton_bat() -> void:
	await say(["And this. It came out of the Jackals' kit: Bart's old hickory bat." if ScarabaCastle.live
			else "And this. Bart dropped his hickory bat when he fled that hideout.",
		"It's yours now. It swings hard: walk right up to a foe and let them have it."], "Captain Dalton")
	GameState.receive_item("bat")
	Sfx.play("capture")
	UI.toast("Received the Bat!", "item:bat")


## The chapter's bounty, without the ledger: for the trainers brought home, or (a journey from before) the Jackals
## already driven out of their desert camp.
func _dalton_bounty() -> void:
	var paid := GameState.flag("sheriff_thanks")
	if not paid:
		GameState.set_flag("sheriff_thanks")
		GameState.gold += 2500
		GameState.receive_item("revival_seed", 2)
		UI.pickup("revival_seed", 2, "buy")
		UI.gold(2500)
		await say(["The trainers are home. The whole watch owes you." if GameState.flag("trainers_freed")
				else "You cleared the Jackals out of their desert camp? The whole watch owes you.",
			"Here's the bounty: 2500 gold and a couple of Revival Seeds. Scaraba's gates are always open to you."], "Captain Dalton")
	if GameState.item_count("bat") <= 0:
		await _dalton_bat()
	elif paid:
		await say(["My watch can finally sleep at night." if GameState.flag("trainers_freed") else "The desert road's quieter. Keep your eyes open all the same."], "Captain Dalton")


func _protester() -> void:
	if GameState.flag("ceo_defeated") and not GameState.flag("tower_cages_opened"):
		await say(["You beat Gearheart? The trainers are still locked in his freight cages!", "Use the Freight Lock Control on the top floor. I'll get their families on the phone."], "Tinker Wren")
		return
	if GameState.flag("ceo_defeated"):
		await say(["The trainers are safe. Their families know. And the steam is flowing again!", "You gave this city its heart back."], "Tinker Wren")
		return
	await say(["Down with Gearheart! Down with the rations!",
		"His robots have been taking new trainers off the desert roads. I heard them inside the freight lift. They're still alive.",
		"Gearheart funded Vexmora’s research. His robots deliver captives; his company owns the extraction plants. He gets the profits.",
		"Climb Gearheart Tower. Beat his robot sentries, stop him, and use the top-floor freight control to free the trainers.",
		"He's sealed the Caldera Road too. Stop his drilling before Mount Cinder blows!"], "Tinker Wren")


func _ceo(world, n: Dictionary) -> void:
	if GameState.flag("ceo_defeated"):
		await say(["The freight control accepts my command seal now. Take your precious trainers.",
			"Vexmora will hear about this."], "Matt Gearheart")
		return
	await say(["So. You're the pest who scrapped my sentries.",
		"Those trainers? Vexmora needs living bonds to command his ghosts. I supply the transport. Very profitable.",
		"Do you know what's inside Mount Cinder? Fire. Endless, free fire. Bottled and sold, it will make Gearheart Industries a god.",
		"The city? Cattle. They'll pay whatever I ask for their steam.",
		"Enough talk. My finest machines will turn your little pets into scrap!"], "Matt Gearheart")
	if GameState.alive_party().is_empty():
		await say(["Hah! Your beasts are already broken. Security will see you out."], "Matt Gearheart")
		return
	var res := await trainer_battle({"name": "Matt Gearheart", "cls": "CEO", "boss": true, "team": [[44, 34], [45, 35], [46, 35], [43, 36]],
		"look": n.get("look", {}), "defeat": "Impossible... My machines... my fortune...", "reward": 6000})
	if res == "win":
		GameState.set_flag("ceo_defeated")
		GameState.shards += 2
		Sfx.play("levelup")
		await say(["Gearheart slumps into his enormous chair. Outside, the city's steam whistles start to sing.",
			"His command seal falls onto the desk. The Freight Lock Control can open the trainers' cages now!",
			"The Caldera Road gate grinds open. The path to Mount Cinder and the Temple of Flame is clear!",
			"The grateful engineers of Cogsworth hand you 2 crystal shards. (%d in your bag)" % GameState.shards])


func _freight_control_node() -> Node3D:
	var root := Node3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.65, 0.75, 0.55)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#344b62")
	mesh.material = mat
	var base := MeshInstance3D.new()
	base.mesh = mesh
	base.position.y = 0.375
	root.add_child(base)
	var screen := MeshInstance3D.new()
	var panel := BoxMesh.new()
	panel.size = Vector3(0.54, 0.3, 0.04)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("#72c9c5" if GameState.flag("tower_cages_opened") else "#d77c9a")
	panel.material = glow
	screen.mesh = panel
	screen.position = Vector3(0, 0.85, 0.2)
	screen.rotation.x = -0.35
	root.add_child(screen)
	var label := Label3D.new()
	label.font = UIKit.font_body()
	label.text = "FREIGHT LOCK\nOPEN" if GameState.flag("tower_cages_opened") else "FREIGHT LOCK\nCOMMAND SEAL"
	label.position = Vector3(0, 1.4, 0)
	label.font_size = 26
	label.pixel_size = 0.004
	root.add_child(label)
	return root


func _free_trainers(world) -> void:
	if GameState.flag("tower_cages_opened"):
		await say(["All freight cages are open. The transport orders have been cancelled."])
		return
	if not GameState.flag("ceo_defeated"):
		await say(["FREIGHT LOCK: COMMAND SEAL REQUIRED.", "Gearheart has the seal. You'll have to defeat him first."], "Freight Lock Control")
		return
	GameState.set_flag("tower_cages_opened")
	GameState.set_flag("missing_trainers")
	Sfx.play("lever")
	for npc in world.npcs.values():
		if npc.get("id", "") == "captive":
			npc["node"].release()
	await say(["You press Gearheart's command seal to the console. The freight locks snap open. All three trainers step free."])
	await say(["I kept thinking nobody knew where we were. You found us.", "A general ordered this. Vexmora. The next shipment was bound for Gravenmoor."], "Caged Trainer")
	await say(["We're going home. All of us. Thank you."], "Caged Trainer")
	await say(["You cancel the remaining transport orders and send the missing-trainer register to Tinker Wren.",
		"TRAINERS RESCUED · The buyers' last captives are safe. Wren will reunite them with their families.",
		"The trail leads to the Umbral Legion in Gravenmoor. This season belongs to trainers, not Vexmora."])
	await GameState.main.reload_map()


func _shaman(world) -> void:
	if GameState.flag("ritual_done"):
		await say(["The Temple of Roots has woken. Its guardian waits deep inside, on the Jungle Trail.",
			"Only those the jungle trusts may face it. You have earned that trust."], "Shaman Ayo")
		return
	if not GameState.flag("relic_quest"):
		GameState.set_flag("relic_quest")
		await say(["The jungle has been restless since the strangers in black came through.",
			"Long ago, our people sealed the Temple of Roots beneath the earth. Only the ritual of the three relics can raise it.",
			"The Sun Relic was hidden here in Vinehollow. The Moon Relic rests on the Summit Pass. The Earth Relic lies on the Jungle Trail.",
			"Bring all three to the old shrine in our village, and we will perform the ritual."], "Shaman Ayo")
		await GameState.main.reload_map()
		return
	var n := _relic_count()
	if n < 3:
		await say(["You have found %d of the three relics. Keep searching: the Sun here in Vinehollow, the Moon on Summit Pass, the Earth on the Jungle Trail." % n], "Shaman Ayo")
	else:
		await say(["All three relics! Place them on the old shrine, and the ritual can begin."], "Shaman Ayo")


func _shrine(world) -> void:
	if GameState.flag("ritual_done"):
		await say(["The three relics glow softly on the old shrine."])
		return
	if _relic_count() < 3:
		await say(["An ancient shrine carved with a sun, a moon and a mountain. Three hollows wait for something."])
		return
	await say(["You place the Sun, Moon and Earth relics into the hollows of the shrine.",
		"Shaman Ayo begins to chant. The drums of Vinehollow answer..."])
	Sfx.play("merge")
	await UI.flash(Color("#a0ff90"), 4)
	GameState.set_flag("ritual_done")
	await say(["The ground shakes! Far to the south, something vast pushes up through the jungle.",
		"The Temple of Roots has risen on the Jungle Trail!"])
	Sfx.play("levelup")


func _relic(world, n: Dictionary) -> void:
	var k: String = n["relic"]
	GameState.set_flag("relic_" + k)
	world.remove_npc(n)
	Sfx.play("capture")
	UI.toast("Found the %s! (%d of 3)" % [n["name"], _relic_count()], "notice")


func _gravedigger() -> void:
	if GameState.flag("game_cleared") and GameState.flag("got_requiem"):
		await say(["Hear that? No marching boots. Just the wind and my old friends.",
			"I'll play them the Requiem tonight. For once, nobody's making them fight."], "Old Mort")
		return
	if GameState.flag("got_requiem"):
		await say(["The ghosts aren't wicked, you know. Just lost. The Legion drags them up from the crypt and twists them.",
			"Vexmora's down there now, beneath the cathedral. Commander Nyx guards the stairs."], "Old Mort")
		return
	# (the flag keeps its old name: Mort once taught a song here)
	GameState.set_flag("got_requiem")
	await say(["A living trainer, in Gravenmoor? Hah. Haven't seen one of those in a while.",
		"Mind the ghosts in that fog. No element has an advantage against them.",
		"No song will make one follow you home, either. But lay a ghost to rest in battle and now and then it leaves a Shadow Egg behind.",
		"Take it to Nurse Clover. A ghost hatched by a kind hand is nobody's weapon."], "Old Mort")


func _nyx(world, n: Dictionary) -> void:
	if GameState.flag("nyx_defeated"):
		return
	await say(["The Legion's grunts couldn't stop you? How embarrassing for them.",
		"General Vexmora is waking the oldest ghosts in the crypt below. Soon the Legion's army will be endless.",
		"You won't interrupt him."], "Commander Nyx")
	if GameState.alive_party().is_empty():
		await say(["Come back when your beasts can stand."], "Commander Nyx")
		return
	var res := await trainer_battle({"name": "Nyx", "cls": "Commander", "boss": true, "team": [[3, 49, true], [24, 49, true], [18, 50, true]],
		"look": n.get("look", {}), "song": "discord", "flute_skill": 0.85, "defeat": "General... forgive me.", "reward": 5000})
	if res == "win":
		GameState.set_flag("nyx_defeated")
		world.remove_npc(n)
		await say(["Commander Nyx vanishes in a swirl of shadow. The stairs to the crypt are open."])


func _finale(world, n: Dictionary) -> void:
	if GameState.flag("game_cleared"):
		return
	if not GameState.flag("tower_cages_opened"):
		await say(["The trainers in Gearheart Tower are still locked in their freight cages.", "Free them with the top-floor Freight Lock Control first. You won't leave them behind."])
		return
	if GameState.flag("vexmora_defeated"):
		await say(["The three controls here connect to every plant on the island. Isolate the intake, release the spirits, then shut down the network."], "Jared")
		return
	if GameState.alive_party().is_empty():
		await say(["Your beasts can barely stand. Heal them first!"])
		return
	if not GameState.flag("jail_escaped"):
		await load("res://scripts/story/family_film.gd").play("arrest")
		await load("res://scripts/story/prison_escape.gd").play()
	await say(["If you shut down the network, Mother's treatment stops with it.", "I know what I've done. I know what it cost those trainers. But I don't know how to let her go."], "Jared")
	var res := await trainer_battle({"name": "Jared", "cls": "Scientist", "boss": true, "team": [[9, 54, true], [21, 54, true], [30, 55, true], [12, 56, true]],
		"look": n.get("look", {}), "song": "dread", "flute_skill": 0.9, "defeat": "...No more. No more people hurt for my sake.", "reward": 12000})
	if res != "win":
		return
	GameState.set_flag("vexmora_defeated")
	await say(["Matt drove the machines beyond their limits. One reservoir bursting could wipe out half the realm.", "The island is full of them. They're linked. If one goes, the network could tear the whole world apart.", "Three controls: isolate the intake, release the spirits, and shut it all down. I'll help you."], "Jared")
	if UI.auto:
		for i in 3:
			await _shutdown(world, i)
	else:
		UI.toast("Shut down the three spirit-energy controls.")


func _reactor_node(index: int) -> Node3D:
	var root := Node3D.new()
	var painter = load("res://scripts/story/prison_stage.gd").new()
	painter.sphere(root, Vector3(0, 0.65, 0), Vector3(0.42, 0.65, 0.38), "718392")
	for x in [-0.45, 0.45]:
		var pipe := CylinderMesh.new()
		pipe.top_radius = 0.07
		pipe.bottom_radius = 0.07
		pipe.height = 1.4
		painter.piece(root, pipe, Vector3(x, 0.7, 0), Vector3.ONE, "b6a26f")
	var lever := TempleProps.lever(GameState.flag("reactor_shutdown_%d" % index))
	lever.name = "ShutdownLever"
	root.add_child(lever)
	lever.position = Vector3(0, 0.15, 0.48)
	painter.free()
	return root


func _shutdown(world, index: int) -> void:
	if not GameState.flag("vexmora_defeated"):
		await say(["The control is locked. Vexmora's seal holds it shut."])
		return
	var flag := "reactor_shutdown_%d" % index
	if GameState.flag(flag):
		await say(["This part of the network is safe."])
		return
	if index > 0 and not GameState.flag("reactor_shutdown_%d" % (index - 1)):
		await say(["Isolate the intake, then release the spirits, then shut down the network. In that order."], "Jared")
		return
	if not UI.auto and not await ask(["Isolate the spirit-energy intake?", "Release the captive spirits from the reservoir?", "Shut down the entire network?"][index]):
		return
	GameState.set_flag(flag)
	for npc in world.npcs.values():
		if npc.get("id", "") == "reactor" and int(npc.get("reactor", -1)) == index and npc.has("node"):
			await TempleProps.throw_lever(npc["node"].get_node("ShutdownLever"), true)
	Sfx.play("lever")
	if index == 0:
		await say(["The intake's closed. He can't extract another bond."], "Jared")
	elif index == 1:
		await say(["Those spirits are free to choose now. Nobody commands them. Even the ones who stay beside a trainer."], "Jared")
		await load("res://scripts/story/family_film.gd").play("hockey")
		GameState.set_flag("mom_fought_goons")
	else:
		GameState.set_flag("reactors_safe")
		await say(["The pressure is falling across the island. We're safe. It's really stopped."], "Jared")
		await _revised_ending(world)


func _revised_ending(world) -> void:
	Sfx.music("ending")
	var film = load("res://scripts/story/family_film.gd")
	await film.play("farewell")
	await film.play("home")
	await film.play("memory")
	await film.play("spaceships")
	GameState.set_flag("narrative_revision_complete")
	GameState.set_flag("game_cleared")
	await _ending_easter_eggs()
	await say(["★ THE END ★", "Thank you for playing Ruby Cocoon!", "Your journey continues: hatch every egg, master every song, and merge the ultimate team."])
	await GameState.main.reload_map()


## Bonus epilogues run only after the final victory, before the normal ending card.
func _ending_easter_eggs() -> void:
	if GameState.flag("game_cleared") and GameState.name_is("Andrew"):
		await load("res://scripts/story/wedding.gd").play()


# ================================================================ levers, chests and the temple keeper
## A map's levers and treasure chests (map_loader.gd _fixture), as story objects.
# ================================================================ Dustwell's missing trainers
## Friends of the three missing trainers (TrainerCell.NAMES, in the same order), searching Dustwell: who they are, and
## what they say before you've met the sheriff, after, and once their friend is home.
const SEARCHERS := [
	{"name": "Kip", "facing": Vector2i(-1, 0), "look": {"skin": "#e8b890", "hair": "#d89a3a", "shirt": "#e8604a", "pants": "#3a4a6a", "hat": "#3a6a8a", "pack": true},
		"lines": ["Have you seen Lio? Blue pack, messy hair, can't whistle to save his life.",
			"We set out from home together this spring. We were meant to meet here at the trough. He never came.",
			"Somebody found his flute in the sand on the Dune Road. He'd never leave it. Never.",
			"Sheriff Grubb went up to Scaraba over the missing trainers. Word came back that he'd found a lead. I hope it leads him to Lio."],
		"home": ["Lio's home! He says a trainer opened his cage with their own two hands.", "...That was you? I owe you a sarsaparilla. Several."]},
	{"name": "Junie", "facing": Vector2i(0, 1), "look": {"skin": "#a8704a", "hair": "#2a1a14", "hair_style": 1, "body": "female", "shirt": "#f0a8c0", "pants": "#5a4a6a", "pack": true},
		"lines": ["I'm putting up posters for Bea. One more and I'll have papered the whole town.",
			"A wagon driver saw metal footprints round a Gearheart freight wagon out on the road. Metal! What walks on metal feet?",
			"Sheriff Grubb's gone to Scaraba to look into it. He sent word back that he found a lead. That's the first good news in weeks."],
		"home": ["Bea wrote! She's home, and she says she's never going near a freight wagon again.", "I'm taking the posters down. Well. I'm leaving one up. For luck."]},
	{"name": "Tamsin", "facing": Vector2i(0, 1), "look": {"skin": "#f0c8a0", "hair": "#8a3a20", "hair_style": 1, "body": "female", "shirt": "#f2c14e", "pants": "#3a5a4a", "hat": "#c86a3a", "pack": true},
		"lines": ["Orin wrote to me every week. Then nothing.",
			"Captain Dalton in Scaraba is asking questions. If you're heading north, would you tell him about Orin? Please?",
			"Sheriff Grubb went to Scaraba to investigate. He found a lead there, people say. I wish he'd send word what it is."],
		"sheriff": ["Did Captain Dalton say anything? ...Bandits on the Mesa Trail, he thinks. I hope that's all it is."],
		"home": ["Orin's letter came this morning. Four pages! Three of them are about you."]},
]
## What each poster says (the trainers in TrainerCell.NAMES order; the last is the sheriff's notice of all three).
const POSTERS := [
	"MISSING: TRAINER LIO. Blue pack, brand-new flute, hair like a bird's nest. Last seen on the Dune Road.",
	"MISSING: TRAINER BEA. Mustard jacket, red braid. Last seen filling her canteen at the oasis.",
	"MISSING: TRAINER ORIN. Purple shirt, quiet, always writing letters. Last seen on the Mesa Trail.",
	"THREE NEW TRAINERS MISSING: LIO, BEA AND ORIN. Their flutes were found in the sand. Travel with your beasts close.",
]


## Reads a missing poster (once the trainers are home, someone has written across it).
func _poster(n: Dictionary) -> void:
	var who := int(n.get("poster", -1))
	var lines := [POSTERS[who] if who >= 0 else POSTERS[3]]
	if GameState.flag("trainers_freed"):
		lines.push_front("Someone has painted FOUND across this poster in big green letters, and underneath: Home safe. Thank you!")
	else:
		lines.append("Any news, tell Captain Dalton in Scaraba.")
	await say(lines)


## A friend of a missing trainer, searching Dustwell.
func _searcher(n: Dictionary) -> void:
	var i := int(n.get("searcher", 0))
	var sr: Dictionary = SEARCHERS[i]
	var lines: Array = sr["lines"]
	if GameState.flag("trainers_freed"):
		lines = sr["home"]
		GameState.set_flag("searcher_%d_home" % i)
	elif GameState.flag("met_sheriff") and sr.has("sheriff"):
		lines = sr["sheriff"]
	GameState.set_flag("searcher_%d" % i)
	await say(lines, n["name"])


# ---------------------------------------------------------------- the deputy and the escaped prisoner
## Deputy Rusk locked up Slim, a drifter, for the missing trainers (a trainer's flute turned up in his saddlebag), and
## Slim walked out of an open cell and down the town well. The deputy asks you to catch him (convict_asked) and hands you
## the key to the well's padlock (the key item town_well_key; using it sets well_unlocked, so this is also the main line's
## way down to Dale). Slim, standing guard over the first ladder down, sees you as a beaver does, comes over,
## swears he was framed and was at the saloon's card table all that night (convict_found), and warns you about the
## beavers; Barkeep Dusty's card ledger proves it (the key item card_ledger); shown to the deputy, it clears Slim (slim_cleared), who comes back up to the wagon by the old
## church, and the deputy asks you to help find the missing trainers and whoever really took them (deputy_partner):
## Captain Dalton first.
const SLIM_LOOK := {"skin": "#c89070", "hair": "#3a2a20", "shirt": "#8a9a5a", "pants": "#5a4a3a", "hat": "#7a5a3a", "outfit": "coat"}
const DEPUTY := "Deputy Rusk"


## Whether the deputy has something new to say (or to ask).
func deputy_waiting() -> bool:
	if GameState.flag("trainers_freed") or (ScarabaCastle.live and GameState.flag("jail_ambush")):
		return false
	if not GameState.flag("convict_asked") or _needs_town_well_key():
		return true
	if GameState.item_count("card_ledger") > 0 and not GameState.flag("slim_cleared"):
		return true
	return GameState.flag("slim_cleared") and not GameState.flag("deputy_partner")


## Whether the town well is still padlocked and you don't have the deputy's key to it.
func _needs_town_well_key() -> bool:
	return not GameState.flag("well_unlocked") and GameState.item_count("town_well_key") == 0


func _give_town_well_key() -> void:
	GameState.receive_item("town_well_key")
	UI.pickup("town_well_key")
	await say(["Deputy Rusk hands you the %s." % ItemDB.item_name("town_well_key")])


## Deputy Rusk, minding Dustwell Jail (one empty cell more than he'd like).
func _deputy() -> void:
	if GameState.flag("trainers_freed"):
		await say(["Gearheart, eh? Locking up trainers in freight cages.", "I've got a cell with his name on it. Literally. I painted it on. Spelled it wrong, but the thought's there.",
			("And Slim's a free man, hat and all. " if GameState.flag("slim_cleared") else "")
				+ "The real culprits were under the church the whole time. Under the church!"], DEPUTY)
		return
	# (the chapter: from the jail ambush until everyone is home, his sheriff is all he can think about)
	if ScarabaCastle.live and GameState.flag("jail_ambush"):
		await say(["Sheriff's coming up? Hot diggity. I'd better dust off his chair. And hide the sarsaparilla." if GameState.flag("tunnel_sheriff_freed")
				else "They took the sheriff off toward the church, partner. You go on. I'll guard... the chair."], DEPUTY)
		return
	if not GameState.flag("convict_asked"):
		await say(["Oh! A visitor! Nobody visits the jail. Except prisoners. And they don't visit so much as... stay.",
			"Sheriff Grubb's up in Scaraba over those missing trainers, so the jail's shut but for me. That's why the cells are closed.",
			"Well, they're meant to stay. I had one! Slim. Caught him red-handed with a missing trainer's flute in his saddlebag.",
			"Then I went for a sarsaparilla and I may have left the cell door open. A little. All the way.",
			"Last I saw, his boots were headin' down the town well."], DEPUTY)
		if await ask("Help Deputy Rusk catch his escaped prisoner?", DEPUTY):
			GameState.set_flag("convict_asked")
			await say(["You will? Hot diggity! Slim can't have got far. He walks slow. He's got the bow legs.",
				"Tall fella, green coat, hat. Sort of hat-shaped hat."], DEPUTY)
			if _needs_town_well_key():
				await say(["I padlocked that well when the beavers moved in. Slim's skinny enough to squeeze past. You ain't.",
					"So here's the key. Don't lose it. It's the only one, on account of I lost the other one."], DEPUTY)
				await _give_town_well_key()
		else:
			await say(["Aw. Well, if you change your mind, I'll be right here. Guarding the cells. Very carefully, from now on."], DEPUTY)
		return
	if GameState.item_count("card_ledger") > 0 and not GameState.flag("slim_cleared"):
		await say(["You show Deputy Rusk the card ledger from the Oasis Saloon.",
			"Let's see... Slim, Slim, Slim... Slim lost a hand, Slim lost his boots, Slim lost his hat... all night long.",
			"The same night that trainer vanished out on the Dune Road. So Slim was... and the trainer was... and the flute was...",
			"...Huh. HUH. Somebody put that flute in Slim's saddlebag so I'd lock him up and quit looking!"], DEPUTY)
		GameState.remove_item("card_ledger")
		GameState.set_flag("slim_cleared")
		await say(["Dang it. I'll tell Slim he's a free man. And I'll buy him a new hat. And boots.",
			"But that means whoever really took those trainers is still out there, laughing at me. With their metal feet."], DEPUTY)
		await _deputy_partner()
		return
	# (asked before the well had its padlock: hand the key over now)
	if _needs_town_well_key() and not GameState.flag("slim_cleared"):
		await say(["Slim went down the town well, and I've had it padlocked since the beavers moved in. Here's the key, partner."], DEPUTY)
		await _give_town_well_key()
		return
	if GameState.flag("slim_cleared") and not GameState.flag("deputy_partner"):
		await _deputy_partner()
		return
	if GameState.flag("deputy_partner"):
		await say(["Captain Dalton's up in Scaraba, north up the Mesa Trail and over the desert. Tell him what we found, partner.",
			"I'll hold the fort here. And the cells. Somebody has to. I've locked them. I've checked twice."], DEPUTY)
		return
	if GameState.flag("convict_found"):
		await say(["You found Slim? And he says he didn't do it? Well, they all say that. Mostly. Unless there's proof.",
			"Proof's a real fine thing. I'd look at proof all day, if somebody brought me some."], DEPUTY)
	else:
		await say(["Any sign of Slim? He went down the town well. Green coat, hat. Bow legs. Looks guilty. Well, looked guilty."], DEPUTY)


## The deputy asks you to help him find the missing trainers and whoever really took them.
func _deputy_partner() -> void:
	if not await ask("Help Deputy Rusk find the missing trainers and the real culprit?", DEPUTY):
		await say(["Fair enough. It's a big job. Bigger than me, probably. Most jobs are. Come back if you change your mind."], DEPUTY)
		return
	GameState.set_flag("deputy_partner")
	GameState.gold += 300
	Sfx.play("item")
	await say(["Partners! Here: the reward that was on Slim's head. Feels wrong keeping it now. 300 gold.",
		"Slim saw a big freight wagon roll through the night the trainers went, metal footprints all round it.",
		"Captain Dalton in Scaraba is asking questions up north. Take him what we know. I'll keep watch here."], DEPUTY)


## Slim: hiding from the deputy (framed, he says), then a free man.
func _slim(world, n: Dictionary) -> void:
	if GameState.flag("trainers_freed") and GameState.flag("slim_cleared"):
		await say(["They got the real ones. The church crew, the freight, all of it. Rusk says my record's clean as a new hat.",
			"I'm keeping the hat. It's grown on me."], n["name"])
		return
	if GameState.flag("slim_cleared"):
		GameState.set_flag("slim_thanks")
		await say(["Free as a tumbleweed! Thank you, partner. Rusk gave me my hat back.", "...It's his hat. But it's the thought."], n["name"])
		return
	if GameState.item_count("card_ledger") > 0:
		await say(["You got Dusty's ledger? Go show Rusk, quick, before he trips over his own badge and locks himself up."], n["name"])
		return
	if GameState.flag("convict_found"):
		await say(["Still here. Get Dusty's ledger from the Oasis Saloon and show it to Rusk. I ain't climbin' up till he's seen it."], n["name"])
		return
	GameState.set_flag("convict_found")
	await say(["Whoa, whoa! Don't holler for the deputy! I never took nobody!",
		"Somebody stuffed a trainer's flute in my saddlebag while I slept, and Rusk found it. Some luck.",
		"The night that trainer went missing, I was at Dusty's card table in the saloon till sunup. Lost my boots. Lost my hat.",
		"Dusty writes down every hand in his ledger. Ask him! It'll say I was there all night."], n["name"])
	await say(["And another thing: that night a big freight wagon rolled through, clank, clank. Metal footprints all round it, come morning."], n["name"])
	await say(["Watch yourself if you go deeper. There's beavers down here. Big ones.",
		"Every last one stops you to say they're the third strongest. They can't all be third.",
		"Way I figure it, they're protectin' somebody."], n["name"])
	# (out of the ladder's way)
	if world.map.get("anchors", {}).has("convict_aside"):
		await world.step_aside(n, world.map["anchors"]["convict_aside"])


# ---------------------------------------------------------------- the bandits at the old church
## The elemental mages' old church on Dustwell's square, taken over by a gang who blame the mages for the missing
## trainers and lock up any they catch. Two of them guard its barred door. Hoss tells you whose church it was and why
## they hunt mages; Clem that the mages used to hide down the town well, until giant beavers moved in and it ran dry
## (the way into the Dustwell Well, docs/dustwell-water-arc.md). Neither knows about Dale, and the hero keeps his secret.
const CHURCH_BANDITS := [
	{"name": "Bandit Hoss", "look": {"skin": "#c8946c", "hair": "#2a1a12", "shirt": "#6a3a3a", "pants": "#3a3036", "hat": "#2e2622", "outfit": "coat"},
		"lines": ["This here church belonged to them elemental wizards once. It's ours now.",
			"Trainers keep going missing, and who's behind it? Wizards. Wave their hands and folks just vanish. Stands to reason.",
			"So we catch 'em. Any wizard shows a hood in Dustwell, we lock 'em up in there, nice and tight.",
			"They say the sheriff's up in Scaraba over those missing trainers, chasing a lead. Let him chase it. The wizards we're after are right here."],
		"again": ["Seen any wizards? Hooded robes, funny hand-waving. You tell us first, y'hear?"],
		"flowing": ["Water's back in the well. Came gushing up out of nowhere, folks say.",
			"Smells like wizard work to me. I find out who helped 'em, there'll be trouble."]},
	{"name": "Bandit Clem", "look": {"skin": "#e0b48c", "hair": "#8a5a2a", "shirt": "#a8743a", "pants": "#4a3a2e", "hat": "#5a3e26", "outfit": "coat"},
		"lines": ["Wizards ain't dumb, I'll give 'em that. Whenever we came looking, they'd hide down the town well.",
			"Then something moved in down there, and the well went dry. Bone dry.",
			"Giant beavers. Teeth like shovels, tails like boat paddles. We ain't going down there.",
			"And neither are you, if you got any sense."],
		"again": ["You hear chewing from that well at night? That's the beavers. Big ones. I ain't going near it."],
		"flowing": ["Well's full again. Guess them beavers got flooded out.", "Can't say I'm sorry. I never liked how they looked at me."]},
]


func _church_bandit(n: Dictionary) -> void:
	var i := int(n.get("bandit", 0))
	var cb: Dictionary = CHURCH_BANDITS[i]
	var key := "church_bandit_%d" % i
	var lines: Array = cb["flowing"] if GameState.flag("well_restored") else (cb["again"] if GameState.flag(key) else cb["lines"])
	GameState.set_flag(key)
	await say(lines, n["name"])


## At the saloon: once Slim has told you about the card game, Barkeep Dusty hands over the ledger that clears him.
func card_ledger() -> void:
	if GameState.flag("trainers_freed"):
		await say(["The missing trainers are home, and the sheriff's back at his jail. Sit a spell, partner. You've earned it."], "Barkeep Dusty")
		return
	if not GameState.flag("convict_found") or GameState.flag("slim_cleared") or GameState.item_count("card_ledger") > 0:
		await say(["They say the Jackals hid everyone under the old church. Go on, partner. Bring the sheriff and those trainers home."]
			if GameState.flag("jail_ambush") else
			["Sheriff Grubb's up in Scaraba over those missing trainers. Word is he's found a lead, so if you hear anything, tell Captain Dalton up there, y'hear?"], "Barkeep Dusty")
		return
	await say(["Slim? Rusk's prisoner? He was at my card table the whole night those trainers went missing. Lost every hand, too.",
		"It's all in my ledger. Here, take it to Rusk. That boy couldn't find his own hat if he was wearing it."], "Barkeep Dusty")
	GameState.receive_item("card_ledger")
	UI.pickup("card_ledger")



func fixtures(map: Dictionary) -> Array:
	var out := []
	for lv in map.get("levers", []):
		out.append({"kind": "story", "id": "lever", "name": "", "pos": lv["pos"], "lever": lv["flag"], "info": lv["info"],
			"scene": TempleProps.lever(GameState.flag(lv["flag"])), "still": true, "facing": Vector2i(0, 1)})
	for ch in map.get("chests", []):
		var scene := TempleProps.chest(GameState.flag(ch["flag"]))
		# (a treasure under the water shows as it drains)
		scene.visible = ch["hidden_until"] == "" or GameState.flag(ch["hidden_until"])
		# (the maze's stands inside its back-wall cubby, opened from the walkway in front of it like the drain lever)
		var cubby: bool = map.get("puzzle", "") == "maze" and ch["pos"] == TidePuzzles.CHEST_CUBBY_TILE + Vector2i.DOWN
		if cubby:
			for part in scene.get_children():
				(part as Node3D).position.z -= 1.25
		out.append({"kind": "story", "id": "chest", "name": "", "pos": ch["pos"], "item": ch["item"], "chest": ch["flag"], "hidden_until": ch["hidden_until"],
			"scene": scene, "pick_offset": Vector3(0, 0, -1.25) if cubby else Vector3.ZERO, "still": true, "facing": Vector2i(0, 1)})
	for sw in map.get("switches", []):
		var secret: bool = map["puzzle"] == "maze" and sw["index"] == 4
		var pulled := GameState.flag(TidePuzzles.lever_flag(String(map["puzzle"]), sw["index"]))
		var lever := TempleProps.wall_lever(pulled, 0.43) if secret else TempleProps.red_lever(pulled,
			0.3 if MapGen.get_t(map, sw["pos"].x, sw["pos"].y - 1) == MapGen.IWALL else 0.0)
		if secret:
			# The compact handle projects towards the opening of a shallow wall recess.
			# (shown once the panel has started to sink: the panel hides it until then)
			lever.visible = TidePuzzles.cubby_open(GameState.flags) or TidePuzzles.right_levers("maze", GameState.flags) > 0
		# Mount its interaction on the wall itself, leaving the old floor-anchor tile
		# clear so the hero can walk right up to the handle rather than reach across it.
		out.append({"kind": "story", "id": "tide_switch", "name": "", "pos": TidePuzzles.CUBBY_TILE if secret else sw["pos"], "index": sw["index"],
			"scene": lever, "blocking": secret,
			"still": true, "facing": Vector2i(0, 1)})
	if _has_anchor(map, "tide_tablet"):
		out.append({"kind": "story", "id": "tide_tablet", "name": "", "pos": _at(map, "tide_tablet", Vector2i.ZERO),
			"scene": _tablet_node(Color(String(WorldDB.TEMPLES["water"]["glow"]))), "still": true, "facing": Vector2i(0, 1)})
	return out


## Pulls a lever (once: it locks): its flag drains the floods it works, here or in another room (map_loader.gd).
func _lever(world, n: Dictionary) -> void:
	var info: Dictionary = n.get("info", {})
	var flag: String = n["lever"]
	if GameState.flag(flag):
		await say([String(info.get("done", "The lever is locked in place."))])
		return
	if not await ask(String(info.get("ask", "An old lever. Pull it?"))):
		return
	Sfx.play("lever")
	await TempleProps.pull(n["node"])
	GameState.set_flag(flag)
	await say(info.get("lines", ["Somewhere, water rushes away."]))
	# the water here drains (or fills) at once
	if flag in world.map.get("flood_flags", []):
		await GameState.main.reload_map()


## One of a water puzzle's levers (tide_puzzles.gd), thrown either way until the puzzle is solved.
func _tide_switch(world, n: Dictionary) -> void:
	var id: String = world.map["puzzle"]
	if TidePuzzles.solved(id, GameState.flags):
		await say(["The lever is locked in place. The water has gone."])
		return
	if id == "maze":
		if n["index"] == 4 and not TidePuzzles.cubby_open(GameState.flags):
			if TidePuzzles.right_levers(id, GameState.flags) > 0:
				await say(["A lever waits behind the stone panel, out of reach."])
			return
		if n["index"] != 4 and TidePuzzles.cubby_open(GameState.flags):
			await say(["The lever has locked down. A fifth lever waits in the lit cubby in the back wall."])
			return
	var flag := TidePuzzles.lever_flag(id, n["index"])
	var down := not GameState.flag(flag)
	GameState.flags[flag] = down
	Sfx.play("lever")
	var hint: bool = TidePuzzles.PUZZLES[id].get("hint", false) and n["index"] < TidePuzzles.LEVERS
	var right := TidePuzzles.right_levers(id, GameState.flags)
	await TempleProps.throw_lever(n["node"], down)
	# (a chime as it lands where the solution has it)
	if hint and TidePuzzles.lever_right(id, n["index"], GameState.flags):
		Sfx.right_chime(right)
	if TidePuzzles.is_solution(id, GameState.flags):
		await _tide_solved(world, id)
		return
	world.tide.show_running(TidePuzzles.running(id, GameState.flags))
	world.refresh_tide()
	if hint and not TidePuzzles.cubby_open(GameState.flags):
		# (the cubby's panel sinks a step for each lever set right, and rises again when one is thrown back)
		world.room_walls.step_tide_cubby(right)
		_show_tide_drain_lever(world, right > 0)
	if id == "maze" and TidePuzzles.cubby_open(GameState.flags) and not GameState.flag(TidePuzzles.CUBBY_FLAG):
		GameState.set_flag(TidePuzzles.CUBBY_FLAG)
		await _tide_cubby_reveal(world)


## Shows or hides the maze's fifth lever behind the cubby's panel.
func _show_tide_drain_lever(world, on: bool) -> void:
	for p in world.npcs:
		var npc: Dictionary = world.npcs[p]
		if npc.get("id", "") == "tide_switch" and npc.get("index", -1) == 4:
			(npc["node"] as Node3D).visible = on


## Pause on the new opening so the reveal is visible even when the last lever is across the room.
func _tide_cubby_reveal(world) -> void:
	var cam: Dictionary = await _tide_look_at(world, TidePuzzles.CUBBY_TILE)
	Sfx.secret_chime()
	Sfx.play("lever")
	_show_tide_drain_lever(world, true)
	await world.room_walls.reveal_tide_cubby()
	await say(["A stone panel slides open in the back wall! A fifth red lever waits inside the lit cubby."])
	await _tide_look_back(world, cam)


## Turns the camera to the maze's back-wall cubby at `tile`; returns what _tide_look_back needs to turn it back.
func _tide_look_at(world, tile: Vector2i) -> Dictionary:
	var cam := {"saved": world.cam.transform, "free": world.cam_free}
	world.cam_free = true
	var focus: Vector3 = world.tile_pos(tile + Vector2i.DOWN) + Vector3(0, 0.8, -0.4)
	var view := Transform3D(Basis.looking_at(Vector3(0, -2.4, -5.0)), focus + Vector3(0, 2.4, 5.0))
	var pan = world.create_tween()
	pan.tween_property(world.cam, "transform", view, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await pan.finished
	return cam


func _tide_look_back(world, cam: Dictionary) -> void:
	var back = world.create_tween()
	back.tween_property(world.cam, "transform", cam["saved"], 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await back.finished
	world.cam_free = cam["free"]


## A water puzzle solved: the chime, every fall stops, the room drains and what it hid comes to light (in the maze, a
## second panel in the back wall sinks to show the treasure in its cubby).
func _tide_solved(world, id: String) -> void:
	GameState.set_flag(TidePuzzles.PUZZLES[id]["flag"])
	Sfx.secret_chime()
	world.tide.show_running([])
	for p in world.npcs:
		var m: Dictionary = world.npcs[p]
		if m.get("id", "") == "chest" and m.get("hidden_until", "") != "" and m.has("node"):
			(m["node"] as Node3D).visible = true
	await world.tide.drain()
	world.refresh_tide()
	if id == "maze":
		await say(["Deep in the walls, a sluice grinds open. The water drains away!"])
		var cam: Dictionary = await _tide_look_at(world, TidePuzzles.CHEST_CUBBY_TILE)
		Sfx.secret_chime()
		Sfx.play("lever")
		await world.room_walls.reveal_tide_chest()
		await say(["Another stone panel slides open in the back wall! A treasure chest waits inside the lit cubby."])
		await _tide_look_back(world, cam)
		await say(["The water in the great hall must have dropped too."])
		return
	await say(["Deep in the walls, a sluice grinds open. The water drains away!",
		"The water in the great hall must have dropped too."])


## Opens a treasure chest (each once).
## The saloon hotel's can-can dancers flirt shamelessly. Play along and they're delighted; don't, and they're very
## cross about the wasted time.
func _cancan_dancer(n: Dictionary) -> void:
	var d := int(n["dancer"])
	var key := "cancan_snubbed_%d" % d
	if GameState.flag(key):
		await say([["Oh, it's you. Unless you've come to apologise, the door's behind you.",
			"Back again? My time costs more than your sarsaparilla, sugar. Shoo."][d]], n["name"])
		return
	await say([["Well, hello there. Nobody told me Dustwell grew them this cute.",
		"Mm, a new face in the doorway. Come to watch me practise my kicks, darling?"][d]], n["name"])
	if await ask(["So... are you going to buy a girl a sarsaparilla?", "Don't you think I'm the best dancer in Dustwell?"][d],
			n["name"], ["Wink back", "Best by a mile"][d], "Er, no thanks"):
		await say([["Ha! I knew you had charm. Catch our show downstairs some night. I'll kick highest just for you.",
			"Smart answer. Josie will say otherwise. Josie is wrong."][d]], n["name"])
	else:
		GameState.set_flag(key)
		await say([["...Excuse me? I bat my lashes and you say 'no thanks'? Don't waste my time.",
			"Then why are you in my room? I have a show to rehearse. Don't waste my time!"][d]], n["name"])


## How far a beaver sees ahead, and to either side: short, so a beaver waits until you're close (it doesn't come down a
## ladder at you while you're still climbing), but nobody slips round its flank.
const BEAVER_SIGHT := 3
const BEAVER_SIDE_SIGHT := 2
# ================================================================ the Dustwell Well (docs/dustwell-water-arc.md)
## The well's five beavers (interior_maps.gd "well_*" rooms, anchors beaver_0..4), in the order you beat them. Each
## swears it's the third strongest beaver, stops you like a trainer when it sees you, and stays put once beaten,
## handing over what opens the next part of the well: Pebble's planks mend bridge 1, Nub's key opens Dibble's door,
## Dibble's rope mends bridges 2 and 3, Crumb's ladder replaces the fallen one down to floor 4, and Velvet, the last,
## tells you about the wizard they've all been protecting.
## Rosa hired all five to dam the spring so she could sell water (docs/story-direction.md). Their parting words let it
## out a piece at a time, and they stayed for Dale.
const WELL_BEAVERS := [
	{"name": "Pebble", "gift": "well_wood", "facing": Vector2i.RIGHT, "sight": BEAVER_SIGHT,
		"lines": ["Halt! Nobody gets past the third strongest beaver in this whole well.", "That's me. Pebble. Third strongest. Look it up."],
		"won": ["Ow. Okay. Third strongest is still a medal, you know.",
			"Here, take these planks. I chewed them myself. There's a broken bridge east of here that could use them.",
			"Don't tell the others I helped. And don't tell the boss. She docks us."],
		"again": "Third strongest. Still. Nobody can take that away from me."},
	{"name": "Nub", "gift": "well_key", "facing": Vector2i.DOWN, "sight": BEAVER_SIGHT,
		"lines": ["You climbed all the way up here to see the third strongest beaver? I'm flattered.", "Now battle me."],
		"won": ["Fine. FINE. You can have the key.",
			"It opens the boarded door off the great chamber. Dibble's in there, and Dibble says Dibble is the third strongest.",
			"Dibble lies.",
			"Lost key. That's two chair legs off my pay. She writes it all down in a book."],
		"again": "I'm still the third strongest. Losing a key doesn't change that."},
	{"name": "Dibble", "gift": "well_rope", "facing": Vector2i.LEFT, "sight": BEAVER_SIGHT,
		"lines": ["Nub gave you the key? Typical Nub.", "I'm the third strongest beaver, by the way. The real one. Accept no imitations."],
		"won": ["Ugh. Take my rope, then. It's long enough for both broken bridges down here.",
			"It's very good rope. Third-strongest-beaver rope.",
			"...Okay. Maybe I'm not the third strongest beaver.",
			"Maybe I'm the third of something else. Some group out there that's missing its third. It happens.",
			"It was a good job, you know. Build a dam, sit by it, get paid in chair legs. Then we got to know the neighbour."],
		"again": "That was my best rope. Third best, but still."},
	{"name": "Crumb", "gift": "well_ladder", "facing": Vector2i.RIGHT, "sight": BEAVER_SIGHT,
		"lines": ["Hey! How did you get over the bridge? Never mind.", "Third strongest beaver. Me. Battle!"],
		"won": ["Okay, okay, you win.",
			"That ladder in the great chamber? We knocked it over so nobody could get down to the bottom.",
			"Boss's orders. Nobody goes down, and nothing comes up. Especially water.",
			"Here's a new one. I built it. Please be careful with it."],
		"again": "Third strongest AND a carpenter. Write that down."},
	{"name": "Velvet", "gift": "", "facing": Vector2i.LEFT, "sight": BEAVER_SIGHT,
		"lines": ["I'm... the third strongest beaver. And you're not going any further."],
		"won": ["...All right. You can go on. But listen.",
			"We didn't dam the spring for fun. Rosa hired us. Clog up the well, she said, and keep everybody out.",
			"Dry well, thirsty town. Thirsty town, two gold a cup.",
			"Behind me there's a wizard. A water wizard. She said the dam was to keep him safe, since nobody goes down a dry well.",
			"Maybe that's true too. Things can be two things. I'm a beaver, not a lawyer.",
			"We took the job for the chair legs. We stayed for him. He fixed Crumb's tail once. Please don't hurt him. Please."],
		"again": "You won't hurt him. Will you?"},
]
## Every beaver battles with the same two beasts: Quillets, the spiky little earth echidnas (the user's rule). The
## beaver fights too ("claws": battle.gd CLAW_ATTACKS): it bites, slashes and casts earth magic at your beasts.
const BEAVER_TEAM := [[12, 17], [12, 17]]
## Their shield: one point more than a trainer with level-17 beasts would get (battle.gd _trainer_shield; the user's rule).
const BEAVER_SHIELD := 2
## The rope bridges (map "bridges" flags): what mends each, and how it looks broken.
const WELL_BRIDGES := {
	"well_bridge_1": {"item": "well_wood", "broken": "The rope bridge's planks have been chewed clean through. Only the ropes are left."},
	"well_bridge_2": {"item": "well_rope", "broken": "The bridge's ropes have been gnawed through. Its planks hang down into the gap."},
	"well_bridge_3": {"item": "well_rope", "broken": "The bridge's ropes have been gnawed through. Its planks hang down into the gap."},
	"well_bridge_4": {"item": "", "broken": "This bridge has been pulled up from the far side."},
}
## Dale, the water mage who hides at the bottom of the well: the hooded robe, two-toned in the water beasts' colours
## (Townfolk.MAGE_COLOURS).
const DALE_LOOK := {"robe": "hooded", "element": "water", "hair": "#8a7a6a", "skin": "#d8a882"}


## Who and what is in a room of the well: its chests, the beaver on watch, the broken bridges, the fallen ladder and
## Dale.
func _well_people(map: Dictionary) -> Array:
	var out := fixtures(map)
	# Slim, down the well until the card ledger clears him: across the first ladder down until he's had his say, then
	# beside it
	if _has_anchor(map, "convict") and GameState.flag("convict_asked") and not GameState.flag("slim_cleared"):
		var blocking := not GameState.flag("convict_found") and not GameState.flag("well_beaver_0")
		out.append({"kind": "story", "id": "convict", "name": "Slim", "pos": map["anchors"]["convict" if blocking else "convict_aside"],
			"look": SLIM_LOOK, "facing": Vector2i.RIGHT if blocking else Vector2i.DOWN, "still": true, "story": true,
			"spots": true, "sight": BEAVER_SIGHT, "side_sight": BEAVER_SIDE_SIGHT, "notice_flag": "convict_found"})
	for i in WELL_BEAVERS.size():
		if not _has_anchor(map, "beaver_%d" % i):
			continue
		var b: Dictionary = WELL_BEAVERS[i]
		out.append({"kind": "trainer", "id": "beaver", "beaver": i, "name": b["name"], "cls": "Beaver", "look": {"critter": "beaver"},
			"pos": map["anchors"]["beaver_%d" % i], "facing": b["facing"], "sight": b["sight"], "side_sight": BEAVER_SIDE_SIGHT, "flag": "well_beaver_%d" % i,
			"team": BEAVER_TEAM, "reward": 300, "lines": b["lines"], "defeat": b["again"], "claws": true, "shield": BEAVER_SHIELD})
	for p: Vector2i in map.get("bridges", {}):
		var flag: String = map["bridges"][p]
		if GameState.flag(flag):
			continue
		out.append({"kind": "story", "id": "well_bridge", "bridge": flag, "name": "", "pos": p, "scene": Node3D.new(),
			"still": true, "blocking": true, "facing": Vector2i.DOWN})
	if _has_anchor(map, "fallen_ladder") and not GameState.flag("well_ladder_set"):
		out.append({"kind": "story", "id": "fallen_ladder", "name": "", "pos": map["anchors"]["fallen_ladder"],
			"scene": _fallen_ladder_scene(), "still": true, "blocking": true, "facing": Vector2i.DOWN})
	if _has_anchor(map, "well_boat") and GameState.flag("well_restored"):
		# (floating on the channel: the step at the stairs' foot, beside it, stands 0.3 over the water, well_cave.gd, so it
		# is used from that step: "float", world.gd _floats)
		var bp: Vector2i = map["anchors"]["well_boat"]
		var E = preload("res://scripts/world/elevation.gd")
		var lift: float = E.surface(map, bp + Vector2i.LEFT) - 0.3 - E.surface(map, bp)
		out.append({"kind": "story", "id": "well_boat", "name": "", "pos": bp, "scene": rowboat_scene(false, lift),
			"still": true, "blocking": true, "float": true, "facing": Vector2i.DOWN})
	if _has_anchor(map, "dale"):
		out.append({"kind": "story", "id": "dale", "name": "Dale", "pos": map["anchors"]["dale"], "look": DALE_LOOK,
			"facing": Vector2i.DOWN, "still": true, "story": not GameState.flag("dale_heard")})
	return out


## A beaten beaver's parting words, and what it hands over.
func _beaver_won(n: Dictionary, name: String) -> void:
	var b: Dictionary = WELL_BEAVERS[int(n["beaver"])]
	await say(b["won"], name)
	var gift: String = b["gift"]
	if gift != "" and GameState.item_count(gift) == 0:
		GameState.receive_item(gift)
		UI.pickup(gift)
		await say(["%s hands you the %s." % [b["name"], ItemDB.item_name(gift)]])


## A broken rope bridge: mended with what its beaver gave you (Dale lowers his own).
func _well_bridge(world, n: Dictionary) -> void:
	var flag := String(n["bridge"])
	var info: Dictionary = WELL_BRIDGES.get(flag, {})
	if GameState.flag(flag) or info.is_empty():
		return
	var item: String = info["item"]
	if item == "" or GameState.item_count(item) == 0:
		await say([info["broken"]])
		return
	if not await ask("Mend the bridge with the %s?" % ItemDB.item_name(item)):
		return
	GameState.set_flag(flag)
	# (the planks are used up; the rope only once both of its bridges are mended)
	if item == "well_wood" or GameState.flag("well_bridge_2") and GameState.flag("well_bridge_3"):
		GameState.remove_item(item)
	Sfx.play("item")
	await say(["You lash the bridge back together. It sways a little, but it'll hold."])
	await GameState.main.reload_map()


## The fallen ladder above the great chamber's floor 4: Crumb's ladder replaces it.
func _fallen_ladder(world, n: Dictionary) -> void:
	if GameState.flag("well_ladder_set"):
		return
	if GameState.item_count("well_ladder") == 0:
		await say(["Only the top of the ladder is still hooked on the edge. The rest snapped off and lies in pieces on the ground below.",
			"Somebody knocked it over. Somebody with big teeth. It needs a new ladder."])
		return
	if not await ask("Set Crumb's ladder against the ledge?"):
		return
	GameState.set_flag("well_ladder_set")
	GameState.remove_item("well_ladder")
	Sfx.play("item")
	await say(["You lower the new ladder over the edge and wedge it tight. The bottom of the great chamber is in reach."])
	await GameState.main.reload_map()


## The broken ladder, lying where it fell on floor 4 below the ledge.
func _fallen_ladder_scene() -> Node3D:
	var root := Node3D.new()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#7a5232")
	var Cave = load("res://scripts/gfx/well_cave.gd")
	root.add_child(Cave.ladder(Vector3(-0.55, -0.36, 0.75), Vector3(0.45, -0.32, 1.55), Vector3(0.62, 0, -0.78), wood))
	var stub: Node3D = Cave.ladder(Vector3(0.3, -0.38, 0.55), Vector3(0.1, -0.05, 0.25), Vector3(1, 0, 0), wood)
	stub.scale = Vector3(0.9, 1, 0.9)
	root.add_child(stub)
	return root


## Dale's rowboat at the foot of the stairs down his workroom's front cliff (interior_maps.gd well_dale): the stream the
## spring woke carries it out of the well to the sea, where it runs aground on the Temple of Tides' isle (the reef's south
## beach, BOAT_LANDING). It's wrecked there for good (well_boat_wrecked), and a beachcomber points it out. Dale has
## more than one: there's always another tied up at the foot of the stairs.
const BEACHCOMBER := "Beachcomber Tully"
const BEACHCOMBER_LOOK := {"skin": "#c8946a", "hair": "#e8c890", "shirt": "#f0e6c8", "pants": "#4a8aa8", "hat": "#e0c070", "outfit": "coat"}
## where you come ashore on the reef: beside the wreck (route_maps.gd reef "boat_wreck")
const BOAT_LANDING := Vector2i(68, 24)


func _well_boat(_world) -> void:
	if not await ask("Dale's little rowboat, bobbing on the stream. Climb in and let the water take you to the Temple of Tides?", "", "Push off", "Stay"):
		return
	# (the wreck is on the beach when you get there: on_map_enter plays the crash)
	if GameState.flag("well_boat_wrecked"):
		GameState.set_flag("well_boat_wrecked_again")
	GameState.set_flag("well_boat_wrecked")
	GameState.set_flag("well_boat_landing")
	Sfx.play("step_water")
	GameState.main.goto_map("reef", BOAT_LANDING, Vector2i(1, 0), 1.2)


## Arriving by Dale's rowboat: the crunch of it running aground, and the beachcomber right there to say so.
func _boat_crash(world) -> void:
	GameState.set_flag("well_boat_landing", false)
	Sfx.play("smash")
	await world.get_tree().create_timer(0.5).timeout
	if GameState.flag("well_boat_wrecked_again") and GameState.flag("met_beachcomber"):
		await say(["...You crashed another boat.", "Into the same boat. Where are you even getting these?"], BEACHCOMBER)
		return
	GameState.set_flag("met_beachcomber")
	await say(["...You crashed your boat.",
		"Right into my beach. I was sitting right there. I had a whole morning planned.",
		"If it's the temple you're after, take the trail up through the bushes. Try not to crash into that."], BEACHCOMBER)


## A little wooden rowboat (the PSX pack's, voxel_manifest "boat_dark"): floating broadside on Dale's channel, `water`
## over its tile, its stern against the step at the stairs' foot (west of it; nothing of it on that step, which the
## footprint of a blocking scene would close), or wrecked, heeled over nose-first in
## the sand with split planks beside it.
func rowboat_scene(wrecked: bool, water := 0.0) -> Node3D:
	var root := Node3D.new()
	var VA = load("res://scripts/gfx/voxel_assets.gd")
	var mi := MeshInstance3D.new()
	mi.mesh = VA.mesh("boat_dark")
	var bb: AABB = VA.aabb("boat_dark")
	var s := 2.2 / maxf(0.01, maxf(bb.size.x, bb.size.z))
	mi.scale = Vector3.ONE * s
	# (its length along x: broadside to the camera)
	var turn := PI / 2.0 if bb.size.z > bb.size.x else 0.0
	mi.rotation.y = turn
	mi.position = -(Vector3(bb.get_center().x, bb.position.y, bb.get_center().z) * s).rotated(Vector3.UP, turn)
	var hull := Node3D.new()
	hull.add_child(mi)
	root.add_child(hull)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#8a5c38")
	wood.roughness = 0.9
	if not wrecked:
		# (riding on the channel, as the harbour's rowboats do (world.gd BOAT_DEPTH): her hull's bottom just over the water's
		# surface, with floorboards closing her open inside, so the water's sheet never shows in her)
		hull.position = Vector3(0.62, water + 0.03, 0.0)
		mi.add_child(_rowboat_sole(mi.mesh, bb))
		return root
	# run aground: half up the sand, heeled over and nose-down
	hull.position = Vector3(0.1, -0.12, 0.3)
	hull.rotation = Vector3(0.12, 0.3, 0.42)
	for k in 2:
		var bit := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.9 - k * 0.3, 0.04, 0.16)
		bit.mesh = bm
		bit.material_override = wood
		bit.position = Vector3(-1.3 + k * 0.35, 0.02, -0.25 + k * 0.5)
		bit.rotation.y = 0.6 - k * 1.1
		root.add_child(bit)
	return root


## A rowboat's floor, just above her hull's bottom: the pack's model winds the hull's bottom outward only, so looking
## down into her you see straight through to the water she floats on (the user's 2026-11-28 report). A plate across the
## hull's own bottom rim closes it; it is built in the hull's model space, a child of its mesh, so it takes its scale and
## the turn that lays the boat broadside.
func _rowboat_sole(mesh: Mesh, bb: AABB) -> MeshInstance3D:
	var plate := MeshInstance3D.new()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#6d452a")
	wood.roughness = 0.95
	# (drawn from either side: the inside of a hull is seen from above, its underside from a low camera)
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	plate.material_override = wood
	if mesh.get_surface_count() == 0:
		return plate
	# the hull's bottom rim: the vertices at its lowest, by corner of the model's own grid
	var rim := {}
	var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for v in verts:
		if v.y <= bb.position.y + 0.02:
			rim[Vector2(snappedf(v.x, 0.01), snappedf(v.z, 0.01))] = true
	var pts: Array = rim.keys()
	if pts.size() < 3:
		return plate
	var mid := Vector2.ZERO
	for p: Vector2 in pts:
		mid += p
	mid /= float(pts.size())
	# (a fan around the rim, from its middle out: the hull's outline runs one way round it)
	pts.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return atan2(a.y - mid.y, a.x - mid.x) < atan2(b.y - mid.y, b.x - mid.x))
	var y: float = bb.position.y + 0.03
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size():
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		for p: Vector3 in [Vector3(mid.x, y, mid.y), Vector3(a.x, y, a.y), Vector3(b.x, y, b.y)]:
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
	plate.mesh = st.commit()
	return plate


## The locked door off the great chamber (map "locked_doors"): Nub's key opens it, for good.
func _well_door() -> bool:
	if GameState.item_count("well_key") == 0:
		await say(["A door of planks lashed with rope, with an iron keyhole. It's locked.",
			"(From the other side:) Go away! The third strongest beaver is napping!"])
		return false
	await say(["You fit Nub's key in the lock. It turns with a crunch, and the planks swing aside."])
	GameState.set_flag("well_door_open")
	GameState.remove_item("well_key")
	return true


## Dale, at the bottom of the well. He hid there on purpose; his big sister Rosa hired the beavers to keep people away,
## and sold the town water while its spring was dammed. He never asked, and owns that. In one talk he casts
## a spell that wakes the spring the beavers dammed: the dry ravines under the bridges run again, a waterfall pours
## down the rock behind his bridge and the town's well fills (well_restored; well_cave.gd _ravines). That is his
## demonstration. Then he senses the gift in you, explains what it is (most people can hold a stone and feel nothing;
## a gifted few stir a trace barehanded, and a stone turns that trace into a real spell), and sends you to the Temple
## of Tides for a stone, having none of his own to spare. He lowers the bridge to a chest with his old Wellspring
## Pendant (water attacks +25%), and asks you to tell nobody he's there.
func _dale(_world, n: Dictionary) -> void:
	var nm := "Dale"
	if GameState.flag("well_restored"):
		if GameState.flag("river_restored"):
			await say(["The lake's full. I can hear it from down here. ...Is Rosa all right?",
				"I should go up and see her. Not yet. Soon. I might take her a boat."], nm)
		elif GameState.learned_spell("torrent") and GameState.has_spell_stone("torrent"):
			await say(["Listen to that. Water, all the way up the shaft. And now you've got Torrent too. The river north is waiting for it.",
				"Thank you for keeping quiet about me."], nm)
		else:
			await say(["Listen to that. Water, all the way up the shaft. Thank you. And thank you for keeping quiet.",
				"My old teachers have the stone that channels the gift, and the words for Torrent. Look for the panel in the drained chamber of the Temple of Tides.",
				"Take the steps by the chest down to the water. It runs all the way out to the temple's isle, and my old rowboat's tied up there."], nm)
		return
	if not GameState.flag("dale_met"):
		GameState.set_flag("dale_met")
		await say(["Velvet let you through? Then you didn't hurt my beavers. Much.",
			"Well. Rosa's beavers. She pays them. I just mend their tails.",
			"I'm Dale. Rosa's my big sister. I expect she told you nobody lives down here.",
			"People used to come asking me to do things with water. Bigger and bigger things. I couldn't seem to say no.",
			"So I came down here three summers ago, and Rosa stood at the top and said no for me.",
			"...You've come from town. What's a cup of water going for up there?"], nm)
		await say(["You tell him. Two gold."])
		await say(["...Two gold.",
			"She said the dam was so nobody would have a reason to come down here. And nobody did.",
			"I never asked what everyone upstairs was drinking. It was so quiet. I think I didn't want to know."], nm)
		await say(["The town ran dry once before, when we were small. A man sold water off a wagon, and we could stretch to one cup a day.",
			"She'd take a sip and pass it to me. I was grown before I worked out she never swallowed.",
			"When the rain came back, she folded the water man's bills into boats, and we raced them down the gutter.",
			"She swore we'd never be thirsty again. She meant us. She stopped counting anybody else."], nm)
	await say(["So the town's thirsty. The beavers built their dam right where the spring comes up, and it's been sulking under there ever since.",
		"It doesn't need breaking. It needs asking. Watch."], nm)
	# Dale's spell wakes the spring: the ravines, the waterfall behind his bridge and the town's well all run again
	GameState.set_flag("well_restored")
	GameState.set_flag("dale_heard")
	Sfx.secret_chime()
	await say(["Dale lifts his hands. The air turns cool, and a blue light gathers around him.",
		"Deep below, something groans... then a rush, and a roar.",
		"Water spills over the top of the rock behind the bridge and pours down into the ravine. All through the well, the dry cracks begin to run.",
		"Far above, the water climbs the shaft towards the town."])
	UI.toast("Dustwell's well is flowing again!")
	await say(["There. Asked, not ordered. The beavers' dam is still standing, and the town has its water.",
		"I could have done that any morning for three summers. Don't let me off for that one.",
		"...And there's water in you. I felt the whole well lean towards you when you walked in. You have the gift, don't you?"], nm)
	await say(["I can feel how much of it, too. A trace. Most people can hold a stone all their lives and feel nothing at all. A handful of us can stir a cup without one.",
		"Put a stone in that hand and the cup becomes a spring. The stone doesn't make the magic; it carries it."], nm)
	await say(["I've no stone to give you. Mine's the only one I own. My old teachers kept the temple's, in the Temple of Tides, past Kelpwick.",
		"Go and ask them for one. Show them your trace and they'll know what you are."], nm)
	await say(["There's a panel in the temple's falls chamber, once you've drained it. It needs no key and no strength: only a hand that can ask water to move. You have that much. Reach for it, and the door will open."], nm)
	if not GameState.flag("well_bridge_4"):
		GameState.set_flag("well_bridge_4")
		await say(["Oh, and across that crack there's a chest with my old pendant in it. It makes water hit harder. You'll make better use of it than I do down here."], nm)
		await say(["Dale hums a few notes. Across the crack, the rope bridge lifts itself and settles into place."])
	await say(["The river north needs a whole spring, not a cup. That's Torrent, and my teachers know it. They'll teach you once the stone is in your hand.",
		"The temple hides, past Kelpwick. Ask for Keeper Nerine."], nm)
	await say(["You won't need to walk. The spring's stream runs along the foot of that cliff, out of the well to the sea, and washes up on the temple's isle.",
		"There are steps down to it, by the chest. My old rowboat's tied at the bottom. Let the water take you. It knows the way."], nm)
	await say(["One more thing. Please, tell no one I'm here. Rosa knows. She'll be furious about the water, and she'll keep me secret anyway.",
		"The well was only half her trade. Fill that river and the rest goes too. Go easy on her. She's still my sister."], nm)
	await GameState.main.reload_map()


## Field casting shares the stone requirement with battle and uses the permanent lesson unlock.
func field_cast(world, spell: String, question: String) -> bool:
	# A spell forgotten for battle still works in the field.
	if not SpellDB.has_field_use(spell) or not GameState.learned_spell(spell):
		return false
	if not GameState.has_spell_stone(spell):
		await say(["You need the %s to cast %s." % [ItemDB.spell_stone_name(spell), SpellDB.spell_name(spell)]])
		return false
	if not await ask(question):
		return false
	Sfx.secret_chime()
	return true


## Field water magic targets (docs/dustwell-implementation-plan.md step 4): a map tags the tile with an anchor of
## this name, and the target stands there until its flag is set. spell: what moves the water there (a stronger
## spell of the list works too); weaker: what a hero who knows only a lesser water spell is told; reload: the map
## changes state once it's done (the river channel fills), so it's loaded again. trace: without a stone, a gifted hand
## can still stir enough water to work it (the temple's panel is the story's proof of the gift). The Dustwell Well's
## spring runs again at the end of Dale's lesson instead (_dale).
const WATER_TARGETS := {
	"water_panel": {"spell": ["water", "torrent"], "trace": true, "flag": "water_mages_found", "kind": "panel", "reload": true,
		"look": ["A smooth stone panel set into the wall, carved with waves. There's no handle, no keyhole. It's dry to the touch."],
		"ask": "Reach for the water, the way Dale showed you?",
		"trace_note": ["Nothing at first... then a bead of water runs down the carving, and another, thin as a thread."],
		"done": ["The trickle finds the grooves and presses the hidden catch. The panel sinks into the wall with a long sigh."]},
	"river_lip": {"spell": ["torrent"], "weaker": ["water"], "flag": "river_restored", "kind": "mark", "reload": true,
		"look": ["A shelf of bare rock over the lake's south tip, dry as the cracked bed below it."],
		"weak": ["You could coax a trickle over the rock with Water, but never a whole river.", "This needs something far stronger."],
		"ask": "Cast Torrent from the ledge and call the river back?",
		"done": ["The lake fills, and the river runs east again! Captain Reed can take you across to the road north."]},
}


## The water targets a map tags (WATER_TARGETS), until each is done.
func _water_targets(map: Dictionary) -> Array:
	var out := []
	var anchors: Dictionary = map.get("anchors", {})
	for key in WATER_TARGETS:
		var t: Dictionary = WATER_TARGETS[key]
		if anchors.has(key) and not GameState.flag(String(t["flag"])):
			# (a panel set in a stone doorway is the door's own carving, flush in the wall: nothing stands out from it)
			var flush: bool = map.get("stone_doors", {}).has(anchors[key])
			out.append({"kind": "story", "id": "water_target", "target": key, "name": "", "pos": anchors[key],
				"scene": Node3D.new() if flush else _water_target_scene(String(t["kind"])), "still": true, "facing": Vector2i.DOWN,
				"blocking": true, "story": key == "river_lip",
				# (a bare rock shelf draws nothing under its mark: you walk onto the square it marks, so its mark floats
				# clear above the hero's head)
				"mark_height": 2.6 if String(t["kind"]) == "mark" else 1.8,
				"walk_over": String(t["kind"]) == "mark"})
	return out


## Facing a water target: a look at it, or a water spell cast to move the water there.
func _water_target(world, n: Dictionary) -> void:
	var key := String(n.get("target", ""))
	if not WATER_TARGETS.has(key):
		return
	var t: Dictionary = WATER_TARGETS[key]
	if GameState.flag(String(t["flag"])):
		return
	if key == "river_lip" and not GameState.flag("well_restored"):
		await say(["The channel's dry all the way down. There has to be water at the source first."])
		return
	var spells: Array = (t["spell"] as Array).filter(func(sp): return GameState.learned_spell(String(sp)))
	var castable := spells.filter(func(sp): return GameState.has_spell_stone(String(sp)))
	# (the temple's panel only needs the gift, not a stone: a trace is enough to work its catch)
	if bool(t.get("trace", false)) and GameState.flag("well_restored") and castable.is_empty():
		await say(t["look"])
		if not await ask(String(t["ask"])):
			return
		Sfx.secret_chime()
		await say(t["trace_note"])
		GameState.set_flag(String(t["flag"]))
		world.remove_npc(n)
		await say(t["done"])
		if t.get("reload", false):
			await GameState.main.reload_map()
		return
	if spells.is_empty():
		var lesser: Array = (t.get("weaker", []) as Array).filter(func(sp): return GameState.learned_spell(String(sp)))
		await say(t["weak"] if not lesser.is_empty() else t["look"])
		return
	await say(t["look"])
	var spell := String(spells.front() if castable.is_empty() else castable.back())
	if not await field_cast(world, spell, String(t["ask"])):
		return
	var film := {}
	if key == "river_lip":
		film = await _lake_fill_scene(world, n)
	GameState.set_flag(String(t["flag"]))
	world.remove_npc(n)
	# (the film leaves the lake standing full, so it's still there to be seen while this is said; the reload behind it
	# builds the map's own water)
	await say(t["done"])
	if t.get("reload", false):
		await GameState.main.reload_map()
	# (the rebuilt map brings its own lake and takes the film's stand-in with it; if nothing was queued after all, put
	# the view back and take the stand-in away)
	if not film.is_empty() and not GameState.main.map_change_pending():
		_lake_fill_end(world, film)


## A water target's look: a carved wall panel, or a bare rock shelf (which needs nothing drawn under its marker).
func _water_target_scene(kind: String) -> Node3D:
	var root := Node3D.new()
	if kind != "panel":
		return root
	var painter = load("res://scripts/story/prison_stage.gd").new()
	match kind:
		"panel":
			painter.box(root, Vector3(-0.44, 0.70, 0), Vector3(0.14, 1.3, 0.90), "6a8a96")
			for k in 3:
				painter.box(root, Vector3(-0.36, 0.35 + k * 0.38, 0), Vector3(0.04, 0.06, 0.7), "3f7fa8")
	painter.free()
	return root


## A camera standing at `eye` and framed on `focus`.
static func _eye_shot(eye: Vector3, focus: Vector3) -> Transform3D:
	var dir := focus - eye
	return Transform3D(Basis.looking_at(dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD), eye)


## Where a film's camera is `t` seconds in, from its takes ([start, end, from, to, fov from, fov to] in order, the
## transforms where the take starts and ends): one slow eased move within each take, and a plain cut to the next.
static func _take_at(takes: Array, t: float) -> Dictionary:
	var take: Array = takes[0]
	for k: Array in takes:
		if t >= float(k[0]):
			take = k
	var w := smoothstep(float(take[0]), float(take[1]), t)
	return {"transform": (take[2] as Transform3D).interpolate_with(take[3] as Transform3D, w), "fov": lerpf(float(take[4]), float(take[5]), w)}


## Torrent at the lake's rock shelf (WATER_TARGETS "river_lip"): the hero holds the Water Stone up in both hands and
## it glows. Four long takes, each one slow simple move, cut together: low under the stone against the sky; across the
## bowl as the water bursts over the shelf's edge and spreads; down on the water as it lifts the riverboat, side on;
## and high over the lake standing full, out to the far mesas (the open country round the map is the map's own,
## world.gd _build_far_land, so nothing is put up for the film). It ends with the lake still there: _lake_fill_end
## gives the camera back and the map's own water replaces the stand-in behind the next line, so the lake never drains
## in between.
func _lake_fill_scene(world, n: Dictionary) -> Dictionary:
	var hero: Node3D = world.player
	var Person = preload("res://scripts/gfx/voxel_person.gd")
	if n.has("story_mark") and is_instance_valid(n["story_mark"]):
		n["story_mark"].visible = false
	var spring: Vector2i = n["pos"]
	# which way the shelf opens: the low ground the water pours over (the bowl, north of the shelf)
	var out := Vector2i.ZERO
	var bed := Elev.surface(world.map, spring)
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if Elev.surface(world.map, spring + d) < bed:
			bed = Elev.surface(world.map, spring + d)
			out = d
	if out == Vector2i.ZERO:
		out = Vector2i.UP
	var toward := Vector2i(signi(spring.x - world.player_pos.x), signi(spring.y - world.player_pos.y))
	if toward == Vector2i.ZERO:
		# (standing on the shelf's own square: face the drop the water pours over)
		toward = out
	if toward != Vector2i.ZERO and (toward.x == 0 or toward.y == 0):
		world.facing = toward
		Person.face(hero, toward, true)
	# both hands up together in front (the rod's grip, without the rod), the stone between them
	Person.set_ready(hero, "rod")
	Person.show_weapon(hero, false)
	var sk: Skeleton3D = hero.get_meta("skeleton")
	var hands := [sk.find_bone("l_hand"), sk.find_bone("r_hand")]
	var stone := _glowing_stone()
	world.add_child(stone)
	var gem: MeshInstance3D = stone.get_node("Gem")
	var light: OmniLight3D = stone.get_node("Light")
	var gem_mat: StandardMaterial3D = gem.material_override
	var lip: Vector3 = world.tile_pos(spring)
	# The lake the map builds once it fills: its bed stands a level above the dry channel's floor (route_maps.gd
	# dustwell_channel "height_states") and its water Shoreline.WATER_Y under that level, as every lake is drawn, so the
	# film ends on exactly the surface the reloaded map has.
	var full_y := bed + 1.0 + Shoreline.WATER_Y
	var lake_y := bed - 0.25
	# Nothing living is left in the bowl as it fills: every wild in the basin and on its rims is taken away as the spell
	# takes hold, so none of them is left standing in the water or on the shore the closing shot looks across (the map
	# built again afterwards brings them back, the lake now keeping them off its bed).
	for w: Dictionary in world.wilds.duplicate():
		if is_instance_valid(w.get("node")) and Vector2(w["pos"] - spring).length() <= 16.0:
			world._remove_wild(w)
	# the lake coming up over the bed: the map's own water on one sheet across the bowl, so it has the shore's colour
	# and foam line (it shows only where it stands above the dry ground, the rest of it under the rock)
	var lake := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(float(world.map["w"]), float(world.map["h"]))
	plane.subdivide_width = 24
	plane.subdivide_depth = 24
	lake.mesh = plane
	# (deeper than the sheet over its dry bed would read on its own, so it's the same blue as the lake that replaces it)
	var lake_mat: ShaderMaterial = world.water_sheet_mat()
	lake_mat.set_shader_parameter("absorption_strength", 2.2)
	lake.material_override = lake_mat
	lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lake.position = Vector3(world.map["w"] / 2.0, lake_y, world.map["h"] / 2.0)
	world.add_child(lake)
	# the water bursting over the shelf's edge: a curtain down its face in the map's own water, so it has the same
	# falling stream lines as every waterfall in the terrain
	var fall := MeshInstance3D.new()
	var curtain := QuadMesh.new()
	# (the width of the shelf's face, so it reads as the water breaking over the whole edge)
	curtain.size = Vector2(2.4, 1.0)
	fall.mesh = curtain
	# (its face outward, over the drop: the water shader's depth read needs the sheet's own normal pointing at the view;
	# and whitewater, not the clear blue of standing water)
	fall.rotation.y = atan2(float(out.x), float(out.y))
	var fall_mat: ShaderMaterial = world.water_sheet_mat()
	fall_mat.set_shader_parameter("opacity", 1.0)
	fall_mat.set_shader_parameter("absorption_strength", 3.0)
	fall_mat.set_shader_parameter("froth", 0.9)
	fall.material_override = fall_mat
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fall.visible = false
	world.add_child(fall)
	# the boats moored here, lifted with the water as it reaches them (Story._build_boats keeps them)
	var boats := []
	for holder: Node3D in world.boat_nodes:
		if is_instance_valid(holder):
			boats.append([holder, holder.position.y, holder.rotation])
	var saved_cam: Transform3D = world.cam.transform
	var saved_free: bool = world.cam_free
	var saved_fov: float = world.cam.fov
	world.cam_free = true
	var t := 0.0
	var chimed := false
	var poured := false
	var righted := -1.0
	var surface := lake_y
	var length := 14.0
	while t < length and is_instance_valid(world) and is_instance_valid(hero):
		await world.get_tree().process_frame
		t += world.get_process_delta_time()
		var grip := Vector3.ZERO
		for i in hands:
			grip += (sk.global_transform * sk.get_bone_global_pose(i)).origin / 2.0
		stone.global_position = grip + Vector3(0, 0.1, 0)
		# the stone glows up over the first two seconds, then pulses while the water comes
		var glow := smoothstep(0.3, 2.0, t) * (1.0 + 0.25 * sin(t * 6.0))
		gem.scale = Vector3.ONE * lerpf(0.4, 1.0, smoothstep(0.0, 0.6, t))
		gem_mat.emission_energy_multiplier = 0.4 + 3.2 * glow
		light.light_energy = 3.0 * glow
		if t >= 1.8 and not chimed:
			chimed = true
			Sfx.play("heal")
		if t >= 3.9 and not poured:
			poured = true
			fall.visible = true
			Sfx.play("step_water")
		# the lake rising over the bed, and the fall shortening as it comes up under it
		surface = lerpf(lake_y, full_y, smoothstep(5.0, 10.6, t))
		lake.position.y = surface
		# (a clear film over the sand at first, deepening to the lake's blue as the water comes up)
		lake_mat.set_shader_parameter("absorption_strength", lerpf(0.7, 2.6, smoothstep(5.0, 10.6, t)))
		var top := lip.y - 0.02
		# (its foot a little into the ground, so it doesn't end on a line in the air)
		var bottom := maxf(surface, bed) - 0.06
		fall.scale.y = maxf(0.05, top - bottom)
		# (just off the shelf's face, not inside it: the rock's edge is the tile's boundary)
		fall.position = Vector3(lip.x + out.x * 0.72, (top + bottom) / 2.0, lip.z + out.y * 0.72)
		# the riverboat lifting off the mud as the water reaches her, coming upright as it deepens, then rocking on it
		for b in boats:
			var holder: Node3D = b[0]
			if not is_instance_valid(holder):
				continue
			var dry: float = b[1]
			var afloat := surface > dry
			var rest: Vector3 = b[2]
			var up := smoothstep(dry + 0.32, dry + 0.82, surface)
			if up >= 1.0 and righted < 0.0:
				righted = t
			# (she swings a little past upright and settles)
			var sway := 0.0 if righted < 0.0 else 0.06 * sin((t - righted) * 3.4) * exp(-(t - righted) * 1.1)
			holder.position.y = maxf(dry, surface) + (0.03 * sin(t * 1.6 + rest.y) if afloat else 0.0)
			holder.rotation.x = lerpf(rest.x, 0.014 * sin(t * 1.15 + rest.y), up)
			holder.rotation.y = rest.y - world.BEACHED_SKEW * up
			holder.rotation.z = rest.z * (1.0 - up) + sway
		# the film, in four long takes
		var fwd := Vector3(world.facing.x, 0.0, world.facing.y)
		var side := Vector3(-fwd.z, 0.0, fwd.x)
		var held: Vector3 = hero.global_position + fwd * 0.35 + Vector3(0, 1.05, 0)
		var boat := Vector3(lip.x + 8.5, bed, lip.z - 8.0)
		for b in boats:
			if is_instance_valid(b[0]):
				boat = (b[0] as Node3D).global_position
				break
		var water := maxf(surface, bed)
		var takes := [
			# low in front of the hero, out over the drop, looking up past the stone at the sky: easing in as it lights
			[0.0, 3.6, _eye_shot(held + fwd * 4.4 + side * 1.9 + Vector3(0, -0.95, 0), held + Vector3(0, -0.3, 0)),
				_eye_shot(held + fwd * 3.5 + side * 1.1 + Vector3(0, -0.8, 0), held + Vector3(0, -0.15, 0)), 40.0, 35.0],
			# from across the bowl, high on its far side: the hero small on the shelf, the water bursting over its edge
			# and spreading over the bed, the desert running on behind; drifting slowly east
			[3.6, 7.6, _eye_shot(Vector3(lip.x - 7.5, bed + 4.3, lip.z - 10.5), Vector3(lip.x + 0.5, bed + 1.9, lip.z - 0.5)),
				_eye_shot(Vector3(lip.x - 5.0, bed + 3.9, lip.z - 11.2), Vector3(lip.x + 1.0, bed + 1.8, lip.z - 0.5)), 46.0, 46.0],
			# down on the water north of the riverboat, riding up with it as it lifts her off the bed, her side to us
			[7.6, 10.8, _eye_shot(Vector3(boat.x - 3.0, water + 0.45, boat.z - 6.0), Vector3(boat.x - 0.3, water + 0.9, boat.z)),
				_eye_shot(Vector3(boat.x + 0.2, water + 0.7, boat.z - 5.4), Vector3(boat.x + 0.3, water + 1.0, boat.z)), 44.0, 44.0],
			# and high over the lake's south-west shore, looking out across it standing full to the mesas; rising
			[10.8, 14.0, _eye_shot(Vector3(lip.x - 9.0, full_y + 6.5, lip.z + 1.0), Vector3(lip.x + 4.0, full_y + 0.5, lip.z - 11.0)),
				_eye_shot(Vector3(lip.x - 10.5, full_y + 9.0, lip.z + 3.0), Vector3(lip.x + 4.5, full_y + 0.2, lip.z - 11.5)), 50.0, 52.0],
		]
		var lens := _take_at(takes, t)
		world.cam.transform = lens["transform"]
		world.cam.fov = lens["fov"]
	Sfx.secret_chime()
	await say(["The Water Stone blazes in your hands. Deep under the rock something answers, and water bursts over the shelf's edge and keeps coming."])
	Person.set_ready(hero, "")
	Person.show_weapon(hero, true)
	return {"cam": saved_cam, "free": saved_free, "fov": saved_fov, "nodes": [stone, lake, fall], "boats": boats}


## After the lake film: the camera back where it was, and the stand-in water and the lifted boats taken away. Skipped
## when the map is about to be rebuilt, since the reload takes the stand-in with it and puts its own lake in its place.
func _lake_fill_end(world, film: Dictionary) -> void:
	if not is_instance_valid(world):
		return
	for node in film.get("nodes", []):
		if is_instance_valid(node):
			node.queue_free()
	for b in film.get("boats", []):
		if is_instance_valid(b[0]):
			(b[0] as Node3D).position.y = float(b[1])
			(b[0] as Node3D).rotation = b[2]
	if is_instance_valid(world.cam):
		world.cam.transform = film["cam"]
		world.cam.fov = float(film["fov"])
	world.cam_free = film["free"]


## The temple's Water Stone, held up to call the lake back.
func _glowing_stone() -> Node3D:
	var root := Node3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.1
	mesh.height = 0.2
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#5fc4ff")
	mat.emission_enabled = true
	mat.emission = Color("#58c0ff")
	mat.emission_energy_multiplier = 0.4
	mat.roughness = 0.2
	var gem := MeshInstance3D.new()
	gem.name = "Gem"
	gem.mesh = mesh
	gem.material_override = mat
	gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(gem)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color("#7fd0ff")
	light.omni_range = 3.5
	light.light_energy = 0.0
	root.add_child(light)
	return root


## A beaver dam across a gap: a heap of chewed logs and mud.
func _chest(n: Dictionary) -> void:
	if n.get("hidden_until", "") != "" and not GameState.flag(n["hidden_until"]):
		return
	if GameState.flag(n["chest"]):
		await say(["The chest is empty."])
		return
	GameState.set_flag(n["chest"])
	Sfx.play("item")  # as the lid swings, not after it lands
	await TempleProps.open_chest(n["node"])
	GameState.receive_item(n["item"])
	var item_name := ItemDB.item_name(n["item"])
	var article := "some" if item_name.ends_with("s") else ("an" if item_name.left(1).to_upper() in "AEIOU" else "a")
	await say(["You opened the chest. Inside: %s %s!" % [article, item_name]])
	if n["item"] == "wellspring_pendant":
		await say(["A drop of blue glass on a cord. It's cool in your hand, and it hums, very faintly, like water a long way off.",
			"Wear it from your bag, and your water attacks hit harder."])


## Keeper Pell, outside the Temple of Tides: how its halls drain, and what prowls them.
func _tide_keeper() -> void:
	var nm := "Keeper Pell"
	if GameState.flag("guardian_water"):
		await say(["The sea's calm again, and the winds off the desert with it. You did that.",
			"The temple's halls will keep. Come back whenever you like."], nm)
		return
	GameState.set_flag("met_tide_keeper")
	if GameState.flag("tides_maze_solved"):
		await say(["The great hall's drained! The way down to the stone door is open.",
			"Read the tablet past it. The stones' song is the only thing the guardian heeds, and it opens the last door too."], nm)
		return
	await say(["You came over the falls? Then you've a keen eye for old waterworks. You'll need it in there.",
		"The Temple of Tides floods its own great hall. The guardian's chamber lies at the bottom, under the water.",
		"The old priests lowered it from two chambers off the hall, with levers that shift the falling water. Set them right and it drains."], nm)
	await say(["Mind those chambers, though. Strong water beasts swim there, and you'll see them coming.",
		"An air beast on the side that faces them helps. And the priests left treasure lying about. Keep an eye out."], nm)


## After Zephyrax is won over: the wind it has been holding back goes out of the temple and scours the dune below.
func _air_release() -> void:
	GameState.set_flag("air_released")
	Sfx.play("wind")
	await say(["Zephyrax beats its wings once, and the summit's air goes out of the temple like a held breath let go.",
		"Below the pyramid the dunes flatten as if a hand had smoothed them. Something dark and straight lies bare in the scoured sand, running north."])
	UI.toast("The released wind scours the dune below!")


# ================================================================ temple guardians
## The singing stones and the tablet in a temple's room (or Gravenmoor's crypt), on its anchors stone_0 .. stone_3 and
## tablet. Each stone is one flute button (left, right, A, B, in their flute-game colours); the tablet sings the order
## (Places.song_tablet), and striking them in it teaches the temple's song (Places.song_stone).
const STONE_GLYPHS := ["<", ">", "A", "B"]
const STONE_COLORS := [Color("#e8603a"), Color("#3f8fe0"), Color("#c8384e"), Color("#d89a28")]


func temple_objects(map: Dictionary) -> Array:
	var tk := WorldDB.temple_for_room(String(map.get("room_key", "")))
	if tk == "" or not _has_anchor(map, "tablet"):
		return []
	var lit: bool = GameState.flag("stones_" + tk)
	var out := []
	for i in 4:
		if not _has_anchor(map, "stone_%d" % i):
			continue
		var stone := _stone_node(i, lit)
		out.append({"kind": "story", "id": "song_stone", "name": "", "temple": tk, "stone": i, "pos": _at(map, "stone_%d" % i, Vector2i.ZERO),
			"scene": stone[0], "glow": stone[1], "light": stone[2], "facing": Vector2i(0, 1)})
	var glow := Color(String(WorldDB.TEMPLES[tk]["glow"]))
	out.append({"kind": "story", "id": "song_tablet", "name": "", "temple": tk, "pos": _at(map, "tablet", Vector2i.ZERO),
		"scene": _tablet_node(glow), "facing": Vector2i(0, 1)})
	return out


## A rune stone: a six-sided pillar on a plinth with a crystal on top in its button's colour, the button's glyph
## floating over it, and a light that wakes when it sings. Returns [node, crystal material, light].
func _stone_node(i: int, lit: bool) -> Array:
	var root := Node3D.new()
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color("#5c6270")
	stone.roughness = 1.0
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.62, 0.22, 0.62)
	base.mesh = bm
	base.material_override = stone
	base.position.y = 0.11
	root.add_child(base)
	var pillar := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.15
	cm.bottom_radius = 0.24
	cm.height = 1.2
	cm.radial_segments = 6
	pillar.mesh = cm
	pillar.material_override = stone
	pillar.position.y = 0.82
	root.add_child(pillar)
	var c: Color = STONE_COLORS[i]
	var gem := StandardMaterial3D.new()
	gem.albedo_color = c
	gem.emission_enabled = true
	gem.emission = c
	gem.emission_energy_multiplier = 1.4 if lit else 0.25
	var crystal := MeshInstance3D.new()
	var pm := SphereMesh.new()
	pm.radius = 0.19
	pm.height = 0.5
	pm.radial_segments = 6
	pm.rings = 3
	crystal.mesh = pm
	crystal.material_override = gem
	crystal.position.y = 1.62
	root.add_child(crystal)
	var glyph := Label3D.new()
	glyph.text = STONE_GLYPHS[i]
	glyph.font = UIKit.font_body()
	glyph.font_size = 56
	glyph.outline_size = 12
	glyph.modulate = c.lightened(0.25)
	glyph.pixel_size = 0.008
	glyph.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glyph.position.y = 2.1
	root.add_child(glyph)
	var light := OmniLight3D.new()
	light.light_color = c
	light.omni_range = 3.0
	light.light_energy = 0.6 if lit else 0.0
	light.position.y = 1.7
	root.add_child(light)
	return [root, gem, light]


## The tablet that sings the stones' order: a slanted slab carved with glowing lines.
func _tablet_node(glow: Color) -> Node3D:
	var root := Node3D.new()
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color("#8a8478")
	stone.roughness = 1.0
	var slab := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.95, 0.75, 0.14)
	slab.mesh = bm
	slab.material_override = stone
	slab.position = Vector3(0, 0.62, 0)
	slab.rotation.x = -0.45
	root.add_child(slab)
	var foot := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.7, 0.3, 0.4)
	foot.mesh = fm
	foot.material_override = stone
	foot.position.y = 0.15
	root.add_child(foot)
	var lines := StandardMaterial3D.new()
	lines.albedo_color = glow
	lines.emission_enabled = true
	lines.emission = glow
	lines.emission_energy_multiplier = 1.6
	for k in 4:
		var l := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.12, 0.08, 0.02)
		l.mesh = lm
		l.material_override = lines
		l.position = Vector3(-0.3 + k * 0.2, 0.08 * sin(k * 1.7), 0.075)
		slab.add_child(l)
	var note := Label3D.new()
	note.font = UIKit.font_body()
	note.text = "♪"
	note.font_size = 64
	note.outline_size = 10
	note.modulate = glow
	note.pixel_size = 0.008
	note.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	note.position.y = 1.45
	root.add_child(note)
	return root



## What each guardian says when its song wakes it (it will only befriend the worthy), and once it's been won over
## (it will come to your aid in battle), and when you visit it afterwards ("friend"). %s: the temple's song.
const GUARDIAN_LINES := {
	"water": {"wake": ["Who sings the %s in my temple?", "The sea answers only to the worthy. Show me your strength, and perhaps I will call you friend."],
		"won": ["You fought well, and your song rang true.", "Play it in battle, and I will rise from the tide to come to your aid."],
		"friend": ["Ah, my friend. The tide is calm while you are here.", "Play my song in battle, and I will come."]},
	"air": {"wake": ["The %s... It has been a long time since anyone sang it.", "But I fly only beside the worthy. Show me you can keep up!"],
		"won": ["Ha! You kept up after all.", "Play my song in battle, and I will ride the wind to your side."],
		"friend": ["Back again? Good! The wind gets dull without you.", "Play my song in battle, and I will be there."]},
	"fire": {"wake": ["Who dares wake me with the %s?", "Only the worthy may befriend the flame. Prove yourself, or be scorched!"],
		"won": ["Your fire burns hotter than I thought.", "Play my song in battle, and I will come blazing to your aid."],
		"friend": ["Friend. Sit by the flame a while.", "Play my song in battle, and I will come blazing."]},
	"earth": {"wake": ["The %s... the old ones taught it well.", "Yet I stand only beside the worthy. Show me your roots run deep!"],
		"won": ["Your roots run deep indeed.", "Play my song in battle, and I will shake the ground to come to your aid."],
		"friend": ["My friend returns. The stone remembers your steps.", "Play my song in battle, and I will come."]},
	"ghost": {"wake": ["Who stirs the dead with the %s?", "Only the worthy may befriend a shade. Prove it, if you dare."],
		"won": ["You did not flinch from the dark.", "Play my song in battle, and I will rise from the shadows to aid you."],
		"friend": ["You came back to the dark, friend. Few do.", "Play my song in battle, and I will rise to aid you."]},
}


func _guardian(world, n: Dictionary) -> void:
	var tk: String = n["temple"]
	var t: Dictionary = WorldDB.TEMPLES[tk]
	var race: int = t["guardian"]
	var song: String = t["song"]
	if GameState.flag(n["flag"]):
		# befriended: it stays in its nest and greets you as a friend
		var friend: Array = GUARDIAN_LINES.get(tk, {}).get("friend", [])
		if not friend.is_empty():
			Sfx.play("growl")
			await say(friend, RaceDB.race_name(race))
		return
	if not GameState.knows_song(song):
		await say(["%s, guardian of the %s, sleeps on, curled up in its nest." % [RaceDB.race_name(race), t["name"]],
			"Its eyes stay shut. The song that wakes it is still locked in the singing stones."])
		return
	Sfx.play("growl")
	var talk: Dictionary = GUARDIAN_LINES.get(tk, {})
	await say(["The %s stirs the air, and %s opens its eyes." % [SongDB.song_name(song), RaceDB.race_name(race)]])
	if tk == "air":
		await say(["Above you the summit's air is thin as paper. The dragon's wings beat once, and the dust jumps."])
	if talk.has("wake"):
		var wake: Array = (talk["wake"] as Array).duplicate()
		wake[0] = String(wake[0]) % SongDB.song_name(song)
		await say(wake, RaceDB.race_name(race))
	await say(["It rises to test you! It can't be beaten, only won over: wear it down, then play the %s to it." % SongDB.song_name(song)])
	if GameState.alive_party().is_empty():
		await say(["The guardian closes its eyes again. Your beasts are in no state to fight."])
		return
	var lv: int = t["level"]
	# (the crypt's guardian is a ghost; its helpers are the crypt's own beasts)
	var team := [[race, lv, t.get("ghost", false)]]
	for h in t.get("helpers", []):
		team.append([int(h), lv - 3])
	var foes := build_team(team)
	if foes[0].ghost:
		# a legendary already has a guardian's stats: no ghost's extra strength on top of them
		for k in foes[0].base:
			foes[0].base[k] = snappedf(float(foes[0].base[k]) / Beasts.GHOST_STAT_MULT, 0.1)
		foes[0].heal_full()
	var cfg := {"wild": true, "foes": foes, "guardian": tk, "seed": randi(), "intro": "wild"}
	if tk == "air":
		# fought with the twins along, on the Air Shield, with the summit's room to retry (WP5, WP6)
		AirTemple.decorate_battle(cfg)
	var res: String = await GameState.main.start_battle(cfg)
	if res != "win" or not GameState.summons.has(tk):
		return
	if talk.has("won"):
		await say(talk["won"], RaceDB.race_name(race))
	Sfx.play("levelup")
	await say(["%s is your friend now: a summon!" % RaceDB.race_name(race),
		"In battle, choose Summon and play the %s: %s arrives and strikes every foe at once. Once per battle, for one shield point." % [SongDB.song_name(song), RaceDB.race_name(race)]])
	if tk == "air":
		await _air_release()


# ================================================================ battles
func build_team(spec: Array) -> Array:
	var out := []
	for s in spec:
		var ghost: bool = s.size() > 2 and s[2]
		out.append(Beasts.create(int(s[0]), int(s[1]), ghost))
	return out


## def: name, cls, team [[race, level, ghost?]], defeat, reward, arena, look, guardian
func trainer_battle(def: Dictionary) -> String:
	var foes := build_team(def["team"])
	var nicks: Array = def.get("nicknames", [])
	for i in mini(nicks.size(), foes.size()):
		foes[i].nickname = nicks[i]
	var res: String = await GameState.main.start_battle({"wild": false, "foes": foes, "trainer": def, "arena": def.get("arena", false), "seed": randi()})
	return res


## Bodies of the beasts that live in packs (and only in the high-level areas): herds, flocks and the eels' shoals.
## Everything else roams alone.
const PACK_BODIES := ["quad", "flyer", "serpent"]
## Wild levels at or above this can have packs.
const PACK_MIN_LEVEL := 16
## A beast no stronger than your best one usually roams with more of its own kind (and stands its ground).
const PACK_CHANCE_WEAK := 0.7


## The beasts for one roaming encounter on this map: usually one, sometimes a small pack.
func roll_wild(map: Dictionary) -> Array:
	var enc: Dictionary = map.get("encounter", {})
	if enc.is_empty():
		return []
	var races: Array = enc.get("races", [])
	var lv: Array = enc["lv"]
	var ghost_rate: float = float(enc.get("ghosts", 0.0))
	var first := _roll_wild_race(races)
	var lead = _roll_wild_beast(first, wild_levels(enc, first), ghost_rate)
	var foes := [lead]
	var cap := pack_cap(enc)
	if cap <= 1:
		return foes
	if lead.level <= GameState.best_level() and randf() < PACK_CHANCE_WEAK:
		# safety in numbers: two or three of the same beast
		var n := mini(cap, 3 if GameState.alive_party().size() >= 2 and randf() < 0.4 else 2)
		for i in range(1, n):
			foes.append(_roll_wild_beast(first, wild_levels(enc, first), ghost_rate))
	elif int(lv[0]) >= PACK_MIN_LEVEL and String(lead.genes.get("body", "")) in PACK_BODIES and randf() < 0.3:
		var n2 := mini(cap, 2 if int(lv[0]) < 26 or randf() < 0.5 else 3)
		for i in range(1, n2):
			var mate := first if randf() < 0.7 else _roll_wild_race(races)
			foes.append(_roll_wild_beast(mate, wild_levels(enc, mate), ghost_rate))
	return foes


## A wild race's level range: its own entry in the encounter's "beasts" ({"race", "lv"}) or the area's "lv".
static func wild_levels(enc: Dictionary, race: int) -> Array:
	for e in enc.get("beasts", []):
		if int(e.get("race", -1)) == race and e.has("lv"):
			return e["lv"]
	return enc["lv"]


## The most beasts in one roaming group: alone on the early roads (always on the Coastal Path), pairs from Lv 7, and
## threes only from Lv 16. A road's "pack" sets it outright.
func pack_cap(enc: Dictionary) -> int:
	if enc.has("pack"):
		return int(enc["pack"])
	var lo := int(enc["lv"][0])
	return 1 if lo < 7 else (2 if lo < 16 else 3)


func _roll_wild_race(races: Array) -> int:
	var w := randf()
	if races.is_empty() or w < 0.03:
		return RaceDB.random_race()
	if w < 0.36:
		return int(races[0])
	return int(races[randi_range(0, races.size() - 1)])


func _roll_wild_beast(race: int, lv: Array, ghost_rate: float):
	var level := randi_range(int(lv[0]), int(lv[1]))
	var ghost := randf() < ghost_rate
	if ghost:
		level += 2
	var b := Beasts.create(race, level, ghost)
	b.hp = b.max_hp()
	return b


## A battle with roaming beasts. kind: "sneak" (you caught it off guard), "wild" (face to face) or "ambush" (it caught you).
## The first lone wild beast after Uncle Rafe's lessons always leaves an egg ("sure_egg"); the Codex explains the flute
## in that battle.
func wild_battle(_world, foes: Array, kind: String, extra := {}) -> String:
	if GameState.alive_party().is_empty():
		return "run"
	# (not for older saves that have caught beasts already)
	var sure_egg: bool = _lessons_done() and not GameState.flag("flute_lesson_done") and GameState.caught.size() <= 2 and foes.size() == 1 and not foes[0].ghost
	var cfg := {"wild": true, "foes": foes, "seed": randi(), "intro": kind, "sure_egg": sure_egg,
		"ambush": {"sneak": "player", "ambush": "foe"}.get(kind, "")}
	cfg.merge(extra, true)
	return await GameState.main.start_battle(cfg)


## A random wild battle on the current map (test scenes).
func wild_encounter(world) -> void:
	if GameState.alive_party().is_empty():
		return
	var enc: Dictionary = world.map["encounter"]
	var races: Array = enc.get("races", [])
	var ghost_rate: float = float(enc.get("ghosts", 0.0))
	var n := 1
	var r := randf()
	if r < 0.07 and GameState.party.size() >= 3:
		n = 3
	elif r < 0.25 and GameState.party.size() >= 2:
		n = 2
	var foes := []
	for i in n:
		var race: int
		var w := randf()
		if races.is_empty() or w < 0.03:
			race = RaceDB.random_race()
		elif w < 0.36:
			race = races[0]
		else:
			race = races[randi_range(0, races.size() - 1)]
		var rl := wild_levels(enc, race)
		var level := randi_range(int(rl[0]), int(rl[1]))
		var ghost := randf() < ghost_rate
		if ghost:
			level += 2
		var b := Beasts.create(race, level, ghost)
		b.hp = b.max_hp()
		foes.append(b)
	await GameState.main.start_battle({"wild": true, "foes": foes, "seed": randi()})


## Called by arenas when a crest is won.
func on_crest(speaker: String) -> void:
	var c := GameState.crest_count()
	if c == 3:
		await say(["I've heard from trainers near Copperpick. Soldiers in black armour are patrolling the mountains.",
			"They say their ghost beasts shrug off every element. Be careful out there."], speaker)
	elif c == 6:
		await say(["A traveller told me the Umbral Legion has taken Gravenmoor, east of Riverbend.",
			"Their General is digging beneath the old cathedral. I don't like the sound of that."], speaker)
	elif c == 8:
		await say(["Eight crests! I haven't met a trainer like you in years.",
			"If you're going after the Legion, take the Moor Road east to Gravenmoor."], speaker)


## World conversations explicitly pass their named NPC. Phone/narration callers keep using UI directly.
func say(lines, speaker := "", portrait: Texture2D = null) -> void:
	await UI.say(lines, speaker, portrait, _speaker_node(speaker))


func ask(question: String, speaker := "", yes := "Yes", no := "No") -> bool:
	return await UI.ask(question, speaker, yes, no, _speaker_node(speaker))


func _speaker_node(speaker: String) -> Node3D:
	if speaker == "":
		return null
	if not _dialogue_npc.is_empty():
		var names := [String(_dialogue_npc.get("name", ""))]
		if _dialogue_npc.has("cls"):
			names.append(("%s %s" % [_dialogue_npc["cls"], _dialogue_npc.get("name", "")]).strip_edges())
		match _dialogue_npc.get("kind", ""):
			"keeper":
				names.append_array(Places.keeper_names(_dialogue_npc["building"]))
			"resident":
				names.append("Resident")
		if speaker in names:
			var node: Node3D = _dialogue_npc.get("node", null)
			if is_instance_valid(node) and (node.has_meta("skeleton") or node.has_meta("speech_bounds")):
				return node
			if node is TrainerCell:
				return node.person
	var main = GameState.main
	if not is_instance_valid(main) or not is_instance_valid(main.world):
		return null
	return main.world.speaker_node(speaker)
