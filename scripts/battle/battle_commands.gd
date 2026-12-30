extends "res://scripts/battle/battle_flow.gd"
## Part of battle.gd: the player's commands.



# ================================================================ player commands
func _command_phase() -> Array:
	if not Ring.side_alive(ally_ring, ally_side):
		# everyone facing the foe is down: the ring turns to the nearest side with a beast standing in its middle
		var ns := Ring.covered_side(ally_ring, ally_side)
		if ns != ally_side:
			await msg("Everyone on your %s side is down! You turn your ring to the %s side." % [Ring.side_element(ally_side).capitalize(), Ring.side_element(ns).capitalize()], 1.0)
			await _turn_ring("ally", ns)
	if not tutorial and _practice == "":
		await _new_battle_lessons()
		await _codex_heal()
	if cfg.get("autoplay", false) or UI.auto:
		if rotation_lesson:
			await _turn_ring("ally", Ring.next_side(ally_ring, ally_side, 1))
			GameState.set_flag("ring_rotation_taught")
			rotation_lesson = false
			Codex.end_lesson()
		return await _auto_commands()
	flute_used = false
	if tutorial:
		await _tut_round_intro()
	var rows := _panel_rows()
	var focus := 0
	while true:
		if result != "" or (_practice != "" and Codex.skipped()):
			_select_hud_actor(null)
			return []
		if CommandPanel.trainer_done(rows) and not _rows_waiting(rows):
			break
		await _codex_gate()
		await _camera_home()
		if result != "":
			_select_hud_actor(null)
			return []
		var p := CommandPanel.new()
		p.setup(rows, _panel_info(), focus, _row_targets, {"render": _render_rows, "hint": _caption, "info": _command_info,
			"option": _show_option, "teach": _teach_option, "stage": self, "floating": floating})
		_commanding = true
		_panel_now = p
		UI.push(p)
		var r: Dictionary = await p.done
		_panel_now = null
		_commanding = false
		_show_option({}, {})
		_hide_targets()
		focus = int(r.get("focus", focus))
		match String(r.get("kind", "")):
			"go":
				break
			"codex":
				if await _codex_menu():
					rows = _rows_after_auto(rows)
			"rotate":
				if _practice != "":
					continue
				_select_hud_actor(null)
				var ns := Ring.next_side(ally_ring, ally_side, int(r["dir"]))
				if ns != ally_side:
					await _turn_ring("ally", ns, true)
					if rotation_lesson:
						GameState.set_flag("ring_rotation_taught")
						rotation_lesson = false
						await Codex.say(["[happy] That's it! Turning costs no turn. Now choose moves for this side, and keep a standing beast in its middle."])
						Codex.end_lesson()
					# a new side: its beasts choose afresh
					rows = _rows_after_auto(rows)
				# on to an action of yours still to choose, else the new side's first beast that can act
				focus = _resume_row(rows)
				if focus >= CommandPanel.trainer_count(rows):
					for i in range(focus, rows.size()):
						if rows[i].get("status", "") == "":
							focus = i
							break
			"sub":
				var at := int(r.get("row", 0))
				var mine: Dictionary = rows[at]
				var opt: Dictionary = mine["options"][int(mine["sel"])]
				match String(opt["id"]):
					"codex":
						if await _codex_menu():
							rows = _rows_after_auto(rows)
					"items":
						var act := await _choose_item()
						if not act.is_empty():
							act["prio"] = 9
							mine["act"] = act
							mine["done"] = true
							focus = _resume_row(rows)
					"flute":
						var fact: Dictionary = await _flute_flow(rows, at)
						if result != "":
							return []
						if not fact.is_empty():
							mine["act"] = fact
							mine["done"] = true
							mine["locked"] = true
							# a song heard at once may have changed the field: the beasts' targets are chosen afresh
							if fact["type"] == "flute":
								rows = _rows_after_auto(rows)
							focus = _resume_row(rows)
					"summon":
						var sact := await _summon_flow()
						if result != "":
							return []
						if not sact.is_empty():
							mine["act"] = sact
							mine["done"] = true
							mine["locked"] = true
							focus = _resume_row(rows)
					"run":
						if await _try_run():
							result = "run"
							return []
						mine["act"] = {"type": "none"}
						mine["done"] = true
						mine["locked"] = true
						focus = _resume_row(rows)
					"forfeit":
						if await UI.ask("Forfeit the battle? It counts as a loss, but you keep your gold."):
							result = "forfeit"
							return []
	_caption("")
	_select_hud_actor(null)
	_refresh()
	return _acts_from_rows(rows)


## Your actions this turn: one in a lesson or its practice, else by your crests (GameState.trainer_actions).
func _trainer_action_count() -> int:
	return 1 if tutorial or _practice != "" else GameState.trainer_actions()


## Where choosing goes on after a menu or a turn of the ring: your first action still to choose, else the beasts.
func _resume_row(rows: Array) -> int:
	var n := CommandPanel.trainer_count(rows)
	if not CommandPanel.trainer_done(rows):
		for i in n:
			if not rows[i].get("done", false):
				return i
	return n


## True while a standing beast on the active side still needs its move.
func _rows_waiting(rows: Array) -> bool:
	for i in range(CommandPanel.trainer_count(rows), rows.size()):
		var r: Dictionary = rows[i]
		if r.get("status", "") == "" and not r.get("done", false):
			return true
	return false


## The command panel's rows: you (a row for each action you get), then the three slots of the side facing the foe.
## (_rows_now: the rows being chosen, so a target list can see what the other beasts have chosen)
func _panel_rows() -> Array:
	var rows := []
	var shield := ""
	if GameState.max_shield > 0:
		shield = "Shield " + "◆".repeat(GameState.shield) + "◇".repeat(GameState.max_shield - GameState.shield) + "   "
	var t_opts := _weapon_options()
	t_opts.append_array([
		{"id": "items", "label": "Items", "icon": "item", "sub": true, "desc": "Heal, cure or revive your beasts, buff your team, or hit the foes with bombs and powders."},
		{"id": "flute", "label": "Flute", "icon": "flute", "sub": true, "disabled": not GameState.has_flute(),
			"desc": "Play a song: lift your team, or weaken the foes." if GameState.has_flute() else "You don't have a flute yet. Your uncle in Bellerive is keeping your father's."},
		{"id": "watch", "label": "Watch", "icon": "watch", "target": "none", "desc": "Let your beasts handle this round."},
	])
	if not GameState.summons.is_empty():
		# a captured temple guardian, called with its song: once per battle, for a shield point
		var why := ""
		if summoned:
			why = "You've already called a summon this battle."
		elif GameState.shield <= 0:
			why = "Summoning costs a shield point, and you have none left."
		elif not GameState.has_flute():
			why = "You need your flute to play a summon's song."
		t_opts.insert(t_opts.size() - 1, {"id": "summon", "label": "Summon", "icon": "summon", "sub": true, "disabled": why != "",
			"desc": why if why != "" else "Play a temple's song to call its guardian: it strikes every foe at once. Once per battle, for one shield point (%d left)." % GameState.shield})
	if wild:
		t_opts.append({"id": "run", "label": "Run", "icon": "run", "sub": true, "desc": "Try to escape."})
	else:
		t_opts.append({"id": "forfeit", "label": "Forfeit", "icon": "run", "sub": true, "disabled": tutorial,
			"desc": "Give up the battle. It counts as a loss, but you keep your gold and can try again." if not tutorial else "%s: \"No giving up in the middle of a lesson!\"" % _tut_who()})
	if Codex.has_codex() and not tutorial:
		# asking the Codex never uses your turn
		t_opts.append({"id": "codex", "label": "Ask " + GameState.codex_name(), "icon": "help", "sub": true,
			"desc": GameState.codex_text("Ask your Codex about anything you've learned. It doesn't use your turn.")})
	if tutorial:
		var want := _tut_you()
		for o in t_opts:
			if o["label"] != want:
				o["disabled"] = true
				o["desc"] = "%s: \"Not yet! Try %s this round.\"" % [_tut_who(), want]
	if _practice != "":
		for o in t_opts:
			if not _practice_trainer_ok(o):
				o["disabled"] = true
				o["desc"] = "%s: \"Not in this practice! %s\"" % [GameState.codex_name(), _practice_hint()]
	var start := 0
	for i in t_opts.size():
		if not t_opts[i].get("disabled", false):
			start = i
			break
	var mp_line := "   MP %d/%d" % [GameState.trainer_mp, GameState.trainer_max_mp()] if GameState.trainer_mp_unlocked() and not tutorial else ""
	var actions := _trainer_action_count()
	for n in actions:
		var opts: Array = t_opts.duplicate(true) if n > 0 else t_opts
		if n > 0:
			for o in opts:
				if o["id"] == "watch":
					o["desc"] = "Use no more actions this turn, and choose your beasts' moves."
		rows.append({"kind": "trainer", "name": GameState.player_name, "sub": "%sTrainer Lv %d%s" % [shield, GameState.trainer_level, mp_line],
			"icon": UIKit.tex("tab_trainer"), "options": opts, "sel": start, "done": false, "slot": n, "of": actions})
	for k in Ring.side_slots(ally_side):
		var b = ally_ring.get(k, null)
		if b == null:
			rows.append({"kind": "beast", "beast": null, "name": Ring.slot_name(k), "sub": "", "status": "empty", "options": [{"label": ""}],
				"status_desc": "Nobody stands on the %s of your ring." % Ring.slot_name(k)})
			continue
		var row := {"kind": "beast", "beast": b, "name": b.nickname, "icon": PixelArt.beast_texture(b.genes),
			"sub": "Lv %d  HP %d/%d  MP %d" % [b.level, maxi(0, b.hp), b.max_hp(), b.mp], "sel": 0, "done": false}
		if b.hp <= 0:
			row["status"] = "down"
			row["options"] = [{"label": ""}]
			row["status_desc"] = "%s has fainted. Revive it with an item, or turn the ring to another side." % b.nickname
		elif _practice != "" and _practice != "team" and b != _practice_mover:
			# (not part of this practice: it sits the turn out)
			row["status"] = "practice"
			row["options"] = [{"label": ""}]
			row["status_desc"] = "%s sits this practice out." % b.nickname
		else:
			row["options"] = _beast_options(b)
			for i in row["options"].size():
				if not row["options"][i].get("disabled", false):
					row["sel"] = i
					break
			if _beasts_auto():
				_auto_fill(row, b)
		rows.append(row)
	_rows_now = rows
	return rows


