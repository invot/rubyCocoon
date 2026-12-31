extends Node
## Everything about the current save: party, inventory, flags, progress.

const Beast = preload("res://scripts/core/beast.gd")
const BuildEdition = preload("res://scripts/core/build_edition.gd")
const Beasts = preload("res://scripts/core/beasts.gd")
const Ring = preload("res://scripts/core/ring.gd")
const RaceDB = preload("res://scripts/data/race_db.gd")
const EggLooks = preload("res://scripts/data/egg_looks.gd")
const ItemDB = preload("res://scripts/data/item_db.gd")
const SongDB = preload("res://scripts/data/song_db.gd")
const SpellDB = preload("res://scripts/data/spell_db.gd")
const WorldDB = preload("res://scripts/data/world_db.gd")

const SAVE_DIR := "user://saves/"
## Automated test runs (main.gd --scene=...) save here instead, so they never touch a real save.
const TEST_SAVE_DIR := "user://test_saves/"
## the single save file from before save slots existed
const LEGACY_SAVE := "user://savegame.json"
## saves older than this (from before the beasts of the 13 lines) can't be loaded
const SAVE_VERSION := 3
const SLOT_COUNT := 10
## The most beasts a trainer can carry: one per slot of the battle ring (see ring.gd). A new trainer has room for
## BEAST_SLOTS_START, and every arena crest opens one more.
const PARTY_MAX := 8
const BEAST_SLOTS_START := 3
## Trainer levels: earned by beating trainers (on the roads, and up the arena ladder). Every other level lets Volt fit
## one more shield point (up to 4), for crystal shards.
const TRAINER_LEVEL_MAX := 10
## shield points every trainer starts with (Volt adds more, up to 4)
const SHIELD_START := 1
## Seconds of safe overworld movement after a wild battle (never saved).
const WILD_BATTLE_GRACE := 3.0

var main: Node = null

var player_name := "Andrew"
## The hero as the character creator made them: "gender" ("male", "female" or "non_binary", they/them),
## "body" ("male" or "female", independent of gender), "person" (one of townfolk.gd
## HERO_OUTFITS: an older save's whole outfit), what they wear from the wardrobe (wardrobe_db.gd: "shirt_style",
## "pants_style", "shoes_style", "hat_style" and "glasses_style", -1 for none), "hairdo" (one of HAIRDOS), and the
## colours of their "skin", "top", "top2" (the shirt's second colour), "trousers", "shoes", "hat", "glasses_colour", "hair", "eyes" and "pack_colour"
## (their pack's; whatever's left out, as their body begins).
var hero := {}
var gold := 0
var party: Array = []
var storage: Array = []
var inventory := {}
## Shared Sky Tower locker and a single reserved courier order.
var locker: Dictionary:
	get:
		return tower_inventory
	set(value):
		tower_inventory = value
var courier_request: Dictionary = {}
var courier_left := 30.0
const BAG_STACKS := 24
const ITEM_STACK_SIZE := 9
const TOWER_STACKS := 48
var tower_inventory := {}
var gear := {"weapon": "slingshot", "flute": "", "head": "", "feet": "", "acc": ""}
## the bait on your fishing hook (an ItemDB "bait" item), "" for none: one is used up each time something bites
var bait := ""
var songs: Array = []
var song_mastery := {}
## the temple guardians you've captured with their songs ("water", "air", "fire", "earth", "ghost"): your summons
var summons: Array = []
var crests: Array = []
var flags := {}
var visited: Array = []
## Roads and temples you've set foot in (towns are `visited`): the world map greys out everywhere else.
var explored: Array = []
const TEMPLE_AREAS := {"air": "valkoog", "water": "temple_water", "fire": "temple_fire", "earth": "temple_earth"}
## Map landmarks aren't places you can enter: seeing any of these counts.
const LANDMARK_AREAS := {"river": ["riverbend", "route9"], "mount_cinder": ["emberfall", "route7"],
	"isle_of_tides": ["shellhaven", "route2", "kelpwick"]}
var map_id := "caccoon"
var pos := Vector2i(-1, -1)
var facing := Vector2i(0, 1)
var last_center := "caccoon"
var seen := {}
var caught := {}
## Each kennel barn's pens, by the road it stands on: [{"beast": Beast or null, "yours": bool, "since": play_time}] (saved: a beast you left may be waiting there).
var kennels := {}
var play_time := 0.0
## How long a journey saved before the Codex existed must have been played for the Codex to switch its tips off.
const VETERAN_TIME := 3.0 * 3600.0
## True after loading such a journey, until the Codex has said so (codex.gd veteran).
var codex_veteran := false
var steps := 0
var incense_steps := 0
var incense_kind := 0
var wild_grace_left := 0.0
var wild_grace_pulse := false
var lucky_battles := 0
## eggs waiting to hatch: [{"race": int, "kind": "fire|water|earth|air|ghost|legendary", "ghost": bool}]
var eggs: Array = []
var shards := 0
var shards_spent := 0
var max_shield := 0
var shield := 0
## the grand shield: once a battle, it covers every beast of yours against one attack
var grand_shield := false
## slots wired up in saves from before crests opened them; party_max() is what counts
var beast_slots := BEAST_SLOTS_START
var trainer_level := 1
var trainer_xp := 0
## the hero's elemental attacks (spell_db.gd), at most SpellDB.MAX_PER_ELEMENT of each element, in learning order
var known_spells: Array = []
## the hero's MP, unlocked with the first spell (trainer_mp_unlocked); its maximum grows with the trainer level
var trainer_mp := 0
## arena ladder: rank (1..LadderDB.RANKS) -> Array of the opponent indices beaten in it
var ladder := {}
## the side of your ring that faced the foe when your last battle ended (see ring.gd)
var ring_side := 0
## The opening side chosen in the book; -1 keeps the last-used behavior of existing saves until a side is chosen.
var preferred_ring_side := -1
## the save slot this game lives in (-1 until it's first saved)
var current_slot := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	_setup_input()


func _process(delta: float) -> void:
	play_time += delta


# ---------------------------------------------------------------- input
## Keyboard: arrows move (one of the four ways), A = action, S = back (hold to run), Space = Start, Shift = Pause.
## Gamepads: d-pad, A / B, Start, Back/Select (the left stick steers too, read by world.gd _stick_dir). Touch buttons
## send these same actions.
func _setup_input() -> void:
	_bind("move_up", [KEY_UP], [JOY_BUTTON_DPAD_UP])
	_bind("move_down", [KEY_DOWN], [JOY_BUTTON_DPAD_DOWN])
	_bind("move_left", [KEY_LEFT], [JOY_BUTTON_DPAD_LEFT])
	_bind("move_right", [KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT])
	_bind("interact", [KEY_A, KEY_ENTER, KEY_KP_ENTER], [JOY_BUTTON_A])
	_bind("run", [KEY_S], [JOY_BUTTON_B])
	_bind("menu", [KEY_SPACE], [JOY_BUTTON_START])
	_bind("pause", [KEY_SHIFT], [JOY_BUTTON_BACK])
	# sending a twin to a plate in the wind temple (ui/twin_send_hud.gd)
	_bind("send_tam", [KEY_T], [JOY_BUTTON_LEFT_SHOULDER])
	_bind("send_saffi", [KEY_Y], [JOY_BUTTON_RIGHT_SHOULDER])
	# flute notes: ←, →, A, B (S on the keyboard), ↑, ↓
	_bind("flute_1", [KEY_LEFT], [JOY_BUTTON_DPAD_LEFT])
	_bind("flute_2", [KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT])
	_bind("flute_3", [KEY_A, KEY_ENTER, KEY_KP_ENTER], [JOY_BUTTON_A])
	_bind("flute_4", [KEY_S], [JOY_BUTTON_B])
	_bind("flute_5", [KEY_UP], [JOY_BUTTON_DPAD_UP])
	_bind("flute_6", [KEY_DOWN], [JOY_BUTTON_DPAD_DOWN])
	_bind("ui_up", [KEY_UP], [JOY_BUTTON_DPAD_UP])
	_bind("ui_down", [KEY_DOWN], [JOY_BUTTON_DPAD_DOWN])
	_bind("ui_left", [KEY_LEFT], [JOY_BUTTON_DPAD_LEFT])
	_bind("ui_right", [KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT])
	_bind("ui_accept", [KEY_A, KEY_ENTER, KEY_KP_ENTER], [JOY_BUTTON_A])
	_bind("ui_cancel", [KEY_S, KEY_ESCAPE, KEY_BACKSPACE], [JOY_BUTTON_B])


