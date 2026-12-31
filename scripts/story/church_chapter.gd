extends RefCounted
## The Dustwell church and its undercroft (docs/scaraba-implementation-plan.md WP8; the outline's §5).
##   - After P7's report, Grubb waits at the church door and unlocks it with the town's keys (church_entered).
##     Hoss and Clem are inside: Hoss by his strongbox with the old mage story, Clem quiet by the well, Grubb at the
##     door. Worn stone steps beside the well go down into the undercroft (the church's floors descend).
##   - The undercroft is the mages' old cut-stone vaults, torch-lit: the Jackals' sentries, the five beavers
##     (friendly now, they were beaten in the well arc), a flooded gallery, and the barred door they chew through.
##   - Behind the door: Lio, Bea, Orin and Sable's three juniors. Hoss comes down, is cornered and confesses (A8),
##     then fights for the strongbox key; beaten, he hands it over and the Jackals disband.
##   - Upstairs again, the strongbox gives the coded ledger and the freight manifest. On the square the searchers and
##     the freed trainers have their reunion (trainers_freed), and Clem says his farewell (clem_left).
##
## With ScarabaCastle.live the chapter is the castle plan's C12 to C14 instead (docs/scaraba-castle-plan.md):
##   - C12: the Dustwell jail, after the wizards have taught Gust. The Jackals waiting there are beaten and give up the
##     church key and the truth (jail_ambush, grubb_report, church_entered). Nobody waits at the church door.
##   - C13: down through the church and the gate behind the trainers' old room into the tunnels (church_tunnel_maps.gd):
##     four barred gates, four cells (tunnel_<group>_open, tunnel_<group>_freed), Hoss in the deepest one. With all four
##     found: hoss_confessed, jackals_disbanded, sable_rescued.
##   - C14: the reunion on the square (trainers_freed), Sable goes home, the sheriff keeps the twins (twins_home) and the
##     wizards take up Scaraba's little temple (its Beast Center).
const TempleProps = preload("res://scripts/gfx/temple_props.gd")
const TrainerCell = preload("res://scripts/story/trainer_cell.gd")
const ScarabaTown = preload("res://scripts/story/scaraba_town.gd")
const ScarabaCastle = preload("res://scripts/story/scaraba_castle.gd")
const AirTemple = preload("res://scripts/world/air_temple.gd")
const WorldDB = preload("res://scripts/data/world_db.gd")

const CHURCH := "dustwell#8"
const NAVE := "church_nave"
const CELLAR := "church_cellar"
const GALLERY := "church_gallery"
const BARRED := "church_barred"
const ROOM := "church_room"
## The church door is at (39, 18); the hero comes out below it, where Grubb waits.
const OUT_GRUBB := Vector2i(38, 20)
## Where the freed trainers and Sable's juniors stand at the church door, and the searchers come round for the reunion.
const OUT_TRAINERS := [Vector2i(37, 19), Vector2i(41, 19), Vector2i(39, 20)]
const OUT_JUNIORS := [Vector2i(36, 19), Vector2i(38, 19), Vector2i(40, 19)]
const SEARCH_AT := [Vector2i(36, 20), Vector2i(38, 20), Vector2i(40, 20)]
const OUT_CLEM := Vector2i(42, 19)

const GRUBB_AT := Vector2i(2, 10)
const HOSS_AT := Vector2i(12, 9)
const CLEM_AT := Vector2i(6, 2)
const WELL_AT := Vector2i(5, 1)
const STRONGBOX_AT := Vector2i(13, 9)
const EMBLEM_AT := Vector2i(8, 0)
const BEAVER_AT := [Vector2i(5, 3), Vector2i(9, 3), Vector2i(13, 3), Vector2i(6, 7), Vector2i(12, 7)]
const SENTRY_AT := [Vector2i(16, 4), Vector2i(15, 7), Vector2i(12, 4)]
const ROOM_HOSS := Vector2i(12, 8)
const ROOM_TRAINERS := [Vector2i(4, 3), Vector2i(8, 3), Vector2i(12, 3)]
const ROOM_JUNIORS := [Vector2i(4, 6), Vector2i(8, 6), Vector2i(12, 6)]

const HOSS_LOOK := {"skin": "#c8946c", "hair": "#2a1a12", "shirt": "#6a3a3a", "pants": "#3a3036", "hat": "#2e2622", "outfit": "coat"}
const CLEM_LOOK := {"skin": "#e0b48c", "hair": "#8a5a2a", "shirt": "#a8743a", "pants": "#4a3a2e", "hat": "#5a3e26", "outfit": "coat"}
const SENTRY_LOOKS := [{"skin": "#d8a880", "hair": "#3a2a1a", "shirt": "#7a3a2a", "pants": "#4a3a2a", "hat": "#4a3a2a"},
	{"skin": "#b07850", "hair": "#1a1210", "shirt": "#6a4a2a", "pants": "#3a2a1a", "hat": "#5a3a22"}]
const BEAVERS := ["Pebble", "Nub", "Dibble", "Crumb", "Velvet"]