## Whether the Codex chooses your beasts' moves (AUTO): only with its tips on, never in a lesson or its practice.
func _beasts_auto() -> bool:
	if tutorial or _practice != "" or rotation_lesson or not Codex.auto_allowed():
		return false
	if _auto_battle != "":
		return _auto_battle == "on"
	return GameState.flag("codex_auto")


## AUTO: the Codex picks a beast's move and target the way a careful trainer would (_ai_choose), shown on its row as
## if chosen. Choosing something else on the row replaces it (command_panel.gd drops "act").
func _auto_fill(row: Dictionary, b) -> void:
	var act := _ai_choose(b, true)
	var want := ""
	match String(act.get("type", "")):
		"defend":
			want = "defend"
		"move":
			want = String(act["move"])
		_:
			return
	var idx := -1
	for i in row["options"].size():
		var o: Dictionary = row["options"][i]
		if o.get("disabled", false):
			continue
		if (want == "defend" and String(o.get("id", "")) == "defend") or String(o.get("move", "")) == want:
			idx = i
			break
	if idx < 0:
		return
	row["sel"] = idx
	var ts := _row_targets(row, row["options"][idx])
	row["targets"] = ts
	var ref = act.get("target", null)
	for j in ts.size():
		var r2 = ts[j]["ref"]
		var both_text := typeof(ref) == TYPE_STRING and typeof(r2) == TYPE_STRING
		if (both_text and ref == "trainer" and r2 == "foe_trainer") \
				or (typeof(ref) != TYPE_STRING and typeof(r2) != TYPE_STRING and r2 == ref):
			row["target_sel"] = j
			break
	row["target_all"] = String(row["options"][idx].get("target", "")) in ["enemies", "allies"]
	row["act"] = act
	row["auto"] = true
	row["done"] = true


## The trainer's attacks, all on the main bar: the equipped weapon's plain shot first (by the weapon's name), then
## each learned elemental attack through it (spell_db.gd). The slingshot lesson always teaches a slingshot shot.
func _weapon_options() -> Array:
	var id: String = "slingshot" if tutorial else GameState.weapons()[0]
	var w := ItemDB.weapon(id)
	var desc: String = {"slingshot": "Fire a stone at a foe or an exposed trainer.",
		"boomerang": "Sweep every foe on the side facing you; the boomerang comes back to your hand.",
		"bat": "Run up to a foe and swing: the hardest hit of the three."}.get(id, "")
	var basic := {"id": "weapon", "weapon": id, "icon": "attack", "label": ItemDB.item_name(id),
		"target": w.get("target", "enemy"), "desc": desc}
	var out := [basic]
	if tutorial or _practice == id or not GameState.trainer_mp_unlocked() or GameState.known_spells.is_empty():
		return out
	basic["right"] = "0 MP"
	basic["desc"] = desc + " Costs no MP."
	for sid in GameState.known_spells:
		var cost := SpellDB.mp_cost(sid)
		var warning := ""
		if not GameState.has_spell_stone(sid):
			warning = "Requires the %s." % ItemDB.spell_stone_name(sid)
		elif GameState.trainer_mp < cost:
			warning = "Not enough MP: it costs %d and you have %d." % [cost, GameState.trainer_mp]
		out.append({"id": "weapon", "weapon": id, "spell": sid, "el": SpellDB.element(sid), "icon": SpellDB.element(sid),
			"label": SpellDB.attack_name(sid, id), "right": "%d MP" % cost, "cost": cost, "target": w.get("target", "enemy"), "disabled": warning != "",
			"desc": warning if warning != ""
				else "%s %s Costs %d MP (you have %d)." % [desc, String(SpellDB.get_spell(sid).get("desc", "")), cost, GameState.trainer_mp]})
	return out


## Moves available from the current ring side, including neutral moves.
func _move_options(b) -> Array:
	var out := []
	var s := _st(b)
	var el := _fight_el(b)
	for mv in _usable_moves(b):
		var m := MoveDB.get_move(mv)
		var cd: int = s["cd"].get(mv, 0)
		var cost := MoveDB.mp_cost(mv)
		var right: String = String(m["el"]).to_upper()
		if m.has("power"):
			right += "  %d" % m["power"]
		if cost > 0:
			right += "   MP %d" % cost
		var desc := MoveDB.summary(mv)
		var off: bool = cd > 0 or b.mp < cost
		# (note: the move window's warning line)
		var note := ""
		if cd > 0:
			desc = "Recharging for %d more turn(s).\n" % cd + desc
			note = "Recharging: ready again in %d turn%s." % [cd, "" if cd == 1 else "s"]
			right = "wait %d" % cd
		elif b.mp < cost:
			desc = "Not enough MP! (%d of %d) Heal at a Beast Center or use a Spirit Drop.\n" % [b.mp, cost] + desc
			note = "Not enough MP (%d of %d). Heal at a Beast Center or use a Spirit Drop." % [b.mp, cost]
		elif cost > 0:
			desc = "Costs %d MP (%s has %d).\n" % [cost, b.nickname, b.mp] + desc
		if tutorial:
			var want_b := _tut_beast()
			if want_b != "Attack" or mv != _tut_move(b):
				off = true
				desc = "%s: \"%s\"" % [_tut_who(), "Defend this round!" if want_b == "Defend" else "Use %s for now. You'll try the others soon!" % MoveDB.get_move(_tut_move(b))["name"]]
				note = desc
		out.append({"id": "move", "move": mv, "icon": ActionIcons.for_move(mv), "label": String(m["name"]), "right": right, "desc": desc, "note": note, "target": m["target"], "disabled": off})
	# plain attacks first, then elemental attacks, then support moves (stable within each group)
	var rank := func(o: Dictionary) -> int:
		var mm := MoveDB.get_move(String(o["move"]))
		return (0 if String(mm["el"]) == "neutral" else 1) if String(mm["kind"]) == "attack" else 2
	var sorted := []
	for r in 3:
		sorted.append_array(out.filter(func(o): return rank.call(o) == r))
	out = sorted
	if el == "neutral" and not b.ghost:
		var plain := "%s can't use %s moves from the %s side: plain moves only." % [b.nickname, b.element_text(), Ring.side_element(ally_side).capitalize()]
		out[0]["desc"] = plain + "\n" + String(out[0]["desc"])
		if String(out[0].get("note", "")) == "":
			out[0]["note"] = plain
	return out


