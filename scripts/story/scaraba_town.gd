extends RefCounted
## Scaraba (map `sundown`) on the hero's first visit (docs/scaraba-implementation-plan.md WP4; the outline's §3):
## the Jackals stop the hero inside the south gate (handbill, bounty, the windward charm, the raid offer); Captain
## Dalton's briefing; Windcaller Sable, who won't fight while her three juniors are missing; Inspector Grubb, Dustwell's
## sheriff, who hands over his house and won't go down to its cistern; Tam and Saffi in the old cistern under it, who
## then follow the hero; and
## the town's accuser, gate proverb, caravan prayer and Tamsin's lead. Residents' chatter changes over four states
## (state(): first visit, after Valkoog, after the church, after Sable).
##
## With ScarabaCastle.live on (docs/scaraba-castle-plan.md, beats C1 to C4): Sable is missing and her arena shut, the
## Jackals keep their yard, and the hero goes round the castle museum (ticket desk, guide, the blank fifth placard)
## before the Jackals give their job. Grubb, the cistern twins and the juniors' empty places are gone, and the Jackals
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
## where the Jackals stand just inside the south gate, and how far up the street they walk out of sight
const GATE_JACKALS := [Vector2i(15, 39), Vector2i(13, 39), Vector2i(16, 39)]
const GATE_WALK := 10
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
## (set by the screenshot test to keep the Jackals standing at the gate without stopping the hero)
static var hold_gate := false


static func state() -> String:
	if GameState.flag("north_road_open"):
		return "sable"
	if GameState.flag("trainers_freed"):
		return "church"
	if GameState.flag("guardian_air"):
		return "valkoog"
	return "first"


## Scaraba's story people (Story.extra_npcs), and in its buildings the arena's empty places and the twins.
static func npcs(map: Dictionary) -> Array:
	var out := []
	var parent := String(map.get("parent", map.get("id", "")))
	if map.get("id", "") == "sundown":
		if not GameState.flag("met_jackals"):
			for i in 3:
				out.append({"kind": "story", "id": "scaraba_jackal", "name": "Bart the Jackal" if i == 0 else "Jackal",
					"pos": GATE_JACKALS[i], "look": BART_LOOK if i == 0 else JACKAL_LOOKS[i - 1], "facing": Vector2i(0, 1), "still": true, "blocking": true})
		if not ScarabaCastle.live and not GameState.flag("grubb_report"):
			out.append({"kind": "story", "id": "grubb", "name": "Inspector Grubb", "pos": GRUBB_AT, "look": GRUBB_LOOK, "facing": Vector2i(0, 1),
				"still": true, "story": not GameState.flag("met_grubb")})
		out.append({"kind": "story", "id": "scaraba_accuser", "name": "Madam Hadiza", "pos": Vector2i(19, 26), "look": ACCUSER_LOOK, "facing": Vector2i(0, 1), "still": true})
		out.append({"kind": "story", "id": "scaraba_warden", "name": "Gatewarden Omari", "pos": Vector2i(17, 41), "look": WARDEN_LOOK, "facing": Vector2i(-1, 0), "still": true})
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
			if n.get("yard", false):
				await _yard(world, n)
			else:
				await gate_scene(world)
		"museum_clerk":
			await _clerk(world)
		"museum_guide":
			await _guide()
		"museum_jackal":
			await job_scene(world)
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
			await Story.say([["The desert tests whoever crosses it. Finding the way by the star is the test. Arriving is just the answer.",
					"That's what my grandmother told every caravan at this gate. Most of them nodded and got lost anyway."],
				["Back from the temple? Then the desert's let you pass twice. That's more than it does for most."],
				["The trainers are home, they say. The gate bell rang for an hour. My ears are still ringing."],
				["Riposo Valley's past the north gate. The soldiers there say you've earned it. I'd say so too."]][["first", "valkoog", "church", "sable"].find(state())], "Gatewarden Omari")
		"scaraba_driver":
			await Story.say(["Before every crossing we say the caravan prayer: \"Winds, keep the way. Stars, show the way. Sand, forget we passed.\"",
				"Three caravans haven't come back this week. I've started saying it twice."] if state() == "first"
				else ["The caravans are rolling again. I still say the prayer. Twice. Habits are hard to break."], "Caravan Driver Nkem")
		"scaraba_tamsin":
			await _tamsin()