## The live chapter's four cells (tunnel_<group>), in the order the goal text names them.
const GROUPS := ["trainers", "wizards", "sheriff", "leader"]
const SABLE := "Windcaller Sable"
## The Jackals waiting in the Dustwell jail, the leader first.
const JAIL_AT := [Vector2i(8, 5), Vector2i(6, 4), Vector2i(6, 6)]
## Where the grown-ups stand on the square for the live reunion, and where the sheriff and the twins settle in his jail.
const OUT_SABLE := Vector2i(35, 20)
const OUT_SHERIFF := Vector2i(34, 19)
const OUT_WIZARDS := [Vector2i(43, 19), Vector2i(43, 20)]
const HOME_AT := {"sheriff": Vector2i(9, 5), "tam": Vector2i(4, 5), "saffi": Vector2i(5, 5)}
## The wizards in Scaraba's little temple (the Beast Center).
const TEMPLE_AT := [Vector2i(4, 4), Vector2i(8, 4), Vector2i(9, 5), Vector2i(3, 6), Vector2i(6, 6)]


# ---------------------------------------------------------------- who is where
static func npcs(map: Dictionary) -> Array:
	var out := []
	var id := String(map.get("id", ""))
	var room := String(map.get("room_key", ""))
	var live := ScarabaCastle.live
	if live:
		out.append_array(_live_npcs(map, room))
	if id == "dustwell":
		# Grubb waits by the door until it's open (live, he is locked up below instead)
		if not live and GameState.flag("grubb_report") and not GameState.flag("church_entered"):
			out.append(_grubb(OUT_GRUBB, false))
		if GameState.flag("hoss_confessed") and not GameState.flag("trainers_freed"):
			for i in 3:
				out.append(_trainer(i, OUT_TRAINERS[i]))
			for i in 3:
				out.append(_junior(i, OUT_JUNIORS[i]))
		elif GameState.flag("trainers_freed") and not GameState.flag("clem_left"):
			# (a saved game interrupted mid-reunion still gets Clem's farewell; the trainers have gone home)
			out.append(_clem(OUT_CLEM, true))
	elif room.begins_with("church_"):
		match room:
			NAVE:
				if GameState.flag("church_entered"):
					out.append(_well())
					out.append(_strongbox())
					out.append(_emblem())
				if GameState.flag("church_entered") and not GameState.flag("hoss_confessed"):
					if not live:
						out.append(_hoss(HOSS_AT, "nave"))
					out.append(_clem(CLEM_AT, false))
				if not live and GameState.flag("church_entered") and not GameState.flag("trainers_freed"):
					out.append(_grubb(GRUBB_AT, true))
			CELLAR:
				if not GameState.flag("undercroft_beavers"):
					for i in 5:
						out.append(_beaver(i))
				for i in 2:
					if not GameState.flag("church_sentry_%d" % i):
						out.append(_sentry(i))
			GALLERY:
				if not GameState.flag("church_sentry_2"):
					out.append(_sentry(2))
			ROOM:
				# (live, the cots are empty: everyone has been moved on through the gate in the back wall)
				if live:
					return out
				if GameState.flag("church_entered") and not GameState.flag("trainers_freed"):
					out.append(_hoss(ROOM_HOSS, "room"))
				for i in 3:
					out.append(_trainer(i, ROOM_TRAINERS[i]))
				for i in 3:
					out.append(_junior(i, ROOM_JUNIORS[i]))
	return out


static func talk(world, n: Dictionary) -> void:
	# live: anyone in a cell still held starts (or picks up again) the fight for it
	if n.has("cell"):
		await _cell_scene(world, String(n["cell"]))
		return
	match String(n["id"]):
		"church_guard":
			if String(n.get("post", "")) == "jail":
				await _jail_ambush(world)
			else:
				await _gate_fight(world, String(n.get("post", "")))
		"church_home":
			await _home_talk(String(n.get("who", "")))
		"church_keeper":
			await _keeper_talk(int(n.get("keeper", 0)))
		"church_grubb":
			await _unlock(world, n)
		"church_strongbox":
			await _strongbox_talk()
		"church_emblem":
			await Story.say(["A ring of beaten bronze set into the wall, and a smaller ring within it. The elemental mages' sign.",
				"There's no cross anywhere in this church. Whoever raised it never wanted one."])
		"church_well":
			await _well_talk()
		"church_hoss":
			await _hoss_talk(n)
		"church_clem":
			await _clem_talk(n)
		"church_beaver":
			await _beaver_talk(world)
		"church_sentry":
			await _sentry_fight(world, n)
		"church_trainer":
			await _trainer_talk(n)
		"church_junior":
			await _junior_talk(n)


## The first entry into the church and its undercroft: the beavers come along, the door is chewed, Hoss confesses,
## and the square has its reunion.
static func on_enter(world) -> void:
	var room := String(world.map.get("room_key", ""))
	if ScarabaCastle.live:
		if await _live_enter(world, room):
			return
	if room.begins_with("church_"):
		if room in [CELLAR, GALLERY, BARRED] and GameState.flag("undercroft_beavers") and not GameState.flag("trainers_door"):
			_followers(world)
		if room == BARRED and GameState.flag("undercroft_beavers") and not GameState.flag("trainers_door"):
			await _chew(world)
		elif room == ROOM and not ScarabaCastle.live and GameState.flag("church_entered") and not GameState.flag("hoss_confessed"):
			await _hoss_scene(world)
	elif String(world.map_id) == "dustwell" and GameState.flag("hoss_confessed") and not GameState.flag("trainers_freed"):
		await _reunion(world)


