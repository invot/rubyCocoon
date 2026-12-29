extends "res://scripts/ui/modal.gd"
## Round commands drive the anchored 3D selection and floating_hud.gd. The rules stay independent of presentation.
##   ◄ / ►  change the chosen actor's action: your own, or the beast's move (the side's element, neutral or Defend)
##   A       open Attack or confirm a choice; then every move aimed at someone has its target picked, even with just one to aim at: ◄ / ►
##           choose it (a foe on the side facing you, or their trainer when the middle of that side is down) and A
##           confirms. A move that hits them all shows them all, for A to confirm. Move (a beast steps over to another
##           slot) picks the slot with ▲ / ▼ (or ◄ / ►).
##   B       go back a step
##   ▲ / ▼   move between the beasts; ▲ on the top beast (or on your trainer, once your action is chosen) turns the
##           ring anticlockwise, ▼ on the bottom one clockwise (to the next side with a beast standing on it; the
##           beasts' choices are then made afresh)
## You choose your own actions first (one row each: GameState.trainer_actions, more with crests, never the same one
## twice, and Watch ends them), then each beast's move and target, from the top. When every standing beast has
## its move, the round begins. The floating controls and 3D beasts can be tapped too. In a lesson
## (info.lesson) each actor has one thing to pick: ◄ ► stay on it, and the hint says why.
##
## rows (built by battle.gd) keep their state, so the panel can close for a sub-menu (items, the flute) or a turn of
## the ring and open again where it left off. done emits {"kind": "go"} when everything is chosen, {"kind": "rotate",
## "dir": -1 / 1}, or {"kind": "sub", "row": i} (the chosen option needs battle.gd's own menu).
## rows, yours first: [{kind: "trainer" | "beast", beast, options: [{label, target, disabled, desc, sub, move, cost}], sel, done,
##         target_sel, targets: [{label, ref}], target_all (the move hits every target), pick_kind,
##         attack_parent (options and selection while inside Attack), status: "" | "down" | "empty", locked}]
## info: {up, down, prompt, lesson}; hooks: {render: Callable(rows, focus, picking), hint: Callable(text), point: Callable(ref),
##        option: Callable(row, option) (the action or move now highlighted, for battle.gd's pinned control),
##        info: Callable(row, option, picking, text) -> String (the top bar's explanation, built from the hint `text`),
##        stage, floating (3D picking and anchored tap targets)}

var rows: Array = []
var info: Dictionary = {}
var focus := 0
var picking := false
var targets_for: Callable
var hooks: Dictionary = {}
var _accept_frame := -1
var _tapped_ref = null
var _teaching := false


func setup(_rows: Array, _info: Dictionary, _focus: int, _targets_for: Callable, _hooks: Dictionary) -> Control:
	rows = _rows
	info = _info
	focus = clampi(_focus, 0, rows.size() - 1)
	mark_used(rows, GameState.trainer_mp)
	var n := trainer_count(rows)
	# never open on a beast that can't act (fainted, empty pad, sitting out a practice): the next one that can, else you
	if focus >= n and rows[focus].get("status", "") != "":
		var to := _open_trainer_row()
		for i in range(1, rows.size() - n + 1):
			var k := n + posmod(focus - n + i, rows.size() - n)
			if rows[k].get("status", "") == "" and not rows[k].get("done", false):
				to = k
				break
		focus = to
	# (and never on one, or on a later action of yours, while an earlier action of yours is still to choose)
	if not _row_enabled(focus):
		focus = _open_trainer_row()
	_settle()
	targets_for = _targets_for
	hooks = _hooks
	return self


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_point_row()
	_redraw()