## Replaces an action's events (Godot's defaults put Space on ui_accept, which is our Start key).
func _bind(action: String, keys: Array, pads := []) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	InputMap.action_erase_events(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
	for j in pads:
		var jb := InputEventJoypadButton.new()
		jb.device = -1
		jb.button_index = j
		InputMap.action_add_event(action, jb)


# ---------------------------------------------------------------- new game
## How the hero is drawn (see voxel_person.gd).
## Heroes drawn bigger or smaller by name: size relative to the usual 1.0.
const HERO_SCALES := {"Andrew": 0.93, "Ben": 1.1}
const NIGHTMARE_TOOLS := ["a spork", "your left sock", "a roll of toilet paper"]


## Save the clue in the existing flags dictionary. Old journeys get a deterministic clue, never a reload reroll.
func nightmare_tool() -> int:
	if not flags.has("nightmare_tool"):
		flags["nightmare_tool"] = posmod(player_name.hash(), NIGHTMARE_TOOLS.size())
	flags["nightmare_tool"] = clampi(int(flags["nightmare_tool"]), 0, NIGHTMARE_TOOLS.size() - 1)
	return int(flags["nightmare_tool"])


## Name Easter eggs use exact names, ignoring case and accidental surrounding spaces.
func name_is(value: String) -> bool:
	return player_name.strip_edges().to_lower() == value.to_lower()


## Derived from the saved trainer name, so old saves and new journeys behave alike.
func codex_name() -> String:
	return "Noodles" if name_is("Christiana") else "Codex"


func codex_text(text: String) -> String:
	if codex_name() == "Codex":
		return text
	return text.replace("the Codex", "Noodles").replace("The Codex", "Noodles").replace("your Codex", "Noodles").replace("Your Codex", "Noodles").replace("Codex", "Noodles")


func hero_look() -> Dictionary:
	var look := {"face": "hero"}
	look.merge(hero)
	if HERO_SCALES.has(player_name):
		look["scale"] = HERO_SCALES[player_name]
	return look


## What the bedroom mirror may change (hero_maker.gd wardrobe()): the clothes and their colours, never the name,
## gender, body, skin, hair or eyes.
const OUTFIT_KEYS := ["shirt_style", "pants_style", "shoes_style", "hat_style", "glasses_style", "top", "top2", "trousers",
	"shoes", "hat", "glasses_colour", "pack_colour"]


## Puts on the clothes in `look` (a look from the wardrobe), leaving everything else about the hero as it was.
func set_outfit(look: Dictionary) -> void:
	for key in OUTFIT_KEYS:
		if look.has(key):
			hero[key] = look[key]


## Old saves used the body to choose gender; explicit gender always takes precedence.
func hero_gender() -> String:
	return String(hero.get("gender", hero.get("body", "male")))


## Gendered dialogue must supply a neutral alternative, including they/them for pronouns.
func hero_word(male: String, female: String, neutral: String) -> String:
	match hero_gender():
		"male":
			return male
		"female":
			return female
	return neutral


func new_game(pname: String, look := {}) -> void:
	player_name = pname if pname.strip_edges() != "" else "Andrew"
	# (a look from an older wardrobe keeps what it wore: see wardrobe_db.gd upgrade)
	hero = preload("res://scripts/data/wardrobe_db.gd").upgrade(look)
	gold = 300
	party = []
	storage = []
	tower_inventory = {}
	locker = {}
	courier_request = {}
	courier_left = 30.0
	# every trainer has a slingshot (a key item, item_db.gd WEAPONS); the boomerang and the bat come later
	inventory = {"minor_potion": 5, "remedy_herb": 2, "spirit_drop": 3, "slingshot": 1}
	# no flute yet: Uncle Rafe in Bellerive keeps your father's
	gear = {"weapon": "slingshot", "flute": "", "head": "", "feet": "", "acc": ""}
	songs = []
	summons = []
	song_mastery = {}
	crests = []
	# Missing in older saves means the map remains available, as it was before the library.
	flags = {"world_map": false, "kelpwick_hut": true, "kelpwick_tower_grove": true, "shellhaven_west_marina": true, "scaraba_route": true, "scaraba_castle_rows": true, "scaraba_castle_save": true, "desert_sections": true, "codex_off": false, "has_journal": false}
	flags["nightmare_tool"] = randi_range(0, NIGHTMARE_TOOLS.size() - 1)
	codex_veteran = false
	visited = ["caccoon"]
	explored = []
	map_id = "caccoon"
	pos = Vector2i(-1, -1)
	last_center = "caccoon"
	seen = {}
	caught = {}
	kennels = {}
	play_time = 0.0
	steps = 0
	incense_steps = 0
	wild_grace_left = 0.0
	wild_grace_pulse = false
	lucky_battles = 0
	eggs = []
	shards = 0
	shards_spent = 0
	# every trainer starts with one shield point: one blow survived when the middle of your ring falls
	max_shield = SHIELD_START
	shield = SHIELD_START
	grand_shield = false
	beast_slots = BEAST_SLOTS_START
	trainer_level = 1
	trainer_xp = 0
	known_spells = []
	trainer_mp = 0
	ladder = {}
	ring_side = 0
	preferred_ring_side = -1
	current_slot = -1


# ---------------------------------------------------------------- beasts
## Takes a beast in: onto a free slot of your ring it may stand in, if you have room, else into storage.
func add_beast(b: Beast) -> String:
	b.abandoned = false
	b.status = ""
	caught[str(b.race)] = true
	seen[str(b.race)] = true
	if party.size() < party_max():
		var k := free_slot_for(b)
		if k >= 0:
			b.slot = k
			party.append(b)
			return "party"
	b.slot = -1
	storage.append(b)
	return "storage"


func remove_beast(b: Beast) -> void:
	party.erase(b)
	storage.erase(b)
	b.slot = -1


func replace_beast(old: Beast, new_b: Beast) -> void:
	var i := party.find(old)
	if i >= 0:
		party[i] = new_b
		new_b.slot = old.slot
		fix_ring()
		return
	i = storage.find(old)
	if i >= 0:
		storage[i] = new_b
		new_b.slot = -1
		return
	add_beast(new_b)


# ---------------------------------------------------------------- the battle ring
## How many beasts you can carry right now.
func party_max() -> int:
	return clampi(maxi(beast_slots, BEAST_SLOTS_START + crest_count()), 1, PARTY_MAX)


## The party beast standing in a ring slot, or null.
func beast_at(k: int) -> Beast:
	for b in party:
		if b.slot == k:
			return b
	return null


## Your ring as {slot: beast}.
func ring() -> Dictionary:
	var out := {}
	for b in party:
		if b.slot >= 0:
			out[b.slot] = b
	return out


## The preferred opening side, or the last-used side before the player chooses one. If its beasts have since
## moved away, show the next occupied side. Battle still applies Ring.covered_side's guard protection.
func starting_ring_side() -> int:
	if preferred_ring_side < 0:
		return posmod(ring_side, 4)
	var side := posmod(preferred_ring_side, 4)
	var placed := ring()
	return side if Ring.side_occupied(placed, side) else Ring.next_occupied_side(placed, side, 1)


## One menu rotation, including occupied corners and fainted beasts. Does not change the last battle's facing.
func turn_starting_ring(dir: int) -> bool:
	var side := starting_ring_side()
	var next := Ring.next_occupied_side(ring(), side, -1 if dir < 0 else 1)
	if next == side:
		return false
	preferred_ring_side = next
	return true


## The best free ring slot a beast may stand in, or -1.
func free_slot_for(b: Beast) -> int:
	var slots := Ring.preferred_slots(b, ring())
	return slots[0] if not slots.is_empty() else -1


## The ring editor's moves (ring_editor.gd): `b` (on your ring, or in storage) to `dest`, {"slot": k} on the ring or
## {"store": j} in storage (j = storage.size(): the empty cell at its end), trading places with whoever is there.
## Returns "" if it may go, else why not: it must be able to stand on its new slot, and anyone it trades places with
## on its old one; your ring holds party_max() beasts; and one beast always stays with you.
func ring_move_reason(b: Beast, dest: Dictionary) -> String:
	var carried := party.has(b)
	if dest.has("slot"):
		var k: int = dest["slot"]
		if carried and b.slot == k:
			return "%s already stands here." % b.nickname
		if not Ring.can_hold(b, k):
			return "A %s beast can't stand on the %s." % [b.element_text(), Ring.slot_name(k)]
		var o := beast_at(k)
		if o == null:
			if not carried and party.size() >= party_max():
				return "Your ring has room for %d beasts. Trade places with one of them, or win another arena crest for one more slot." % party_max()
			return ""
		if carried and not Ring.can_hold(o, b.slot):
			return "%s can't stand on the %s to trade places." % [o.nickname, Ring.slot_name(b.slot)]
		return ""
	var j: int = dest["store"]
	var q: Beast = storage[j] if j >= 0 and j < storage.size() else null
	if not carried:
		return "%s is already here." % b.nickname if q == b else ""
	if q == null:
		return "You need to keep at least one beast with you." if party.size() <= 1 else ""
	if not Ring.can_hold(q, b.slot):
		return "%s can't stand on the %s to trade places." % [q.nickname, Ring.slot_name(b.slot)]
	return ""


## Makes a ring editor move (see ring_move_reason). Returns "" or why it can't.
func ring_move(b: Beast, dest: Dictionary) -> String:
	var why := ring_move_reason(b, dest)
	if why != "":
		return why
	if dest.has("slot"):
		var k: int = dest["slot"]
		var o := beast_at(k)
		if party.has(b):
			if o != null:
				o.slot = b.slot
		else:
			var i := storage.find(b)
			if o != null:
				party.erase(o)
				o.slot = -1
				storage[i] = o
			else:
				storage.remove_at(i)
			party.append(b)
		b.slot = k
		return ""
	var j: int = dest["store"]
	var q: Beast = storage[j] if j < storage.size() else null
	if party.has(b):
		if q != null:
			q.slot = b.slot
			party[party.find(b)] = q
			storage[j] = b
		else:
			party.erase(b)
			storage.append(b)
		b.slot = -1
	else:
		# reordering storage
		var i := storage.find(b)
		if q != null:
			storage[i] = q
			storage[j] = b
		else:
			storage.remove_at(i)
			storage.append(b)
	return ""


## Makes the ring consistent: every party beast on its own slot it may stand in. Beasts that no longer fit (old saves,
## a merge that changed an element) are moved to a free legal slot; a beast with none goes to storage.
## Returns the beasts sent to storage.
func fix_ring() -> Array:
	var used := {}
	var homeless := []
	for b in party:
		if b.slot >= 0 and b.slot < Ring.SLOTS and not used.has(b.slot) and Ring.can_hold(b, b.slot):
			used[b.slot] = true
		else:
			homeless.append(b)
	var sent := []
	for b in homeless:
		b.slot = -1
		var placed := {}
		for x in party:
			if x.slot >= 0:
				placed[x.slot] = x
		var slots := Ring.preferred_slots(b, placed)
		if not slots.is_empty():
			b.slot = slots[0]
			used[b.slot] = true
		else:
			sent.append(b)
	for b in sent:
		party.erase(b)
		storage.append(b)
	while party.size() > party_max():
		var extra: Beast = party.pop_back()
		extra.slot = -1
		storage.append(extra)
		sent.append(extra)
	return sent


# ---------------------------------------------------------------- trainer level
## Total trainer XP needed to reach a trainer level.
static func trainer_xp_for(level: int) -> int:
	return 50 * (level - 1) * level


## Adds trainer XP; returns how many levels were gained.
func add_trainer_xp(amount: int) -> int:
	var before := trainer_level
	trainer_xp += maxi(0, amount)
	while trainer_level < TRAINER_LEVEL_MAX and trainer_xp >= trainer_xp_for(trainer_level + 1):
		trainer_level += 1
	_grow_trainer_mp(trainer_level - before)
	return trainer_level - before


## Raises the trainer level to at least `level` (clearing an arena ladder rank does this). Returns levels gained.
func reach_trainer_level(level: int) -> int:
	level = mini(level, TRAINER_LEVEL_MAX)
	if level <= trainer_level:
		return 0
	var gained := level - trainer_level
	trainer_level = level
	trainer_xp = maxi(trainer_xp, trainer_xp_for(level))
	_grow_trainer_mp(gained)
	return gained


# ---------------------------------------------------------------- spells and trainer MP
## Has the hero's MP been unlocked (the first elemental attack learned)?
func trainer_mp_unlocked() -> bool:
	return flag("trainer_mp_unlocked") or not known_spells.is_empty()


## The hero's maximum MP: 0 until the first spell, then SpellDB.max_mp_at the trainer level.
func trainer_max_mp() -> int:
	return SpellDB.max_mp_at(trainer_level) if trainer_mp_unlocked() else 0


## Restores up to `amount` of the hero's MP. Returns how much it rose.
func restore_trainer_mp(amount: int) -> int:
	var before := trainer_mp
	trainer_mp = clampi(trainer_mp + maxi(0, amount), 0, trainer_max_mp())
	return trainer_mp - before


## Spends MP for an elemental attack. False (and nothing spent) when there isn't enough.
func spend_trainer_mp(amount: int) -> bool:
	if amount > trainer_mp:
		return false
	trainer_mp -= amount
	return true


## New trainer levels raise the MP pool, and the new room comes filled.
func _grow_trainer_mp(levels: int) -> void:
	if levels > 0 and trainer_mp_unlocked():
		trainer_mp = mini(trainer_max_mp(), trainer_mp + levels * SpellDB.MP_PER_LEVEL)


func knows_spell(id: String) -> bool:
	return known_spells.has(id)


## A spell forgotten for battle remains learned for its field uses.
func learned_spell(id: String) -> bool:
	return known_spells.has(id) or flag("learned_" + id)


## One stone per element casts every spell of that element (the stone channels the gift; it has no rank).
func has_stone(el: String) -> bool:
	for stone in ItemDB.ELEMENT_STONES.get(el, []):
		if item_count(String(stone)) > 0:
			return true
	return false

func has_spell_stone(spell: String) -> bool:
	return has_stone(SpellDB.element(spell))


## The known spells of one element.
func spells_of(el: String) -> Array:
	return SpellDB.of_element(known_spells, el)


## Learns a spell outright, with room for it (Menus.learn_spell asks which to forget when there isn't). The first one
## unlocks the hero's MP, full. `forget`: a known spell of the same element to drop first. False when it can't.
func learn_spell(id: String, forget := "") -> bool:
	if not SpellDB.exists(id) or known_spells.has(id):
		return false
	var el := SpellDB.element(id)
	if forget != "":
		if not known_spells.has(forget) or SpellDB.element(forget) != el:
			return false
		known_spells.erase(forget)
	if spells_of(el).size() >= SpellDB.MAX_PER_ELEMENT:
		return false
	var first := not trainer_mp_unlocked()
	known_spells.append(id)
	set_flag("learned_" + id)
	set_flag("trainer_mp_unlocked")
	if first:
		trainer_mp = trainer_max_mp()
	return true


## The most shield points Volt can fit at your trainer level.
func shield_cap() -> int:
	return mini(4, (trainer_level + 2) / 2)


func all_beasts() -> Array:
	return party + storage


func has_beasts() -> bool:
	return not party.is_empty()


## True if some party beast of one of `elements` is awake (used for field moves).
func party_element(elements: Array) -> Beast:
	for b in party:
		if b.hp > 0 and b.elements().any(func(el): return el in elements):
			return b
	return null


## A healthy party beast with wings (a flyer, a merge with a flyer's wings, or an old bird), for flying up cliffs.
func party_flyer() -> Beast:
	for b in party:
		if b.hp > 0 and has_wings(b):
			return b
	return null


static func has_wings(b: Beast) -> bool:
	var g := b.genes
	var recipe: Dictionary = g.get("recipe", {})
	if recipe.has("wings"):
		return true
	return String(g.get("body", "")) in ["flyer", "bird"] or String(g.get("back", "")) == "wings"


func alive_party() -> Array:
	return party.filter(func(b): return b.hp > 0)


func heal_party() -> void:
	for b in party:
		b.heal_full()
	trainer_mp = trainer_max_mp()


func mark_seen(b: Beast) -> void:
	seen[str(b.race)] = true


# ---------------------------------------------------------------- eggs & shield
## An egg always hatches as its line's first form (a Pyrosaur's egg is an Embit's).
func add_egg(race: int, ghost := false) -> void:
	race = RaceDB.first_form(race)
	var kind := RaceDB.element(race)
	if RaceDB.is_legendary(race):
		kind = "legendary"
	elif ghost:
		kind = "ghost"
	eggs.append({"race": race, "kind": kind, "ghost": ghost})


func egg_name(e: Dictionary) -> String:
	return EggLooks.name_for(e)


## Hatches egg `i` into a level-1 beast and adds it to the party/storage.
func hatch(i: int) -> Beast:
	var e: Dictionary = eggs[i]
	eggs.remove_at(i)
	var b := Beasts.create(int(e["race"]), 1, bool(e.get("ghost", false)))
	b.origin = "egg"
	b.heal_full()
	add_beast(b)
	return b


func recharge_shield() -> void:
	shield = max_shield


## The Air Shield's refill between Valkoog's rooms (docs/scaraba-implementation-plan.md WP5): the windward charm's
## wind gathers again, so a room's losses don't carry into the next one. Called at a room's door (WP6) and after a
## lost battle in a retry room (main.start_battle).
func refill_air_shield() -> void:
	recharge_shield()


# ---------------------------------------------------------------- items
func item_count(id: String) -> int:
	return int(inventory.get(id, 0))


func bag_exempt(id: String) -> bool:
	var it := ItemDB.get_item(id)
	return it.has("weapon") or it.get("kind", "") in ["key", "sheet", "egg"]


func stacks_used(contents: Dictionary) -> int:
	var used := 0
	for id in contents:
		if not bag_exempt(id):
			used += ceili(float(maxi(0, int(contents[id]))) / ITEM_STACK_SIZE)
	return used


func item_room(id: String, contents = null, limit := BAG_STACKS) -> int:
	if contents == null:
		contents = inventory
	if bag_exempt(id):
		return 2147483647
	var count := maxi(0, int(contents.get(id, 0)))
	var partial := (ITEM_STACK_SIZE - count % ITEM_STACK_SIZE) % ITEM_STACK_SIZE
	return partial + maxi(0, limit - stacks_used(contents)) * ITEM_STACK_SIZE


## Returns how many did not fit; callers decide whether to leave them or store them.
func add_item(id: String, n := 1) -> int:
	var accepted := mini(maxi(0, n), item_room(id))
	if accepted > 0:
		inventory[id] = item_count(id) + accepted
		if id in ItemDB.WEAPONS:
			set_flag("seen_weapon_" + id)
	return maxi(0, n) - accepted


## Ownership covers older saves; the flag remembers a weapon even if it later leaves the bag.
func weapon_seen(id: String) -> bool:
	return item_count(id) > 0 or flag("seen_weapon_" + id)


## Forced deliveries can exceed storage capacity, so gifts and equipment are never lost.
func receive_item(id: String, n := 1) -> void:
	var overflow := add_item(id, n)
	if overflow > 0:
		tower_inventory[id] = int(tower_inventory.get(id, 0)) + overflow
		UI.toast("%s x%d sent to tower storage." % [ItemDB.item_name(id), overflow], "item:" + id)


func migrate_bag() -> void:
	var old := inventory.duplicate()
	inventory.clear()
	for id in old:
		var overflow := add_item(id, int(old[id]))
		if overflow > 0:
			tower_inventory[id] = int(tower_inventory.get(id, 0)) + overflow


func transfer_item(id: String, n: int, to_tower: bool) -> int:
	var source: Dictionary = inventory if to_tower else tower_inventory
	var dest: Dictionary = tower_inventory if to_tower else inventory
	var available := int(source.get(id, 0))
	if not to_tower:
		available -= int(courier_request.get("items", {}).get(id, 0))
	var moved := mini(maxi(0, n), mini(maxi(0, available), item_room(id, dest, TOWER_STACKS if to_tower else BAG_STACKS)))
	if moved > 0:
		source[id] -= moved
		if int(source[id]) == 0:
			source.erase(id)
		dest[id] = int(dest.get(id, 0)) + moved
	return moved


func remove_item(id: String, n := 1) -> bool:
	if item_count(id) < n:
		return false
	inventory[id] = item_count(id) - n
	if inventory[id] <= 0:
		inventory.erase(id)
	return true


func gear_fx(key: String) -> float:
	var total := 0.0
	for slot in gear:
		var id: String = gear[slot]
		if id != "":
			total += float(ItemDB.get_item(id).get("fx", {}).get(key, 0.0))
	return total


func price(base_price: int) -> int:
	return int(round(base_price * (1.0 - gear_fx("discount"))))


# ---------------------------------------------------------------- songs
func has_flute() -> bool:
	return String(gear.get("flute", "")) != ""


## Only the equipped weapon enters battle. Invalid or legacy equipment falls back to the slingshot.
func weapons() -> Array:
	var id := String(gear.get("weapon", "slingshot"))
	return [id] if ItemDB.WEAPONS.has(id) and item_count(id) > 0 else ["slingshot"]


func equip_weapon(id: String) -> bool:
	if not ItemDB.WEAPONS.has(id) or item_count(id) <= 0:
		return false
	gear["weapon"] = id
	return true


## No song wins a wild beast over: new beasts only come from eggs. (Older saves' Capture levels and the Requiem of
## Dusk are dropped when loading.)
func learn_song(id: String) -> bool:
	if songs.has(id) or not SongDB.exists(id):
		return false
	songs.append(id)
	return true


func knows_song(id: String) -> bool:
	return songs.has(id)


## Level of your strongest beast in the party.
func best_level() -> int:
	var best := 0
	for b in party:
		best = maxi(best, b.level)
	return best


func mastery_stars(song_id: String) -> int:
	return clampi(int(song_mastery.get(song_id, 0)) / 2, 0, 5)


func add_mastery(song_id: String, amount := 1) -> bool:
	## Returns true if a new star was earned.
	var before := mastery_stars(song_id)
	song_mastery[song_id] = int(song_mastery.get(song_id, 0)) + amount
	return mastery_stars(song_id) > before


## A song's level: 1 + mastery stars. Higher levels are longer and stronger.
func song_level(song_id: String) -> int:
	return 1 + mastery_stars(song_id)


## Extra share of time to play a song (better flutes).
func flute_time_bonus() -> float:
	return gear_fx("time")


## How often a beaten wild beast leaves an egg: the only way to more beasts. Hats and flutes that once helped charm
## beasts make an egg a little likelier instead (item_db.gd "egg").
const EGG_CHANCE := 0.2


func egg_chance() -> float:
	return clampf(EGG_CHANCE + gear_fx("egg"), 0.0, 1.0)


# ---------------------------------------------------------------- progress
## Every this many crests gives you one more action of your own each battle turn, up to the most.
const CRESTS_PER_ACTION := 3
const MAX_TRAINER_ACTIONS := 3


func crest_count() -> int:
	return crests.size()


## Your own actions in a battle turn: one, two from 3 crests, three from 6. Your beasts' moves do not change.
func trainer_actions() -> int:
	return mini(MAX_TRAINER_ACTIONS, 1 + crest_count() / CRESTS_PER_ACTION)


func flag(key: String) -> bool:
	return bool(flags.get(key, false))


func set_flag(key: String, v = true) -> void:
	flags[key] = v


## Journeys from before Quill's gift had map access and no ownership flag.
func has_world_map() -> bool:
	return bool(flags.get("world_map", true))


func visit(map: String, room := "") -> void:
	if WorldDB.is_town(map) and not visited.has(map):
		visited.append(map)
	var road := map.get_slice("#", 0)
	if WorldDB.ROUTES.has(road):
		_explore(road)
	for element in TEMPLE_AREAS:
		var temple: Dictionary = WorldDB.TEMPLES[element]
		if room in temple.get("rooms", [temple.room]):
			_explore(TEMPLE_AREAS[element])


func _explore(area: String) -> void:
	if not explored.has(area):
		explored.append(area)


## Whether a world map area (a town, road, temple or landmark) has been explored.
func has_explored(area: String) -> bool:
	if LANDMARK_AREAS.has(area):
		return LANDMARK_AREAS[area].any(has_explored)
	if visited.has(area) or explored.has(area) or map_id.get_slice("#", 0) == area:
		return true
	if not WorldDB.ROUTES.has(area):
		return false
	# A road with a town at each end is walked once you've been to both (this covers saves and test journeys
	# that list only towns). The lake, mesa and desert roads lie on the only way to Scaraba.
	if area in ["dustwell_channel", "route4", "route5"]:
		return visited.has("sundown")
	var road: Dictionary = WorldDB.ROUTES[area]
	return visited.has(road.from) and visited.has(road.to)


## Saves from before `explored`: roads named by a flag (a chest, item or trainer there) and temples already won.
func _explored_from_flags() -> void:
	for key in flags:
		# (valkoog_road_map is a save migration marker, not a visit)
		if String(key) == "valkoog_road_map" or not flags[key]:
			continue
		var words := "_%s_" % String(key).replace("#", "_")
		for road in WorldDB.ROUTES:
			if words.contains("_%s_" % road):
				_explore(road)
	for element in TEMPLE_AREAS:
		if flag("guardian_" + element) or summons.has(element):
			_explore(TEMPLE_AREAS[element])
			_explore(WorldDB.TEMPLES[element].route)


# ---------------------------------------------------------------- kennels
## Pens in every kennel barn.
const KENNEL_PENS := 4
## Seconds of play before an empty pen gets a new arrival (or a beast you dropped off finds a new trainer).
const KENNEL_RESTOCK := 240.0


## A modest adoption fee, rising by just two gold per level. Reclaiming your own beast is free.
func kennel_adoption_fee(b: Beast) -> int:
	return 40 + 2 * (maxi(1, b.level) - 1)


## The kennel barn on the road `town` (its map id; each barn keeps its own pens). Beasts arrive near your party's level, so adopting one is a new friend, not
## a shortcut.
func kennel(town: String) -> Array:
	if not kennels.has(town):
		var pens := []
		for i in KENNEL_PENS:
			pens.append({"beast": kennel_beast(town) if i < KENNEL_PENS - 1 else null, "yours": false, "since": play_time})
		kennels[town] = pens
	for pen in kennels[town]:
		if play_time - float(pen["since"]) < KENNEL_RESTOCK:
			continue
		if pen["beast"] == null:
			pen["beast"] = kennel_beast(town)
			pen["yours"] = false
			pen["since"] = play_time
		elif pen["yours"]:
			# another trainer gave it a home
			pen["beast"] = null
			pen["yours"] = false
			pen["since"] = play_time
	return kennels[town]


## The average level of the beasts you carry.
func party_level() -> int:
	if party.is_empty():
		return 1
	var total := 0
	for b in party:
		total += b.level
	return int(round(float(total) / party.size()))


func kennel_beast(town: String) -> Beast:
	var races := []
	# the beasts of the barn's own road (or, by a town's name, of the roads that meet there)
	if WorldDB.ROUTES.has(town):
		races += WorldDB.ROUTES[town]["races"]
	for rid in WorldDB.ROUTES:
		var r: Dictionary = WorldDB.ROUTES[rid]
		if r["from"] == town or r["to"] == town:
			races += r["races"]
	if races.is_empty():
		races = [0, 15, 36, 27]
	var b := Beasts.create(int(races.pick_random()), clampi(party_level() + randi_range(-2, 1), 1, 99))
	b.abandoned = true
	b.origin = "trade"
	return b


# ---------------------------------------------------------------- save / load
## Ten save slots, each a JSON file plus a PNG snapshot. A game remembers its slot: once it's been saved, every
## later save goes back into the same slot.
func save_dir() -> String:
	if main != null and not main._test.is_empty():
		var test_dir := String(main._test.get("save_dir", TEST_SAVE_DIR))
		return test_dir if (test_dir.begins_with("res://build/") or test_dir.begins_with("user://bench/vo/")) and not ".." in test_dir else TEST_SAVE_DIR
	return "user://demo_saves/" if BuildEdition.is_demo() else SAVE_DIR


func slot_path(i: int) -> String:
	return save_dir() + "slot_%d.json" % (i + 1)


func slot_shot_path(i: int) -> String:
	return save_dir() + "slot_%d.png" % (i + 1)


func slot_exists(i: int) -> bool:
	return FileAccess.file_exists(slot_path(i))


func has_save() -> bool:
	_migrate_legacy()
	for i in SLOT_COUNT:
		if slot_loadable(i):
			return true
	return false


## A save from before the beasts of the 13 lines: it stays in its slot, but can't be loaded.
func slot_outdated(i: int) -> bool:
	var d := _read_slot(i)
	return not d.is_empty() and int(d.get("version", 1)) < SAVE_VERSION


## A save file that can't be read (cut short or damaged): it stays in its slot until you delete it.
func slot_damaged(i: int) -> bool:
	return slot_exists(i) and _read_slot(i).is_empty()


func slot_loadable(i: int) -> bool:
	var d := _read_slot(i)
	return not d.is_empty() and int(d.get("version", 1)) >= SAVE_VERSION


func first_free_slot() -> int:
	for i in SLOT_COUNT:
		if not slot_exists(i):
			return i
	return -1


## The most recently saved slot (-1 if none). A ready-made test save isn't one: Continue is for your own journey.
func latest_slot() -> int:
	var best := -1
	var best_t := -1.0
	for i in SLOT_COUNT:
		if slot_loadable(i) and String(slot_info(i).get("preset", "")) == "":
			var t := float(slot_info(i).get("saved_at", 0.0))
			if t > best_t:
				best_t = t
				best = i
	return best


## The slot saved longest ago (an outdated one first; -1 if none): where a new journey goes when all ten are full.
func oldest_slot() -> int:
	var best := -1
	var best_t := INF
	for i in SLOT_COUNT:
		if slot_exists(i):
			var t := float(slot_info(i).get("saved_at", 0.0)) if slot_loadable(i) else -1.0
			if t < best_t:
				best_t = t
				best = i
	return best


func _read_slot(i: int) -> Dictionary:
	if not slot_exists(i):
		return {}
	var f := FileAccess.open(slot_path(i), FileAccess.READ)
	if f == null:
		return {}
	var json := JSON.new()
	var parsed = null
	if json.parse(f.get_as_text()) == OK:
		parsed = json.data
	f.close()
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


## What the slot screens show: name, place, play time, saved date and a one-line summary.
func slot_info(i: int) -> Dictionary:
	var d := _read_slot(i)
	if d.is_empty():
		if not slot_exists(i):
			return {}
		return {"name": "Damaged save", "place": "Unreadable file", "play_time": 0.0, "saved_at": 0.0, "date": "unknown",
			"crests": 0, "party": ["This file is damaged: it can't be loaded"], "summary": "Damaged save"}
	var party_txt := []
	for bd in d.get("party", []):
		party_txt.append("%s Lv%d" % [String(bd.get("nickname", "?")), int(bd.get("level", 1))])
	if int(d.get("version", 1)) < SAVE_VERSION:
		party_txt = ["From before the new beasts: it can't be loaded"]
	var mid: String = d.get("map_id", "caccoon")
	var place: String = WorldDB.map_name(mid.get_slice("#", 0))
	var saved_at := float(d.get("saved_at", 0.0))
	return {
		"name": d.get("player_name", "Andrew"), "place": place, "play_time": float(d.get("play_time", 0.0)),
		"saved_at": saved_at, "date": Time.get_datetime_string_from_unix_time(int(saved_at) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60, true).substr(0, 16) if saved_at > 0 else String(d.get("preset_label", "")),
		"preset": String(d.get("preset", "")),
		"crests": (d.get("crests", []) as Array).size(), "party": party_txt,
		"summary": "%s  ·  %d crest%s  ·  %s" % [d.get("player_name", "Andrew"), (d.get("crests", []) as Array).size(),
			"" if (d.get("crests", []) as Array).size() == 1 else "s", ", ".join(party_txt.slice(0, 3)) if not party_txt.is_empty() else "no beasts yet"],
	}


func slot_texture(i: int) -> Texture2D:
	var path := slot_shot_path(i)
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	return ImageTexture.create_from_image(img) if img != null and not img.is_empty() else null


func copy_slot(from_i: int, to_i: int) -> bool:
	if not slot_exists(from_i) or from_i == to_i:
		return false
	DirAccess.make_dir_recursive_absolute(save_dir())
	var ok := DirAccess.copy_absolute(slot_path(from_i), slot_path(to_i)) == OK
	if FileAccess.file_exists(slot_shot_path(from_i)):
		DirAccess.copy_absolute(slot_shot_path(from_i), slot_shot_path(to_i))
	elif FileAccess.file_exists(slot_shot_path(to_i)):
		DirAccess.remove_absolute(slot_shot_path(to_i))
	return ok


func delete_slot(i: int) -> void:
	for path in [slot_path(i), slot_shot_path(i)]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	if current_slot == i:
		current_slot = -1


## The old single save file becomes slot 1 the first time the slots are looked at.
func _migrate_legacy() -> void:
	if save_dir() != SAVE_DIR or not FileAccess.file_exists(LEGACY_SAVE):
		return
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var free := first_free_slot()
	if free >= 0 and DirAccess.copy_absolute(LEGACY_SAVE, slot_path(free)) == OK:
		DirAccess.remove_absolute(LEGACY_SAVE)


## Writes the game into `slot` (default: its own slot), with an optional snapshot image.
## `extra`: keys laid over what's written (preset_saves.gd marks its ready-made saves with them).
func save_game(slot := -2, shot: Image = null, extra := {}) -> bool:
	if slot == -2:
		slot = current_slot
	if slot < 0 or slot >= SLOT_COUNT:
		return false
	DirAccess.make_dir_recursive_absolute(save_dir())
	var d := {
		"version": SAVE_VERSION,
		"player_name": player_name, "hero": hero, "gold": gold,
		"party": party.map(func(b): return b.to_dict()),
		"storage": storage.map(func(b): return b.to_dict()),
		"locker": locker, "courier_request": courier_request, "courier_left": courier_left,
		"inventory": inventory, "tower_inventory": tower_inventory, "gear": gear, "bait": bait, "songs": songs, "song_mastery": song_mastery, "summons": summons,
		"crests": crests, "flags": flags, "visited": visited, "explored": explored, "map_id": map_id,
		"pos": [pos.x, pos.y], "facing": [facing.x, facing.y], "last_center": last_center,
		"seen": seen, "caught": caught, "play_time": play_time, "steps": steps,
		"eggs": eggs, "shards": shards, "shards_spent": shards_spent, "max_shield": max_shield, "grand_shield": grand_shield,
		"beast_slots": beast_slots, "trainer_level": trainer_level, "trainer_xp": trainer_xp, "ladder": ladder, "ladder_roster": 2,
		"known_spells": known_spells, "trainer_mp": trainer_mp, "single_stones": true, "slim_gate": true,
		"ring_side": ring_side,
		"kennels": _kennels_to_dict(), "lucky_battles": lucky_battles, "incense_steps": incense_steps, "incense_kind": incense_kind,
		"preferred_ring_side": preferred_ring_side,
		"saved_at": Time.get_unix_time_from_system(),
	}
	d.merge(extra, true)
	var path := slot_path(slot)
	var temp_path := path + ".tmp"
	var f := FileAccess.open(temp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d))
	f.flush()
	var write_error := f.get_error()
	f.close()
	if write_error != OK:
		return false
	if DirAccess.rename_absolute(temp_path, path) != OK:
		return false
	if shot != null:
		shot.save_png(slot_shot_path(slot))
	current_slot = slot
	return true


