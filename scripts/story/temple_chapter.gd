extends RefCounted
## The Scaraba chapter's beats C9 to C11 (docs/scaraba-castle-plan.md): the great hall's song puzzle, the wind dragon,
## the third stone, the wind wizards' first appearance, the Jackals bursting in, and the Gust lesson.
## Rooms: wind_sanctum_maps.gd. air_temple.gd calls npcs, on_enter, on_step and talk; all of it is quiet until
## ScarabaCastle.live.

const ScarabaCastle = preload("res://scripts/story/scaraba_castle.gd")
const RaceDB = preload("res://scripts/data/race_db.gd")
const WorldDB = preload("res://scripts/data/world_db.gd")
const SongDB = preload("res://scripts/data/song_db.gd")
const ItemDB = preload("res://scripts/data/item_db.gd")
const ScarabaTown = preload("res://scripts/story/scaraba_town.gd")
const Sanctum = preload("res://scripts/data/maps/wind_sanctum_maps.gd")
const TemplePlates = preload("res://scripts/world/temple_plates.gd")
const BeastNest = preload("res://scripts/gfx/beast_nest.gd")
const Pieces = preload("res://scripts/gfx/wind_pieces.gd")
const VPer = preload("res://scripts/gfx/voxel_person.gd")

const HALL := "great_hall"
const CHAMBER := "dragon_chamber"
const HIDEOUT := "wizard_hideout"
## the two rooms past the hall (they have no plates of their own)
const CHAMBERS := [CHAMBER, HIDEOUT]

const SONG := "song_winds"
## the pillars have been heard singing the mural's phrase
const HEARD := "temple_song_heard"
## the wizards have been met (the Jackals are waiting if the fight was lost)
const MET := "temple_met_wizards"
const BART := "Bart the Jackal"
## the road ambush's team, which the burst-in replaces
const JACKAL_TEAM := [[9, 19, false], [6, 19, false], [33, 20, false]]

## the pillars that last started to sing, oldest first
static var _sung: Array = []
static var _hinted := false
static var _roused := false
static var _playing := false


static func handles(map: Dictionary) -> bool:
	var key := String(map.get("room_key", ""))
	return key == HALL or key in CHAMBERS


## Both wind stones are needed to come into the temple at all (the stair hall's way in).
static func may_enter() -> bool:
	return not ScarabaCastle.live or (GameState.flag("wind_stone_1") and GameState.flag("wind_stone_2"))


## Where the hero goes next, for the journal and the hints ("" outside these beats).
static func next_goal() -> String:
	if not ScarabaCastle.live or GameState.flag("gust_learned") or not (GameState.flag("wind_stone_1") and GameState.flag("wind_stone_2")):
		return ""
	if GameState.flag("fifth_sage_known"):
		return "Learn from the wind wizards behind the great hall."
	if GameState.flag("dragon_stone"):
		return "Use the dragon's stone on the great pinwheel and find the hidden door."
	if GameState.flag(Sanctum.DRAGON_DOOR_FLAG):
		return "Face the wind dragon beyond the great hall."
	return "Climb Valkoog's temple and open the dragon's door."


# ---------------------------------------------------------------- who and what stands in the rooms
static func npcs(map: Dictionary) -> Array:
	if not ScarabaCastle.live:
		return []
	var out := []
	var at: Dictionary = map.get("anchors", {})
	match String(map.get("room_key", "")):
		HALL:
			if at.has("mural"):
				var p: Vector2i = at["mural"]
				out.append({"kind": "story", "id": "temple_mural", "name": "", "pos": p, "scene": Sanctum.mural(),
					"facing": Vector2i.DOWN, "still": true, "blocking": true, "blocks": [p + Vector2i.LEFT, p + Vector2i.RIGHT]})
		CHAMBER:
			if at.has("dragon"):
				out.append(_dragon_npc(map, at["dragon"]))
			_add_twins(out, at)
		HIDEOUT:
			# (nobody sees a wind wizard before the dragon is tamed)
			if GameState.flag("guardian_air"):
				var air := _air()
				# (the Jackals sweep them out between the flight and the jail ambush; church_chapter.gd has them after)
				for i in (0 if GameState.flag("jail_ambush") else air.KEEPERS.size()):
					if at.has("keeper_%d" % i):
						out.append({"kind": "story", "id": "temple_wizard", "name": String(air.KEEPERS[i]["name"]), "keeper": i,
							"pos": at["keeper_%d" % i], "look": air.keeper_look(i), "facing": Vector2i.DOWN, "still": true})
			_add_twins(out, at)
	return out


