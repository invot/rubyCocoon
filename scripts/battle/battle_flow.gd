extends "res://scripts/battle/battle_stage.gd"
## Part of battle.gd: the HUD, the main loop and the tutorial.



# ================================================================ HUD
## The scene has no fixed ring grids or move bars; a single menu follows the current chooser.
func _build_hud() -> void:
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.hud.add_child(hud)
	floating = FloatingHUD.new()
	floating.battle = self
	hud.add_child(floating)
	_speaker_icons["trainer_self"] = _person_icon(GameState.hero_look(), 0.5)
	_speaker_icons["foe_trainer"] = _person_icon(trainer.get("look", {}), 0.5)
	UI.top_bar.begin_battle()
	hud.tree_exiting.connect(UI.top_bar.end_battle)


func _bar_width() -> float:
	return minf(860.0, UIKit.safe_rect(hud).size.x - 32.0)


## Resolve named subjects first, then the current actor for short messages such as critical hits or misses.
func _message_ref(text: String):
	var ref = "trainer_self" if text.begins_with("You ") or text.begins_with("Your ") else _message_subject
	var first := text.length()
	var names := {"trainer_self": GameState.player_name}
	if not wild:
		names["foe_trainer"] = String(trainer.get("name", "Trainer"))
	for b in GameState.party + foes + ally_ring.values() + foe_ring.values() + guests:
		if b == null:
			continue
		names[b] = b.nickname
	for who in names:
		var name := String(names[who])
		var at := text.findn(name) if name != "" else -1
		if at >= 0 and at < first:
			first = at
			ref = who
	return ref


## A battle message in the top bar, with the icon of whoever it's about (`subject`, else found in the text): on the
## left for the opposing side, on the right for yours. No text keeps the last message, except while commands are
## chosen, when the focused bar's prompt shows ("What will Grubbit do?").
func _caption(text: String, subject = null) -> void:
	if hud == null or UI.top_bar == null:
		return
	if text == "":
		if not _commanding or _prompt_ref == null:
			return
		subject = _prompt_ref
		text = ("What will you do, %s?" % GameState.player_name) if typeof(subject) == TYPE_STRING else ("What will %s do?" % subject.nickname)
	var ref = subject if subject != null else _message_ref(text)
	var icon: Texture2D = null
	if typeof(ref) == TYPE_STRING:
		icon = _speaker_icons.get(ref, null)
	elif ref != null:
		icon = _person_icon(ref.look, 0.0) if is_guest(ref) else PixelArt.beast_texture(ref.genes)
	var player_subject: bool = ref in ["trainer_self", "trainer"] if typeof(ref) == TYPE_STRING else (ref != null and (GameState.party.has(ref) or ally_ring.values().has(ref)))
	UI.top_bar.say_battle(text, icon, player_subject, _bar_width())


## While aiming, the chooser's bar stays where it is and names the target after the action ("Bite > Tadlet"):
## left and right change the target and A confirms.
func _aim_control(row: Dictionary) -> void:
	if floating == null or _target_refs.is_empty() or _aim_from == null:
		return
	var options: Array = row.get("options", [])
	var shown: Dictionary = (options[clampi(int(row.get("sel", 0)), 0, options.size() - 1)] as Dictionary).duplicate() if not options.is_empty() else {}
	shown["label"] = "%s ► %s" % [String(shown.get("label", "")), "All" if _target_refs.size() > 1 else floating._name(_target_refs[0])]
	shown.erase("disabled")
	floating.choose(_aim_from, row, shown, true)


func _status_text(ref) -> String:
	if typeof(ref) == TYPE_OBJECT:
		var mark: String = {"weak": "  ·  Weak!", "resist": "  ·  Resists"}.get(target_mark(ref), "")
		return "%s  HP %d / %d%s" % [ref.nickname, maxi(0, ref.hp), ref.max_hp(), mark]
	return floating._name(ref)


## How the attack being aimed meets a beast it is aimed at (the rule _calc_damage uses): "weak" when its element takes
## double from the attack's, "resist" when the attack is of its own element, else "". Only attacks have one: a
## beast's attacking move, or an elemental bomb (`_aim_option`: the option being aimed, with "move" or "el").
func target_mark(ref) -> String:
	if typeof(ref) != TYPE_OBJECT or _aim_option.is_empty():
		return ""
	var el := String(_aim_option.get("el", ""))
	if _aim_option.has("move"):
		var m := MoveDB.get_move(String(_aim_option["move"]))
		if String(m["kind"]) != "attack":
			return ""
		el = String(m["el"])
	if el == "":
		return ""
	var eff := Elements.multiplier(el, _guard_el(ref))
	return "weak" if eff > 1.0 else ("resist" if eff < 1.0 else "")


