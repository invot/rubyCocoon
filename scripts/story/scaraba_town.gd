extends RefCounted
## Scaraba (map `sundown`) on the hero's first visit (docs/scaraba-implementation-plan.md WP4; the outline's §3):
## Captain Dalton's briefing; Windcaller Sable, who won't fight while her three juniors are missing; Inspector Grubb,
## Dustwell's sheriff, who hands over his house and won't go down to its cistern; Tam and Saffi in the old cistern under
## it, who then follow the hero; and the town's accuser, gate proverb, caravan prayer and Tamsin's lead. Residents'
## chatter changes over four states (state(): first visit, after Valkoog, after the church, after Sable).
##
## With ScarabaCastle.live on (docs/scaraba-castle-plan.md, beats C1 to C4): nobody stops the hero at the gate. The
## story comes out as the hero asks around: the townsfolk can't square the handbills with the twins they know, and
## Dustwell's sheriff has gone missing (sheriff_asked). The castle museum's staff saw him go through the staff door
## (sheriff_seen), and behind the shelves of the storage room there is the old way down (castle_passage). Grubb, the
## cistern twins and the juniors' empty places are gone, the Jackals keep to their yard and tell nothing, and they
## leave town once Gust is learned.

const ScarabaCastle = preload("res://scripts/story/scaraba_castle.gd")
const Museum = preload("res://scripts/data/maps/castle_museum_maps.gd")

const BART_LOOK := {"skin": "#c8946a", "hair": "#2a1a10", "shirt": "#8a3a22", "pants": "#4a3a2a", "hat": "#3a2a1a", "outfit": "coat"}
const JACKAL_LOOKS := [{"skin": "#d8a880", "hair": "#3a2a1a", "shirt": "#7a3a2a", "pants": "#4a3a2a", "hat": "#4a3a2a"},
	{"skin": "#b07850", "hair": "#1a1210", "shirt": "#6a4a2a", "pants": "#3a2a1a", "hat": "#5a3a22"}]
## (Dustwell's sheriff: he is away from his own jail for this whole chapter, Story._deputy says so)
# Dustwell's sheriff, and old: a wide ranger's hat, grey hair and drooping moustache, a leather waistcoat and star.
const GRUBB_LOOK := {"model": "tf63", "skin": "#c8946a", "hair": "#c8c8d0", "eyes": "#4a2e1c", "hairdo": 0,
	"shirt": "#c8b088", "pants": "#3f342a", "shoes": "#3a2a1e", "shoe_trim": "#3a2a1e", "shoes_style": 3, "vest": "#7a5636",
	"hat_style": 9, "hat": "#3d2f22", "star": "#f5c542", "mustache": "#d8d8d0", "glasses": false}
const TAM_LOOK := {"skin": "#b07850", "hair": "#1a1210", "shirt": "#5ab0c8", "pants": "#c8b088"}
const SAFFI_LOOK := {"skin": "#b07850", "hair": "#1a1210", "shirt": "#e8d070", "pants": "#c8b088", "hair_style": 1, "body": "female"}
const ACCUSER_LOOK := {"skin": "#c89070", "hair": "#d8d0c0", "shirt": "#a83a5a", "pants": "#5a3a4a", "outfit": "robe", "hair_style": 1, "body": "female"}
const WARDEN_LOOK := {"skin": "#a87050", "hair": "#e8e0d0", "shirt": "#2f4a7a", "pants": "#e2d4b4", "hat": "#ece2cc", "outfit": "coat"}
const DRIVER_LOOK := {"skin": "#d8a880", "hair": "#5a3a22", "shirt": "#c89040", "pants": "#5a4a3a", "hat": "#e8d8a0"}
const TAMSIN_LOOK := {"skin": "#f0c8a0", "hair": "#8a3a20", "hair_style": 1, "body": "female", "shirt": "#f2c14e", "pants": "#3a5a4a", "hat": "#c86a3a", "pack": true}
## Sable's three juniors (U17), missing until the church; their places in her arena stand empty until they're home
const JUNIORS := ["Ammon", "Isis-Rae", "Djed"]
const JUNIOR_LOOKS := [{"skin": "#c89070", "hair": "#2a1a10", "shirt": "#3a7ab0", "pants": "#3a3a48"},
	{"skin": "#e8c0a0", "hair": "#8a5a2a", "shirt": "#b04a6a", "pants": "#4a3a4a", "body": "female", "hair_style": 1},
	{"skin": "#a87050", "hair": "#1a1210", "shirt": "#c8a040", "pants": "#3a4a3a"}]