static func _air() -> GDScript:
	# (loaded, not preloaded: air_temple.gd preloads this script)
	return load("res://scripts/world/air_temple.gd")


static func _dragon_npc(map: Dictionary, p: Vector2i) -> Dictionary:
	var race: int = WorldDB.TEMPLES["air"]["guardian"]
	var n := {"kind": "story", "id": "temple_dragon", "temple": "air", "name": RaceDB.race_name(race), "pos": p,
		"beast_genes": RaceDB.genes(race), "facing": Vector2i.DOWN, "big": true, "still": true, "blocking": true}
	if ResourceLoader.exists("res://assets/beasts/generated_temple_air.res"):
		n["nest"] = true
		n["blocks"] = BeastNest.tiles(map.get("room", {})).map(func(t: Vector2i): return p + t)
	return n


static func _add_twins(out: Array, at: Dictionary) -> void:
	if not _air().twins_along() or not (at.has("twin_tam") and at.has("twin_saffi")):
		return
	for who in [["tam", "Tam", ScarabaTown.TAM_LOOK], ["saffi", "Saffi", ScarabaTown.SAFFI_LOOK]]:
		out.append({"kind": "story", "id": "twin_guest", "twin": who[0], "name": who[1], "pos": at["twin_" + who[0]],
			"look": who[2], "facing": Vector2i.DOWN, "still": true, "scale": 0.72})


# ---------------------------------------------------------------- walking in and about
static func on_enter(world) -> void:
	_sung.clear()
	_hinted = false
	_roused = false
	_playing = false
	if not ScarabaCastle.live:
		return
	match String(world.map.get("room_key", "")):
		HALL:
			TemplePlates.on_note = _on_note
		"gust_hall_1", "gust_hall_2", "updraft_room":
			# (the plate rooms need their orders, so on a visit after they went home they have crept out to give them)
			if GameState.flag("twins_home") and not GameState.flag("twins_crept_back"):
				GameState.set_flag("twins_crept_back")
				await Story.say(["Surprise! You can't do this one without us."], "Tam")
				await Story.say(["The sheriff thinks we're in bed. Don't tell him."], "Saffi")
		CHAMBER:
			for p in world.npcs:
				if world.npcs[p].get("id", "") == "temple_dragon" and world.npcs[p].get("nest", false):
					world._build_nest(p)
					break
			# (tamed but the stone not yet handed over: the game was left between the two)
			if GameState.flag("guardian_air") and not GameState.flag("dragon_stone"):
				await _stone(world)
		HIDEOUT:
			if not GameState.flag("guardian_air"):
				return
			if not GameState.flag("fifth_sage_known"):
				if GameState.flag(MET):
					# (out of the doorway the Jackals stand either side of)
					await _scene(world, _walk_hero.bind(world, Vector2i.RIGHT, 3))
					VPer.face(world.player, Vector2i.LEFT, true)
					world.facing = Vector2i.LEFT
					_bring_jackals(world)
					await Story.say(["Back for more? Good. I'm not finished either."], BART)
					await _jackal_fight(world)
				else:
					await _arrival(world)
			elif not GameState.flag("gust_learned"):
				await _lesson(world)


static func on_step(world) -> bool:
	if not ScarabaCastle.live:
		return false
	var at: Dictionary = world.map.get("anchors", {})
	match String(world.map.get("room_key", "")):
		HALL:
			if at.has("flute_spot") and world.player_pos == at["flute_spot"] and not GameState.flag(Sanctum.DRAGON_DOOR_FLAG):
				return await _door(world)
		CHAMBER:
			# the dragon stirs as you come near, once a visit
			if not _roused and not GameState.flag("guardian_air") and at.has("dragon"):
				var d: Vector2i = world.player_pos - (at["dragon"] as Vector2i)
				if maxi(absi(d.x), absi(d.y)) <= 3:
					_roused = true
					await _scene(world, _dragon.bind(world))
					return true
	return false


static func talk(world, n: Dictionary) -> void:
	if not ScarabaCastle.live:
		return
	match String(n["id"]):
		"temple_mural":
			await Story.say(["Four pillars carved side by side, each with its own colour and studs. An arrow reads them left to right."])
			if _air().twins_along():
				await Story.say(["Those match the pillars here. Send us to the plates until they sing in that order!"], "Saffi")
		"temple_dragon":
			await _dragon(world)
		"temple_wizard":
			await _wizard(world, n)
		"temple_jackal":
			await _jackal_fight(world)
		"twin_guest":
			if String(n.get("twin", "")) == "tam":
				await Story.say(["I was not scared of that dragon. I'm the oldest." if GameState.flag("guardian_air")
					else "Is it asleep? You go first. I'm the oldest, so I'll supervise."], "Tam")
			else:
				await Story.say(["Real wind wizards. Don't stare at their heads, Tam." if String(world.map.get("room_key", "")) == HIDEOUT
					else "It's so big. Bigger than in the stories."], "Saffi")