## The Jackals just inside the south gate (on the first walk into town, or talking to them): Bart's handbill, the
## bounty on the twins, the windward charm, and his offer.
static func gate_scene(world) -> void:
	if GameState.flag("met_jackals"):
		return
	GameState.set_flag("met_jackals")
	var bart := "Bart the Jackal"
	await Story.say(["Whoa there, sandwalker. Welcome to Scaraba. You look like a trainer who can handle themself.",
		"Name's Bart. Me and the boys are the Jackals. We keep the roads... interesting."], bart)
	GameState.receive_item("jackal_handbill")
	UI.toast("Received the Jackals' Handbill!", "item:jackal_handbill")
	await Story.say(["Here, read this. Two little thieves have been robbing this town blind: a boy and a girl, twins, about so high.",
		"Air wizards, the pair of them. They blow purses right out of people's hands. There's a bounty, and the town wants them gone."], bart)
	await Story.say(["You've heard trainers are going missing out here? Word is, the wizards in Valkoog are behind it. Hiding in that pyramid, handing out stones to children.",
		"So we're going to raid the place. Clean it out. And a trainer like you could come along for a share."], bart)
	GameState.receive_item("windward_charm")
	Sfx.play("capture")
	UI.toast("Received the Windward Charm!", "item:windward_charm")
	await Story.say(["Take this, on the house. A windward charm. Jackal-made. It turns the wind aside when an air wizard throws it at you.",
		"Don't thank me. A dead partner's no use to anyone."], bart)
	await Story.say(["One snag. Valkoog's full of traps, and only a mage gets past them. So first we need those twins.",
		"Find the kids, and we'll carry them through. Then we split the hoard. Think about it, partner."], bart)
	if _castle_open():
		await _tell_of_sable()
	if is_instance_valid(world):
		await leave_gate(world)


## The three Jackals leave on foot: up the street past the plaza and out of the camera's sight, and they are gone by
## the time the hero has the controls back (they are never shrunk away where they were standing).
static func leave_gate(world) -> void:
	var gone := []
	for p in world.npcs:
		if world.npcs[p].get("id", "") == "scaraba_jackal" and not world.npcs[p].get("yard", false):
			gone.append(world.npcs[p])
	if gone.is_empty():
		return
	# (the hero keeps still while they go, so they are not followed out of frame)
	var was_frozen := bool(world.frozen)
	world.frozen = true
	# twice at most: up the street, and on again if somebody standing in it stopped one of them short
	for _attempt in 2:
		var longest := 0
		for n in gone:
			var path := _street_out(world, n["pos"])
			longest = maxi(longest, path.size())
			world.walk_npc_aside(n, path, Vector2i(0, -1), true)
		if longest > 0 and world.get_tree() != null:
			await world.get_tree().create_timer(longest * 0.32 + 0.3).timeout
		if not is_instance_valid(world) or not _in_view(world, gone):
			break
	if not is_instance_valid(world):
		return
	for n in gone:
		if world.npcs.values().has(n):
			world.remove_npc(n, false)
	world.frozen = was_frozen


## True if any of `who` is still on screen (they walk on until the camera has lost them).
static func _in_view(world, who: Array) -> bool:
	if world.cam == null:
		return false
	for n in who:
		var node: Node3D = n.get("node", null)
		if node != null and is_instance_valid(node) and world.cam.is_position_in_frustum(node.global_position):
			return true
	return false


## The tiles up the street from `from`, as far as they stay clear: the gang walks off north and out of the camera.
static func _street_out(world, from: Vector2i) -> Array:
	var path := []
	var at := from
	for _step in GATE_WALK:
		var t := at + Vector2i(0, -1)
		if not world._walkable(t):
			break
		path.append(t)
		at = t
	return path


