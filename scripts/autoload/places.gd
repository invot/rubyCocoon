extends Node
## Everything that happens inside buildings: shops, Beast Centers, arenas, temples and attractions.

const ScarabaTown = preload("res://scripts/story/scaraba_town.gd")
const DesertCrossing = preload("res://scripts/world/desert_crossing.gd")
const ItemDB = preload("res://scripts/data/item_db.gd")
const Ring = preload("res://scripts/core/ring.gd")
const LadderDB = preload("res://scripts/data/ladder_db.gd")
const MoveDB = preload("res://scripts/data/move_db.gd")
const SongDB = preload("res://scripts/data/song_db.gd")
const RaceDB = preload("res://scripts/data/race_db.gd")
const WorldDB = preload("res://scripts/data/world_db.gd")
const Beasts = preload("res://scripts/core/beasts.gd")
const PixelArt = preload("res://scripts/gfx/pixel_art.gd")
const UIKit = preload("res://scripts/ui/ui_kit.gd")
const MapGen = preload("res://scripts/world/map_gen.gd")
const Elements = preload("res://scripts/data/elements.gd")
const ChatterDB = preload("res://scripts/data/chatter_db.gd")
const Phone = preload("res://scripts/world/phone.gd")
const ScarabaCastle = preload("res://scripts/story/scaraba_castle.gd")

const KENNEL_KEEPER := "Kennel Keeper Pip"
const KEEPERS := {
	"center": "Nurse Clover", "apothecary": "Apothecary Fen", "beast_gear": "Outfitter Hale",
	"trainer_gear": "Outfitter Juniper", "bookstore": "Librarian Quill", "cafe": "Barista Pim",
	"dojo": "Sensei Okra", "museum": "Curator Bell", "music_hall": "Maestro Lyre", "fortune": "Madame Opal",
	"electronics": "Volt", "skytower": "Skykeeper Aria", "music_shop": "Maestro Clef",
}
const SHIELD_COST := 5
## Beast Center offers; arena hosts and masters are not egg buyers.
const EGG_PRICES := {"normal": 100, "ghost": 200, "legendary": 500}
const MAX_SHIELD := 4
const FLIGHT_COST := 120
const FLY_LEVEL := 40


## Counter staff share their established dialogue names, including the regional shop fronts.
func keeper_names(building: Dictionary) -> Array:
	var shop := String(building.get("shop", ""))
	var names := [String(KEEPERS.get(shop, ""))]
	if shop == "arena":
		names.append("Arena Host")
	if building.get("hotel", false):
		names.append("Hotel Mariposa")
	if building.get("frontier", "") == "saloon":
		names.append("Barkeep Dusty")
	return names


func _tier(town: String) -> int:
	if WorldDB.is_town(town):
		return WorldDB.town_tier(town)
	var i := WorldDB.ROUTES.keys().find(town)
	return maxi(0, i)


func open(b: Dictionary, world) -> void:
	var town: String = b.get("town", world.map_id)
	var tier := _tier(town)
	var shop: String = b["shop"]
	if b.get("hotel", false):
		await Story.say(["A reservation? No, I don't see your name. We are rather particular about our guests.",
			"You may look around the public rooms. Do try not to drip on the marble."], "Hotel Mariposa")
		return
	if town == "kelpwick" and shop == "beast_gear":
		await Story.say(["Just the essentials here. We keep our prices low for the village."], "Outfitter Hale")
		await shop_loop(b["name"], ["minor_potion", "potion", "remedy_herb", "worm_bait"] + ItemDB.stock("gear", 1, town + ":basic", 4), 0.7)
		return
	if town == "shellhaven" and shop == "apothecary":
		await Story.say(["Welcome to Pearl Coast Boutique. Fine travel goods, selected for our resort guests."], "Apothecary Fen")
		await shop_loop(b["name"], apothecary_stock(tier, town) + ItemDB.stock("tgear", tier, town + ":boutique", 5), 1.4)
		return
	match shop:
		"center":
			await beast_center(town)
		"apothecary":
			await Story.say(["Welcome! Potions, remedies, and a few things that go boom."], KEEPERS[shop])
			await shop_loop(b["name"], apothecary_stock(tier, town) + bait_stock(town))
		"electronics":
			await electronics(b)
		"skytower":
			await skytower_desk()
		"cafe":
			if b.get("frontier", "") == "saloon":
				# Dustwell's saloon: the same snacks over a bar (and word of where Slim went: Story.saloon_news)
				await Story.say(["Howdy, partner! Sit a spell. Sarsaparilla for you, snacks for your beasts."], "Barkeep Dusty")
				await Story.saloon_news()
			else:
				await Story.say(["Welcome to La Perla. Enjoy our chef's island tasting menu with a view of the sea." if town == "shellhaven" else "Welcome! Our snacks give beasts a boost in battle."], KEEPERS[shop])
			await shop_loop(b["name"], ["spicy_bun", "mint_tea", "honey_cake"])
		"beast_gear":
			await Story.say(["Gear for your beasts! Some pieces even teach them new tricks."], KEEPERS[shop])
			await shop_loop(b["name"], ItemDB.stock("gear", tier, town + ":bg", 8) + bait_stock(town))
		"trainer_gear":
			await Story.say(["Boots, hats, flutes... everything a trainer needs!"], KEEPERS[shop])
			await shop_loop(b["name"], ItemDB.stock("tgear", tier, town + ":tg", 7))
		"bookstore":
			if town == "caccoon":
				await library()
			else:
				await bookstore(b, town, tier)
		"arena":
			await arena(b, town)
		"dojo":
			await dojo()
		"museum":
			await museum()
		"music_hall":
			await music_hall()
		"music_shop":
			await music_shop()
		"fortune":
			await fortune()
		"house":
			await house(b)


# ================================================================ shops
func give_world_map() -> void:
	if GameState.has_world_map():
		return
	GameState.set_flag("world_map")
	Sfx.play("item")
	UI.toast("Received the World Map!", "icon_map")


## The public library gives a permanent map, independently of egg and flute progress.
func library() -> void:
	if not GameState.has_world_map():
		await Story.say(["Heading out into the world? Take a map. Every traveler should have one."], KEEPERS["bookstore"])
		give_world_map()
		await Story.say(["Open Start and choose Map. Pick a place or a trail to see its name. You'll need this map to fly, too."], KEEPERS["bookstore"])
	else:
		await Story.say(["Your map has room for a whole journey. Shall we spread it out?"], KEEPERS["bookstore"])
		if await UI.choose("Cocoon Cove Library", ["Read world map"], {"cancel_button": true}) == 0:
			await Menus.world_map()


func shop_loop(title: String, stock: Array, price_scale := 1.0) -> void:
	while true:
		var c: int = await UI.choose("%s   (%d gold)" % [title, GameState.gold], ["Buy", "Sell"], {"anchor": "right", "width": 320, "cancel_button": true})
		if c == 0:
			await _buy(stock, price_scale)
		elif c == 1:
			await _sell()
		else:
			return


func _buy(stock: Array, price_scale := 1.0) -> void:
	var last := 0
	while true:
		var items := []
		for id in stock:
			var it := ItemDB.get_item(id)
			var p := GameState.price(int(round(int(it["price"]) * price_scale)))
			var have := GameState.item_count(id)
			var desc: String = it.get("desc", "")
			if it["kind"] in ["gear", "tgear"]:
				desc += "\nEquipment. You own: %d" % have
			else:
				desc += "\nYou have: %d" % have
			items.append({"text": it["name"], "right": "%d g" % p, "desc": desc, "disabled": p > GameState.gold})
		var c: int = await UI.choose("Buy   —   %d gold" % GameState.gold, items, {"start": last, "width": 520})
		if c < 0:
			return
		last = c
		var id2: String = stock[c]
		var price := GameState.price(int(round(int(ItemDB.get_item(id2)["price"]) * price_scale)))
		if GameState.gold < price:
			Sfx.play("error")
			continue
		if GameState.add_item(id2) > 0:
			UI.toast("Your bag is full.")
			Sfx.play("error")
			continue
		GameState.gold -= price
		Sfx.play("buy")
		UI.toast("Bought %s" % ItemDB.item_name(id2), "item:" + id2, "bought:" + id2)


func _sell() -> void:
	while true:
		var ids := []
		var items := []
		for id in GameState.inventory:
			var it := ItemDB.get_item(id)
			if int(it.get("price", 0)) <= 0:
				continue
			ids.append(id)
			items.append({"text": "%s  x%d" % [it["name"], GameState.item_count(id)], "right": "%d g" % (int(it["price"]) / 2), "desc": it.get("desc", "")})
		if ids.is_empty():
			await Story.say(["You have nothing to sell."])
			return
		var c: int = await UI.choose("Sell   —   %d gold" % GameState.gold, items, {"width": 520})
		if c < 0:
			return
		var id2: String = ids[c]
		GameState.remove_item(id2)
		GameState.gold += int(ItemDB.get_item(id2)["price"]) / 2
		Sfx.play("buy")
		UI.gold(int(ItemDB.get_item(id2)["price"]) / 2)


## The fishing bait sold in a town (ItemDB "sold_in"): worms on the islands, lures further on.
func bait_stock(town: String) -> Array:
	var out := []
	for id in ItemDB.ITEMS:
		if ItemDB.ITEMS[id]["kind"] == "bait" and town in ItemDB.ITEMS[id].get("sold_in", []):
			out.append(id)
	return out


## Care items (healing, cures, revives) plus a seeded selection of battle items for the trainer.
func apothecary_stock(tier: int, town: String) -> Array:
	var care := []
	var battle := []
	var spirit := []
	for id in ItemDB.ITEMS:
		var it: Dictionary = ItemDB.ITEMS[id]
		if it["kind"] != "use" or int(it["tier"]) > tier:
			continue
		if int(it["tier"]) >= 10 and tier < 12:
			continue
		if (it.has("mp") or it.has("mp_pct")) and not it.has("heal"):
			spirit.append(id)
		elif ItemDB.battle_kind(id) == "care" and not it.has("buff"):
			care.append(id)
		elif not it.has("incense") and not it.get("xp_level", false):
			battle.append(id)
	# late shops drop the weakest potions
	while care.size() > 6:
		care.remove_at(0)
	var rng := RandomNumberGenerator.new()
	rng.seed = (town + ":apo").hash()
	var picked := []
	var by_kind := {}
	for id in battle:
		var k := ItemDB.battle_kind(id)
		if not by_kind.has(k):
			by_kind[k] = []
		by_kind[k].append(id)
	# at least one of each kind, newest first, then random extras
	for k in by_kind:
		var list: Array = by_kind[k]
		picked.append(list[list.size() - 1 - rng.randi_range(0, mini(1, list.size() - 1))])
	var rest := battle.filter(func(x): return not picked.has(x))
	while picked.size() < 5 and not rest.is_empty():
		picked.append(rest.pop_at(rng.randi_range(0, rest.size() - 1)))
	if tier >= 1:
		picked.append("calm_incense")
	return care + spirit.slice(maxi(0, spirit.size() - 2)) + picked