## Runs a scene with the field held still.
static func _scene(world, what: Callable) -> void:
	var was: bool = world.busy
	world.busy = true
	await what.call()
	if is_instance_valid(world):
		world.busy = was


# ---------------------------------------------------------------- C9: the song
static func _on_note(id: String, _note: int) -> void:
	_sung.append(id)
	if _sung.size() > Sanctum.SONG_ORDER.size():
		_sung.pop_front()
	if _sung != Sanctum.SONG_ORDER or GameState.flag(HEARD) or GameState.knows_song(SONG):
		return
	GameState.set_flag(HEARD)
	_tune_heard()


## The phrase sung back by the walls, a moment after its last note.
static func _tune_heard() -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(0.8).timeout
	Sfx.secret_chime()
	UI.toast("The pillars sang a tune. Play it at the great door.", "note")


## The hero on the spot before the dragon's door.
static func _door(world) -> bool:
	if _playing:
		return true
	var knows := GameState.knows_song(SONG)
	if not knows and not GameState.flag(HEARD):
		if _hinted:
			return false
		_hinted = true
		await _scene(world, func():
			await Story.say(["A flute is carved over the door. It is waiting for a tune."])
			if _air().twins_along():
				await Story.say(["The mural shows one. Let's get those pillars singing."], "Saffi"))
		return true
	_playing = true
	await _scene(world, _play_door.bind(world))
	_playing = false
	return true


static func _play_door(world) -> void:
	if not GameState.has_flute():
		await Story.say(["You'll need a flute to play it back."])
		return
	if not await Story.ask("Play the tune to the door?"):
		return
	var played := false
	if GameState.knows_song(SONG):
		var r: Dictionary = await UI.flute_ex(SONG, "Play it to the door", {"mode": "learn", "goal": {"accuracy": 0.0}})
		Sfx.music(GameState.main.music_for(GameState.map_id))
		played = not r.get("cancelled", false) and float(r.get("acc", 0.0)) > 0.0
	else:
		played = await Places.learn_attempts(SONG)
	if not played:
		return
	GameState.set_flag(Sanctum.DRAGON_DOOR_FLAG)
	Sfx.secret_chime()
	await Story.say(["The carved dragon uncoils. Stone grinds on stone, and the door stands open."])
	GameState.main.reload_map()


# ---------------------------------------------------------------- C9: the dragon
static func _dragon(world) -> void:
	var tk := "air"
	var t: Dictionary = WorldDB.TEMPLES[tk]
	var race: int = t["guardian"]
	var dragon := RaceDB.race_name(race)
	var lines: Dictionary = Story.GUARDIAN_LINES[tk]
	if GameState.flag("guardian_air"):
		if not GameState.flag("dragon_stone"):
			await _stone(world)
		else:
			Sfx.play("growl")
			await Story.say(lines["friend"], dragon)
		return
	if not GameState.knows_song(SONG):
		await Story.say(["%s sleeps on, curled in its nest. Only a song would wake it." % dragon])
		return
	Sfx.play("growl")
	await Story.say(["The %s stirs the air, and %s opens its eyes." % [SongDB.song_name(SONG), dragon]])
	var wake: Array = (lines["wake"] as Array).duplicate()
	wake[0] = String(wake[0]) % SongDB.song_name(SONG)
	await Story.say(wake, dragon)
	await Story.say(["It can't be beaten, only won over: wear it down, then play the %s to it." % SongDB.song_name(SONG)])
	if GameState.alive_party().is_empty():
		await Story.say(["The dragon closes its eyes again. Your beasts are in no state to fight."])
		return
	var lv: int = t["level"]
	var team := [[race, lv, false]]
	for h in t.get("helpers", []):
		team.append([int(h), lv - 3])
	var cfg := {"wild": true, "foes": Story.build_team(team), "guardian": tk, "seed": randi(), "intro": "wild"}
	_air().decorate_battle(cfg)
	var res: String = await GameState.main.start_battle(cfg)
	if res != "win" or not GameState.summons.has(tk):
		return
	await Story.say(lines["won"], dragon)
	Sfx.play("levelup")
	await Story.say(["%s is your friend now: a summon!" % dragon,
		"In battle, choose Summon and play the %s: %s arrives and strikes every foe at once. Once per battle, for one shield point." % [SongDB.song_name(SONG), dragon]])
	await _stone(world)