# ---------------------------------------------------------------- the door, Grubb and the nave
static func _grubb(at: Vector2i, inside: bool) -> Dictionary:
	return {"kind": "story", "id": "church_grubb", "name": "Inspector Grubb", "pos": at, "look": _grubb_look(), "facing": Vector2i(0, 1),
		"still": true, "story": not inside}


static func _grubb_look() -> Dictionary:
	# the same sheriff who stands in Scaraba (ScarabaTown.GRUBB_LOOK), so he looks the same at the church door
	return ScarabaTown.GRUBB_LOOK


static func _unlock(world, n: Dictionary) -> void:
	if GameState.flag("church_entered"):
		await Story.say(["Grubb has his notebook out at the door, writing down the state of the lock."], "Inspector Grubb")
		return
	await Story.say(["There you are. This church has been barred since before the first trainer went missing. From the inside.", "The town's keys. Old building, older lock. Stand back."], "Inspector Grubb")
	Sfx.play("door")
	GameState.set_flag("church_entered")
	await Story.say(["The door swings in on a cold, dry nave. Two men are already standing at the far end, and neither of them looks pleased to see you.", "I'll stay at the door. A sheriff keeps the door, not the well."], "Inspector Grubb")
	UI.toast("The church is open.")
	if is_instance_valid(world) and world.npcs.values().has(n):
		world.remove_npc(n)


static func _hoss(at: Vector2i, where: String) -> Dictionary:
	return {"kind": "story", "id": "church_hoss", "name": "Bandit Hoss", "pos": at, "look": HOSS_LOOK, "facing": Vector2i(0, 1),
		"still": true, "story": where == "nave"}


static func _clem(at: Vector2i, farewell: bool) -> Dictionary:
	return {"kind": "story", "id": "church_clem", "name": "Clem", "pos": at, "look": CLEM_LOOK, "facing": Vector2i(0, 1),
		"still": true, "story": farewell}


static func _hoss_talk(n: Dictionary) -> void:
	if GameState.flag("hoss_confessed"):
		await Story.say(["Hoss sits with his back to the wall, the fight gone out of him. He doesn't look up."], "Bandit Hoss")
		return
	await Story.say(["This here church belonged to them elemental wizards once. It's ours now.",
		"Trainers keep going missing, and who's behind it? Wizards. Every one of them. Stands to reason.",
		"You're the one from Scaraba. Grubb's hound. Come to look down our well?"], "Bandit Hoss")
	await Story.say(["Go on, then. Look. See what the mages left down there. The town's been drinking from that well for years, and never once asked where the water came from."], "Bandit Hoss")
	await Story.say(["Clem, keep your mouth shut."], "Bandit Hoss")


static func _clem_talk(n: Dictionary) -> void:
	if GameState.flag("clem_left"):
		await Story.say(["Clem is gone. The church is quiet."], "Clem")
		return
	if n.get("story", false) and GameState.flag("trainers_freed"):
		await _clem_farewell()
		return
	await Story.say(["...", "You're the one who went down the town well. The beavers liked you."], "Clem")
	await Story.say(["Hoss talks about wizards all day. He's wrong about them. Not about everything."], "Clem")


static func _well() -> Dictionary:
	return {"kind": "story", "id": "church_well", "name": "Church Well", "pos": WELL_AT, "scene": _well_node(), "still": true,
		"facing": Vector2i(0, 1), "story": true}


static func _strongbox() -> Dictionary:
	var open := GameState.item_count("coded_ledger") > 0
	return {"kind": "story", "id": "church_strongbox", "name": "Strongbox", "pos": STRONGBOX_AT, "scene": TempleProps.chest(open),
		"still": true, "facing": Vector2i(0, 1), "story": true, "mark_height": 0.9}


static func _emblem() -> Dictionary:
	return {"kind": "story", "id": "church_emblem", "name": "", "pos": EMBLEM_AT, "scene": _emblem_node(), "still": true,
		"visual_offset": Vector3(0, 1.55, 0.3), "mark_height": 1.7}


static func _well_talk() -> void:
	await Story.say(["The church well. Its stone ring is newer than the steps beside it: worn steps, cut into the shaft wall, going down into the dark.",
		"The mages kept their church over it. Hoss kept his secrets down it."])


static func _strongbox_talk() -> void:
	if GameState.item_count("coded_ledger") > 0:
		await Story.say(["The strongbox is empty now."])
		return
	if not GameState.flag("hoss_confessed") and not (ScarabaCastle.live and GameState.flag("tunnel_leader_freed")):
		await Story.say(["Hoss's strongbox. Locked, and the key is on his belt."])
		return
	Sfx.play("buy")
	GameState.receive_item("coded_ledger")
	GameState.receive_item("freight_manifest")
	await Story.say(["Hoss's key turns in the strongbox. Inside: a ledger written in a freight cipher, and a Gearheart manifest folded in behind it.",
		"Dates, payments, names. The trainers are entered as freight, and the depot at Cogsworth takes delivery.",
		"The ledger and the manifest go in your bag."])
	UI.toast("Hoss's ledger and the manifest.")


