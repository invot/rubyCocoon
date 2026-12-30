extends RefCounted
## The Scaraba castle chapter, beats C5 to C7 (docs/scaraba-castle-plan.md): the talk in the museum's back rooms, the old
## dungeons and their hostile bevers, Inspector Grubb in the storeroom and the twins behind him, and the two bevers who
## each swear to be the oldest and each sit on a wind stone. The optional errand reads each one's proof (the bricks in
## one den, the scratched ladder in the other) and tells either of them. All quiet while ScarabaCastle.live is off.
##
## Story calls npcs, talk (ids starting "castle_", but the hostile bevers are plain trainers), on_enter, on_step and
## has_news. Flags: castle_dungeon, twins_found + met_twins, wind_stone_1, wind_stone_2; its own: castle_back_talk,
## castle_foe_0/1, castle_proof_bricks, castle_proof_ladder, castle_oldest_settled.

const ScarabaCastle = preload("res://scripts/story/scaraba_castle.gd")
const ScarabaTown = preload("res://scripts/story/scaraba_town.gd")

const PORTER := "Porter Amsel"
const PORTER_LOOK := {"skin": "#d8a882", "hair": "#e8e8e8", "shirt": "#4a5a7a", "pants": "#2e2a34", "shoes": "#3a2a1e", "hairdo": 0, "glasses": true}
const GRUBB := "Inspector Grubb"
## (level with Sable's team or a touch under: fought before the temple)
const GRUBB_TEAM := [[18, 17], [30, 18], [12, 18]]
## The two hostile bevers in the dungeon hall, each watching the way to one den: they can be walked round.
const FOES := [
	{"anchor": "bever_foe_1", "name": "Splint", "facing": Vector2i.LEFT, "level": 19,
		"lines": ["Oi! Nobody walks our halls without paying in splinters."], "defeat": "Fine. Walk. Walk quietly."},
	{"anchor": "bever_foe_2", "name": "Knot", "facing": Vector2i.RIGHT, "level": 20,
		"lines": ["Here for Burl? Here for Notch? Neither? Then you're here for me!"], "defeat": "Tell them I put up a good fight."},
]
const OLDEST := {
	"bever_brick": {"name": "Burl", "stone": "wind_stone_1", "level": 20,
		"claim": ["Halt! You stand before the oldest bever in this dungeon. My beard is eleven bricks long.",
			"Notch will say otherwise. Notch is a kit.", "You want the stone? Get past me and my Quillers."],
		"won": ["Oof. Take the stone. I'm still the oldest. Oldest bevers are allowed to lose."],
		"errand": ["Notch says he remembers this place before it had stairs. Read that scratching by his old door. Nonsense, all of it."],
		"own": ["And look hard at my bricks. Count them. Admire them."],
		"verdict": ["Age two? Notch's own toothmarks say that? Ha! Oldest! Officially!", "Here. For bringing me the good news."],
		"settled": "Eleven bricks and two winters. Get it in writing."},
	"bever_stairs": {"name": "Notch", "stone": "wind_stone_2", "level": 21,
		"claim": ["I remember this castle before it had stairs. Only me.",
			"Burl says there were always stairs. Burl is a kit.", "The stone? Come and take it off me, then."],
		"won": ["Take it. I remember when it was only a pebble."],
		"errand": ["Burl's beard is eleven bricks, is it? Go and look hard at his bricks."],
		"own": ["My ladder's right there by the old door. Read it. It proves everything."],
		"verdict": ["You read my ladder? ...Age two. Burl was two. I'd forgotten that part.",
			"Fine. He's older. Here, for your trouble."],
		"settled": "Older isn't wiser. I remember that too."},
}
const ERRAND_GIFT := "revival_seed"


