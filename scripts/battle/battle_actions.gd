extends "res://scripts/battle/battle_commands.gd"
## Part of battle.gd: the foe's choices, resolution and the trainer weapons.



# ================================================================ AI
## The foe's turn: a trainer may first turn its ring (to a side whose middle still stands, or now and then to a
## stronger side); then each of its active beasts picks a move.
func _ai_actions() -> Array:
	var out := []
	var mover = null
	if not wild and not tutorial:
		# a fallen middle beast: one of the corner beasts may step into its place instead of the ring turning
		var shift := _ai_shift()
		if not shift.is_empty():
			mover = shift["actor"]
			out.append(shift)
		else:
			var ns := _ai_pick_side()
			if ns != foe_side:
				await msg("%s turns their ring to the %s side!" % [trainer.get("name", "The trainer"), Ring.side_element(ns).capitalize()], 0.8)
				await _turn_ring("foe", ns)
	for b in foe_slots:
		if b != null and b.hp > 0 and b != mover:
			out.append(_tra_action(_ai_choose(b)))
	var song_now := _rival_wants_song()
	if song_now:
		out.append({"type": "rival_song", "song": String(trainer["song"]), "prio": 4})
	var weapon := _rival_weapon_action(song_now)
	if not weapon.is_empty():
		out.append(weapon)
	var claws := _rival_claws_action()
	if not claws.is_empty():
		out.append(claws)
	return out


## No name effects during a trainer's lesson or any Codex simulation/practice.
func _name_perks_enabled() -> bool:
	return not tutorial and _practice == "" and _sim == null and not rotation_lesson


## Regular beasts only: no boss encounters, GIANT encounters, guardians, legendaries or robots.
func _moss_regular(t) -> bool:
	return t != null and typeof(t) != TYPE_STRING and t.hp > 0 and _team(t) == "foe" \
		and not is_boss() and not bool(cfg.get("giant", false)) and t != guardian_b and RaceDB.in_line(t.race)


func _name_round() -> void:
	if GameState.player_name != "Moss" or _moss_ready or not _name_perks_enabled():
		return
	if _name_rng.randf() >= MOSS_CHANCE:
		return
	_moss_ready = true
	if is_instance_valid(player_rig):
		_moss_sparkles = NameSparkles.new()
		player_rig.add_child(_moss_sparkles)
	await msg("Sparkles gather around Moss!", 0.7, "trainer_self")


## Only attacks change: healing/support choices remain the beast's own. Equal-level foes are unaffected.
func _tra_action(action: Dictionary) -> Dictionary:
	if GameState.player_name != "Tra" or not _name_perks_enabled() or action.get("type", "") != "move":
		return action
	var b = action["actor"]
	if RaceDB.is_robot(b.race) or MoveDB.get_move(String(action["move"]))["kind"] != "attack":
		return action
	var strongest := 0
	for ally in GameState.party:
		if ally.hp > 0:
			strongest = maxi(strongest, ally.level)
	if strongest == 0 or b.level == strongest or (b.level < strongest and wild):
		return action
	if _name_rng.randf() >= TRA_CHANCE:
		return action
	if b.level > strongest:
		return {"type": "defend", "actor": b, "prio": 7, "tra_fear": true}
	var turned := action.duplicate()
	turned["own_trainer"] = true
	return turned


## The foe trainer's Move (see _shift_spots): when the beast in the middle of the side facing you is down (or gone), a
## beast on that side steps into a slot that covers the trainer again, if that keeps at least as many of their beasts
## fighting as turning the ring to a side whose middle beast stands would (_ai_pick_side). Last in their turn, like
## yours. {} for none.
func _ai_shift() -> Dictionary:
	if not _side_open("foe"):
		return {}
	var turn_to := _ai_pick_side()
	var there := 0
	if turn_to != foe_side and _middle_standing(foe_ring, turn_to):
		there = _alive(Ring.side_slots(turn_to).map(func(k): return foe_ring.get(k, null))).size()
	var best := {}
	var best_score := -1.0
	for b in _alive(foe_slots):
		for k in _shift_spots(b, "foe"):
			var after := _ring_after(foe_ring, b, k)
			var side := _shift_side(after, k, b, "foe")
			if not _middle_standing(after, side):
				continue
			var n := _alive(Ring.side_slots(side).map(func(q): return after.get(q, null))).size()
			var sc: float = float(n) + (0.5 if side == foe_side else 0.0) + b.hp_ratio() * 0.1
			if sc > best_score:
				best_score = sc
				best = {"type": "shift", "actor": b, "slot": k, "prio": -9}
	if best.is_empty() or best_score < float(there):
		return {}
	return best


func _ai_pick_side() -> int:
	var best := Ring.best_side(foe_ring)
	if best < 0:
		return foe_side
	if not Ring.side_alive(foe_ring, foe_side) or _side_open("foe"):
		# guard the trainer: a side whose middle beast still stands
		var pick := -1
		var score := -1.0
		for side in 4:
			var mid = foe_ring.get(side * 2, null)
			if mid == null or mid.hp <= 0:
				continue
			var sc := 0.0
			for k in Ring.side_slots(side):
				var b = foe_ring.get(k, null)
				if b != null and b.hp > 0:
					sc += 1.0 + b.hp_ratio()
			if sc > score:
				score = sc
				pick = side
		return pick if pick >= 0 else best
	if best != foe_side and randf() < 0.15:
		return best
	return foe_side


## `careful`: AUTO choosing for your beast (no wild-battle sloppiness).
func _ai_choose(b, careful := false) -> Dictionary:
	if tutorial:
		var enemies0 := _alive(_theirs(b))
		if enemies0.is_empty():
			return {"type": "none"}
		return {"type": "move", "actor": b, "move": _tut_move(b), "target": enemies0[0], "prio": 0}
	var s := _st(b)
	var moves: Array = _usable_moves(b).filter(func(mv): return int(s["cd"].get(mv, 0)) <= 0 and MoveDB.mp_cost(mv) <= b.mp)
	if moves.is_empty():
		moves = ["tackle"]
	var allies := _alive(_mine(b))
	var enemies := _alive(_theirs(b))
	if _team(b) == "foe" and not guests.is_empty():
		# a foe can go for the guests too: they can't be felled, but the hits still cost the escort
		enemies = enemies + _alive(guests)
	var other := "foe" if _team(b) == "ally" else "ally"
	var open := _side_open(other)
	if enemies.is_empty():
		if open:
			return {"type": "move", "actor": b, "move": _best_attack(b, moves), "target": "trainer", "prio": 0}
		return {"type": "none"}
	if not tutorial and not careful and b.hp_ratio() < 0.3 and randf() < 0.25:
		return {"type": "defend", "actor": b, "prio": 7}
	var plan: String = String(b.auto_plan) if careful else ""
	var best_mv: String = moves[0]
	var best_t = null
	var best_score := -1.0
	for mv in moves:
		var m := MoveDB.get_move(mv)
		var score := 0.0
		var target = null
		match m["kind"]:
			"attack":
				for e in enemies:
					var eff := Elements.multiplier(m["el"], _guard_el(e))
					var sc: float = float(m["power"]) * eff * (1.25 if m["el"] == _fight_el(b) else 1.0) * float(m.get("acc", 100)) / 100.0
					if m["target"] == "enemies":
						sc *= 0.7 * enemies.size()
					if e.hp_ratio() < 0.3:
						sc *= 1.3
					if sc > score:
						score = sc
						target = e
				if b.ghost:
					score *= 1.3
			"heal", "cleanse":
				var low = b
				if m["target"] != "self":
					for a in allies:
						if a.hp_ratio() < low.hp_ratio():
							low = a
				target = low
				if low.hp_ratio() < 0.5:
					score = 130.0 * (1.0 - low.hp_ratio())
			"revive":
				var pool: Array = foes if _st(b)["side"] == "foe" else GameState.party
				var kos := pool.filter(func(x): return x.hp <= 0)
				if not kos.is_empty():
					target = kos[0]
					score = 140.0
			"buff", "shield", "taunt", "special":
				target = b if m["target"] == "self" else allies.pick_random()
				score = 45.0 if round_no <= 2 else 18.0
				if m["kind"] == "taunt" and s["taunt"] > 0:
					score = 0.0
			"status", "debuff":
				var cands := enemies.filter(func(e): return e.status == "")
				if not cands.is_empty():
					target = cands.pick_random()
					score = 50.0 if round_no <= 3 else 25.0
		if plan != "":
			var planned := _auto_plan_score(b, plan, mv, m, score, target, allies, enemies)
			score = float(planned[0])
			target = planned[1]
		score *= randf_range(0.5, 1.5) if wild and not careful else randf_range(0.8, 1.2)
		if score > best_score:
			best_score = score
			best_mv = mv
			best_t = target
	# an open trainer is a tempting target: every hit breaks a shield point, and one more ends the battle
	if open and MoveDB.get_move(best_mv)["kind"] == "attack":
		var other_shield: int = GameState.shield if other == "ally" else foe_shield
		if randf() < (0.85 if other_shield == 0 else 0.45):
			best_t = "trainer"
	return {"type": "move", "actor": b, "move": best_mv, "target": best_t, "prio": int(MoveDB.get_move(best_mv).get("prio", 0))}