# ---------------------------------------------------------------- the undercroft
static func _beaver(i: int) -> Dictionary:
	return {"kind": "story", "id": "church_beaver", "name": BEAVERS[i], "pos": BEAVER_AT[i], "look": {"critter": "beaver"},
		"facing": Vector2i(0, 1), "still": true, "story": true}


static func _sentry(i: int, at := Vector2i(-1, -1)) -> Dictionary:
	return {"kind": "story", "id": "church_sentry", "sentry": i, "name": "Jackal Sentry", "pos": SENTRY_AT[i] if at.x < 0 else at, "look": SENTRY_LOOKS[i % 2],
		"facing": Vector2i(0, 1), "still": true, "story": true}


static func _beaver_talk(world) -> void:
	if GameState.flag("undercroft_beavers"):
		await Story.say(["The beaver gives a toothy nod and keeps close."])
		return
	GameState.set_flag("undercroft_beavers")
	await Story.say(["Pebble! The third strongest beaver in the whole well! You came back!", "And you brought friends. And a ladder. We heard the chewing stop upstairs."], "Pebble")
	await Story.say(["The well's gone quiet since the water came back. No dam to mind, and Rosa stopped paying.", "Dale says go find friends who don't pay in chair legs. We're coming with you. Our teeth are good for more than dams."], "Nub")
	var others: Array = world.npcs.values().filter(func(n): return n.get("id", "") == "church_beaver")
	for n in others:
		world.remove_npc(n)
	_followers(world)
	UI.toast("The beavers are following you.")


## The five beavers walk behind the hero through the undercroft (the twins' follower, five critters wide).
static func _followers(world) -> void:
	if not is_instance_valid(world) or world.get_node_or_null("BeaverFollowers") != null:
		return
	var f: Node3D = preload("res://scripts/story/twin_followers.gd").new()
	f.name = "BeaverFollowers"
	world.add_child(f)
	var looks := []
	for i in 5:
		looks.append({"critter": "beaver"})
	f.setup(world, looks, 1.0)


static func _chew(world) -> void:
	GameState.set_flag("trainers_door")
	await Story.say(["The beavers fan out along the barred door, tails drumming, and set their teeth to the frame.", "Chew, chew, chew. The old wood gives all at once and the door drops into the room beyond."],
		"Pebble")
	await Story.say(["\"Third strongest beaver says chew,\" says the third strongest beaver, last."], "Velvet")
	UI.toast("The beavers have chewed through the door.")
	world.refresh_npc_marks()


static func _sentry_fight(world, n: Dictionary) -> void:
	var i := int(n.get("sentry", 0))
	if GameState.flag("church_sentry_%d" % i):
		await Story.say(["The sentry won't meet your eye."], "Jackal Sentry")
		return
	await Story.say(["You're not supposed to be down here. Nobody's supposed to be down here."], "Jackal Sentry")
	# (sentries 3 and 4 stand in the live tunnels, a little deeper and a little stronger)
	var lv := 22 if i < 3 else 24
	var res: String = await Story.trainer_battle({"name": "Jackal Sentry", "cls": "Jackal", "look": SENTRY_LOOKS[i % 2],
		"team": [[6, lv, false], [33, lv, false]], "defeat": "All right! All right. I'm going."})
	if res != "win":
		return
	GameState.set_flag("church_sentry_%d" % i)
	UI.toast("The sentry has run for the ladder.")
	if is_instance_valid(world) and world.npcs.values().has(n):
		world.remove_npc(n)


# ---------------------------------------------------------------- the confession
static func _hoss_scene(world) -> void:
	if GameState.flag("hoss_confessed"):
		return
	await Story.say(["Boots on the ladder. Hoss comes down last, breathing hard, and puts himself between you and the door.",
		"Clem's behind him, and stays behind him."], "Bandit Hoss")
	await Story.say(["You went down our well. You broke our door. You turned my crew around.", "All right. You want the truth? Here it is, and the trainers can hear it too."], "Bandit Hoss")
	await Story.say(["The mage story was a front. There's no wizard taking trainers. There's a buyer, and the buyer pays in Gearheart freight.",
		"The trainers were my trade. Every one of them. I kept the books in the strongbox by the church door, and I kept them for days like this."], "Bandit Hoss")
	await Story.say(["Now get out of my church."], "Bandit Hoss")
	var res: String = await Story.trainer_battle(hoss_def())
	if res != "win":
		return
	GameState.set_flag("hoss_confessed")
	GameState.set_flag("jackals_disbanded")
	await Story.say(["Hoss goes down hard and stays down. When he gets up, he's holding out a key.",
		"\"The strongbox. By the door. Take it and get out.\""], "Bandit Hoss")
	UI.toast("Hoss has given up the strongbox key. The Jackals are standing down.")


static func hoss_def() -> Dictionary:
	return {"name": "Hoss", "cls": "Jackal Boss", "look": HOSS_LOOK,
		"team": [[12, 26, false], [21, 26, false], [9, 27, false]], "shield": 1,
		"defeat": "Enough! Nobody's paying me enough for this."}


