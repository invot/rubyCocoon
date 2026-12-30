extends Control
## Compact white bars pinned to the live 3D stage, framed in their model's outline colour, the left edge leaning in
## at the top bar's angle: the level in small black text and a thin divider, one line of text, and full-width HP / MP
## gauges along the bottom inside the frame.
##   - The chooser's bar (you first, then each beast in turn; only one at a time): its level, then ◄ the action ►,
##     with ▲ / ▼ (or a short rounded line where that way leads nowhere) above and below it. A beast's has its HP
##     and MP; the part of the MP the move would spend slowly flashes. While aiming it reads
##     "Bite ► Tadlet" and ◄ ► change the target. A round icon stands before the action's name (action_icons.gd):
##     its element's colour for an elemental attack, grey for a plain attack, navy for anything that isn't an attack.
##   - A target's bar while it is aimed at: level, name, HP, and after the name a red burst if it is weak to the
##     attack aimed at it, or a slate shield if it resists it (its own element).
## Bars show only while something is being chosen; nothing appears during actions.
## A bar stands to the left of its model (to the right when there is no room) and its inner end runs behind it: the
## highlighted models are shown again over the bars (the 3D view, cut to their shapes by battle.gd front_texture),
## each with a flat outline round its
## silhouette in its colour (battle.gd outline_color), so a bar meets the outline behind its beast. Bars slide out
## from behind their models. What an action does is said in the top bar.
const SoftArrow = preload("res://scripts/ui/soft_arrow.gd")
const UIKit = preload("res://scripts/ui/ui_kit.gd")
const FrameBox = preload("res://scripts/ui/frame_box.gd")
const OutlineShader = preload("res://scripts/battle/silhouette_outline.gdshader")
const MaskShader = preload("res://scripts/battle/front_mask.gdshader")
const SLIDE_TIME := 0.2
const TEXT_PX := 26
## The level: small text at the left of the bar's content, with a thin divider after it.
const LV_PX := 15
const LV_W := 40.0
const LV_GAP := 8.0
const ARROW_W := 16.0
## HP and MP: one full-width row inside the bar, along its bottom, each gauge in a white border.
const GAUGE_H := 10.0
const GAUGE_EDGE := 2.0
## Between the gauges' row and the content's right end.
const GAUGE_MARGIN := 10.0
## How far the gauges' row tucks up under the text row.
const GAUGE_TUCK := 9.0
## How far a bar runs in behind its model: to its middle (a part of its width), at most MAX_TUCK UI units.
const TUCK := 0.5
const MAX_TUCK := 140.0
## The outline's width (UI units).
const OUTLINE := 3.0
const MP_COLOR := Color("#5f8fe8")
## The bar's frame, in its model's outline colour.
const BORDER := 3.0
## Between an action and its target on the chooser's bar ("Bite ► Tadlet").
const AIM_MARK := " ► "
## The yellow pointer drawn in its place: a short triangle, about as wide as it is tall, with a gap either side.
const AIM_W := 11.0
const AIM_H := 13.0
const AIM_GAP := 7.0
## While you choose: every beast's HP and MP above its head (no border), and your shield orbs in a white box.
const MINI_W := 52.0
## The plates' bold labels ("HP 63", "SHIELD"), and the space between a label and its gauge or orbs.
const LABEL_PX := 13
const LABEL_GAP := 7.0
const ORB_GAP := 4.0
const MINI_HP_H := 6.0
const MINI_MP_H := 5.0
const ORB_R := 6.5
const SHIELD_COLOR := Color("#3fc8e6")
## The Air Shield's label while only one point holds.
const WARN_COLOR := Color("#ffb03a")
## The readout plates: as dark as the top-centre bar, and the room inside their line.
const PLATE_ALPHA := 0.66
## The HP display uses the same yellow and red bands as the battle critical chance.
const HP_YELLOW := 0.5
const HP_RED := 0.25
const HEALTHY_COLOR := Color("#60c887")
const LOW_COLOR := Color("#ffd23f")
const CRITICAL_COLOR := Color("#ff4a4a")
## How far beyond its content a plate fades out on each side.
const PLATE_FADE := 14.0
const PLATE_PAD := 5.0
## The ▲ / ▼ (or, where up / down leads nowhere, a short rounded line) above and below the chooser's bar.
const NAV_GAP := 7.0
const NAV_SIZE := 7.0
const TargetArrow = preload("res://scripts/battle/target_arrow.gd")
const ActionIcons = preload("res://scripts/battle/action_icons.gd")
## The action's icon before its name, and a target's weak / resist mark after its name: radius, and the gap to the text.
const ICON_R := 11.0
const ICON_GAP := 7.0
const MARK_R := 10.0

var battle: Node
var actor = null
var option := {}
var row := {}
## The chooser's bar names a target (◄ ► aim, A confirms) after its action.
var aiming := false
## The chooser's bar (pill and gauges), and its pill grown to a full-height tap target.
var menu_rect := Rect2()
var action_rect := Rect2()
var tag_rects := {}
var _clock := 0.0
var _pressed := ""
var _pressed_until := 0.0
var _can_cycle := true
var _paragraphs := {}
## This frame's bars: [{key, ref, rect, pill, inner, from, clip, front, loose, cap, label, arrows, gauges, alpha}]
var _bars: Array = []
## One layer for each bar: [{clip (hides what is still behind its model), canvas, front (its model, over its end),
## front_tex}]
var _layers: Array = []
var _born := {}
var _sides := {}
var _front_refs: Array = []
var _outline_clip: Control
var _outline_rect: TextureRect
var _outline_mat: ShaderMaterial


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outline_clip = Control.new()
	_outline_clip.clip_contents = true
	_outline_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outline_clip.z_index = 1
	_outline_clip.visible = false
	add_child(_outline_clip)
	_outline_rect = TextureRect.new()
	_outline_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_outline_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_outline_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outline_mat = ShaderMaterial.new()
	_outline_mat.shader = OutlineShader
	_outline_rect.material = _outline_mat
	_outline_clip.add_child(_outline_rect)