## Top-level beast actions: every move on the main bar (plain attacks, elemental attacks, support moves), then
## Defend and Move.
func _beast_options(b) -> Array:
	var out := _move_options(b)
	var d := {"id": "defend", "label": "Defend", "icon": "defend", "target": "none", "right": "half damage",
		"desc": "Brace for impact: %s takes half damage until your side's next turn." % b.nickname}
	if tutorial and _tut_beast() != "Defend":
		d["disabled"] = true
		d["note"] = "%s: \"Not now! Attack this round.\"" % _tut_who()
		d["desc"] = String(d["note"])
	out.append(d)
	# Move: to another slot of the ring (see _shift_spots), in place of its move this round
	var spots := _shift_spots(b)
	var mv_desc := "%s steps over to another slot of your ring (▲ ▼ to choose it): the side it moves to faces the foe. It uses up its turn." % b.nickname
	if spots.is_empty():
		mv_desc = ("%s guards you from the middle of the side: if it left, you'd be open to attack." % b.nickname) if _slot_of(ally_ring, b) == ally_side * 2 \
			else "There's no open slot %s can move to without leaving you open to attack." % b.nickname
	if tutorial:
		mv_desc = "%s: \"Not in a lesson! Attack this round.\"" % _tut_who()
	out.append({"id": "shift", "label": "Move", "icon": "move", "target": "slot", "right": "uses its turn", "desc": mv_desc, "disabled": spots.is_empty() or tutorial,
		"none_hint": "Only one beast can move each round."})
	if _practice == "team" or _practice == "move":
		# on rails: attacks only while practising choosing for each beast; Move only while practising it
		for o in out:
			var ok: bool = (o["id"] in ["attack", "move"]) if _practice == "team" else (o["id"] == "shift")
			if not ok and not o.get("disabled", false):
				o["disabled"] = true
				o["note"] = "%s: \"Not in this practice! %s\"" % [GameState.codex_name(), _practice_hint()]
				o["desc"] = String(o["note"])
	return out


## True if the beast in the middle of a ring's side is standing.
func _middle_standing(r: Dictionary, side: int) -> bool:
	var m = r.get(posmod(side, 4) * 2, null)
	return m != null and m.hp > 0


## Where a beast on the side facing the other trainer can Move to (`team`: "ally" for yours, "foe" for theirs): any
## other slot it can stand on that's empty, or holds a fainted beast that can stand on the slot it leaves (they trade
## places), as long as that doesn't leave the side then facing the foe (see _shift_side) without a beast standing in
## its middle when it had one: so the beast guarding its trainer can't just walk off, but a corner beast can step into
## a fallen one's place. In ring order from its own slot, as ▲ ▼ go through them.
func _shift_spots(b, team := "ally") -> Array:
	var r: Dictionary = ally_ring if team == "ally" else foe_ring
	var s := _slot_of(r, b)
	if s < 0 or b.hp <= 0 or not (ally_slots if team == "ally" else foe_slots).has(b):
		return []
	var covered := _middle_standing(r, ally_side if team == "ally" else foe_side)
	var out := []
	for i in range(1, Ring.SLOTS):
		var k := posmod(s + i, Ring.SLOTS)
		if not Ring.can_hold(b, k):
			continue
		var o = r.get(k, null)
		if o != null and (o.hp > 0 or not Ring.can_hold(o, s)):
			continue
		var after := _ring_after(r, b, k)
		if covered and not _middle_standing(after, _shift_side(after, k, b, team)):
			continue
		out.append(k)
	return out


## A ring as it would be once `b` moved to slot k (trading places with whoever is there).
func _ring_after(r: Dictionary, b, k: int) -> Dictionary:
	var s := _slot_of(r, b)
	var after := r.duplicate()
	var o = r.get(k, null)
	after[k] = b
	if o != null:
		after[s] = o
	else:
		after.erase(s)
	return after


## The side that faces the other trainer once a beast has moved to slot k (the ring as it is then): k's side; for a
## corner, of its two sides the one facing them already, else the one with a beast standing in its middle, else the
## one of the beast's own element.
func _shift_side(r: Dictionary, k: int, b, team := "ally") -> int:
	if not Ring.is_corner(k):
		return k / 2
	var a := k / 2
	var c := (a + 1) % 4
	var now := ally_side if team == "ally" else foe_side
	if now == a or now == c:
		return now
	var sa := _middle_standing(r, a)
	var sc := _middle_standing(r, c)
	if sa != sc:
		return a if sa else c
	return c if Ring.side_element(c) in b.elements() else a


## A beast's Move: it steps over to slot k (trading places with a fainted beast there), and the side it moved to turns
## to face the other trainer. Checked again now, as the ring may have changed since it was chosen.
func _do_shift(b, k: int) -> void:
	var team := _team(b)
	var r: Dictionary = ally_ring if team == "ally" else foe_ring
	var s := _slot_of(r, b)
	var who: String = b.nickname if team == "ally" else "%s's %s" % [trainer.get("name", "The trainer"), b.nickname]
	if not k in _shift_spots(b, team):
		if b.hp > 0 and _active(b):
			await msg("%s couldn't move to the %s." % [who, Ring.slot_name(k)], 0.7)
		return
	var o = r.get(k, null)
	r.erase(s)
	r[k] = b
	if o != null:
		r[s] = o
	if team == "ally":
		b.slot = k
		if o != null:
			o.slot = s
	await msg("%s moves over to the %s!" % [who, Ring.slot_name(k)], 0.5)
	Sfx.play("step_grass")
	var tw := create_tween()
	for pair in [[b, k], [o, s]]:
		if pair[0] != null and nodes.has(pair[0]):
			var n: Node3D = nodes[pair[0]]
			var p := _slot_pos(team, int(pair[1]))
			_walk_to(pair[0], p)
			tw.parallel().tween_property(n, "position", Vector3(p.x, n.position.y, p.z), 0.45).set_trans(Tween.TRANS_SINE)
	await tw.finished
	for who2 in [b, o]:
		if who2 != null:
			_walk_to(who2, null)
	var side := _shift_side(r, k, b, team)
	if side != (ally_side if team == "ally" else foe_side):
		await _turn_ring(team, side)
		if team == "ally":
			await msg("Your %s side faces the foe now." % Ring.side_element(side).capitalize(), 0.7)
		else:
			await msg("%s's %s side faces you now." % [trainer.get("name", "The trainer"), Ring.side_element(side).capitalize()], 0.7)
	else:
		_place_ring(team)
		_sync_slots()
		_refresh()
	await _check_exposed()


## A beast's rig walking over to `to` (a Move), turned the way it goes; to = null: it stops, facing the foe again.
## (A fainted one is slid along lying down.)
func _walk_to(b, to) -> void:
	var rig := _rig(b)
	if rig == null or _st(b)["down"]:
		return
	var n: Node3D = nodes[b]
	var yaw := 0.0
	if to != null:
		var d: Vector3 = n.basis.inverse() * ((to as Vector3) - n.position)
		yaw = atan2(-d.z, d.x)
	rig.state = "idle" if to == null else "walk"
	rig.pace = 1.6
	var tw := create_tween()
	tw.tween_property(n.get_node("Model"), "rotation:y", yaw, 0.15)


func _panel_info() -> Dictionary:
	var up := Ring.next_side(ally_ring, ally_side, -1)
	var down := Ring.next_side(ally_ring, ally_side, 1)
	var turnable: bool = not tutorial and _practice == ""
	return {"up": Ring.side_element(up).capitalize() if up != ally_side and turnable else "",
		"down": Ring.side_element(down).capitalize() if down != ally_side and turnable else "",
		"prompt": "What will you do, %s?" % GameState.player_name, "lesson": tutorial, "rotation_lesson": rotation_lesson}