## The wind named in the hero, the third stone and the way to the hidden door.
static func _stone(_world) -> void:
	var dragon := RaceDB.race_name(WorldDB.TEMPLES["air"]["guardian"])
	await Story.say(["There is wind in you, %s. I can hear it breathing." % GameState.player_name,
		"Take this. The third stone."], dragon)
	if not GameState.has_stone("air"):
		GameState.receive_item("air_stone")
		Sfx.play("item")
		UI.toast("Received the %s!" % ItemDB.item_name("air_stone"), "item:air_stone")
	GameState.set_flag("dragon_stone")
	GameState.set_flag("air_released")
	await Story.say(["Across the hall is a door no hand can reach. Show your stone to the great pinwheel."], dragon)


# ---------------------------------------------------------------- C10: the wizards and the Jackals
static func _arrival(world) -> void:
	await _scene(world, func():
		await _walk_hero(world, Vector2i.RIGHT, 3)
		var twins: bool = _air().twins_along()
		await Story.say(["Someone came through the old door."], "Amunet")
		await Story.say(["Two stones from the castle, and one from the dragon.",
			"No one has carried all three since Tielle."], "Khepri")
		await Story.say(["The next Allweaver."], "Nebet")
		if twins:
			await Story.say(["We found them first. Just saying."], "Tam")
		await Story.say(["Then we begin at once. Stand in the middle and..."], "Khepri")
		GameState.set_flag(MET)
		Sfx.play("smash")
		await UI.flash(Color.WHITE, 1)
		await _jackals_burst_in(world)
		await Story.say(["Nobody teaches anybody today!"], BART)
		await Story.say(["And your Windcaller Sable? Turns out she's a wizard.",
			"She won't be fighting anyone for a long while."], BART)
		await _jackal_fight(world))


static func _walk_hero(world, d: Vector2i, tiles: int) -> void:
	for i in tiles:
		if not world._step(d, false):
			return
		while is_instance_valid(world) and world.moving:
			await world.get_tree().process_frame


static func _person(world, id: String, who: String, look: Dictionary, p: Vector2i) -> Dictionary:
	var n := {"kind": "story", "id": id, "name": who, "pos": p, "home": p, "look": look, "facing": Vector2i.RIGHT, "still": true}
	var node: Node3D = VPer.build(look)
	VPer.face(node, Vector2i.RIGHT)
	node.position = world.tile_pos(p)
	world.add_child(node)
	n["node"] = node
	world.npcs[p] = n
	return n


static func _jackals() -> Array:
	return [[BART, ScarabaTown.BART_LOOK, "jackal_0"], ["Rook", ScarabaTown.JACKAL_LOOKS[1], "jackal_1"]]


## Already standing there, for a visit after a lost fight.
static func _bring_jackals(world) -> void:
	for j in _jackals():
		_person(world, "temple_jackal", j[0], j[1], world.map["anchors"][j[2]])


## The tile just inside the hideout's door, between the two places the Jackals take up.
static func _doorway(world) -> Vector2i:
	return (world.map["anchors"]["jackal_0"] + world.map["anchors"]["jackal_1"]) / 2


static func _jackals_burst_in(world) -> void:
	var door := _doorway(world)
	VPer.face(world.player, Vector2i.LEFT, true)
	world.facing = Vector2i.LEFT
	for j in _jackals():
		var n := _person(world, "temple_jackal", j[0], j[1], door)
		await world.walk_npc_aside(n, [world.map["anchors"][j[2]]], Vector2i.RIGHT, true)


static func _jackal_fight(world) -> void:
	if GameState.alive_party().is_empty():
		await Story.say(["Come back when your beasts can stand."], BART)
		return
	var res: String = await Story.trainer_battle({"name": BART, "cls": "Jackal Boss", "look": ScarabaTown.BART_LOOK,
		"team": JACKAL_TEAM, "shield": 2, "defeat": "Beaten in a hole in the ground..."})
	if res != "win" or not is_instance_valid(world):
		return
	await _scene(world, _flight.bind(world))