func choose(ref, data: Dictionary, move: Dictionary, aim := false) -> void:
	actor = ref
	row = data
	option = move
	aiming = aim
	if aim:
		_can_cycle = (data.get("targets", []) as Array).size() > 1 and not data.get("target_all", false)
	else:
		var options: Array = data.get("options", [])
		_can_cycle = (options.filter(func(o): return not o.get("disabled", false)).size() if battle.tutorial else options.size()) > 1
	layout()


func clear_choice() -> void:
	actor = null
	option = {}
	aiming = false
	layout()


func _process(delta: float) -> void:
	_clock += delta
	layout()


func _pill_h() -> float:
	return 48.0 if UIKit.touch_ui() else 40.0


## One line, trimmed with an ellipsis.
## (small: small text, bold and upper case, like the level)
func _line(text: String, width: float, px := TEXT_PX, small := false) -> TextParagraph:
	var key := "%d:%d:%s:%s" % [px, int(width), text, small]
	if not _paragraphs.has(key):
		if _paragraphs.size() > 96:
			_paragraphs.clear()
		var p := TextParagraph.new()
		p.add_string(text.to_upper() if small else text, UIKit.font_bold() if small else UIKit.font_body(), UIKit.body_px(px))
		p.width = width
		p.max_lines_visible = 1
		p.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_paragraphs[key] = p
	return _paragraphs[key]


func _name(ref) -> String:
	if typeof(ref) == TYPE_INT:
		return battle.Ring.slot_name(ref)
	if typeof(ref) == TYPE_STRING:
		return String(battle.trainer.get("name", "Trainer")) if ref == "foe_trainer" else GameState.player_name
	return ref.nickname


func _key(ref) -> String:
	return str(ref.get_instance_id()) if typeof(ref) == TYPE_OBJECT else str(ref)


func _snap(at: Vector2) -> Vector2:
	var scale := get_viewport().get_screen_transform().get_scale()
	return (at * scale).round() / scale


## The screen footprint of a beast, trainer or pad: its models' projected bounds, or an estimate from its height.
func model_rect(ref) -> Rect2:
	var box: Rect2 = battle.screen_bounds(ref) if typeof(ref) != TYPE_INT else Rect2()
	if box.size.x >= 8.0 and box.size.y >= 8.0:
		return box
	var head: Vector2 = battle.screen_anchor(ref)
	var foot: Vector2 = battle.screen_anchor(ref, 0.0)
	var h := maxf(foot.y - head.y, 36.0)
	var half := maxf(24.0, h * 0.4)
	return Rect2(head.x - half, foot.y - h, half * 2.0, h)


## What a bar may not rest on: the touch clusters, and a trainer's shield orbs while they show.
func _keep_clear() -> Array:
	var out := []
	if UI.is_touch():
		for group in UI.controls.CLUSTERS:
			var zone: Rect2 = UI.controls.cluster_zone(group, UI.controls.TOUCH_SLOP + UI.controls.NO_TAP_MARGIN)
			if zone.has_area():
				out.append(zone.grow(6.0))
	var k: Vector2 = get_viewport_rect().size / battle.cam.get_viewport().get_visible_rect().size
	for team in battle._shield_orbs:
		for orb in battle._shield_orbs[team]:
			if orb.visible:
				out.append(Rect2(battle.cam.unproject_position(orb.position) * k - Vector2(22, 22), Vector2(44, 44)))
	return out