## The Codex chimes in the first time something new comes up (codex.gd chime; nothing before you have it). Older
## journeys get the same explanations at their first chance.
func _new_battle_lessons() -> void:
	if not Codex.has_codex():
		return
	await Codex.veteran()
	# (AUTO is told in a battle after the one that taught choosing for each beast)
	var knew_team := GameState.flag("codex_seen_team")
	if not wild:
		await Codex.chime("guard")
	if (not wild and foes.size() > 1) or _alive(ally_slots).size() > 1:
		await _codex_lesson("team")
	if GameState.trainer_mp_unlocked():
		await Codex.chime("spells")
	if _alive(foe_slots).size() > 1:
		await Codex.chime("retarget")
	if _all_active().any(func(b): return not b.passives.is_empty() or not b.equip.is_empty()):
		await Codex.chime("passives")
	# your middle beast is down while another of the side still stands: Move one in to guard you
	if not _middle_standing(ally_ring, ally_side) and Ring.side_alive(ally_ring, ally_side):
		await _codex_lesson("move")
	if GameState.has_flute():
		await _codex_lesson("flute")
	if not GameState.summons.is_empty() and not summoned:
		await _codex_lesson("summon")
	# a new weapon is taught (and practised) as the battle begins, rather than when it's first picked
	for w in ["boomerang", "bat"]:
		if GameState.weapons().has(w):
			await _codex_lesson(w)
	if knew_team and _alive(ally_slots).size() > 1 and not GameState.flag("codex_auto"):
		await Codex.chime("auto")
	if not GameState.flag("ring_rotation_taught") and GameState.party.size() > 3 and Ring.next_side(ally_ring, ally_side, 1) != ally_side:
		GameState.set_flag("codex_seen_ring", false)
		Codex.begin_lesson()
		if await Codex.chime("ring") and not Codex.skipped():
			# on rails: the command panel only lets you turn the ring until you have (command_panel.gd); the lesson
			# ends as you turn it (_command_round), or when skipped (_lesson_skipped)
			rotation_lesson = true
			await Codex.say(["[excited] Try it now, before choosing your beasts' moves! Press up past the top beast, or down past the bottom one."])
		if not rotation_lesson:
			Codex.end_lesson()


func _teach_option(option: Dictionary) -> void:
	if tutorial:
		return
	await Codex.chime_all(BattleTutorials.topics(option))


## A tap on the Codex in battle. While you choose, the command panel closes to ask it a question, then opens again.
## Otherwise (an action playing out, the victory, an egg's film) the battle holds at its next message or action and
## asks it then (_codex_gate): pausing the tree instead would freeze the films while the battle ran on behind them.
func _codex_tapped() -> bool:
	if _commanding and is_instance_valid(_panel_now) and not _panel_now.closed and UI.stack.back() == _panel_now:
		_panel_now.close({"kind": "codex", "focus": int(_panel_now.focus)})
		return true
	if not _codex_wanted:
		_codex_wanted = true
		Sfx.play("select")
		Codex.react("happy", 1.0)
	return true


## Asks the Codex now if it was tapped while nothing was being chosen (_codex_tapped).
func _codex_gate() -> void:
	if not _codex_wanted:
		return
	_codex_wanted = false
	await _codex_menu()


## Asking the Codex in battle: with its tips on it offers AUTO (it chooses your beasts' moves) before its topics.
## True if AUTO changed.
func _codex_menu() -> bool:
	if not Codex.auto_allowed() or tutorial or _practice != "":
		await Codex.ask()
		return false
	var was := _beasts_auto()
	var start := 0
	while true:
		var state := "Off"
		if _beasts_auto():
			state = "On, every battle" if _auto_battle == "" else "On, this battle"
		var i: int = await Codex.pick("How can I help?", ["AUTO: %s" % state, "Help with something"], {"start": start})
		if i < 0:
			break
		start = i
		if i == 1:
			await Codex.ask()
			continue
		var cur := 2
		if _beasts_auto():
			cur = 0 if _auto_battle == "" else 1
		var j: int = await Codex.pick("AUTO: I choose your beasts' moves. You choose your own.",
			["Every battle", "Just this battle", "Off", "What's AUTO?"], {"start": cur})
		match j:
			0:
				GameState.set_flag("codex_auto")
				_auto_battle = ""
			1:
				GameState.set_flag("codex_auto", false)
				_auto_battle = "on"
			2:
				GameState.set_flag("codex_auto", false)
				_auto_battle = ""
			3:
				GameState.set_flag("codex_seen_auto")
				await Codex.explain("auto")
				continue
			_:
				continue
		Sfx.play("confirm")
		var now := _beasts_auto()
		if now != was:
			UI.toast(("AUTO on: %s chooses your beasts' moves." % GameState.codex_name()) if now else "AUTO off: you choose your beasts' moves.", "notice")
		break
	return _beasts_auto() != was


## The command rows again after AUTO changed: your own choice stays, the beasts' are filled in or cleared.
func _rows_after_auto(rows: Array) -> Array:
	var out := _panel_rows()
	for i in mini(CommandPanel.trainer_count(rows), CommandPanel.trainer_count(out)):
		out[i] = rows[i]
	return out


## Done all the Codex's lessons (codex.gd mastered)? Then once a battle, as you're about to choose, it fully heals
## each of your standing beasts at 10% HP or less: the user's 2026-11-15
## direction.
func _codex_heal() -> void:
	if _codex_healed or not Codex.mastered():
		return
	var red := []
	for b in ally_ring.values():
		if b != null and b.hp > 0 and b.hp_ratio() <= 0.1:
			red.append(b)
	if red.is_empty():
		return
	_codex_healed = true
	# (after any wipe out of a lesson's simulation, so it happens on the real stage)
	while _wipe != null and _wipe.visible:
		await get_tree().process_frame
	var names :=" and ".join(red.map(func(x): return x.nickname))
	Codex.react("worried", 1.5)
	await Codex.say(["[worried] Hang in there, %s! You've done all my lessons, so let me patch you up. Just this once!" % names])
	for b in red:
		var before: int = b.hp
		b.hp = b.max_hp()
		Sfx.play("heal")
		_float_text(b, "+%d" % (b.hp - before), Color("#70ff90"))
		_refresh()
		await msg("The Codex restored %s's HP!" % b.nickname, 0.6)
	Codex.react("happy", 2.0)


## A Codex lesson about an action (on rails, the user's 2026-11-15 direction): it explains it, then you practise it
## for one turn in its simulation (_codex_practice), before the real round. Skipping it skips both.
func _codex_lesson(id: String) -> void:
	Codex.begin_lesson()
	if await Codex.chime(id) and not Codex.skipped():
		await _codex_practice(id)
	Codex.end_lesson()


## What this practice wants, for the words on its locked choices.
func _practice_hint() -> String:
	match _practice:
		"team":
			return "Watch, then pick a move for each beast."
		"move":
			return "Watch, then Move %s." % (_practice_mover.nickname if _practice_mover != null else "your beast")
		"flute":
			return "Try your Flute."
		"summon":
			return "Try Summon."
	return "Pick %s beside your trainer." % ItemDB.item_name(_practice)


## Whether a trainer's choice is open in the practice running now.
func _practice_trainer_ok(o: Dictionary) -> bool:
	var id := String(o.get("id", ""))
	if id == "codex":
		return true
	match _practice:
		"team", "move":
			return id == "watch"
		"flute", "summon":
			return id == _practice
		"boomerang", "bat":
			return id == "weapon" and String(o.get("weapon", "")) == _practice
	return false


## One practice turn of `id` in the Codex's simulation: the menu is on rails (only the taught choice; beasts it doesn't
## need sit it out), it plays out showing every hit while nobody loses HP, and then everything is put back as it was
## (HP, MP, shields, ring slots, the flute and summon used this battle) for the real round.
func _codex_practice(id: String) -> void:
	if UI.auto or cfg.get("autoplay", false) or not PRACTICE_SAY.has(id):
		return
	_practice_mover = null
	if id == "move":
		for b in _alive(ally_slots):
			if _active(b) and not _shift_spots(b).is_empty():
				_practice_mover = b
				break
		if _practice_mover == null:
			return
	# a choice that can't be made right now (a summon with no shield left...) can't be practised
	_practice = id
	var open := false
	for o in _panel_rows()[0]["options"]:
		if String(o.get("id", "")) != "codex" and _practice_trainer_ok(o) and not o.get("disabled", false):
			open = true
	if not open:
		_practice = ""
		return
	var snap := _practice_snapshot()
	await Codex.say([String(PRACTICE_SAY[id]).replace("{beast}", _practice_mover.nickname if _practice_mover != null else "")])
	if not Codex.skipped():
		var acts := await _command_phase()
		if not Codex.skipped() and result == "":
			await _resolve(acts)
	_practice_restore(snap)
	_practice = ""
	_practice_mover = null
	if not Codex.skipped():
		await Codex.say(["[proud] That's the way! Now let's do it for real."])


func _practice_snapshot() -> Dictionary:
	var beasts := {}
	for b in st:
		beasts[b] = {"hp": b.hp, "mp": b.mp, "status": b.status, "slot": b.slot, "st": (st[b] as Dictionary).duplicate(true)}
	return {"beasts": beasts, "shield": GameState.shield, "trainer_mp": GameState.trainer_mp, "foe_shield": foe_shield, "summoned": summoned,
		"grand_ready": grand_ready,
		"flute_used": flute_used, "ally_ring": ally_ring.duplicate(), "foe_ring": foe_ring.duplicate(),
		"ally_slots": ally_slots.duplicate(), "foe_slots": foe_slots.duplicate(), "result": result}


