extends Node
## Player settings, saved independently of the game's save slots.

const PATH := "user://settings.cfg"
const RESOLUTIONS := [540, 720, 1080, 1440]
## Any other phone can also drop below 540p; a mid-range one starts at 432p.
const PHONE_RESOLUTIONS := [360, 432, 540, 720, 1080, 1440]
## What a weak phone is offered instead; it starts at the first (720p on Min graphics only).
const WEAK_RESOLUTIONS := [360, 432, 540, 720]
const QUALITY_ORDER := ["min", "mid", "high", "max"]
## Window sizes offered when the game is windowed on a desktop. Zero means no saved choice: keep the window as it is.
const WINDOW_SIZES := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const DEFAULT_WINDOW_SIZE := Vector2i(1920, 1080)

var music_volume := 0.8
var sfx_volume := 0.9
## characters per second in dialogue boxes; 0 = instant
var text_speed := 60.0
## "auto" (touch controls only on touch devices), "on", "off"
var touch_controls := "auto"
## Empty keeps automatic selection for existing settings. Explicit choices persist across launches.
var input_mode := ""
## Eight-way field movement; older settings keep four-way movement.
var diagonal_movement := false
var _hardware_keyboard := false
var show_key_legend := true
var fullscreen := false
## Internal 3D height; width follows the window's aspect. The UI keeps its full resolution.
## A weak phone starts lower (default_render_height). Assigning it counts as the player's choice, as for the tier.
var render_height := 540:
	set(value):
		render_height = value
		render_chosen = true
var render_chosen := false
## Phones start lighter (default_quality). Assigning it counts as the player's choice; an unchosen one follows the default.
var graphics_quality := "max":
	set(value):
		graphics_quality = value
		graphics_chosen = true
var graphics_chosen := false
## Tests only: treat this phone as a weak one (the command line's --weak_gpu does the same), or as a mid-range one.
var force_weak_phone := false
var force_middle_phone := false
## Frame limits on every device: Min and Mid at the lower rate, for an even picture and a cooler device; High and Max
## at the full one.
const LOW_TIER_FPS := 30
const FULL_FPS := 60
## Tests and measurement tools only: true drops the tier limits (a phone still stops at 60), so tests run as fast as
## they can and frame times show what a frame costs.
var ignore_tier_limits := false
var _cap_lifts := 0
## Windowed size on desktop; zero keeps the window's own size (also preserves command-line --resolution).
var window_size := Vector2i.ZERO
var _window_size_applied := Vector2i.ZERO
var _browser_mobile: Variant = null
## the gem the menus are tinted with: one of UIKit.ACCENTS ("ruby", "sapphire", "emerald", "hematite")
var accent := "ruby"

signal changed


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_prefs()
	_hardware_keyboard = DisplayServer.has_hardware_keyboard()
	if OS.has_feature("android"):
		DisplayServer.set_hardware_keyboard_connection_change_callback(_keyboard_changed)
	apply()
	add_child(load("res://scripts/gfx/render_quality.gd").new())


## Explicit override for isolated settings tests; ordinary play always uses PATH.
func prefs_path() -> String:
	for arg in OS.get_cmdline_user_args():
		if (arg.begins_with("--prefs_path=res://build/") or arg.begins_with("--prefs_path=user://bench/vo/")) and not ".." in arg:
			return arg.trim_prefix("--prefs_path=")
	return PATH


func load_prefs() -> void:
	diagonal_movement = false
	graphics_quality = default_quality()
	graphics_chosen = false
	render_height = default_render_height()
	render_chosen = false
	var c := ConfigFile.new()
	if c.load(prefs_path()) != OK:
		return
	music_volume = float(c.get_value("audio", "music", music_volume))
	sfx_volume = float(c.get_value("audio", "sfx", sfx_volume))
	text_speed = float(c.get_value("game", "text_speed", text_speed))
	touch_controls = String(c.get_value("controls", "touch", touch_controls))
	input_mode = String(c.get_value("controls", "input", ""))
	var diagonal: Variant = c.get_value("controls", "diagonal_movement", false)
	diagonal_movement = diagonal if diagonal is bool else false
	if not input_mode in ["", "screen", "keyboard", "controller"]:
		input_mode = ""
	show_key_legend = bool(c.get_value("controls", "key_legend", show_key_legend))
	fullscreen = bool(c.get_value("video", "fullscreen", fullscreen))
	# Files from before the "chosen" flags can't tell a choice from the old default, so their values are kept.
	if c.has_section_key("video", "render_height") and bool(c.get_value("video", "render_chosen", true)):
		render_height = int(c.get_value("video", "render_height"))
	if c.has_section_key("video", "graphics_quality") and bool(c.get_value("video", "graphics_chosen", true)):
		graphics_quality = String(c.get_value("video", "graphics_quality"))
	window_size = Vector2i(int(c.get_value("video", "window_width", 0)), int(c.get_value("video", "window_height", 0)))
	if window_size.x <= 0 or window_size.y <= 0:
		window_size = Vector2i.ZERO
	_validate_video()
	accent = String(c.get_value("ui", "accent", accent))
	# (an old "style" value, Pixel or Classic, is ignored: there is one look now)
	# the old highlight colours became gems
	accent = {"red": "ruby", "blue": "sapphire", "green": "emerald", "silver": "hematite", "purple": "ruby"}.get(accent, accent)