## C11: beaten, the Jackals leave with the news; then the lesson.
static func _flight(world) -> void:
	GameState.set_flag("fifth_sage_known")
	GameState.set_flag("jackals_ambush")
	await Story.say(["That's it. We're packing up. This sand's done with us."], BART)
	await Story.say(["Cogsworth pays well for news. A new Allweaver walking around? That's big news."], "Rook")
	await Story.say(["Oh, and your sheriff's locked in his own jail, with your Windcaller for company."], BART)
	var door := _doorway(world)
	var going := []
	for p in world.npcs:
		if world.npcs[p].get("id", "") == "temple_jackal":
			going.append(world.npcs[p])
	for n in going:
		# (the hero may be stood in the doorway's lane)
		if world.player_pos != door:
			await world.walk_npc_aside(n, [door], Vector2i.LEFT, true)
		world.remove_npc(n)
	await _lesson(world)


static func _lesson(world) -> void:
	if GameState.flag("gust_learned"):
		return
	await _scene(world, func():
		var at: Dictionary = world.map["anchors"]
		await Story.say(["Sable and the sheriff can wait one minute. You can't go to them like this."], "Khepri")
		var winds := [_whirlwind(world, at.get("whirlwind", world.player_pos), 1.0)]
		await Story.say(["Watch it turn. Wind isn't ordered about. You ask it."], "Khepri")
		await Story._teach_field_spell("gust")
		if _air().twins_along():
			for who in ["twin_tam", "twin_saffi"]:
				if at.has(who):
					winds.append(_whirlwind(world, (at[who] as Vector2i) + Vector2i.RIGHT, 0.45))
			await Story.say(["Look! Mine's taller!"], "Tam")
			await Story.say(["It's really not."], "Saffi")
		for w in winds:
			_still_wind(w)
		GameState.set_flag("gust_learned")
		await Story.say(["Now go to Dustwell. Bring your Windcaller home."], "Khepri"))


## A whirlwind rising on a tile: three nested funnels of wind with sand caught in them, turning until _still_wind.
static func _whirlwind(world, p: Vector2i, size: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Whirlwind"
	var wind := Pieces.stream_material(true)
	wind.set_shader_parameter("gap", 0.25)
	for i in 3:
		var funnel := CylinderMesh.new()
		funnel.bottom_radius = 0.08 + 0.07 * i
		funnel.top_radius = 0.4 + 0.22 * i
		funnel.height = 2.3 - 0.35 * i
		funnel.cap_top = false
		funnel.cap_bottom = false
		var mi := MeshInstance3D.new()
		mi.mesh = funnel
		mi.material_override = wind
		mi.position.y = funnel.height / 2.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_to_group("untextured_fx")
		root.add_child(mi)
	var grain := Pieces.mat(Pieces.SAND, 0.3)
	for i in 18:
		var f := i / 18.0
		var bit := BoxMesh.new()
		bit.size = Vector3.ONE * (0.05 + 0.03 * (i % 3))
		var mi := MeshInstance3D.new()
		mi.mesh = bit
		mi.material_override = grain
		mi.position = Vector3(cos(f * TAU * 3.0), 0.0, sin(f * TAU * 3.0)) * (0.2 + 0.55 * f) + Vector3(0, 0.1 + 1.8 * f, 0)
		root.add_child(mi)
	root.position = world.tile_pos(p)
	root.scale = Vector3.ONE * 0.05
	world.add_child(root)
	Sfx.play("fly")
	root.create_tween().tween_property(root, "scale", Vector3.ONE * size, 0.6)
	root.create_tween().set_loops().tween_property(root, "rotation:y", TAU, 0.7).from(0.0)
	return root


static func _still_wind(w: Node3D) -> void:
	if not is_instance_valid(w):
		return
	var tw := w.create_tween()
	tw.tween_property(w, "scale", Vector3.ONE * 0.05, 0.5)
	tw.tween_callback(w.queue_free)


static func _wizard(world, n: Dictionary) -> void:
	var who := String(n.get("name", ""))
	if not GameState.flag("fifth_sage_known"):
		await Story.say(["Deal with these ruffians first. Please."], who)
		return
	if not GameState.flag("gust_learned"):
		await _lesson(world)
		return
	var lines := ["Sable is one of ours. Get her out, and the sheriff with her.",
		"Tielle mastered every element. You have started on your first.",
		"We've hidden a long while. It may be time we stopped.",
		"Those twins gust like they're swatting flies. It works, somehow.",
		"A jackal with news travels fast. Be careful who knows your face."]
	await Story.say([lines[clampi(int(n.get("keeper", 0)), 0, lines.size() - 1)]], who)