static func npcs(map: Dictionary) -> Array:
	var out := []
	if not ScarabaCastle.live:
		return out
	var anchors: Dictionary = map.get("anchors", {})
	var room := String(map.get("room_key", ""))
	match room:
		"castle_back_rooms":
			if anchors.has("back_rooms_talk"):
				out.append({"kind": "story", "id": "castle_porter", "name": PORTER, "pos": anchors["back_rooms_talk"],
					"look": PORTER_LOOK, "facing": Vector2i.DOWN, "still": true, "story": not GameState.flag("castle_back_talk")})
		"castle_dungeon":
			for i in FOES.size():
				var f: Dictionary = FOES[i]
				if not anchors.has(f["anchor"]):
					continue
				var team := [[12, int(f["level"])], [12, int(f["level"])]]
				out.append({"kind": "trainer", "id": "castle_foe", "name": f["name"], "cls": "Bever", "look": Story.TUCK_LOOK,
					"pos": anchors[f["anchor"]], "facing": f["facing"], "sight": 2, "flag": "castle_foe_%d" % i, "team": team,
					"reward": 250, "lines": f["lines"], "defeat": f["defeat"], "claws": true, "shield": Story.BEAVER_SHIELD})
		"castle_storeroom":
			if not GameState.flag("twins_found"):
				# (a tile out from the gap in the stacked barrels, which would hide him; he still shuts it)
				out.append({"kind": "story", "id": "castle_grubb", "name": GRUBB, "pos": anchors.get("grubb", Vector2i(7, 4)) + Vector2i.RIGHT,
					"look": ScarabaTown.GRUBB_LOOK, "facing": Vector2i.RIGHT, "still": true, "story": true})
				for t in [["twin_tam", "Tam", ScarabaTown.TAM_LOOK, Vector2i(4, 3)], ["twin_saffi", "Saffi", ScarabaTown.SAFFI_LOOK, Vector2i(4, 5)]]:
					out.append({"kind": "story", "id": "castle_twin", "name": t[1], "pos": anchors.get(t[0], t[3]), "look": t[2],
						"facing": Vector2i.RIGHT, "still": true, "scale": 0.72})
		"bever_brick", "bever_stairs":
			var b: Dictionary = OLDEST[room]
			if anchors.has(room):
				out.append({"kind": "story", "id": "castle_bever", "den": room, "name": b["name"], "pos": anchors[room],
					"look": Story.TUCK_LOOK, "facing": Vector2i.DOWN, "still": true, "story": not GameState.flag(b["stone"])})
			if anchors.has(b["stone"]) and not GameState.flag(b["stone"]):
				out.append(_thing("castle_stone", anchors[b["stone"]], _stone_scene(), {"den": room}))
			if room == "bever_brick" and anchors.has("brick_tally"):
				out.append(_thing("castle_tally", anchors["brick_tally"], _bricks_scene()))
			if room == "bever_stairs" and anchors.has("stair_memory"):
				out.append(_thing("castle_memory", anchors["stair_memory"], _ladder_scene()))
	return out


## Whether this person's crystal still shows (Story.npc_has_news).
static func has_news(n: Dictionary) -> bool:
	match String(n.get("id", "")):
		"castle_porter":
			return not GameState.flag("castle_back_talk")
		"castle_grubb":
			return not GameState.flag("twins_found")
		"castle_bever":
			return not GameState.flag(OLDEST[n["den"]]["stone"])
	return false


static func talk(world, n: Dictionary) -> void:
	if not ScarabaCastle.live:
		return
	match String(n.get("id", "")):
		"castle_porter":
			await _porter()
		"castle_grubb":
			await _grubb(world, n)
		"castle_bever":
			await _bever(world, n)
		"castle_stone":
			var keeper := _find(world, "castle_bever")
			if not keeper.is_empty():
				await _bever(world, keeper)
		"castle_tally":
			await Story.say(["A row of bricks laid end to end under a chalk mark: BURL'S BEARD, ELEVEN.",
				"Every brick is stamped: SPARE FROM THE STAIRS."])
			GameState.set_flag("castle_proof_bricks")
		"castle_memory":
			await Story.say(["A ladder is scratched beside the barred door, from before there were stairs.",
				"Under it, in very small toothmarks: NOTCH CLIMBED, AGE ONE. BURL HELD IT, AGE TWO."])
			GameState.set_flag("castle_proof_ladder")


static func on_enter(world) -> void:
	if not ScarabaCastle.live:
		return
	match String(world.map.get("room_key", "")):
		"castle_back_rooms":
			if not GameState.flag("castle_back_talk") and not _find(world, "castle_porter").is_empty():
				await _porter()
		"castle_dungeon":
			if not GameState.flag("castle_dungeon"):
				GameState.set_flag("castle_dungeon")
				await Story.say(["The old dungeons. Something down here has been chewing the door frames."])


## Grubb calls out as the hero comes near the gap he stands in. True when the step was taken up by it.
static func on_step(world) -> bool:
	if not ScarabaCastle.live or String(world.map.get("room_key", "")) != "castle_storeroom" or GameState.flag("twins_found"):
		return false
	var grubb := _find(world, "castle_grubb")
	if grubb.is_empty() or grubb.get("called", false) or world.player_pos.x > grubb["pos"].x + 3:
		return false
	grubb["called"] = true
	world._clear_path()
	world.busy = true
	await _grubb(world, grubb)
	if is_instance_valid(world):
		world.busy = false
		world.refresh_npc_marks()
	return true