## Rook, keeping the Jackals' den: what the gang has taken, and where Bart has got to, as the story goes on.
static func _den() -> void:
	if GameState.flag("guardian_air"):
		if ScarabaCastle.live:
			await Story.say(["Bart took the boys out after those wizards. I mind the press. That's the job."], "Rook")
			return
		await Story.say(["Bart came back from the temple road in a black mood and cleared us all out of the den. He's out at the hideout, and he doesn't want visitors.",
			"You didn't hear it from me. I'm not even here."], "Rook")
		return
	await Story.say(["Mind the door on your way in. This is the Jackals' den, not a shop.",
		"The house? We rent it. The family that had it found the neighbourhood too noisy."], "Rook")
	await Story.say(["That's the press the handbills came off. Bart wrote every word of it himself, and made us all read it twice.",
		"Those are freight crates, which is not the same as stolen. Mostly."], "Rook")
	if ScarabaCastle.live:
		await Story.say(["Bart says you're working for us now. Wipe your feet anyway. He's at the yard if you've found something."
			if GameState.flag("jackal_job") else "Bart's over at the yard, in the south-east corner. If you're after a share, don't keep him waiting."], "Rook")
		return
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
				"There's no wind like that in the market. It was those twins. Everyone says so. The Jackals put up the handbills to prove it."], "Madam Hadiza")
		"valkoog":
			await Story.say(["The Jackals took their handbills down in a hurry. Funny. My purse turned up in Bart's crew's camp, the watch says.",
				"...I'm not apologising to a pair of eight-year-olds. Not yet."], "Madam Hadiza")
		_:
			await Story.say(["I baked the twins a date cake. It's an apology. Don't tell anyone it's an apology."], "Madam Hadiza")


static func _tamsin() -> void:
	GameState.set_flag("tamsin_lead")
	await Story.say(["You! From Dustwell! I followed Orin's trail all the way here. I'm not going home without him.",
		"Here's what I found: the men who hang around Dustwell's old church have the same jackal brand on their boots as Bart's crew.",
		"The church, the Jackals, the missing trainers... It's all one gang. I'd bet my pack on it."], "Tamsin")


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
## Map arrival (Story.on_map_enter): the Jackals stop the hero just inside the south gate, and the twins walk behind
## the hero through Scaraba and the desert once they've joined, until Valkoog (P6) takes them on.
static func on_enter(world) -> void:
	var room := String(world.map.get("room_key", ""))
	var in_arena: bool = String(world.map_id).begins_with("sundown#") and room == "arena"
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
	if world.map_id == "sundown" and not GameState.flag("met_jackals") and world.player_pos.y >= 38 and not hold_gate:
		await gate_scene(world)
	# out of the fifth room into the ticket hall: the Jackals are waiting there
	if ScarabaCastle.live and room == "castle_museum" and _job_due():
		await job_scene(world)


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


static func _job_due() -> bool:
	return GameState.flag("museum_seen") and not GameState.flag("jackal_job") and _jackals_here()


## Whether this chapter's person or object `n` has news (the crystal over it; Story.npc_has_news).
static func has_news(n: Dictionary) -> bool:
	match String(n.get("id", "")):
		"museum_clerk":
			return not GameState.flag("museum_ticket")
		"museum_blank":
			return not GameState.flag("museum_seen")
		"museum_jackal":
			return _job_due() and n.get("name", "") == BART
		"scaraba_jackal":
			return _job_due() and n.get("lead", false) if n.get("yard", false) else not GameState.flag("met_jackals")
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


static func _tell_of_sable() -> void:
	GameState.set_flag("leader_missing")
	await Story.say(["One more thing. Don't bother with the arena. Windcaller Sable's gone. Those wizards took her out into the desert, and they're holding her there.",
		"No leader, no Spur Crest, no north road. So you want them found as well."], BART)
	await Story.say(["Go round the castle museum and see what sort of people you're dealing with. Then come find us at our yard, in the south-east corner."], BART)


## The arena seen shut before anyone has told of it.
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


## A Jackal at the yard gate.
static func _yard(world, n: Dictionary) -> void:
	var who := String(n["name"])
	if _castle_open() and not GameState.flag("leader_missing"):
		await _tell_of_sable()
	elif _job_due():
		await job_scene(world)
	elif GameState.flag("jackal_job"):
		await Story.say(["Two things, partner: what's in the castle's back rooms, and where those wizards hide. Come back with both."
			if who == BART else "Back rooms and wizards. The boss wants both."], who)
	else:
		await Story.say(["Been round the castle museum yet? North end of town. Buy a ticket, have a good look, then we'll talk."
			if who == BART else "Boss says you're to see the castle first. Big place at the north end. Can't miss it."], who)