## Which of the beasts with you already know a tome's move, and which can learn it.
func _tome_who(mv: String) -> String:
	var know := []
	var learn := []
	for x in GameState.party:
		if x.known.has(mv):
			know.append(x.nickname)
		elif x.can_learn(mv):
			learn.append(x.nickname)
	return "\nKnows it already: %s\nCan learn it: %s" % [", ".join(know) if not know.is_empty() else "none",
		", ".join(learn) if not learn.is_empty() else "none"]


func bookstore(b: Dictionary, town: String, tier: int) -> void:
	await Story.say(["Each tome teaches a beast a new move. A beast can only learn moves of its own element... or of its lineage!"], KEEPERS["bookstore"])
	var stock := ItemDB.tome_stock(tier, town + ":books")
	while true:
		var items := []
		for id in stock:
			var it := ItemDB.get_item(id)
			var p := GameState.price(int(it["price"]))
			items.append({"text": it["name"], "right": "%d g" % p, "desc": it["desc"] + _tome_who(it["move"]), "disabled": p > GameState.gold})
		var c: int = await UI.choose("Bookstore   —   %d gold" % GameState.gold, items, {"width": 560})
		if c < 0:
			return
		var tome := ItemDB.get_item(stock[c])
		var mv: String = tome["move"]
		var price := GameState.price(int(tome["price"]))
		var learners := GameState.party.filter(func(x): return x.can_learn(mv) and not x.known.has(mv))
		if learners.is_empty():
			await Story.say(["None of the beasts with you can learn %s." % MoveDB.get_move(mv)["name"]], KEEPERS["bookstore"])
			continue
		var who = await Menus.pick_beast("Who should learn %s?" % MoveDB.get_move(mv)["name"], learners)
		if who == null:
			continue
		GameState.gold -= price
		Sfx.play("buy")
		await Menus.teach(who, mv)


# ================================================================ beast center
func beast_center(town: String) -> void:
	if WorldDB.is_town(town):
		GameState.last_center = town
	var greeting := ["Welcome to the Beast Center! I hatch eggs, and I look after storage and the merge altar.",
		"Healing's self-service: the font along the back. Beasts looking for a new home are at the kennel barns, out on the roads!"]
	if town == "gravenmoor" and GameState.flag("ghost_merge"):
		greeting = ["Come in out of that fog! If a defeated ghost leaves a Shadow Egg, bring it to me. I can hatch it for you.",
			"I can merge ghost beasts now, too. So can the other Beast Centers. Beaten ghosts sometimes leave Shadow Eggs, and I can hatch those too."] + greeting
	await Story.say(greeting, KEEPERS["center"])
	if not GameState.eggs.is_empty() and GameState.party.is_empty():
		await hatchery()
	while true:
		var items := [
			{"text": "Hatchery", "right": "%d" % GameState.eggs.size(), "desc": "Hatch the eggs you're carrying in the incubator. Hatchlings start at Lv 1."},
			{"text": "Drop off a beast", "desc": "Put one of the beasts you carry in your storage. It's healed while it rests."},
			{"text": "Pick up beast", "desc": "Take beasts out of your storage, shared with every Beast Center and kennel. (%d in storage)" % GameState.storage.size()},
			{"text": "Merge altar", "desc": "Merge two beasts in their final form, at their level limit, into one stronger beast."},
			{"text": "Sell eggs", "desc": "Sell spare beast eggs for gold."},
		]
		var c: int = await UI.choose("Beast Center", items, {"anchor": "right", "width": 340, "cancel_button": true})
		match c:
			0:
				await hatchery()
			1:
				await center_drop_off(KEEPERS["center"])
			2:
				await pick_up(KEEPERS["center"])
			3:
				await merge_altar(false)
			4:
				await sell_eggs()
			_:
				return


## The self-service healing machine in every Beast Center.
func heal_machine(world) -> void:
	var source: Node3D = world.machines.get("healer", {}).get("node", null) if is_instance_valid(world) else null
	if GameState.party.is_empty():
		Sfx.play("error")
		await UI.say(["No beasts detected. Please bring your beasts for healing."], "Automated Voice", null, source)
		return
	if not await UI.ask("Free healing, any time! Shall I restore your beasts?", "Automated Voice", "Yes", "No", source):
		return
	await Story.say(["You place your beasts in the chamber..."])
	if world != null and is_instance_valid(world) and world.has_method("play_heal_fx"):
		await world.play_heal_fx(GameState.party.size())
	else:
		Sfx.play("heal")
	GameState.heal_party()
	for x in GameState.storage:
		x.heal_full()
	Sfx.play("levelup")
	await Story.say(["Ding! Your beasts pop out fully healed and fizzing with energy!"])


## Shadow eggs are Ghost; radiant eggs retain their guardian's element.
func egg_element(egg: Dictionary) -> String:
	if egg.get("ghost", false) or egg.get("kind", "") == "ghost":
		return "ghost"
	return RaceDB.element(int(egg["race"]))


## Zero means this buyer won't buy it. Only Beast Centers buy eggs.
func egg_offer(egg: Dictionary, town := "") -> int:
	if town != "":
		return 0
	return EGG_PRICES.get(String(egg.get("kind", "")), EGG_PRICES["normal"])


func has_eggs_to_sell(town := "") -> bool:
	return GameState.eggs.any(func(egg): return egg_offer(egg, town) > 0)


func sell_eggs(town := "") -> void:
	if town != "":
		return
	var buyer: String = KEEPERS["center"]
	while true:
		var items := []
		var indices := []
		for i in GameState.eggs.size():
			var egg: Dictionary = GameState.eggs[i]
			var offer := egg_offer(egg, town)
			if offer > 0:
				items.append({"text": GameState.egg_name(egg), "right": "%d gold" % offer,
					"desc": "%s offers %d gold for this egg." % [buyer, offer]})
				indices.append(i)
		if items.is_empty():
			await Story.say(["You have no eggs to sell."], buyer)
			return
		var confirm_sale := func(choice: int, panel: Control) -> bool:
			var picked: Dictionary = GameState.eggs[indices[choice]]
			return await UI.confirm_hud("Sell %s for %d gold?" % [GameState.egg_name(picked), egg_offer(picked, town)], panel)
		var c: int = await UI.choose("Sell which egg?  ·  %d gold" % GameState.gold, items,
			{"width": 460, "confirm_pick": confirm_sale})
		if c < 0:
			return
		var index: int = indices[c]
		var egg: Dictionary = GameState.eggs[index]
		var offer := egg_offer(egg, town)
		var name := GameState.egg_name(egg)
		GameState.eggs.remove_at(index)
		GameState.gold += offer
		Sfx.play("item")
		UI.toast("Sold %s for %d gold." % [name, offer])


func hatchery() -> void:
	if GameState.eggs.is_empty():
		await Story.say(["You aren't carrying any eggs. Defeated wild beasts sometimes leave one behind!"], KEEPERS["center"])
		return
	while not GameState.eggs.is_empty():
		var items := []
		for e in GameState.eggs:
			var desc := "Something stirs inside..."
			match String(e["kind"]):
				"legendary":
					desc = "It glows with incredible power. A temple guardian's egg!"
				"ghost":
					desc = "Cold to the touch. Shadows swirl beneath the shell."
				_:
					desc = "A %s egg. It's warm and wobbly." % String(e["kind"])
			items.append({"text": GameState.egg_name(e), "right": String(e["kind"]).to_upper(),
				"icon": GameState.EggLooks.icon(e), "desc": desc})
		var c: int = await UI.choose("Hatch which egg?", items, {"width": 460})
		if c < 0:
			return
		var egg: Dictionary = GameState.eggs[c].duplicate(true)
		var b := GameState.hatch(c)
		var first := not GameState.flag("has_starter")
		GameState.set_flag("has_starter")
		await UI.beast_cinematic("hatch", b.growth_look(), {}, egg)
		var lines := ["%s hatched from the egg! It's Lv 1, so train it up with care." % b.nickname]
		if first:
			lines.append("Your very first beast! Show Scout Bram on the east road." if GameState.has_world_map() else "Your very first beast! Pick up a free map from the library before you see Scout Bram on the east road.")
			lines.append("If your beasts ever get tired, rest them at the healing font over there. It's free!")
		if RaceDB.is_legendary(b.race):
			lines.append("A legendary beast! When it merges, about 80% of the child will come from it.")
		await Story.say(lines, KEEPERS["center"])
		await keep_or_store(b, KEEPERS["center"])


## Beast storage (Nurse Clover, the reliquary, Pip at the kennels): one storage for the whole land, arranged on the
## same screen as the book's Beasts page. Beasts that go into storage are healed.
func storage() -> void:
	await Menus.storage_screen()


## Puts a beast you carry into your storage (healed), keeping at least one with you.
func store_beast(b, keeper: String) -> bool:
	if GameState.party.size() <= 1:
		await Story.say(["You need to keep at least one beast with you."], keeper)
		return false
	if GameState.ring_move(b, {"store": GameState.storage.size()}) != "":
		return false
	b.heal_full()
	Sfx.play("pickup")
	await Story.say(["%s is resting in your storage, good as new. Pick it up at any Beast Center or kennel." % b.nickname], keeper)
	return true


## Beast Centers: drop off a beast you carry into your storage (Centers don't take beasts for adoption).
func center_drop_off(keeper: String) -> void:
	if GameState.party.size() <= 1:
		await Story.say(["You need to keep at least one beast with you."], keeper)
		return
	var b = await Menus.pick_beast("Put which beast in your storage?", GameState.party)
	if b != null:
		await store_beast(b, keeper)


## Taking beasts out of your storage: the storage screen, where they're placed on your ring (or swapped).
func pick_up(keeper: String) -> void:
	if GameState.storage.is_empty():
		await Story.say(["Your storage is empty. Drop a beast off here or at a Beast Center, and it'll wait for you."], keeper)
		return
	await storage()


