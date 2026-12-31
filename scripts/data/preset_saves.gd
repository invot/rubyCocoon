extends RefCounted
## Ready-made journeys for testing on a phone, temporary. Every Android build puts them into free save slots when the
## title first shows (main_title.gd). A slot keeps its "preset" mark until a player's game is saved over it, and is
## rebuilt at each launch, so it always matches the build. They never take a slot that holds a player's save.
## To stop shipping them: delete this file and its use in main_title.gd _title(). What game_state.gd does with a
## "preset" mark is harmless without one.
## On a PC, for checks: --preset_saves=1.

const MapLoader = preload("res://scripts/world/map_loader.gd")
const WorldDB = preload("res://scripts/data/world_db.gd")
const Beasts = preload("res://scripts/core/beasts.gd")
const BuildEdition = preload("res://scripts/core/build_edition.gd")
const Desert = preload("res://scripts/world/scaraba_desert.gd")
const Rubywave = preload("res://scripts/story/rubywave.gd")
const CodexDB = preload("res://scripts/data/codex_db.gd")

## In slot order. "label" shows where a save's date would.
const PRESETS := [
	{"key": "dustwell", "label": "for testing: into Dustwell", "map": "dustwell"},
	{"key": "star", "label": "for testing: star puzzle solved", "map": "route5"},
	{"key": "bellerive", "label": "for testing: into Bellerive", "map": "tidewater"},
]

static var _installed := false


static func wanted() -> bool:
	return OS.has_feature("android") or String(GameState.main._test.get("preset_saves", "")) == "1"


## Once a launch. Leaves GameState as a fresh new game.
static func install() -> void:
	if _installed or not wanted():
		return
	_installed = true
	# (an old single save takes its slot first)
	GameState.has_save()
	var wrote := false
	for preset in PRESETS:
		if not BuildEdition.allows_map(preset["map"]):
			continue
		var slot := _slot_of(preset["key"])
		if slot < 0:
			slot = GameState.first_free_slot()
		if slot < 0:
			continue
		_build(preset["key"])
		GameState.save_game(slot, null, {"preset": preset["key"], "preset_label": preset["label"], "saved_at": 0.0})
		wrote = true
	if wrote:
		GameState.new_game("")


static func _slot_of(key: String) -> int:
	for i in GameState.SLOT_COUNT:
		if String(GameState.slot_info(i).get("preset", "")) == key:
			return i
	return -1


static func _build(key: String) -> void:
	GameState.new_game("")
	_past_the_coastal_path()
	match key:
		"bellerive":
			_at_bellerive()
		"dustwell":
			_past_the_isle()
			_at_dustwell()
		"star":
			_past_the_isle()
			_past_dustwell()
			_at_the_dune_store()


## Cocoon Cove and the Coastal Path's lessons and footbridge: common to all three.
static func _past_the_coastal_path() -> void:
	_flags(["intro_done", "woke_up", "got_egg", "has_starter", "has_journal", "bram_sendoff", "world_map",
		"lesson_attack", "lesson_defend", "lesson_potions", "lesson_sling", "tutorial_done", "has_codex",
		"codex_seen_codex", "builder_asked", "builder_egg", Story._bridge_flag()])


## The first steps into Bellerive: no flute, no rod, Old Hal's egg still to hatch.
static func _at_bellerive() -> void:
	GameState.add_beast(Beasts.create(48, 6))
	GameState.add_egg(Story.BUILDER_EGG)
	GameState.add_item("minor_potion", 2)
	GameState.gold = 450
	GameState.play_time = 1800.0
	_stand("tidewater", MapLoader.load_map("tidewater", GameState.flags)["spawns"]["west"], Vector2i.RIGHT)


