extends "res://scripts/battle/battle_actions.gd"
## Part of battle.gd: the temple guardians, summons and effects.



## The song that captures this battle's guardian ("" outside a guardian battle).
func _guardian_song() -> String:
	return String(WorldDB.TEMPLES[guardian_tk]["song"]) if guardian_tk != "" else ""


## A guardian worn down to nothing rises again: it can only be captured.
func _guardian_rises(b) -> void:
	b.hp = maxi(1, int(b.max_hp() * 0.3))
	Sfx.play("growl")
	if nodes.has(b):
		_hit_fx(b, true)
	_float_text(b, "RISES", Color(String(WorldDB.TEMPLES[guardian_tk]["glow"])))
	_refresh()
	await msg("%s won't fall! It rises again, its strength fading..." % b.nickname, 1.0)
	if GameState.knows_song(_guardian_song()):
		await msg("Now's your chance: play the %s!" % SongDB.song_name(_guardian_song()), 0.9)


## Returns the row's action (see _flute_flow): with more than one action the song reaches the guardian in its turn.
func _guardian_song_flow(song: String) -> Dictionary:
	flute_used = true
	_set_acting("trainer_self")
	await msg("You raise your flute and play the %s to %s..." % [SongDB.song_name(song), guardian_b.nickname], 0.8)
	var r: Dictionary = await UI.flute_ex(song, "Winning over %s  —  the cleaner you play, the surer it is" % guardian_b.nickname, {"base": true})
	_battle_music()
	var acc := float(r["acc"])
	if _trainer_action_count() > 1:
		return {"type": "guardian_song", "acc": acc, "prio": 9, "played": true}
	await _song_fx(PLAYER_POS, [guardian_b], true, acc < SongDB.FLAT_ACCURACY)
	await _guardian_capture(acc)
	return {"type": "flute"}


## The temple's song reaches the guardian: a weakened guardian that hears it well is captured, ending the battle.
func _guardian_capture(acc: float) -> void:
	var t = guardian_b
	if t == null or t.hp <= 0:
		return
	_camera_shot("capture", t)
	await _note_effect(t)
	var chance := 0.0
	if acc >= SongDB.FLAT_ACCURACY and t.hp_ratio() <= GUARDIAN_CAPTURE_HP:
		chance = clampf(0.55 + acc * 0.35 + (GUARDIAN_CAPTURE_HP - t.hp_ratio()) * 0.8, 0.0, 1.0)
	if randf() >= chance:
		Sfx.play("fail")
		if acc < SongDB.FLAT_ACCURACY:
			await msg("The song falls apart, and %s roars over it!" % t.nickname, 1.1)
		elif t.hp_ratio() > GUARDIAN_CAPTURE_HP:
			# (a song chosen ahead of the blows that were meant to wear it down)
			await msg("%s is still too strong to listen." % t.nickname, 1.2)
		else:
			await msg("%s shakes its head... It isn't won over yet! (%d%% chance)" % [t.nickname, int(chance * 100)], 1.2)
		return
	var glow := Color(String(WorldDB.TEMPLES[guardian_tk]["glow"]))
	Sfx.play("capture")
	await msg("The %s fills the hall. %s lowers its great head..." % [SongDB.song_name(_guardian_song()), t.nickname], 1.2)
	if nodes.has(t):
		var n: Node3D = nodes[t]
		var fx := SummonFX.new()
		add_child(fx)
		fx.setup(self, guardian_tk, n.position, _toward("foe"), [])
		fx._ring_burst(n.position + Vector3(0, 0.1, 0), glow, 6.0, 0.8)
		fx._particles(n.position + Vector3(0, 1.0, 0), Color.WHITE, glow, 120, 1.2, Vector2(1.0, 4.0), 0.3,
			{"spread": 180.0, "radius": 1.2, "gravity": Vector3(0, 3.0, 0)})
		var tw := create_tween()
		tw.tween_property(n, "scale", n.scale * 1.15, 0.2)
		tw.tween_property(n, "scale", Vector3(0.02, 0.02, 0.02), 0.5).set_ease(Tween.EASE_IN)
		tw.tween_callback(n.hide)
		var lt := create_tween()
		lt.tween_interval(2.0)
		lt.tween_callback(fx.queue_free)
	UI.flash(glow, 2)
	await get_tree().create_timer(0.7).timeout
	var slot := foe_slots.find(t)
	if slot >= 0:
		foe_slots[slot] = null
	foes.erase(t)
	if not GameState.summons.has(guardian_tk):
		GameState.summons.append(guardian_tk)
	GameState.set_flag("guardian_" + guardian_tk)
	GameState.mark_seen(t)
	await msg("%s befriends you! You can summon it in battle now." % t.nickname, 1.2)
	await _award_xp(t)
	_refresh()
	result = "win"


