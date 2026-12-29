extends RefCounted
## The wind temple's inner sanctum (docs/scaraba-castle-plan.md, chapters C9-C11), as room templates in
## interior_maps.gd's format: the great hall and its song puzzle, the dragon's chamber and the wind wizards' hideout.
## The plate rooms' pieces are docs/wind-pieces-format.md's (wind_puzzle.gd, temple_plates.gd).
##
## great_hall: doors "0" updraft_room, "1" wizard_hideout (hidden until "dragon_stone"), "2" dragon_chamber (shut until
## DRAGON_DOOR_FLAG). Four carved pillars sing when a shutter beside them opens; a twin or the hero on a plate holds one
## open. TemplePlates.on_note hears them: SONG_ORDER is the order the mural shows. The great pinwheel (needs
## "dragon_stone") wakes the two updrafts over the chasm to the ledge and its hidden door.
##
## The story's people and things stand on the named anchors:
##   great_hall:     "mural" (read from the tile in front of it; mural() is its model), "flute_spot" (before the
##                   dragon's door), "twin_tam", "twin_saffi"; the pieces are "wind_pillar_g" .. "wind_pinwheel"
##   dragon_chamber: "dragon" (clear floor two tiles round it), "dragon_stone", "twin_tam", "twin_saffi"
##   wizard_hideout: "keeper_0" .. "keeper_4" (the wind wizards: air_temple.gd keeper_look, bald under their hoods),
##                   "whirlwind" (where Gust is taught), "jackal_0", "jackal_1" (bursting in), "twin_tam", "twin_saffi"

const Pieces = preload("res://scripts/gfx/wind_pieces.gd")

## set (then the room reloaded) once the hero has played the phrase at the dragon's door
const DRAGON_DOOR_FLAG := "dragon_door_open"
## the pillars' piece ids in the order the mural shows them
const SONG_ORDER := ["pillar_c", "pillar_g", "pillar_e", "pillar_d"]
## the same, as each pillar's note (temple_plates.gd NOTES)
const SONG_NOTES := [3, 1, 5, 4]

const ROOMS := {
	## The great hall: no traps. The mural in the west alcove, the pillars and their shutters down both sides with the
	## four plates between them, the dragon's door across the hall from the way in, and the chasm along the back with
	## the hidden door on its far ledge.
	"great_hall": {
		"wall": "#726777", "rug": "#887b72", "zone": "stone", "dark": true, "ancient": true, "temple": true, "abyss": true,
		"floor_tex": {"stone": "floor_ancient"}, "floor_colour": "#b9a98a", "wall_tex": {"stone": "ashlar"},
		"doors": {"0": "updraft_room", "1": "wizard_hideout", "2": "dragon_chamber"},
		"stone_doors": ["K"],
		"floods": {
			"H": {"flag": "dragon_stone", "wet": "#", "dry": "1"},
			"K": {"flag": DRAGON_DOOR_FLAG, "wet": "L", "dry": "2"},
		},
		"locked": ["A tall door of stone, a dragon coiled across it. It has no handle and no keyhole, only a flute carved above its head."],
		"anchor_tiles": {
			"mural": Vector2i(3, 1), "flute_spot": Vector2i(21, 9), "twin_tam": Vector2i(3, 8), "twin_saffi": Vector2i(3, 10),
			"wind_pillar_d": Vector2i(3, 7), "wind_pillar_g": Vector2i(3, 11),
			"wind_pillar_c": Vector2i(20, 7), "wind_pillar_e": Vector2i(20, 11),
			"wind_hole_d": Vector2i(1, 7), "wind_hole_g": Vector2i(1, 11),
			"wind_hole_c": Vector2i(22, 7), "wind_hole_e": Vector2i(22, 11),
			"wind_plate_sun": Vector2i(8, 7), "wind_plate_moon": Vector2i(15, 7),
			"wind_plate_star": Vector2i(8, 11), "wind_plate_eye": Vector2i(15, 11),
			"wind_updraft_a": Vector2i(12, 5), "wind_updraft_b": Vector2i(12, 2),
			"wind_pinwheel": Vector2i(15, 5),
		},
		"wind": {"kind": "plates", "pieces": {
			"plate_sun": {"kind": "plate", "symbol": "sun"},
			"plate_moon": {"kind": "plate", "symbol": "moon"},
			"plate_star": {"kind": "plate", "symbol": "star"},
			"plate_eye": {"kind": "plate", "symbol": "eye"},
			"hole_d": {"kind": "hole", "dir": ">", "open": ["plate_moon"]},
			"hole_g": {"kind": "hole", "dir": ">", "open": ["plate_sun"]},
			"hole_c": {"kind": "hole", "dir": "<", "open": ["plate_eye"]},
			"hole_e": {"kind": "hole", "dir": "<", "open": ["plate_star"]},
			"pillar_g": {"kind": "pillar", "note": 1},
			"pillar_c": {"kind": "pillar", "note": 3},
			"pillar_d": {"kind": "pillar", "note": 4},
			"pillar_e": {"kind": "pillar", "note": 5},
			"pinwheel": {"kind": "pinwheel", "flag": "great_pinwheel", "needs_flag": "dragon_stone", "stone": true},
			"updraft_a": {"kind": "updraft", "wake": ["pinwheel"]},
			"updraft_b": {"kind": "updraft", "wake": ["pinwheel"]},
		}},
		"fixtures": [
			[1, 1, "candles"], [5, 1, "candles"], [10, 1, "candles"], [14, 1, "candles"],
			[18, 1, "candles"], [20, 1, "statue"], [22, 1, "candles"],
			[1, 5, "statue"], [22, 5, "statue"],
			[1, 8, "banner"], [1, 10, "banner"], [22, 8, "statue"], [22, 10, "statue"],
			[1, 12, "candles"], [22, 12, "candles"],
		],
		"rows": [
			"############H###########",
			"#.....    .....   .....#",
			"#.....    .....   .....#",
			"#.....            .....#",
			"#.....            .....#",
			"#......................#",
			"#......................#",
			"#......................#",
			"#......................#",
			"0......................K",
			"#......................#",
			"#......................#",
			"#......................#",
			"########################",
		],
	},
	## The dragon's chamber: a stand-in to fight in, the dragon on its carpet at the far end of the way in, columns round
	## the floor and the bones of those who came without the song.
	"dragon_chamber": {
		"wall": "#726777", "rug": "#4a7a70", "zone": "stone", "dark": true, "ancient": true, "temple": true,
		"floor_tex": {"stone": "floor_ancient"}, "floor_colour": "#b9a98a", "wall_tex": {"stone": "ashlar"},
		"doors": {"0": "great_hall"},
		"anchor_tiles": {
			"dragon": Vector2i(8, 4), "dragon_stone": Vector2i(6, 4), "twin_tam": Vector2i(3, 4), "twin_saffi": Vector2i(3, 6),
		},
		"fixtures": [
			[1, 1, "candles"], [4, 1, "statue"], [6, 1, "sword_shield"], [10, 1, "sword_shield"], [12, 1, "statue"], [15, 1, "candles"],
			[1, 3, "totem"], [15, 3, "totem"],
			[4, 2, "candles"], [12, 2, "candles"], [4, 6, "candles"], [12, 6, "candles"],
			[2, 9, "bones"], [14, 8, "bones"], [12, 9, "bones"],
		],
		"rows": [
			"#################",
			"#...............#",
			"#....rrrrrr.....#",
			"#.o..rrrrrr..o..#",
			"#....rrrrrr.....#",
			"0....rrrrrr.....#",
			"#....rrrrrr.....#",
			"#.o..........o..#",
			"#...............#",
			"#...............#",
			"#################",
		],
	},
	## The wind wizards' hideout: their books and bedrolls, a carpet in the middle where the whirlwind is raised.
	"wizard_hideout": {
		"wall": "#8a7a86", "rug": "#3f8f7a", "zone": "stone", "dark": true, "ancient": true, "temple": true,
		"floor_tex": {"stone": "floor_ancient"}, "floor_colour": "#c2ae8a", "wall_tex": {"stone": "ashlar"},
		"doors": {"0": "great_hall"},
		"anchor_tiles": {
			"whirlwind": Vector2i(6, 5), "keeper_0": Vector2i(6, 2), "keeper_1": Vector2i(4, 2), "keeper_2": Vector2i(8, 2),
			"keeper_3": Vector2i(2, 6), "keeper_4": Vector2i(10, 6), "jackal_0": Vector2i(1, 4), "jackal_1": Vector2i(1, 6),
			"twin_tam": Vector2i(4, 8), "twin_saffi": Vector2i(8, 8),
		},
		"fixtures": [
			[3, 1, "candles"], [5, 1, "cabinet"], [7, 1, "trunk"], [9, 1, "candles"],
			[11, 3, "basket"], [11, 6, "large_plant"],
			[1, 9, "candles"], [2, 8, "bedroll"], [6, 9, "pouf"], [10, 8, "bedroll"], [11, 9, "candles"],
		],
		"rows": [
			"#############",
			"#BB.......BB#",
			"#...........#",
			"#.th.....ht.#",
			"#...rrrrr...#",
			"0...rrrrr...#",
			"#...rrrrr...#",
			"#...rrrrr...#",
			"#...........#",
			"#...........#",
			"#############",
		],
	},
}