func _practice_restore(snap: Dictionary) -> void:
	_end_defend("ally")
	_end_defend("foe")
	var beasts: Dictionary = snap["beasts"]
	for b in beasts:
		var v: Dictionary = beasts[b]
		b.hp = v["hp"]
		b.mp = v["mp"]
		b.status = v["status"]
		b.slot = v["slot"]
		st[b] = v["st"]
	GameState.shield = snap["shield"]
	GameState.trainer_mp = int(snap.get("trainer_mp", GameState.trainer_mp))
	foe_shield = snap["foe_shield"]
	summoned = snap["summoned"]
	grand_ready = snap["grand_ready"]
	flute_used = snap["flute_used"]
	ally_ring = snap["ally_ring"]
	foe_ring = snap["foe_ring"]
	ally_slots = snap["ally_slots"]
	foe_slots = snap["foe_slots"]
	result = snap["result"]
	_place_ring("ally")
	_place_ring("foe")
	_update_shield()
	_select_hud_actor(null)
	_set_acting(null)
	_refresh()


## The Codex's face follows the fight (codex.gd react): worried when one of yours takes a hard, critical or extra
## effective hit, excited at your critical hit on a foe, happy at an extra effective one, curious when a foe resists.
func _codex_react_hit(t, dmg: int, r: Dictionary) -> void:
	if not _st(t).has("side"):
		return
	if _team(t) == "ally":
		if r["crit"] or r["eff"] > 1.0 or dmg >= int(t.max_hp() * 0.35):
			Codex.react("worried", 2.0)
	elif r["crit"]:
		Codex.react("excited", 2.0)
	elif r["eff"] > 1.0:
		Codex.react("happy", 2.0)
	elif r["eff"] < 1.0:
		Codex.react("curious", 2.0)


## While the Codex runs a lesson the stage turns into its simulation (sim_look.gd): black and green, every polygon's
## edges in green lines; the fighters, the target arrow and shields keep their look. Nothing fights while it's up: a
## lesson runs before any move is chosen, and practice harms nobody.
## The stage goes in and out of the simulation through a quick pixelation (_sim_wipe): the swap happens at its peak.
## (_sim is set at once, so the battle knows the lesson's state straight away; the look itself follows the wipe.)
func _set_sim(on: bool) -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(_moss_sparkles):
		_moss_sparkles.visible = not on
	_sim_gen += 1
	var gen := _sim_gen
	var old = _sim
	var neu = SimLook.new() if on else null
	_sim = neu
	if old == null and neu == null:
		return
	if on:
		# the simulation's own music, Bit Quest (Sfx.TRACKS "codex")
		Sfx.music("codex")
	var swap := func() -> void:
		if old != null:
			old.restore()
		if gen != _sim_gen:
			# (another change came along before this one's swap: that one decides)
			return
		if neu != null:
			var keep: Array = nodes.values() + [player_rig, rival_rig, aim_mesh, shield_bubble, rival_bubble, cam, _front_vp]
			for team in _shield_orbs:
				keep.append_array(_shield_orbs[team])
			neu.apply(self, keep, stage_env)
		else:
			# back to the battle's own music
			_battle_music()
	_sim_wipe(swap, on)


## The wipe into (or out of) the simulation: the 3D view breaks into growing blocks tinted green, `mid` swaps the
## look at the peak, and the blocks shrink away again (about half a second; the interface above stays sharp).
func _sim_wipe(mid: Callable, into: bool) -> void:
	if UI.auto or cfg.get("autoplay", false):
		mid.call()
		return
	if _wipe == null:
		var layer := CanvasLayer.new()
		# under the interface's layers, over the 3D view: it reads (and pixelates) only the stage
		layer.layer = -1
		add_child(layer)
		var rect := ColorRect.new()
		rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sh := Shader.new()
		sh.code = SIM_WIPE_SHADER
		var mat := ShaderMaterial.new()
		mat.shader = sh
		rect.material = mat
		layer.add_child(rect)
		_wipe = rect
	_wipe.visible = true
	var mat: ShaderMaterial = _wipe.material
	if _wipe_tween != null and _wipe_tween.is_valid():
		_wipe_tween.kill()
	# a wipe cut short still makes its swap (or a stage left in the simulation would never come back)
	_run_wipe_mid()
	_wipe_mid = mid
	mat.set_shader_parameter("amount", 0.0)
	if into:
		_codex_tone(true)
	_wipe_tween = create_tween()
	_wipe_tween.tween_method(func(v: float) -> void: mat.set_shader_parameter("amount", v), 0.0, 1.0, 0.26).set_ease(Tween.EASE_IN)
	_wipe_tween.tween_callback(_run_wipe_mid)
	_wipe_tween.tween_method(func(v: float) -> void: mat.set_shader_parameter("amount", v), 1.0, 0.0, 0.3).set_ease(Tween.EASE_OUT)
	_wipe_tween.tween_callback(func() -> void: _wipe.visible = false)
	if not into:
		_codex_tone(false)


func _run_wipe_mid() -> void:
	if _wipe_mid.is_valid():
		var m := _wipe_mid
		_wipe_mid = Callable()
		m.call()


## A little rising (into the simulation) or falling (out of it) blip under the wipe.
func _codex_tone(up: bool) -> void:
	var notes := [880.0, 1320.0, 1760.0] if up else [1760.0, 1320.0, 880.0]
	for i in notes.size():
		get_tree().create_timer(0.07 * i).timeout.connect(func() -> void: Sfx.tone(float(notes[i]), 0.06, "square", -24.0))


## A Codex lesson was skipped (Hold B): any practice ends, and a ring-turning lesson lets the panel go back to normal.
func _lesson_skipped() -> void:
	if rotation_lesson:
		rotation_lesson = false
		GameState.set_flag("ring_rotation_taught")
		if is_instance_valid(_panel_now) and not _panel_now.closed:
			_panel_now.info["rotation_lesson"] = false
			_caption("")
		Codex.end_lesson()
	if _practice != "" and is_instance_valid(_panel_now) and not _panel_now.closed:
		_panel_now.close({"kind": "practice_skip", "focus": int(_panel_now.focus)})


## Who a row's option can be aimed at: [{label, ref}]. An open rival
## trainer is a target too.
func _row_targets(row: Dictionary, opt: Dictionary) -> Array:
	var out := []
	match String(opt.get("target", "none")):
		"enemy":
			for b in _alive(foe_slots):
				out.append({"label": b.nickname, "ref": b})
			if _side_open("foe"):
				out.append({"label": String(trainer.get("name", "the trainer")), "ref": "foe_trainer"})
			# start on the foe facing this beast's own row
			var mine = row.get("beast", null)
			var i := ally_slots.find(mine)
			if i >= 0 and foe_slots[i] != null and foe_slots[i].hp > 0:
				row["target_sel"] = _alive(foe_slots).find(foe_slots[i])
		"ally":
			for b in _alive(ally_slots):
				out.append({"label": b.nickname, "ref": b})
		"ally_ko":
			for b in GameState.party.filter(func(x): return x.hp <= 0 and x.slot >= 0):
				out.append({"label": b.nickname, "ref": b})
		"enemies":
			for b in _alive(foe_slots):
				out.append({"label": b.nickname, "ref": b})
		"allies":
			for b in _alive(ally_slots):
				out.append({"label": b.nickname, "ref": b})
		"slot":
			# the slots it can Move to (one beast moves each round)
			for r2 in _rows_now:
				if r2 != row and r2.get("kind", "") == "beast" and r2.get("done", false) and String(r2["options"][int(r2.get("sel", 0))].get("id", "")) == "shift":
					return []
			for k in _shift_spots(row.get("beast", null)):
				var o = ally_ring.get(k, null)
				out.append({"label": Ring.slot_name(k), "ref": k,
					"note": "Empty" if o == null else "%s (down) trades places" % o.nickname})
	if tutorial and out.size() > 1 and String(opt.get("target", "")) in ["enemy", "ally", "ally_ko"]:
		# a lesson aims at one: the trainer when that's the lesson, else the teacher's first beast (or your first one)
		var want := 0
		for j in out.size():
			if typeof(out[j]["ref"]) == TYPE_STRING and _tut_round().get("target", "") == "trainer":
				want = j
		out = [out[want]]
		row["target_sel"] = 0
	return out