## Choosing Summon: pick one of your summons, play its song, and (if it answers) it comes first this round.
## Returns the action, {"type": "none"} if the song failed (your turn is spent), or {} if you backed out.
func _summon_flow() -> Dictionary:
	var ids := []
	var items := []
	for tk in WorldDB.TEMPLES:
		if not GameState.summons.has(tk):
			continue
		var t: Dictionary = WorldDB.TEMPLES[tk]
		var sid: String = t["song"]
		ids.append(tk)
		items.append({"text": RaceDB.race_name(int(t["guardian"])), "right": String(t["element"]).to_upper(),
			"desc": "Play the %s to call it. It strikes every foe at once: hard, and harder still where its element is strong.\nOnce per battle, for one shield point." % SongDB.song_name(sid)})
	if ids.is_empty():
		return {}
	var c := 0
	if ids.size() > 1:
		c = await UI.choose("Call which summon?", items, {"anchor": "bottom_right", "width": 460, "margin": Vector2(20, 20), "font_size": 28})
		if c < 0:
			return {}
	var tk: String = ids[c]
	var song: String = WorldDB.TEMPLES[tk]["song"]
	var who := RaceDB.race_name(int(WorldDB.TEMPLES[tk]["guardian"]))
	_set_acting("trainer_self")
	await msg("You raise your flute and play the %s..." % SongDB.song_name(song), 0.7)
	var r: Dictionary = await UI.flute_ex(song, "Summoning %s  —  play its song through to call it" % who, {"lesson": tutorial, "base": true})
	_battle_music()
	var acc := float(r["acc"])
	# the song goes out to the foes the summon will strike
	await _song_fx(PLAYER_POS, _alive(foe_slots), true, acc < SongDB.FLAT_ACCURACY)
	if acc < SongDB.FLAT_ACCURACY:
		Sfx.play("fail")
		await msg("The song falters... %s doesn't answer." % who, 1.1)
		_set_acting(null)
		return {"type": "none"}
	summoned = true
	GameState.shield -= 1
	Sfx.play("shield")
	_shield_pulse(shield_bubble)
	_update_shield()
	_refresh()
	await msg("%s hears your call! (one shield point spent)" % who, 0.9)
	_set_acting(null)
	# with more than one action it takes its turn in the order chosen
	return {"type": "summon", "el": tk, "acc": acc, "prio": 9 if _trainer_action_count() > 1 else 11}


## The summon arrives beside the foes and strikes every one of them for about half its HP (more where its element is
## strong, a little more for a better performance). Bosses' beasts and guardians are left standing.
func _do_summon(a: Dictionary) -> void:
	var tk: String = a["el"]
	var acc := float(a.get("acc", 0.9))
	var t: Dictionary = WorldDB.TEMPLES[tk]
	var who := RaceDB.race_name(int(t["guardian"]))
	var targets := _alive(foe_slots)
	if targets.is_empty():
		return
	var hits := []
	for f in targets:
		hits.append(_target_point(f))
	# it looms up behind the foes, facing them and you
	var d := _toward("ally")
	var where := FOE_CENTER + d * (3.8 if guardian_tk != "" else 2.2)
	var fx := SummonFX.new()
	add_child(fx)
	fx.setup(self, tk, where, -d, hits)
	await msg("%s answers your song!" % who, 0.4)
	await fx.arrive()
	var landed := [false]
	var strike := func() -> void:
		landed[0] = true
	await fx.attack(strike)
	var el: String = t["element"]
	for f in targets:
		if f.hp <= 0 or not _active(f):
			continue
		var eff := Elements.multiplier(el, _guard_el(f))
		var dmg := maxi(1, int(f.max_hp() * 0.5 * (0.8 + 0.2 * acc) * eff * randf_range(0.95, 1.05)))
		if is_boss() or f == guardian_b:
			dmg = mini(dmg, f.hp - 1)
		await _deal(null, f, {"dmg": maxi(0, dmg), "eff": eff, "crit": false, "pierce": true})
	await fx.leave()