const JUNIOR_PLACES := [Vector2i(1, 3), Vector2i(11, 3), Vector2i(11, 4)]
## the den they keep in the adobe house off the south street (sundown building 10, interior_maps.gd "jackal_den"):
## the crew's handbill press, their freight and their bedrolls, kept by Rook
const DEN_AT := Vector2i(3, 2)
const GRUBB_AT := Vector2i(6, 35)
const BART := "Bart the Jackal"
## the castle museum's people, on castle_museum_maps.gd's anchors
const CLERK := "Clerk Mina"
const CLERK_LOOK := {"skin": "#c89070", "hair": "#2a1a10", "hair_style": 1, "body": "female", "shirt": "#2f6f78", "pants": "#3a3a48"}
const GUIDE := "Guide Selim"
const GUIDE_LOOK := {"skin": "#a87050", "hair": "#c8c0b0", "shirt": "#c8a040", "pants": "#4a3a3a", "outfit": "coat"}
const TICKET_PRICE := 50
## the storage room's shelves, a tile out from the old door they hide (castle_museum_maps.gd, "castle_back_rooms")
const SHELVES_AT := Vector2i(8, 1)


static func state() -> String:
	if GameState.flag("north_road_open"):
		return "sable"
	if GameState.flag("trainers_freed"):
		return "church"
	if GameState.flag("gust_learned"):
		return "valkoog"
	return "first"


## Scaraba's story people (Story.extra_npcs), and in its buildings the arena's empty places and the twins.
static func npcs(map: Dictionary) -> Array:
	var out := []
	var parent := String(map.get("parent", map.get("id", "")))
	if map.get("id", "") == "sundown":
		if not ScarabaCastle.live and not GameState.flag("grubb_report"):
			out.append({"kind": "story", "id": "grubb", "name": "Inspector Grubb", "pos": GRUBB_AT, "look": GRUBB_LOOK, "facing": Vector2i(0, 1),
				"still": true, "story": not GameState.flag("met_grubb")})
		out.append({"kind": "story", "id": "scaraba_accuser", "name": "Madam Hadiza", "pos": Vector2i(19, 26), "look": ACCUSER_LOOK, "facing": Vector2i(0, 1), "still": true})
		out.append({"kind": "story", "id": "scaraba_warden", "name": "Gatewarden Omari", "pos": Vector2i(17, 41), "look": WARDEN_LOOK, "facing": Vector2i(-1, 0), "still": true,
			"story": _news_at_gate()})
		out.append({"kind": "story", "id": "scaraba_driver", "name": "Caravan Driver Nkem", "pos": Vector2i(25, 26), "look": DRIVER_LOOK, "facing": Vector2i(0, 1), "still": true})
		if not GameState.flag("trainers_freed"):
			out.append({"kind": "story", "id": "scaraba_tamsin", "name": "Tamsin", "pos": Vector2i(27, 26), "look": TAMSIN_LOOK, "facing": Vector2i(0, 1), "still": true,
				"story": not GameState.flag("tamsin_lead")})
		if ScarabaCastle.live and _jackals_here():
			out.append_array(_yard_jackals(map))
	elif parent == "sundown" and map.get("room_key", "") == "arena":
		if GameState.flag("trainers_freed"):
			# (home from the church: they ran ahead to the arena while the wagon came in)
			for i in 3:
				out.append(_junior(i, JUNIOR_PLACES[i]))
		elif not ScarabaCastle.live:
			for i in 3:
				out.append({"kind": "story", "id": "junior_place", "junior": i, "name": "", "pos": JUNIOR_PLACES[i], "scene": _empty_place(i),
					"facing": Vector2i(0, 1), "still": true})
	elif parent == "sundown" and map.get("room_key", "") == "jackal_den":
		# (empty once the gang stands down, after the church)
		if not GameState.flag("jackals_disbanded") and (not ScarabaCastle.live or _jackals_here()):
			out.append({"kind": "story", "id": "jackal_den", "name": "Rook", "pos": DEN_AT, "look": JACKAL_LOOKS[1],
				"facing": Vector2i(0, 1), "still": true, "story": true})
	elif ScarabaCastle.live and parent == "sundown" and map.get("room_key", "") == "castle_museum":
		out.append_array(_museum_people(map))
	elif ScarabaCastle.live and map.get("room_key", "") == "castle_back_rooms" and not _passage_open():
		out.append({"kind": "story", "id": "storage_shelves", "name": "", "pos": SHELVES_AT, "scene": _shelves(),
			"facing": Vector2i(0, 1), "still": true, "blocking": true, "story": true})
	elif ScarabaCastle.live and parent == "sundown" and map.get("room_key", "") == "placard_blank":
		out.append_array(_blank_placard_piece(map))
	elif not ScarabaCastle.live and map.get("room_key", "") == "twins_cistern" and not GameState.flag("met_twins"):
		var tam: Vector2i = map.get("anchors", {}).get("tam", Vector2i(3, 3))
		var saffi: Vector2i = map.get("anchors", {}).get("saffi", Vector2i(6, 3))
		out.append({"kind": "story", "id": "twin", "twin": "tam", "name": "Tam", "pos": tam, "look": TAM_LOOK, "facing": Vector2i(0, 1), "still": true,
			"scale": 0.72, "story": true})
		out.append({"kind": "story", "id": "twin", "twin": "saffi", "name": "Saffi", "pos": saffi, "look": SAFFI_LOOK, "facing": Vector2i(0, 1), "still": true,
			"scale": 0.72, "story": true})
	return out