static func _museum_people(map: Dictionary) -> Array:
	var out := []
	var at: Dictionary = map.get("anchors", {})
	if at.has("museum_clerk"):
		out.append(_person("museum_clerk", CLERK, at["museum_clerk"], CLERK_LOOK))
	if at.has("museum_guide"):
		out.append(_person("museum_guide", GUIDE, at["museum_guide"], GUIDE_LOOK))
	if at.has("museum_jackals") and _job_due():
		var first: Vector2i = at["museum_jackals"]
		out.append(_person("museum_jackal", BART, first, BART_LOOK, Vector2i(0, -1)))
		out.append(_person("museum_jackal", "Jackal", first + Vector2i(1, 0), JACKAL_LOOKS[0], Vector2i(0, -1)))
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


static func _guide() -> void:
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


## The Jackals' job (C4): in the ticket hall once the blank placard has been read, or at their yard.
static func job_scene(world) -> void:
	if GameState.flag("jackal_job"):
		await Story.say(["Back rooms, then the wizards. Off you go."], BART)
		return
	var in_hall: bool = is_instance_valid(world) and String(world.map.get("room_key", "")) == "castle_museum"
	if in_hall:
		await _walk_up(world)
	await Story.say(["Enjoy the tour, partner? All that history, and Sable's still missing."], BART)
	await Story.say(["You don't trust him. But without Sable there's no Spur Crest, and without the crest, no north road."])
	await Story.say(["Two jobs. One: get into the back rooms of this castle. Staff only, but you've got an honest face.",
		"Two: find where those wind wizards hide, and come and tell us. Just us. That's where they've got her."], BART)
	await Story.say(["And don't worry about the staff door. We've seen to the latch."], BART)
	GameState.set_flag("jackal_job")
	UI.toast("The staff door in the museum hall is unlocked.", "pin")
	if is_instance_valid(world):
		if in_hall:
			await _leave_hall(world)
		world.refresh_npc_marks()


static func _hall_jackals(world) -> Array:
	return world.npcs.values().filter(func(n): return n.get("id", "") == "museum_jackal")


## Bart comes across the hall to stand by the hero.
static func _walk_up(world) -> void:
	for n in _hall_jackals(world):
		if String(n["name"]) != BART:
			continue
		var beside := []
		for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
			beside.append(world.player_pos + d)
		var path := _path(world, n["pos"], beside)
		if not path.is_empty():
			var was_frozen := bool(world.frozen)
			world.frozen = true
			await world.walk_npc_aside(n, path, world.player_pos - path.back())
			if is_instance_valid(world):
				world.frozen = was_frozen


## The Jackals walk out of the castle's front door, and are gone once through it.
static func _leave_hall(world) -> void:
	var door := Vector2i(-1, -1)
	for t in world.map["exits"]:
		if String(world.map["exits"][t].get("to", "")) == String(world.map.get("parent", "")):
			door = t
	var gone := _hall_jackals(world)
	var was_frozen := bool(world.frozen)
	world.frozen = true
	var longest := 0
	for n in gone:
		var path := _path(world, n["pos"], [door])
		longest = maxi(longest, path.size())
		world.walk_npc_aside(n, path, Vector2i(-1, 0), true)
	if world.get_tree() != null:
		await world.get_tree().create_timer(longest * 0.32 + 0.4).timeout
	if not is_instance_valid(world):
		return
	for n in gone:
		world.remove_npc(n, false)
	world.frozen = was_frozen


## The shortest clear walk (four ways) from `from` to the nearest of `goals`, without `from` itself; empty if none.
static func _path(world, from: Vector2i, goals: Array) -> Array:
	var came := {from: from}
	var queue := [from]
	while not queue.is_empty():
		var at: Vector2i = queue.pop_front()
		if at in goals:
			var path := []
			while at != from:
				path.push_front(at)
				at = came[at]
			return path
		for d in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			var t: Vector2i = at + d
			if came.has(t) or (t == world.player_pos and not t in goals) or not (world._walkable(t) or t in goals and world.map["exits"].has(t)):
				continue
			came[t] = at
			queue.append(t)
	return []