static func _porter() -> void:
	if GameState.flag("castle_back_talk"):
		await Story.say(["I only mind the stores. What's behind them is older than my job."], PORTER)
		return
	GameState.set_flag("castle_back_talk")
	await Story.say(["Staff only, these rooms. Not that there's much staff left.",
		"The sheriff? Came through, poked about the shelves. Never came back past me, and there's only the one door.",
		"And someone's been taking soup from my pantry. Two bowls a night. I've stopped asking."], PORTER)


static func _grubb(world, n: Dictionary) -> void:
	if GameState.flag("twins_found"):
		return
	if GameState.alive_party().is_empty():
		await Story.say(["Your beasts can barely stand. Go and rest them. I'm not going anywhere."], GRUBB)
		return
	await Story.say(["Stop right there. Inspector Grubb, Dustwell. Who sent you down here?",
		"There are men in this town who'd pay well to know what's behind me. Turn round, or go through the law."], GRUBB)
	var result: String = await Story.trainer_battle({"name": "Grubb", "cls": "Inspector", "look": ScarabaTown.GRUBB_LOOK,
		"team": GRUBB_TEAM, "reward": 600, "boss": true, "defeat": "All right. All right! Stand down."})
	if result != "win" or not is_instance_valid(world):
		return
	await Story.say(["Enough. Anyone who fights like that had better hear the rest. Tam. Saffi. It's all right."], GRUBB)
	await Story.say(["I'm the oldest! By ten whole minutes!"], "Tam")
	await Story.say(["He means hello. I'm Saffi. He's Tam."], "Saffi")
	await Story.say(["My niece and nephew. Eight years old. Their mom and dad used wind magic to hold a roof up in a storm.",
		"Men came for them that same week. Taken, for using wind magic. Nobody will tell me where."], GRUBB)
	await Story.say(["There might be wind wizards left out in the desert. They'd know where Mom and Dad are."], "Saffi")
	await Story.say(["I've left my own jail too long, and somebody has to see who ends up in it.",
		"You beat me, so you'll keep them safer than I can. Take them. Not one word to the Jackals."], GRUBB)
	if GameState.item_count("windward_charm") == 0:
		GameState.receive_item("windward_charm")
		UI.toast("Received the Windward Charm!", "item:windward_charm")
		await Story.say(["And take this. Pulled it off one of Bart's boys. He swore it turns an air wizard's wind aside."], GRUBB)
	await Story.say(["We can't do much without wind stones. There are two down here, with very old bevers sitting on them."], "Tam")
	GameState.set_flag("twins_found")
	GameState.set_flag("met_twins")
	Sfx.play("capture")
	UI.toast("Tam and Saffi are coming with you!")
	if not is_instance_valid(world):
		return
	# (they get up and fall in behind the hero from where they stand, as they did in the cistern)
	var beds := []
	for p in world.npcs.keys():
		if world.npcs[p].get("id", "") == "castle_twin":
			beds.append(p)
			world.remove_npc(world.npcs[p], false)
	ScarabaTown._spawn_followers(world, beds)
	await _see_out(world, n)


## Grubb walks out by the door, round the hero's row if the hero stands in his.
static func _see_out(world, n: Dictionary) -> void:
	if not world.npcs.values().has(n):
		return
	var at: Vector2i = n["pos"]
	var lane := at.y + 1 if world.player_pos.y == at.y else at.y
	var path: Array[Vector2i] = [at + Vector2i.RIGHT]
	for x in range(1 if lane != at.y else 2, 7):
		path.append(Vector2i(at.x + x, lane))
	if lane != at.y:
		path.append(Vector2i(at.x + 6, at.y))
	await world.walk_npc_aside(n, path, Vector2i.RIGHT, true)
	if is_instance_valid(world) and world.npcs.values().has(n):
		Sfx.play("door")
		world.remove_npc(n, false)