static func talk(world, n: Dictionary) -> void:
	match String(n["id"]):
		"scaraba_jackal":
			await _yard(world, n)
		"museum_clerk":
			await _clerk(world)
		"museum_guide":
			await _guide(world)
		"storage_shelves":
			await _move_shelves(world, n)
		"museum_blank":
			await _blank_placard(world)
		"grubb":
			await _grubb(world, n)
		"jackal_den":
			await _den()
		"twin":
			await _twins(world)
		"junior_place":
			var name: String = JUNIORS[int(n["junior"])]
			await Story.say(["%s's place at the ringside. A rolled-up practice banner, a water gourd, and a towel folded just so. Nobody's touched them in days." % name])
		"junior":
			var i := int(n.get("junior", 0))
			await Story.say(["Sable's got a list of everything we missed. It's a long list.",
				"Go on, challenge her. She's been waiting for someone worth it."], JUNIORS[i])
		"scaraba_accuser":
			await _accuser()
		"scaraba_warden":
			if await _warden(world):
				return
			await Story.say([["The desert tests whoever crosses it. Finding the way by the star is the test. Arriving is just the answer.",
					"That's what my grandmother told every caravan at this gate. Most of them nodded and got lost anyway."],
				["Back from the temple? Then the desert's let you pass twice. That's more than it does for most."],
				["The trainers are home, they say. The gate bell rang for an hour. My ears are still ringing."],
				["Riposo Valley's past the north gate. The soldiers there say you've earned it. I'd say so too."]][["first", "valkoog", "church", "sable"].find(state())], "Gatewarden Omari")
		"scaraba_driver":
			if await _driver():
				return
			await Story.say(["Before every crossing we say the caravan prayer: \"Winds, keep the way. Stars, show the way. Sand, forget we passed.\"",
				"Three caravans haven't come back this week. I've started saying it twice."] if state() == "first"
				else ["The caravans are rolling again. I still say the prayer. Twice. Habits are hard to break."], "Caravan Driver Nkem")
		"scaraba_tamsin":
			await _tamsin()


## Rook, keeping the Jackals' den: what the gang has taken, and where Bart has got to, as the story goes on.
static func _den() -> void:
	if GameState.flag("guardian_air"):
		if ScarabaCastle.live:
			await Story.say(["Bart took the boys out after those wizards. I mind the press. That's the job."], "Rook")
			return
		await Story.say(["Bart came back from the temple road in a black mood and cleared us all out of the den. He's out at the hideout, and he doesn't want visitors.",
			"You didn't hear it from me. I'm not even here."], "Rook")
		return
	if ScarabaCastle.live:
		await Story.say(["Mind the door on your way out. This isn't a shop.",
			"The press? We print things. You ask a lot for somebody who wandered in."], "Rook")
		return
	await Story.say(["Mind the door on your way in. This is the Jackals' den, not a shop.",
		"The house? We rent it. The family that had it found the neighbourhood too noisy."], "Rook")
	await Story.say(["That's the press the handbills came off. Bart wrote every word of it himself, and made us all read it twice.",
		"Those are freight crates, which is not the same as stolen. Mostly."], "Rook")
	await Story.say(["Bart's out at the gate, handing paper to anybody who walks in from the desert. If you want the share he's offering, you'll want to be quick and you'll want to be useful."], "Rook")


## Dalton's briefing, rewritten (WP4): three caravans and three trainers, the seals and the tag, why the watch can't
## move, and why the pyramid goes unguarded. (Story._sheriff calls this before the bounty.)
static func dalton_briefing() -> void:
	var first := not GameState.flag("met_sheriff")
	GameState.set_flag("met_sheriff")
	var dalton := "Captain Dalton"
	if not first:
		await Story.say(["Find out what's under all this. I can't touch Gearheart, but I can hold a road open for whoever can."
			if ScarabaCastle.live or not GameState.flag("met_twins") else "Grubb's niece and nephew, mixed up with Valkoog? Then go. Bring me something from inside I can act on."], dalton)
		return
	await Story.say(["Welcome to Scaraba. Captain Dalton, gate watch. You came across the desert? On foot? Then you've got more sense than most, or less.",
		"Three caravans gone this week. Three young trainers with them. Every abandoned wagon we find has the same seal on it: Gearheart freight."], dalton)
	if GameState.item_count("freight_tag") > 0:
		await Story.say(["Hold on. Where did you get that tag? Mesa Trail scree? ...That's the same seal. Same freight number series, too.",
			"That's the first thing I've had that ties a Gearheart wagon to the trainers' road. I'll copy the number down. Keep the tag."], dalton)
	else:
		await Story.say(["If you came up the Mesa Trail and saw anything with that seal on it, I'd want to know. It'd be the first thing I could act on."], dalton)
	await Story.say(["Why don't I ride out myself? My watch is on the gate and the caravans, every hour of the day, and the Jackals know it.",
		"And even if I caught a wagon, the law stops at Cogsworth's contracts. Gearheart freight is Gearheart's business, on paper."], dalton)
	await Story.say(["Valkoog? Nobody guards it. Nobody needs to. The traps have kept everyone out for a thousand years.",
		"If the Jackals think there's treasure in there, let them break their necks finding out. The pyramid can wait until somebody brings me something from inside."], dalton)
	if _sheriff_sought():
		await Story.say(["And the wind twins on those handbills... I've known that pair since they were small. I can't picture it. Still, a complaint is a complaint.",
			"Your sheriff from Dustwell, Inspector Grubb, was asking about them. Nobody at my desk has seen him since. If you're talking to people anyway, ask after him."], dalton)
		GameState.set_flag("sheriff_asked")