## AUTO's strategy for one of your beasts (Beast.auto_plan) reweighs a move's score: [score, target].
##   mercy     its hardest hits, MP no object; nothing but attacks
##   conserve  attacks, free ones first
##   status    raise an ally that isn't boosted, or impair a foe that isn't impaired; else attack
##   heal      heal the hurt, cure a status, revive the fallen; else attack
func _auto_plan_score(b, plan: String, mv: String, m: Dictionary, score: float, target, allies: Array, enemies: Array) -> Array:
	var kind := String(m["kind"])
	var cost := MoveDB.mp_cost(mv)
	if kind == "attack":
		match plan:
			"mercy":
				return [score * (1.0 + 0.004 * cost), target]
			"conserve":
				return [score * (1.0 if cost == 0 else 0.35), target]
		return [score, target]
	match plan:
		"status":
			if kind in ["buff", "shield"]:
				var pool: Array = [b] if String(m["target"]) == "self" else allies
				var calm: Array = pool.filter(func(a): return _boost(a) <= 0)
				if not calm.is_empty():
					return [400.0, calm[0]]
			elif kind in ["status", "debuff"]:
				var fresh: Array = enemies.filter(func(e): return (e.status == "") if kind == "status" else _boost(e) >= 0)
				if not fresh.is_empty():
					return [400.0, fresh.pick_random()]
			return [0.0, target]
		"heal":
			match kind:
				"heal":
					var hurt: Array = ([b] if String(m["target"]) == "self" else allies).filter(func(a): return a.hp_ratio() < 0.7)
					if not hurt.is_empty():
						hurt.sort_custom(func(x, y): return x.hp_ratio() < y.hp_ratio())
						return [300.0 + 200.0 * (1.0 - hurt[0].hp_ratio()), hurt[0]]
				"cleanse":
					var sick: Array = ([b] if String(m["target"]) == "self" else allies).filter(func(a): return a.status != "")
					if not sick.is_empty():
						return [380.0, sick[0]]
				"revive":
					if target != null:
						return [500.0, target]
			return [0.0, target]
	# mercy and conserve: nothing but attacks
	return [0.0, target]


## A beast's stat stages added up this battle: above 0 boosted, below 0 impaired.
func _boost(b) -> int:
	var total := 0
	for k in _st(b)["stages"]:
		total += int(_st(b)["stages"][k])
	return total


func _best_attack(b, moves: Array) -> String:
	var best := "tackle"
	var power := -1
	for mv in moves:
		var m := MoveDB.get_move(mv)
		if m["kind"] == "attack" and int(m.get("power", 0)) > power:
			power = int(m.get("power", 0))
			best = mv
	return best


# ================================================================ resolution
func _stage_mult(v: int) -> float:
	return (2.0 + v) / 2.0 if v >= 0 else 2.0 / (2.0 - v)


func _acc_mult(v: int) -> float:
	return (3.0 + v) / 3.0 if v >= 0 else 3.0 / (3.0 - v)


func _eff_stat(b, s: String) -> float:
	var v := float(b.stat(s)) * _stage_mult(int(_st(b)["stages"].get(s, 0)))
	if s == "atk" and b.status == "burn":
		v *= 0.75
	if s == "atk" and b.status == "fear":
		v *= 0.85
	if s == "spd" and b.status == "shock":
		v *= 0.6
	return v


func _resolve(acts: Array) -> void:
	_select_hud_actor(null)
	# your own actions share one roll, so several of them keep the order you chose ("seq")
	var yours := 1000.0 * randf_range(0.9, 1.1)
	for a in acts:
		var actor = a.get("actor", null)
		a["spd"] = (_eff_stat(actor, "spd") if actor != null else 1000.0) * randf_range(0.9, 1.1)
		if a.has("seq"):
			a["spd"] = yours - 0.001 * int(a["seq"])
		if actor != null and float(actor.gear_fx("quick", 0.0)) > randf():
			a["prio"] = int(a.get("prio", 0)) + 1
	acts.sort_custom(func(x, y):
		if int(x.get("prio", 0)) != int(y.get("prio", 0)):
			return int(x.get("prio", 0)) > int(y.get("prio", 0))
		return float(x["spd"]) > float(y["spd"]))
	for a in acts:
		_grand_up = false
		await _codex_gate()
		if result != "" or (_practice != "" and Codex.skipped()):
			return
		# Skip inactive beasts before outlining their HUD icons, and clear before faint/end reports.
		if a.get("type", "") in ["move", "defend"] and (a["actor"].hp <= 0 or not _active(a["actor"])):
			continue
		if a.get("type", "none") in ["none", "flute"]:
			continue
		_message_subject = a.get("actor", "foe_trainer" if a.get("type", "") in ["rival_song", "rival_weapon", "rival_claws"] else "trainer_self")
		_set_acting(_message_subject)
		match a.get("type", "none"):
			"item":
				await _do_item(a)
			"weapon", "slingshot":
				await _do_weapon(a)
			"rival_weapon":
				await _do_rival_weapon(a)
			"rival_claws":
				await _do_rival_claws(a)
			"strike_trainer":
				await _strike(a.get("actor", null), "ally")
			"shift":
				await _do_shift(a["actor"], int(a["slot"]))
			"rival_song":
				await _do_rival_song(a)
			"player_song":
				var heard = a.get("target", null)
				if a.get("played", false):
					await msg("Your %s rings out!" % SongDB.song_name(a["song"]), 0.5)
					# a chosen target that has fallen since: the nearest one standing
					if heard != null:
						heard = _retarget(heard, "ally" if SongDB.get_song(a["song"])["target"] == "ally" else "foe", null, false)
				await _apply_song(a["song"], float(a["acc"]), "ally", heard)
			"summon":
				await _do_summon(a)
			"guardian_song":
				if guardian_b != null:
					if a.get("played", false):
						await msg("Your song reaches %s..." % guardian_b.nickname, 0.6)
					await _song_fx(PLAYER_POS, [guardian_b], true, float(a["acc"]) < SongDB.FLAT_ACCURACY)
				await _guardian_capture(float(a["acc"]))
			"defend":
				var db = a["actor"]
				_st(db)["defend"] = true
				# braced, held until its side's next turn (_end_defend)
				BeastModel.pose_guard(_model(db), true)
				Sfx.play("shield")
				_refresh()
				await msg(("%s is scared of Tra and defends!" if a.get("tra_fear", false) else "%s braces itself!") % db.nickname, 0.55)
			"guest":
				await _do_guest(a)
			"move":
				var b = a["actor"]
				await _do_move(b, a["move"], a["target"], bool(a.get("own_trainer", false)))
			_:
				pass
		_set_acting(null)
		_message_subject = null
		await _handle_faints()
		_check_end()
	if tutorial and _tut_finish() and result == "":
		for f in _alive(foe_slots):
			f.hp = 0
			_refresh()
		_message_subject = null
		await _handle_faints()
		_check_end()


## A revived beast gets back up on its pad.
func _field_revived(t) -> void:
	_st(t)["down"] = false
	if nodes.has(t):
		var n: Node3D = nodes[t]
		n.show()
		var rig := _rig(t)
		if rig != null:
			rig.state = "idle"
		var h: Node3D = n.get_node("Model")
		var tw := create_tween()
		tw.tween_property(h, "rotation:x", 0.0, 0.3)
		tw.parallel().tween_property(h, "position:y", float(n.get_meta("lift")), 0.3)
	_refresh()


func _trainer_throw(target_pos: Vector3, col: Color) -> void:
	VPer.animate(player_rig, 1.2, 1.0)
	var stone := MeshInstance3D.new()
	stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bm := BoxMesh.new()
	bm.size = Vector3(0.16, 0.16, 0.16)
	stone.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = col != Color("#8a847a")
	m.emission = col
	m.emission_energy_multiplier = 1.5
	stone.material_override = m
	stone.position = PLAYER_POS + Vector3(0.4, 1.3, 0)
	add_child(stone)
	var mid := (stone.position + target_pos) / 2.0 + Vector3(0, 1.4, 0)
	var tw := create_tween()
	tw.tween_property(stone, "position", mid, 0.18).set_ease(Tween.EASE_OUT)
	tw.tween_property(stone, "position", target_pos, 0.18).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(stone, "rotation", Vector3(4, 6, 2), 0.36)
	await tw.finished
	stone.queue_free()