func _kennels_to_dict() -> Dictionary:
	var out := {}
	for town in kennels:
		out[town] = kennels[town].map(func(pen): return {"beast": pen["beast"].to_dict() if pen["beast"] != null else null,
			"yours": pen["yours"], "since": pen["since"]})
	return out


## Older saves have no kennels: each barn then fills with new arrivals.
func _kennels_from_dict(saved: Dictionary) -> Dictionary:
	var out := {}
	for town in saved:
		out[String(town)] = (saved[town] as Array).map(func(pen): return {
			"beast": Beasts.from_dict(pen["beast"]) if pen.get("beast") != null else null,
			"yours": bool(pen.get("yours", false)), "since": float(pen.get("since", 0.0))})
	return out


## The Scaraba chapter's new route (docs/scaraba-implementation-plan.md §3, 24 November 2026): the Mesa Trail now
## reaches the Scaraba Desert before the town, Scaraba's north gate opens onto Riposo Valley only for a trainer who beat
## Windcaller Sable (north_road_open), the church in Dustwell frees Lio, Bea and Orin (trainers_freed) and Gearheart
## Tower's cages hold other captives (tower_cages_opened). A journey saved before then is fitted to it once; saves made
## since carry the "scaraba_route" flag.
## - trainers_freed meant the tower's cages then: they are open (tower_cages_opened).
## - a journey already past the old desert road (Bart beaten, Valkoog's guardian, Sable's crest, the Mine Road pass, or
##   Copperpick reached) is treated as through the whole chapter: SCARABA_CHAPTER_DONE, so it is never stopped at the
##   north gate or sent back for scenes that did not exist when it passed.
## - one that reached Scaraba but not beyond has crossed the desert.
const SCARABA_CHAPTER_DONE := ["star_taught", "desert_crossed", "met_jackals", "met_sheriff", "met_sable", "met_grubb", "met_twins",
	"valkoog_open", "met_air_keepers", "jackals_ambush", "grubb_report", "church_entered", "undercroft_beavers", "trainers_door",
	"hoss_confessed", "jackals_disbanded", "trainers_freed", "clem_left", "dalton_ledger", "sable_trainers_home", "north_road_open"]