## The juniors come home after the church (docs/scaraba-implementation-plan.md WP9): Sable sees them at their places,
## and her arena opens (sable_trainers_home).
static func _juniors_home(world) -> void:
	GameState.set_flag("sable_trainers_home")
	await Story.say(["The arena is quiet except for the wind in the high windows. Sable is on the bottom bench with three rolled-up practice banners across her knees.",
		"Then she looks up. Ammon, Isis-Rae and Djed are at their places, still in their road clothes and cave dust."])
	await Story.say(["\"You're late,\" Sable says. \"All three of you. Late for practice, late for me.\"",
		"\"We were in a cage, Windcaller,\" says Djed.",
		"\"Then you're late for practice,\" she says, and holds all three of them at once."], "Windcaller Sable")
	await Story.say(["She straightens up and looks at you over their heads. \"You brought them home. The arena opens for you. Whenever you're ready, I'll show you the wind.\""], "Windcaller Sable")
	UI.toast("Sable's arena is open again.", "pin")
	if is_instance_valid(world):
		world.refresh_npc_marks()


## One of Sable's juniors at their ringside place, home again.
static func _junior(i: int, at: Vector2i) -> Dictionary:
	return {"kind": "story", "id": "junior", "junior": i, "name": JUNIORS[i], "pos": at, "look": JUNIOR_LOOKS[i],
		"facing": Vector2i(0, 1), "still": true, "story": true}


## Sable won't fight while her three juniors are missing (A14).
static func sable_waits(leader: String) -> void:
	if ScarabaCastle.live:
		# (no juniors to wait for in the castle chapter; a held Sable is places.gd's own line)
		await Story.say(["%s isn't taking challengers yet. Come back when this trouble's over." % leader], "Arena Host")
		return
	GameState.set_flag("met_sable")
	await Story.say(["Not today, trainer. The arena doesn't open with empty benches.",
		"Ammon, Isis-Rae and Djed. My three juniors. They rode out with the last caravan and never rode back.",
		"Find what happened to those caravans, and you'll find them. Bring them home, and I'll give you the hardest battle this town has."], leader)


static func _accuser() -> void:
	match state():
		"first":
			await Story.say(["My purse! Snatched right out of my hand by a gust of wind, in the middle of the market!",
				"Everyone says it was Tam and Saffi. The handbills say it. But I've sold those two dates since they could walk, and they always said thank you.",
				"Such good children. I can't make it fit, and I can't make my purse come back either."], "Madam Hadiza")
			if ScarabaCastle.live and GameState.item_count("jackal_handbill") == 0:
				GameState.receive_item("jackal_handbill")
				UI.toast("Received the Jackals' Handbill!", "item:jackal_handbill")
				await Story.say(["Here, have one. They're on every post. I'm sick of looking at it."], "Madam Hadiza")
			if _sheriff_sought() and GameState.flag("sheriff_asked"):
				await Story.say(["Your sheriff? He asked me who had actually seen those two take anything. I had to think.",
					"I hadn't. I'd only felt the wind."], "Madam Hadiza")
		"valkoog":
			await Story.say(["The Jackals took their handbills down in a hurry. Funny. My purse turned up in Bart's crew's camp, the watch says.",
				"...I'm not apologising to a pair of eight-year-olds. Not yet."], "Madam Hadiza")
		_:
			await Story.say(["I baked the twins a date cake. It's an apology. Don't tell anyone it's an apology."], "Madam Hadiza")


## Gatewarden Omari, who sees everyone in and out: the first to tell of the sheriff. False once there's no one to seek.
static func _warden(world) -> bool:
	if not _sheriff_sought():
		return false
	var omari := "Gatewarden Omari"
	if not GameState.flag("sheriff_asked"):
		GameState.set_flag("sheriff_asked")
		await Story.say(["Welcome to Scaraba. Up from Dustwell? Then you're the second this week. The first wore a sheriff's star.",
			"He asked about the wind twins before he asked for water."], omari)
		await Story.say(["I watched those two grow up under this gate. Good kids. Always were. Whatever the handbills say, I have trouble believing it.",
			"Your sheriff hasn't gone back out. If he's a friend of yours, ask around."], omari)
		if is_instance_valid(world):
			world.refresh_npc_marks()
	elif GameState.flag("sheriff_seen"):
		await Story.say(["Into the castle and not out again? Then go gently. It's a great deal bigger underneath than it looks."], omari)
	else:
		await Story.say(["The sheriff? In by this gate, and not out by it. He asked me the way to the castle, up at the north end."], omari)
	return true