func _target_point(b) -> Vector3:
	if nodes.has(b):
		var n: Node3D = nodes[b]
		return n.position + Vector3(0, float(n.get_meta("height")) * 0.55, 0)
	return Vector3(3, 1, -2)


## An equipped weapon: one use with its own accuracy and power. If the target fell, retarget to the nearest
## standing foe or their exposed trainer. A boomerang sweeps all standing foes on the facing side.
func _do_weapon(a: Dictionary) -> void:
	var id := String(a.get("weapon", "slingshot"))
	var targets := []
	var at_trainer := false
	if String(ItemDB.weapon(id).get("target", "enemy")) == "enemies":
		targets = _alive(foe_slots)
		at_trainer = targets.is_empty() and _side_open("foe") and not tutorial
	else:
		var t = _retarget(a.get("target", null), "foe")
		if t == null:
			return
		if typeof(t) == TYPE_STRING:
			at_trainer = true
		else:
			targets = [t]
	if targets.is_empty() and not at_trainer:
		return
	var spell := String(a.get("spell", ""))
	if spell != "" and (not GameState.knows_spell(spell) or not GameState.has_spell_stone(spell)):
		return
	if spell != "" and not GameState.spend_trainer_mp(SpellDB.mp_cost(spell)):
		await msg("Not enough MP for %s!" % SpellDB.attack_name(spell, id), 0.6, "trainer_self")
		return
	# One charge powers the next weapon use, including just one target of a boomerang.
	_moss_target = null
	if _moss_ready and GameState.player_name == "Moss" and _name_perks_enabled():
		_moss_ready = false
		if is_instance_valid(_moss_sparkles):
			_moss_sparkles.queue_free()
		if not at_trainer and _moss_regular(targets[0]):
			_moss_target = targets[0]
	var aimed: String = String(trainer.get("name", "the trainer")) if at_trainer else (targets[0].nickname if targets.size() == 1 else "")
	if spell != "":
		_refresh()
		await msg("%s uses %s%s!" % [GameState.player_name, SpellDB.attack_name(spell, id), " on %s" % aimed if aimed != "" else ""], 0.5)
	else:
		await msg(_weapon_line(GameState.player_name, id, aimed), 0.5)
	_weapon_spell = spell
	VPer.set_ready(player_rig, id)
	if at_trainer:
		await _weapon_blow(player_rig, id, "foe")
	else:
		await _weapon_plain(player_rig, id, targets)
	VPer.set_ready(player_rig, "")
	_weapon_spell = ""
	_moss_target = null


## "Andrew fires the slingshot at Tadlet!" (`aimed` "": the boomerang at every foe)
func _weapon_line(who: String, id: String, aimed: String) -> String:
	match id:
		"boomerang":
			return "%s throws the boomerang%s!" % [who, " at %s" % aimed if aimed != "" else ""]
		"bat":
			return "%s runs at %s with the bat!" % [who, aimed if aimed != "" else "the foe"]
	return "%s fires the slingshot at %s!" % [who, aimed if aimed != "" else "the foe"]


## A weapon at a trainer who's open: one blow, a shield point (or the battle). `team_hit`: whose trainer.
func _weapon_blow(rig: Node3D, id: String, team_hit: String) -> void:
	var at := RIVAL_POS if team_hit == "foe" else PLAYER_POS
	var ref := "foe_trainer" if team_hit == "foe" else "trainer_self"
	_camera_shot("follow", "trainer_self" if team_hit == "foe" else "foe_trainer", ref)
	var home := rig.position
	if id == "bat":
		await _run_to(rig, at + (rig.position - at).normalized() * 1.1, at)
	await _weapon_hit(rig, id, [ref])
	await _strike(null, team_hit)
	if id == "bat" and result == "":
		await _run_to(rig, home, at, true)


## One throw or swing, rolling to hit each target.
func _weapon_plain(rig: Node3D, id: String, targets: Array) -> void:
	var home := rig.position
	_weapon_missed = []
	if id == "bat":
		await _run_to(rig, _front_of(targets[0], rig), _target_point(targets[0]))
	_camera_shot("follow", "trainer_self" if rig == player_rig else "foe_trainer", targets[targets.size() / 2])
	await _weapon_hit(rig, id, targets)
	if not _weapon_missed.is_empty() and _weapon_missed.size() == targets.size():
		await msg("%s missed %s!" % ["The stone" if id == "slingshot" else "The " + ItemDB.item_name(id).to_lower(),
			targets[0].nickname if targets.size() == 1 else "everyone"], 0.6)
	elif id == "slingshot" and targets[0].hp > 0 and _weapon_missed.is_empty() and randf() < 0.1:
		await _inflict(targets[0], "stun")
	if id == "bat":
		await _run_to(rig, home, _target_point(targets[0]), true)


## Boss and arena master weapons target beasts, with the same accuracy rules as the hero's weapons.
func _do_rival_weapon(a: Dictionary) -> void:
	if not is_instance_valid(rival_rig) or not rival_rig.has_meta("skeleton"):
		return
	var id := String(a.get("weapon", "slingshot"))
	var targets := _alive(ally_slots)
	if targets.is_empty():
		return
	if String(ItemDB.weapon(id).get("target", "enemy")) != "enemies":
		targets.sort_custom(func(x, y): return x.hp_ratio() < y.hp_ratio())
		targets = [targets[0]]
	var who := String(trainer.get("name", "The trainer"))
	await msg(_weapon_line(who, id, targets[0].nickname if targets.size() == 1 else "").replace("the slingshot", "a slingshot")
		.replace("the boomerang", "a boomerang").replace("the bat", "a bat"), 0.5)
	VPer.set_ready(rival_rig, id)
	await _weapon_plain(rival_rig, id, targets)
	VPer.set_ready(rival_rig, "")


## The rival's weapon this round, if any: bosses and arena masters only (not in lessons, not a robot), now and then,
## never while they play a song. Their weapon goes with the region (trainer "weapon", else their beasts' level).
func _rival_weapon_action(song_now: bool) -> Dictionary:
	if wild or tutorial or song_now or not is_boss() or not is_instance_valid(rival_rig) or not rival_rig.has_meta("skeleton"):
		return {}
	if randf() >= 0.35 or _alive(ally_slots).is_empty():
		return {}
	var top := 0
	for f in foes:
		top = maxi(top, int(f.level))
	var id := String(trainer.get("weapon", "slingshot" if top < 11 else ("boomerang" if top < 15 else "bat")))
	return {"type": "rival_weapon", "weapon": id, "prio": 9}


func _rival_claws_action() -> Dictionary:
	if wild or tutorial or not trainer.get("claws", false) or not is_instance_valid(rival_rig):
		return {}
	if randf() >= CLAW_CHANCE or _alive(ally_slots).is_empty():
		return {}
	return {"type": "rival_claws", "attack": CLAW_ATTACKS.keys().pick_random(), "prio": 9}