func save_prefs() -> void:
	var c := ConfigFile.new()
	c.set_value("audio", "music", music_volume)
	c.set_value("audio", "sfx", sfx_volume)
	c.set_value("game", "text_speed", text_speed)
	c.set_value("controls", "touch", touch_controls)
	c.set_value("controls", "input", input_mode)
	c.set_value("controls", "diagonal_movement", diagonal_movement)
	c.set_value("controls", "key_legend", show_key_legend)
	c.set_value("video", "fullscreen", fullscreen)
	c.set_value("video", "render_height", render_height)
	c.set_value("video", "render_chosen", render_chosen)
	c.set_value("video", "graphics_quality", graphics_quality)
	c.set_value("video", "graphics_chosen", graphics_chosen)
	c.set_value("video", "window_width", window_size.x)
	c.set_value("video", "window_height", window_size.y)
	c.set_value("ui", "accent", accent)
	DirAccess.make_dir_recursive_absolute(prefs_path().get_base_dir())
	c.save(prefs_path())


func apply() -> void:
	_validate_video()
	if is_instance_valid(Sfx):
		Sfx.set_volumes(music_volume, sfx_volume)
	if not is_mobile() and not OS.has_feature("web") and DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want and (fullscreen or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN):
			DisplayServer.window_set_mode(want)
			if not fullscreen:
				_window_size_applied = Vector2i.ZERO
		if not fullscreen and window_size != Vector2i.ZERO and _window_size_applied != window_size:
			var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
			var target := window_size
			if usable.size.x > 0 and usable.size.y > 0:
				target = Vector2i(mini(target.x, usable.size.x), mini(target.y, usable.size.y))
				DisplayServer.window_set_size(target)
				DisplayServer.window_set_position(usable.position + (usable.size - target) / 2)
			else:
				DisplayServer.window_set_size(target)
			_window_size_applied = window_size
		elif window_size == Vector2i.ZERO:
			_window_size_applied = Vector2i.ZERO
	Engine.max_fps = frame_cap()
	changed.emit()


func _validate_video() -> void:
	if not render_height in RESOLUTIONS and not render_height in WEAK_RESOLUTIONS:
		render_height = default_render_height()
		render_chosen = false
	if not graphics_quality in QUALITY_ORDER:
		graphics_quality = default_quality()
		graphics_chosen = false
	if window_size != Vector2i.ZERO and not window_size in WINDOW_SIZES:
		window_size = Vector2i.ZERO


func render_size(window_size: Vector2i) -> Vector2i:
	var height := maxi(1, window_size.y)
	var lines := effective_render_height()
	return Vector2i(maxi(2, roundi(float(window_size.x) * lines / height)), lines)


## Desktop keeps every effect by default. A weak phone starts at Min, the only tier a Galaxy A71 holds;
## other phones start at Mid.
func default_quality() -> String:
	if not is_mobile():
		return "max"
	return "min" if is_weak_phone() else "mid"


## Where each class of device starts: 360p on a weak phone (a Galaxy A71 measured well under 30 fps at 540p, even on
## Min), 432p on a mid-range one, 540p on a strong phone and on desktop.
func default_render_height() -> int:
	if is_weak_phone():
		return WEAK_RESOLUTIONS[0]
	return 432 if is_middle_phone() else 540


## Phones at or below the level where Mid and Max lose the Vulkan device (Galaxy A71, Adreno 618).
## --weak_gpu treats this device as one, to try the phone behaviour on a desktop (with --touch).
func is_weak_phone() -> bool:
	return is_mobile() and (force_weak_phone or "--weak_gpu" in OS.get_cmdline_user_args()
		or weak_gpu(RenderingServer.get_video_adapter_name()))


## A phone between the two: it keeps Mid's shadows and glow, and starts with fewer pixels.
func is_middle_phone() -> bool:
	return is_mobile() and not is_weak_phone() and (force_middle_phone or middle_gpu(RenderingServer.get_video_adapter_name()))


## Adreno 640-649 and 710-729, Mali-G76 to G78 and G510 to G615, and Xclipse 500s. Flagship and unrecognised chips
## are neither this nor weak.
static func middle_gpu(adapter: String) -> bool:
	if weak_gpu(adapter):
		return false
	var found := RegEx.create_from_string("Adreno[^0-9]*([0-9]{3})").search(adapter)
	if found != null:
		var adreno := int(found.get_string(1))
		return adreno < 650 or (adreno >= 700 and adreno < 730)
	found = RegEx.create_from_string("Mali-G([0-9]+)").search(adapter)
	if found != null:
		var mali := int(found.get_string(1))
		return mali < 100 or (mali >= 500 and mali < 700)
	return RegEx.create_from_string("Xclipse[^0-9]*5[0-9]{2}").search(adapter) != null