## The top bar's words for the command being chosen: what the action does (the panel's own hint, `text`); while
## aiming, the action, who it is aimed at with their HP, and what it does.
func _command_info(row: Dictionary, _o: Dictionary, picking: bool, text: String) -> String:
	if rotation_lesson and row.get("kind", "") == "beast":
		return "Try turning: up past the top beast, or down past the bottom. Use the on-screen d-pad too."
	if not picking or String(row.get("pick_kind", "")) == "slot" or _target_refs.is_empty():
		return text
	var options: Array = row.get("options", [])
	if options.is_empty():
		return text
	var chosen: Dictionary = options[clampi(int(row.get("sel", 0)), 0, options.size() - 1)]
	var what := MoveDB.summary(String(chosen["move"])) if chosen.has("move") else String(chosen.get("desc", ""))
	var aim := "%s  ►  %s" % [String(chosen.get("label", "")), ",   ".join(_target_refs.map(_status_text))]
	return aim if what == "" else aim + "\n" + what.replace("\n", "  ")


## The control is pinned to the chooser. Its explanation, warnings and teaching hints use the shared top bar.
func _show_option(row: Dictionary, o: Dictionary) -> void:
	if floating == null:
		return
	if o.is_empty():
		if not floating.aiming:
			floating.clear_choice()
		return
	var ref = "trainer_self" if row.get("kind", "") == "trainer" else row.get("beast", null)
	floating.choose(ref, row, o)
	var note := String(o.get("note", ""))
	if note != "":
		_caption(note, ref)


## A small full-length picture for the shared top bar, turned `yaw` from facing the viewer
## (positive: towards the right of the screen; PI: their back): rendered off screen for a moment, then kept as it is.
func _person_icon(look: Dictionary, yaw: float) -> Texture2D:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(132, 176)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.light_energy = 1.25
	vp.add_child(sun)
	var rig := VPer.build(look)
	VPer.face(rig, Vector2i(0, 1))
	rig.rotation.y = yaw
	vp.add_child(rig)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = VPer.height() * 1.12
	var at := Vector3(0, 1.6, 5.0)
	cam.transform = Transform3D(Basis.looking_at(Vector3(0, VPer.height() * 0.52, 0) - at, Vector3.UP), at)
	vp.add_child(cam)
	cam.current = true
	# a picture, not a scene: stop drawing it once it's had a moment to render
	get_tree().create_timer(0.6).timeout.connect(func() -> void:
		if is_instance_valid(vp):
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED)
	return vp.get_texture()


## A tag in the move window, centred on its line.
func _refresh() -> void:
	for team in ring_root:
		_light_pads(team)
	_update_shield()
	if floating != null:
		floating.queue_redraw()


## The command controller's view: only the chooser, or the targets and their arcing arrows.
func _render_rows(rows: Array, focus: int, picking: bool) -> void:
	var row: Dictionary = rows[focus]
	_prompt_ref = "trainer_self" if row["kind"] == "trainer" else row.get("beast", null)
	if picking:
		var ts: Array = row.get("targets", [])
		var opts: Array = row.get("options", [])
		_aim_option = opts[clampi(int(row.get("sel", 0)), 0, opts.size() - 1)] if not opts.is_empty() else {}
		_show_targets(ts, -1 if row.get("target_all", false) else int(row.get("target_sel", 0)), _prompt_ref)
		_aim_control(row)
	else:
		_hide_targets()
		_select_hud_actor(_prompt_ref)


func msg(text: String, wait := 0.95, subject = null) -> void:
	await _codex_gate()
	_caption(text, subject)
	if OS.has_feature("editor") and GameState.main != null and "--battle-log" in OS.get_cmdline_user_args():
		print("  | ", text)
	var t := 0.0
	while t < wait:
		await get_tree().process_frame
		t += get_process_delta_time()
		if t > 0.12 and (Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("interact")):
			break


