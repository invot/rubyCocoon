extends Node3D
## The state of battle.gd: its signals, constants, variables, inner classes and static functions, and stand-ins for
## the functions that one part calls and a later part defines. The parts extend each other in this order:
## battle_base.gd -> battle_stage.gd -> battle_flow.gd -> battle_commands.gd -> battle_actions.gd -> battle_effects.gd -> battle.gd.

## Turn-based ring battle (as in Jade Cocoon 2). Each trainer stands in the middle of a ring of eight slots (ring.gd):
## a side per element, with corners between. One side faces the foe: its three beasts fight, using only that side's
## element (and plain, neutral moves). At the start of each turn a trainer may turn the ring to another side with a
## beast standing on it. You choose your own action, then a move for each of your three beasts (command_panel.gd,
## in the floating menu beside the outlined 3D actor); then the two sides take their turns, the faster side first (its beasts' speed and
## its trainer's level). The foe's choices are never shown: they happen on its turn.
## If a side's middle beast is down (or its middle slot is empty), its trainer can be attacked directly: each hit
## breaks a shield point, and a hit with no shield left loses the battle. A trainer battle ends only that way, or
## when someone forfeits. Wild beasts have no ring and no trainer: beat them all to win.
## Guests (battle_guest.gd) fight beside you off the ring: their own actions, targetable, never felled. In Valkoog the
## shield points read as the Air Shield, with its gauge and one-point warning.
## Fire = offense tanks, Water = healers, Earth = defenders, Air = status/evasion, Ghost = Legion.

signal finished(result: String)
## The first reward film replaces the arena for the rest of this battle's closing sequence.
signal reward_film_started
var _reward_film_started := false

const Beasts = preload("res://scripts/core/beasts.gd")
const OutdoorLight = preload("res://scripts/gfx/outdoor_light.gd")
const WaterShader = preload("res://scripts/gfx/water.gdshader")
const MoveDB = preload("res://scripts/data/move_db.gd")
const RaceDB = preload("res://scripts/data/race_db.gd")
const ItemDB = preload("res://scripts/data/item_db.gd")
const SongDB = preload("res://scripts/data/song_db.gd")
const Elements = preload("res://scripts/data/elements.gd")
const WorldDB = preload("res://scripts/data/world_db.gd")
const PixelArt = preload("res://scripts/gfx/pixel_art.gd")
const VA = preload("res://scripts/gfx/voxel_assets.gd")
const SummonFX = preload("res://scripts/battle/summon_fx.gd")
const VB = preload("res://scripts/gfx/voxel_beast.gd")
const BeastModel = preload("res://scripts/gfx/beast_model.gd")
const CastGlow = preload("res://scripts/gfx/cast_glow.gd")
const Rig = preload("res://scripts/gfx/beast_rig.gd")
const VP = preload("res://scripts/gfx/voxel_props.gd")
const VPer = preload("res://scripts/gfx/voxel_person.gd")
const VT = preload("res://scripts/gfx/voxel_textures.gd")
const VBld = preload("res://scripts/gfx/voxel_buildings.gd")
const UIKit = preload("res://scripts/ui/ui_kit.gd")
const Ring = preload("res://scripts/core/ring.gd")
const CommandPanel = preload("res://scripts/battle/command_panel.gd")
const BattleGuest = preload("res://scripts/battle/battle_guest.gd")
const FloatingHUD = preload("res://scripts/battle/floating_hud.gd")
const Outline = preload("res://scripts/battle/selection_outline.gdshader")
const TargetArrow = preload("res://scripts/battle/target_arrow.gd")
const ActionIcons = preload("res://scripts/battle/action_icons.gd")
const Backdrop = preload("res://scripts/battle/backdrop.gd")
const BattleCamera = preload("res://scripts/battle/battle_camera.gd")
const StageLighting = preload("res://scripts/battle/stage_lighting.gd")
const StageDressing = preload("res://scripts/battle/stage_dressing.gd")
const SceneryVisibility = preload("res://scripts/battle/scenery_visibility.gd")
const BattleTutorials = preload("res://scripts/core/battle_tutorials.gd")
const SpellDB = preload("res://scripts/data/spell_db.gd")
const Codex = preload("res://scripts/ui/codex.gd")
const SimLook = preload("res://scripts/battle/sim_look.gd")
const NameSparkles = preload("res://scripts/gfx/name_sparkles.gd")