## Adreno below 640 and 700-709, Mali-T, Mali-G below G76, and PowerVR. Unrecognised names count as capable.
static func weak_gpu(adapter: String) -> bool:
	if adapter.contains("PowerVR") or adapter.contains("Mali-T"):
		return true
	var found := RegEx.create_from_string("Adreno[^0-9]*([0-9]{3})").search(adapter)
	if found != null:
		var adreno := int(found.get_string(1))
		return adreno < 640 or (adreno >= 700 and adreno < 710)
	found = RegEx.create_from_string("Mali-G([0-9]+)").search(adapter)
	if found == null:
		return false
	# two-digit names are the older line (G31-G78), three-digit ones (G310 up) the newer
	var model := int(found.get_string(1))
	return model < 76 or model == 310


## The tier that is drawn. A weak phone draws every tier as Min, so a saved Mid or Max never leaves it crashing;
## the saved choice stays as it is.
func render_tier() -> String:
	return "min" if is_weak_phone() else graphics_quality


## The level whose effects are drawn: High looks as Mid does, at the full frame rate.
func look_tier() -> String:
	var tier := render_tier()
	return "mid" if tier == "high" else tier


## The most frames a second to draw, 0 for no limit. Loading and testing ignore the tier: only a phone stops them,
## at 60, since chasing a 120-144 Hz screen makes uneven frames and heats it until it throttles.
func frame_cap() -> int:
	if ignore_tier_limits or _cap_lifts > 0:
		return FULL_FPS if is_mobile() else 0
	return FULL_FPS if render_tier() in ["high", "max"] else LOW_TIER_FPS


## Loading gives way to the screen once a frame, so a tier limit would stretch it. Every true needs its false.
func lift_frame_cap(on: bool) -> void:
	_cap_lifts = maxi(0, _cap_lifts + (1 if on else -1))
	Engine.max_fps = frame_cap()


## The tiers Settings offers.
func quality_choices() -> Array:
	return ["min"] if is_weak_phone() else QUALITY_ORDER


## The resolutions Settings offers: desktop 540p to 1440p, a phone from 360p up; a weak phone stops at 720p, or at
## 540p if a higher tier is saved.
func resolution_choices() -> Array:
	if not is_weak_phone():
		return PHONE_RESOLUTIONS if is_mobile() else RESOLUTIONS
	return WEAK_RESOLUTIONS if graphics_quality == "min" else WEAK_RESOLUTIONS.slice(0, 3)


## The 3D height that is drawn; a saved height outside the device's range is kept, and drawn at the nearest end.
func effective_render_height() -> int:
	var heights := resolution_choices()
	return clampi(render_height, heights.front(), heights.back())


## Smooth both ways: bilinear when enlarging a lower resolution (never blocky pixels) and when reducing a higher one.
func render_filter(_window_size: Vector2i) -> int:
	return CanvasItem.TEXTURE_FILTER_LINEAR


## A mild sharpen after enlarging (resolve_sharpen.gdshader), on Forward+ and Mobile only; Compatibility (desktop
## OpenGL, the web) keeps plain bilinear. No pass at or above the window's height.
func render_sharpen(window_size: Vector2i) -> bool:
	return effective_render_height() < window_size.y and RenderingServer.get_current_rendering_method() != "gl_compatibility"


func set_value(key: String, value) -> void:
	set(key, value)
	apply()
	save_prefs()


## True on phones and tablets (including mobile web browsers).
func is_mobile() -> bool:
	if OS.has_feature("web"):
		if _browser_mobile == null:
			_browser_mobile = JavaScriptBridge.eval("window.rubyMobileBrowser", true)
		if _browser_mobile != null:
			return bool(_browser_mobile)
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or "--touch" in OS.get_cmdline_user_args()


func is_desktop_web() -> bool:
	return OS.has_feature("web") and not is_mobile()


func touch_enabled() -> bool:
	# Desktop web always uses the key guide, including touchscreen laptops and old saved pad settings.
	if is_desktop_web():
		return false
	if input_mode != "" or is_instance_valid(Controllers) and Controllers.connected():
		return effective_input() == "screen"
	match touch_controls:
		"on":
			return true
		"off":
			return false
	return is_mobile() or (DisplayServer.is_touchscreen_available() and OS.has_feature("web"))


func _keyboard_changed(connected: bool) -> void:
	_hardware_keyboard = connected
	changed.emit()


## Touchscreen controls only appear as a choice on a touch-capable device; desktop web stays keyboard based.
func available_inputs() -> Array[String]:
	var modes: Array[String] = []
	if not is_desktop_web() and (is_mobile() or DisplayServer.is_touchscreen_available()):
		modes.append("screen")
	if _hardware_keyboard or not is_mobile():
		modes.append("keyboard")
	if is_instance_valid(Controllers) and Controllers.connected():
		modes.append("controller")
	return modes


func effective_input() -> String:
	var modes := available_inputs()
	if input_mode in modes:
		return input_mode
	if "controller" in modes:
		return "controller"
	if "screen" in modes and is_mobile():
		return "screen"
	return "keyboard" if "keyboard" in modes else "screen"