## The summon's camera: pulled back and lifted so the summon at `at` and the foes are both in shot.
func summon_cam(at: Vector3, size: float) -> void:
	var back := (_cam_pos() - _cam_look()).normalized()
	summon_look = FOE_CENTER.lerp(at, 0.45) + Vector3(0, 1.3 + minf(size, 7.0) * 0.14, 0)
	summon_pos = summon_look + back * (13.5 + minf(size, 8.0) * 1.5)
	_camera_shot("summon")
	# Summons own the frame; even brief HP tags wait until the cinematic ends.
	floating.visible = false


func summon_release() -> void:
	_camera_shot("return")
	floating.visible = true


func summon_shake(amount: float) -> void:
	summon_shake_amt = maxf(summon_shake_amt, amount)


## Dims the stage's light to `k` of its usual (1 = back to normal).
func summon_dim(k: float) -> void:
	if stage_env == null or _stage_light.is_empty():
		return
	var tw := create_tween().set_parallel()
	tw.tween_property(stage_env, "ambient_light_energy", float(_stage_light[0]) * k, 0.5)
	if stage_sun != null:
		tw.tween_property(stage_sun, "light_energy", float(_stage_light[1]) * k, 0.5)
	if stage_rim != null:
		tw.tween_property(stage_rim, "light_energy", float(_stage_light[2]) * k, 0.5)


func summon_flash(c: Color) -> void:
	UI.flash(c, 1)


func _handle_faints() -> void:
	var groups := [["ally", ally_ring.values()], ["foe", foe_ring.values() if not wild else foe_slots.duplicate()]]
	for g in groups:
		var team: String = g[0]
		for b in g[1]:
			if b == null or b.hp > 0:
				continue
			var s := _st(b)
			if s["down"]:
				continue
			if b == guardian_b:
				await _guardian_rises(b)
				continue
			if b.gear_fx("phoenix", false) and not s["phoenix"]:
				s["phoenix"] = true
				b.hp = maxi(1, b.max_hp() / 4)
				Sfx.play("heal")
				_refresh()
				await msg("%s's Phoenix Plume blazes! It rises again!" % b.nickname, 1.0)
				continue
			s["down"] = true
			_camera_shot("knockout", b)
			var beaten_foe: bool = team == "foe"
			# the Codex's face: glad when a foe goes down, sad when one of yours does
			Codex.react("excited" if beaten_foe else "sad", 3.0)
			# Ring beasts on either side remain lying on their pads. Only defeated wild beasts leave the field.
			Sfx.play("defeat" if beaten_foe else "faint")
			if nodes.has(b):
				var n: Node3D = nodes[b]
				var tw := create_tween()
				if beaten_foe and wild:
					var h := float(n.get_meta("height"))
					_smoke_puff(n.position + Vector3(0, h * 0.45, 0), clampf(h, 0.8, 2.4))
					tw.tween_property(n, "scale", n.scale * 1.15, 0.06)
					tw.tween_property(n, "scale", Vector3(0.01, 0.01, 0.01), 0.14).set_ease(Tween.EASE_IN)
					tw.tween_callback(n.hide)
				else:
					tw.kill()
					_lie_down(b)
			await msg("%s fainted!" % b.nickname, 0.8)
			if beaten_foe and wild:
				var i := foe_slots.find(b)
				if i >= 0:
					foe_slots[i] = null
				if nodes.has(b):
					nodes[b].queue_free()
					nodes.erase(b)
			_refresh()
			if beaten_foe:
				_roll_egg(b)
				await _award_xp(b)