## A beast that has just come to you (hatched, or adopted at a kennel), already added by GameState.add_beast. With a
## free ring spot for it, you choose to keep it with you or store it; otherwise it's told it went to storage.
## Returns "party" or "storage".
func keep_or_store(b, keeper: String) -> String:
	if GameState.storage.has(b):
		await Story.say(["There's no free spot on your battle ring for %s, so it was placed in storage. Swap your beasts at any Beast Center or kennel." % b.nickname], keeper)
		return "storage"
	if GameState.party.size() <= 1:
		return "party"
	if await Story.ask("Keep %s with you on your ring's %s, or send it to storage?" % [b.nickname, Ring.slot_name(b.slot)], keeper, "Keep", "Store"):
		return "party"
	GameState.ring_move(b, {"store": GameState.storage.size()})
	b.heal_full()
	UI.toast("%s was stored." % b.nickname, b)
	return "storage"


func merge_altar(temple: bool, keeper := "Nurse Clover") -> void:
	var ghost_ok := GameState.flag("ghost_merge")
	if GameState.all_beasts().is_empty():
		await Story.say(["You need beasts before you can merge them!"], keeper)
		return
	var ready := GameState.all_beasts().filter(func(x): return x.at_cap())
	if ready.size() < 2:
		await Story.say(["Merging needs two beasts in their final form that have reached their level limit.",
			"A beast grows into its final form at Lv %d, where Rank 1 beasts top out. Rank 2 tops out at Lv 60, Rank 3 at Lv 80, and so on." % RaceDB.EVOLVE[-1],
			"Beasts ready to merge right now: %d." % ready.size()], keeper)
		return
	await Story.say(["Choose two beasts. Their looks, moves, stats and passives will mix at random, and the new beast will rank up!"], keeper)
	var a = await Menus.pick_beast("First beast to merge", ready)
	if a == null:
		return
	var rest := ready.filter(func(x): return x != a)
	var b = await Menus.pick_beast("Merge %s with..." % a.nickname, rest, func(x): return Beasts.can_merge(a, x, ghost_ok))
	if b == null:
		return
	var why := Beasts.can_merge(a, b, ghost_ok)
	if why != "":
		await Story.say([why], keeper)
		return
	var rank: int = maxi(a.rank, b.rank) + 1
	if not await Story.ask("Merge %s and %s into one Rank %d beast? This can't be undone." % [a.nickname, b.nickname, rank], keeper):
		return
	var child := Beasts.merge(a, b, temple)
	GameState.replace_beast(a, child)
	GameState.remove_beast(b)
	if GameState.party.is_empty():
		GameState.storage.erase(child)
		child.slot = GameState.free_slot_for(child)
		GameState.party.append(child)
	GameState.fix_ring()
	GameState.caught[str(child.race)] = true
	await GameState.main.trigger_merge_cinematic(a.growth_look(), b.growth_look(), child.growth_look())
	await UI.show_beast(child, "A new beast is born: %s!" % child.nickname)
	var lines := ["%s and %s became %s! It is now Rank %d with a level limit of %d." % [a.nickname, b.nickname, child.nickname, child.rank, child.level_cap()]]
	if Beasts.dominance(a, b) != 0.5:
		lines.append("The legendary parent's blood ran strong: most of %s's traits came from it." % child.nickname)
	if child.element2 != "":
		lines.append("%s carries both %s! On your battle ring it can stand on the %s corner, or on either side, and fight with whichever of its elements faces the foe." % [child.nickname, child.element_text(), child.element_text()])
	await Story.say(lines, keeper)


# ================================================================ the kennel
## Kennel Keeper Pip: adopt a beast another trainer left behind, or leave one of yours for someone else to adopt.
func kennel(world, town: String) -> void:
	await Story.say(["Welcome to the kennel! Trainers leave beasts here when they can't keep them, and every one deserves a good home.",
		"There's a small adoption fee based on level. Or drop one of yours off: I'll keep it in your storage, or find it a kind new trainer."], KENNEL_KEEPER)
	while true:
		var c: int = await UI.choose("Kennel", [
			{"text": "Adopt a beast", "desc": "Give a beast a new home. Fees start at 40 gold, plus 2 per level after Lv 1."},
			{"text": "Drop off a beast", "desc": "Put one of yours in your storage, or up for adoption by another trainer."},
			{"text": "Pick up beast", "desc": "Take beasts out of your storage, shared with every Beast Center and kennel. (%d in storage)" % GameState.storage.size()}],
			{"anchor": "right", "width": 320, "cancel_button": true})
		if c == 0:
			var pens: Array = GameState.kennel(town)
			var items := []
			var idx := []
			for i in pens.size():
				var b = pens[i]["beast"]
				if b == null:
					continue
				var fee: int = 0 if pens[i]["yours"] else GameState.kennel_adoption_fee(b)
				var detail := "Yours: take it back for free." if pens[i]["yours"] else "Adoption fee: %d gold.%s" % [fee, " Not enough gold." if GameState.gold < fee else ""]
				items.append({"text": b.nickname, "right": "Free" if fee == 0 else "%d gold" % fee, "icon": PixelArt.beast_texture(b.genes),
					"desc": "%s: Lv %d %s, %s.\n%s" % [b.nickname, b.level, b.rank_stars(), b.element.capitalize(), detail]})
				idx.append(i)
			if items.is_empty():
				await Story.say(["The pens are empty right now. New arrivals turn up all the time, so check back later!"], "Kennel Keeper Pip")
				continue
			# Fit between the side controls even at the 1280x720 reference size, keeping full-sized rows and text.
			var width := 380 if UIKit.touch_ui() else 460
			var k: int = await UI.choose("Adopt which beast?\nYou have %d gold" % GameState.gold, items, {"width": width})
			if k >= 0:
				await kennel_pen(world, town, int(idx[k]))
		elif c == 1:
			await kennel_drop_off(world, town)
		elif c == 2:
			await pick_up(KENNEL_KEEPER)
		else:
			return


## A beast in pen `i` (or an empty pen).
func kennel_pen(world, town: String, i: int) -> void:
	var pens: Array = GameState.kennel(town)
	if i < 0 or i >= pens.size() or pens[i]["beast"] == null:
		await Story.say(["An empty pen with fresh straw. A new arrival should turn up soon."])
		return
	var b = pens[i]["beast"]
	var fee: int = 0 if pens[i]["yours"] else GameState.kennel_adoption_fee(b)
	await UI.show_beast(b, b.nickname)
	if pens[i]["yours"]:
		if not await Story.ask("%s is waiting here for a new trainer. Take it back?" % b.nickname, "Kennel Keeper Pip"):
			return
	else:
		if GameState.gold < fee:
			await Story.say(["The adoption fee for %s is %d gold. You have %d gold. Come back when you have enough!" % [b.nickname, fee, GameState.gold]], "Kennel Keeper Pip")
			return
		if not await Story.ask("Give %s, Lv %d, a new home for %d gold? You have %d gold." % [b.nickname, b.level, fee, GameState.gold], "Kennel Keeper Pip"):
			return
		# Check again after the confirmation before charging or changing the pen.
		if GameState.gold < fee:
			await Story.say(["You need %d gold to adopt %s." % [fee, b.nickname]], "Kennel Keeper Pip")
			return
	GameState.gold -= fee
	pens[i]["beast"] = null
	pens[i]["yours"] = false
	pens[i]["since"] = GameState.play_time
	b.heal_full()
	GameState.add_beast(b)
	b.origin = "trade"
	Sfx.play("capture")
	if world != null and is_instance_valid(world) and world.has_method("refresh_kennel"):
		world.refresh_kennel()
	await Story.say(["%s hops out of its pen and joins you! Take good care of it." % b.nickname], "Kennel Keeper Pip")
	await keep_or_store(b, "Kennel Keeper Pip")


func kennel_drop_off(world, town: String) -> void:
	if GameState.all_beasts().size() <= 1:
		await Story.say(["You'd be all alone! Keep your beast with you."], KENNEL_KEEPER)
		return
	var b = await Menus.pick_beast("Drop off which beast?", GameState.all_beasts())
	if b == null:
		return
	# Pip asks where it goes: your storage (only for one you carry) or up for adoption
	if GameState.party.has(b):
		var where: int = await UI.choose("Where should %s go?" % b.nickname, [
			{"text": "Your storage", "desc": "It rests in your storage, healed. Pick it up here, at another kennel or at any Beast Center."},
			{"text": "Up for adoption", "desc": "Another trainer gives it a new home. You can take it back for free until someone does."}],
			{"anchor": "right", "width": 320})
		if where < 0:
			return
		if where == 0:
			await store_beast(b, KENNEL_KEEPER)
			return
		if GameState.party.size() == 1:
			await Story.say(["That's the only beast you're carrying! Pick up another one from your storage first."], KENNEL_KEEPER)
			return
	if not await Story.ask("Leave %s here for another trainer to adopt? You won't get it back once someone takes it." % b.nickname, KENNEL_KEEPER):
		return
	var pens: Array = GameState.kennel(town)
	var slot := -1
	for i in pens.size():
		if pens[i]["beast"] == null:
			slot = i
			break
	if slot < 0:
		# the pens are full: the beast that's waited longest finds its new trainer first
		slot = 0
		for i in pens.size():
			if float(pens[i]["since"]) < float(pens[slot]["since"]):
				slot = i
	GameState.remove_beast(b)
	b.heal_full()
	b.abandoned = true
	pens[slot] = {"beast": b, "yours": true, "since": GameState.play_time}
	var gift: int = 20 + b.level * 5
	GameState.gold += gift
	Sfx.play("buy")
	if world != null and is_instance_valid(world) and world.has_method("refresh_kennel"):
		world.refresh_kennel()
	await Story.say(["%s settles into the straw. I'll find it a wonderful trainer, I promise." % b.nickname,
		"The kennel thanks you with %d gold for its keep... I mean, for your kindness!" % gift], "Kennel Keeper Pip")


## Aria calls out from the staffed desk on arrival, even if the player heads straight for the stairs.
func tower_map() -> void:
	if GameState.has_world_map():
		return
	await Story.say(["Just a moment! You'll need a map to fly with us.",
		"Here, take this one. It's on the house. Point to a town you've visited and our Hoobertus will take you there."], KEEPERS["skytower"])
	give_world_map()


