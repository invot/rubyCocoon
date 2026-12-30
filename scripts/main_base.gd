extends Node
## The state of main.gd: its signals, constants, variables, inner classes and static functions, and stand-ins for
## the functions that one part calls and a later part defines. The parts extend each other in this order:
## main_base.gd -> main_title.gd -> main_flow.gd -> main_harness.gd -> main.gd.

## Game root: owns the 3D view, the title screen, map transitions and battles.

## The world and battle scripts (with everything they preload) are the slowest part of starting up, so they aren't
## preloaded: the title screen appears first and loads them in the background (see _title_backdrop).
const WORLD_PATH := "res://scripts/world/world.gd"
const BuildEdition = preload("res://scripts/core/build_edition.gd")
const DesertCrossing = preload("res://scripts/world/desert_crossing.gd")
const AirTemple = preload("res://scripts/world/air_temple.gd")
const BATTLE_PATH := "res://scripts/battle/battle.gd"
const PANEL_PATH := "res://scripts/battle/command_panel.gd"
## Resources the world's scripts preload that have to be loaded on the main thread (see _title_backdrop).
const THREAD_SHY := ["res://scripts/gfx/terrain.gdshader", "res://scripts/gfx/terrain_cliff.gdshader", "res://scripts/gfx/water.gdshader"]
## project.godot's boot splash colour
const SPLASH_COLOR := Color(0.012, 0.016, 0.098)
const WorldDB = preload("res://scripts/data/world_db.gd")
const ItemDB = preload("res://scripts/data/item_db.gd")
const Beasts = preload("res://scripts/core/beasts.gd")
const UIKit = preload("res://scripts/ui/ui_kit.gd")
const PixelArt = preload("res://scripts/gfx/pixel_art.gd")
const ActionIcons = preload("res://scripts/battle/action_icons.gd")
const Elements = preload("res://scripts/data/elements.gd")
const Fishing = preload("res://scripts/world/fishing.gd")
const MapLoader = preload("res://scripts/world/map_loader.gd")
const SurfaceFinish = preload("res://scripts/gfx/surface_finish.gd")
const ShaderPrecompile = preload("res://scripts/gfx/shader_precompile.gd")
const RESOLVE_SHARPEN = preload("res://scripts/gfx/resolve_sharpen.gdshader")
const TidePuzzles = preload("res://scripts/data/tide_puzzles.gd")
const Phone = preload("res://scripts/world/phone.gd")
const MapGen = preload("res://scripts/world/map_gen.gd")
const Elev = preload("res://scripts/world/elevation.gd")
const RaceDB = preload("res://scripts/data/race_db.gd")
const Ring = preload("res://scripts/core/ring.gd")
const HouseModels = preload("res://scripts/gfx/house_models.gd")

## The 3D scene uses the chosen resolution and quality; the UI is drawn on top at full resolution.
## Shows the 3D view, filling the window.
var screen: TextureRect
var view: SubViewport
var world = null
var in_battle := false
var _pending_goto: Dictionary = {}
var _transitioning := false
var _title_nodes: Array = []
var _title_intro: Node3D
var _title_skip_held := false
var _title_touches := {}
var _test := {}
## Opt-in performance harness diagnostics, empty in ordinary play.
var cost_load_phases := {}
var cost_continuous_black_ms := 0.0
var _cost_load_clock := 0
var autoplay := false
var _cinematic: Node3D
var _loaded_scripts := {}
var _loading_layer: CanvasLayer
var _loading_screen: Control


## The files New Game's creator reads (its bedroom's furniture, window garden and textures, the hero's parts), listed by
## tools/bake/bake_creator_preload.gd. Loaded in the background while the title waits and held until the title goes, so the
## room goes up behind the swirl without stopping it to read each one from disk (120-250 ms frames on a cold desktop).
## Not on the web: its single-threaded build would read them on the title's own frames.
const CREATOR_PRELOAD := "res://assets/loading/creator_preload.json"
var _creator_assets: Array = []


## Compatibility only: compile the maps' shaders while the title menu waits (shader_precompile.gd). Returns its stats,
## or an empty dictionary when there is nothing to do.
var _precompiler: Node = null


## A script loaded in the background (see _title_backdrop), or loaded now if it wasn't asked for or isn't done yet.
var _battle_warm := false


# ================================================================ save slots
## The saved games are an open book, like the Start book (list_menu.gd book_page): the list on the left page and the
## selected save's snapshot and details on the right one, which _show_slot_preview fills.
var _slot_preview: Control = null


# ================================================================ battles
## Wild battles open with a spiral: green when you sneak up on a beast, blue face to face, red when it ambushes you.
## Trainer battles swirl in a deep, dark purple.
const SPIRAL_COLORS := {"sneak": Color("#3fbf5a"), "wild": Color("#3f8fe0"), "ambush": Color("#d83a3a"), "trainer": Color("#3b1768")}


## the poses --anim=cycle runs through, in turn (beast_rig.gd)
const NB_CYCLE := ["idle", "attack", "cast", "defend", "block", "hit", "heavy", "faint"]
const NB_PAGE := 5
var _nb_root: Node3D


# ================================================================ defined in a later part

func _clear_title_world() -> void:
	pass

func _title_backdrop() -> void:
	pass

func precompile_shaders() -> Dictionary:
	return {}

func wait_for_script(path: String) -> GDScript:
	return null

func _do_goto(id: String, spawn, face := Vector2i.ZERO, fade := 0.25, swirl := false) -> void:
	pass

func _hide_slot_preview() -> void:
	pass

func slot_manager() -> int:
	return 0