func _scaraba_route() -> void:
	if flags.has("scaraba_route"):
		return
	flags["scaraba_route"] = true
	if flag("trainers_freed"):
		set_flag("tower_cages_opened")
	var spur: String = WorldDB.ARENAS["sundown"]["crest"]
	var past := flag("bandits_cleared") or flag("guardian_air") or flag("mine_pass_ok") or crests.has(spur) or visited.has("copperpick")
	if past:
		for f in SCARABA_CHAPTER_DONE:
			set_flag(f)
	elif visited.has("sundown") or flag("met_sheriff"):
		set_flag("desert_crossed")
	# (the north gate's soldiers now stand on Scaraba's gate tiles: a game saved on one steps a tile into town)
	if map_id == "sundown" and not flag("north_road_open") and pos.y >= 0 and pos.y <= 2 and pos.x in [14, 15]:
		pos = Vector2i(pos.x, 3)


## Valkoog has a map of its own now (valkoog_road, west out of Scaraba): a game saved in its halls, whose rooms were
## route5#0's, comes back in the same room of valkoog_road#0, and the rooms' own flags (their items, chests and
## trainers) move with it. Saves made since carry the "valkoog_road_map" flag.
func _valkoog_road() -> void:
	if flags.has("valkoog_road_map"):
		return
	flags["valkoog_road_map"] = true
	# (only a save made since the desert was laid out in sections had the temple at route5#0: in an older save that room
	# was the Jackals' hideout, which Desert.migrate moves to route5#1)
	if flags.has(preload("res://scripts/world/scaraba_desert.gd").Old.KEY):
		return
	if map_id.begins_with("route5#0"):
		map_id = map_id.replace("route5#0", "valkoog_road#0")
	var old := []
	for key in flags:
		if String(key).contains("route5#0"):
			old.append(key)
	for key in old:
		flags[String(key).replace("route5#0", "valkoog_road#0")] = flags[key]
		flags.erase(key)


