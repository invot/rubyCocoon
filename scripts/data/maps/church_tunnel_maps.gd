extends RefCounted
## The tunnels below the Dustwell church (docs/scaraba-castle-plan.md C13): the mages' torch-lit cut-stone vaults carried
## on under the undercroft, where the Dustwell gang holds four groups, each behind its own barred gate. Entries are
## shaped like interior_maps.gd's ROOMS; they join the Dustwell church's set (town_maps.gd "rooms") in wave 4.
##
##   church_room -> tunnel_hall -+-> tunnel_trainers   (gate flag tunnel_trainers_open)
##                               +-> tunnel_wizards    (tunnel_wizards_open)
##                               +-> tunnel_deep -+-> tunnel_sheriff   (tunnel_sheriff_open)
##                                                +-> tunnel_leader    (tunnel_leader_open)
##
## Extra room keys: "barred_doors" (room_builder_walls.gd: an iron gate in the arch until the door's flag is set;
## open_door(tile) sinks it), "locked_lines" {target room: lines} (story.gd can_use_exit) and "air_emblems" (the mages'
## sign on a back wall tile). There are no crosses down here: the mages raised these vaults.
##
## Story anchors (wave 3): "gate_<group>" is the tile before a gate, "guard_<group>_<n>" the posts beside it,
## "guard_<group>_in" a watcher inside, and "captive_<who>" where each one is held.

## The door wave 4 cuts in church_room's back wall at tile (14, 0), symbol "V": add to that room "doors": {"V":
## "tunnel_hall"}, "locked_doors": {"V": "jail_ambush"}, "barred_doors": ["V"] and "locked_lines": CHURCH_DOOR_LINES.
const CHURCH_DOOR := {"room": "church_room", "symbol": "V", "tile": Vector2i(14, 0), "to": "tunnel_hall", "flag": "jail_ambush"}
const CHURCH_DOOR_LINES := {"tunnel_hall": ["An old iron gate in the back wall, chained shut. Cold air breathes through the bars."]}

## The beasts that den in the vaults, as in the undercroft above.
const BEASTS := {"races": [12, 15, 18, 21, 66], "lv": [24, 28], "roam": true}

