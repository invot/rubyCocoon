extends "res://scripts/ui/modal.gd"
## Settings opened from the title screen: the same adjustable rows as the Start book's Settings page, in one window.
## Up/Down (or taps) choose a row, Left/Right adjust it, A or a tap steps it on, and B closes. Every change applies
## and saves at once, so the title art and menu show it straight away.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ScrollRail = preload("res://scripts/ui/scroll_rail.gd")
const SettingsOptions = preload("res://scripts/ui/settings_options.gd")

var rows: Array = []
var row_buttons: Array = []
var focus_row := 0
var _window: PanelContainer
var _list_box: VBoxContainer
var _list_scroll: ScrollContainer
var _detail_box: VBoxContainer
var _detail_scroll: ScrollContainer
var _changing := false
var _built_gem := ""


func _ready() -> void:
	dim = 0.45
	_window = PanelContainer.new()
	_window.add_theme_stylebox_override("panel", UIKit.window(Vector4(8, 4, 8, 4)))
	add_child(_window)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	_window.add_child(body)
	body.add_child(UIKit.header("Settings", UIKit.HEAD, UIKit.HEAD_SIZE))
	body.add_child(UIKit.divider(0.0, "right"))
	var panes := HBoxContainer.new()
	panes.add_theme_constant_override("separation", 18)
	panes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(panes)
	var left := HBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.56
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panes.add_child(left)
	_list_scroll = _scroller()
	_list_scroll.follow_focus = true
	left.add_child(_list_scroll)
	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 0)
	_list_scroll.add_child(_list_box)
	left.add_child(ScrollRail.new().setup(_list_scroll))
	var right := HBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 0.44
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panes.add_child(right)
	_detail_scroll = _scroller()
	right.add_child(_detail_scroll)
	_detail_scroll.add_child(_column_spacer())
	_detail_box = VBoxContainer.new()
	_detail_box.add_theme_constant_override("separation", 8)
	_detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_scroll.add_child(_detail_box)
	right.add_child(ScrollRail.new().setup(_detail_scroll))
	resized.connect(_layout)
	if is_instance_valid(Prefs):
		Prefs.changed.connect(_on_prefs_changed)
	_rebuild(0, 0)
	_layout()
	_settle_focus.call_deferred(0, 0)


func _column_spacer() -> Control:
	var c := Control.new()
	c.custom_minimum_size.x = 8
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _scroller() -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return sc


func _layout() -> void:
	if not is_instance_valid(_window):
		return
	var vp := size if size.x > 0 else get_viewport_rect().size
	var reserve: float = UI.bottom_reserve() if is_instance_valid(UI) else 0.0
	var w := minf(vp.x - 48.0, 1120.0)
	var avail := vp.y - reserve
	var h := minf(avail - 36.0, 640.0)
	_window.size = Vector2(w, h)
	_window.position = Vector2((vp.x - w) / 2.0, maxf(18.0, (avail - h) / 2.0))


func _clear(c: Control) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()


func _rebuild(keep := -1, keep_scroll := -1) -> void:
	if keep < 0:
		keep = focus_row
	if keep_scroll < 0:
		keep_scroll = _list_scroll.scroll_vertical if is_instance_valid(_list_scroll) else 0
	_built_gem = UIKit.accent_name
	_clear(_list_box)
	rows = SettingsOptions.rows()
	row_buttons = []
	for i in rows.size():
		_add_row(rows[i], i)
	keep = clampi(keep, 0, maxi(rows.size() - 1, 0))
	focus_row = keep
	_show_detail(keep)
	if keep < row_buttons.size():
		(row_buttons[keep] as Button).grab_focus()
	_settle_focus.call_deferred(keep, keep_scroll)


## Wait for the scroll container to lay its new rows out, then keep the chosen row in view at its old scroll place.
func _settle_focus(i: int, keep_scroll: int) -> void:
	await get_tree().process_frame
	if not is_inside_tree() or closed or i >= row_buttons.size():
		return
	_list_scroll.scroll_vertical = keep_scroll
	var b: Button = row_buttons[i]
	if is_instance_valid(b) and b.is_inside_tree():
		b.grab_focus()
		_list_scroll.ensure_control_visible(b)