func _do_rival_claws(a: Dictionary) -> void:
	var targets := _alive(ally_slots)
	if targets.is_empty() or not is_instance_valid(rival_rig):
		return
	var t = targets.pick_random()
	var id := String(a.get("attack", "bite"))
	var at: Dictionary = CLAW_ATTACKS[id]
	await msg(String(at["line"]) % [String(trainer.get("name", "The trainer")), t.nickname], 0.5)
	var aim := _target_point(t)
	var home := rival_rig.position
	if id == "earth":
		_camera_shot("follow", "foe_trainer", t)
		# up on its hind feet, then a thump that sends the spike up under the target
		var tw := create_tween()
		tw.tween_property(rival_rig, "position:y", home.y + 0.3, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		tw.tween_property(rival_rig, "position:y", home.y, 0.1).set_ease(Tween.EASE_IN)
		await tw.finished
		Sfx.play("explosion", 0.1)
		await _rock_spike(t)
		await _claw_land(t, at)
		return
	await _run_to(rival_rig, _front_of(t, rival_rig), aim)
	_camera_shot("follow", "foe_trainer", t)
	# a quick pounce in and back
	var from := rival_rig.position
	var into := Vector3(aim.x - from.x, 0.0, aim.z - from.z).normalized() * 0.35
	var lt := create_tween()
	lt.tween_property(rival_rig, "position", from + into + Vector3(0, 0.12, 0), 0.12).set_ease(Tween.EASE_OUT)
	await lt.finished
	Sfx.play("growl" if id == "bite" else "hit", 0.15)
	await _claw_land(t, at)
	var back := create_tween()
	back.tween_property(rival_rig, "position", from, 0.15)
	await back.finished
	if result == "":
		await _run_to(rival_rig, home, aim, true)


## Accuracy and damage for a critter trainer's attack on a beast (as a weapon's, by the trainer's level).
func _claw_land(t, at: Dictionary) -> void:
	if t == null or t.hp <= 0:
		return
	var acc := float(at["acc"]) / _acc_mult(int(_st(t)["stages"]["eva"]))
	if _st(t)["vanish"] or randf() > acc:
		Sfx.play("miss")
		_float_text(t, "Miss", Color.WHITE)
		await msg("%s dodged it!" % t.nickname, 0.6)
		return
	var eff := 1.0
	if at.has("el"):
		eff = Elements.multiplier(String(at["el"]), _guard_el(t))
	if await _grand_block(t):
		return
	var tier := _foe_trainer_level() - 1
	var dmg := maxi(1, int(round((3.0 + 3.0 * tier + t.max_hp() * 0.05) * randf_range(0.85, 1.15) * float(at["power"]) * eff)))
	await _deal(null, t, {"dmg": dmg, "eff": eff, "crit": false, "pierce": false})


## Earth magic landing: a ring of stone spikes bursts up out of the ground round a beast, with a spray of earth, then
## sinks away.
func _rock_spike(t) -> void:
	if not nodes.has(t) or not is_instance_valid(nodes[t]):
		return
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.16
	cone.height = 0.75
	cone.radial_segments = 5
	var m := StandardMaterial3D.new()
	m.albedo_color = Elements.COLOR["earth"].darkened(0.25)
	m.roughness = 0.9
	var base: Vector3 = nodes[t].position
	var r := 0.35 + float(nodes[t].get_meta("height")) * 0.2
	_spell_splash(t, Elements.COLOR["earth"])
	for k in 5:
		var spike := MeshInstance3D.new()
		spike.mesh = cone
		spike.material_override = m
		var a := TAU * k / 5.0 + 0.3
		var out := Vector3(cos(a), 0.0, sin(a))
		spike.position = base + out * r + Vector3(0, -0.5, 0)
		# leaning in towards the beast
		spike.rotation = Vector3(-out.z, 0.0, out.x) * -0.45
		add_child(spike)
		var tw := create_tween()
		tw.tween_interval(k * 0.03)
		tw.tween_property(spike, "position:y", base.y + 0.45, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_interval(0.45)
		tw.tween_property(spike, "position:y", base.y - 0.5, 0.3).set_ease(Tween.EASE_IN)
		tw.tween_callback(spike.queue_free)
	await get_tree().create_timer(0.2).timeout


## Where a trainer stands to swing a bat at a beast: just in front of it, on the trainer's side.
func _front_of(t, rig: Node3D) -> Vector3:
	var at: Vector3 = nodes[t].position if nodes.has(t) else FOE_CENTER
	var away := rig.position - at
	away.y = 0.0
	var reach := 0.75 + float(nodes[t].get_meta("height")) * 0.35 if nodes.has(t) else 1.0
	return Vector3(at.x, rig.position.y, at.z) + away.normalized() * reach


## A trainer runs to `dest`, then turns to face `look` (back home: `home` turns them to face the other ring again).
func _run_to(rig: Node3D, dest: Vector3, look: Vector3, home := false) -> void:
	var d := dest - rig.position
	d.y = 0.0
	var dist := d.length()
	if dist > 0.05:
		rig.rotation.y = atan2(d.x, d.z)
		_gaits[rig] = [BAT_RUN, float(_gaits.get(rig, [0.0, 0.0])[1])]
		var tw := create_tween()
		tw.tween_property(rig, "position", Vector3(dest.x, rig.position.y, dest.z), dist / BAT_RUN)
		await tw.finished
		_gaits[rig] = [0.0, float(_gaits[rig][1])]
	var f := _toward("ally" if rig == player_rig else "foe") if home else (look - rig.position)
	var yaw := atan2(f.x, f.z) - (0.25 if home and rig == rival_rig else 0.0)
	var turn := create_tween()
	turn.tween_property(rig, "rotation:y", rig.rotation.y + angle_difference(rig.rotation.y, yaw), 0.15)
	await turn.finished


## Animate a weapon use and resolve each hit as it lands.
func _weapon_hit(rig: Node3D, id: String, targets: Array) -> void:
	var live := targets.filter(func(t): return typeof(t) == TYPE_STRING or (t != null and t.hp > 0))
	if live.is_empty():
		return
	match id:
		"bat":
			VPer.set_action(rig, "swing")
			Sfx.play("slingshot", 0.15)
			await get_tree().create_timer(VPer.ACTION_HIT["swing"]).timeout
			await _weapon_land(id, live[0])
		"boomerang":
			VPer.set_action(rig, "boomerang")
			await get_tree().create_timer(VPer.ACTION_HIT["boomerang"]).timeout
			VPer.show_weapon(rig, false)
			Sfx.play("fly", 0.1)
			await _boomerang_flight(rig, live)
			VPer.show_weapon(rig, true)
			VPer.set_action(rig, "catch")
		_:
			VPer.set_action(rig, "throw")
			await get_tree().create_timer(VPer.ACTION_HIT["throw"]).timeout
			Sfx.play("slingshot", 0.1)
			await _stone_flight(VPer.weapon_point(rig), _weapon_aim(live[0]))
			await _weapon_land(id, live[0])


## Where a weapon aims on someone: a beast's middle, or a trainer's chest.
func _weapon_aim(ref) -> Vector3:
	if typeof(ref) == TYPE_STRING:
		return (RIVAL_POS if ref == "foe_trainer" else PLAYER_POS) + Vector3(0, 1.1, 0)
	return _target_point(ref)


## Resolve accuracy and damage when a weapon lands on a beast. Trainer shields are handled by _strike.
func _weapon_land(id: String, t) -> void:
	if typeof(t) == TYPE_STRING or t == null or t.hp <= 0:
		return
	if t == _moss_target and _name_perks_enabled() and _moss_regular(t):
		_moss_target = null
		await _deal(null, t, {"dmg": t.hp, "eff": 1.0, "crit": false, "pierce": true, "instant": true})
		return
	var acc := float(ItemDB.weapon(id).get("accuracy", 0.9)) / _acc_mult(int(_st(t)["stages"]["eva"]))
	if _st(t)["vanish"] or (not tutorial and randf() > acc):
		Sfx.play("miss")
		_float_text(t, "Miss", Color.WHITE)
		_weapon_missed.append(t)
		return
	if await _grand_block(t):
		return
	var tier := GameState.crest_count() if _team(t) == "foe" else _foe_trainer_level() - 1
	var power := float(ItemDB.weapon(id).get("power", 1.0))
	# an elemental attack: the weapon's hit, times the spell's power and its element against the beast (never a crit)
	var eff := 1.0
	if _weapon_spell != "":
		eff = Elements.multiplier(SpellDB.element(_weapon_spell), _guard_el(t))
		power *= SpellDB.power(_weapon_spell) * eff
		# (the hero's gear can strengthen one element's attacks: "spell_water" on the Wellspring Pendant)
		if _team(t) == "foe":
			power *= 1.0 + GameState.gear_fx("spell_" + SpellDB.element(_weapon_spell))
		_spell_splash(t, SpellDB.color(_weapon_spell))
	var dmg := maxi(1, int(round((3.0 + 3.0 * tier + t.max_hp() * 0.05) * randf_range(0.85, 1.15) * power)))
	await _deal(null, t, {"dmg": dmg, "eff": eff, "crit": false, "pierce": false})


## A burst of the spell's colour where an elemental attack lands: a few quick droplets.
func _spell_splash(t, col: Color) -> void:
	if not nodes.has(t) or not is_instance_valid(nodes[t]):
		return
	var at := _target_point(t)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for k in 6:
		var d := MeshInstance3D.new()
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm := SphereMesh.new()
		sm.radius = 0.08
		sm.height = 0.16
		sm.radial_segments = 6
		sm.rings = 3
		d.mesh = sm
		d.material_override = m
		d.position = at
		add_child(d)
		var dir := Vector3(cos(k * TAU / 6.0), 0.6 + 0.25 * (k % 2), sin(k * TAU / 6.0)) * 0.7
		var tw := d.create_tween()
		tw.tween_property(d, "position", at + dir, 0.3).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(d, "scale", Vector3.ONE * 0.2, 0.3)
		tw.tween_callback(d.queue_free)


## A stone from the slingshot: a quick, low arc.
func _stone_flight(from: Vector3, to: Vector3) -> void:
	var stone := MeshInstance3D.new()
	stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.13
	sm.radial_segments = 8
	sm.rings = 4
	stone.mesh = sm
	var m := StandardMaterial3D.new()
	# an elemental shot carries the spell's colour
	m.albedo_color = SpellDB.color(_weapon_spell) if _weapon_spell != "" else Color("#8a847a")
	stone.material_override = m
	stone.position = from
	add_child(stone)
	var mid := (from + to) / 2.0 + Vector3(0, 0.5, 0)
	var tw := create_tween()
	tw.tween_property(stone, "position", mid, STONE_FLIGHT * 0.5).set_ease(Tween.EASE_OUT)
	tw.tween_property(stone, "position", to, STONE_FLIGHT * 0.5).set_ease(Tween.EASE_IN)
	await tw.finished
	stone.queue_free()


## The boomerang: out in a curve through each target in turn (each hit as it passes) and back to the thrower's hand,
## spinning.
func _boomerang_flight(rig: Node3D, targets: Array) -> void:
	var bm := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = SpellDB.color(_weapon_spell) if _weapon_spell != "" else Color("#d9a066")
	for s in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.3, 0.04, 0.08)
		arm.mesh = box
		arm.material_override = mat
		arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.rotation.y = s * 0.85
		arm.position = Vector3(s * 0.1, 0, -0.06)
		bm.add_child(arm)
	var start := VPer.weapon_point(rig)
	bm.position = start
	add_child(bm)
	var points := [start]
	for t in targets:
		points.append(_weapon_aim(t))
	var back := rig.global_position + Vector3.UP * VPer.hand_height() * 1.2
	var trip := 0.48
	var out_part := 0.55
	var side := _right() * (1.2 if rig == player_rig else -1.2)
	var hit_at := []
	for i in targets.size():
		hit_at.append(out_part * float(i + 1) / float(targets.size()))
	var t0 := 0.0
	var next := 0
	while t0 < trip:
		await get_tree().process_frame
		t0 += get_process_delta_time()
		var u := clampf(t0 / trip, 0.0, 1.0)
		var p: Vector3
		if u < out_part:
			var k := u / out_part * float(points.size() - 1)
			var j := mini(int(k), points.size() - 2)
			p = (points[j] as Vector3).lerp(points[j + 1], smoothstep(0.0, 1.0, k - j))
		else:
			var k2 := (u - out_part) / (1.0 - out_part)
			p = (points.back() as Vector3).lerp(VPer.weapon_point(rig) if rig.is_inside_tree() else back, smoothstep(0.0, 1.0, k2))
			p += side * sin(PI * k2) * 0.8
		bm.position = p
		bm.rotation.y += get_process_delta_time() * 26.0
		while next < hit_at.size() and u >= float(hit_at[next]):
			await _weapon_land("boomerang", targets[next])
			next += 1
	while next < targets.size():
		await _weapon_land("boomerang", targets[next])
		next += 1
	bm.queue_free()


func _do_item(a: Dictionary) -> void:
	var id: String = a["item"]
	var it := ItemDB.get_item(id)
	if GameState.item_count(id) <= 0:
		await msg("But you've run out of %s!" % it["name"])
		return
	var kind := _item_target_kind(it)
	var targets := []
	match kind:
		"allies":
			targets = _alive(ally_slots)
			# party-wide MP recovery includes you
			if _hero_mp_target(it):
				targets.append("trainer_self")
		"enemies":
			targets = _alive(foe_slots)
		"enemy":
			# thrown at a foe that has fallen since: the nearest one standing (an item is never thrown at a trainer)
			var t0 = _retarget(a["target"], "foe", null, false)
			if t0 != null:
				targets = [t0]
		"ally_ko":
			# a revive is never passed on to someone else
			targets = [a["target"]]
		_:
			# care meant for an ally that has fallen since goes to the weakest beast standing
			var t1 = a["target"]
			if typeof(t1) == TYPE_STRING:
				pass
			elif t1 == null or t1.hp <= 0:
				t1 = Ring.weakest(ally_slots)
			if t1 != null:
				targets = [t1]
	# with nobody left to use it on, the item stays in the bag and the action is dropped
	if targets.is_empty() or not GameState.remove_item(id):
		return
	var who: String = "everyone" if kind in ["allies", "enemies"] else ("yourself" if typeof(targets[0]) == TYPE_STRING
		else (targets[0].nickname if targets[0] != null else "nobody"))
	await msg("%s used a %s%s." % [GameState.player_name, it["name"], "" if who == "nobody" else " on %s" % who], 0.7)
	if kind in ["enemy", "enemies"]:
		var col := Color("#c0a0ff")
		if it.has("bomb"):
			col = Color({"fire": "#ff7a30", "water": "#4ab0ff", "earth": "#c89a50", "air": "#c8fff0"}.get(it["bomb"]["el"], "#ffffff"))
		await _trainer_throw(_target_point(targets[0]) if not targets.is_empty() else FOE_CENTER, col)
		if it.has("bomb"):
			Sfx.play("explosion")
	for t in targets:
		if result != "" or t == null:
			continue
		await _apply_item(it, t)


## Can this item restore your own MP? Any MP recovery can, once a spell has unlocked it (spell_db.gd).
func _hero_mp_target(it: Dictionary) -> bool:
	return not tutorial and GameState.trainer_mp_unlocked() and (it.has("mp") or it.has("mp_pct")) and not it.has("buff")


func _apply_item(it: Dictionary, t) -> void:
	if typeof(t) == TYPE_STRING:
		# you: only the MP part of an item reaches you
		if not (it.has("mp") or it.has("mp_pct")):
			return
		var gain := GameState.restore_trainer_mp(int(it.get("mp", 0)) + int(ceil(GameState.trainer_max_mp() * float(it.get("mp_pct", 0.0)))))
		Sfx.play("heal")
		_refresh()
		await msg("%s recovered %d MP." % [GameState.player_name, gain], 0.7, "trainer_self")
		return
	if it.has("revive_pct"):
		if t.hp > 0:
			await msg("It had no effect.")
			return
		t.hp = maxi(1, int(t.max_hp() * float(it["revive_pct"])))
		st.erase(t)
		_st(t)["side"] = "ally"
		Sfx.play("heal")
		_field_revived(t)
		_refresh()
		await msg("%s was revived!" % t.nickname)
		return
	if t.hp <= 0:
		await msg("It had no effect on %s." % t.nickname, 0.6)
		return
	if it.has("bomb"):
		var bomb: Dictionary = it["bomb"]
		var eff := Elements.multiplier(bomb["el"], _guard_el(t))
		var dmg := maxi(1, int(t.max_hp() * float(bomb["pct"]) * eff * randf_range(0.9, 1.1)))
		await _deal(null, t, {"dmg": dmg, "eff": eff, "crit": false, "pierce": false})
	if it.has("heal") or it.has("heal_pct"):
		if t.status == "haunt":
			await msg("%s is haunted and can't be healed!" % t.nickname, 0.7)
		else:
			var amt := int(it.get("heal", 0)) + int(t.max_hp() * float(it.get("heal_pct", 0.0)))
			var before: int = t.hp
			t.hp = mini(t.max_hp(), t.hp + amt)
			Sfx.play("heal")
			_float_text(t, "+%d" % (t.hp - before), Color("#70ff90"))
			_refresh()
			await msg("%s recovered %d HP." % [t.nickname, t.hp - before], 0.7)
	if it.has("mp") or it.has("mp_pct"):
		var before_mp: int = t.mp
		t.mp = mini(t.max_mp(), t.mp + int(it.get("mp", 0)) + int(ceil(t.max_mp() * float(it.get("mp_pct", 0.0)))))
		Sfx.play("heal")
		_float_text(t, "+%d MP" % (t.mp - before_mp), Color("#7ac8ff"))
		_refresh()
		await msg("%s recovered %d MP." % [t.nickname, t.mp - before_mp], 0.7)
	if it.get("cure", false) and t.status != "":
		t.status = ""
		_refresh()
		await msg("%s was cured!" % t.nickname, 0.7)
	if it.has("buff"):
		await _buff(t, it["buff"])
	if it.has("debuff"):
		await _buff(t, it["debuff"])
	if it.has("status"):
		if randf() < float(it.get("chance", 1.0)):
			await _inflict(t, it["status"], true)
		else:
			await msg("%s shrugged it off!" % t.nickname, 0.6)


func _shield_pulse(bubble: MeshInstance3D = null) -> void:
	if bubble == null:
		bubble = shield_bubble
	if bubble == null:
		return
	_shield_until["ally" if bubble == shield_bubble else "foe"] = _time + 1.0
	_update_shield()
	var m: StandardMaterial3D = bubble.material_override
	var tw := create_tween()
	tw.tween_property(m, "albedo_color:a", 0.45, 0.12)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.5)