static func _driver() -> bool:
	if state() != "first" or not _sheriff_sought():
		return false
	var nkem := "Caravan Driver Nkem"
	await Story.say(["They're saying the twins blew those caravans off the road. Saffi patched my water skin once. Tam tried to help and soaked us both.",
		"Thieves? Those two? I don't see it."], nkem)
	if GameState.flag("sheriff_asked"):
		await Story.say(["The sheriff bought bread and a sack of dried figs off my wagon, then walked off north.",
			"A lot of breakfast for one old man."], nkem)
	return true


static func _tamsin() -> void:
	GameState.set_flag("tamsin_lead")
	await Story.say(["You! From Dustwell! I followed Orin's trail all the way here. I'm not going home without him.",
		"The men hanging round Dustwell's old church have a jackal brand on their boots. So do the ones in the yard here.",
		"I don't know what it means yet. I don't like it."], "Tamsin")
	if _sheriff_sought() and GameState.flag("sheriff_asked"):
		await Story.say(["Grubb? I saw him once, heading for the castle and looking over his shoulder."], "Tamsin")


static func _grubb(world, n: Dictionary) -> void:
	# after Valkoog and the road fight: the anticlimax. He does not care about Allweavers; he cares about trainers.
	if GameState.flag("guardian_air") and GameState.flag("jackals_ambush") and not GameState.flag("grubb_report"):
		GameState.set_flag("grubb_report")
		await Story.say(["You're back. The whole town's talking about a wind out of the pyramid, and a fight on the road. I don't care about either.",
			"Three trainers. Three caravans. Did you learn anything in there about any of them? Anything I can put in a report?"], "Inspector Grubb")
		await Story.say(["Nothing in the temple keeps trainers. Only a pipe under the sand, stamped with a Gearheart mark.",
			"Then it's the Jackals. They've been sitting on this town like a lid, and every lead I pull, one of their handbills is under it.",
			"I'm going to Dustwell. There's an old church there the gang's been using, and I mean to be at its door when they open it."], "Inspector Grubb")
		await Story.say(["The gate wagon goes as far as Reed's landing. Be on it, all four of you. And bring that bundle of handbills if you found it."], "Inspector Grubb")
		UI.toast("Grubb is waiting at the gate wagon.")
		return
	if GameState.flag("met_twins"):
		await Story.say(["They're with you? Good. Keep them close, and keep them away from the Jackals.",
			"And if you hear anything in that pyramid about the missing trainers, I want to know. That's my job here. That, and nothing else."], "Inspector Grubb")
		return
	if GameState.flag("met_grubb"):
		await Story.say(["The way down is at the back of the house. I'm not going down there. A sheriff seen turning his own house over, with the whole town hunting those children? The Jackals would have the story by morning.",
			"Just... make sure they're all right."], "Inspector Grubb")
		return
	GameState.set_flag("met_grubb")
	n["story"] = false
	await Story.say(["Inspector Grubb. Sheriff of Dustwell. I'm in Scaraba over the missing trainers, and I've been away from my own jail a week too long.",
		"...You've seen the handbill. The twins the whole town's hunting are my niece and nephew. Tam and Saffi. They're eight.",
		"They didn't steal anything. They played tricks with the wind, yes. Then the Jackals said 'thieves', and the town believed them."], "Inspector Grubb")
	await Story.say(["This is my house. There's an old cistern under it, with a way down at the back. That's where they're hiding.",
		"I can't go down there. I'm the law in Dustwell, not here. If I'm caught hiding the two this town's hunting, the Jackals will say the sheriff came to shelter thieves. Here, take the key.",
		"Go and talk to them. They won't trust me. They might trust you."], "Inspector Grubb")
	UI.toast("Grubb unlocked his house.")
	world.refresh_locks()


## Tam and Saffi in the cistern: their side, and the favour (Valkoog), then they follow the hero.
static func _twins(world) -> void:
	if GameState.flag("met_twins"):
		return
	await Story.say(["Don't come any closer! I'm the oldest! By ten whole minutes! I'll blow you right back up those stairs!"], "Tam")
	await Story.say(["Tam. They came down the stairs. Uncle Grubb must have sent them.", "Hi. I'm Saffi. He's Tam. He's going to tell you he's the oldest."], "Saffi")
	await Story.say(["I'm the oldest."], "Tam")
	await Story.say(["We never stole anything. We could make a little breeze on our own, barely. Then we found air stones in the sand by Valkoog, and the wind started listening to us. We used it for jokes. Hats, mostly.",
		"Then the Jackals put up those handbills. Now everyone thinks we're thieves, so the town will hand us over, and the Jackals get us without a fight."], "Saffi")
	await Story.say(["They don't want us for the bounty. They want us for the temple. Only a mage gets past the traps. We're keys."], "Tam")
	await Story.say(["There are wizards inside Valkoog. Real ones. Somebody has to warn them the Jackals are coming, and that they mean to use us.",
		"Will you take us there? You can't open the doors without air magic. But we can. Probably."], "Saffi")
	await Story.say(["Definitely. I'm the oldest."], "Tam")
	GameState.set_flag("met_twins")
	Sfx.play("capture")
	UI.toast("Tam and Saffi are coming with you!")
	# They get up and fall in behind the hero where they stand; nobody shrinks away (the beavers step in the same way).
	var beds := []
	for p in world.npcs.keys():
		if world.npcs[p].get("id", "") == "twin":
			beds.append(world.npcs[p]["pos"])
			world.remove_npc(world.npcs[p], false)
	_spawn_followers(world, beds)