## The castle chapter (docs/scaraba-castle-plan.md, ScarabaCastle.live): a journey from before it takes up the new story
## where the old one had got to. New games and migrated saves carry the "scaraba_castle_save" flag.
## - Sable beaten (or her arena opened), or the missing trainers home: the whole chapter is behind.
## - Hoss has confessed: everyone is found; the reunion on Dustwell's square is next.
## - Inside the old church: the jail ambush is behind; the caves under it are next.
## - The wind dragon tamed: the stones and the dragon are behind; the wizards' hideout is next, or the Dustwell jail if
##   the old road ambush is done too.
## - Short of the dragon: Valkoog's doors shut again until both wind stones are found (the museum, the Jackals' job and
##   the dungeon under the castle are all new), and the twins already met aren't looked for again.
## The temple's rooms were all replaced: a game saved in one comes back outside its doors.
func _scaraba_castle_saves() -> void:
	# (loaded, not preloaded: these reach back to GameState)
	if flags.has("scaraba_castle_save") or not load("res://scripts/story/scaraba_castle.gd").live:
		return
	flags["scaraba_castle_save"] = true
	if map_id.begins_with("valkoog_road#"):
		map_id = "valkoog_road"
		pos = load("res://scripts/world/valkoog_road.gd").TEMPLE_FRONT
		facing = Vector2i.UP
	var arena_open := crests.has(WorldDB.ARENAS["sundown"]["crest"]) or flag("sable_trainers_home") or flag("north_road_open")
	var done := arena_open or flag("trainers_freed")
	var confessed := done or flag("hoss_confessed")
	var church := confessed or flag("church_entered") or flag("undercroft_beavers") or flag("trainers_door")
	var ambushed := church or flag("jackals_ambush") or flag("grubb_report")
	var tamed := flag("guardian_air") or summons.has("air")
	if flag("met_twins"):
		set_flag("twins_found")
	if not (tamed or church):
		if not (flag("wind_stone_1") and flag("wind_stone_2")):
			flags.erase("valkoog_open")
		return
	# the temple is behind (or, once the story is, open to do after all)
	for f in ["met_twins", "twins_found", "museum_seen", "jackal_job", "castle_dungeon", "wind_stone_1", "wind_stone_2", "valkoog_open"]:
		set_flag(f)
	if tamed:
		for f in ["guardian_air", "dragon_door_open", "dragon_stone", "air_released"]:
			set_flag(f)
		if not summons.has("air"):
			summons.append("air")
		if not has_stone("air"):
			inventory["air_stone"] = 1
	if ambushed:
		for f in ["fifth_sage_known", "gust_learned", "jackals_ambush"]:
			set_flag(f)
		# (marked learned, so the spell has to be there: the temple's later pinwheels ask for it)
		if not learned_spell("gust"):
			set_flag("learned_gust")
	if church:
		for f in ["jail_ambush", "grubb_report", "church_entered"]:
			set_flag(f)
	if not confessed:
		# Sable is held until the caves (with the dragon tamed, nothing else would shut her arena)
		set_flag("leader_missing")
		return
	set_flag("hoss_confessed")
	set_flag("jackals_disbanded")
	if done:
		if not flag("trainers_freed"):
			set_flag("trainers_freed")
			set_flag("clem_left")
		set_flag("twins_home")
	# (home but not yet seen at her arena: no sable_rescued, so her juniors' welcome, scaraba_town.gd, still plays)
	if arena_open or not done:
		set_flag("sable_rescued")