const SAND := Color("#c9ad80")
const SAND_DARK := Color("#8d7452")


## The great hall's mural, a story object's "scene" on its anchor: the four pillars carved side by side in the order to
## be heard, left to right, each with its band's colour and studs.
static func mural() -> Node3D:
	var root := Node3D.new()
	# the panel stands flat against the wall behind its tile
	_slab(root, Vector3(3.0, 1.15, 0.06), Vector3(0, 0.98, -0.47), Pieces.mat(SAND_DARK))
	_slab(root, Vector3(2.84, 0.99, 0.06), Vector3(0, 0.98, -0.45), Pieces.mat(SAND))
	for i in SONG_NOTES.size():
		var note: int = SONG_NOTES[i]
		var x := (i - 1.5) * 0.68
		var colour: Color = Pieces.NOTE_COLOURS[note - 1]
		_slab(root, Vector3(0.24, 0.78, 0.04), Vector3(x, 0.93, -0.41), Pieces.mat(SAND_DARK))
		_slab(root, Vector3(0.4, 0.09, 0.05), Vector3(x, 1.35, -0.405), Pieces.mat(SAND_DARK))
		_slab(root, Vector3(0.46, 0.2, 0.05), Vector3(x, 1.08, -0.4), Pieces.mat(colour, 0.35))
		for j in note:
			_slab(root, Vector3(0.05, 0.05, 0.03), Vector3(x + (j - (note - 1) / 2.0) * 0.085, 1.08, -0.37),
				Pieces.mat(Pieces.INK, 0.5))
	# (an arrow under them: read this way)
	_slab(root, Vector3(2.1, 0.035, 0.03), Vector3(-0.05, 0.47, -0.41), Pieces.mat(Pieces.INK, 0.3))
	for s in [-1.0, 1.0]:
		var head := _slab(root, Vector3(0.18, 0.035, 0.03), Vector3(0.94, 0.47 + s * 0.05, -0.41), Pieces.mat(Pieces.INK, 0.3))
		head.rotation.z = -s * 0.6
	return root


static func _slab(root: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	root.add_child(node)
	return node