## Skykeeper Aria's ticket desk in the Sky Tower's lobby.
func skytower_desk() -> void:
	await tower_map()
	# the first time, she gives you the company's number and how its couriers work (phone.gd: no calling it before)
	if not GameState.flag(Phone.SKYTOWER_FLAG):
		await Story.say(["Welcome to SkyTower Inc! First time with us? Then take our number. Any phone in the land can reach us.",
			"Call us, and one of our couriers comes flying to you on a Hoobertus. Just step outside, under open sky, and wait about thirty seconds.",
			"We can fly you to any town you've visited, at twice the tower fare. Or pick up items from your bag and put them in our locker for 20 gold.",
			"Or bring items from the locker to you. Deliveries are free! Up to twelve stacks a trip, handed over right where you stand.",
			"One request at a time, mind: a new call replaces the last one."], KEEPERS["skytower"])
		GameState.set_flag(Phone.SKYTOWER_FLAG)
		UI.top_bar.post("SkyTower Inc's number", null, {"sub": "Call them from any phone for a ride, pickup or delivery."})
	while true:
		var choice := await UI.choose("Sky Tower", ["Flight information", "Store items (free)"], {"cancel_button": true})
		if choice < 0:
			return
		if choice == 1:
			await load("res://scripts/ui/locker_screen.gd").open()
		else:
			await Story.say(["The Hoobertus is waiting on the roof. He'll carry you to any town you've visited for %d gold." % FLIGHT_COST,
				"All our towers share one free locker: 48 stacks, up to nine of an item per stack.",
				"Call our company from any phone for a courier ride, pickup or delivery.",
				"Raise an air beast of your own to Lv %d, and it'll carry you itself!" % FLY_LEVEL], KEEPERS["skytower"])



## The Hoobertus on the Sky Tower's roof flies you to any town you've visited.
func skytower(b: Dictionary) -> void:
	# Kelpwick's outdoor stair and saves on the roof can bypass the lobby.
	if not GameState.has_world_map():
		await Story.say(["Skykeeper Aria calls you down to the ticket desk for a map."])
		GameState.main.goto_map(b["interior"], "entry")
		return
	var town: String = b.get("town", GameState.map_id)
	await Story.say(["The Hoobertus ruffles its feathers and lowers a wing for you to climb aboard."])
	await fly_menu(town, FLIGHT_COST)


## Your own air beast (Lv FLY_LEVEL+) carrying you. Returns the beast or null.
func own_flyer():
	for x in GameState.party:
		if can_carry(x):
			return x
	return null


## Whether this beast is strong enough to fly you to a town (an air beast of Lv FLY_LEVEL+, awake).
func can_carry(x) -> bool:
	return x.element == "air" and x.level >= FLY_LEVEL and x.hp > 0


## All three flight services use the book's map. The courier takes off before the transition.
func pick_flight(here: String, cost: int, beast = null) -> String:
	if UI.auto:
		if not GameState.has_world_map() or GameState.gold < cost:
			return ""
		var dests := GameState.visited.filter(func(t): return t != here and WorldDB.is_town(t))
		if dests.is_empty():
			return ""
		var answer := await UI.choose("Fly to...", dests)
		return dests[answer] if answer >= 0 and answer < dests.size() else ""
	return await Menus.flight_map(here, cost, beast)


func fly_menu(here: String, cost: int, beast = null) -> bool:
	var dest := await pick_flight(here, cost, beast)
	if dest.is_empty():
		return false
	return await fly_to(dest, cost)


## Check the actual departure too, before spending gold or queuing a transition.
func fly_to(dest: String, cost := 0) -> bool:
	if not GameState.has_world_map() or not WorldDB.is_town(dest) or not GameState.visited.has(dest):
		return false
	if dest == GameState.map_id.get_slice("#", 0) or cost < 0 or GameState.gold < cost:
		return false
	GameState.gold -= cost
	Sfx.play("fly")
	await UI.flash(Color("#e8f8ff"), 2)
	GameState.main.goto_map(dest, "skytower")
	UI.toast("Flying to %s..." % WorldDB.map_name(dest), "town")
	return true


# ================================================================ electronics
## Shield points cost crystal shards; how many Volt can fit depends on your trainer level (GameState.shield_cap),
## which grows by beating trainers and climbing the arena ladder. A full shield opens the grand shield.
const GRAND_SHIELD_COST := 20


## Volt's crayon-eater scene (P10): only after the hero has seen a crayon statue in Riposo Valley.
func _volt_crayon(k: String) -> void:
	await Story.say(["Crayon statues? Person-sized? In Riposo Valley? Someone finally built the thing I've been joking about.",
		"It's wax, not rock. You don't cut wax. You eat it.",
		"My first eater chewed through a whole statue, then two boxes of crayons. Test pilot was a beast with a sweet tooth and no off switch.",
		"Here. It's a mouth on a motor. Face a crayon statue and press A, or just tap it. It'll do the rest, wrapper and all.",
		"Don't feed it candles. It gets ideas."], k)
	GameState.add_item("crayon_eater")
	UI.toast("Crayon Eater added to your bag. Face a crayon statue and press A, or tap it.", "pin")


func electronics(b: Dictionary) -> void:
	var k: String = KEEPERS["electronics"]
	if not GameState.flag("met_volt"):
		GameState.set_flag("met_volt")
		await Story.say(["Welcome to Sparkwire Electronics! I'm Volt.",
			"See that wrist band of yours? It's a shield emitter. Right now it holds %d point." % GameState.max_shield,
			"In a ring battle, if the beast in the middle of the side facing your foe goes down, they can come straight for you. Each shield point blocks one hit. Take a hit with none left, and it's lights out.",
			"I can add shield points. The better a trainer you are, the more I can fit: beat trainers and climb the arena ladder.",
			"Shield points are %d crystal shards each. Get all %d and I can build you something bigger." % [SHIELD_COST, MAX_SHIELD]], k)
	if GameState.flag("riposo_statues_seen") and GameState.item_count("crayon_eater") <= 0:
		await _volt_crayon(k)
	while true:
		var sh_cap := GameState.shield_cap()
		var can_sh := GameState.shards >= SHIELD_COST and GameState.max_shield < sh_cap
		var full := GameState.max_shield >= MAX_SHIELD
		var can_gr := full and not GameState.grand_shield and GameState.shards >= GRAND_SHIELD_COST
		var sh_desc := ""
		if full:
			sh_desc = "Your shield is fully upgraded!"
		elif GameState.max_shield >= sh_cap:
			sh_desc = "Shield %d / %d. Volt can't fit more until you're a Lv %d trainer (you're Lv %d)." % [GameState.max_shield, MAX_SHIELD, _level_for(func(): return GameState.shield_cap(), GameState.max_shield + 1), GameState.trainer_level]
		else:
			sh_desc = "Shield %d / %d. You have %d crystal shards." % [GameState.max_shield, MAX_SHIELD, GameState.shards]
		var gr_desc := "Once a battle, it covers all of your beasts against the first attack on them. Your own shield is separate."
		if GameState.grand_shield:
			gr_desc = "Fitted! " + gr_desc
		elif not full:
			gr_desc += " Needs all %d shield points first." % MAX_SHIELD
		else:
			gr_desc += " You have %d crystal shards." % GameState.shards
		var items := [
			{"text": "Add a shield point", "right": "%d shards" % SHIELD_COST, "disabled": not can_sh, "desc": sh_desc},
			{"text": "Add a grand shield", "right": "Fitted" if GameState.grand_shield else "%d shards" % GRAND_SHIELD_COST, "disabled": not can_gr, "desc": gr_desc},
			{"text": "Buy gadgets", "desc": "Nets, flash powder and tonics for the trainer's turn in battle."},
		]
		var c: int = await UI.choose("Sparkwire Electronics  ·  Shards %d  ·  Trainer Lv %d" % [GameState.shards, GameState.trainer_level], items, {"anchor": "right", "width": 460, "cancel_button": true})
		match c:
			0:
				if not can_sh:
					continue
				GameState.shards -= SHIELD_COST
				GameState.shards_spent += SHIELD_COST
				GameState.max_shield += 1
				GameState.recharge_shield()
				Sfx.play("levelup")
				await UI.flash(Color("#7af0ff"), 2)
				await Story.say(["Bzzt... click... done! Your shield now holds %d point%s." % [GameState.max_shield, "" if GameState.max_shield == 1 else "s"],
					"It recharges after every battle, so don't worry about wearing it out."], k)
			1:
				if not can_gr:
					continue
				GameState.shards -= GRAND_SHIELD_COST
				GameState.shards_spent += GRAND_SHIELD_COST
				GameState.grand_shield = true
				Sfx.play("levelup")
				await UI.flash(Color("#ffd86b"), 2)
				await Story.say(["Zzzap! That's a grand shield. The first attack that comes at your beasts in a battle, it takes for all of them.",
					"It's separate from your own shield, and it charges back up after every battle."], k)
			2:
				await shop_loop("Gadgets", ["sticky_snare", "haste_tonic", "smoke_bomb", "flash_powder", "stun_net", "fire_bomb", "gale_bomb"])
			_:
				return


## The lowest trainer level at which cap() reaches `want` (for "come back at Lv N").
func _level_for(cap: Callable, want: int) -> int:
	var keep := GameState.trainer_level
	var lv := keep
	while lv < GameState.TRAINER_LEVEL_MAX:
		lv += 1
		GameState.trainer_level = lv
		if int(cap.call()) >= want:
			break
	GameState.trainer_level = keep
	return lv


# ================================================================ what crests give
## Crests still to win for one more action of your own each battle turn (0 once you have them all).
func crests_to_next_action() -> int:
	var now := GameState.trainer_actions()
	return 0 if now >= GameState.MAX_TRAINER_ACTIONS else now * GameState.CRESTS_PER_ACTION - GameState.crest_count()


## The next crest threshold in a line, for the crest page, the journal and the arena hosts.
func crest_reward_line() -> String:
	var left := crests_to_next_action()
	if left == 0:
		return "Your crests give you %d actions a turn, the most there is." % GameState.trainer_actions()
	return "%d more crest%s: %d actions of your own each battle turn." % [left, "" if left == 1 else "s", GameState.trainer_actions() + 1]


# ================================================================ arena
## True while this town's arena master is held somewhere, so there is nobody to challenge (the castle chapter).
func leader_away(town: String) -> bool:
	return town == "sundown" and ScarabaCastle.arena_shut()


func _no_leader(leader: String) -> void:
	await Story.say(["%s is missing. There's nobody here to challenge until she's home." % leader], "Arena Host")