## Name easter eggs: rolled once per round (Moss), or per attacking foe (Tra).
const MOSS_CHANCE := 0.10
const TRA_CHANCE := 0.15
var _name_rng := RandomNumberGenerator.new()
var _moss_ready := false
var _moss_target = null
var _moss_sparkles: CPUParticles3D

## the middles of the two rings: you in front, at the bottom right, seen over your shoulder; the foe further back, at
## the top left
const ALLY_CENTER := Vector3(2.4, 0, 5.4)
const FOE_CENTER := Vector3(-2.6, 0, -2.4)
const PLAYER_POS := ALLY_CENTER
const RIVAL_POS := FOE_CENTER
## a ring's radius (to the middle of its pads)
const RING_R := 2.25
## the camera, behind you and off to your left (in metres, along and across the line from your ring to the foe's), and
## where on that line it looks (0 = you, 1 = the foe)
const CAM_BACK := 10.5
const CAM_SIDE := 8.0
const CAM_HIGH := 7.5
const CAM_T := 0.35
const CAM_FOV := 24.0
const STAGE_NAMES := {"atk": "Attack", "def": "Defense", "spr": "Spirit", "spd": "Speed", "eva": "Evasion", "acc": "Accuracy"}

var cfg: Dictionary = {}
var wild := true
var trainer: Dictionary = {}
var foes: Array = []
## guest combatants (battle_guest.gd): story companions who fight beside you, off the ring
var guests: Array = []
## Valkoog's Air Shield: the trainer's shield points shown as the temple's shield (a gauge, a warning, a refill)
var air_shield := false
var ally_slots: Array = [null, null, null]
var foe_slots: Array = [null, null, null]
var st := {}
var nodes := {}
var participants := {}
var result := ""
var flute_used := false
## a temple guardian battle (Story._guardian): its temple ("water", ...) and the guardian itself, which can't faint
## (it rises again) and is only won by playing the temple's song to it (_guardian_song_flow)
var guardian_tk := ""
var guardian_b = null
## you've called your one summon this battle (the Summon command)
var summoned := false
## The director's wide summon composition, and a shake that dies away.
var summon_pos := Vector3.ZERO
var summon_look := Vector3.ZERO
var summon_shake_amt := 0.0
var stage_env: Environment
var surround: MeshInstance3D
var stage_sun: DirectionalLight3D
var stage_rim: DirectionalLight3D
var _stage_light := []
var round_no := 0
var biome: Dictionary
var indoor := false
var drops: Array = []
## XP is credited for each defeated foe, then applied and presented once the fighting has ended.
var pending_xp := {}
## songs the rival trainer played this battle (song id -> true); you may try to learn them afterwards
var heard_songs := {}
var rival_song_count := 0
## A guided battle (see LESSONS): each round there's one thing to pick on every bar and in every menu (what's being
## taught), and you can't lose: your beasts always keep at least 1 HP, and nobody can run, forfeit or hit you.
var tutorial := false
var lesson_id := ""
var lesson: Dictionary = {}
var rotation_lesson := false
## The Codex's simulation look on the stage while it runs a lesson (sim_look.gd).
var _sim = null
var _sim_gen := 0
## A Codex practice turn in progress (_codex_practice): the topic it teaches ("team", "move", "flute", "summon",
## "boomerang", "bat"), and for "move" the beast that practises it.
var _practice := ""
## Whether the Codex has healed your beasts this battle (_codex_heal: once).
var _codex_healed := false
var _practice_mover = null
var _wipe: ColorRect = null
var _wipe_tween: Tween = null
var _wipe_mid := Callable()
## The wipe into and out of the Codex's simulation (_sim_wipe): blocks of the stage, tinted green at the peak.
const SIM_WIPE_SHADER := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float amount = 0.0;
void fragment() {
	float a = clamp(amount, 0.0, 1.0);
	float block = mix(1.0, 56.0, a * a);
	vec2 px = SCREEN_PIXEL_SIZE * block;
	vec2 uv = (floor(SCREEN_UV / px) + 0.5) * px;
	vec3 c = texture(screen, uv).rgb;
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(0.0, lum * 1.4 + 0.04, lum * 0.6), a * 0.85);
	// a thin bright edge round each block at the peak, like a grid of cells
	vec2 cell = fract(SCREEN_UV / px);
	float edge = step(cell.x, 0.06) + step(cell.y, 0.06);
	c += vec3(0.1, 0.55, 0.25) * min(edge, 1.0) * a * step(4.0, block);
	COLOR = vec4(c, 1.0);
}
"""
## the command panel while it's up (a tap on the Codex closes it to ask a question)
var _panel_now = null
## The guided battles: the Coastal Path's four teachers (Story.LESSON_TRAINERS), before you have a flute. intro: what
## the teacher says before the first round. rounds: in turn (the last repeats), what the teacher says ({beast} is your
## beast, {foe} theirs), anything they hand you as they say it ("give": {item: count}), your own action ("you":
## Slingshot, Watch or Items) and your beast's ("beast": Attack or Defend). finish: the round the foe's beast goes down
## (0 never). level: the level your beast reaches. Everything after these four is the Codex's to explain
## (scripts/data/codex_db.gd): Mae gives it to you after the last one.
const LESSONS := {
	"attack": {"level": 2, "finish": 2,
		"intro": ["Lesson one: attacking! Pick your own action first, then your beast's move.",
			"Left and right change a choice, A picks it and B goes back. Then A again on the foe. On touch, tap a foe and tap it again."],
		"rounds": [
			{"say": ["Pick Watch beside your trainer, then a move for {beast}."], "you": "Watch", "beast": "Attack"},
			{"say": ["Nice hit! That number is the damage it did. Once more!"], "you": "Watch", "beast": "Attack"},
		]},
	"defend": {"level": 3, "finish": 2,
		"intro": ["Lesson two: Defend. Uh oh, my {foe} is winding up something big!"],
		"rounds": [
			{"say": ["Pick Watch, then Defend beside {beast}. Defending halves the damage, and it always goes first."], "you": "Watch", "beast": "Defend"},
			{"say": ["Barely a scratch! Now strike back."], "you": "Watch", "beast": "Attack"},
		]},
	"potions": {"level": 3, "finish": 3,
		"intro": ["Lesson three: potions! Battles get rough, so always carry some."],
		"rounds": [
			{"say": ["Warm-up round! You Watch, and {beast} picks a move."], "you": "Watch", "beast": "Attack"},
			{"say": ["Ouch, {beast} got nipped! Here, take a Minor Potion. Pick Items beside your trainer and give it to {beast}."],
				"give": {"minor_potion": 1}, "you": "Items", "beast": "Attack"},
			{"say": ["Good as new! Now finish it!"], "you": "Watch", "beast": "Attack"},
		]},
	"sling": {"level": 4, "finish": 2,
		"intro": ["Last lesson: your slingshot! On your side's turn, your own action comes before your beasts move."],
		"rounds": [
			{"say": ["Pick Slingshot beside your trainer, then aim at my {foe}."], "you": "Slingshot", "beast": "Attack"},
			{"say": ["Pew! Once more, both of you together!"], "you": "Slingshot", "beast": "Attack"},
		]},
}
## Defending halves the damage a beast takes until its side's next turn.
const DEFEND_MULT := 0.5

var cam: Camera3D
var camera_director: RefCounted
## whether the camera was back on its resting view when the last choices opened (_camera_home; checked by battlecmd)
var camera_home_at_turn := false
var scenery_visibility: RefCounted
## The original arcing arrow connects the attacker to every selected target.
var aim_mesh: MeshInstance3D
var _aim_geometry: Array = []
var _aim_from = null
## the option being aimed while a target is picked (see target_mark)
var _aim_option := {}
var _target_refs: Array = []
var _time := 0.0
var player_rig: Node3D
var rival_rig: Node3D
var _acting_ref = null
var shield_bubble: MeshInstance3D
## the grand shield (GameState.grand_shield): still unused this battle, and covering your beasts for the action now
var grand_ready := false
var _grand_up := false
const GRAND_COLOR := Color("#ffd86b")

var hud: Control
## Anchored choices and brief health changes; battle messages use UI.top_bar.
var floating: Control
var _selected_refs: Array = []
## hull outlines of selected ring pads, by slot
var _outline_mats := {}
var _outline_overlays := {}
var _hp_seen := {}
var _shield_orbs := {}
var _shield_until := {"ally": 0.0, "foe": 0.0}
var _speaker_icons: Dictionary = {}
var _message_subject = null
## whose action has the focus while commands are chosen (its prompt shows in the top bar)
var _prompt_ref = null
## true while the command controller is choosing actions
var _commanding := false
## the Codex was tapped while nothing was being chosen: its question list opens at the battle's next pause
## (_codex_gate), since pausing the tree mid-action leaves the battle running on behind it
var _codex_wanted := false
## AUTO for this battle only (_codex_menu): "on", "off", or "" to follow the default ("codex_auto").
var _auto_battle := ""
## the command panel's rows this round (see _panel_rows)
var _rows_now: Array = []

## the rings: {slot: beast}. Wild beasts stand in a plain line (foe_slots) with no ring.
var ally_ring := {}
var foe_ring := {}
## the side of each ring facing the other (0 Fire, 1 Air, 2 Water, 3 Earth)
var ally_side := 0
var foe_side := 0
## the rival trainer's shield (yours is GameState.shield)
var foe_shield := 0
var foe_max_shield := 0
## each ring's turn (radians), and its pads and circle
var ring_psi := {"ally": 0.0, "foe": 0.0}
var ring_root := {}
var pads := {"ally": {}, "foe": {}}
var rival_bubble: MeshInstance3D
## whether each trainer was open to attack at the last check (for the announcements)
var _open_was := {"ally": false, "foe": false}


static var _hex_cache := {}
static var _gold: StandardMaterial3D = null
static var _sigils := {}
const RING_ART := "res://assets/ui/battle/"
static var _baking_art := false


## Paints the ring's textures and makes its pieces ahead of the first battle (main.gd, while a map loads behind the
## fade): painted pixel by pixel, they held the first battle's swirl still for seconds on a phone, as if it had hung.
static func prewarm() -> void:
	_circle_texture()
	for k in Ring.SLOTS:
		_sigil_texture(Ring.slot_elements(k))
	_hex_mesh(0.78, 0.84, 0.08)
	_hex_mesh(0.62, 0.7, 0.14)
	_hex_mesh(0.645, 0.645, 0.04)
	_gold_mat()
	VT.material("stone")


## tools/bake/bake_battle_art.gd preserves the exact generated artwork, including mipmaps, as compressed resources.
static func bake_art(verify := false) -> int:
	_baking_art = true
	_circle_tex = null
	_sigils.clear()
	DirAccess.make_dir_recursive_absolute(RING_ART)
	var bad := _baked_texture(_circle_texture(), RING_ART + "circle.res", verify)
	for k in Ring.SLOTS:
		var els := Ring.slot_elements(k)
		bad += _baked_texture(_sigil_texture(els), RING_ART + _sigil_name(els), verify)
	_baking_art = false
	return bad


static func _baked_texture(texture: Texture2D, path: String, verify: bool) -> int:
	if verify:
		var baked: Texture2D = load(path) if ResourceLoader.exists(path) else null
		return int(baked == null or baked.get_image().get_data() != texture.get_image().get_data())
	return int(ResourceSaver.save(texture, path, ResourceSaver.FLAG_COMPRESS) != OK)


static func _sigil_name(els: Array) -> String:
	return "sigil_" + "_".join(els) + ".res"


## A six-sided prism (a squat hexagonal cylinder), cached by size.
static func _hex_mesh(top_r: float, bottom_r: float, h: float) -> CylinderMesh:
	var key := "%s:%s:%s" % [top_r, bottom_r, h]
	if _hex_cache.has(key):
		return _hex_cache[key]
	var cy := CylinderMesh.new()
	cy.top_radius = top_r
	cy.bottom_radius = bottom_r
	cy.height = h
	cy.radial_segments = 6
	cy.rings = 1
	_hex_cache[key] = cy
	return cy


static func _gold_mat() -> StandardMaterial3D:
	if _gold == null:
		_gold = StandardMaterial3D.new()
		_gold.albedo_color = Color("#d9b25a")
		_gold.metallic = 0.7
		_gold.roughness = 0.35
		_gold.emission_enabled = true
		_gold.emission = Color("#6a4a10")
		_gold.emission_energy_multiplier = 0.4
	return _gold


## A pad's sigil: a gold ring with rune ticks round a disc in its element's colour (a corner's disc split between its
## two), with the element's sign in the middle.
static func _sigil_texture(els: Array) -> ImageTexture:
	var key := ",".join(els)
	if _sigils.has(key):
		return _sigils[key]
	if not _baking_art and ResourceLoader.exists(RING_ART + _sigil_name(els)):
		_sigils[key] = load(RING_ART + _sigil_name(els))
		return _sigils[key]
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBAF)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(n, n) / 2.0
	var gold := Color("#f4d27a")
	var c0 := Elements.color(String(els[0]))
	var c1 := Elements.color(String(els[els.size() - 1]))
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5) - c
			var r := p.length() / (n / 2.0)
			var ang := atan2(p.y, p.x)
			var col := Color(0, 0, 0, 0)
			if r < 0.74:
				# the disc: its element's colour, darker at the rim, split on a diagonal for a corner
				var base := c0 if (els.size() == 1 or p.x + p.y < 0.0) else c1
				col = base.darkened(0.15 + 0.35 * r)
				col.a = 0.92
			# the gold ring, its inner hairline and the rune ticks between them
			var ring := clampf(1.0 - absf(r - 0.86) / 0.05, 0.0, 1.0)
			ring = maxf(ring, clampf(1.0 - absf(r - 0.74) / 0.02, 0.0, 1.0))
			if r > 0.76 and r < 0.84:
				var t := fposmod(ang / TAU * 24.0, 1.0)
				if t < 0.18 or (t > 0.45 and t < 0.55 and r < 0.8):
					ring = maxf(ring, 0.85)
			if ring > 0.0:
				col = col.lerp(gold, ring)
				col.a = maxf(col.a, ring)
			img.set_pixel(x, y, col)
	_draw_sign(img, String(els[0]) if els.size() == 1 else "", gold)
	img = PixelArt.rgba8_truncated(img)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_sigils[key] = tex
	return tex


## The element's sign in the middle of a sigil: a flame (triangle), a drop (circle), a swirl (three arcs) or a stone
## (diamond). Corners get a small star.
static func _draw_sign(img: Image, el: String, col: Color) -> void:
	var n := img.get_width()
	var c := Vector2(n, n) / 2.0
	var s := n * 0.2
	for y in n:
		for x in n:
			var p := (Vector2(x + 0.5, y + 0.5) - c) / s
			var on := false
			match el:
				"fire":
					on = p.y < 0.85 and p.y > -1.0 and absf(p.x) < (p.y + 1.0) * 0.45 and not (absf(p.x) < (p.y + 0.4) * 0.25 and p.y > 0.0)
				"water":
					var r := p.length()
					on = (r < 0.75 and r > 0.48) or (p.y < -0.5 and absf(p.x) < (p.y + 1.25) * 0.5 and p.y > -1.2)
				"air":
					for i in 3:
						var q := p - Vector2(0, (i - 1) * 0.55)
						var w := 0.9 - absf(i - 1) * 0.2
						on = on or (absf(q.y + sin(q.x * 3.0) * 0.12) < 0.1 and absf(q.x) < w)
				"earth":
					on = absf(p.x) + absf(p.y) < 0.95 and absf(p.x) + absf(p.y) > 0.62
				"ghost":
					on = p.length() < 0.7 and p.length() > 0.45
				_:
					var a := atan2(p.y, p.x)
					var r2 := p.length()
					on = r2 < 0.35 + 0.35 * pow(absf(cos(a * 2.0)), 6.0)
			if on:
				img.set_pixel(x, y, col)


static var _circle_tex: ImageTexture = null


## The ring's circle on the ground: a double outer ring with a band of runes, an eight-pointed star and an inner ring,
## in soft white (the material tints and lights it).
static func _circle_texture() -> ImageTexture:
	if _circle_tex != null:
		return _circle_tex
	if not _baking_art and ResourceLoader.exists(RING_ART + "circle.res"):
		_circle_tex = load(RING_ART + "circle.res")
		return _circle_tex
	var n := 384
	var img := Image.create(n, n, false, Image.FORMAT_RGBAF)
	img.fill(Color(1, 1, 1, 0))
	var c := Vector2(n, n) / 2.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# the runes: short strokes in cells round the band between the two outer rings
	var runes := []
	for i in 40:
		var strokes := []
		for j in rng.randi_range(2, 3):
			strokes.append([Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)), Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))])
		runes.append(strokes)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5) - c
			var r := p.length() / (n / 2.0)
			var a := 0.0
			a = maxf(a, clampf(1.0 - absf(r - 0.95) / 0.012, 0.0, 1.0))
			a = maxf(a, clampf(1.0 - absf(r - 0.83) / 0.008, 0.0, 1.0) * 0.8)
			a = maxf(a, clampf(1.0 - absf(r - 0.3) / 0.01, 0.0, 1.0) * 0.8)
			a = maxf(a, clampf(1.0 - absf(r - 0.26) / 0.005, 0.0, 1.0) * 0.6)
			if r > 0.85 and r < 0.93:
				var ang := fposmod(atan2(p.y, p.x), TAU)
				var cell := int(ang / TAU * 40.0)
				var lx := (fposmod(ang / TAU * 40.0, 1.0) - 0.5) * 2.0 / 0.7
				var ly := (r - 0.89) / 0.03
				if absf(lx) < 1.0 and absf(ly) < 1.0:
					for sk in runes[cell]:
						var d := Geometry2D.get_closest_point_to_segment(Vector2(lx, ly), sk[0], sk[1]).distance_to(Vector2(lx, ly))
						a = maxf(a, clampf(1.0 - d / 0.22, 0.0, 1.0) * 0.75)
			if r < 0.83:
				for i in 8:
					var p0 := Vector2(cos(TAU * i / 8.0), sin(TAU * i / 8.0)) * 0.83 * n / 2.0
					var p1 := Vector2(cos(TAU * (i + 3) / 8.0), sin(TAU * (i + 3) / 8.0)) * 0.83 * n / 2.0
					var d2 := Geometry2D.get_closest_point_to_segment(p, p0, p1).distance_to(p) / (n / 2.0)
					a = maxf(a, clampf(1.0 - d2 / 0.007, 0.0, 1.0) * 0.55)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img = PixelArt.rgba8_truncated(img)
	img.generate_mipmaps()
	_circle_tex = ImageTexture.create_from_image(img)
	return _circle_tex


# ================================================================ guests
## Guest combatants (battle_guest.gd): story companions who stand beside your trainer, off the ring. They are not your
## beasts: no command row, no slot, nothing of yours to pick or aim at. They take their own action each round, and the
## foe may strike them without ever felling one.
const GUEST_HEAL_BELOW := 0.55


## The HUD asks for a model's parts several times a frame: the tree is only walked again every GEOMETRY_FRAMES
## frames (or when a part has been freed).
const GEOMETRY_FRAMES := 15
var _geometry_cache := {}


## The chooser and targets are rendered a second time, alone, for their shapes (alpha): the HUD outlines those
## silhouettes and shows the 3D view through them over the ends of the bars, which then run behind the models. Only
## rendered while someone is listed (`set_front`); its lighting is never seen, so it is kept plain.
const FRONT_LAYER := 1 << 19
var _front_vp: SubViewport
var _front_cam: Camera3D
var _front_geometry: Array = []


## How far an old-style beast model rolls onto its side when it faints (its length runs along x).
const LIE_ROLL := 1.4


const PRACTICE_SAY := {
	"team": "[excited] Let's practise! Choose Watch for yourself, then a move for each beast, and aim it. Nobody gets hurt in here!",
	"move": "[excited] Let's practise! Choose Watch for yourself, then give {beast} the Move order and pick a lit pad.",
	"flute": "[excited] Let's practise! Pick Flute beside your trainer and play a song. It's only a simulation.",
	"summon": "[excited] Let's practise! Pick Summon and play its song through. In here it costs you nothing.",
	"boomerang": "[excited] Let's practise! Pick Boomerang and let it fly. Nobody gets hurt in here!",
	"bat": "[excited] Let's practise! Pick Bat, then aim at a foe and swing. Nobody gets hurt in here!",
}


# ================================================================ trainer weapons
## How long a stone flies; how fast a trainer runs with the bat (game units a second).
const STONE_FLIGHT := 0.26
const BAT_RUN := 6.5
var _weapon_missed := []
## the hero's elemental attack under way (spell_db.gd id), or "" for a Basic use and every rival's weapon
var _weapon_spell := ""
## trainers on the move (running up with the bat): rig -> [pace, the stride's phase]
var _gaits := {}


## A critter trainer's own attacks (trainer "claws": the well's beavers). Most rounds it joins its beasts: a bite or a
## claw slash, scampering over to one of your beasts, or earth magic, thumping its dais so a rock spike bursts up
## under one. One hit each, as strong as a trainer's weapon (by the trainer's level), never a crit.
const CLAW_ATTACKS := {
	"bite": {"power": 1.0, "acc": 0.9, "line": "%s bites %s!"},
	"slash": {"power": 0.9, "acc": 0.95, "line": "%s slashes at %s with its claws!"},
	"earth": {"power": 1.2, "acc": 0.9, "el": "earth", "line": "%s stamps the ground. Rock Spike on %s!"},
}
const CLAW_CHANCE := 0.6


## The base chance follows the attacker's HP gauge. A move's own bonus applies on top.
static func _beast_crit_chance(hp_ratio: float, move_bonus: float) -> float:
	var base := 0.0
	if hp_ratio < FloatingHUD.HP_RED:
		base = lerpf(0.30, 0.15, clampf(hp_ratio / FloatingHUD.HP_RED, 0.0, 1.0))
	elif hp_ratio <= FloatingHUD.HP_YELLOW:
		base = lerpf(0.15, 0.05, inverse_lerp(FloatingHUD.HP_RED, FloatingHUD.HP_YELLOW, hp_ratio))
	return clampf(base + move_bonus, 0.0, 1.0)


# ================================================================ temple guardians and summons
## A guardian's HP share at or below which its temple's song can win it over.
const GUARDIAN_CAPTURE_HP := 0.6


# ================================================================ effects
## A cast under way (_cast): its glow's colour, and whether it's kindly (a heal or a boost: rising motes where it
## lands, rather than a burst)
var _casting := false
var _cast_col := Color.WHITE
var _cast_soft := false
const CAST_SOUND := {"fire": "fire", "water": "ice", "earth": "smash", "air": "fly", "ghost": "ghost"}


# ================================================================ defined in a later part

func _battle_music() -> void:
	pass

func is_boss() -> bool:
	return false

func _refresh() -> void:
	pass

func msg(text: String, wait := 0.95, subject = null) -> void:
	pass

func _alive(slots: Array) -> Array:
	return []

func _mine(b) -> Array:
	return []

func _command_phase() -> Array:
	return []

func _codex_tapped() -> bool:
	return false

func _codex_gate() -> void:
	pass

func _set_sim(on: bool) -> void:
	pass

func _lesson_skipped() -> void:
	pass

func _ai_actions() -> Array:
	return []

func _name_round() -> void:
	pass

func _ai_choose(b, careful := false) -> Dictionary:
	return {}

func _eff_stat(b, s: String) -> float:
	return 0.0

func _resolve(acts: Array) -> void:
	pass

func _hero_mp_target(it: Dictionary) -> bool:
	return false

func _shield_pulse(bubble: MeshInstance3D = null) -> void:
	pass

func _apply_move(a, t, mv: String, m: Dictionary) -> void:
	pass

func _buff(t, changes: Dictionary, quiet_fail := false) -> void:
	pass

func _inflict(t, status: String, announce := false) -> void:
	pass

func _end_round() -> void:
	pass

func _guardian_song() -> String:
	return ""

func _guardian_song_flow(song: String) -> Dictionary:
	return {}

func _guardian_capture(acc: float) -> void:
	pass

func _summon_flow() -> Dictionary:
	return {}

func _do_summon(a: Dictionary) -> void:
	pass

func _handle_faints() -> void:
	pass

func _refill() -> void:
	pass

func _finish() -> void:
	pass

func _trainer_shield() -> int:
	return 0

func _model(b) -> Node3D:
	return null

func _cast(b, m: Dictionary, targets: Array) -> void:
	pass

func _cast_land(t, miss := false) -> void:
	pass

func _lunge(b, attack: bool) -> void:
	pass

func _hit_fx(b, big: bool, k := 0.3, blocked := false) -> void:
	pass

func _impact_on(t) -> bool:
	return false

func _float_text(b, text: String, col: Color) -> void:
	pass