func _roll_egg(b) -> void:
	# A whole encounter can leave at most one egg, including guaranteed drops.
	if not drops.is_empty():
		return
	if not wild or RaceDB.is_robot(b.race) or RaceDB.is_legendary(b.race):
		return
	if b.ghost and not GameState.flag("ghost_merge"):
		return
	# (the first lone wild beast after Uncle Rafe's lessons always leaves one: Story.wild_battle "sure_egg")
	if cfg.get("sure_egg", false) or randf() < GameState.egg_chance():
		# (an egg of its line's first form: a Cinderex leaves an Embit's egg)
		drops.append({"race": RaceDB.first_form(b.race), "ghost": b.ghost, "name": b.nickname})


func _award_xp(foe) -> void:
	var base := RaceDB.xp_yield(foe.race) * float(foe.level) / 8.0
	if not wild:
		base *= 1.5
	if GameState.lucky_battles > 0:
		base *= 1.5
	for b in GameState.party:
		if b.hp <= 0:
			continue
		var share := 1.0 if participants.has(b) else 0.5
		var amt := int(base * share * (1.0 + float(b.gear_fx("xp", 0.0)) + GameState.gear_fx("xp")))
		if lesson.has("level"):
			amt = maxi(0, b.xp_for_level(int(lesson["level"])) - b.xp - int(pending_xp.get(b, 0)))
			if amt == 0:
				continue
		if b.level <= 3:
			amt = maxi(amt, 4)
		if b.at_cap():
			continue
		pending_xp[b] = int(pending_xp.get(b, 0)) + amt


## Switch away from the arena once, before any post-battle film can be dismissed.
func _reward_film(kind: String, before: Dictionary, after := {}, egg := {}) -> void:
	if not _reward_film_started:
		_reward_film_started = true
		reward_film_started.emit()
	await UI.beast_cinematic(kind, before, after, egg)


## Resolve each beast in party order. Growth cannot heal or change a model in the middle of a round.
func _finish_growth() -> void:
	# (one notice for the whole party instead of one per beast; gear can nudge a beast's share, so name the biggest)
	var party_xp := 0
	for b in GameState.party:
		if participants.has(b):
			party_xp = maxi(party_xp, int(pending_xp.get(b, 0)))
	if party_xp > 0:
		await msg("Your party gained %d XP." % party_xp, 0.5)
	for b in GameState.party:
		var amt := int(pending_xp.get(b, 0))
		if amt <= 0:
			continue
		# (called by its old name until it grows into its next form: "Cinderex grew to Lv 40!", "Cinderex grew into
		# Pyrosaur!")
		var who: String = b.nickname
		var events: Array = b.gain_xp(amt)
		for e in events:
			if e["type"] == "evolve":
				who = e["from"]
				break
		for e in events:
			match e["type"]:
				"level":
					await _reward_film("level", e["before"], e["look"])
					_refresh()
				"evolve":
					await _reward_film("evolve", e["before"], e["after"])
					_remodel(b)
					who = e["to"]
					GameState.caught[str(e["after"]["race"])] = true
					GameState.seen[str(e["after"]["race"])] = true
				"learn":
					var mn: String = MoveDB.get_move(e["move"])["name"]
					if e["active"]:
						await msg("%s learned %s!" % [who, mn], 0.8)
					else:
						await Menus.decide_learn(b, e["move"])
				"cap":
					await msg("%s reached its level limit! Merge it at a Beast Center to grow stronger." % who, 1.6)
	pending_xp.clear()


## Wild beasts beyond the first three step up as others fall. (Ring battles have no bench: everyone is on the ring.)
func _refill() -> void:
	if not wild:
		return
	for i in 3:
		if foe_slots[i] != null:
			continue
		for f in foes:
			if f.hp > 0 and not foe_slots.has(f):
				foe_slots[i] = f
				_spawn(f, "foe", i)
				_refresh()
				await msg("Another %s joins the fight!" % f.nickname, 0.8)
				break