static func _bever(world, n: Dictionary) -> void:
	var den := String(n["den"])
	var b: Dictionary = OLDEST[den]
	var who: String = b["name"]
	if GameState.flag(b["stone"]):
		await _errand(den)
		return
	if GameState.alive_party().is_empty():
		await Story.say(["Let your beasts get some rest. I want a proper fight."], who)
		return
	await Story.say(b["claim"], who)
	# (every bever battles with two Quillers and fights alongside them: Story.BEAVER_TEAM)
	var result: String = await Story.trainer_battle({"name": who, "cls": "Bever", "look": Story.TUCK_LOOK,
		"team": [[12, int(b["level"])], [12, int(b["level"])]], "claws": true, "shield": Story.BEAVER_SHIELD, "reward": 400})
	if result != "win":
		return
	await Story.say(b["won"], who)
	GameState.set_flag(b["stone"])
	Sfx.play("capture")
	UI.toast("Received a wind stone!", "item:air_stone")
	if is_instance_valid(world):
		var stone := _find(world, "castle_stone")
		if not stone.is_empty():
			world.remove_npc(stone)
	if GameState.flag("wind_stone_1") and GameState.flag("wind_stone_2"):
		await Story.say(["Two stones. One each."], "Saffi")
		await Story.say(["Mine's bigger. I'm older."], "Tam")
		await Story.say(["Now for the desert. If there are wizards at Valkoog, they'll know about Mom and Dad."], "Saffi")
	if not GameState.flag("castle_oldest_settled"):
		await _errand(den)


## A beaten bever on who is older: sends the hero to the proof not read yet; with both read, telling either one
## settles it, once.
static func _errand(den: String) -> void:
	var b: Dictionary = OLDEST[den]
	var who: String = b["name"]
	if GameState.flag("castle_oldest_settled"):
		await Story.say([b["settled"]], who)
		return
	var brick := den == "bever_brick"
	if not GameState.flag("castle_proof_ladder" if brick else "castle_proof_bricks"):
		await Story.say(b["errand"], who)
	elif not GameState.flag("castle_proof_bricks" if brick else "castle_proof_ladder"):
		await Story.say(b["own"], who)
	else:
		await Story.say(b["verdict"], who)
		GameState.set_flag("castle_oldest_settled")
		GameState.receive_item(ERRAND_GIFT)
		UI.pickup(ERRAND_GIFT)


static func _find(world, id: String) -> Dictionary:
	for n in world.npcs.values():
		if n.get("id", "") == id:
			return n
	return {}


static func _thing(id: String, at: Vector2i, scene: Node3D, extra := {}) -> Dictionary:
	var n := {"kind": "story", "id": id, "name": "", "pos": at, "scene": scene, "still": true, "blocking": true, "facing": Vector2i.DOWN}
	n.merge(extra)
	return n


static func _box(parent: Node3D, size: Vector3, at: Vector3, colour: String, glow := 0.0) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(colour)
	mat.roughness = 0.9
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = Color(colour)
		mat.emission_energy_multiplier = glow
	part.material_override = mat
	part.position = at
	parent.add_child(part)


## A pale wind stone on a slim pillar, tall enough to show over the bever sitting in front of it.
static func _stone_scene() -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(0.6, 0.18, 0.6), Vector3(0, 0.09, 0), "#6e6258")
	_box(root, Vector3(0.24, 1.2, 0.24), Vector3(0, 0.78, 0), "#83756a")
	_box(root, Vector3(0.42, 0.12, 0.42), Vector3(0, 1.44, 0), "#6e6258")
	var stone := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.17
	ball.height = 0.42
	ball.radial_segments = 6
	ball.rings = 3
	stone.mesh = ball
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#d8fff0")
	mat.emission_enabled = true
	mat.emission = Color("#7ae8d0")
	mat.emission_energy_multiplier = 0.9
	stone.material_override = mat
	stone.position.y = 1.72
	root.add_child(stone)
	return root


## Burl's proof: bricks laid end to end in two short rows.
static func _bricks_scene() -> Node3D:
	var root := Node3D.new()
	for i in 4:
		_box(root, Vector3(0.21, 0.13, 0.3), Vector3(-0.345 + 0.23 * i, 0.065, 0.1), "#a8583c" if i % 2 == 0 else "#97492f")
	for i in 3:
		_box(root, Vector3(0.21, 0.13, 0.3), Vector3(-0.23 + 0.23 * i, 0.2, 0.1), "#b06040" if i % 2 == 0 else "#9c5036")
	return root


## Notch's proof: a standing slab with a ladder scratched into its face.
static func _ladder_scene() -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(0.78, 0.9, 0.12), Vector3(0, 0.45, -0.25), "#6e6258")
	for side in [-1.0, 1.0]:
		_box(root, Vector3(0.045, 0.66, 0.02), Vector3(0.15 * side, 0.48, -0.18), "#e8dcc0")
	for i in 4:
		_box(root, Vector3(0.3, 0.045, 0.02), Vector3(0, 0.26 + 0.15 * i, -0.18), "#e8dcc0")
	return root