## Convert local section coordinates and the old shared interior index once.
func _continuous_desert() -> void:
	var desert := preload("res://scripts/world/scaraba_desert.gd")
	var old := desert.Old
	if flags.has(old.KEY):
		var migrated := desert.migrate(flags, map_id, pos)
		map_id = migrated["map"]
		pos = migrated["pos"]
	# The desert was laid out again in sections (a bigger map): a hero out on its sand goes back to their gate.
	if not flags.has(desert.LAYOUT_FLAG):
		if map_id == "route5":
			pos = desert.gate_spawn(flags)
		flags[desert.LAYOUT_FLAG] = true
	if flags.has("continuous_desert"):
		return
	if map_id.get_slice("#", 0) == "route5" and not flags.has(desert.ENTRY):
		map_id = "route5"
		pos = desert.SOUTH + Vector2i(0, -4)
	if visited.has("sundown") or flag("bandits_cleared") or flag("guardian_air"):
		set_flag("desert_crossed")
	set_flag("continuous_desert")


## Loads a slot (default: this game's slot, else the most recent save).
## Kelpwick's Beast Center (its building #1) was folded into the great arena hut, so the village's later buildings each
## moved down one: a game saved in one of them before that comes back in the same room (from the old Center, in front
## of the hut). Saves made since carry the "kelpwick_hut" flag.
func _kelpwick_hut_rooms() -> void:
	if map_id.begins_with("kelpwick#") and not flags.has("kelpwick_hut"):
		var old := int(map_id.get_slice("#", 1).get_slice("@", 0))
		if old == 1:
			map_id = "kelpwick"
			pos = Vector2i(-1, -1)
		elif old > 1:
			map_id = "kelpwick#%d" % (old - 1)
	flags["kelpwick_hut"] = true