static func _trainer(i: int, at: Vector2i) -> Dictionary:
	return {"kind": "story", "id": "church_trainer", "trainer": i, "name": TrainerCell.NAMES[i], "pos": at, "look": TrainerCell.LOOKS[i],
		"facing": Vector2i(0, 1), "still": true, "story": GameState.flag("trainers_freed")}


static func _junior(i: int, at: Vector2i) -> Dictionary:
	return {"kind": "story", "id": "church_junior", "junior": i, "name": ScarabaTown.JUNIORS[i], "pos": at, "look": ScarabaTown.JUNIOR_LOOKS[i],
		"facing": Vector2i(0, 1), "still": true, "story": GameState.flag("trainers_freed")}


static func _trainer_talk(n: Dictionary) -> void:
	var i := int(n.get("trainer", 0))
	if not GameState.flag("hoss_confessed"):
		await Story.say(["A trainer looks up from the floor. \"You came down here for us?\""], TrainerCell.NAMES[i])
		return
	await Story.say(["Lio: \"They fed us, at least. It's the waiting that was the worst.\"",
		"Bea: \"You're the one who opened the cages. Hoss said nobody would.\"",
		"Orin: \"When we're up top, I've got a letter to finish.\""], TrainerCell.NAMES[i])


static func _junior_talk(n: Dictionary) -> void:
	var i := int(n.get("junior", 0))
	if not GameState.flag("hoss_confessed"):
		await Story.say(["One of Sable's juniors. \"She'll be waiting at the arena. She's always waiting.\""], ScarabaTown.JUNIORS[i])
		return
	await Story.say(["We're going home to Scaraba with you. Sable's going to make us practise till we drop, and I can't wait."], ScarabaTown.JUNIORS[i])


# ---------------------------------------------------------------- the reunion and Clem
static func _reunion(world) -> void:
	await Story.say(["The church door bangs open and the whole square turns to look. Sable's juniors come out first, blinking in the sun."])
	await Story.say(["Lio! LIO! You're really— put me down, you're covered in cave dirt—"], "Kip")
	await Story.say(["Bea! You wrote! You're home!"], "Junie")
	await Story.say(["Orin. Orin, I looked everywhere. ...Don't you dare say you're sorry."], "Tamsin")
	await Story.say(["The trainers are home, and the square fills up with people who put up posters and people who read them. Somebody starts ringing the gate bell.",
		"The posters come down. All of them, except one, for luck."])
	GameState.set_flag("trainers_freed")
	UI.toast("The missing trainers are home!")
	if ScarabaCastle.live:
		await _homecoming(world)
	else:
		await Story.say(["Ammon: We'll go back to Scaraba with you. All three of us. Sable can shout at us there."], "Ammon")
	await _clem_farewell()


static func _clem_farewell() -> void:
	if GameState.flag("clem_left"):
		return
	GameState.set_flag("clem_left")
	await Story.say(["Clem comes out last, his hat pulled down. He stops in front of you and turns something over in his palm: a chip of grey-green stone, lit from inside.",
		"\"Earth shard. Found it in the well when I was small. It's what I do the tricks with.\""], "Clem")
	await Story.say(["He makes a fist and a little cairn of dust rises off the cobbles, stands, and falls.",
		"\"I want to be a real wizard. Not like Hoss says. Like the old ones.\"",
		"\"The fire temple's the only one I've heard of. Up past Caldera Road. I'm going to ask it for a teacher.\""], "Clem")
	await Story.say(["He puts the shard away, tips his hat, and walks off up the street without looking back."], "Clem")
	UI.toast("Clem has left for the Caldera Road.")


# ---------------------------------------------------------------- live: C12 to C14 (docs/scaraba-castle-plan.md)
## How many of the four held groups the hero has found.
static func found() -> int:
	return GROUPS.filter(func(g): return GameState.flag("tunnel_%s_freed" % g)).size()


## The journal's next step for these beats, "" outside them.
static func next_goal() -> String:
	if not ScarabaCastle.live or not GameState.flag("gust_learned"):
		return ""
	if _ambush_due():
		return "The sheriff is locked in his own jail, and Sable with him. Ride the gate wagon to Dustwell and try the jail."
	if GameState.flag("jail_ambush") and not GameState.flag("hoss_confessed"):
		return "Everyone was moved to the caves under the Dustwell church. Find the trainers, the wizards, the sheriff and Sable (%d of 4 found)." % found()
	if GameState.flag("hoss_confessed") and not GameState.flag("trainers_freed"):
		return "Everyone is found. Go back up to Dustwell's square."
	if GameState.flag("twins_home") and not GameState.crests.has(WorldDB.ARENAS["sundown"]["crest"]):
		return "Sable is home in Scaraba. Challenge her at the arena for the Spur Crest."
	return ""


static func _ambush_due() -> bool:
	return GameState.flag("gust_learned") and not GameState.flag("jail_ambush") and not GameState.flag("trainers_freed")


static func _is_jail(map: Dictionary) -> bool:
	return String(map.get("room_key", "")) == "jail" and String(map.get("parent", "")) == "dustwell"


static func _person(id: String, person_name: String, at: Vector2i, look: Dictionary, extra := {}) -> Dictionary:
	var n := {"kind": "story", "id": id, "name": person_name, "pos": at, "look": look, "facing": Vector2i(0, 1), "still": true, "story": true}
	n.merge(extra, true)
	return n