## The grand shield: the first foe attack that lands on your beasts is stopped, for every one of them it hits. True if
## it covers this hit on `t` (no damage, nothing else it carries). Guests aren't yours, so it passes them by.
func _grand_block(t) -> bool:
	if _team(t) == "foe" or is_guest(t):
		return false
	var first := not _grand_up
	if first:
		if not grand_ready:
			return false
		grand_ready = false
		_grand_up = true
		Sfx.play("shield")
	_grand_bubble(t)
	_float_text(t, "Blocked", GRAND_COLOR)
	_refresh()
	if first:
		await msg("Your grand shield covers your beasts!", 0.9)
	return true


## A gold flash of shield round one beast.
func _grand_bubble(t) -> void:
	if shield_bubble == null or not nodes.has(t) or not is_instance_valid(nodes[t]):
		return
	var tall := float(nodes[t].get_meta("height"))
	var bubble := shield_bubble.duplicate() as MeshInstance3D
	var m := (shield_bubble.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.albedo_color = Color(GRAND_COLOR, 0.0)
	bubble.material_override = m
	bubble.visible = true
	add_child(bubble)
	bubble.position = nodes[t].position + Vector3(0, tall * 0.5, 0)
	bubble.scale = Vector3.ONE * maxf(0.7, tall * 0.75)
	var tw := create_tween()
	tw.tween_property(m, "albedo_color:a", 0.5, 0.12)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.7)
	tw.tween_callback(bubble.queue_free)