## A bar for `ref`, level with the middle of its model: to its left (`side` -1) unless only the right has room, its
## inner end running `tuck` behind the model. The text keeps clear of the model. `tall`: the height its tap target needs.
## `icon`: the action's icon before the label; `mark`: "weak" / "resist" after it.
func _bar(key: String, ref, label: String, cap: String, arrows: bool, gauges: String, tall := 0.0, icon := "", mark := "") -> Dictionary:
	var safe := UIKit.safe_rect(self).grow(-12.0)
	safe.position.y = maxf(safe.position.y, UI.top_bar.bottom() + 8.0)
	safe.size.y = UIKit.safe_rect(self).end.y - 12.0 - safe.position.y
	var pill_h := _pill_h()
	var label_w := clampf(UIKit.font_body().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, UIKit.body_px(TEXT_PX)).x + 4.0, 96.0, 330.0)
	var content := 12.0 + (ARROW_W * 2.0 if arrows else 0.0) + label_w + (LV_GAP * 2.0 + LV_W if cap != "" else 0.0) + 12.0 		+ (ICON_R * 2.0 + ICON_GAP if icon != "" else 0.0) + (MARK_R * 2.0 + ICON_GAP if mark != "" else 0.0)
	var body := model_rect(ref)
	# The model's true middle (its projected origin): a bounding box can be much wider than the model it holds.
	var center_x: float = battle.screen_anchor(ref, 0.5).x
	var half := clampf(center_x - body.position.x, 16.0, maxf(24.0, body.size.y * 0.6))
	# Only a model drawn again in front of the bars (a highlighted one) can hide a bar's end: its bar runs in to its
	# middle. Anyone else's (a brief HP bar) rests above its head instead, covering nothing.
	var behind := _front_refs.has(ref)
	var tuck := minf(MAX_TUCK, half) if behind else 0.0
	var gap := 8.0 if behind else 0.0
	var height := pill_h + (GAUGE_H + BORDER - GAUGE_TUCK if gauges != "" else 0.0)
	# the left edge leans in towards the bottom at the top bar's angle
	var slant: float = height * UI.top_bar.TAPER / maxf(1.0, UI.top_bar.bottom())
	var w := content + gap + tuck + slant
	var extent := Vector2(w, height)
	var mid_y := body.get_center().y
	var spare := maxf(0.0, tall - pill_h) * 0.5
	var blocked := _keep_clear()
	var first := int(_sides.get(key, -1))
	var out := {}
	if not behind:
		var head: Vector2 = battle.screen_anchor(ref)
		var above := Rect2(Vector2(center_x - w * 0.5, head.y - 10.0 - extent.y), extent)
		above.position.x = clampf(above.position.x, safe.position.x, maxf(safe.position.x, safe.end.x - w))
		above.position.y = clampf(above.position.y, safe.position.y, maxf(safe.position.y, safe.end.y - extent.y))
		out = {"rect": above, "side": -1, "loose": false, "clip": Rect2(-4000.0, -4000.0, 8000.0, 8000.0),
			"from": above.position + Vector2(0, 12.0)}
	for side: int in ([] if not behind else [first, -first]):
		var x := center_x - w if side < 0 else center_x
		var rect := Rect2(Vector2(x, mid_y - pill_h * 0.5), extent)
		rect.position.y = clampf(rect.position.y, safe.position.y + spare, maxf(safe.position.y + spare, safe.end.y - extent.y - spare))
		var fits := rect.position.x >= safe.position.x and rect.end.x <= safe.end.x
		for zone: Rect2 in blocked:
			fits = fits and not rect.grow_individual(0, spare, 0, spare).intersects(zone)
		if fits or out.is_empty():
			# it slides out from the model's middle, hidden until it clears it
			var edge := center_x
			out = {"rect": rect, "side": side, "loose": not fits,
				"clip": Rect2(edge - 8000.0, -4000.0, 8000.0, 8000.0) if side < 0 else Rect2(edge, -4000.0, 8000.0, 8000.0),
				"from": Vector2(edge if side < 0 else edge - w, rect.position.y)}
		if fits:
			break
	var rect: Rect2 = out["rect"]
	if out["loose"]:
		# nowhere beside the model: keep it on screen and off anything it may not cover, with a pointer to its model
		rect.position.x = clampf(rect.position.x, safe.position.x, maxf(safe.position.x, safe.end.x - w))
		for zone: Rect2 in blocked:
			if rect.grow_individual(0, spare, 0, spare).intersects(zone):
				rect.position.y = maxf(safe.position.y + spare, minf(rect.position.y, zone.position.y - extent.y - spare - 8.0))
		out["clip"] = Rect2(-4000.0, -4000.0, 8000.0, 8000.0)
		out["from"] = rect.position
	rect.position = _snap(rect.position)
	_sides[key] = out["side"]
	if not _born.has(key):
		_born[key] = _clock
	var pill := Rect2(rect.position, extent)
	# the content: on the open end, clear of the tucked one
	var inner := Rect2(pill.position + Vector2(tuck + gap + slant if out["side"] > 0 else slant, 0), Vector2(content, pill_h))
	out.merge({"key": key, "ref": ref, "rect": rect, "pill": pill, "inner": inner, "label": label, "label_w": label_w,
		"cap": cap, "arrows": arrows, "gauges": gauges, "top": pill_h, "slant": slant, "alpha": 1.0, "front": _front_refs.has(ref) and not out["loose"],
		"body": body, "icon": icon, "mark": mark}, true)
	return out


func _level(ref) -> String:
	if typeof(ref) == TYPE_OBJECT:
		return "Lv%d" % ref.level
	return "Lv%d" % GameState.trainer_level if typeof(ref) == TYPE_STRING and ref != "foe_trainer" else ""


func layout() -> void:
	if battle == null or battle.cam == null:
		return
	# the highlighted trainers and beasts are drawn again in front of the bars, outlined
	var front: Array = battle._selected_refs.filter(func(r): return typeof(r) != TYPE_INT and battle._ref_pos(r) != null)
	if front != _front_refs:
		_front_refs = front
		battle.set_front(front)
	menu_rect = Rect2()
	action_rect = Rect2()
	tag_rects.clear()
	_bars.clear()
	var hit_h := maxf(UIKit.row_h(), _pill_h())
	if actor != null and not option.is_empty() and battle._ref_pos(actor) != null:
		var bar := _bar("menu:" + _key(actor), actor, String(option.get("label", "")), _level(actor), true,
			"both" if typeof(actor) == TYPE_OBJECT else ("mp" if _trainer_mp_shown(actor) else ""), hit_h, String(option.get("icon", "")))
		_bars.append(bar)
		menu_rect = bar["rect"]
		var pill: Rect2 = bar["pill"]
		var inner: Rect2 = bar["inner"]
		action_rect = Rect2(inner.position.x, pill.get_center().y - hit_h * 0.5, inner.size.x, hit_h)
	for ref in battle._target_refs:
		if is_same(ref, actor) or battle._ref_pos(ref) == null:
			continue
		var bar := _bar("tag:" + _key(ref), ref, _name(ref), _level(ref), false, "hp" if typeof(ref) == TYPE_OBJECT else "", 0.0, "",
			battle.target_mark(ref))
		_bars.append(bar)
		tag_rects[ref] = bar["rect"]
	for key in _born.keys():
		if not _bars.any(func(b): return b["key"] == key):
			_born.erase(key)
			_sides.erase(key)
	_layout_layers()
	_layout_outline()
	queue_redraw()