static func _keeper(i: int, id: String, at: Vector2i, extra := {}) -> Dictionary:
	var n := _person(id, String(AirTemple.KEEPERS[i]["name"]), at, AirTemple.keeper_look(i), extra)
	n["keeper"] = i
	return n


static func _sable_look() -> Dictionary:
	# the hat and hair were her disguise (world_db.gd "rescued_look")
	return WorldDB.arena_look("sundown", {"sable_rescued": true})


static func _twin(who: String, at: Vector2i) -> Dictionary:
	return _person("church_home", who.capitalize(), at, ScarabaTown.TAM_LOOK if who == "tam" else ScarabaTown.SAFFI_LOOK,
		{"who": who, "scale": 0.72, "story": false})


## Everyone the live chapter adds: the jail ambush, the tunnels, the square, the sheriff's household and the temple.
static func _live_npcs(map: Dictionary, room: String) -> Array:
	var out := []
	var id := String(map.get("id", ""))
	if id == "dustwell" and GameState.flag("hoss_confessed") and not GameState.flag("trainers_freed"):
		out.append(_person("church_home", SABLE, OUT_SABLE, _sable_look(), {"who": "sable"}))
		out.append(_person("church_home", "Inspector Grubb", OUT_SHERIFF, ScarabaTown.GRUBB_LOOK, {"who": "sheriff"}))
		for i in OUT_WIZARDS.size():
			out.append(_keeper(i, "church_keeper", OUT_WIZARDS[i]))
	elif _is_jail(map):
		if _ambush_due():
			for i in JAIL_AT.size():
				out.append(_person("church_guard", "Jackal", JAIL_AT[i], SENTRY_LOOKS[i % 2], {"post": "jail", "facing": Vector2i(1, 0)}))
		elif GameState.flag("twins_home"):
			out.append(_person("church_home", "Inspector Grubb", HOME_AT["sheriff"], ScarabaTown.GRUBB_LOOK, {"who": "sheriff", "story": false}))
			out.append(_twin("tam", HOME_AT["tam"]))
			out.append(_twin("saffi", HOME_AT["saffi"]))
	elif room == "center" and String(map.get("parent", "")) == "sundown" and GameState.flag("twins_home"):
		for i in TEMPLE_AT.size():
			out.append(_keeper(i, "church_keeper", TEMPLE_AT[i], {"story": false}))
	elif room.begins_with("tunnel_"):
		out.append_array(_tunnel_npcs(map, room))
	return out


static func _tunnel_npcs(map: Dictionary, room: String) -> Array:
	var out := []
	if GameState.flag("hoss_confessed"):
		return out
	var at: Dictionary = map.get("anchors", {})
	if room == "tunnel_hall" or room == "tunnel_deep":
		for gate in (["trainers", "wizards"] if room == "tunnel_hall" else ["sheriff", "leader"]):
			if GameState.flag("tunnel_%s_open" % gate):
				continue
			for k in 2:
				var beside := "guard_%s_%d" % [gate, k]
				if at.has(beside):
					out.append(_person("church_guard", "Jackal Guard", at[beside], SENTRY_LOOKS[k], {"post": gate}))
		var i := 3 if room == "tunnel_hall" else 4
		var sentry := "sentry_hall" if room == "tunnel_hall" else "sentry_deep"
		if at.has(sentry) and not GameState.flag("church_sentry_%d" % i):
			out.append(_sentry(i, at[sentry]))
		return out
	var group := room.trim_prefix("tunnel_")
	if not group in GROUPS or GameState.flag("tunnel_%s_freed" % group):
		return out
	var cell := {"cell": group}
	match group:
		"trainers":
			for i in 3:
				var trainer := _trainer(i, at.get(["captive_lio", "captive_bea", "captive_orin"][i], Vector2i(4 + i * 2, 3)))
				var junior := _junior(i, at.get("captive_junior_%d" % i, Vector2i(5 + i * 2, 5)))
				for n in [trainer, junior]:
					n["cell"] = group
					n["story"] = true
					out.append(n)
		"wizards":
			for i in 5:
				out.append(_keeper(i, "church_captive", at.get("captive_wizard_%d" % i, Vector2i(4 + i, 3)), cell))
		"sheriff":
			out.append(_person("church_captive", "Inspector Grubb", at.get("captive_sheriff", Vector2i(4, 3)), ScarabaTown.GRUBB_LOOK, cell))
		"leader":
			out.append(_person("church_captive", SABLE, at.get("captive_leader", Vector2i(8, 3)), _sable_look(), cell))
			var hoss := _hoss(at.get("boss_leader", Vector2i(8, 6)), "tunnel")
			hoss["cell"] = group
			out.append(hoss)
			for k in 2:
				var post := "guard_leader_in_%d" % k
				out.append(_person("church_guard", "Jackal Guard", at.get(post, Vector2i(6 + k * 4, 3)), SENTRY_LOOKS[k], cell))
	if group != "leader":
		var post := "guard_%s_in" % group
		if at.has(post):
			out.append(_person("church_guard", "Jackal Guard", at[post], SENTRY_LOOKS[GROUPS.find(group) % 2], cell))
	return out