## Raw presses are handled once; discard the mirrored mouse/touch event. Touch clusters own their enlarged zones.
func _input(ev: InputEvent) -> void:
	if closed or UI.stack.is_empty() or UI.stack.back() != self or ev.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var at: Vector2
	if ev is InputEventScreenTouch and ev.pressed:
		at = ev.position
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		at = ev.position
	else:
		return
	# (the touch pad's zones, and the Codex's head and Skip lesson button, take their own presses)
	if UI.touch_blocks(at) or preload("res://scripts/ui/codex.gd").hit(at):
		return
	get_viewport().set_input_as_handled()
	var floating = hooks.get("floating", null)
	var zone: String = floating.hit_menu(at) if floating != null else ""
	if zone != "":
		if zone != "consume":
			_bar_tapped(focus, zone)
		return
	var stage = hooks.get("stage", null)
	if stage == null:
		return
	if picking:
		var targets: Array = rows[focus].get("targets", [])
		var refs := targets.map(func(t): return t["ref"])
		var ref = stage.pick_ref(at, refs)
		if ref == null:
			return
		var j := refs.find(ref)
		if is_same(_tapped_ref, ref) and (j == int(rows[focus].get("target_sel", 0)) or rows[focus].get("target_all", false)):
			_confirm()
		else:
			_tapped_ref = ref
			rows[focus]["target_sel"] = j
			Sfx.play("select")
			_point_row()
			_redraw()
	else:
		var refs := rows.map(func(r): return "trainer_self" if r["kind"] == "trainer" else r.get("beast", null))
		var ref = stage.pick_ref(at, refs)
		if ref != null:
			var to := refs.find(ref)
			if rows[to]["kind"] == "trainer":
				# your model stands for all your rows: from a beast back to your latest one
				if rows[focus]["kind"] == "trainer":
					return
				for k in trainer_count(rows):
					if _row_enabled(k):
						to = k
			_focus_row(to)


func _redraw() -> void:
	mark_used(rows, GameState.trainer_mp)
	if hooks.has("render"):
		(hooks["render"] as Callable).call(rows, focus, picking)
	if hooks.has("option"):
		var row: Dictionary = rows[focus]
		var opts: Array = row.get("options", [])
		(hooks["option"] as Callable).call(row, opts[clampi(int(row.get("sel", 0)), 0, opts.size() - 1)] if not picking and not opts.is_empty() else {})
	var text := ""
	if not picking and focus < trainer_count(rows) and not rows[focus].get("done", false):
		text = String(info.get("prompt", ""))
	var current: Dictionary = rows[focus]
	var options: Array = current.get("options", [])
	if not picking and not options.is_empty():
		var opt: Dictionary = options[int(current.get("sel", 0))]
		text = String(opt.get("note", ""))
		if text == "":
			text = String(opt.get("desc", text)).replace("\n", " ")
	if picking:
		text = "▲ ▼ Choose a pad · A: Move · B: Back" if current.get("pick_kind", "") == "slot" else "◄ ► Aim · A: Confirm · B: Back"
	if hooks.has("info"):
		text = (hooks["info"] as Callable).call(current, options[clampi(int(current.get("sel", 0)), 0, options.size() - 1)] if not picking and not options.is_empty() else {}, picking, text)
	_hint(text)


func _hint(text: String) -> void:
	if hooks.has("hint"):
		(hooks["hint"] as Callable).call(text)


## Each of your actions opens once the ones before it are chosen (none after Watch); the beasts' choices once
## yours are all made.
func _row_enabled(i: int) -> bool:
	if i >= trainer_count(rows):
		return trainer_done(rows)
	for j in i:
		if not rows[j].get("done", false) or (watches(rows[j]) and not rows[i].get("locked", false)):
			return false
	return true


# ---------------------------------------------------------------- your actions
## Your own rows come first, one for each action you get this turn, then the beasts'.
static func trainer_count(of_rows: Array) -> int:
	var n := 0
	while n < of_rows.size() and of_rows[n].get("kind", "") == "trainer":
		n += 1
	return n


static func _chosen(row: Dictionary) -> Dictionary:
	var options: Array = row.get("options", [])
	return options[clampi(int(row.get("sel", 0)), 0, options.size() - 1)] if not options.is_empty() else {}


## Watching ends your actions for the turn.
static func watches(row: Dictionary) -> bool:
	return row.get("done", false) and String(_chosen(row).get("id", "")) == "watch"


## Whether all your actions for the turn are chosen.
static func trainer_done(of_rows: Array) -> bool:
	for i in trainer_count(of_rows):
		if not of_rows[i].get("done", false):
			return false
		if watches(of_rows[i]):
			break
	return true


## What counts as the same action: the weapon's plain shot and each of its elemental attacks are their own.
static func action_key(o: Dictionary) -> String:
	var id := String(o.get("id", ""))
	return id + ":" + String(o["spell"]) if o.has("spell") else id