func _layout_layers() -> void:
	var view := get_viewport_rect().size
	while _layers.size() < _bars.size():
		var clip := Control.new()
		clip.clip_contents = true
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(clip)
		var canvas := Control.new()
		canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		canvas.draw.connect(_draw_bar.bind(_layers.size()))
		clip.add_child(canvas)
		var front := Control.new()
		front.clip_contents = true
		front.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(front)
		var tex := TextureRect.new()
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_SCALE
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mask := ShaderMaterial.new()
		mask.shader = MaskShader
		tex.material = mask
		front.add_child(tex)
		_layers.append({"clip": clip, "canvas": canvas, "front": front, "front_tex": tex})
	for i in _layers.size():
		var layer: Dictionary = _layers[i]
		var clip: Control = layer["clip"]
		var front: Control = layer["front"]
		clip.visible = i < _bars.size()
		front.visible = clip.visible and _bars[i]["front"]
		if not clip.visible:
			continue
		var bar: Dictionary = _bars[i]
		var area: Rect2 = bar["clip"]
		clip.position = area.position
		clip.size = area.size
		(layer["canvas"] as Control).position = -area.position
		(layer["canvas"] as Control).queue_redraw()
		if front.visible:
			# its own model, over the end of the bar that runs behind it
			var over: Rect2 = (bar["rect"] as Rect2).intersection((bar["body"] as Rect2).grow(OUTLINE + 2.0))
			front.visible = over.has_area()
			front.position = over.position
			front.size = over.size
			var tex: TextureRect = layer["front_tex"]
			tex.texture = battle.cam.get_viewport().get_texture()
			(tex.material as ShaderMaterial).set_shader_parameter("mask", battle.front_texture())
			tex.position = -over.position
			tex.size = view


## The flat outline round every highlighted model's silhouette, over everything else on the stage.
func _layout_outline() -> void:
	_outline_clip.visible = not _front_refs.is_empty()
	if not _outline_clip.visible:
		return
	var view := get_viewport_rect().size
	var all := Rect2()
	var boxes := []
	var colors := []
	for ref in _front_refs:
		if boxes.size() >= 8:
			break
		var box := model_rect(ref).grow(OUTLINE + 4.0)
		all = box if boxes.is_empty() else all.merge(box)
		boxes.append(Vector4(box.position.x / view.x, box.position.y / view.y, box.end.x / view.x, box.end.y / view.y))
		colors.append(battle.outline_color(ref))
	_outline_clip.position = all.position
	_outline_clip.size = all.size
	_outline_rect.texture = battle.front_texture()
	_outline_rect.position = -all.position
	_outline_rect.size = view
	var tex_size := Vector2(_outline_rect.texture.get_size()) if _outline_rect.texture != null else view
	_outline_mat.set_shader_parameter("width", OUTLINE * tex_size.x / view.x)
	_outline_mat.set_shader_parameter("count", boxes.size())
	_outline_mat.set_shader_parameter("boxes", boxes)
	_outline_mat.set_shader_parameter("colors", colors)


func hit_menu(at: Vector2) -> String:
	if not action_rect.has_area() or not action_rect.has_point(at) or _bars.is_empty():
		return ""
	var inner: Rect2 = _bars[0]["inner"]
	var level := LV_GAP * 2.0 + LV_W if String(_bars[0]["cap"]) != "" else 0.0
	var zone := "body"
	if at.x < inner.position.x + 12.0 + level + ARROW_W + 8.0:
		zone = "left"
	elif at.x > inner.end.x - 12.0 - ARROW_W - 8.0:
		zone = "right"
	_pressed = zone
	_pressed_until = _clock + 0.14
	return zone


## A pointer, only for a bar that had to rest away from its model (a touch cluster or the screen's edge was in the way).
func _draw() -> void:
	if battle == null:
		return
	for bar in _bars:
		if not bar["loose"]:
			continue
		var rect: Rect2 = bar["pill"]
		var tip: Vector2 = battle.screen_anchor(bar["ref"], 0.5)
		if rect.grow(8.0).has_point(tip):
			continue
		var edge := Vector2(clampf(tip.x, rect.position.x + 8, rect.end.x - 8), clampf(tip.y, rect.position.y + 8, rect.end.y - 8))
		draw_line(_snap(edge), _snap(tip), Color(UIKit.BATTLE_BORDER, bar["alpha"]), 2.0 / UIKit.screen_scale, true)
		draw_circle(_snap(tip), 3.0, Color(UIKit.ACCENT, bar["alpha"]))
	_draw_readouts()