## A blow at a trainer who is open to attack (`team_hit`: "ally" for you, "foe" for the rival): it breaks a shield
## point, or, with none left, ends the battle. `b` is the beast that strikes, or null for your slingshot.
func _strike(b, team_hit: String) -> void:
	var pos := PLAYER_POS if team_hit == "ally" else RIVAL_POS
	var target_ref := "trainer_self" if team_hit == "ally" else "foe_trainer"
	var who: String = GameState.player_name if team_hit == "ally" else String(trainer.get("name", "the trainer"))
	if b != null:
		await msg("%s charges straight at %s!" % [b.nickname, who], 0.6)
		_camera_shot("follow", b, target_ref)
		if nodes.has(b):
			var n: Node3D = nodes[b]
			var start := n.position
			var tw := create_tween()
			var lead := 0.0
			var rig := _rig(b)
			if rig != null:
				# rearing back first (its attack, beast_rig.gd), the blow landing as it reaches them
				rig.attack()
				lead = maxf(Rig.ATTACK_TIME * Rig.HIT_AT - 0.22, 0.0)
				tw.tween_interval(lead)
			tw.tween_property(n, "position", start.lerp(pos, 0.75), 0.22).set_ease(Tween.EASE_IN)
			tw.tween_property(n, "position", start, 0.25)
			await get_tree().create_timer(lead + 0.22).timeout
	_shield_until[team_hit] = _time + 1.0
	_camera_shot("reaction", target_ref)
	var left: int = GameState.shield if team_hit == "ally" else foe_shield
	if left > 0:
		if team_hit == "ally":
			GameState.shield -= 1
		else:
			foe_shield -= 1
		Sfx.play("shield")
		_shield_pulse(shield_bubble if team_hit == "ally" else rival_bubble)
		_update_shield()
		_refresh()
		await msg("%s shield absorbed the blow! (%d left)" % ["Your" if team_hit == "ally" else "%s's" % who, left - 1], 0.9)
		if team_hit == "ally" and air_shield and GameState.shield <= 1:
			await msg("Your Air Shield is down to its last point! One more hit and this room is lost.", 1.3)
		return
	Sfx.play("crit")
	_camera_shot("knockout", target_ref)
	if team_hit == "ally":
		await UI.flash(Color("#ff4040"), 1)
	# a beaten trainer drops to one knee, catching their breath (never knocked flat: nobody gets hurt); a robot
	# powers down, slumping forward
	var rig: Node3D = player_rig if team_hit == "ally" else rival_rig
	var robot := false
	if is_instance_valid(rig):
		if rig.has_meta("skeleton"):
			VPer.set_pose(rig, "kneel")
		elif rig.get_child_count() > 0:
			robot = true
			var body: Node3D = rig.get_child(0)
			var tw2 := create_tween()
			tw2.tween_property(body, "rotation:z", -0.4, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			tw2.parallel().tween_property(body, "position:y", body.position.y - 0.12, 0.6)
	await msg(("%s powers down!" if robot else "%s drops to one knee!") % who, 1.2)
	result = "lose" if team_hit == "ally" else "win"


func _do_move(b, mv: String, target, own_trainer := false) -> void:
	var s := _st(b)
	match b.status:
		"sleep":
			b.status_turns -= 1
			if b.status_turns <= 0:
				b.status = ""
				_refresh()
				await msg("%s woke up!" % b.nickname, 0.7)
			else:
				await msg("%s is fast asleep." % b.nickname, 0.7)
				return
		"stun":
			b.status = ""
			_refresh()
			await msg("%s is stunned and can't move!" % b.nickname, 0.8)
			return
		"shock":
			if randf() < 0.25:
				await msg("%s is paralyzed! It can't move!" % b.nickname, 0.8)
				return
		"fear":
			if randf() < 0.25:
				await msg("%s cowers in fear!" % b.nickname, 0.8)
				return
		"confuse":
			if randf() < 0.33:
				await msg("%s is confused and hurt itself!" % b.nickname, 0.7)
				var d := _spare(b, maxi(1, int(b.max_hp() * 0.08)))
				b.hp = maxi(0, b.hp - d)
				_hit_fx(b, false)
				_float_text(b, "-%d" % d, Color("#ff7070"))
				_refresh()
				return
	var cost := MoveDB.mp_cost(mv)
	var wanted_name := String(MoveDB.get_move(mv)["name"])
	var short: bool = cost > 0 and b.mp < cost
	if short:
		mv = "tackle"
	var m := MoveDB.get_move(mv)
	# who it lands on now (a target that fell is passed on, see _targets_for); with nobody left the move is dropped
	# without a word, and without costing its MP
	# Tra's weak foes turn on their own trainer; status, MP and cooldown rules still apply.
	own_trainer = own_trainer and _name_perks_enabled() and not wild and _team(b) == "foe" and m["kind"] == "attack"
	var targets := ["foe_trainer"] if own_trainer else _targets_for(b, m, target)
	if targets.is_empty():
		return
	if short:
		await msg("%s doesn't have enough MP for %s!" % [b.nickname, wanted_name], 0.7)
	elif cost > 0:
		b.mp -= cost
		_refresh()
	if int(m.get("cd", 0)) > 0:
		s["cd"][mv] = int(m["cd"]) + 1
	# (a cast's cut to the caster asked for now, so it's on it by the time it starts to gather)
	if typeof(targets[0]) != TYPE_STRING and not (m["el"] == "neutral" and m["kind"] == "attack"):
		_camera_shot("cast", b)
	await msg("%s used %s!" % [b.nickname, m["name"]], 0.55, b)
	# straight at an open trainer
	if typeof(targets[0]) == TYPE_STRING:
		if own_trainer:
			await msg("%s turns on its own trainer!" % b.nickname, 0.7, b)
		await _strike(b, "foe" if own_trainer or _team(b) == "ally" else "ally")
		return
	# a plain attack lunges at its target; any other move is cast (its element's glow, white for a plain one)
	if m["el"] == "neutral" and m["kind"] == "attack":
		_camera_shot("follow", b, targets[0])
		await _lunge(b, true)
	else:
		await _cast(b, m, targets)
	for t in targets:
		if result != "" or b.hp <= 0:
			break
		await _apply_move(b, t, mv, m)
	# (the shot held on a beast that cast on itself goes back)
	if _casting and camera_director != null and (camera_director.shot == "cast" or camera_director.pending == "cast"):
		_camera_shot("return")
	_casting = false


func _targets_for(b, m: Dictionary, target) -> Array:
	var mine := _mine(b)
	var theirs := _theirs(b)
	var fx: Dictionary = m.get("fx", {})
	match m["target"]:
		"self":
			return [b]
		"enemy":
			# (a guest aimed at is still there: it can't be felled)
			if is_guest(target) and target.hp > 0:
				return [target]
			# a target that is down or gone: the nearest foe standing, then (for an attack) their open trainer
			var t = _retarget(target, "foe" if _team(b) == "ally" else "ally", b, m["kind"] == "attack")
			if t == null:
				return []
			if typeof(t) != TYPE_STRING and not fx.get("pierce", false):
				for x in _alive(theirs):
					if int(_st(x)["taunt"]) > 0:
						t = x
						break
			return [t]
		"enemies":
			return _alive(theirs)
		"ally":
			# a heal or boost for an ally that fell goes to the weakest one standing
			var t2 = target
			if t2 == null or t2.hp <= 0 or not mine.has(t2):
				t2 = Ring.weakest(mine)
			return [t2] if t2 != null else []
		"allies":
			return _alive(mine)
		"ally_ko":
			if target != null and target.hp <= 0:
				return [target]
			return []
	return []


func _hit_check(a, t, m: Dictionary) -> bool:
	if tutorial:
		return true
	var fx: Dictionary = m.get("fx", {})
	if _st(t)["vanish"] and not fx.get("ignore_eva", false):
		return false
	if fx.get("ignore_eva", false):
		return true
	var acc := float(m.get("acc", 100)) / 100.0
	acc *= _acc_mult(int(_st(a)["stages"]["acc"])) / _acc_mult(int(_st(t)["stages"]["eva"]))
	if a.status == "blind":
		acc *= 0.6
	if t.passives.has("Slippery"):
		acc *= 0.9
	if "air" in t.elements():
		acc *= 0.95
	return randf() < acc


func _apply_move(a, t, mv: String, m: Dictionary) -> void:
	var fx: Dictionary = m.get("fx", {})
	var trick := 1.5 if a.passives.has("Trickster") else 1.0
	# (a cast lands now: an attack's as it hits, or beside it as it misses)
	if m["kind"] != "attack":
		_cast_land(t)
	match m["kind"]:
		"attack":
			if not _hit_check(a, t, m):
				_cast_land(t, true)
				Sfx.play("miss")
				_float_text(t, "Miss", Color.WHITE)
				await msg("%s avoided the attack!" % t.nickname if _st(t)["vanish"] else "The attack missed %s!" % t.nickname, 0.7)
				return
			_cast_land(t)
			if await _grand_block(t):
				if fx.has("self_buff"):
					await _buff(a, fx["self_buff"])
				return
			var r := _calc_damage(a, t, m)
			var dealt: int = await _deal(a, t, r)
			if t.hp > 0 and fx.has("status") and randf() < float(fx.get("chance", 0.0)) * trick:
				await _inflict(t, fx["status"])
			if t.hp > 0 and fx.has("debuff") and randf() < float(fx.get("chance", 1.0)):
				await _buff(t, fx["debuff"])
			if fx.has("drain") and a.hp > 0 and dealt > 0:
				if a.status == "haunt":
					await msg("The curse stops %s from draining life!" % a.nickname, 0.6)
				else:
					var h := maxi(1, int(dealt * float(fx["drain"])))
					a.hp = mini(a.max_hp(), a.hp + h)
					_float_text(a, "+%d" % h, Color("#70ff90"))
					_refresh()
					await msg("%s drained %d HP!" % [a.nickname, h], 0.6)
			if fx.has("recoil") and dealt > 0:
				var rc := _spare(a, maxi(1, int(dealt * float(fx["recoil"]))))
				a.hp = maxi(1 if is_guest(a) else 0, a.hp - rc)
				_float_text(a, "-%d" % rc, Color("#ff9070"))
				_refresh()
				await msg("%s is hurt by recoil!" % a.nickname, 0.6)
			if fx.has("self_buff"):
				await _buff(a, fx["self_buff"])
		"heal":
			await _heal(a, t, float(fx.get("heal_pct", 0.25)))
			if fx.has("self_buff"):
				await _buff(a, fx["self_buff"])
		"buff":
			if fx.has("buff"):
				await _buff(t, fx["buff"])
			if fx.has("self_buff"):
				await _buff(t, fx["self_buff"])
			if fx.has("regen"):
				_st(t)["regen"] = int(fx["regen"])
				Sfx.play("heal")
				_refresh()
				await msg("%s is wrapped in a soothing veil." % t.nickname, 0.7)
			if fx.has("counter"):
				_st(t)["counter"] = int(fx["counter"])
				_refresh()
				await msg("%s bristles with thorns!" % t.nickname, 0.7)
			if fx.has("wraith"):
				_st(t)["wraith"] = int(fx["wraith"])
				t.status = ""
				_refresh()
				await msg("%s fades into a wraith!" % t.nickname, 0.7)
		"debuff":
			if not _hit_check(a, t, m):
				await msg("%s wasn't affected." % t.nickname, 0.6)
				return
			# (a flinch as it takes hold)
			BeastModel.pose_hit(_model(t), 0.1)
			if fx.has("debuff"):
				await _buff(t, fx["debuff"])
			if fx.has("status") and randf() < float(fx.get("chance", 1.0)) * trick:
				await _inflict(t, fx["status"])
		"status":
			if not _hit_check(a, t, m):
				Sfx.play("miss")
				await msg("It missed %s!" % t.nickname, 0.6)
				return
			BeastModel.pose_hit(_model(t), 0.1)
			await _inflict(t, fx["status"], true)
		"shield":
			var amt := int(t.max_hp() * float(fx.get("shield_pct", 0.2)))
			_st(t)["shield"] = int(_st(t)["shield"]) + amt
			Sfx.play("buff")
			_refresh()
			await msg("A stone shield guards %s! (%d)" % [t.nickname, amt], 0.7)
		"taunt":
			_st(a)["taunt"] = int(fx.get("taunt", 2))
			Sfx.play("buff")
			_refresh()
			await msg("%s draws all the foes' attention!" % a.nickname, 0.7)
			if fx.has("self_buff"):
				await _buff(a, fx["self_buff"])
		"revive":
			if t.hp > 0:
				await msg("But it failed!", 0.6)
				return
			t.hp = maxi(1, int(t.max_hp() * float(fx.get("revive_pct", 0.3))))
			var side_t := _team(a)
			st.erase(t)
			_st(t)["side"] = side_t
			Sfx.play("heal")
			_field_revived(t)
			_refresh()
			await msg("%s was revived!" % t.nickname)
		"cleanse":
			t.status = ""
			await _heal(a, t, float(fx.get("heal_pct", 0.1)))
			_refresh()
			await msg("%s feels refreshed." % t.nickname, 0.6)
		"special":
			if fx.get("vanish", false):
				_st(a)["vanish"] = true
				Sfx.play("buff")
				await msg("%s vanished on the wind!" % a.nickname, 0.7)


func _calc_damage(a, t, m: Dictionary) -> Dictionary:
	var atk := _eff_stat(a, "atk")
	var df := _eff_stat(t, "def")
	var lvl: float = a.level
	var base := ((2.0 * lvl / 5.0 + 2.0) * float(m["power"]) * atk / maxf(1.0, df)) / 50.0 + 2.0
	var stab := 1.25 if m["el"] == _fight_el(a) else 1.0
	var eff := Elements.multiplier(m["el"], _guard_el(t))
	var crit := randf() < _beast_crit_chance(a.hp_ratio(), float(m.get("fx", {}).get("crit", 0.0)))
	var dmg := base * stab * eff * randf_range(0.85, 1.0) * (1.5 if crit else 1.0)
	if a.passives.has("Blaze") and a.hp_ratio() < 0.34:
		dmg *= 1.3
	dmg *= 1.0 + float(a.gear_fx("boost_" + m["el"], 0.0))
	if t.passives.has("Thick Hide"):
		dmg *= 0.85
	if t.passives.has("Rock Skin") and int(m["power"]) >= 80:
		dmg *= 0.75
	if m["el"] == "ghost":
		dmg *= 1.0 - float(t.gear_fx("ghost_resist", 0.0))
	return {"dmg": maxi(1, int(dmg)), "eff": eff, "crit": crit, "pierce": m.get("fx", {}).get("pierce", false)}


## `a` is the attacker beast, or null for a trainer action.
func _deal(a, t, r: Dictionary) -> int:
	# The summon owns its wide shot through all hits; regular attacks hold on their actual retargeted victim.
	# (a cast's cut to where it lands already holds on it)
	if (floating == null or floating.visible) and not _impact_on(t):
		_camera_shot("reaction", t)
	var s := _st(t)
	var dmg: int = r["dmg"]
	var instant := bool(r.get("instant", false))
	if tutorial:
		dmg = _tut_damage(a, t)
		r["crit"] = false
	if not instant and s["defend"] and dmg > 0:
		dmg = maxi(1, int(ceil(dmg * DEFEND_MULT))) if not tutorial else dmg
	var absorbed := 0
	if int(s["shield"]) > 0 and not r["pierce"]:
		absorbed = mini(int(s["shield"]), dmg)
		s["shield"] = int(s["shield"]) - absorbed
		dmg -= absorbed
	# a guest can't die: the hit that would fell one stops at 1 HP until a heal arrives
	var guest_guard := false
	if is_guest(t) and dmg > 0 and dmg > maxi(0, t.hp - 1):
		dmg = maxi(0, t.hp - 1)
		guest_guard = true
	var sturdy := false
	if not instant and not tutorial and t.passives.has("Sturdy") and not s["sturdy"] and t.hp == t.max_hp() and dmg >= t.hp:
		dmg = t.hp - 1
		s["sturdy"] = true
		sturdy = true
	# (a Codex practice shows every hit but harms nobody)
	if _practice == "":
		t.hp = maxi(0, t.hp - dmg)
	if r["crit"]:
		Sfx.play("crit")
	elif t.genes.has("model"):
		Sfx.play("metal_hit", 0.1)
	else:
		Sfx.play("hit", 0.1)
	# knocked back as hard as the hit was (a quarter of its HP or more: all the way), harder for a critical or extra
	# effective one; a defended, resisted or absorbed hit is blocked
	var blocked: bool = s["defend"] or r["eff"] < 1.0 or dmg <= 0
	_hit_fx(t, r["crit"] or r["eff"] > 1.0, float(dmg) / maxf(float(t.max_hp()), 1.0) * 4.0, blocked)
	_float_text(t, "-%d" % dmg if dmg > 0 else "0", Color("#ffe060") if r["eff"] > 1.0 else Color("#ffffff"))
	_refresh()
	_codex_react_hit(t, dmg, r)
	if r["crit"]:
		await msg("A critical hit!", 0.55, a)
	if r["eff"] > 1.0:
		await msg("Extra effective!", 0.6, t)
	elif r["eff"] < 1.0:
		await msg("%s is resistant." % t.nickname, 0.6, t)
	if absorbed > 0:
		await msg("The shield absorbed %d damage." % absorbed, 0.55, t)
	if guest_guard:
		await msg("%s is spent, but won't fall!" % t.nickname, 0.7, t)
	if sturdy:
		await msg("%s endured the hit thanks to Sturdy!" % t.nickname, 0.8)
	if t.hp > 0 and t.status == "sleep" and randf() < 0.3:
		t.status = ""
		_refresh()
		await msg("%s woke up!" % t.nickname, 0.6)
	if a != null and dmg > 0 and a != t and a.hp > 0:
		var refl := float(t.gear_fx("thorns", 0.0))
		if int(s["counter"]) > 0:
			refl += 0.3
		if refl > 0.0:
			var rd := _spare(a, maxi(1, int(dmg * refl)))
			a.hp = maxi(1 if is_guest(a) else 0, a.hp - rd)
			_float_text(a, "-%d" % rd, Color("#ff9070"))
			_refresh()
			await msg("%s is hurt by the thorns!" % a.nickname, 0.6)
	if t.passives.has("Fury") and t.hp > 0 and randf() < 0.3:
		await _buff(t, {"atk": 1})
	return dmg


func _heal(healer, t, pct: float) -> void:
	if t.hp <= 0:
		return
	if t.status == "haunt":
		await msg("%s is haunted and can't be healed!" % t.nickname, 0.7)
		return
	var mult := 1.0
	if healer.passives.has("Healing Tide"):
		mult += 0.25
	mult += float(healer.gear_fx("heal_boost", 0.0))
	var amt := maxi(1, int(t.max_hp() * pct * mult))
	var before: int = t.hp
	t.hp = mini(t.max_hp(), t.hp + amt)
	Sfx.play("heal")
	_float_text(t, "+%d" % (t.hp - before), Color("#70ff90"))
	_refresh()
	await msg("%s recovered %d HP." % [t.nickname, t.hp - before], 0.65)


func _buff(t, changes: Dictionary, quiet_fail := false) -> void:
	if t.hp <= 0:
		return
	var stages: Dictionary = _st(t)["stages"]
	for k in changes:
		var v: int = int(changes[k])
		var before: int = stages.get(k, 0)
		stages[k] = clampi(before + v, -3, 3)
		var name: String = STAGE_NAMES.get(k, k)
		if stages[k] == before:
			if not quiet_fail:
				await msg("%s's %s won't go any %s!" % [t.nickname, name, "higher" if v > 0 else "lower"], 0.55)
			continue
		Sfx.play("buff" if v > 0 else "debuff")
		_refresh()
		var how := ("sharply rose" if v >= 2 else "rose") if v > 0 else ("harshly fell" if v <= -2 else "fell")
		await msg("%s's %s %s!" % [t.nickname, name, how], 0.6)


func _inflict(t, status: String, announce := false) -> void:
	if t.hp <= 0 or is_guest(t) or (tutorial and _st(t)["side"] == "ally"):
		return
	if t.status != "":
		if announce:
			await msg("But %s is already %s!" % [t.nickname, MoveDB.STATUS_NAMES.get(t.status, t.status).to_lower()], 0.6)
		return
	if (t.passives.has("Phantom") and status != "haunt") or int(_st(t)["wraith"]) > 0:
		if announce:
			await msg("%s is unaffected!" % t.nickname, 0.6)
		return
	if t.passives.has("Purity") and status in ["burn", "poison"]:
		if announce:
			await msg("%s's Purity protects it!" % t.nickname, 0.6)
		return
	t.status = status
	var turns := {"sleep": randi_range(1, 3), "confuse": randi_range(2, 4), "fear": 2, "blind": 3, "shock": 3,
		"burn": 4, "poison": 5, "haunt": 4, "stun": 1}
	t.status_turns = int(turns.get(status, 3))
	Sfx.play("debuff")
	_refresh()
	var texts := {"burn": "%s was burned!", "poison": "%s was poisoned!", "sleep": "%s fell asleep!",
		"shock": "%s is paralyzed!", "blind": "%s was blinded!", "confuse": "%s became confused!",
		"fear": "%s is terrified!", "stun": "%s was stunned!", "haunt": "%s is haunted by a curse!"}
	await msg(texts.get(status, "%s is affected!") % t.nickname, 0.7)


func _end_round() -> void:
	for b in _all_active():
		var s := _st(b)
		var mx: int = b.max_hp()
		match b.status:
			"burn":
				await _tick_damage(b, maxi(1, mx / 16), "%s is hurt by its burn!")
			"poison":
				await _tick_damage(b, maxi(1, mx / 10), "%s is hurt by poison!")
			"haunt":
				await _tick_damage(b, maxi(1, mx / 8), "The curse saps %s's life!")
		if b.hp > 0 and b.status != "haunt":
			var h := 0
			if int(s["regen"]) > 0:
				h += maxi(1, mx / 8)
			if b.passives.has("Regenerate"):
				h += maxi(1, mx / 16)
			if h > 0 and b.hp < mx:
				b.hp = mini(mx, b.hp + h)
				_float_text(b, "+%d" % h, Color("#70ff90"))
				_refresh()
				await msg("%s regenerated some HP." % b.nickname, 0.5)
		if b.status in ["burn", "poison", "haunt", "blind", "shock", "confuse", "fear"]:
			b.status_turns -= 1
			if b.status_turns <= 0 and b.hp > 0:
				var old: String = MoveDB.STATUS_NAMES.get(b.status, b.status)
				b.status = ""
				_refresh()
				await msg("%s is no longer %s." % [b.nickname, old.to_lower()], 0.55)
		for k in ["taunt", "counter", "regen", "wraith"]:
			s[k] = maxi(0, int(s[k]) - 1)
		s["vanish"] = false
		var cds: Dictionary = s["cd"]
		for mv in cds.keys():
			cds[mv] = int(cds[mv]) - 1
			if cds[mv] <= 0:
				cds.erase(mv)
	_refresh()
	await _handle_faints()
	_check_end()


func _tick_damage(b, d: int, text: String) -> void:
	d = _spare(b, d)
	b.hp = maxi(0, b.hp - d)
	_hit_fx(b, false)
	_float_text(b, "-%d" % d, Color("#c080ff"))
	_refresh()
	await msg(text % b.nickname, 0.6)