# ================================================================ main loop
func _run() -> void:
	await get_tree().process_frame
	# Use the book's preferred opening side, with the same middle-beast protection as before. Guided lessons keep
	# their existing facing so a menu preference cannot change the action they teach.
	GameState.fix_ring()
	ally_ring = GameState.ring()
	var opening_side := GameState.ring_side if tutorial else GameState.starting_ring_side()
	ally_side = Ring.covered_side(ally_ring, opening_side)
	grand_ready = GameState.grand_shield
	_grand_up = false
	if not wild:
		var placed := Ring.arrange(foes)
		for k in placed:
			if int(k) >= 0:
				foe_ring[k] = placed[k]
		foe_side = maxi(0, Ring.best_side(foe_ring))
		foe_max_shield = _trainer_shield()
		foe_shield = foe_max_shield
	for team in ring_root:
		ring_psi[team] = _psi_for(team, ally_side if team == "ally" else foe_side)
		_light_pads(team)
	_sync_slots()
	if wild:
		for i in mini(3, foes.size()):
			foe_slots[i] = foes[i]
			_spawn(foes[i], "foe", i)
	else:
		for k in foe_ring:
			_spawn(foe_ring[k], "foe", k)
		_place_ring("foe")
	_refresh()
	if guardian_tk != "":
		Sfx.play("growl")
		await msg("%s, guardian of the %s, rises to test you!" % [guardian_b.nickname, String(WorldDB.TEMPLES[guardian_tk]["name"])], 1.2)
		await msg("It can't be beaten, only won over: wear it down, then play the %s to it!" % SongDB.song_name(_guardian_song()), 1.4)
	elif wild:
		var names := []
		for f in foes:
			names.append(f.nickname)
		if foes.size() == 1:
			await msg("A wild %s (Lv %d) appeared!" % [foes[0].nickname, foes[0].level])
		else:
			await msg("Wild beasts appeared: %s!" % ", ".join(names))
		match String(cfg.get("ambush", "")):
			"player":
				await msg("You caught it off guard! It can't act this round.", 1.1)
			"foe":
				await msg("It snuck up on you! You can't act this round!", 1.1)
	elif trainer.get("guardian", false):
		Sfx.play("growl")
		await msg("The guardian %s rises, flanked by its temple's beasts!" % trainer.get("name", ""))
	else:
		if is_boss():
			Sfx.play("stinger")
		await msg("%s %s wants to battle!" % [trainer.get("cls", "Trainer"), trainer.get("name", "")])
		var names2 := []
		for b in _alive(foe_slots):
			names2.append(b.nickname)
		await msg("%s faces you with the %s side of their ring: %s!" % [trainer.get("name", "The trainer"), Ring.side_element(foe_side).capitalize(), ", ".join(names2)])
		if foe_max_shield > 0:
			await msg("%s's shield holds %d point%s." % [trainer.get("name", "The trainer"), foe_max_shield, "" if foe_max_shield == 1 else "s"], 0.8)
	var go := []
	for k in ally_ring:
		_spawn(ally_ring[k], "ally", k)
	_place_ring("ally")
	_spawn_guests()
	for b in _alive(ally_slots):
		go.append(b.nickname)
	_refresh()
	if ally_side != opening_side and not tutorial:
		await msg("Nobody stands in the middle of your %s side, so you turn your ring round." % Ring.side_element(opening_side).capitalize(), 1.0)
	if not go.is_empty():
		await msg("Your %s side faces the foe. Go, %s!" % [Ring.side_element(ally_side).capitalize(), ", ".join(go)], 0.9)
	if not guests.is_empty():
		var who := []
		for g in guests:
			who.append(g.nickname)
		await msg("%s come along beside you, air stones in hand." % " and ".join(who), 1.0)
	await _start_passives()
	_check_end()
	await _check_exposed()
	if tutorial:
		if lesson.has("narration"):
			await UI.say([_tut_fill(lesson["narration"])])
		await _tut_say(lesson.get("intro", []))
	elif Codex.has_codex():
		# its lessons turn the stage into its simulation and can be skipped; a tap on its head asks it something
		Codex.on_lesson = _set_sim
		Codex.on_skip = _lesson_skipped
		Codex.tap_handler = _codex_tapped
		if not (cfg.get("autoplay", false) or UI.auto):
			Codex.pin()
	while result == "":
		round_no += 1
		await _name_round()
		for b in ally_slots:
			if b != null:
				participants[b] = true
		var acts: Array = []
		var ambush: String = String(cfg.get("ambush", "")) if round_no == 1 else ""
		if ambush == "foe":
			await msg("You're still reeling from the ambush!", 0.8)
		else:
			acts = await _command_phase()
			if result == "":
				acts.append_array(_guest_acts())
		if result != "":
			break
		# then the two sides take their turns, the faster one first (its beasts' speed, and its trainer's level);
		# the foe's choices are only made, and seen, when its turn comes
		var first := _who_first()
		if not tutorial and ambush == "":
			var who := "You move" if first == "ally" else ("The wild beasts move" if wild else "%s moves" % trainer.get("name", "The trainer"))
			await msg("%s first!" % who, 0.6)
		for team in [first, "foe" if first == "ally" else "ally"]:
			if result != "":
				break
			_end_defend(team)
			if team == "ally":
				if ambush != "foe":
					await _resolve(acts)
			elif ambush != "player":
				await _resolve(await _ai_actions())
		if result != "":
			break
		await _end_round()
		if result != "":
			break
		await _refill()
		_check_end()
		await _check_exposed()
		_refresh()
	_select_hud_actor(null)
	_set_acting(null)
	await _finish()
	finished.emit(result)