## Greys out, on each of your rows, what another of them already does this turn: the same action again, and attacks
## the MP left after the others' cannot pay for. ("open": how the option was before this.)
static func mark_used(of_rows: Array, mp: int) -> void:
	var n := trainer_count(of_rows)
	if n < 2:
		return
	for i in n:
		var used := {}
		var spent := 0
		for j in n:
			if j != i and of_rows[j].get("done", false):
				var c := _chosen(of_rows[j])
				used[action_key(c)] = true
				spent += int(c.get("cost", 0))
			if watches(of_rows[j]):
				break
		for o: Dictionary in of_rows[i]["options"]:
			if not o.has("open"):
				o["open"] = {"disabled": o.get("disabled", false), "desc": o.get("desc", "")}
			var why := ""
			if not o["open"]["disabled"] and String(o.get("id", "")) != "watch":
				if used.has(action_key(o)):
					why = "Already used this turn."
				elif int(o.get("cost", 0)) > maxi(0, mp - spent):
					why = "Not enough MP: it costs %d, and your other actions leave %d." % [int(o["cost"]), maxi(0, mp - spent)]
			o["used"] = why != ""
			o["disabled"] = why != "" or o["open"]["disabled"]
			o["desc"] = why if why != "" else o["open"]["desc"]


## Your first row still to choose (your first row when none is).
func _open_trainer_row() -> int:
	for i in trainer_count(rows):
		if not rows[i].get("done", false):
			return i if _row_enabled(i) else 0
	return 0


## Arriving on one of your rows still to choose: not on an action another row has taken. It starts on the first
## that needs no menu (another attack, else Watch).
func _settle() -> void:
	mark_used(rows, GameState.trainer_mp)
	var row: Dictionary = rows[focus]
	if row.get("kind", "") != "trainer" or row.get("done", false) or not _chosen(row).get("used", false):
		return
	var i: int = row["options"].find_custom(func(o): return not o.get("disabled", false) and not o.get("sub", false))
	if i >= 0:
		row["sel"] = i


# ---------------------------------------------------------------- input
func on_input(ev: InputEvent) -> void:
	if _teaching or (ev.is_echo() and not (ev.is_action("ui_left") or ev.is_action("ui_right"))):
		return
	if not ev.is_pressed():
		return
	if ev.is_action_pressed("ui_left", true):
		_cycle(-1)
	elif ev.is_action_pressed("ui_right", true):
		_cycle(1)
	elif ev.is_action_pressed("ui_up"):
		_move(-1)
	elif ev.is_action_pressed("ui_down"):
		_move(1)
	elif ev.is_action_pressed("ui_accept") or ev.is_action_pressed("interact"):
		# one press confirms once, even if it comes as both actions in the same frame
		if Engine.get_process_frames() == _accept_frame:
			return
		_accept_frame = Engine.get_process_frames()
		_confirm()
	elif ev.is_action_pressed("ui_cancel"):
		_back()


func _bar_tapped(i: int, zone: String) -> void:
	if closed:
		return
	if i != focus:
		if _row_enabled(i):
			_focus_row(i)
		return
	match zone:
		"left":
			_cycle(-1)
		"right":
			_cycle(1)
		_:
			_confirm()


func _focus_row(i: int) -> void:
	if i == focus or not _row_enabled(i) or _choosing_attack():
		return
	picking = false
	focus = i
	_settle()
	Sfx.play("select")
	_point_row()
	_redraw()


func _point_row() -> void:
	if not hooks.has("point"):
		return
	var row: Dictionary = rows[focus]
	var ref = null
	if picking:
		var ts: Array = row.get("targets", [])
		ref = ts[clampi(int(row.get("target_sel", 0)), 0, ts.size() - 1)]["ref"] if not ts.is_empty() and not row.get("target_all", false) else null
	else:
		ref = "trainer_self" if row["kind"] == "trainer" else row.get("beast", null)
	(hooks["point"] as Callable).call(ref)