func _finish() -> void:
	GameState.ring_side = ally_side
	match result:
		"win":
			_camera_shot("victory")
			Sfx.music("victory")
			# the Codex celebrates: excited, bouncing
			Codex.react("excited", 4.5, true)
			# At the level cap there may be no reward messages to hold the victory shot on screen.
			if wild and pending_xp.is_empty() and drops.is_empty():
				await msg("You won!", 0.75)
			if not wild:
				if not trainer.get("guardian", false):
					await msg("You defeated %s %s!" % [trainer.get("cls", "Trainer"), trainer.get("name", "")])
				var dl = trainer.get("defeat", "")
				if typeof(dl) == TYPE_STRING and dl != "":
					await msg("%s: \"%s\"" % [trainer.get("name", ""), dl], 1.4)
				var gold: int = trainer.get("reward", 0)
				if gold <= 0:
					for f in foes:
						gold += f.level * 22
				if GameState.lucky_battles > 0:
					gold = int(gold * 1.5)
				GameState.gold += gold
				await msg("You received %d gold." % gold)
				await _trainer_xp()
			if GameState.lucky_battles > 0:
				GameState.lucky_battles -= 1
			if not cfg.get("autoplay", false) or UI.auto:
				for sid in heard_songs:
					if not GameState.knows_song(sid):
						await _learn_heard_song(sid)
		"lose":
			Codex.react("sad", 4.0)
			await msg("Everything goes dark...")
			await msg("You were carried to the nearest Beast Center.", 1.2)
		"forfeit":
			await msg("You forfeited the battle.", 0.9)
	await _finish_growth()
	if result != "lose":
		for d in drops:
			# each egg has its own short film, like a level-up's (beast_cinematic.gd "egg")
			GameState.add_egg(int(d["race"]), bool(d["ghost"]))
			var found: Dictionary = GameState.eggs.back()
			await msg("%s left something behind..." % d["name"], 0.7)
			await _reward_film("egg", {"name": String(d["name"])}, {}, found)
			await msg("You found %s %s!" % ["an" if GameState.egg_name(found).substr(0, 1) in ["A", "E", "I", "O", "U"] else "a", GameState.egg_name(found)], 0.9)
		if not drops.is_empty():
			await Codex.chime("eggs")
		if cfg.get("sure_egg", false) and result == "win":
			GameState.set_flag("flute_lesson_done")
	# (tapped during the last film: it answers before the battle closes)
	await _codex_gate()
	for b in GameState.party:
		b.status = ""
		b.status_turns = 0
	if is_instance_valid(hud):
		hud.queue_free()


## Trainer XP for beating a trainer: their beasts' levels, more for bosses and arena opponents.
func _trainer_xp() -> void:
	if tutorial:
		return
	var xp := 0
	for f in foes:
		xp += int(f.level)
	xp = int(xp * (1.5 if trainer.get("arena", false) else 1.0) * (2.0 if is_boss() else 1.0))
	var before_slots := GameState.slot_cap()
	var before_shield := GameState.shield_cap()
	var gained := GameState.add_trainer_xp(xp)
	await msg("You gained %d trainer XP." % xp, 0.6)
	if gained > 0:
		Sfx.play("levelup")
		await msg("You're now a Lv %d trainer!" % GameState.trainer_level, 1.0)
		if GameState.slot_cap() > before_slots or GameState.shield_cap() > before_shield:
			await msg("Volt at Sparkwire Electronics in Bellerive can now fit you with %s." % ("another beast slot and a shield point" if GameState.slot_cap() > before_slots and GameState.shield_cap() > before_shield
				else ("another beast slot" if GameState.slot_cap() > before_slots else "another shield point")), 1.4)


## How many shield points a rival trainer has: none for the weakest, more for strong trainers and bosses. A shielded
## one holds a point more for each action of yours past the first, so an open trainer still lasts more than a turn.
func _trainer_shield() -> int:
	var sh := _rank_shield()
	return sh + _trainer_action_count() - 1 if sh > 0 else 0


func _rank_shield() -> int:
	if trainer.has("shield"):
		return int(trainer["shield"])
	if tutorial:
		return 0
	var top := 0
	for f in foes:
		top = maxi(top, int(f.level))
	var sh := 0 if top < 12 else (1 if top < 30 else 2)
	if is_boss() or trainer.get("guardian", false):
		sh += 1
	return mini(sh, 4)


## What a beast is drawn with on the field: its rig, or its old model (a legendary's, a robot's); null off it.
func _model(b) -> Node3D:
	if not nodes.has(b) or not is_instance_valid(nodes[b]):
		return null
	var h: Node3D = nodes[b].get_node_or_null("Model")
	return h.get_child(0) as Node3D if h != null and h.get_child_count() > 0 else null