func _slot_of(r: Dictionary, b) -> int:
	for k in r:
		if r[k] == b:
			return int(k)
	return -1


## Your side's actions from the panel's rows: on your side's turn, your own actions go first, in the order chosen
## ("seq": battle_actions.gd _resolve).
func _acts_from_rows(rows: Array) -> Array:
	var acts := []
	var n := CommandPanel.trainer_count(rows)
	var watched := false
	for i in n:
		var r0: Dictionary = rows[i]
		# (a single action counts even unconfirmed; past that only what was chosen, and after Watch only what has
		# already happened)
		if n > 1 and (not r0.get("done", false) or (watched and not r0.get("locked", false))):
			continue
		watched = watched or CommandPanel.watches(r0)
		var act := _trainer_act(r0)
		if n > 1:
			act["seq"] = i
		acts.append(act)
	for i in range(n, rows.size()):
		var r: Dictionary = rows[i]
		if not r.get("done", false) or r.get("status", "") != "" or r.get("beast", null) == null:
			continue
		var b = r["beast"]
		if r.has("act"):
			# (AUTO's choice, untouched)
			acts.append(r["act"])
			continue
		var o2: Dictionary = r["options"][int(r["sel"])]
		if o2["id"] == "defend":
			acts.append({"type": "defend", "actor": b, "prio": 7})
		elif o2["id"] == "shift":
			# last of your side's turn, so the others' moves land before the ring turns
			acts.append({"type": "shift", "actor": b, "slot": int(_row_ref(r)), "prio": -9})
		else:
			var mv: String = o2["move"]
			var ref = "trainer" if tutorial and _tut_round().get("target", "") == "trainer" else _row_ref(r)
			acts.append({"type": "move", "actor": b, "move": mv, "target": ref, "prio": int(MoveDB.get_move(mv).get("prio", 0))})
	return acts


func _trainer_act(row: Dictionary) -> Dictionary:
	if row.has("act"):
		return row["act"]
	var o: Dictionary = row["options"][int(row["sel"])]
	if o["id"] == "weapon":
		return {"type": "weapon", "weapon": String(o["weapon"]), "spell": String(o.get("spell", "")), "target": _row_ref(row), "prio": 9}
	return {"type": "none"}


func _row_ref(r: Dictionary):
	var ts: Array = r.get("targets", [])
	if ts.is_empty():
		return null
	var ref = ts[clampi(int(r.get("target_sel", 0)), 0, ts.size() - 1)]["ref"]
	return "trainer" if typeof(ref) == TYPE_STRING and ref == "foe_trainer" else ref


## Test runs and simulated battles: you play like the AI does (a lesson by its plan).
func _auto_commands() -> Array:
	var acts := []
	if not Ring.side_alive(ally_ring, ally_side) or (_side_open("ally") and not tutorial):
		var ns := -1
		for side in 4:
			var mid = ally_ring.get(side * 2, null)
			if mid != null and mid.hp > 0:
				ns = side
				break
		if ns < 0:
			ns = Ring.best_side(ally_ring)
		if ns >= 0 and ns != ally_side:
			await _turn_ring("ally", ns)
	if tutorial:
		var b0 = _alive(ally_slots)[0] if not _alive(ally_slots).is_empty() else null
		var f0 = _alive(foe_slots)[0] if not _alive(foe_slots).is_empty() else null
		match _tut_you():
			"Slingshot":
				acts.append({"type": "weapon", "weapon": "slingshot", "target": f0, "prio": 9})
			"Items":
				if GameState.item_count("minor_potion") == 0:
					GameState.receive_item("minor_potion")
				if b0 != null:
					acts.append({"type": "item", "item": "minor_potion", "target": b0, "prio": 9})
			"Summon":
				acts.append(await _summon_flow())
			"Flute":
				acts.append({"type": "player_song", "song": String(_tut_round().get("song", "weaken")), "acc": 0.75, "prio": 9})
		# every beast on the side facing the foe (in most lessons, just yours)
		for b in _alive(ally_slots):
			if _tut_beast() == "Defend":
				acts.append({"type": "defend", "actor": b, "prio": 7})
			else:
				acts.append({"type": "move", "actor": b, "move": _tut_move(b), "target": "trainer" if _tut_round().get("target", "") == "trainer" else f0, "prio": 0})
		UI.auto_log.append("[menu] lesson %s round %d -> %s, %s" % [lesson_id, round_no, _tut_you(), _tut_beast()])
		return acts
	for b in _alive(ally_slots):
		acts.append(_ai_choose(b))
	acts.append_array(_auto_trainer_actions())
	return acts


## Your actions when the game plays for you: as many as you get this turn, no two the same.
func _auto_trainer_actions() -> Array:
	var count := _trainer_action_count()
	var out := []
	var foes_alive := _alive(foe_slots)
	if guardian_b != null and guardian_b.hp > 0 and guardian_b.hp_ratio() <= GUARDIAN_CAPTURE_HP and GameState.knows_song(_guardian_song()):
		# (alone: another blow could fell the guardian before the song wins it over)
		return [{"type": "guardian_song", "acc": float(cfg.get("auto_song_acc", 0.85)), "prio": 9}]
	if cfg.get("auto_summon", "") != "" and not summoned and GameState.shield > 0 and not foes_alive.is_empty():
		summoned = true
		GameState.shield -= 1
		_update_shield()
		out.append({"type": "summon", "el": String(cfg["auto_summon"]), "acc": 0.9, "prio": 9 if count > 1 else 11})
	if out.size() < count and round_no == 1 and GameState.knows_song("weaken") and not foes_alive.is_empty():
		out.append({"type": "player_song", "song": "weaken", "acc": 0.75, "prio": 9})
	if out.size() < count and _side_open("ally") and GameState.item_count("revival_seed") > 0:
		var kos := GameState.party.filter(func(x): return x.hp <= 0 and x.slot >= 0)
		if not kos.is_empty():
			out.append({"type": "item", "item": "revival_seed", "target": kos[0], "prio": 9})
	# then attacks: the plain shot, and each elemental attack the MP still pays for
	# (test runs pick a weapon with --weapon; else the hardest hitter you own)
	var weapon: String = cfg.get("auto_weapon", GameState.weapons().back())
	var target = "trainer" if _side_open("foe") else null
	if target == null and not foes_alive.is_empty():
		foes_alive.sort_custom(func(x, y): return x.hp_ratio() < y.hp_ratio())
		target = foes_alive[0]
	if target != null:
		var spells := [""]
		if GameState.trainer_mp_unlocked():
			spells.append_array(GameState.known_spells)
		var mp := int(GameState.trainer_mp)
		for sid: String in spells:
			if out.size() >= count:
				break
			var act := {"type": "weapon", "weapon": weapon, "target": target, "prio": 9}
			if sid != "":
				if not GameState.has_spell_stone(sid) or SpellDB.mp_cost(sid) > mp:
					continue
				mp -= SpellDB.mp_cost(sid)
				act["spell"] = sid
			out.append(act)
	if count > 1:
		for i in out.size():
			out[i]["seq"] = i
	return out


## `el`: the element of what is being aimed (an elemental bomb), for the targets' weak / resist marks.
func _choose_target(list: Array, title: String, el := ""):
	if list.is_empty():
		return null
	if list.size() == 1 and (title == "Target" or tutorial):
		return list[0]
	var targets := []
	for t in list:
		targets.append({"label": GameState.player_name if typeof(t) == TYPE_STRING else t.nickname, "ref": t})
	var row := {"kind": "trainer", "options": [{"label": title}], "targets": targets, "target_sel": 0}
	var panel := CommandPanel.new()
	panel.setup([row], {"target_only": true}, 0, Callable(), {
		"render": func(_rows, _focus, _picking):
			_aim_option = {"el": el} if el != "" else {}
			_show_targets(targets, int(row.get("target_sel", 0))),
		"hint": _caption, "info": _command_info, "stage": self, "floating": floating})
	panel.picking = true
	UI.push(panel)
	var choice: Dictionary = await panel.done
	_hide_targets()
	_show_option({}, {})
	_caption("")
	if choice.get("kind", "") != "go":
		return null
	return list[int(row.get("target_sel", 0))]


## Whether an action of yours that comes before row `at` can still wear a guardian down: an attack, a thrown item or a
## summon. Its song may then be chosen while it is still too strong, since the song is heard in its turn.
func _hit_queued_before(rows: Array, at: int) -> bool:
	for i in mini(at, rows.size()):
		var r: Dictionary = rows[i]
		if not r.get("done", false):
			continue
		var act := _trainer_act(r)
		match String(act.get("type", "")):
			"weapon", "slingshot", "summon":
				return true
			"item":
				if _item_target_kind(ItemDB.get_item(act["item"])) in ["enemy", "enemies"]:
					return true
	return false