func _cycle(dir: int) -> void:
	_tapped_ref = null
	var row: Dictionary = rows[focus]
	if row.get("status", "") != "" or row.get("locked", false) or not _row_enabled(focus):
		return
	if picking:
		var ts: Array = row.get("targets", [])
		if row.get("target_all", false):
			Sfx.play("error")
			return
		if ts.size() > 1:
			row["target_sel"] = posmod(int(row.get("target_sel", 0)) + dir, ts.size())
			Sfx.play("select")
			_point_row()
		_redraw()
		return
	var n: int = row["options"].size()
	if n <= 1:
		return
	var sel := int(row.get("sel", 0))
	var nxt := posmod(sel + dir, n)
	if info.get("lesson", false):
		# only what the lesson teaches can be picked: skip the rest (none left: the teacher says what to do)
		var k := nxt
		while k != sel and row["options"][k].get("disabled", false):
			k = posmod(k + dir, n)
		if k == sel:
			Sfx.play("error")
			_hint(String(row["options"][nxt].get("desc", "")))
			return
		nxt = k
	row["sel"] = nxt
	row["done"] = false
	Sfx.play("select")
	_redraw()


## ▲ / ▼: between your own actions, then to the next beast that can act (skipping empty slots and fainted beasts);
## past the top or bottom one, turn the ring.
func _move(dir: int) -> void:
	if _choosing_attack() and not picking:
		return
	if picking:
		if String(rows[focus].get("pick_kind", "")) == "slot":
			_cycle(dir)
		return
	var n := trainer_count(rows)
	if focus < n:
		if dir < 0:
			if focus > 0:
				_focus_row(focus - 1)
			elif rows[0].get("done", false):
				_rotate(dir)
			return
		if focus + 1 < n and _row_enabled(focus + 1):
			_focus_row(focus + 1)
			return
		if not trainer_done(rows):
			return
		var first := _next_beast(n - 1, 1)
		if first > 0:
			_focus_row(first)
		else:
			# no beast to go down to: the ring turns (even with nobody standing on the side facing the foe)
			_rotate(dir)
		return
	var nxt := _next_beast(focus, dir)
	if nxt < 0:
		_rotate(dir)
		return
	_focus_row(nxt)


## Whether ▲ (-1) / ▼ (1) leads anywhere now: to another of your actions or a beast, or a turn of the ring (the pinned
## bar's hints).
func can_move(dir: int) -> bool:
	if picking or _choosing_attack() or closed:
		return false
	var n := trainer_count(rows)
	var turn := String(info.get("up" if dir < 0 else "down", "")) != ""
	if focus < n:
		if dir < 0:
			return focus > 0 or (rows[0].get("done", false) and turn)
		if focus + 1 < n and _row_enabled(focus + 1):
			return true
		return trainer_done(rows) and (_next_beast(n - 1, 1) > 0 or turn)
	return _next_beast(focus, dir) >= 0 or turn


## The next beast's row from `from` in direction `dir` that can act, or -1.
func _next_beast(from: int, dir: int) -> int:
	var i := from + dir
	while i >= trainer_count(rows) and i < rows.size():
		if rows[i].get("status", "") == "":
			return i
		i += dir
	return -1


func _rotate(dir: int) -> void:
	if not rows[0].get("done", false) or String(info.get("up" if dir < 0 else "down", "")) == "":
		Sfx.play("error")
		return
	close({"kind": "rotate", "dir": dir, "focus": trainer_count(rows) if dir < 0 else rows.size() - 1})