## Which side takes its turn first this round: the one whose beasts facing the foe are faster, helped by its
## trainer's level (a wild pack has none). A lesson lets you go first.
func _who_first() -> String:
	if tutorial:
		return "ally"
	return "ally" if _initiative("ally") >= _initiative("foe") else "foe"


func _initiative(team: String) -> float:
	var alive := _alive(ally_slots if team == "ally" else foe_slots)
	var spd := 0.0
	for b in alive:
		spd += _eff_stat(b, "spd")
	spd = spd / alive.size() if not alive.is_empty() else 10.0
	var lv := 0.0
	if team == "ally":
		lv = GameState.trainer_level
	elif not wild:
		lv = _foe_trainer_level()
	return spd * (1.0 + 0.08 * lv) * randf_range(0.9, 1.1)


## A rival's trainer level: given by the battle (the arena ladder's rank), or judged from their beasts.
func _foe_trainer_level() -> int:
	if trainer.has("level"):
		return int(trainer["level"])
	var sum := 0
	for f in foes:
		sum += int(f.level)
	return clampi(sum / maxi(1, foes.size()) / 4 + 1, 1, GameState.TRAINER_LEVEL_MAX)


## A side's Defend lasts until that side's next turn.
func _end_defend(team: String) -> void:
	for b in st:
		if String(st[b]["side"]) == team:
			if st[b]["defend"]:
				BeastModel.pose_guard(_model(b), false)
			st[b]["defend"] = false


# ================================================================ tutorial
## Who is teaching: the lesson's coach, else the trainer.
func _tut_who() -> String:
	return String(lesson.get("coach", ("%s %s" % [trainer.get("cls", ""), trainer.get("name", "")]).strip_edges()))


func _tut_say(lines: Array) -> void:
	if not lines.is_empty():
		await UI.say(lines.map(func(l): return _tut_fill(String(l))), _tut_who(), null, rival_rig if not lesson.has("coach") else null)


## A lesson line with {beast} (your beast) and {foe} (theirs) filled in.
func _tut_fill(line: String) -> String:
	var b = _alive(ally_slots)[0] if not _alive(ally_slots).is_empty() else null
	var f = _alive(foe_slots)[0] if not _alive(foe_slots).is_empty() else (foes[0] if not foes.is_empty() else null)
	return line.replace("{beast}", b.nickname if b != null else "your beast").replace("{foe}", f.nickname if f != null else "beast")


## This round of the lesson (the last one repeats).
func _tut_round() -> Dictionary:
	var rounds: Array = lesson.get("rounds", [])
	if rounds.is_empty():
		return {}
	return rounds[clampi(round_no, 1, rounds.size()) - 1]


## What you, and your beast, may do this round of the lesson.
func _tut_you() -> String:
	return String(_tut_round().get("you", "Watch"))


func _tut_beast() -> String:
	return String(_tut_round().get("beast", "Attack"))


## Whether the foe's beast goes down this round of the lesson.
func _tut_finish() -> bool:
	var f := int(lesson.get("finish", 0))
	return f > 0 and round_no >= f