func arena(b: Dictionary, town: String) -> void:
	if not WorldDB.ARENAS.has(town):
		await Story.say(["The arena is closed for repairs."])
		return
	var a: Dictionary = WorldDB.ARENAS[town]
	var leader := "%s %s" % [a["title"], a["leader"]]
	# the host runs the ladder; the master takes challengers in person, in the hall round the end of the wall
	if not WorldDB.TOWNS.get(town, {}).get("shops", ["center"]).has("center"):
		# Kelpwick's great hut is its arena and its Beast Center both
		await Story.say(["Welcome to the great hut! I run the ladder of ring trainers. %s takes challengers by the ring." % leader,
			"The healing crystal in the lobby is free for any trainer. We're not a resort: nobody here charges for a rest."], "Arena Host")
	elif leader_away(town):
		await Story.say(["Welcome to the %s! I run the ladder of ring trainers. %s is missing, so nobody takes challengers in the hall for now." % [b["name"], leader]], "Arena Host")
	else:
		await Story.say(["Welcome to the %s! I run the ladder of ring trainers. %s takes challengers in person, in the hall round the end of the wall." % [b["name"], leader]], "Arena Host")
	if crests_to_next_action() > 0:
		await Story.say(["Crests count in battle, too. %s" % crest_reward_line()], "Arena Host")
	while true:
		var items := [
			{"text": "Arena ladder", "right": LadderDB.RANK_NAMES[_ladder_rank() - 1],
				"desc": "Climb the ladder of ring trainers. Beat every trainer of a rank to open the next; each rank you clear raises your trainer level (you're Lv %d) and earns a crystal shard." % GameState.trainer_level},
		]
		var c: int = await UI.choose(b["name"], items, {"anchor": "right", "width": 400, "cancel_button": true})
		if c < 0:
			return
		if GameState.alive_party().is_empty():
			await Story.say(["Your beasts need healing before they can battle!"], "Arena Host")
			continue
		if not await ladder():
			return


# ================================================================ arena ladder
## The highest rank open to you: every rank below it is cleared.
func _ladder_rank() -> int:
	var r := 1
	while r < LadderDB.RANKS and _rank_cleared(r):
		r += 1
	return r


func _rank_cleared(r: int) -> bool:
	return (GameState.ladder.get(r, []) as Array).size() >= LadderDB.count(r)


## The ladder: four trainers per rank tab, in roster order. Returns false after a battle
## you didn't win (you leave the arena).
func ladder() -> bool:
	var host := "Arena Host"
	if not GameState.flag("met_ladder"):
		GameState.set_flag("met_ladder")
		await Story.say(["The arena ladder! Ring trainers from all over battle here, rank by rank.",
			"Beat every trainer of your rank and the next rank opens up. Each rank you clear makes you a stronger trainer, and Volt at Sparkwire Electronics can fit a bigger shield on a stronger trainer.",
			"Ladder battles are ring battles to the end: knock out a side's middle beast, then break the trainer's shield!"], host)
	var page := _ladder_rank()
	while true:
		var top := _ladder_rank()
		page = clampi(page, 1, top)
		var items := []
		var refs := []
		for r in [page]:
			for i in LadderDB.count(r):
				var o := LadderDB.opponent(r, i)
				var beaten: bool = (GameState.ladder.get(r, []) as Array).has(i)
				var lv := 0
				for t in o["team"]:
					lv += int(t[1])
				lv /= maxi(1, o["team"].size())
				items.append({"text": "%s %s" % [o["cls"], o["name"]], "right": ("✓  " if beaten else "") + "Lv %d" % lv,
					"desc": "%s.  %d beasts, %d shield point%s; favours the %s side of the ring.  Prize: %d gold%s." % [LadderDB.rank_name(r), o["team"].size(),
						o["shield"], "" if int(o["shield"]) == 1 else "s", String(o["theme"]).capitalize(), int(o["reward"]) / (2 if beaten else 1), " (rematch)" if beaten else ""]})
				refs.append([r, i])
		var tabs := LadderDB.RANK_NAMES.slice(0, top)
		var c: int = await UI.choose("Arena ladder", items, {"width": 560, "rows": 4, "tabs": tabs, "tab": page - 1, "cancel_button": true})
		if c <= -2:
			page = -c - 1
			continue
		if c < 0:
			return true
		if GameState.alive_party().is_empty():
			await Story.say(["Your beasts need healing before they can battle!"], host)
			continue
		var r2: int = refs[c][0]
		var i2: int = refs[c][1]
		var o2 := LadderDB.opponent(r2, i2)
		var again: bool = (GameState.ladder.get(r2, []) as Array).has(i2)
		var res := await Story.trainer_battle({"name": o2["name"], "cls": o2["cls"], "team": o2["team"], "arena": true, "look": o2["look"],
			"shield": o2["shield"], "reward": int(o2["reward"]) / (2 if again else 1), "defeat": "Well fought! See you higher up the ladder."})
		if res != "win":
			return false
		if again:
			continue
		var beaten2: Array = (GameState.ladder.get(r2, []) as Array).duplicate()
		beaten2.append(i2)
		GameState.ladder[r2] = beaten2
		if _rank_cleared(r2):
			Sfx.play("levelup")
			var before_shield := GameState.shield_cap()
			GameState.reach_trainer_level(r2 + 1)
			GameState.shards += 1
			var lines := ["You've cleared %s of the arena ladder!" % LadderDB.rank_name(r2),
				"You're a Lv %d trainer now. Here's a crystal shard for your trouble. (%d in your bag)" % [GameState.trainer_level, GameState.shards]]
			if GameState.shield_cap() > before_shield:
				lines.append("Volt at Sparkwire Electronics in Bellerive can now fit you with another shield point.")
			lines.append("%s is open!" % LadderDB.rank_name(r2 + 1) if r2 < LadderDB.RANKS else "You've conquered every rank! Come back for a rematch any time.")
			await Story.say(lines, host)
	return true


## The leader fight. Returns the battle result.
func arena_challenge(town: String) -> String:
	var a: Dictionary = WorldDB.ARENAS[town]
	var leader := "%s %s" % [a["title"], a["leader"]]
	var beaten: bool = GameState.crests.has(a["crest"])
	var song := SongDB.get_song(a["song"])
	if leader_away(town):
		await _no_leader(leader)
		return "skip"
	if town == "sundown" and not beaten and not GameState.flag("sable_trainers_home"):
		# Sable won't fight while her three juniors are missing (scaraba_town.gd)
		await ScarabaTown.sable_waits(leader)
		return "skip"
	if GameState.alive_party().is_empty():
		var healer := "the Beast Center" if WorldDB.TOWNS.get(town, {}).get("shops", ["center"]).has("center") else "the machine in the corner"
		await Story.say(["Your beasts can barely stand. Heal them at %s first!" % healer], leader)
		return "skip"
	if not beaten and await _lessons_first(town, leader):
		return "skip"
	var team := []
	for t in a["team"]:
		team.append([t[0], int(t[1]) + (6 if beaten else 0), false])
	await Story.say([String(a.get("intro", "So you're the trainer from Cocoon Cove. Show me your bond with your beasts!")) if not beaten else "Back for more? Let's go!"], leader)
	var res := await Story.trainer_battle({"name": a["leader"], "cls": a["title"], "team": team, "arena": true, "look": WorldDB.arena_look(town, GameState.flags),
		"song": a.get("flute", ""), "flute_skill": 0.85, "encore": a.has("flute"), "boss": true,
		"reward": int(a["gold"]) if not beaten else int(a["gold"]) / 2, "defeat": "Splendid! You've earned my respect."})
	if res == "win" and not beaten:
		var before_slots := GameState.party_max()
		GameState.crests.append(a["crest"])
		GameState.learn_song(a["song"])
		Sfx.play("capture")
		await Story.say(["%s hands you the %s!" % [a["leader"], a["crest"]],
			"\"Take this song as well: the %s. %s\"" % [song["name"], SongDB.describe(a["song"])]], leader)
		UI.toast("Learned the song: %s!" % song["name"], "note")
		if GameState.party_max() > before_slots:
			await Story.say(["The %s opens a new slot on your battle ring. You can carry %d beasts now." % [a["crest"], GameState.party_max()]])
		await _miner_pass(town)
		if town == "kelpwick":
			await Story.reef_opened(leader)
		if town == "sundown":
			await Story.north_road_opened(leader)
		await Story.on_crest(leader)
	return res


## True (after saying so) while the arena's coaches still have lessons for you (Bellerive, see Story.ARENA_LESSONS).
func _lessons_first(town: String, leader: String) -> bool:
	if Story.arena_lessons_done(town):
		return false
	await Story.say(["Not so fast! Every challenger takes our coaches' lessons first: Coach Rory, then Coach Ondine. They're just inside the door."], leader)
	return true


## Copperpick's arena master signs the Miner's Pass for the Mine Road checkpoint.
func _miner_pass(town: String) -> void:
	if town != "copperpick" or GameState.item_count("miner_pass") > 0 or GameState.flag("mine_pass_ok"):
		return
	GameState.receive_item("miner_pass")
	UI.pickup("miner_pass")
	await Story.say(["\"And here, take this: a Miner's Pass with my signature on it. The inspector at the Mine Road checkpoint will let you through.\""], "Mine Foreman Gorran")


func leader_talk(b: Dictionary) -> void:
	var town: String = b["town"]
	if not WorldDB.ARENAS.has(town):
		return
	var a: Dictionary = WorldDB.ARENAS[town]
	var leader := "%s %s" % [a["title"], a["leader"]]
	var beaten: bool = GameState.crests.has(a["crest"])
	if leader_away(town):
		await _no_leader(leader)
		return
	if beaten:
		await _miner_pass(town)
	elif await _lessons_first(town, leader):
		return
	var q := "Ready for a rematch for %d gold?" % (int(a["gold"]) / 2) if beaten else "Win and you'll earn the %s, %s song and %d gold. Will you battle me?" % [a["crest"], SongDB.get_song(a["song"])["name"], int(a["gold"])]
	if not beaten and crests_to_next_action() == 1:
		# (this crest is the one that reaches the next threshold)
		await Story.say(["Beat me and that crest gives you %d actions of your own each battle turn." % (GameState.trainer_actions() + 1)], leader)
	if await Story.ask(q, leader):
		await arena_challenge(town)
	else:
		await Story.say(["Train well. I'll be waiting right here."], leader)


# ================================================================ temples
func temple_altar(b: Dictionary) -> void:
	var tk: String = b.get("temple", "water")
	var t: Dictionary = WorldDB.TEMPLES[tk]
	if not GameState.flag("guardian_" + tk):
		await Story.say(["An ancient altar. The %s's guardian still watches over it." % t["name"]])
		return
	await Story.say(["The altar of the %s glows softly. A warm light washes over your beasts." % t["name"]])
	GameState.heal_party()
	Sfx.play("heal")
	await UI.flash(Color(t["glow"]), 1)
	await Story.say(["Your beasts are fully restored."])