## The twins walking behind the hero (twin_followers.gd), from the cistern on until Valkoog takes them on.
static func _spawn_followers(world, start: Array = []) -> void:
	if not is_instance_valid(world) or world.get_node_or_null("TwinFollowers") != null:
		return
	var f: Node3D = preload("res://scripts/story/twin_followers.gd").new()
	f.name = "TwinFollowers"
	world.add_child(f)
	f.setup(world, [TAM_LOOK, SAFFI_LOOK], 0.72, start)


# ---------------------------------------------------------------- the town's arrival and the twins following
## Map arrival (Story.on_map_enter): the arena's scenes, and the twins walk behind the hero through Scaraba and the
## desert once they've joined, until Valkoog (P6) takes them on.
static func on_enter(world) -> void:
	var room := String(world.map.get("room_key", ""))
	var in_arena: bool = String(world.map_id).begins_with("sundown#") and room == "arena"
	# (saves from before the sheriff thread, already past the staff door)
	if ScarabaCastle.live and (GameState.flag("jackal_job") or GameState.flag("castle_dungeon") or GameState.flag("twins_found")):
		GameState.set_flag("sheriff_asked")
		GameState.set_flag("sheriff_seen")
	if ScarabaCastle.live and world.map_id == "sundown":
		_castle_doors(world)
	if ScarabaCastle.live and in_arena and GameState.flag("sable_rescued") and not GameState.flag("sable_trainers_home"):
		await _sable_home(world)
	elif ScarabaCastle.live and in_arena and _castle_open() and not GameState.flag("leader_missing"):
		await _shut_arena(world)
	# home from the church: Sable's juniors are at their places, and she sees them (WP9)
	elif in_arena and GameState.flag("trainers_freed") and not GameState.flag("sable_trainers_home"):
		await _juniors_home(world)
	# (and to Dustwell for the church, once Grubb's report is in)
	var in_dustwell: bool = world.map_id == "dustwell" or String(world.map_id).begins_with("dustwell#8")
	# (Scaraba's own buildings too: the twins walk in behind the hero rather than waiting outside, from the cistern on)
	var in_town: bool = world.map_id in ["sundown", "route5", "valkoog_road"] or String(world.map_id).begins_with("sundown#")
	if (in_town or (in_dustwell and GameState.flag("grubb_report"))) and GameState.flag("met_twins") and not GameState.flag("twins_home"):
		_spawn_followers(world)

## A junior's empty place at the ringside: a low bench with a rolled-up banner.
static func _empty_place(i: int) -> Node3D:
	var root := Node3D.new()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#8a5a32")
	var seat := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.7, 0.12, 0.4)
	seat.mesh = bm
	seat.material_override = wood
	seat.position.y = 0.42
	root.add_child(seat)
	for side in [-1, 1]:
		var leg := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.08, 0.4, 0.34)
		leg.mesh = lm
		leg.material_override = wood
		leg.position = Vector3(0.28 * side, 0.2, 0)
		root.add_child(leg)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = [Color("#c8384e"), Color("#3a8ab0"), Color("#d89a28")][i]
	var banner := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.07
	cm.bottom_radius = 0.07
	cm.height = 0.5
	banner.mesh = cm
	banner.material_override = cloth
	banner.rotation.z = PI / 2.0
	banner.position.y = 0.55
	root.add_child(banner)
	return root


# ---------------------------------------------------------------- the castle chapter, C1 to C4 (ScarabaCastle.live)
## The castle chapter still has its opening ahead: a save already past the old temple or church keeps its arena.
static func _castle_open() -> bool:
	return not (GameState.flag("guardian_air") or GameState.flag("trainers_freed") or GameState.flag("sable_trainers_home")
		or GameState.flag("sable_rescued") or GameState.crests.has("Spur Crest"))


## The Jackals are in town until Gust is learned (they pack up for the city, C11), or they have disbanded.
static func _jackals_here() -> bool:
	return not GameState.flag("gust_learned") and not GameState.flag("jackals_disbanded")


## Whether the hero still has Dustwell's sheriff to look for: from arriving until he's found under the castle.
static func _sheriff_sought() -> bool:
	return ScarabaCastle.live and _castle_open() and not GameState.flag("twins_found")


static func _news_at_gate() -> bool:
	return _sheriff_sought() and not GameState.flag("sheriff_asked")