## The attack the tutorial teaches, of those the beast can use right now (with the MP for it, and not recharging): its
## own-element attack if it has one, else its first attack. So there's always one to pick: a plain attack is free.
func _tut_move(b) -> String:
	var first := ""
	for mv in _usable_moves(b):
		var m := MoveDB.get_move(mv)
		if m["kind"] == "attack" and m["target"] == "enemy" and int(_st(b)["cd"].get(mv, 0)) <= 0 and MoveDB.mp_cost(mv) <= b.mp:
			if first == "":
				first = mv
			if m["el"] == b.element:
				return mv
	return first if first != "" else "tackle"


func _tut_round_intro() -> void:
	var rounds: Array = lesson.get("rounds", [])
	# the last round's words aren't said again while it repeats, except one to try again
	if round_no <= rounds.size() or _tut_you() == "Flute":
		await _tut_say(_tut_round().get("say", []))
		if round_no <= rounds.size():
			var give: Dictionary = _tut_round().get("give", {})
			for item in give:
				GameState.receive_item(item, int(give[item]))
				UI.pickup(item, int(give[item]))


## How much of `d` damage `b` takes from recoil, confusion or a status: in a lesson your side's beasts always keep at
## least 1 HP (the foes' blows are kept small already, see _tut_damage).
func _spare(b, d: int) -> int:
	if _practice != "":
		return 0
	return clampi(d, 0, maxi(0, b.hp - 1)) if tutorial and _st(b)["side"] == "ally" else d


func _tut_damage(a, t) -> int:
	if _st(t)["side"] == "ally":
		return clampi(2, 0, maxi(0, t.hp - 1))
	var mx: int = t.max_hp()
	if a == null:
		return mini(maxi(1, ceili(mx * 0.15)), maxi(0, t.hp - 1))
	if _tut_finish():
		return t.hp
	return mini(maxi(1, ceili(mx * 0.35)), maxi(0, t.hp - 1))


func _start_passives() -> void:
	for b in _all_active():
		var changes := {}
		if b.passives.has("Rooted"):
			changes["def"] = 1
		if b.passives.has("Swift"):
			changes["spd"] = 1
		if int(b.gear_fx("eva", 0)) > 0:
			changes["eva"] = int(b.gear_fx("eva", 0))
		if not changes.is_empty():
			await _buff(b, changes, true)


func _all_active() -> Array:
	var out := []
	for b in ally_slots + foe_slots:
		if b != null and b.hp > 0:
			out.append(b)
	return out


func _alive(slots: Array) -> Array:
	return slots.filter(Ring.standing)


func _active(b) -> bool:
	return ally_slots.has(b) or foe_slots.has(b)


func _mine(b) -> Array:
	return ally_slots if _st(b)["side"] == "ally" else foe_slots


func _theirs(b) -> Array:
	return foe_slots if _st(b)["side"] == "ally" else ally_slots


## Wild battles end when every wild beast is down (most lessons too). Trainer battles end only when a trainer is hit
## with no shield left (see _strike), or someone forfeits.
func _check_end() -> void:
	if result != "":
		return
	if wild or (tutorial and not lesson.get("trainer", false)):
		var left := foes.filter(func(f): return f.hp > 0)
		if left.is_empty():
			result = "win"


## Announces a trainer coming open to attack: the middle beast of the side facing the foe is down (or missing).
func _check_exposed() -> void:
	if result != "":
		return
	for team in ["ally", "foe"]:
		if team == "foe" and wild:
			continue
		var open := _side_open(team)
		if open and not bool(_open_was[team]):
			if team == "ally":
				var anyone := not GameState.alive_party().is_empty()
				await msg(("The middle of your %s side is down! The foe can attack you directly." % Ring.side_element(ally_side).capitalize()) if anyone
					else "All your beasts are down! The foes turn on you...", 1.2)
				if GameState.shield > 0:
					_shield_pulse(shield_bubble)
					await msg("Your shield crackles to life! It can block %d hit%s." % [GameState.shield, "" if GameState.shield == 1 else "s"], 1.0)
				else:
					await msg("You have no shield! One more hit and it's over. %s" % ("Turn your ring to a side with a beast in its middle!" if anyone else ("Revive a beast, or run!" if wild else "Revive a beast, or forfeit!")), 1.3)
			else:
				await msg("%s's middle beast is down! Your beasts can attack %s directly." % [trainer.get("name", "The trainer"), trainer.get("name", "them")], 1.1)
		_open_was[team] = open