## Choosing Flute on row `at` of `rows`: pick a song and play it. Returns the row's action, or {} if you backed out:
## {"type": "flute"} for a song heard at once (one action a turn), else the song's own action, heard in its turn.
func _flute_flow(rows: Array = [], at := 0) -> Dictionary:
	if flute_used:
		await msg("You've already played your flute this turn.")
		return {}
	if GameState.songs.is_empty():
		await msg("You don't know any songs yet!")
		return {}
	var ids := []
	var items := []
	for sid in SongDB.ordered(GameState.songs):
		if not GameState.knows_song(sid):
			continue
		var s := SongDB.get_song(sid)
		var why := ""
		var note := ""
		if s["kind"] == "summon":
			# only the guardian's own song, in its battle; the others are played with Summon
			if sid != _guardian_song():
				continue
			if guardian_b.hp_ratio() > GUARDIAN_CAPTURE_HP:
				if _hit_queued_before(rows, at):
					note = "Heard after your earlier actions: it needs %s below 60%% of its HP by then." % guardian_b.nickname
				else:
					why = "%s is still too strong to listen. Wear it down below 60%% of its HP first." % guardian_b.nickname
					if _trainer_action_count() > 1:
						why += " An attack chosen before the song lands first."
		if tutorial:
			# a lesson lists just the song it teaches
			if not ids.is_empty() or sid != String(_tut_round().get("song", "")):
				continue
			why = ""
		var stars := GameState.mastery_stars(sid)
		var lead := why if why != "" else note
		var desc := (lead + "\n" if lead != "" else "") + SongDB.describe(sid) + "\nMastery " + "★".repeat(stars) + "☆".repeat(5 - stars)
		ids.append(sid)
		items.append({"text": s["name"], "right": SongDB.tag(sid), "disabled": why != "", "desc": desc})
	var c: int = await UI.choose("Play which song?", items, {"anchor": "bottom_right", "width": 460, "margin": Vector2(20, 20), "cancel": not tutorial,
		"font_size": 28, "rows": 6})
	if c < 0:
		return {}
	var song: String = ids[c]
	var act: Dictionary
	if SongDB.is_summon(song):
		act = await _guardian_song_flow(song)
	else:
		act = await _effect_song_flow(song)
	_set_acting(null)
	return act


func _effect_song_flow(song: String) -> Dictionary:
	var s := SongDB.get_song(song)
	var target = null
	match s["target"]:
		"enemy":
			target = await _choose_target(_alive(foe_slots), "Target")
			if target == null:
				return {}
		"ally":
			target = await _choose_target(_alive(ally_slots), "Which ally?")
			if target == null:
				return {}
	flute_used = true
	_set_acting("trainer_self")
	await msg("You raise your flute and play %s..." % s["name"], 0.6)
	# battles play only the original melody; mastery (the longer song) is earned by practising the whole song
	var acc: float = float((await UI.flute_ex(song, "%s  —  faster and cleaner means a stronger effect" % SongDB.tag(song), {"lesson": tutorial, "base": true}))["acc"])
	_battle_music()
	if tutorial:
		acc = maxf(acc, 0.6)
	# with more than one action the song is heard in its turn, after the ones chosen before it (_resolve)
	if _trainer_action_count() > 1:
		return {"type": "player_song", "song": song, "acc": acc, "target": target, "prio": 9, "played": true}
	await _apply_song(song, acc, "ally", target)
	return {"type": "flute"}


## Who an effect song played by `side` reaches: all foes or all allies, or one (`target`, if it can hear it, else one
## at random).
func _song_targets(song: String, side: String, target) -> Array:
	var s := SongDB.get_song(song)
	var mine: Array = ally_slots if side == "ally" else foe_slots
	var theirs: Array = foe_slots if side == "ally" else ally_slots
	match s["target"]:
		"enemies":
			return _alive(theirs)
		"allies":
			return _alive(mine)
	var pool := _alive(theirs if s["target"] == "enemy" else mine)
	if target != null and pool.has(target):
		return [target]
	return [pool.pick_random()] if not pool.is_empty() else []


## Applies an effect song played by `side` ("ally" = you, "foe" = the rival trainer) with accuracy `acc`. The notes fly
## from the flute to whoever it reaches first (unless `shown`: they already have, as the rival played).
func _apply_song(song: String, acc: float, side: String, target, shown := false) -> void:
	var s := SongDB.get_song(song)
	var targets := _song_targets(song, side, target)
	if not shown:
		await _song_fx(PLAYER_POS if side == "ally" else RIVAL_POS, targets, side == "ally", acc < SongDB.FLAT_ACCURACY)
	if acc < SongDB.FLAT_ACCURACY:
		Sfx.play("fail")
		await msg("The melody falls flat... nothing happens.", 0.9)
		return
	var great := acc >= SongDB.GREAT_ACCURACY
	var mastery := GameState.mastery_stars(song) if side == "ally" else 2
	var power := (0.6 + acc) * (1.0 + 0.06 * mastery)
	if great:
		await msg("A stirring performance!", 0.6)
	if targets.is_empty():
		await msg("But nobody was there to hear it...", 0.7)
		return
	for t in targets:
		if result != "" or t.hp <= 0:
			continue
		if s.has("buff"):
			await _buff(t, _song_stages(s["buff"], great))
		if s.has("debuff"):
			await _buff(t, _song_stages(s["debuff"], great))
		if s.has("heal_pct"):
			if t.status == "haunt":
				await msg("%s is haunted and can't be healed!" % t.nickname, 0.6)
			else:
				var amt := maxi(1, int(t.max_hp() * float(s["heal_pct"]) * power))
				var before: int = t.hp
				t.hp = mini(t.max_hp(), t.hp + amt)
				if t.hp > before:
					Sfx.play("heal")
					_float_text(t, "+%d" % (t.hp - before), Color("#70ff90"))
					_refresh()
					await msg("%s recovered %d HP." % [t.nickname, t.hp - before], 0.55)
		if s.get("cure", false) and t.status != "" and acc >= 0.6:
			t.status = ""
			_refresh()
			await msg("%s's ailment melted away!" % t.nickname, 0.6)
		if s.has("status"):
			var chance := float(s["chance"]) * power + (0.1 if great else 0.0)
			if randf() < chance:
				await _inflict(t, s["status"], true)
			else:
				await msg("%s shook off the melody." % t.nickname, 0.5)


func _song_stages(changes: Dictionary, great: bool) -> Dictionary:
	var out := {}
	for k in changes:
		out[k] = int(changes[k]) * (2 if great else 1)
	return out


## Musical notes from a trainer's flute (the trainer standing at `from`) to whoever the song reaches: `to` holds beasts
## (or points in the world). The notes are shared out among them, each looping up and over in an arc of its own and
## landing with a twinkle; gold for your songs, violet for the rival's. A song that falls `flat` sends them out only to
## drop short and fade. Returns as the first notes land (the rest still on their way).
func _song_fx(from: Vector3, to: Array, mine: bool, flat := false) -> void:
	var col := Color("#ffe080") if mine else Color("#e0a0ff")
	var flute := from + Vector3(0, VPer.height() * 0.62, 0) + (FOE_CENTER - ALLY_CENTER).normalized() * (0.35 if mine else -0.35)
	var ends := []
	for x in to:
		if x is Vector3:
			ends.append(x)
		elif nodes.has(x):
			ends.append((nodes[x] as Node3D).position + Vector3(0, 0.75, 0))
	if ends.is_empty():
		# nobody to hear it: out over the field
		ends.append(flute.lerp(RIVAL_POS if mine else PLAYER_POS, 0.6) + Vector3(0, 0.6, 0))
	var count := clampi(ends.size() * 3, 6, 12)
	var fly := 0.85
	for i in count:
		var end: Vector3 = ends[i % ends.size()] + Vector3(randf_range(-0.25, 0.25), randf_range(-0.15, 0.3), randf_range(-0.2, 0.2))
		if flat:
			end = flute.lerp(end, 0.45) + Vector3(0, -0.9, 0)
		var dist := flute.distance_to(end)
		# each arc bows up, and a little to one side or the other
		var side := Vector3.UP.cross(end - flute).normalized() * randf_range(-0.9, 0.9)
		var peak := flute.lerp(end, 0.5) + Vector3(0, 0.6 + dist * 0.22, 0) + side
		var l := Label3D.new()
		l.font = UIKit.font_body()
		l.text = "♪" if i % 3 != 1 else "♫"
		l.font_size = 60
		l.outline_size = 8
		l.modulate = col
		l.pixel_size = 0.011
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.position = flute
		l.scale = Vector3.ONE * 0.5
		l.visible = false
		add_child(l)
		var tw := create_tween()
		tw.tween_interval(i * 0.07)
		tw.tween_callback(func() -> void: l.visible = true)
		tw.tween_method(func(t: float) -> void:
			var a := flute.lerp(peak, t)
			var b := peak.lerp(end, t)
			l.position = a.lerp(b, t)
			l.scale = Vector3.ONE * (0.5 + 0.6 * sin(PI * minf(t * 1.4, 1.0)) + 0.35 * t), 0.0, 1.0, fly).set_trans(Tween.TRANS_SINE)
		if flat:
			tw.tween_property(l, "modulate:a", 0.0, 0.25)
		else:
			# the twinkle as it lands
			tw.tween_property(l, "scale", Vector3.ONE * 1.6, 0.12)
			tw.parallel().tween_property(l, "modulate", Color(1, 1, 1, 0), 0.18)
		tw.tween_callback(l.queue_free)
	await get_tree().create_timer(fly + 0.1).timeout