## The museum's staff have something to tell: the sheriff is being asked after and hasn't been placed yet.
static func _staff_know() -> bool:
	return _sheriff_sought() and GameState.flag("sheriff_asked") and not GameState.flag("sheriff_seen")


static func _passage_open() -> bool:
	return GameState.flag("castle_passage") or GameState.flag("castle_dungeon") or GameState.flag("twins_found")


## Whether this chapter's person or object `n` has news (the crystal over it; Story.npc_has_news).
static func has_news(n: Dictionary) -> bool:
	match String(n.get("id", "")):
		"museum_clerk":
			return not GameState.flag("museum_ticket") or _staff_know()
		"museum_guide":
			return _staff_know()
		"museum_blank":
			return not GameState.flag("museum_seen")
		"scaraba_warden":
			return _news_at_gate()
		"storage_shelves":
			return true
	return false


static func _person(id: String, name: String, pos: Vector2i, look: Dictionary, facing := Vector2i(0, 1)) -> Dictionary:
	var n := {"kind": "story", "id": id, "name": name, "pos": pos, "look": look, "facing": facing, "still": true}
	n["story"] = has_news(n)
	return n


## The two Jackals either side of their yard's gate, in the south-east corner (the gate tile's front stays free).
static func _yard_jackals(map: Dictionary) -> Array:
	var out := []
	for b in map.get("buildings", []):
		if not b.get("jackal_base", false):
			continue
		for i in 2:
			var n := {"kind": "story", "id": "scaraba_jackal", "yard": true, "lead": i == 0,
				"name": BART if i == 0 and GameState.flag("met_jackals") else "Jackal",
				"pos": Vector2i(b["door"]) + Vector2i(-1 if i == 0 else 1, 1), "look": BART_LOOK if i == 0 else JACKAL_LOOKS[0],
				"facing": Vector2i(0, 1), "still": true}
			n["story"] = has_news(n)
			out.append(n)
	return out


## The yard's doors and the old sheriff's house, in the castle chapter (on the loaded map's own buildings).
static func _castle_doors(world) -> void:
	for b in world.map.get("buildings", []):
		if b.get("jackal_base", false) and not _jackals_here():
			b["shut_text"] = ["Nobody answers. The yard's gone quiet, and nobody's lit a lamp."]
			b.erase("shut_voice")
		elif b.get("twins", false) and not GameState.flag("met_grubb"):
			# (no Grubb in the street to unlock it: it is just a shut house)
			b.erase("twins")
			b["knockable"] = true
			b["shut_text"] = ["Nobody answers. The shutters are closed and sand has drifted against the step."]


## The arena seen shut.
static func _shut_arena(world) -> void:
	GameState.set_flag("leader_missing")
	for n in world.npcs.values():
		if n.get("kind", "") == "leader":
			world.remove_npc(n, false)
	await Story.say(["The ringside is empty. A card pinned to the rail says: ARENA SHUT. WINDCALLER SABLE IS MISSING."])


## Sable home again, herself: her arena opens (sable_trainers_home, as places.gd asks).
static func _sable_home(world) -> void:
	GameState.set_flag("sable_trainers_home")
	await Story.say(["Sable is back at her ringside, bald as any wind wizard. The hat and the wig sit on the bench beside her."])
	await Story.say(["So you're the one who came looking. The Jackals had me locked up and told the whole town the wizards did it.",
		"The arena's open again. Whenever you're ready, I'll show you the wind."], "Windcaller Sable")
	UI.toast("Sable's arena is open again.", "pin")
	if is_instance_valid(world):
		world.refresh_npc_marks()


## A Jackal at the yard gate: they give nothing away.
static func _yard(_world, n: Dictionary) -> void:
	var who := String(n["name"])
	if not GameState.flag("met_jackals"):
		GameState.set_flag("met_jackals")
		await Story.say(["You're a long way from anywhere, sandwalker. This yard's private." if not n.get("lead", false)
			else "Looking for something? Name's Bart, and this yard's mine. Whatever it is, we haven't got it."], who)
	elif _sheriff_sought() and GameState.flag("sheriff_asked"):
		await Story.say(["Sheriff? Can't say I've had the pleasure. Why, is he lost?" if n.get("lead", false)
			else "Ask the boss. Or don't. He likes that better."], who)
	else:
		await Story.say(["Move along. We're busy." if not n.get("lead", false)
			else "Nice day for minding your own business, isn't it?"], who)


static func _museum_people(map: Dictionary) -> Array:
	var out := []
	var at: Dictionary = map.get("anchors", {})
	if at.has("museum_clerk"):
		out.append(_person("museum_clerk", CLERK, at["museum_clerk"], CLERK_LOOK))
	if at.has("museum_guide"):
		out.append(_person("museum_guide", GUIDE, at["museum_guide"], GUIDE_LOOK))
	return out


## An unseen piece on the blank placard's own tile, so that trying it plays the scene rather than reading a sign.
static func _blank_placard_piece(map: Dictionary) -> Array:
	for t in map.get("signs", {}):
		if map["signs"][t] == Museum.PLACARDS["placard_blank"]:
			var n := {"kind": "story", "id": "museum_blank", "name": "", "pos": t, "scene": Node3D.new(),
				"facing": Vector2i(0, 1), "still": true, "blocking": true}
			n["story"] = has_news(n)
			return [n]
	return []