## A move cast (beast_model.gd pose_cast): the shot on the caster as its glow gathers and it lets go, then a cut to
## where it lands (on whoever it's aimed at, or all of a side; none on itself), the glow streaking in from the caster's
## side. _apply_move bursts it on each one it reaches (_cast_land), and their hits and numbers land with it.
func _cast(b, m: Dictionary, targets: Array) -> void:
	var el := String(m["el"])
	_casting = true
	_cast_col = Elements.color(el) if el != "neutral" else Color(1.0, 0.97, 0.9)
	_cast_soft = _team(b) == _team(targets[0]) if typeof(targets[0]) != TYPE_STRING else false
	_camera_shot("cast", b)
	var wind := BeastModel.pose_cast(_model(b), _cast_col)
	await get_tree().create_timer(wind).timeout
	Sfx.play(String(CAST_SOUND.get(el, "buff")))
	var onto := targets.filter(func(t): return typeof(t) != TYPE_STRING and t != b and nodes.has(t))
	# (the glow let go, seen leaving before the cut)
	await get_tree().create_timer(0.24).timeout
	if onto.is_empty():
		return
	_camera_shot("impact", onto[0] if onto.size() == 1 else onto)
	var streak := 0.16
	for t in onto:
		_cast_streak(b, t, streak)
	await get_tree().create_timer(streak).timeout


## The cast's glow flying in to `t` from the caster's side, gone as it reaches it (the burst is _cast_land's).
func _cast_streak(b, t, time: float) -> void:
	var to = _ref_pos(t)
	var from = _ref_pos(b)
	if to == null or from == null:
		return
	var h := _ref_height(t)
	var end: Vector3 = to + Vector3.UP * h * 0.55
	var dir: Vector3 = (to - from)
	dir.y = 0.0
	dir = dir.normalized()
	var orb: Node3D = CastGlow.new()
	add_child(orb)
	orb.position = end - dir * (1.6 + h * 0.6) + Vector3.UP * 0.25
	orb.scale = Vector3.ONE * clampf(h, 0.8, 1.8) * 1.4
	orb.begin(_cast_col)
	orb.gather(1.0)
	var tw := create_tween()
	tw.tween_property(orb, "position", end - dir * 0.15, time).set_ease(Tween.EASE_IN)
	tw.tween_callback(orb.queue_free)


## A cast landing on `t` (_apply_move): a burst in its colour (rising motes, for a kindly one), or one off to its side
## where it missed.
func _cast_land(t, miss := false) -> void:
	if not _casting:
		return
	var at = _ref_pos(t)
	if at == null:
		return
	var h := _ref_height(t)
	var spot: Vector3 = at + Vector3.UP * h * 0.55
	if miss:
		spot += cam.global_basis.x * (0.5 + h * 0.3)
	CastGlow.burst(self, spot, _cast_col, clampf(h, 0.8, 2.0) * (1.4 if not _cast_soft else 1.0), _cast_soft)


func _lunge(b, attack: bool) -> void:
	if not nodes.has(b):
		return
	var n: Node3D = nodes[b]
	var start := n.position
	var rig := _rig(b)
	if attack and rig != null:
		# its own attack (beast_rig.gd): rearing back, then lunging at the foe, its model leaping that way with it; the
		# move goes on as the blow lands, while it springs back and settles
		rig.attack()
		var h: Node3D = n.get_node("Model")
		var rest := Vector3(0, float(n.get_meta("lift")), 0)
		var hit := Rig.ATTACK_TIME * Rig.HIT_AT
		var lt := create_tween()
		lt.tween_interval(hit * 0.65)
		lt.tween_property(h, "position", rest + n.basis.inverse() * (_toward(_team(b)) * 0.55 + Vector3(0, 0.08, 0)), hit * 0.35).set_ease(Tween.EASE_IN)
		lt.tween_interval(0.1)
		lt.tween_property(h, "position", rest, 0.3).set_trans(Tween.TRANS_SINE)
		await get_tree().create_timer(hit).timeout
		return
	var tw := create_tween()
	if attack:
		tw.tween_property(n, "position", start + _toward(_team(b)) * 0.65 + Vector3(0, 0.15, 0), 0.1)
		tw.tween_property(n, "position", start, 0.12)
	else:
		tw.tween_property(n, "position", start + Vector3(0, 0.35, 0), 0.12)
		tw.tween_property(n, "position", start, 0.12)
	await tw.finished


