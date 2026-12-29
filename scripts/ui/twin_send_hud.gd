extends Control
## The send-a-twin buttons of the wind temple's plate rooms (world/temple_plates.gd): one each for Tam and Saffi,
## stacked in the bottom right corner (the middle stays clear for what is just below the hero: an updraft). Tap or
## click one, press T / Y, or the pad's left / right shoulder.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ControllerLayout = preload("res://scripts/core/controller_layout.gd")

const ACTIONS := ["send_tam", "send_saffi"]
const GAP := 10.0
const MARGIN := 14.0

var world
## called with the twin (0 Tam, 1 Saffi) when their button is used
var order: Callable
## the twin's button text, without its key
var caption: Callable
var buttons: Array[Button] = []


func setup(w, on_order: Callable, names: Callable) -> Control:
	world = w
	order = on_order
	caption = names
	return self


func _ready() -> void:
	name = "TwinSendHud"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in ACTIONS.size():
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		UIKit.plate_button(b, Vector4(14, 0, 14, 0))
		b.pressed.connect(_press.bind(i))
		add_child(b)
		buttons.append(b)
	_lay_out()


## Whether the buttons are up: not while anything else has the screen or the hero is being carried.
func usable() -> bool:
	if not is_instance_valid(world) or world.busy or world.frozen or UI.busy():
		return false
	return GameState.main == null or not GameState.main.in_battle


func _process(_delta: float) -> void:
	if not is_instance_valid(world) or world.is_queued_for_deletion():
		queue_free()
		return
	visible = usable()
	if visible:
		_lay_out()


func _key_name(i: int) -> String:
	match Prefs.effective_input():
		"keyboard":
			return ["T", "Y"][i]
		"controller":
			return (["L1", "R1"] if String(Controllers.layout).begins_with("ps") else ["LB", "RB"])[i]
	return ""


func _lay_out() -> void:
	var wide := 160.0
	for i in buttons.size():
		var b := buttons[i]
		var key := _key_name(i)
		var text := String(caption.call(i)) + ("" if key == "" else "  [%s]" % key)
		if b.text != text:
			b.text = text
		wide = maxf(wide, b.get_minimum_size().x)
	var safe := UIKit.safe_rect(self)
	var bottom := safe.end.y - UI.bottom_reserve()
	# above the touch pad's A / B
	if UI.is_touch():
		var faces: Rect2 = UI.controls.cluster_zone(["a", "b"], 0.0)
		if faces.has_area():
			bottom = faces.position.y
	var y := bottom - MARGIN
	for i in range(buttons.size() - 1, -1, -1):
		# (only written when they change: resizing a button every frame would drop a press half-way)
		var b := buttons[i]
		var size_now := Vector2(wide, UIKit.row_h())
		if b.size != size_now:
			b.size = size_now
		y -= b.size.y
		b.position = Vector2(safe.end.x - wide - MARGIN, y).round()
		y -= GAP


func _press(i: int) -> void:
	if usable():
		order.call(i)


## (no _input that swallows a finger on a button: the button reads the touch itself, and the hero doesn't walk there)
func _unhandled_input(ev: InputEvent) -> void:
	if not usable():
		return
	for i in ACTIONS.size():
		if ev.is_action_pressed(ACTIONS[i]):
			get_viewport().set_input_as_handled()
			_press(i)
