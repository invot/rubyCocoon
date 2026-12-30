extends RefCounted
## Every adjustable setting, shared by the Start book's Settings page and the title screen's Settings window.
## Each row: {text, value, adjust: Callable(dir), act: Callable(), help, right_width (optional)}.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const CodexDB = preload("res://scripts/data/codex_db.gd")


static func rows() -> Array:
	var out := []
	var heights: Array = Prefs.resolution_choices()
	var ri: int = heights.find(Prefs.effective_render_height())
	var height_help := "This phone: %dp to %dp." % [heights.front(), heights.back()] if Prefs.is_mobile() \
		else "3D resolution: 540p, 720p, 1080p or 1440p."
	out.append({"text": "Resolution", "value": "%dp" % Prefs.effective_render_height(), "right_width": 210,
		"adjust": func(d): Prefs.set_value("render_height", heights[posmod(ri + d, heights.size())]),
		"act": func(): Prefs.set_value("render_height", heights[posmod(ri + 1, heights.size())]),
		"help": "%s Lower is faster, with crisp pixels. Menus stay sharp. %s." % [height_help, adjust_hint()]})
	var tiers: Array = Prefs.quality_choices()
	var qi: int = tiers.find(Prefs.render_tier())
	var tier_help := "Min: no dynamic shadows, glow or anti-aliasing. Mid: soft shadows, glow and 2x anti-aliasing. Both run at 30 fps. High: Mid's graphics at 60 fps."
	if Prefs.is_weak_phone():
		tier_help = "This phone runs Min only: 30 fps, no dynamic shadows, glow or anti-aliasing."
	elif Prefs.is_mobile():
		tier_help += " Max: 60 fps, finer distant shapes and a soft-focus backdrop."
	else:
		tier_help += " Max: 60 fps, 4x anti-aliasing and supported ambient occlusion."
	# A single choice changes nothing, so a saved tier this device draws lower is not overwritten.
	var step_tier := func(d):
		if tiers.size() > 1:
			Prefs.set_value("graphics_quality", tiers[posmod(qi + d, tiers.size())])
	out.append({"text": "Graphics", "value": Prefs.render_tier().capitalize(), "right_width": 210,
		"adjust": step_tier, "act": step_tier.bind(1),
		"help": "%s Works at any resolution." % tier_help})
	var pct := func(v: float): return "%d%%" % int(round(v * 100))
	out.append({"text": "Music", "value": pct.call(Prefs.music_volume), "right_width": 150,
		"adjust": func(d): Prefs.set_value("music_volume", clampf(snappedf(Prefs.music_volume + 0.1 * d, 0.1), 0.0, 1.0)),
		"act": func(): Prefs.set_value("music_volume", 0.0 if Prefs.music_volume >= 1.0 else clampf(snappedf(Prefs.music_volume + 0.1, 0.1), 0.0, 1.0)),
		"help": "Music volume. %s." % adjust_hint()})
	out.append({"text": "Sounds", "value": pct.call(Prefs.sfx_volume), "right_width": 150,
		"adjust": func(d): Prefs.set_value("sfx_volume", clampf(snappedf(Prefs.sfx_volume + 0.1 * d, 0.1), 0.0, 1.0)),
		"act": func(): Prefs.set_value("sfx_volume", 0.0 if Prefs.sfx_volume >= 1.0 else clampf(snappedf(Prefs.sfx_volume + 0.1, 0.1), 0.0, 1.0)),
		"help": "Sound effect volume. %s." % adjust_hint()})
	var speeds := [["Slow", 30.0], ["Normal", 60.0], ["Fast", 120.0], ["Instant", 0.0]]
	var cur_speed := 1
	for i in speeds.size():
		if absf(float(speeds[i][1]) - Prefs.text_speed) < 1.0:
			cur_speed = i
	out.append({"text": "Text speed", "value": speeds[cur_speed][0], "right_width": 150,
		"adjust": func(d): Prefs.set_value("text_speed", float(speeds[posmod(cur_speed + d, speeds.size())][1])),
		"act": func(): Prefs.set_value("text_speed", float(speeds[posmod(cur_speed + 1, speeds.size())][1])),
		"help": "How fast dialogue appears."})
	if CodexDB.has_codex():
		var codex_on := not GameState.flag("codex_off")
		out.append({"text": "Codex tips", "value": "On" if codex_on else "Off", "right_width": 150,
			"adjust": func(_d): GameState.set_flag("codex_off", codex_on),
			"act": func(): GameState.set_flag("codex_off", codex_on),
			"help": "On: your Codex chimes in the first time something new comes up in battle. Off: it stays quiet, but you can still ask it anything."})
	var gems: Array = UIKit.ACCENT_ORDER
	var gi := maxi(0, gems.find(UIKit.accent_name))
	out.append({"text": "Color", "value": UIKit.gem_name(gems[gi]), "right_width": 150,
		"adjust": func(d): Prefs.set_value("accent", gems[posmod(gi + d, gems.size())]),
		"act": func(): Prefs.set_value("accent", gems[posmod(gi + 1, gems.size())]),
		"help": "The color used for window tints, headings and bars: Ruby, Sapphire, Emerald or Hematite."})
	var inputs := Prefs.available_inputs()
	var current := maxi(0, inputs.find(Prefs.effective_input()))
	out.append({"text": "Input", "value": Prefs.effective_input().capitalize(), "right_width": 240,
		"adjust": func(d): Prefs.set_value("input_mode", inputs[posmod(current + d, inputs.size())]),
		"act": func(): Prefs.set_value("input_mode", inputs[posmod(current + 1, inputs.size())]),
		"help": "Choose an available input. Controls are fixed."})
	out.append({"text": "Key guide", "value": "On" if Prefs.show_key_legend else "Off", "right_width": 150,
		"adjust": func(_d): Prefs.set_value("show_key_legend", not Prefs.show_key_legend),
		"act": func(): Prefs.set_value("show_key_legend", not Prefs.show_key_legend),
		"help": "The strip at the bottom of the screen that shows which keys do what."})
	out.append({"text": "Diagonal movement", "value": "On" if Prefs.diagonal_movement else "Off", "right_width": 150,
		"adjust": func(_d): Prefs.set_value("diagonal_movement", not Prefs.diagonal_movement),
		"act": func(): Prefs.set_value("diagonal_movement", not Prefs.diagonal_movement),
		"help": "On: move eight ways with two arrow keys, the controller stick or d-pad, or the touch pad's corners. Off: move four ways. You cannot cut blocked corners. Hold B to run."})
	if not Prefs.is_mobile():
		out.append({"text": "Fullscreen", "value": "On" if Prefs.fullscreen else "Off", "right_width": 150,
			"adjust": func(_d): Prefs.set_value("fullscreen", not Prefs.fullscreen),
			"act": func(): Prefs.set_value("fullscreen", not Prefs.fullscreen),
			"help": "On: play full screen. Off: play in a window."})
		out.append({"text": "Window size", "value": window_size_text(), "right_width": 210,
			"adjust": func(d): Prefs.set_value("window_size", Prefs.WINDOW_SIZES[posmod(window_size_index() + d, Prefs.WINDOW_SIZES.size())]),
			"act": func(): Prefs.set_value("window_size", Prefs.WINDOW_SIZES[posmod(window_size_index() + 1, Prefs.WINDOW_SIZES.size())]),
			"help": "The size of the window when it is not fullscreen. The 3D scene keeps its own Resolution."})
	return out


## The hint shown with adjustable settings, matching the way the player changes them.
static func adjust_hint() -> String:
	return "Tap to change it" if UI.is_touch() else "Use ◄/► to adjust"


## The current window size for the Window size row: the saved choice, else the window's own size.
static func window_size_text() -> String:
	var size := Prefs.window_size
	if size == Vector2i.ZERO:
		size = DisplayServer.window_get_size()
		if size.x <= 0 or size.y <= 0:
			size = Prefs.DEFAULT_WINDOW_SIZE
	return "%d x %d" % [size.x, size.y]


## Where the Window size row starts when no size has been chosen yet: the closest saved choice to the window.
static func window_size_index() -> int:
	if Prefs.window_size in Prefs.WINDOW_SIZES:
		return Prefs.WINDOW_SIZES.find(Prefs.window_size)
	var h := DisplayServer.window_get_size().y
	if h <= 0:
		return Prefs.WINDOW_SIZES.find(Prefs.DEFAULT_WINDOW_SIZE)
	var best := 0
	for i in Prefs.WINDOW_SIZES.size():
		if absi(Prefs.WINDOW_SIZES[i].y - h) < absi(Prefs.WINDOW_SIZES[best].y - h):
			best = i
	return best