# ================================================================ singing stones
## In each temple (and Gravenmoor's crypt) four rune stones each sing one flute button's note (Story.temple_objects).
## The tablet by the entrance sings the temple's song while the stones light up in its order; strike the stones in
## that order and the temple teaches you its song, the one that wakes and captures its guardian (and later summons
## it). A wrong stone silences them all. The order is the song's own opening (SongDB "min_notes" notes long).
var _stones_at := {}


## The stones' order for a temple song: its opening notes (each note's first button, as a stone 0..3).
func stone_order(song: String) -> Array:
	var out := []
	for note in SongDB.melody(song, 1):
		out.append(int(note[0]) % 4)
	return out


func song_tablet(world, n: Dictionary) -> void:
	var tk: String = n["temple"]
	var t: Dictionary = WorldDB.TEMPLES[tk]
	var song: String = t["song"]
	if GameState.knows_song(song):
		await Story.say(["The old tablet is quiet now. Its song, the %s, is yours." % SongDB.song_name(song)])
		return
	if GameState.flag("stones_" + tk):
		await Story.say(["The stones still hum with the %s." % SongDB.song_name(song)])
		await _learn_temple_song(tk)
		return
	if not GameState.flag("tablet_" + tk):
		GameState.set_flag("tablet_" + tk)
		await Story.say(["An old stone tablet. Its carvings show four singing stones, and beneath them a song of %d notes." % stone_order(song).size(),
			"When you touch it, it sings. Watch which stone lights up for each note, then strike the stones in the same order."])
	_stones_at[tk] = 0
	await _stones_sing(world, tk, song)
	await Story.say(["Now strike the stones in that order."])


func song_stone(world, n: Dictionary) -> void:
	var tk: String = n["temple"]
	var t: Dictionary = WorldDB.TEMPLES[tk]
	var song: String = t["song"]
	var i: int = n["stone"]
	_sing_stone(n, song, i)
	if GameState.flag("stones_" + tk):
		return
	var order := stone_order(song)
	var at := int(_stones_at.get(tk, 0))
	if order[at] != i:
		_stones_at[tk] = 0
		await get_tree().create_timer(0.3).timeout
		Sfx.play("fail")
		await Story.say(["The stones fall silent. That isn't the order the tablet sang." if GameState.flag("tablet_" + tk)
			else "The stone rings out, then falls silent. There's an old tablet by the entrance; maybe it holds the order."])
		return
	at += 1
	_stones_at[tk] = at
	if at < order.size():
		return
	GameState.set_flag("stones_" + tk)
	await get_tree().create_timer(0.45).timeout
	await _stones_sing(world, tk, song, true)
	Sfx.play("levelup")
	await UI.flash(Color(String(t["glow"])), 1)
	await Story.say(["The stones ring out together, and the whole hall sings back!",
		"The %s's song settles in your mind... Play it back on your flute to make it yours." % t["name"]])
	await _learn_temple_song(tk)


func _learn_temple_song(tk: String) -> void:
	var t: Dictionary = WorldDB.TEMPLES[tk]
	var song: String = t["song"]
	if not GameState.has_flute():
		await Story.say(["You'll need a flute to play it back."])
		return
	if await learn_attempts(song, t["name"], 0.0):
		await Story.say(["Somewhere in the hall, the guardian stirs in its sleep. Play the %s to it once it's worn down, and it's yours." % SongDB.song_name(song)])
		await _open_song_door(tk)


## In a temple with a song room of its own, learning the song opens the stone door to the guardian (the Stone of
## Tides' wave door, or Valkoog's wind-cut seam).
func _open_song_door(tk: String) -> void:
	if not WorldDB.TEMPLES[tk].has("song_room"):
		return
	var door_flag: String = String(WorldDB.TEMPLES[tk].get("song_door", "tides_song_door"))
	if GameState.flag(door_flag):
		return
	GameState.set_flag(door_flag)
	var world = GameState.main.world
	world.refresh_tide()
	if world.room_walls == null:
		return
	Sfx.secret_chime()
	for p in world.room_walls.door_leaves:
		world.room_walls.open_door(p, 1.6)
	await get_tree().create_timer(1.8).timeout
	await Story.say(["With a long, low grinding, the great stone door sinks into the floor. The way to the guardian is open."])


## The tablet's song: each stone in the order lights up and sings its note (all left lit once the puzzle is solved).
func _stones_sing(world, tk: String, song: String, stay_lit := false) -> void:
	var stones := {}
	for p in world.npcs:
		var m: Dictionary = world.npcs[p]
		if m.get("id", "") == "song_stone" and m.get("temple", "") == tk:
			stones[int(m["stone"])] = m
	for i in stone_order(song):
		if stones.has(i):
			_sing_stone(stones[i], song, i)
		await get_tree().create_timer(0.55).timeout
	if stay_lit:
		for i in stones:
			var m: Dictionary = stones[i]
			(m["glow"] as StandardMaterial3D).emission_energy_multiplier = 1.4
			(m["light"] as OmniLight3D).light_energy = 0.6


## One stone sings its note and flares up.
func _sing_stone(n: Dictionary, song: String, i: int) -> void:
	var btn: int = [SongDB.BTN_LEFT, SongDB.BTN_RIGHT, SongDB.BTN_A, SongDB.BTN_B][i]
	Sfx.flute_note(SongDB.note_freq(song, btn))
	var gem: StandardMaterial3D = n.get("glow", null)
	var light: OmniLight3D = n.get("light", null)
	if gem == null or light == null:
		return
	var rest_e := gem.emission_energy_multiplier
	var rest_l := light.light_energy
	var tw := create_tween().set_parallel()
	tw.tween_property(gem, "emission_energy_multiplier", 4.0, 0.08)
	tw.tween_property(light, "light_energy", 2.5, 0.08)
	tw.chain().tween_property(gem, "emission_energy_multiplier", rest_e, 0.4)
	tw.parallel().tween_property(light, "light_energy", rest_l, 0.4)
	var node: Node3D = n.get("node", null)
	if node != null:
		var bob := create_tween()
		bob.tween_property(node, "scale", Vector3(1.08, 1.08, 1.08), 0.07)
		bob.tween_property(node, "scale", Vector3.ONE, 0.25)


# ================================================================ music shop
## Brass & Reed Music in Cogsworth: one free performance (play it back to learn it), sheet music for sale.
func music_shop() -> void:
	if GameState.flag("rubywave_tickets_promised") and not GameState.flag("rubywave_tickets_claimed"):
		GameState.receive_item("rubywave_tickets")
		GameState.set_flag("rubywave_tickets_claimed")
		Sfx.play("item")
		await Story.say(["The Rubywave Five left two tickets in your name. Here you are!"], KEEPERS["music_shop"])
	if not GameState.has_flute():
		await Story.say(["A trainer without a flute? Tragic! Come back when you have one, and I'll fill it with music."], KEEPERS["music_shop"])
		return
	var k: String = KEEPERS["music_shop"]
	if not GameState.flag("met_maestro"):
		GameState.set_flag("met_maestro")
		await Story.say(["Welcome to Brass & Reed! I'm Maestro Clef, flautist to the finest beasts in Cogsworth.",
			"Songs can turn a whole battle, you know. The right melody lifts your team's spirits... or sours the foe's.",
			"I'll play any song in my book for you, free of charge. Once! Listen closely, then play it back. Get it right and it's yours.",
			"Miss it, and you'll need the sheet music. Practice makes perfect!"], k)
	while true:
		var free_left := not GameState.flag("maestro_free_song")
		var sheets := _owned_sheets()
		var c: int = await UI.choose("Brass & Reed Music   (%d gold)" % GameState.gold, [
			{"text": "Hear a song", "right": "free" if free_left else "used", "disabled": not free_left,
				"desc": "The Maestro plays a song from his book. Then play it back to learn it. Only once!" if free_left else "You've already had your free performance."},
			{"text": "Buy sheet music", "desc": "Learn songs at your own pace: play from the sheet (here or from your bag) until you get it right."},
			{"text": "Play from sheet music", "right": "%d" % sheets.size(), "desc": "Try to learn a song from sheet music you own.", "disabled": sheets.is_empty()},
			{"text": "Practice a song", "desc": "Raise your mastery: each star makes a song stronger, and a little longer."}],
			{"anchor": "right", "width": 360, "cancel_button": true})
		match c:
			0:
				await _hear_song(k)
			1:
				var stock := []
				for sid in SongDB.shop_songs():
					if not GameState.knows_song(sid) and GameState.item_count("sheet_" + sid) == 0:
						stock.append("sheet_" + sid)
				if stock.is_empty():
					await Story.say(["You already own or know every song in my book. Bravo!"], k)
				else:
					await _buy(stock)
			2:
				var ids := []
				var items := []
				for id in sheets:
					ids.append(id)
					items.append({"text": ItemDB.item_name(id), "right": SongDB.tag(ItemDB.get_item(id)["song"]), "desc": ItemDB.get_item(id)["desc"]})
				var c2: int = await UI.choose("Play which sheet?", items, {"width": 520})
				if c2 >= 0:
					await play_sheet(ids[c2], k)
			3:
				await practice(k)
			_:
				Sfx.music(GameState.main.music_for(GameState.map_id))
				return


func _owned_sheets() -> Array:
	var out := []
	for id in GameState.inventory:
		if String(id).begins_with("sheet_"):
			out.append(id)
	return out


func _hear_song(k: String) -> void:
	var book := SongDB.shop_songs().filter(func(id): return not GameState.knows_song(id))
	if book.is_empty():
		await Story.say(["You already know every song in my book!"], k)
		return
	var items := []
	for sid in book:
		items.append({"text": SongDB.song_name(sid), "right": SongDB.tag(sid), "desc": SongDB.describe(sid)})
	var c: int = await UI.choose("Which song should the Maestro play?", items, {"width": 520})
	if c < 0:
		return
	var sid: String = book[c]
	if not await Story.ask("The %s? I'll only play for you once, so listen closely!" % SongDB.song_name(sid), k):
		return
	GameState.set_flag("maestro_free_song")
	await Story.say(["Maestro Clef lifts a gleaming brass flute..."])
	await UI.flute_ex(sid, "Listen closely: you'll play it back next", {"mode": "demo", "performer": "Maestro Clef"})
	await Story.say(["Now you! Play it back while it's still fresh in your mind."], k)
	if not await learn_attempts(sid, k):
		await Story.say(["The melody fades from your memory... If you want it, the sheet music is right here on the rack."], k)