## The rival trainer's flute: the song as you'd first learn it, the notes flying to `targets` as they play.
func _rival_melody(sid: String, targets: Array) -> void:
	_song_fx(RIVAL_POS, targets, false)
	var spb := clampf(60.0 / float(SongDB.get_song(sid)["bpm"]), 0.42, 0.7)
	for note in SongDB.melody(sid, 1):
		for btn in note:
			Sfx.flute_note(SongDB.note_freq(sid, int(btn)))
		await get_tree().create_timer(spb).timeout
	await get_tree().create_timer(0.3).timeout


func _rival_wants_song() -> bool:
	if wild or String(trainer.get("song", "")) == "" or rival_song_count >= 3:
		return false
	return round_no == 1 or randf() < 0.35


func _do_rival_song(a: Dictionary) -> void:
	var sid: String = a["song"]
	if _alive(foe_slots).is_empty():
		return
	rival_song_count += 1
	heard_songs[sid] = true
	var who: String = trainer.get("name", "The trainer")
	await msg("%s raises a flute and plays the %s!" % [who, SongDB.song_name(sid)], 0.7)
	# (who it reaches is settled first, so the notes go where the song does)
	var targets := _song_targets(sid, "foe", null)
	await _rival_melody(sid, targets)
	var skill := clampf(float(trainer.get("flute_skill", 0.8)) * randf_range(0.9, 1.1), 0.0, 1.0)
	await _apply_song(sid, skill, "foe", targets[0] if targets.size() == 1 else null, true)


## After a win: try to play back a song you heard the rival play. No mistakes allowed.
func _learn_heard_song(sid: String) -> void:
	var name := SongDB.song_name(sid)
	await msg("%s's melody is still ringing in your ears: the %s." % [trainer.get("name", "The trainer"), name], 1.2)
	if not GameState.has_flute():
		await msg("You'd love to play it back... but you don't have a flute yet. Maybe %s will play it again some day." % trainer.get("name", "they"), 1.6)
		return
	var c: int = await UI.choose("Try to play the %s back?" % name, [
		{"text": "Play it back", "desc": "No mistakes allowed: one wrong note and it slips away.\n" + SongDB.describe(sid)},
		{"text": "Let it go"}], {"anchor": "bottom_right", "width": 420, "cancel": false, "margin": Vector2(20, 20)})
	if c != 0:
		await msg("The melody fades from your memory...", 0.8)
		return
	var r: Dictionary = await UI.flute_ex(sid, "Play it back without a single mistake to learn it!", {"mode": "learn", "goal": {"no_mistakes": true}})
	if not r["cancelled"] and int(r["mistakes"]) == 0:
		GameState.learn_song(sid)
		Sfx.play("levelup")
		await msg("Note-perfect! You learned the %s!" % name, 1.2)
	else:
		Sfx.play("fail")
		var again := " Maybe %s will play it again sometime." % trainer.get("name", "they") if trainer.get("encore", false) else ""
		await msg("%d mistake%s... the melody slips away.%s" % [int(r["mistakes"]), "" if int(r["mistakes"]) == 1 else "s", again], 1.4)


func _note_effect(t) -> void:
	if not nodes.has(t):
		return
	var base: Vector3 = nodes[t].position
	for i in 6:
		var l := Label3D.new()
		l.font = UIKit.font_body()
		l.text = "♪" if i % 2 == 0 else "♫"
		l.font_size = 56
		l.outline_size = 8
		l.modulate = Color("#ffe080")
		l.pixel_size = 0.01
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = base + Vector3(cos(i * 1.05) * 0.9, 0.2, sin(i * 1.05) * 0.4)
		add_child(l)
		var tw := create_tween()
		tw.tween_property(l, "position", base + Vector3(cos(i * 1.05 + 2.0) * 0.3, 1.5, 0), 0.9)
		tw.parallel().tween_property(l, "modulate:a", 0.0, 0.9)
		tw.tween_callback(l.queue_free)
	await get_tree().create_timer(0.9).timeout


func _item_target_kind(it: Dictionary) -> String:
	if it.has("target"):
		return it["target"]
	if it.has("revive_pct"):
		return "ally_ko"
	return "ally"


func _choose_item() -> Dictionary:
	var ids := []
	var items := []
	var keys := GameState.inventory.keys()
	keys.sort_custom(func(a, b): return ItemDB.item_name(a) < ItemDB.item_name(b))
	if tutorial and GameState.item_count("minor_potion") == 0:
		GameState.receive_item("minor_potion")
		keys = GameState.inventory.keys()
	for id in keys:
		var it := ItemDB.get_item(id)
		if it.get("kind", "") != "use" or it.get("field_only", false):
			continue
		if tutorial and id != "minor_potion":
			continue
		ids.append(id)
		items.append({"text": it["name"], "right": "x%d" % GameState.item_count(id), "desc": it.get("desc", "")})
	if ids.is_empty():
		await msg("You have no usable items.", 0.8)
		return {}
	var c: int = await UI.choose("Items", items, {"anchor": "bottom_right", "width": 420, "margin": Vector2(20, 20), "cancel": not tutorial,
		"font_size": 28, "rows": 6})
	if c < 0:
		return {}
	var id: String = ids[c]
	var it2 := ItemDB.get_item(id)
	var kind := _item_target_kind(it2)
	var t = null
	match kind:
		"ally_ko":
			var kos := GameState.party.filter(func(x): return x.hp <= 0)
			if kos.is_empty():
				await msg("No one has fainted.", 0.8)
				return {}
			t = await _choose_target(kos, "Revive whom?")
		"ally":
			var pool: Array = _alive(ally_slots) if it2.has("buff") else GameState.alive_party()
			if tutorial:
				# the beast the teacher's just nipped
				pool = _alive(ally_slots).slice(0, 1)
			elif _hero_mp_target(it2):
				# MP recovery reaches you too, once you have MP (even at 0)
				pool = pool + ["trainer_self"]
			if pool.is_empty():
				await msg("There's no one to use it on.", 0.8)
				return {}
			t = await _choose_target(pool, "Use on whom?")
		"enemy":
			t = await _choose_target(_alive(foe_slots), "Target", String(it2.get("bomb", {}).get("el", "")))
		"allies":
			if _alive(ally_slots).is_empty() and not _hero_mp_target(it2):
				await msg("None of your beasts are standing.", 0.8)
				return {}
			t = "all"
		"enemies":
			t = "all"
	if t == null:
		return {}
	return {"type": "item", "item": id, "target": t, "prio": 5}


func _try_run() -> bool:
	var mine := 0.0
	var theirs := 0.0
	for b in _alive(ally_slots):
		mine += _eff_stat(b, "spd")
	for b in _alive(foe_slots):
		theirs += _eff_stat(b, "spd")
	var chance := clampf(0.55 + (mine - theirs) / maxf(1.0, mine + theirs), 0.3, 0.95)
	if _side_open("ally"):
		chance = 0.5
	_set_acting("trainer_self")
	if randf() < chance:
		Sfx.play("back")
		await msg("You got away safely!")
		_set_acting(null)
		return true
	await msg("Couldn't get away!")
	_set_acting(null)
	return false