const ROOMS := {
	## The first vault: two gates in its back wall, the air mages' sign in the alcove between them.
	"tunnel_hall": {
		"wall": "#6a5e70", "rug": "#3f3632", "zone": "stone", "dark": true, "ancient": true, "blocks": true,
		"encounter": BEASTS,
		"doors": {"C": "church_room", "T": "tunnel_trainers", "W": "tunnel_wizards", "N": "tunnel_deep"},
		"locked_doors": {"T": "tunnel_trainers_open", "W": "tunnel_wizards_open"},
		"barred_doors": ["T", "W"],
		"locked_lines": {
			"tunnel_trainers": ["Iron bars, set into the old stone arch. Somewhere behind them, somebody coughs."],
			"tunnel_wizards": ["A barred gate. The air beyond it is wet and cold, and someone is humming, very low."],
		},
		"air_emblems": [[10, 0]],
		"anchor_tiles": {
			"gate_trainers": Vector2i(4, 1), "guard_trainers_0": Vector2i(3, 1), "guard_trainers_1": Vector2i(5, 1),
			"gate_wizards": Vector2i(16, 1), "guard_wizards_0": Vector2i(15, 1), "guard_wizards_1": Vector2i(17, 1),
			"sentry_hall": Vector2i(10, 6),
		},
		"fixtures": [[9, 1, "candles"], [11, 1, "candles"], [1, 1, "boulder"], [19, 1, "boulder"], [19, 2, "bones"],
			[1, 8, "crate_stack"], [19, 8, "barrel_stack"]],
		"rows": [
			"####T###########W####",
			"#.......#...#.......#",
			"#.......#...#.......#",
			"#...................#",
			"#..o.............o..#",
			"C...................N",
			"#...................#",
			"#..o.............o..#",
			"#...................#",
			"#[.................[#",
			"#####################",
		],
	},
	## Deeper in: the walk between two flooded channels, and the last two gates.
	"tunnel_deep": {
		"wall": "#6a5e70", "rug": "#3f3632", "zone": "stone", "dark": true, "ancient": true, "blocks": true,
		"floor_tex": {"hall": "floor_stone"}, "pool_tint": "#203a42", "pool_curb": false, "pool_surface": -0.03,
		"encounter": BEASTS,
		"doors": {"H": "tunnel_hall", "S": "tunnel_sheriff", "G": "tunnel_leader"},
		"locked_doors": {"S": "tunnel_sheriff_open", "G": "tunnel_leader_open"},
		"barred_doors": ["S", "G"],
		"locked_lines": {
			"tunnel_sheriff": ["Bars across the arch. Behind them a voice is muttering about regulations."],
			"tunnel_leader": ["The heaviest gate down here, chained twice over. Not a sound comes from behind it."],
		},
		"air_emblems": [[10, 0]],
		"anchor_tiles": {
			"gate_sheriff": Vector2i(4, 1), "guard_sheriff_0": Vector2i(3, 1), "guard_sheriff_1": Vector2i(5, 1),
			"gate_leader": Vector2i(16, 1), "guard_leader_0": Vector2i(15, 1), "guard_leader_1": Vector2i(17, 1),
			"sentry_deep": Vector2i(10, 5),
		},
		"anchors": {"0": "chest:mega_potion#0"},
		"fixtures": [[8, 1, "candles"], [12, 1, "candles"], [1, 1, "bones"], [19, 1, "boulder"]],
		"rows": [
			"####S###########G####",
			"#...................#",
			"#...................#",
			"#...................#",
			"#....___.....___....#",
			"H....___.....___....#",
			"#....___.....___....#",
			"#....___.....___....#",
			"#...................#",
			"#___.......0.....___#",
			"#####################",
		],
	},
	## The mages' store vault: the trainers, bedded down among the gang's crates.
	"tunnel_trainers": {
		"wall": "#6a5e70", "rug": "#3f3632", "zone": "stone", "dark": true, "ancient": true, "blocks": true,
		"doors": {"H": "tunnel_hall"},
		"air_emblems": [[7, 0]],
		"anchor_tiles": {
			"captive_lio": Vector2i(4, 3), "captive_bea": Vector2i(6, 3), "captive_orin": Vector2i(8, 3),
			"captive_junior_0": Vector2i(5, 5), "captive_junior_1": Vector2i(7, 5), "captive_junior_2": Vector2i(9, 5),
			"guard_trainers_in": Vector2i(11, 3),
		},
		"fixtures": [[1, 1, "crate_stack"], [2, 1, "barrel_stack"], [1, 2, "crate"], [12, 1, "big_crate"],
			[13, 1, "crate_stack"], [13, 2, "keg"]],
		"rows": [
			"###############",
			"#...+.....+...#",
			"#.............#",
			"#.............#",
			"#.............#",
			"#.............H",
			"#+............#",
			"#.............#",
			"#[........+...#",
			"###############",
		],
	},
	## A flooded cistern: the five wind wizards on the dry stone between its pools.
	"tunnel_wizards": {
		"wall": "#6a5e70", "rug": "#3f3632", "zone": "stone", "dark": true, "ancient": true, "blocks": true,
		"floor_tex": {"hall": "floor_stone"}, "pool_tint": "#203a42", "pool_curb": false, "pool_surface": -0.03,
		"doors": {"H": "tunnel_hall"},
		"air_emblems": [[7, 0]],
		"anchor_tiles": {
			"captive_wizard_0": Vector2i(7, 2), "captive_wizard_1": Vector2i(5, 3), "captive_wizard_2": Vector2i(9, 3),
			"captive_wizard_3": Vector2i(6, 5), "captive_wizard_4": Vector2i(8, 5),
			"guard_wizards_in": Vector2i(11, 5),
		},
		"fixtures": [[4, 1, "candles"], [10, 1, "candles"]],
		"rows": [
			"###############",
			"#___.......___#",
			"#___.......___#",
			"#__.........__#",
			"#.............#",
			"H.............#",
			"#.............#",
			"#__.........__#",
			"#___.......___#",
			"###############",
		],
	},
	## A guard's cell: a bunk, a table and the sheriff, locked up a second time.
	"tunnel_sheriff": {
		"wall": "#6a5e70", "rug": "#3f3632", "zone": "stone", "dark": true, "ancient": true, "blocks": true,
		"doors": {"H": "tunnel_deep"},
		"air_emblems": [[6, 0]],
		"anchor_tiles": {"captive_sheriff": Vector2i(4, 3), "guard_sheriff_in": Vector2i(8, 3)},
		"fixtures": [[11, 1, "iron_cage"], [11, 6, "barrel_stack"], [2, 6, "bones"]],
		"rows": [
			"#############",
			"#J......th..#",
			"#...........#",
			"#...........#",
			"#...........H",
			"#...........#",
			"#m..........#",
			"#############",
		],
	},
	## The deepest vault, the mages' old sanctum: Windcaller Sable under the air sign.
	"tunnel_leader": {
		"wall": "#6a5e70", "rug": "#4a3a42", "zone": "stone", "dark": true, "ancient": true, "blocks": true,
		"doors": {"H": "tunnel_deep"},
		"air_emblems": [[8, 0]],
		"anchor_tiles": {
			"captive_leader": Vector2i(8, 3), "guard_leader_in_0": Vector2i(6, 3), "guard_leader_in_1": Vector2i(10, 3),
			"boss_leader": Vector2i(8, 6),
		},
		"anchors": {"0": "chest:revival_seed#0"},
		"fixtures": [[2, 1, "iron_cage"], [14, 1, "iron_cage"], [5, 1, "statue"], [11, 1, "statue"],
			[6, 1, "candles"], [10, 1, "candles"]],
		"rows": [
			"#################",
			"#...#.......#...#",
			"#...#.......#...#",
			"#...............#",
			"#..o.........o..#",
			"#...............#",
			"H...............#",
			"#..o.........o..#",
			"#...............#",
			"#[...........0.[#",
			"#################",
		],
	},
}