## Play a song back until it's learned or the player gives up. Returns true if learned.
## `need`: the power (0..1) needed to pass; 0 means just finishing it. `extra` goes to the minigame on every try (a
## teacher's lesson: {"lesson": true, "performer": who}).
func learn_attempts(sid: String, speaker := "", need := 0.0, extra := {}) -> bool:
	while true:
		var opts := {"mode": "learn", "goal": {"accuracy": need}}
		opts.merge(extra, true)
		var r: Dictionary = await UI.flute_ex(sid, "Play it back to learn it", opts)
		Sfx.music(GameState.main.music_for(GameState.map_id))
		if not r["cancelled"] and String(r.get("failed", "")) == "" and float(r["acc"]) > 0.0 and float(r["acc"]) >= need:
			GameState.learn_song(sid)
			GameState.add_mastery(sid, 1)
			Sfx.play("levelup")
			UI.toast("Learned the song: %s!" % SongDB.song_name(sid), "note")
			await Story.say(["Bravo! You learned the %s!" % SongDB.song_name(sid), SongDB.describe(sid)], speaker)
			return true
		var why: String = {"time": "Out of time!", "misses": "Too many wrong notes!"}.get(String(r.get("failed", "")), "Not quite.")
		if not await Story.ask("%s Try again?" % why, speaker):
			return false
	return false


## Learning from sheet music (from the music shop or the bag). The sheet is used up once the song is learned.
func play_sheet(id: String, speaker := "") -> void:
	var it := ItemDB.get_item(id)
	var sid: String = it["song"]
	if GameState.knows_song(sid):
		await Story.say(["You already know the %s." % SongDB.song_name(sid)])
		return
	await Story.say(["You unfold the sheet music for the %s and lift your flute..." % SongDB.song_name(sid)])
	if await learn_attempts(sid, speaker):
		GameState.remove_item(id)
	else:
		await Story.say(["You fold the sheet away. You can try again any time from your bag."])


# ================================================================ attractions
func dojo() -> void:
	await Story.say(["Train here and your beasts grow without the fuss of wild battles. It costs a little gold, of course."], KEEPERS["dojo"])
	while true:
		var list := GameState.party.filter(func(x): return not x.at_cap())
		if list.is_empty():
			await Story.say(["All your beasts have reached their level limit! Merge them to grow further."], KEEPERS["dojo"])
			return
		var b = await Menus.pick_beast("Train which beast? (cost: Lv × 40 gold)", list)
		if b == null:
			return
		var cost: int = b.level * 40
		if GameState.gold < cost:
			await Story.say(["That costs %d gold. Come back when you have it." % cost], KEEPERS["dojo"])
			continue
		if not await Story.ask("Train %s for %d gold?" % [b.nickname, cost], KEEPERS["dojo"]):
			continue
		GameState.gold -= cost
		var need: int = b.xp_for_level(b.level + 1) - b.xp
		var events: Array = b.gain_xp(need)
		await Menus.report_events(b, events)


func museum() -> void:
	var n := GameState.caught.size()
	await Story.say(["Welcome to the Bestiary Museum! You've recorded %d of %d beasts." % [n, RaceDB.count()]], KEEPERS["museum"])
	if GameState.party.is_empty():
		return
	var rewards := [[5, "potion", 3], [10, "revival_seed", 2], [20, "training_candy", 2], [30, "mega_potion", 5], [35, "golden_flute", 1], [RaceDB.count(), "phoenix_plume", 1]]
	for r in rewards:
		var key := "museum_%d" % r[0]
		if n >= int(r[0]) and not GameState.flag(key):
			GameState.set_flag(key)
			GameState.receive_item(r[1], int(r[2]))
			UI.pickup(r[1], int(r[2]), "buy")
			await Story.say(["For recording %d beasts, please accept %d × %s!" % [r[0], r[2], ItemDB.item_name(r[1])]], KEEPERS["museum"])
	# (just a chat: the museum keeps its records, you keep raising beasts)
	var chat := ["Every beast grows through three forms. Hatch one young and you'll see it change as it levels up.",
		"Some beasts only live on one road. Keep exploring and you'll meet them all.",
		"Merged beasts carry parts of both parents. We have a whole wing of sketches!"]
	await Story.say([chat[randi() % chat.size()]], KEEPERS["museum"])


func music_hall() -> void:
	await Story.say(["Practice makes perfect! Each good performance raises your mastery of a song.",
		"Every star of mastery makes a song stronger and adds new notes to practise. In battle you only play its first melody."], KEEPERS["music_hall"])
	await practice(KEEPERS["music_hall"])


## One practice performance of a known song (from the book). Good play raises mastery.
func practice_once(sid: String, who := "") -> void:
	var acc: float = await UI.flute(sid, "Practice performance")
	Sfx.music(GameState.main.music_for(GameState.map_id))
	await _practice_result(sid, acc, who)


## Mastery from a practice performance, and what the listener says about it.
func _practice_result(sid: String, acc: float, who: String) -> void:
	var gain := 2 if acc >= 0.85 else (1 if acc >= 0.6 else 0)
	if gain > 0 and GameState.add_mastery(sid, gain):
		Sfx.play("levelup")
		var grew := " The song grew to %d notes!" % SongDB.note_count(sid, GameState.song_level(sid))
		await Story.say(["Bravo! Your mastery of %s rose to %s.%s" % [SongDB.song_name(sid), "★".repeat(GameState.mastery_stars(sid)), grew]], who)
	elif gain > 0:
		await Story.say(["Nicely played! (%d%% power)" % int(round(acc * 100))], who)
	elif acc > 0.0:
		await Story.say(["You got through it (%d%% power). Faster, and with fewer slips!" % int(round(acc * 100))], who)
	else:
		await Story.say(["That one got away from you. Keep practising!"], who)


## Practise known songs to raise mastery.
func practice(keeper: String) -> void:
	while true:
		if GameState.songs.is_empty():
			await Story.say(["Come back when you know a song!"], keeper)
			return
		var items := []
		for sid in GameState.songs:
			var s := SongDB.get_song(sid)
			var stars := GameState.mastery_stars(sid)
			items.append({"text": s["name"], "right": "★".repeat(stars) + "☆".repeat(5 - stars), "desc": SongDB.describe(sid)})
		var c: int = await UI.choose("Practice which song?", items, {"width": 520})
		if c < 0:
			return
		var sid2: String = GameState.songs[c]
		var acc: float = await UI.flute(sid2, "Practice performance")
		Sfx.music(GameState.main.music_for(GameState.map_id))
		await _practice_result(sid2, acc, keeper)


func fortune() -> void:
	if not await Story.ask("Shall I read your fortune? Only 100 gold...", KEEPERS["fortune"]):
		return
	if GameState.gold < 100:
		await Story.say(["The spirits do not work for free, dear."], KEEPERS["fortune"])
		return
	GameState.gold -= 100
	var rid: String = WorldDB.ROUTES.keys().pick_random()
	var r: Dictionary = WorldDB.ROUTES[rid]
	var names := []
	for x in r["races"]:
		# the form they've grown into by the middle of the route's levels
		names.append(RaceDB.race_name(RaceDB.for_level(int(x), (int(r["lv"][0]) + int(r["lv"][1])) / 2)))
	var lines := ["I see... %s, on %s." % [", ".join(names), r["name"]]]
	if randf() < 0.5:
		GameState.lucky_battles = 3
		lines.append("And luck! Your next three battles will bring extra gold and experience.")
	else:
		lines.append(["A beast fights hardest for the one who hatched it. Keep your eggs warm.",
			"Two become one, and one becomes more. Merge often, young trainer.",
			"An egg will come to you after a hard-won battle. Treasure it.",
			"Shadows gather in the far east, beyond the river. Keep your strongest beasts close."][randi() % 4])
	await Story.say(lines, KEEPERS["fortune"])


## Whether a building's door is locked: about a third of the houses, and the cathedral until its guard is beaten.
## Locked doors are painted a colour of their own (voxel_buildings.gd); all you can do is knock.
func door_locked(b: Dictionary) -> bool:
	# Dustwell's old church: barred until Inspector Grubb unlocks it (church_chapter.gd)
	if b.get("frontier", "") == "church":
		return not GameState.flag("church_entered")
	if b.get("knockable", false):
		return true
	# Hotel Mariposa stands on a house plot, but it's a business: always open, whatever its seed rolls.
	if b.get("hotel", false) or b.get("public", false):
		return false
	if b.get("twins", false):
		# Grubb's house in Scaraba, over the twins' cistern: he unlocks it when you talk to him (scaraba_town.gd)
		return not GameState.flag("met_grubb")
	match b["shop"]:
		"house":
			return house_locked(b)
		"cathedral":
			return not GameState.flag("tr_gravenmoor_gate")
		"temple":
			# Valkoog's doors read the star, then wait for a gust no water stone can make (desert_crossing.gd)
			return String(b.get("town", "")) == "valkoog_road" and not (GameState.flag("valkoog_open") or GameState.flag("guardian_air"))
	return false


func house_locked(b: Dictionary) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(b.get("seed", 0))
	return rng.randf() < 0.3


## Knocking on a locked door: three raps, then whoever's inside shouts something through it.
func knock(b: Dictionary, world = null) -> void:
	if b["shop"] == "temple" and String(b.get("town", "")) == "valkoog_road":
		await DesertCrossing.valkoog_doors(world)
		return
	if b.get("twins", false):
		Sfx.play("knock")
		await get_tree().create_timer(0.85).timeout
		await Story.say(["Nobody answers. Something small bumps about inside, then goes very still.",
			"The sheriff in the wide hat by the door is watching you very carefully."])
		return
	# a door shut until its rooms exist says its own piece (Scaraba's castle museum and the Jackals' yard)
	if b.has("shut_text"):
		Sfx.play("knock")
		await get_tree().create_timer(0.85).timeout
		await Story.say(b["shut_text"], String(b.get("shut_voice", "")))
		return
	Sfx.play("knock")
	await get_tree().create_timer(0.85).timeout
	var cathedral: bool = b["shop"] == "cathedral"
	var identity := String(b.get("interior", ""))
	var lines: Array = ChatterDB.DOOR_VOICES.get(identity, ChatterDB.LOCKED_DOOR[absi(int(b.get("seed",0))) % ChatterDB.LOCKED_DOOR.size()])
	var source: Node3D = world.door_speaker(b["door"]) if is_instance_valid(world) else null
	await UI.say(ChatterDB.fill(lines, GameState.player_name), "Legion Grunt" if cathedral else "Muffled Voice", null, source)
	if cathedral:
		await Story.say(["The cathedral doors are barred from the inside."])
	elif b.get("frontier", "") == "church":
		# Dustwell's old church, held by the bandits (Story CHURCH_BANDITS); after the report Grubb waits by it
		await Story.say(["The church doors are barred from the inside.",
			"The sheriff in the wide hat is waiting by them, watching the lock."] if GameState.flag("grubb_report")
			else ["The church doors are barred from the inside."])