func _confirm() -> void:
	if _teaching:
		return
	var row: Dictionary = rows[focus]
	if info.get("rotation_lesson", false) and focus >= trainer_count(rows):
		_hint("Try turning the ring first: press up past the top beast, or down past the bottom. The on-screen d-pad works too.")
		return
	if not _row_enabled(focus):
		return
	if row.get("status", "") != "" or row.get("locked", false):
		_advance()
		return
	var o: Dictionary = row["options"][clampi(int(row.get("sel", 0)), 0, row["options"].size() - 1)]
	if o.get("disabled", false):
		Sfx.play("error")
		_hint(String(o.get("desc", "")))
		return
	if picking:
		picking = false
		row.erase("act")
		row["done"] = true
		Sfx.play("confirm")
		_advance()
		return
	if o.has("choices"):
		_open_attack(row, o["choices"])
		return
	if o.get("id", "") == "back":
		_close_attack(row)
		return
	if hooks.has("teach"):
		_teaching = true
		await (hooks["teach"] as Callable).call(o)
		_teaching = false
		if closed:
			return
	if o.get("sub", false):
		Sfx.play("confirm")
		close({"kind": "sub", "row": focus, "focus": focus})
		return
	var kind: String = o.get("target", "none")
	if kind in ["enemy", "ally", "ally_ko", "enemies", "allies", "slot"]:
		var ts: Array = targets_for.call(row, o) if targets_for.is_valid() else []
		if ts.is_empty():
			Sfx.play("error")
			_hint(String(o.get("none_hint", "There's no one to use that on right now.")))
			return
		# a move isn't set until its target is: even with one foe to aim at it's picked out (and a move that hits them
		# all shows them all) for A to confirm
		row["targets"] = ts
		row["pick_kind"] = kind
		row["target_all"] = kind in ["enemies", "allies"]
		row["target_sel"] = clampi(int(row.get("target_sel", 0)), 0, ts.size() - 1) if kind != "slot" else 0
		picking = true
		_tapped_ref = null
		Sfx.play("confirm")
		_point_row()
		_redraw()
		return
	else:
		row["targets"] = []
	row.erase("act")
	row["done"] = true
	if watches(row) and focus < trainer_count(rows):
		# (watching: any later action picked before is dropped)
		for k in range(focus + 1, trainer_count(rows)):
			if not rows[k].get("locked", false):
				rows[k]["done"] = false
				rows[k].erase("act")
	Sfx.play("confirm")
	_advance()


func _choosing_attack() -> bool:
	return rows[focus].has("attack_parent") and not rows[focus].get("done", false)


func _open_attack(row: Dictionary, choices: Array) -> void:
	row["attack_parent"] = {"options": row["options"], "sel": row["sel"]}
	row["options"] = choices.duplicate()
	row["options"].append({"id": "back", "label": "Back", "icon": "run", "desc": "Return to the main actions."})
	row["sel"] = row["options"].find_custom(func(o): return not o.get("disabled", false))
	row["done"] = false
	Sfx.play("confirm")
	_redraw()


func _close_attack(row: Dictionary) -> void:
	var parent: Dictionary = row["attack_parent"]
	row["options"] = parent["options"]
	row["sel"] = parent["sel"]
	row.erase("attack_parent")
	Sfx.play("back")
	_redraw()


## After a confirmation: on to your next action, then the next beast that still needs a move, or begin the round
## when all are set.
func _advance() -> void:
	var n := trainer_count(rows)
	if not trainer_done(rows):
		focus = _open_trainer_row()
		_settle()
		_point_row()
		_redraw()
		return
	var beasts := rows.size() - n
	for i in beasts:
		var k := n + (posmod(focus - n + 1 + i, beasts) if focus >= n else i)
		var r: Dictionary = rows[k]
		if r.get("status", "") == "" and not r.get("done", false) and not r.get("locked", false):
			focus = k
			_point_row()
			_redraw()
			return
	if hooks.has("point"):
		(hooks["point"] as Callable).call(null)
	close({"kind": "go", "focus": focus})


func _back() -> void:
	if info.get("target_only", false):
		close({"kind": "cancel"})
		return
	if picking:
		picking = false
		Sfx.play("back")
		_point_row()
		_redraw()
		return
	var row: Dictionary = rows[focus]
	if row.get("done", false) and not row.get("locked", false):
		row["done"] = false
		Sfx.play("back")
		_redraw()
		return
	if row.has("attack_parent"):
		_close_attack(row)
		return
	var n := trainer_count(rows)
	# back up to the beast chosen last
	if focus >= n:
		for k in range(focus - 1, n - 1, -1):
			if rows[k].get("done", false):
				rows[k]["done"] = false
				_focus_row(k)
				return
	# or to your own latest action (not one already carried out: a song, an escape that failed)
	for k in range(mini(focus, n) - 1, -1, -1):
		if rows[k].get("done", false) and not rows[k].get("locked", false):
			rows[k]["done"] = false
			Sfx.play("back")
			_focus_row(k)
			_redraw()
			return
	if focus < n:
		Sfx.play("error")