## Live arrivals. True when a scene has played and there is nothing left for the old chapter to do here.
static func _live_enter(world, room: String) -> bool:
	var id := String(world.map_id)
	# the twins walk with the hero in Dustwell until the sheriff takes them in (scaraba_town.gd waits for Grubb's report)
	if (id == "dustwell" or id.begins_with("dustwell#")) and GameState.flag("gust_learned") and GameState.flag("met_twins") \
			and not GameState.flag("twins_home"):
		ScarabaTown._spawn_followers(world)
	if _is_jail(world.map):
		if _ambush_due():
			await _jail_ambush(world)
		return true
	if room.begins_with("tunnel_"):
		var group := room.trim_prefix("tunnel_")
		if group in GROUPS:
			await _cell_scene(world, group)
		return true
	return false


static func _jail_ambush(world) -> void:
	if not _ambush_due():
		return
	await Story.say(["Took your time. Looking for a sheriff? A windcaller?",
		"Cells are empty, sandwalker. And the door's behind you now.",
		"Our lads swept your wizards out of that pyramid while you were still on the wagon."], "Jackal")
	var res: String = await Story.trainer_battle(jail_def())
	if res != "win":
		return
	GameState.set_flag("jail_ambush")
	# (the old church gates read these: the door's bandits leave, and the church is open)
	GameState.set_flag("grubb_report")
	GameState.set_flag("church_entered")
	await Story.say(["All right! The caves. Under the church. Everyone got moved down there.",
		"Trainers, wizards, your sheriff, the lady with no hat. Here, the church key. I never saw you."], "Jackal")
	await Story.say(["They marched the sheriff out the back. I was told to look at the wall, and I looked at it very hard."], "Deputy Rusk")
	_remove(world, func(n): return n.get("id", "") == "church_guard")
	UI.toast("The Dustwell church is open.")


static func jail_def() -> Dictionary:
	return {"name": "Jackal", "cls": "Jackal", "look": SENTRY_LOOKS[0], "team": [[9, 19, false], [6, 19, false], [33, 20, false]],
		"shield": 1, "defeat": "Stop, stop! I'll talk."}


## Two guards at a barred gate, one fight: the gate sinks into the floor behind them.
static func _gate_fight(world, group: String) -> void:
	if not group in GROUPS or GameState.flag("tunnel_%s_open" % group):
		return
	await Story.say(["Nobody opens this one. Hoss's orders."], "Jackal Guard")
	var res: String = await Story.trainer_battle({"name": "Jackal Guard", "cls": "Jackal", "look": SENTRY_LOOKS[0],
		"team": [[6, 23, false], [33, 23, false]], "defeat": "Take the key. Take it!"})
	if res != "win":
		return
	GameState.set_flag("tunnel_%s_open" % group)
	Sfx.play("door")
	# (the gate's doorway is the wall tile behind its "gate_<group>" anchor)
	var anchors: Dictionary = world.map.get("anchors", {}) if is_instance_valid(world) else {}
	if anchors.has("gate_%s" % group) and world.room_walls != null:
		world.room_walls.open_door(anchors["gate_%s" % group] + Vector2i.UP, 1.6)
	_remove(world, func(n): return n.get("id", "") == "church_guard" and n.get("post", "") == group)
	UI.toast("The gate is open.")


## The fight for one cell, and whoever was in it walking free.
static func _cell_scene(world, group: String) -> void:
	if not group in GROUPS or GameState.flag("tunnel_%s_freed" % group) or GameState.flag("hoss_confessed"):
		return
	var res: String
	if group == "leader":
		await Story.say(["You again. Every door I shut, there you are.",
			"Trainers go to the city as freight. Wizards fetch double. And her? Arena masters don't come cheap."], "Bandit Hoss")
		res = await Story.trainer_battle(hoss_def())
	else:
		await Story.say(["Back up the ladder. There's nothing for you in here."], "Jackal Guard")
		var teams := {"trainers": [[12, 24, false], [21, 24, false]], "wizards": [[9, 24, false], [33, 24, false]],
			"sheriff": [[6, 24, false], [12, 25, false]]}
		res = await Story.trainer_battle({"name": "Jackal Guard", "cls": "Jackal", "look": SENTRY_LOOKS[GROUPS.find(group) % 2],
			"team": teams[group], "defeat": "I only hold the keys!"})
	if res != "win":
		return
	GameState.set_flag("tunnel_%s_freed" % group)
	match group:
		"trainers":
			await Story.say(["You came down here for us? Tell me there's still sun up there."], "Lio")
			await Story.say(["Sable's going to make us practise till we drop, and I can't wait."], "Ammon")
		"wizards":
			await Story.say(["They tied our hands, not our eyes. The Windcaller was taken deeper.",
				"We will find our own way up."], String(AirTemple.KEEPERS[0]["name"]))
		"sheriff":
			await Story.say(["Locked in my own jail, then dragged down a hole. None of that goes in a report."], "Inspector Grubb")
		"leader":
			await Story.say(["Fine! Strongbox, up in the nave. Take the key and get out."], "Bandit Hoss")
			await Story.say(["Yes, I'm a wizard. The hat was doing a lot of work.", "Thank you. Now let's get the others."], SABLE)
	_remove(world, func(n): return n.get("cell", "") == group)
	UI.toast("Found %d of 4." % found())
	if found() == GROUPS.size():
		await _all_found()