## While you choose your own action (or aim it), small plates styled like the top-centre bar (the windows' near-black
## in a thin white line, square): every standing beast without a bar of its own shows its HP over its MP above its
## head, the guest combatants their name and HP (they have no MP), and each trainer (you, and a rival trainer) their
## shield points as orbs. Nothing shows while a beast is choosing.
func _draw_readouts() -> void:
	if not (typeof(actor) == TYPE_STRING and actor == "trainer_self"):
		return
	var font := UIKit.font_bold()
	var px := UIKit.body_px(LABEL_PX)
	var line_h := font.get_height(px)
	# what a later plate must keep off: the bars, the action count and the plates already down
	var taken: Array = []
	if menu_rect.has_area():
		# (with its ▲ / ▼ above and below)
		taken.append(menu_rect.grow_individual(0, NAV_GAP + NAV_SIZE, 0, NAV_GAP + NAV_SIZE))
	taken.append_array(tag_rects.values())
	var count_box := _action_box()
	if count_box.has_area():
		taken.append(count_box)
	for b in battle.nodes:
		if typeof(b) != TYPE_OBJECT or b.hp <= 0 or tag_rects.has(b) or battle._ref_pos(b) == null or battle.is_guest(b):
			continue
		# bold "HP 63" over "MP 31" on the left, each beside its gauge
		var lines := ["HP %d" % maxi(0, b.hp), "MP %d" % b.mp]
		var text_w := maxf(font.get_string_size(lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, font.get_string_size(lines[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		var size := Vector2(PLATE_PAD * 2.0 + text_w + LABEL_GAP + MINI_W, PLATE_PAD * 2.0 + line_h * 2.0)
		var box := _plate_above(b, size)
		taken.append(box)
		var inner := _plate(box)
		var ratios := [clampf(float(b.hp) / maxf(1.0, b.max_hp()), 0.0, 1.0), clampf(float(b.mp) / maxf(1.0, b.max_mp()), 0.0, 1.0)]
		for i in 2:
			var row_y := inner.position.y + line_h * i
			draw_string(font, _snap(Vector2(inner.position.x, row_y + font.get_ascent(px))), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, _hp_text_color(ratios[0]) if i == 0 else UIKit.BATTLE_INK)
			var gauge := Rect2(_snap(Vector2(inner.position.x + text_w + LABEL_GAP, row_y + (line_h - MINI_HP_H) * 0.5)), Vector2(MINI_W, MINI_HP_H))
			_well(gauge, ratios[i], _battle_hp_color(ratios[i]) if i == 0 else MP_COLOR)
	# the guests beside you: their name and HP (a guest has no MP, and no editable HP)
	for g in battle.guests:
		if g.hp <= 0 or tag_rects.has(g) or battle._ref_pos(g) == null:
			continue
		var name_line: String = String(g.nickname)
		var hp_line := "HP %d/%d" % [maxi(0, int(g.hp)), int(g.max_hp())]
		var guest_w := maxf(font.get_string_size(name_line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, font.get_string_size(hp_line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		var guest_size := Vector2(PLATE_PAD * 2.0 + guest_w + LABEL_GAP + MINI_W, PLATE_PAD * 2.0 + line_h * 2.0)
		# out from under the chooser's bar and the hero (both drawn over the stage's plates), and off the beasts' numbers
		var people: Array = [model_rect("trainer_self")]
		for other in battle.guests:
			people.append(model_rect(other))
		var guest_box := _clear_of(_plate_above(g, guest_size), taken + people)
		taken.append(guest_box)
		var guest_inner := _plate(guest_box)
		var guest_ratio := clampf(float(g.hp) / maxf(1.0, float(g.max_hp())), 0.0, 1.0)
		draw_string(font, _snap(Vector2(guest_inner.position.x, guest_inner.position.y + font.get_ascent(px))), name_line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, UIKit.BATTLE_INK)
		var guest_row := guest_inner.position.y + line_h
		draw_string(font, _snap(Vector2(guest_inner.position.x, guest_row + font.get_ascent(px))), hp_line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, _hp_text_color(guest_ratio))
		var guest_gauge := Rect2(_snap(Vector2(guest_inner.position.x + guest_w + LABEL_GAP, guest_row + (line_h - MINI_HP_H) * 0.5)), Vector2(MINI_W, MINI_HP_H))
		_well(guest_gauge, guest_ratio, _battle_hp_color(guest_ratio))
	_shield_plate("trainer_self", int(GameState.shield), int(GameState.max_shield), taken)
	if GameState.grand_shield:
		# its one gold orb, hollow once it has been used; kept off your own face
		_shield_plate("trainer_self", int(battle.grand_ready), 1, taken + [model_rect("trainer_self")], "GRAND SHIELD", battle.GRAND_COLOR)
	if not battle.wild:
		_shield_plate("foe_trainer", int(battle.foe_shield), int(battle.foe_max_shield), taken)
	_action_plate()


## Where the action count rests (_action_plate): empty with one action a turn.
func _action_box() -> Rect2:
	var of := int(row.get("of", 1))
	if of < 2 or not menu_rect.has_area():
		return Rect2()
	var font := UIKit.font_bold()
	var px := UIKit.body_px(LABEL_PX)
	var label_w := font.get_string_size(_action_label(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var dots_w := of * ORB_R * 2.0 + (of - 1) * ORB_GAP
	var size := Vector2(PLATE_PAD * 2.0 + label_w + LABEL_GAP + dots_w, PLATE_PAD * 2.0 + maxf(ORB_R * 2.0, font.get_height(px)))
	var safe := UIKit.safe_rect(self).grow(-8.0)
	var at := Vector2(menu_rect.get_center().x - size.x * 0.5, menu_rect.end.y + NAV_GAP * 2.0 + NAV_SIZE)
	if at.y + size.y > safe.end.y:
		# no room under the bar: over its ▲
		at.y = menu_rect.position.y - NAV_GAP * 2.0 - NAV_SIZE - size.y
	at.x = clampf(at.x, safe.position.x, maxf(safe.position.x, safe.end.x - size.x))
	return Rect2(_snap(at), size)


func _action_label() -> String:
	return "ACTION %d OF %d" % [int(row.get("slot", 0)) + 1, int(row.get("of", 1))]


## With more than one action a turn: which one you are choosing ("ACTION 2 OF 3"), under the chooser's bar, with a dot
## for each (filled once chosen, ringed for this one).
func _action_plate() -> void:
	var box := _action_box()
	if not box.has_area():
		return
	var of := int(row.get("of", 1))
	var slot := int(row.get("slot", 0))
	var font := UIKit.font_bold()
	var px := UIKit.body_px(LABEL_PX)
	var label := _action_label()
	var label_w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var inner := _plate(box)
	var mid_y := inner.get_center().y
	draw_string(font, _snap(Vector2(inner.position.x, mid_y - font.get_height(px) * 0.5 + font.get_ascent(px))), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, UIKit.BATTLE_INK)
	for i in of:
		var c := Vector2(inner.position.x + label_w + LABEL_GAP + ORB_R + i * (ORB_R * 2.0 + ORB_GAP), mid_y)
		if i < slot or (i == slot and row.get("done", false)):
			draw_circle(c, ORB_R - 1.5, UIKit.BATTLE_INK)
		else:
			draw_arc(c, ORB_R - 1.5, 0.0, TAU, 20, Color(UIKit.BATTLE_INK, 1.0 if i == slot else 0.4), 2.0 if i == slot else 1.5, true)


## A trainer's shield points: a bold label ("AIR SHIELD" with its count in Valkoog), then an orb for each point
## (hollow once spent). The Air Shield's label warns in amber while only one point holds. It keeps off `taken`.
func _shield_plate(ref, left: int, most: int, taken: Array, title := "", color := SHIELD_COLOR) -> void:
	if most <= 0 or battle._ref_pos(ref) == null:
		return
	var font := UIKit.font_bold()
	var px := UIKit.body_px(LABEL_PX)
	var air: bool = title == "" and ref == "trainer_self" and battle.air_shield
	var label: String = title if title != "" else (battle.shield_label() if ref == "trainer_self" else "SHIELD")
	if air:
		label += " %d/%d" % [left, most]
	var label_w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var orbs_w := most * ORB_R * 2.0 + (most - 1) * ORB_GAP
	var size := Vector2(PLATE_PAD * 2.0 + label_w + LABEL_GAP + orbs_w, PLATE_PAD * 2.0 + maxf(ORB_R * 2.0, font.get_height(px)))
	var box := _clear_of(_plate_above(ref, size), taken)
	taken.append(box)
	var inner := _plate(box)
	var mid_y := inner.get_center().y
	draw_string(font, _snap(Vector2(inner.position.x, mid_y - font.get_height(px) * 0.5 + font.get_ascent(px))), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, WARN_COLOR if air and left <= 1 else UIKit.BATTLE_INK)
	for i in most:
		var c := Vector2(inner.position.x + label_w + LABEL_GAP + ORB_R + i * (ORB_R * 2.0 + ORB_GAP), mid_y)
		if i < left:
			draw_circle(c, ORB_R, color.darkened(0.25))
			draw_circle(c, ORB_R - 1.5, color)
			draw_circle(c + Vector2(-ORB_R * 0.3, -ORB_R * 0.35), ORB_R * 0.3, Color(1, 1, 1, 0.85))
		else:
			draw_arc(c, ORB_R - 1.0, 0.0, TAU, 20, Color(1, 1, 1, 0.45), 1.5, true)


## Where a readout plate rests: centred above someone's head, in the safe area.
func _plate_above(ref, size: Vector2) -> Rect2:
	var head: Vector2 = battle.screen_anchor(ref)
	var safe := UIKit.safe_rect(self).grow(-8.0)
	var at := Vector2(head.x - size.x * 0.5, head.y - 8.0 - size.y)
	at.x = clampf(at.x, safe.position.x, maxf(safe.position.x, safe.end.x - size.x))
	at.y = maxf(at.y, UI.top_bar.bottom() + 4.0)
	return Rect2(_snap(at), size)


## `box` moved the shortest way that keeps it (and most of its fade) off everything in `taken` and inside the screen;
## where there is no such place it stays put.
func _clear_of(box: Rect2, taken: Array) -> Rect2:
	var fade := PLATE_FADE * 0.5
	var safe := UIKit.safe_rect(self).grow(-8.0)
	var top: float = UI.top_bar.bottom() + 4.0
	var xs := [box.position.x]
	var ys := [box.position.y]
	for r: Rect2 in taken:
		xs.append_array([r.position.x - box.size.x - fade - 1.0, r.end.x + fade + 1.0])
		ys.append_array([r.position.y - box.size.y - 2.0, r.end.y + 2.0])
	var best := box
	var best_far := INF
	for x: float in xs:
		for y: float in ys:
			var at := Rect2(Vector2(x, y), box.size)
			if x < safe.position.x or at.end.x > safe.end.x or y < top or at.end.y > safe.end.y:
				continue
			var far := at.position.distance_squared_to(box.position)
			var wide := at.grow_individual(fade, 0, fade, 0)
			if far < best_far and not taken.any(func(r: Rect2): return wide.intersects(r)):
				best = at
				best_far = far
	best.position = _snap(best.position)
	return best


## A small plate: the windows' near-black (faintly tinted with the gem) with no frame, fading out towards both sides
## (over PLATE_FADE beyond `rect`, so the content stays on solid ground), and a thin white line along its bottom that
## fades the same way. Returns the room inside `rect`.
func _plate(rect: Rect2) -> Rect2:
	var outer := rect.grow_individual(PLATE_FADE, 0, PLATE_FADE, 0)
	var dark := Color(FrameBox.shade, PLATE_ALPHA)
	_fade_band(Rect2(outer.position, outer.size), [0.0, PLATE_FADE, outer.size.x - PLATE_FADE, outer.size.x], dark)
	var line := FrameBox.unit * 0.75
	var w := outer.size.x
	_fade_band(Rect2(Vector2(outer.position.x, outer.end.y - line), Vector2(w, line)), [0.0, w * 0.3, w * 0.7, w], UIKit.BATTLE_BORDER)
	return rect.grow(-PLATE_PAD)


static func _battle_hp_color(ratio: float) -> Color:
	return _hp_text_color(ratio) if ratio <= HP_YELLOW else HEALTHY_COLOR


static func _hp_text_color(ratio: float) -> Color:
	if ratio < HP_RED:
		return CRITICAL_COLOR
	if ratio <= HP_YELLOW:
		return LOW_COLOR
	return UIKit.BATTLE_INK


## A horizontal band in `col`, clear at both ends and full between stops[1] and stops[2] (offsets from its left).
func _fade_band(r: Rect2, stops: Array, col: Color) -> void:
	var alphas := [0.0, col.a, col.a, 0.0]
	for i in 3:
		var x0: float = r.position.x + float(stops[i])
		var x1: float = r.position.x + float(stops[i + 1])
		var c0 := Color(col, alphas[i])
		var c1 := Color(col, alphas[i + 1])
		draw_polygon(PackedVector2Array([Vector2(x0, r.position.y), Vector2(x1, r.position.y), Vector2(x1, r.end.y), Vector2(x0, r.end.y)]),
			PackedColorArray([c0, c1, c1, c0]))


## A gauge on a dark plate: a faint well with a coloured fill.
func _well(r: Rect2, ratio: float, col: Color) -> void:
	draw_rect(r, Color(1, 1, 1, 0.16))
	if ratio > 0.0:
		draw_rect(Rect2(r.position, Vector2(r.size.x * ratio, r.size.y)), col)


func _draw_bar(index: int) -> void:
	if battle == null or index >= _bars.size():
		return
	var bar: Dictionary = _bars[index]
	var canvas: Control = _layers[index]["canvas"]
	var ci := canvas.get_canvas_item()
	var pill: Rect2 = bar["pill"]
	var inner: Rect2 = bar["inner"]
	var alpha := snappedf(float(bar["alpha"]), 0.1)
	var slide := clampf((_clock - float(_born.get(bar["key"], _clock))) / SLIDE_TIME, 0.0, 1.0)
	canvas.draw_set_transform(_snap(((bar["from"] as Vector2) - pill.position) * pow(1.0 - slide, 3.0)))
	var menu: bool = bar["arrows"]
	var held := _pressed if menu and _clock < _pressed_until else ""
	var solid := held == "body"
	# the pill: white, framed in its model's outline colour so it meets the outline behind the model (grey while pressed)
	var edge: Color = battle.outline_color(bar["ref"])
	var slant := float(bar["slant"])
	var shape := PackedVector2Array([pill.position, Vector2(pill.end.x, pill.position.y), pill.end,
		Vector2(pill.position.x + slant, pill.end.y)])
	canvas.draw_colored_polygon(shape, Color(Color(0.82, 0.82, 0.84) if solid else Color.WHITE, alpha))
	# the frame, just inside the shape
	var h := BORDER * 0.5
	var k := slant / maxf(1.0, pill.size.y)
	var frame := PackedVector2Array([Vector2(pill.position.x + h + k * h, pill.position.y + h), Vector2(pill.end.x - h, pill.position.y + h),
		Vector2(pill.end.x - h, pill.end.y - h), Vector2(pill.position.x + slant + h - k * h, pill.end.y - h)])
	frame.append(frame[0])
	frame.append(frame[1])
	canvas.draw_polyline(frame, Color(edge, alpha), BORDER, true)
	var ink := Color(UIKit.DARK, alpha)
	var off := Color(Color(0.55, 0.55, 0.58), alpha)
	if menu and option.get("disabled", false):
		ink = off
	var x := inner.position.x + 12.0
	var right := inner.end.x - 12.0
	var top := float(bar["top"])
	var mid_y := pill.position.y + top * 0.5
	var cap_text: String = bar["cap"]
	if cap_text != "":
		# the level, at the left in small black text, set off by a thin divider after it
		var lv := _line(cap_text, LV_W, LV_PX, true)
		lv.alignment = HORIZONTAL_ALIGNMENT_CENTER
		lv.draw(ci, _snap(Vector2(x, mid_y - lv.get_size().y * 0.5)), Color(Color.BLACK, alpha))
		x += LV_W + LV_GAP
		var rule := _snap(Vector2(x, pill.position.y + 9.0))
		var rule_end := pill.position.y + (top - GAUGE_TUCK - 3.0 if String(bar["gauges"]) != "" else top - 9.0)
		canvas.draw_line(rule, Vector2(rule.x, rule_end), Color(0.72, 0.72, 0.75, alpha), 1.5)
		x += LV_GAP
	if menu:
		_tri(canvas, Vector2(x + ARROW_W * 0.35, mid_y), -1, off if not _can_cycle else (edge if held == "left" else ink))
		_tri(canvas, Vector2(right - ARROW_W * 0.35, mid_y), 1, off if not _can_cycle else (edge if held == "right" else ink))
		x += ARROW_W
	if menu and not aiming:
		_nav_hints(canvas, inner, pill, edge, alpha)
	if String(bar["icon"]) != "":
		# dimmed with the text when the action can't be chosen
		ActionIcons.draw(canvas, String(bar["icon"]), _snap(Vector2(x + ICON_R, mid_y)), ICON_R, alpha * (0.45 if menu and option.get("disabled", false) else 1.0))
		x += ICON_R * 2.0 + ICON_GAP
	# "Bite ► Tadlet": the arrow between the action and its target is the 3D arrow's yellow
	var label: String = bar["label"]
	var parts := label.split(AIM_MARK, true, 1)
	if parts.size() == 2:
		var label_end := x + float(bar["label_w"])
		var font := UIKit.font_body()
		var px := UIKit.body_px(TEXT_PX)
		for i in 2:
			var piece: String = parts[i]
			var p := _line(piece, maxf(8.0, minf(label_end - x, font.get_string_size(piece, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 2.0)))
			var top_y := mid_y - p.get_size().y * 0.5
			p.draw(ci, _snap(Vector2(x, top_y)), ink)
			x += p.get_size().x
			if i == 0:
				# a short yellow pointer, centred on the capitals (the baseline less half the cap height)
				var cy := top_y + font.get_ascent(px) - font.get_ascent(px) * 0.36
				x += AIM_GAP
				_aim_pointer(canvas, Vector2(x, cy), alpha)
				x += AIM_W + AIM_GAP
	else:
		var text := _line(label, float(bar["label_w"]))
		text.draw(ci, _snap(Vector2(x, mid_y - text.get_size().y * 0.5)), ink)
		if String(bar["mark"]) != "":
			var name_w := minf(float(bar["label_w"]), UIKit.font_body().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, UIKit.body_px(TEXT_PX)).x)
			ActionIcons.draw_mark(canvas, String(bar["mark"]), _snap(Vector2(x + name_w + ICON_GAP + MARK_R, mid_y)), MARK_R, alpha)
	var kind: String = bar["gauges"]
	if kind == "":
		return
	# along the bottom, inside the frame: HP, and for the chooser MP, where the part this move would spend slowly flashes
	var ref = bar["ref"]
	var left := maxf(inner.position.x, pill.position.x + slant + BORDER)
	var row := Rect2(left, pill.position.y + top - GAUGE_TUCK, inner.end.x - GAUGE_MARGIN - left, GAUGE_H)
	if kind == "mp":
		# the hero's own bar, once a spell is known: MP only, with an elemental attack's cost flashing
		_mp_gauge(canvas, row, float(GameState.trainer_mp), float(GameState.trainer_max_mp()),
			float(battle.SpellDB.mp_cost(String(option["spell"]))) if option.has("spell") else 0.0, alpha)
		return
	var hp := Rect2(row.position, Vector2(row.size.x * (0.58 if kind == "both" else 1.0), GAUGE_H))
	var hp_ratio := clampf(float(ref.hp) / maxf(1.0, ref.max_hp()), 0.0, 1.0)
	_gauge(canvas, hp, hp_ratio, _battle_hp_color(hp_ratio), alpha)
	if kind != "both":
		return
	var mp := Rect2(hp.end.x, row.position.y, row.size.x - hp.size.x, GAUGE_H)
	var cost := float(battle.MoveDB.mp_cost(String(option["move"]))) if option.has("move") else 0.0
	_mp_gauge(canvas, mp, float(ref.mp), float(ref.max_mp()), cost, alpha)


## Whether the hero's bar carries an MP gauge: once the first elemental attack is learned (outside lessons).
func _trainer_mp_shown(ref) -> bool:
	return typeof(ref) == TYPE_STRING and ref == "trainer_self" and GameState.trainer_mp_unlocked() and not battle.tutorial


## An MP gauge. The MP a choice would spend flashes bright (a pale glow, not the gauge's own blue, so it stands out
## from the MP that stays), with a dark tick where the gauge would end; short of it, the well's edge flashes.
func _mp_gauge(canvas: Control, r: Rect2, have: float, most_mp: float, cost: float, alpha: float) -> void:
	var most := maxf(1.0, most_mp)
	var keep := maxf(0.0, have - cost)
	_gauge(canvas, r, keep / most, MP_COLOR, alpha)
	var well := r.grow(-GAUGE_EDGE)
	if cost > 0.0:
		var pulse := smoothstep(-0.6, 0.6, sin(_clock * 6.0))
		var spend := Rect2(well.position + Vector2(well.size.x * keep / most, 0), Vector2(well.size.x * (minf(have, most) - keep) / most, well.size.y))
		canvas.draw_rect(spend, Color(MP_COLOR.lerp(Color.WHITE, 0.25 + 0.6 * pulse), (0.35 + 0.65 * pulse) * alpha))
		if keep > 0.0:
			canvas.draw_line(Vector2(spend.position.x, well.position.y), Vector2(spend.position.x, well.end.y), Color(UIKit.DARK, 0.8 * alpha), 1.5)
		if have < cost:
			canvas.draw_rect(well, Color(UIKit.ACCENT, (0.3 + 0.6 * pulse) * alpha), false, 1.5)


## A gauge in a white border: a grey well with a coloured fill.
func _gauge(canvas: Control, r: Rect2, ratio: float, col: Color, alpha: float) -> void:
	canvas.draw_rect(r, Color(Color.WHITE, alpha))
	var well := r.grow(-GAUGE_EDGE)
	canvas.draw_rect(well, Color(0.3, 0.3, 0.33, alpha))
	if ratio > 0.0:
		canvas.draw_rect(Rect2(well.position, Vector2(well.size.x * clampf(ratio, 0.0, 1.0), well.size.y)), Color(col, alpha))


func _tri(canvas: Control, c: Vector2, dir: int, col: Color) -> void:
	# (the game's soft arrow, soft_arrow.gd)
	SoftArrow.draw_arrow(canvas, c, Vector2(dir, 0), _pill_h() * 0.13, col)


## The yellow pointer between an action and its target ("Bite ► Tadlet"): a short, wide triangle (the 3D arrow's
## yellow) with a thin dark edge so it reads on white. `at`: the middle of its left side.
func _aim_pointer(canvas: Control, at: Vector2, alpha: float) -> void:
	var c := at + Vector2(AIM_W * 0.5, 0)
	SoftArrow.draw_arrow(canvas, c, Vector2.RIGHT, AIM_H * 0.5 + 1.7, Color(0.3, 0.24, 0.05, alpha))
	SoftArrow.draw_arrow(canvas, c, Vector2.RIGHT, AIM_H * 0.5, Color(TargetArrow.YELLOW, alpha))


## Above and below the chooser's bar: ▲ / ▼ where up / down leads somewhere (another beast, or a turn of the ring),
## otherwise a short, thick rounded line.
func _nav_hints(canvas: Control, inner: Rect2, pill: Rect2, col: Color, alpha: float) -> void:
	var panel = UI.stack.back() if not UI.stack.is_empty() else null
	if panel == null or not panel.has_method("can_move"):
		return
	var cx := _snap(Vector2(inner.get_center().x, 0)).x
	for dir in [-1, 1]:
		var y := pill.position.y - NAV_GAP - NAV_SIZE * 0.5 if dir < 0 else pill.end.y + NAV_GAP + NAV_SIZE * 0.5
		var shadow := Color(0, 0, 0, 0.35 * alpha)
		if panel.can_move(dir):
			SoftArrow.draw_arrow(canvas, Vector2(cx, y + 1.5), Vector2(0, dir), NAV_SIZE * 1.05, shadow)
			SoftArrow.draw_arrow(canvas, Vector2(cx, y), Vector2(0, dir), NAV_SIZE * 1.05, Color(col, alpha))
		else:
			var a := Vector2(cx - NAV_SIZE, y)
			var b := Vector2(cx + NAV_SIZE, y)
			var w := 4.0
			canvas.draw_line(a + Vector2(0, 1.5), b + Vector2(0, 1.5), shadow, w)
			for end in [a, b]:
				canvas.draw_circle(end + Vector2(0, 1.5), w * 0.5, shadow)
			canvas.draw_line(a, b, Color(col, 0.75 * alpha), w)
			for end in [a, b]:
				canvas.draw_circle(end, w * 0.5, Color(col, 0.75 * alpha))