func load_game(slot := -2) -> bool:
	if slot == -2:
		slot = current_slot if current_slot >= 0 else latest_slot()
	var d := _read_slot(slot)
	if d.is_empty() or int(d.get("version", 1)) < SAVE_VERSION:
		return false
	new_game(d.get("player_name", "Andrew"), d.get("hero", {}))
	# (a ready-made test save stays as it is: saving from it takes another slot)
	current_slot = -1 if d.has("preset") else slot
	gold = int(d.get("gold", 0))
	kennels = _kennels_from_dict(d.get("kennels", {}))
	lucky_battles = int(d.get("lucky_battles", 0))
	incense_steps = int(d.get("incense_steps", 0))
	incense_kind = int(d.get("incense_kind", 0))
	party = []
	for bd in d.get("party", []):
		party.append(Beasts.from_dict(bd))
	storage = []
	for bd in d.get("storage", []):
		storage.append(Beasts.from_dict(bd))
	inventory = {}
	var inv: Dictionary = d.get("inventory", {})
	for k in inv:
		inventory[k] = int(inv[k])
	locker = {}
	var saved_locker: Dictionary = d.get("locker", d.get("tower_inventory", {}))
	for id in saved_locker:
		var count := int(saved_locker[id])
		if count > 0:
			locker[String(id)] = count
	migrate_bag()
	courier_request = d.get("courier_request", {}).duplicate(true)
	courier_left = clampf(float(d.get("courier_left", 30.0)), 0.0, 30.0)
	# every trainer has a slingshot: saves from before it was a key item get theirs
	inventory["slingshot"] = 1
	gear = d.get("gear", gear)
	gear["weapon"] = weapons()[0]
	bait = String(d.get("bait", ""))
	# (saves from before beasts came only from eggs still list their Capture level and the Requiem of Dusk)
	songs = (d.get("songs", []) as Array).filter(func(id): return SongDB.exists(String(id)))
	summons = d.get("summons", [])
	song_mastery = {}
	var sm: Dictionary = d.get("song_mastery", {})
	for k in sm:
		song_mastery[k] = int(sm[k])
	crests = d.get("crests", [])
	flags = d.get("flags", {})
	# Journeys saved before the journal pickup keep their existing menu access.
	if not flags.has("has_journal"):
		flags["has_journal"] = true
	# (saves from before the Temple of Tides was rebuilt: its old levers, and a song or guardian already won)
	if flags.get("tides_lever_3", false) or flags.get("guardian_water", false):
		flags["tides_falls_solved"] = true
		flags["tides_maze_solved"] = true
	if songs.has("song_tides") or flags.get("guardian_water", false):
		flags["tides_song_door"] = true
	visited = d.get("visited", ["caccoon"])
	# The Mine Road moles became the Dustwell Well's beavers (docs/dustwell-water-arc.md): keep who was beaten.
	for i in 5:
		if flags.get("mole_defeated_%d" % i, false):
			flags["beaver_defeated_%d" % i] = true
	flags.erase("dance_lesson_done")
	# The Coastal Path's lessons became attack, defend, potions and sling (Kit and Mae swapped lessons; Ranger Holt's
	# ring lesson went to the Codex). Whoever beat Mae, or finished the path, has the Codex.
	for pair in [["lesson_screen", "lesson_attack"], ["lesson_turns", "lesson_defend"], ["lesson_slingshot", "lesson_potions"], ["lesson_items", "lesson_sling"]]:
		if flag(pair[0]) and not flags.has(pair[1]):
			set_flag(pair[1])
	if not flags.has("has_codex") and (flag("lesson_sling") or flag("tutorial_done")):
		set_flag("has_codex")
		set_flag("codex_seen_codex")
	# the tips trainers used to give are the Codex's to explain now: what you were told is not told again
	for k in flags.keys():
		if String(k).begins_with("battle_tip_") and flags[k]:
			var topic := String(k).trim_prefix("battle_tip_")
			set_flag("codex_seen_" + ("move" if topic == "shift" else topic))
	# Jasper's road gate became the dry river (docs/dustwell-water-arc.md): a journey already past Dustwell had the well
	# mended, Water learned and the band freed along the way.
	if not flags.has("well_restored") and (visited.has("sundown") or flag("met_sheriff") or flag("dance_shoes_returned")):
		for f in ["learned_water", "dale_freed", "well_dam_dale", "well_dam_source", "well_restored", "band_freed"]:
			set_flag(f)
		for i in 5:
			set_flag("beaver_defeated_%d" % i)
	if flag("well_dam_dale") or flag("well_restored"):
		set_flag("dale_heard")
	# (23 November 2026: Dale's lesson in Water fills the well's ravines and the well itself; Torrent is only the river's
	# now. A journey that heard Dale out before then has its well flowing.)
	if flag("dale_heard"):
		set_flag("well_restored")
	# The town well's padlock: a journey that had already been down the well finds it unlocked.
	if flag("well_restored") or flag("well_beaver_0") or flag("beaver_defeated_0") or String(d.get("map_id", "")).begins_with("dustwell#7"):
		set_flag("well_unlocked")
	# Slim guards the well's first ladder until he's cleared. A journey saved down the well before he did may be past
	# him already, so it isn't shut in behind him.
	if not d.get("slim_gate", false) and flag("convict_found") and String(d.get("map_id", "")).begins_with("dustwell#7"):
		set_flag("slim_passed")
	# The caves' redesign (3 December 2026): one stone per element, and a stone channels the gift rather than ranking
	# it. The temple's old rank 2 Tide Stone is gone; a journey that carried it keeps a Water Stone instead.
	if not d.get("single_stones", false):
		if item_count("tide_stone") > 0:
			inventory["water_stone"] = maxi(1, item_count("water_stone"))
			inventory.erase("tide_stone")
		# A journey that learned water spells before stones existed keeps them working.
		var learned_any := false
		for s in ["water", "torrent", "ice", "blizzard"]:
			if flag("learned_" + s) or d.get("known_spells", []).has(s):
				learned_any = true
				break
		if learned_any and not has_stone("water"):
			inventory["water_stone"] = 1
	if not flags.has("river_restored") and not BuildEdition.is_demo() and (
		visited.has("sundown") or flag("met_sheriff") or flag("dance_shoes_returned")
			or flag("well_restored") and String(d.get("map_id", "")).get_slice("#", 0) == "route4"):
		set_flag("river_restored")
	flags.erase("dance_shoes_returned")
	flags.erase("dance_shoes_asked")
	inventory.erase("dance_shoes")
	locker.erase("dance_shoes")
	if gear.get("feet") == "dance_shoes":
		gear["feet"] = ""
	if courier_request.has("items"):
		courier_request["items"].erase("dance_shoes")
	map_id = d.get("map_id", "caccoon")
	# (Scout Bram now stands in the Cove's road out until he's seen you off: a journey saved past him already was)
	if not flags.has("bram_sendoff") and flag("has_starter") and (not map_id.begins_with("caccoon") or flag("tutorial_done") or visited.size() > 1):
		set_flag("bram_sendoff")
	var p: Array = d.get("pos", [-1, -1])
	pos = Vector2i(int(p[0]), int(p[1]))
	# Routes are absent from visited. Claimed chest flags survive even when the player saved in town.
	if map_id.begins_with("route6#") or flags.keys().any(func(k): return String(k).begins_with("chest_route6#")):
		var maps := load("res://scripts/world/map_loader.gd")
		var old_cave: String = maps.interior_of("route6", "hideout")
		var well: String = maps.interior_of("dustwell", "hideout")
		if old_cave != "" and well != "":
			if map_id == old_cave:
				map_id = well
				pos = Vector2i(-1, -1)
			for i in 5:
				var old_chest := "chest_%s_%d" % [old_cave, i]
				if flag(old_chest):
					set_flag("chest_%s_%d" % [well, i])
					flags.erase(old_chest)
	# The marina adds sea west of the old map. Keep existing saves on their original town/beach tile.
	if map_id == "shellhaven" and pos.x >= 0 and not flags.has("shellhaven_west_marina"):
		pos.x += WorldDB.SHELLHAVEN_WEST_PADDING
	flags["shellhaven_west_marina"] = true
	# Scaraba grew 14 rows on its north side for the castle, between the gate and the old streets: a game saved in
	# town before then moves down with its street (not one standing on the gate, which stayed where it was)
	if map_id == "sundown" and not flags.has("scaraba_castle_rows") and pos.y >= 2 and not (pos.y == 2 and pos.x in [14, 15]):
		pos.y += 14
	flags["scaraba_castle_rows"] = true
	_scaraba_route()
	_valkoog_road()
	_continuous_desert()
	var fc: Array = d.get("facing", [0, 1])
	facing = Vector2i(int(fc[0]), int(fc[1]))
	_kelpwick_hut_rooms()
	explored = d.get("explored", [])
	if not d.has("explored"):
		_explored_from_flags()
	if map_id == "kelpwick" and pos.x >= 0 and not flags.has("kelpwick_tower_grove"):
		pos.y += WorldDB.KELPWICK_NORTH_PADDING
	flags["kelpwick_tower_grove"] = true
	last_center = d.get("last_center", "caccoon")
	if BuildEdition.is_demo():
		visited = visited.filter(func(id): return BuildEdition.allows_map(String(id)))
		if not BuildEdition.allows_map(map_id):
			map_id = "dustwell"
			pos = Vector2i(-1, -1)
		if not BuildEdition.allows_map(last_center):
			last_center = "caccoon"
	seen = d.get("seen", {})
	caught = d.get("caught", {})
	play_time = float(d.get("play_time", 0.0))
	# A journey from before the Codex existed: past VETERAN_TIME it says it's switching its tips off at its first chance
	# (Codex.veteran); a younger one keeps them on. Either way it's decided once, and Settings can change it.
	codex_veteran = false
	if not flags.has("codex_off"):
		if play_time >= VETERAN_TIME and flag("has_codex"):
			codex_veteran = true
		else:
			flags["codex_off"] = false
	steps = int(d.get("steps", 0))
	eggs = []
	for e in d.get("eggs", []):
		eggs.append({"race": int(e["race"]), "kind": String(e["kind"]), "ghost": bool(e.get("ghost", false))})
	shards = int(d.get("shards", 0))
	shards_spent = int(d.get("shards_spent", 0))
	max_shield = maxi(SHIELD_START, int(d.get("max_shield", 0)))
	shield = max_shield
	grand_shield = bool(d.get("grand_shield", false))
	trainer_level = int(d.get("trainer_level", 1))
	trainer_xp = int(d.get("trainer_xp", 0))
	# spells: saves from before them start with none, apart from what the story already taught (learned_<id> flags)
	known_spells = []
	var ks: Array = d.get("known_spells", SpellDB.SPELLS.keys().filter(func(id): return flag("learned_" + String(id))))
	for id in ks:
		var sid := String(id)
		if SpellDB.exists(sid) and not known_spells.has(sid) and spells_of(SpellDB.element(sid)).size() < SpellDB.MAX_PER_ELEMENT:
			known_spells.append(sid)
	if not known_spells.is_empty():
		set_flag("trainer_mp_unlocked")
	trainer_mp = clampi(int(d.get("trainer_mp", trainer_max_mp())), 0, trainer_max_mp())
	ring_side = int(d.get("ring_side", 0))
	preferred_ring_side = clampi(int(d.get("preferred_ring_side", -1)), -1, 3)
	ladder = {}
	var ld: Dictionary = d.get("ladder", {})
	for k in ld:
		ladder[int(k)] = (ld[k] as Array).map(func(x): return int(x))
	if int(d.get("ladder_roster", 1)) < 2:
		for rank in range(1, 6):
			if (ladder.get(rank, []) as Array).has(0) and ladder[rank].has(1) and ladder[rank].has(2) and not ladder[rank].has(3):
				ladder[rank].append(3)
	# saves from before the battle ring: room for the beasts already carried
	beast_slots = int(d.get("beast_slots", clampi(party.size(), BEAST_SLOTS_START, PARTY_MAX)))
	fix_ring()
	# last: it reads the crests, summons, bag and spells loaded above
	_scaraba_castle_saves()
	return true


## Play time as hours:minutes:seconds.
func time_text(seconds := -1.0) -> String:
	var t := int(play_time if seconds < 0.0 else seconds)
	return "%d:%02d:%02d" % [t / 3600, (t / 60) % 60, t % 60]