## A hit landing on `b` (the frame its number appears): a flash, and its hit pose (beast_model.gd): knocked back `k`
## (0..1) as hard as it was, heavier if `big` (a critical or extra effective hit), or a quick block.
func _hit_fx(b, big: bool, k := 0.3, blocked := false) -> void:
	if not nodes.has(b):
		return
	var n: Node3D = nodes[b]
	var flash: StandardMaterial3D = n.get_meta("flash")
	var tw := create_tween()
	tw.tween_property(flash, "albedo_color", Color(1, 1, 1, 0.85), 0.05)
	tw.tween_property(flash, "albedo_color", Color(1, 0.3, 0.3, 0.5), 0.08)
	tw.tween_property(flash, "albedo_color", Color(1, 1, 1, 0.0), 0.14)
	if blocked:
		BeastModel.pose_block(_model(b))
	else:
		BeastModel.pose_hit(_model(b), k, big)


## Whether a cast's cut to where it lands (the camera's "impact" shot) is on `t` now, or about to be.
func _impact_on(t) -> bool:
	if camera_director == null:
		return false
	var on = null
	if camera_director.shot == "impact":
		on = camera_director.source
	elif camera_director.pending == "impact":
		on = camera_director.pending_source
	else:
		return false
	return (on is Array and (on as Array).has(t)) or (not on is Array and is_same(on, t))


## A cloud of soft grey round puffs that swell, drift up and fade (a beaten foe vanishing). `size` ~ the beast's height.
func _smoke_puff(pos: Vector3, size: float) -> void:
	for layer in 2:
		var p := CPUParticles3D.new()
		var ball := SphereMesh.new()
		ball.radius = (0.3 if layer == 0 else 0.14) * size
		ball.height = ball.radius * 2.0
		ball.radial_segments = 12
		ball.rings = 6
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 1.0
		ball.material = mat
		p.mesh = ball
		p.amount = 22 if layer == 0 else 16
		p.one_shot = true
		p.explosiveness = 0.92
		p.lifetime = 0.8 if layer == 0 else 0.6
		p.local_coords = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.4 * size
		p.spread = 180.0
		p.initial_velocity_min = 0.5 * size
		p.initial_velocity_max = (1.6 if layer == 0 else 2.4) * size
		p.damping_min = 2.0
		p.damping_max = 3.0
		p.gravity = Vector3(0, 0.7, 0)
		p.angular_velocity_min = -180.0
		p.angular_velocity_max = 180.0
		p.scale_amount_min = 0.7
		p.scale_amount_max = 1.3
		var grow := Curve.new()
		grow.add_point(Vector2(0.0, 0.45))
		grow.add_point(Vector2(0.35, 1.0))
		grow.add_point(Vector2(1.0, 1.15))
		p.scale_amount_curve = grow
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 0.95))
		fade.set_color(1, Color(0.72, 0.72, 0.78, 0.0))
		fade.add_point(0.45, Color(0.9, 0.9, 0.93, 0.85))
		p.color_ramp = fade
		p.position = pos
		add_child(p)
		p.emitting = true
		get_tree().create_timer(1.4).timeout.connect(p.queue_free)


func _float_text(b, text: String, col: Color) -> void:
	if OS.has_feature("editor") and "--battle-log" in OS.get_cmdline_user_args():
		print("  |   %s %s (HP %d/%d)" % [b.nickname, text, b.hp, b.max_hp()])
	if not nodes.has(b):
		return
	var n: Node3D = nodes[b]
	var l := Label3D.new()
	l.text = text
	# damage and healing numbers in the body font
	l.font = UIKit.font_body()
	l.font_size = 64
	l.outline_size = 14
	l.modulate = col
	l.pixel_size = 0.009
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = n.position + Vector3(0, float(n.get_meta("height")) + 0.1, 0.3)
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", l.position.y + 0.9, 0.8)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.tween_callback(l.queue_free)