static func _clerk(world) -> void:
	if _staff_know():
		await Story.say(["The sheriff? Yes, he was here. Never looked at a single exhibit.",
			"He went through the staff door into the storage room. I haven't seen him come out. The latch is off, if you want to look."], CLERK)
		_placed_sheriff(world)
		return
	if GameState.flag("museum_ticket"):
		await Story.say(["Left-hand arch first, and please don't feed the exhibits."], CLERK)
		return
	if not await Story.ask("Welcome to the Castle Museum. One ticket, all five rooms, %d gold. Would you like one?" % TICKET_PRICE, CLERK):
		await Story.say(["Suit yourself. The Allweavers aren't going anywhere."], CLERK)
		return
	if GameState.gold >= TICKET_PRICE:
		GameState.gold -= TICKET_PRICE
		Sfx.play("buy")
		await Story.say(["There you are. Start by the left-hand arch and go round."], CLERK)
	else:
		await Story.say(["A bit short? Go on round, and pay me another day."], CLERK)
	GameState.set_flag("museum_ticket")
	if is_instance_valid(world):
		world.refresh_npc_marks()


## The staff have told where the sheriff went: the staff door is open to the hero.
static func _placed_sheriff(world) -> void:
	GameState.set_flag("sheriff_seen")
	UI.toast("The sheriff went into the storage room, past the staff door.", "pin")
	if is_instance_valid(world):
		world.refresh_npc_marks()


static func _guide(world) -> void:
	if _staff_know():
		await Story.say(["An old man with a star and a sack over his shoulder? Went right past me, into the storage room behind the staff door.",
			"I thought he was a delivery. He's been an awfully long one."], GUIDE)
		_placed_sheriff(world)
		return
	if GameState.flag("museum_seen"):
		await Story.say(["The blank one? They say an Allweaver comes every thousand years, and Tielle was a thousand years ago.",
			"So we keep the plinth dusted."], GUIDE)
	elif GameState.flag("museum_ticket"):
		await Story.say(["Musa first, then Bryn, Juna and Tielle. Don't rush the last room. Everybody does."], GUIDE)
	else:
		await Story.say(["Tickets at the desk, please. Then the left-hand arch: five rooms, one for each Allweaver."], GUIDE)


## The blank fifth placard (C3).
static func _blank_placard(world) -> void:
	if GameState.flag("museum_seen"):
		await Story.say([Museum.PLACARDS["placard_blank"]])
		return
	await Story.say(["The fifth placard has no name and no deed on it. Just smooth stone, over an empty plinth.",
		"Four Allweavers, the last a thousand years ago. Somebody has left room for the next one."])
	GameState.set_flag("museum_seen")
	if is_instance_valid(world):
		world.refresh_npc_marks()


## The storage room's shelves hide the old door down (C5).
static func _move_shelves(world, n: Dictionary) -> void:
	await Story.say(["Shelves of old ledgers and jars. A cold draught comes from behind them, and the floor is scraped in a curve.",
		"You take hold and pull. The whole unit swings out on hidden hinges. Behind it, steps lead down into the dark."])
	GameState.set_flag("castle_passage")
	Sfx.play("capture")
	if is_instance_valid(world):
		world.remove_npc(n, false)


## A tall stock shelf, wide enough to cover the arch behind it.
static func _shelves() -> Node3D:
	var root := Node3D.new()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#8a5a32")
	var add := func(size: Vector3, at: Vector3, mat: Material) -> void:
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = size
		m.mesh = box
		m.material_override = mat
		m.position = at
		root.add_child(m)
	add.call(Vector3(1.14, 2.1, 0.08), Vector3(0, 1.05, -0.2), wood)
	for x in [-0.54, 0.54]:
		add.call(Vector3(0.08, 2.1, 0.44), Vector3(x, 1.05, 0), wood)
	for y in [0.08, 0.6, 1.12, 1.64, 2.08]:
		add.call(Vector3(1.14, 0.07, 0.44), Vector3(0, y, 0), wood)
	var colours := ["#7a3a3a", "#3a5a6a", "#b0904a", "#5a6a3a", "#d8c8a0"]
	var paints := colours.map(func(c):
		var p := StandardMaterial3D.new()
		p.albedo_color = Color(c)
		return p)
	for row in 4:
		var x := -0.42
		var k := row * 2
		while x < 0.4:
			var w: float = 0.09 + 0.05 * float(k % 3)
			var h: float = 0.26 + 0.04 * float((k + row) % 4)
			add.call(Vector3(w, h, 0.28), Vector3(x + w / 2.0, 0.115 + 0.52 * row + h / 2.0, 0), paints[k % paints.size()])
			x += w + 0.04
			k += 1
	# (stretched to cover the arch frame behind it)
	root.scale = Vector3(1.2, 1.2, 1.0)
	return root