static func _all_found() -> void:
	GameState.set_flag("hoss_confessed")
	GameState.set_flag("jackals_disbanded")
	GameState.set_flag("sable_rescued")
	await Story.say(["That's everyone. The Dustwell gang pulls off its sashes and scatters: home, or up the freight road to the city.",
		"Time to go up into the daylight."])
	UI.toast("The Jackals of Dustwell have disbanded.")


## C14, on the square after the reunion: Sable goes home, the sheriff keeps the twins, the wizards take the temple.
static func _homecoming(world) -> void:
	await Story.say(["My arena has been dark long enough. I'm going home to Scaraba, and the three of you are coming.",
		"You. When you're ready, come and earn that crest."], SABLE)
	if GameState.flag("met_twins"):
		await Story.say(["The twins stay here with me. A sheriff's roof beats a storeroom."], "Inspector Grubb")
		await Story.say(["Come back and see us. Promise?"], "Saffi")
	GameState.set_flag("twins_home")
	if is_instance_valid(world):
		var followers: Node = world.get_node_or_null("TwinFollowers")
		if followers != null:
			followers.name = "TwinFollowersGone"
			followers.queue_free()
	await Story.say(["Scaraba's little temple has stood empty too long. We will take it up, and watch over the town."],
		String(AirTemple.KEEPERS[0]["name"]))
	_remove(world, func(n): return n.get("id", "") in ["church_keeper", "church_junior"] or n.get("who", "") in ["sable", "sheriff"])
	UI.toast("Sable has gone home. Scaraba's arena is open.")


static func _remove(world, which: Callable) -> void:
	if not is_instance_valid(world):
		return
	for n in world.npcs.values().filter(which):
		world.remove_npc(n)


static func _home_talk(who: String) -> void:
	match who:
		"sable":
			await Story.say(["Scaraba first. Then we'll see what you've got."], SABLE)
		"sheriff":
			await Story.say(["Quiet town. I intend to keep it that way, and those two in it."], "Inspector Grubb")
		"tam":
			await Story.say(["He lets us polish the badge. Only polish."], "Tam")
		"saffi":
			await Story.say(["I can lift his hat with a gust. He pretends not to notice."], "Saffi")


static func _keeper_talk(i: int) -> void:
	var lines := ["The wind is clean over Scaraba again. Rest your beasts whenever you pass.",
		"Practise your Gust. Softly at first.",
		"Three stones, and you still ask directions. Good. Allweavers who don't are trouble.",
		"The nurse has shown us where the kettle is. We are content.",
		"Sable laughs about the hat. We told her it was a terrible hat."]
	await Story.say([lines[i % lines.size()]], String(AirTemple.KEEPERS[i % AirTemple.KEEPERS.size()]["name"]))


# ---------------------------------------------------------------- the nave's fittings
static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m


static func _box(parent: Node3D, size: Vector3, at: Vector3, colour: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(colour)
	mi.position = at
	parent.add_child(mi)


## A stone well mouth: a ring of blocks, a black drop, and a bucket on the rim.
static func _well_node() -> Node3D:
	var root := Node3D.new()
	var stone := Color("#8e877a")
	for i in 8:
		var a := TAU * i / 8.0
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.3, 0.5, 0.42)
		mi.mesh = bm
		mi.material_override = _mat(stone)
		mi.position = Vector3(cos(a) * 0.45, 0.25, sin(a) * 0.45)
		mi.rotation.y = -a
		root.add_child(mi)
	var hole := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.32
	disc.bottom_radius = 0.32
	disc.height = 0.04
	hole.mesh = disc
	hole.material_override = _mat(Color("#0c0a10"))
	hole.position.y = 0.03
	root.add_child(hole)
	_box(root, Vector3(0.4, 0.05, 0.05), Vector3(0, 1.6, 0), Color("#6a5238"))
	for x in [-0.2, 0.2]:
		_box(root, Vector3(0.06, 1.6, 0.06), Vector3(x, 0.8, 0), Color("#6a5238"))
	var bucket := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.14
	cm.bottom_radius = 0.11
	cm.height = 0.24
	bucket.mesh = cm
	bucket.material_override = _mat(Color("#7a5636"))
	bucket.position = Vector3(0.3, 0.14, 0.3)
	root.add_child(bucket)
	return root


## The air mages' emblem: two rings of bronze set in the wall, no cross.
static func _emblem_node() -> Node3D:
	var root := Node3D.new()
	var bronze := Color("#c8a050")
	for r in [[0.52, 0.07], [0.28, 0.05]]:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = float(r[0]) - float(r[1])
		tm.outer_radius = float(r[0])
		tm.rings = 24
		tm.ring_segments = 8
		ring.mesh = tm
		ring.material_override = _mat(bronze)
		ring.rotation.x = PI / 2.0
		root.add_child(ring)
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0
		_box(root, Vector3(0.06, 0.34, 0.05), Vector3(cos(a) * 0.68, sin(a) * 0.68, 0), bronze)
	return root