func _add_row(row: Dictionary, idx: int) -> void:
	var b := Button.new()
	b.text = String(row["text"])
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, UIKit.row_h())
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var rl := UIKit.label("     %s     " % String(row["value"]), UIKit.BUTTON_FONT_SIZE, UIKit.GOLD)
	UIKit.follow_row(b, rl, UIKit.GOLD)
	rl.draw.connect(_value_arrows.bind(rl))
	var value_width := UIKit.font_body().get_string_size(rl.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		rl.get_theme_font_size("font_size")).x
	var right_width := maxf(float(row.get("right_width", 110)), value_width + 8.0)
	rl.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	rl.offset_left = -right_width - 8.0
	rl.offset_right = -8
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(rl)
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 22
	empty.content_margin_right = 12 + right_width
	var hl := UIKit.highlight(right_width)
	b.add_theme_stylebox_override("normal", empty)
	b.add_theme_stylebox_override("disabled", empty)
	for st in ["hover", "focus", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, hl)
	b.pressed.connect(_cycle.bind(idx))
	b.focus_entered.connect(_on_row_focus.bind(idx))
	b.mouse_entered.connect(func() -> void:
		if not closed and is_instance_valid(b):
			b.grab_focus())
	_list_box.add_child(b)
	row_buttons.append(b)


func _value_arrows(rl: Label) -> void:
	var fs := rl.get_theme_font_size("font_size")
	var tw := rl.get_theme_font("font").get_string_size(rl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var col := rl.get_theme_color("font_color")
	var y := rl.size.y / 2.0
	var s := fs * 0.2
	load("res://scripts/ui/soft_arrow.gd").draw_arrow(rl, Vector2(rl.size.x - tw + fs * 0.5, y), Vector2.LEFT, s, col)
	load("res://scripts/ui/soft_arrow.gd").draw_arrow(rl, Vector2(rl.size.x - fs * 0.5, y), Vector2.RIGHT, s, col)


func _show_detail(i: int) -> void:
	_clear(_detail_box)
	if i < 0 or i >= rows.size():
		return
	var help := UIKit.label(String(rows[i]["help"]), 24, UIKit.INK)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size.x = 120
	_detail_box.add_child(help)
	var close_hint := "Tap B to close." if UI.is_touch() else "Press B to close."
	var hint := UIKit.label(close_hint, 20, UIKit.DIM)
	_detail_box.add_child(hint)
	_detail_scroll.scroll_vertical = 0


func _on_row_focus(i: int) -> void:
	if _changing or i == focus_row:
		return
	Sfx.play("select")
	focus_row = i
	_show_detail(i)


func _cycle(i: int) -> void:
	if _changing or closed or i >= rows.size():
		return
	Sfx.play("confirm")
	_changing = true
	(rows[i]["act"] as Callable).call()
	_changing = false
	_rebuild(i)


func _on_prefs_changed() -> void:
	if _changing or closed or not is_inside_tree():
		return
	if _built_gem != UIKit.accent_name:
		_window.add_theme_stylebox_override("panel", UIKit.window(Vector4(8, 4, 8, 4)))
	_rebuild(focus_row)


func on_input(ev: InputEvent) -> void:
	if closed:
		return
	if ev.is_echo() and not (ev.is_action("ui_left") or ev.is_action("ui_right")):
		return
	if not ev.is_pressed():
		return
	if ev.is_action_pressed("ui_cancel") or ev.is_action_pressed("menu"):
		Sfx.play("back")
		close()
		return
	var dir := 0
	if ev.is_action_pressed("ui_left", true):
		dir = -1
	elif ev.is_action_pressed("ui_right", true):
		dir = 1
	if dir == 0 or focus_row >= rows.size():
		return
	_changing = true
	(rows[focus_row]["adjust"] as Callable).call(dir)
	_changing = false
	Sfx.play("toggle")
	_rebuild(focus_row)