func house(b: Dictionary, resident_seed := 0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(b.get("seed", 0)) + resident_seed
	var talk: Array = ChatterDB.pick(ChatterDB.RESIDENTS, rng)
	await Story.say(ChatterDB.fill(talk, GameState.player_name), "Resident")
	var key := "house_gift_%s_%d" % [b.get("town", ""), int(b.get("seed", 0))]
	if rng.randf() < 0.4 and not GameState.flag(key):
		GameState.set_flag(key)
		var gift: String = ["potion", "remedy_herb", "revival_seed", "honey_cake"][rng.randi_range(0, 3)]
		GameState.receive_item(gift)
		UI.pickup(gift, 1, "buy")
		await Story.say(["Here, take this for your travels: a %s!" % ItemDB.item_name(gift)], "Resident")


# ================================================================ furniture
const BOOK_TITLES := [
	"\"Thirty-Nine Beasts and Where to Find Them\", a field guide with a very worn cover.",
	"\"The Art of the Flute\": Keep the beat, and the beasts will keep you.",
	"\"Merging for Beginners\": Two beasts become one. Nobody knows which parts you'll get!",
	"\"A History of the Umbral Legion\": The pages about Nocthra have been torn out.",
	"\"Elemental Matchups\": Fire fears the wind. Water fears the wind too. Wind fears fire.",
	"\"Earth and Stone\": The best defence is a good Earth beast. Shield your friends!",
	"\"Cooking with Sizzlos\": Please don't.",
	"\"The Twelve Towns\", a travel guide. Someone has circled Cogsworth and written 'NEVER AGAIN'.",
	"\"Temples of the Four Winds\": Tides on the reef, Winds in the desert, Flame in the volcano, Roots in the jungle.",
	"\"Eggs and Hatchlings\": A fresh hatchling is weak, but it grows faster than any wild beast, into a new form at Lv 20 and its last at Lv 40.",
	"\"Song of the Sea\", a collection of Bellerive sea shanties.",
	"\"Ghost Beasts: Myth or Menace?\" by a very nervous scholar.",
	"\"Building Worlds One Cube at a Time\" by S. Bizcuit. Someone has scribbled in the margin: NEVER GIVE UPPPPPP!!!",
]


## Something in a room was examined. `code` is the MapGen tile code.
## What you see when you look at a piece of furniture (see room_builder.gd KINDS).
const FURNITURE_LINES := {
	"plant_table": "A thriving houseplant on a polished side table.",
	"counter": "A clean kitchen counter. Someone wiped it down this morning.",
	"kitchen_sink": "A few cups are drying by the sink.",
	"stove": "Something smells good. A pot's been on the stove all afternoon.",
	"fridge": "Leftovers, a carton of milk and a jar of beast treats.",
	"pantry": "Shelves of rice, beans and honey jars.",
	"toilet": "It's a toilet. It's very clean.",
	"bathtub": "A deep tub. A rubber Driblo floats in the corner.",
	"basin": "The tap drips, very slowly.",
	"washer": "The washing machine is humming through a spin cycle.",
	"sofa": "A comfy sofa, worn soft in all the right places.",
	"armchair": "Someone's favourite armchair.",
	"tv": "A cooking show is on. The chef is arguing with a Fizzy.",
	"chair": "A sturdy wooden chair.",
	"stool": "A stool.",
	"coffee_table": "A little table, ringed with old mug marks.",
	"wardrobe": "Clothes, neatly folded. Better leave them be.",
	"nightstand": "A lamp and a dog-eared book on the nightstand.",
	"dresser": "A dresser full of socks.",
	"desk": "Papers, pencils and a half-written letter.",
	"storage": "A cupboard, everything in it neatly labelled.",
	"mop": "A mop and bucket.",
	"floor_lamp": "A tall lamp casts a warm glow.",
	"coat_stand": "Coats, scarves and an umbrella.",
	"trash": "The bin's nearly full.",
	"bunk": "A little bed, the blanket tucked in tight.",
}


## The standing mirror in the hero's bedroom: change clothes (hero_maker.gd wardrobe), then back in the room wearing
## them.
func wardrobe_mirror(world) -> void:
	var changed: bool = await UI.change_outfit()
	if changed and world != null and world.has_method("redress_player"):
		world.redress_player()
	if not UI.auto:
		await UI.fade_in(0.25)


## "a Sizzlotec", "a Sizzlo", "an earth beast".
static func _a(word: String) -> String:
	return ("an " if word.left(1).to_lower() in ["a", "e", "i", "o", "u"] else "a ") + word


func prop(code: int, map: Dictionary, world, t: Vector2i) -> void:
	var b: Dictionary = map.get("building", {})
	var town: String = b.get("town", GameState.map_id)
	var furniture: String = map.get("furniture", {}).get(t, "")
	if furniture == "mirror":
		await wardrobe_mirror(world)
		return
	if furniture == "hot_tub_sign":
		await Story.say(["THE THERMAL SANCTUARY. A curated mineral spring, drawn from far beneath the earth and warmed to an exquisitely precise temperature.",
			"Here, discerning beasts surrender their fatigue. Ascend the step, settle in and sit perfectly still: a single languid soak fully restores HP and MP and dissolves every ailment. Kindly refrain from splashing."])
		return
	if furniture == "ice_maker":
		await Story.say(["The ice maker is broken. Not even a single cube."])
		if map.get("room_key", "") == "hotel_ice_upper" and not GameState.flag("hotel_ice_item"):
			if GameState.add_item("revival_seed") == 0:
				GameState.set_flag("hotel_ice_item")
				UI.pickup("revival_seed")
				await Story.say(["A Revival Seed was caught in the ice tray!"])
		return
	match code:
		MapGen.ALTAR:
			if b.get("shop", "") == "temple":
				await temple_altar(b)
			elif b.get("shop", "") in ["cathedral", "ceo_tower", "hideout"]:
				await Story.say(["A cold stone altar. Nothing happens."])
			else:
				await Story.say(["The merge altar hums softly. Two beasts that have reached their limit can become one here."])
				await merge_altar(false)
		MapGen.BOARD:
			await Story.say(["A cork board covered in notes: lost beasts, found beasts, and someone selling a slightly used flute."])
		MapGen.KENNEL:
			var pi: int = world.kennel_pens.find(t) if world != null and "kennel_pens" in world else -1
			await kennel_pen(world, town, pi)
		MapGen.HEALER:
			await heal_machine(world)
		MapGen.INCUBATOR:
			await Story.say(["The cradle stone is warm as toast, and its golden ring turns slowly. Nurse Clover hatches eggs in it."])
			if not GameState.eggs.is_empty():
				await hatchery()
		MapGen.TERMINAL:
			await Story.say(["A storage reliquary. Beasts you deposit rest in its glowing orbs until you need them."])
			await storage()
		MapGen.EXHIBIT:
			var race: int = map.get("exhibits", {}).get(t, 0)
			var el := RaceDB.element(race)
			var els := el if RaceDB.element2(race) == "" else "%s and %s" % [el, RaceDB.element2(race)]
			GameState.seen[str(race)] = true
			# its line's three forms, and the levels it grows at
			var k := RaceDB.first_form(race)
			await Story.say(["Exhibit: %s, %s beast (%s)." % [RaceDB.race_name(race), _a(els), Elements.ROLE.get(el, "")],
				"It hatches as %s, grows into %s at Lv %d and %s at Lv %d." % [_a(RaceDB.race_name(k)), _a(RaceDB.race_name(k + 1)), RaceDB.EVOLVE[0], _a(RaceDB.race_name(k + 2)), RaceDB.EVOLVE[1]],
				"Its passive trait is %s. %s" % [RaceDB.get_race(race)["passive"], RaceDB.PASSIVE_DESC.get(RaceDB.get_race(race)["passive"], "")]])
		MapGen.BOOKSHELF:
			var rng := RandomNumberGenerator.new()
			rng.seed = t.x * 31 + t.y * 17 + int(b.get("seed", 0))
			await Story.say([BOOK_TITLES[rng.randi_range(0, BOOK_TITLES.size() - 1)]])
		MapGen.SHELF:
			var what: String = {"apothecary": "jars of herbs, tonics and suspicious green potions", "beast_gear": "collars, charms and tiny boots",
				"trainer_gear": "hats, boots and polished flutes", "cafe": "jars of tea leaves and honey"}.get(b.get("shop", ""), "knick-knacks and keepsakes")
			await Story.say(["Shelves lined with %s." % what])
		MapGen.ORGAN:
			for i in 5:
				Sfx.flute_note([392.0, 440.0, 523.0, 587.0, 659.0][randi() % 5])
				await get_tree().create_timer(0.18).timeout
			await Story.say(["You play a few notes. It echoes beautifully through the hall."])
		MapGen.CRYSTAL:
			await Story.say(["Mist swirls inside the crystal ball... Did something just wink at you?"])
		MapGen.BED:
			# (your bed is the one in the room you wake up in)
			if b.get("shop", "") == "home" and not map.get("room", {}).has("wake"):
				await Story.say(["Mom's bed, neatly made. Better not mess it up."])
			elif b.get("shop", "") == "home":
				await Story.say(["Your own bed, just as you left it. No time for a nap now!"])
			else:
				await Story.say(["Someone's neatly made bed. Better not mess it up."])
		MapGen.FIREPLACE:
			await Story.say(["A cozy fire crackles in the hearth."])
		MapGen.FOUNTAIN:
			await Story.say(["The water is cool and clear."])
		MapGen.PLANT:
			await Story.say(["A healthy potted plant. Someone waters it every day."])
		MapGen.COUNTER, MapGen.TABLE:
			pass
		MapGen.LOCKED:
			if map.get("stone_doors", {}).has(t):
				await Story.say([map.get("locked_text", {}).get(t, "The stone door won't budge.")])
			else:
				var description: String = map.get("locked_text", {}).get(t,
					"Staff only. A neatly polished handle, firmly locked." if map.get("staff_doors", {}).has(t) else "The door is locked. The handle won't turn.")
				await UI.say(["Locked. " + description])
		MapGen.FURN:
			if map.get("furniture", {}).get(t, "") == "phone":
				await Phone.call_home(world)
				return
			var line: String = FURNITURE_LINES.get(map.get("furniture", {}).get(t, ""), "")
			if line != "":
				await Story.say([line])
