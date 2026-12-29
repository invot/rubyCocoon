extends RefCounted
## Valkoog's temple (docs/scaraba-castle-plan.md, sections 4 and C9-C11; WorldDB.TEMPLES "air"): the hooks its rooms
## share. Its wind rooms (the stair hall, the gust halls, the updraft room and the great hall) are played by
## temple_plates.gd, and the song, the dragon and the wind wizards by temple_chapter.gd; this hands each room to them,
## and gives its battles the twins and the Air Shield.
const ScarabaTown = preload("res://scripts/story/scaraba_town.gd")
const Wind = preload("res://scripts/world/wind_puzzle.gd")
## the wind temple's plate rooms share these hooks
const TemplePlates = preload("res://scripts/world/temple_plates.gd")
## the Scaraba chapter's song, dragon and wizards (great_hall, dragon_chamber, wizard_hideout)
const ScarabaCastle = preload("res://scripts/story/scaraba_castle.gd")
const TempleChapter = preload("res://scripts/story/temple_chapter.gd")

## The temple's rooms, the way in first (WorldDB.TEMPLES "air" ["rooms"]).
const ROOMS := ["stair_hall", "gust_hall_1", "gust_hall_2", "updraft_room", "great_hall", "dragon_chamber", "wizard_hideout"]
## The five wind wizards (A13): bald, hooded, and one speaks.
const KEEPERS := [
	{"name": "Khepri", "shirt": "#3f8f7a", "skin": "#b98a5c"},
	{"name": "Amunet", "shirt": "#4a7a9a", "skin": "#8a5a38"},
	{"name": "Sethi", "shirt": "#8a6a3a", "skin": "#c89a6a"},
	{"name": "Nebet", "shirt": "#6a5a8a", "skin": "#a06a44"},
	{"name": "Ptahmes", "shirt": "#5a7a5a", "skin": "#d0a878"},
]


static func keeper_look(i: int) -> Dictionary:
	var k: Dictionary = KEEPERS[clampi(i, 0, KEEPERS.size() - 1)]
	# a mage's look: the long robe under a thick lined hood, and bald under it (townfolk.gd ROBES)
	return {"robe": "hooded", "element": "air", "shirt": String(k["shirt"]), "skin": String(k["skin"])}


static func in_temple(room_key: String) -> bool:
	return ROOMS.has(room_key)


static func twins_along() -> bool:
	return GameState.flag("met_twins") and not GameState.flag("twins_home")


# ---------------------------------------------------------------- the rooms' hooks
## A temple room's story objects (Story.extra_npcs): its wind pieces, and the chapter's people.
static func objects(map: Dictionary) -> Array:
	if Wind.plate_room(map):
		var found := TemplePlates.objects(map)
		if ScarabaCastle.live:
			found.append_array(TempleChapter.npcs(map))
		return found
	if ScarabaCastle.live and TempleChapter.CHAMBERS.has(String(map.get("room_key", ""))):
		return TempleChapter.npcs(map)
	return []


## Walking into a room (Story.on_map_enter).
static func on_enter(world) -> void:
	# (only the great hall listens to its pillars: TempleChapter sets this again there)
	TemplePlates.on_note = Callable()
	if Wind.plate_room(world.map):
		TemplePlates.on_enter(world)
		if ScarabaCastle.live:
			await TempleChapter.on_enter(world)
		return
	if ScarabaCastle.live and TempleChapter.CHAMBERS.has(String(world.map.get("room_key", ""))):
		await TempleChapter.on_enter(world)


## What a room's object does when spoken to (Story.talk).
static func talk(world, n: Dictionary) -> void:
	if ScarabaCastle.live and (String(n["id"]).begins_with("temple_")
			or (String(n["id"]) == "twin_guest" and TempleChapter.CHAMBERS.has(String(world.map.get("room_key", ""))))):
		await TempleChapter.talk(world, n)
		return
	if Wind.plate_room(world.map):
		await TemplePlates.talk(world, n)


## A step in one of the temple's rooms (Story.field_guide_on_step). True when the step was taken over.
static func on_step(world) -> bool:
	if ScarabaCastle.live and TempleChapter.CHAMBERS.has(String(world.map.get("room_key", ""))):
		return await TempleChapter.on_step(world)
	if Wind.plate_room(world.map):
		if await TemplePlates.on_step(world):
			return true
		return ScarabaCastle.live and await TempleChapter.on_step(world)
	return false


# ---------------------------------------------------------------- battles
## Every battle in the temple is fought with the twins and the Air Shield (the outline's §4 rules), and a loss resets
## the room instead of costing gold and a walk back.
static func decorate_battle(cfg: Dictionary) -> void:
	cfg["air_shield"] = true
	cfg["retry_room"] = true
	if cfg.has("guests"):
		return
	if not twins_along():
		return
	cfg["guests"] = guests()


## Tam and Saffi as guest combatants (battle_guest.gd): they keep pace with the party by a few levels.
static func guests() -> Array:
	var lv := 8
	for b in GameState.party:
		lv = maxi(lv, int(b.level) - 4)
	var hp := 34 + maxi(0, lv - 8) * 3
	return [{"name": "Tam", "look": ScarabaTown.TAM_LOOK, "level": lv, "hp": hp},
		{"name": "Saffi", "look": ScarabaTown.SAFFI_LOOK, "level": lv, "hp": hp}]