## Uncle Rafe, the rod, both water crests and the Temple of Tides.
static func _past_the_isle() -> void:
	_flags(["met_rafe_neighbor", "reed_flute", "flute_lesson_done", "got_rod", "fisher_met", "fish_lesson",
		"ring_rotation_taught", "lesson_summon", "shell_heard", "kelp_heard", "island_peace", "seen_reef",
		"tides_falls_solved", "tides_maze_solved", "tides_song_door", "guardian_water", "called_dad"])
	for topic in CodexDB.TOPICS:
		GameState.set_flag("codex_seen_" + topic)
	for town in ["tidewater", "kelpwick"]:
		GameState.crests.append(WorldDB.ARENAS[town]["crest"])
	for song in ["weaken", "shanty", "coral", "song_tides"]:
		GameState.learn_song(song)
	GameState.summons.append("water")
	for town in ["tidewater", "shellhaven", "kelpwick"]:
		GameState.visit(town)
	for item in ["fishing_rod", "boomerang", "bat"]:
		GameState.add_item(item)


static func _at_dustwell() -> void:
	_party([48, 51, 54, 57, 12], 32)
	_kit("golden_flute", "explorer_hat", "hiking_boots", "calm_lantern")
	_supplies(20, 5, 6000)
	_trainer(5)
	GameState.play_time = 5.0 * 3600.0
	GameState.last_center = "tidewater"
	_stand("dustwell", MapLoader.load_map("dustwell", GameState.flags)["spawns"]["south"], Vector2i.UP)


## The well, Dale's Water and Torrent, and the river back.
static func _past_dustwell() -> void:
	_flags(["missing_trainers", "met_rosa", "well_unlocked", "well_beaver_0", "well_bridge_1", "well_beaver_1", "well_beaver_2",
		"well_door_open", "well_bridge_3", "well_beaver_3", "well_ladder_set", "well_beaver_4", "dale_met",
		"dale_heard", "dale_freed", "well_dam_dale", "well_dam_source", "well_restored", "water_mages_found",
		"torrent_demoed", "river_restored"])
	for i in 5:
		GameState.set_flag("beaver_defeated_%d" % i)
	GameState.visit("dustwell")
	GameState.add_item("water_stone")


## The five plates are down: saved by the phone in the Dune Supply Stop, the store by the star.
static func _at_the_dune_store() -> void:
	_party([48, 51, 54, 57, 18], 52)
	_kit("jade_flute", "sage_hood", "canopy_boots", "wellspring_pendant")
	_supplies(30, 15, 20000)
	_trainer(8)
	for spell in ["water", "torrent"]:
		GameState.learn_spell(spell)
	# (the diamond is out of its chest and paid to the band's debt, then each took a plate)
	_flags([Desert.ENTRY, "continuous_desert", Desert.DIAMOND_CHEST_FLAG, "desert_band_met", "desert_star_seen",
		"band_freed", "rubywave_tickets_promised", Desert.SOLVED])
	GameState.set_flag(Desert.PROGRESS, 2)
	var plates := {}
	for member in 4:
		plates[str(member)] = Rubywave.PRESS_ORDER[member]
	GameState.set_flag(Rubywave.ASSIGNMENTS, plates)
	GameState.play_time = 9.0 * 3600.0
	GameState.last_center = "dustwell"
	var store := MapLoader.interior_of("route5", "apothecary")
	var phone: Vector2i = MapLoader.load_map(store, GameState.flags)["counter_phone"]
	_stand(store, phone + Vector2i.DOWN, Vector2i.UP)


static func _flags(names: Array) -> void:
	for n in names:
		GameState.set_flag(String(n))


## Call after the crests: they open the ring's extra places.
static func _party(races: Array, level: int) -> void:
	GameState.beast_slots = GameState.party_max()
	for race in races:
		GameState.add_beast(Beasts.create(race, level))


static func _kit(flute: String, head: String, feet: String, acc: String) -> void:
	GameState.gear = {"weapon": "bat", "flute": flute, "head": head, "feet": feet, "acc": acc}


static func _supplies(potions: int, mega: int, gold: int) -> void:
	GameState.add_item("potion", potions)
	GameState.add_item("mega_potion", mega)
	GameState.add_item("remedy_herb", 8)
	GameState.add_item("spirit_drop", 7)
	GameState.gold = gold


static func _trainer(level: int) -> void:
	GameState.reach_trainer_level(level)
	GameState.max_shield = GameState.shield_cap()


static func _stand(map_id: String, at: Vector2i, facing: Vector2i) -> void:
	GameState.map_id = map_id
	GameState.pos = at
	GameState.facing = facing
