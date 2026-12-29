extends RefCounted
## The old dungeons under Scaraba's castle museum (docs/scaraba-castle-plan.md, chapters C5-C7), as room templates in
## interior_maps.gd's format: the dungeon hall, the storeroom where the twins are, and the two bevers' dens. All belong
## to the castle museum's building (sundown#12) and are joined by doors.
##
## "no_adobe" has map_loader.gd _interior leave the room's own stone as it is, without Scaraba's house plaster,
## earth band and wall hangings.
##
## The story's people and things stand on the named anchors:
##   castle_dungeon: "bever_foe_1", "bever_foe_2" (the hostile bevers, one before each den's cells; optional)
##   castle_storeroom: "grubb" (in the only gap through the stacked goods, facing the door), "twin_tam", "twin_saffi"
##   bever_brick:  "bever_brick", "wind_stone_1" (behind him), "brick_tally" (the errand's proof)
##   bever_stairs: "bever_stairs", "wind_stone_2" (behind him), "stair_memory" (by the barred door)

const ROOMS := {
	## The dungeon hall: the old cells along the back, the bevers' doors either side of them, the way up to the museum's
	## back rooms in the right wall and the storeroom across the hall in the left. Beasts lair in the cells, the front
	## corners and across the middle of the hall ("g").
	"castle_dungeon": {
		"wall": "#8c7660", "rug": "#4a3a30", "zone": "stone", "dark": true, "ancient": true, "blocks": true, "no_adobe": true,
		"encounter": {"races": [12, 18, 21, 33], "lv": [18, 22]},
		"doors": {"A": "castle_back_rooms", "S": "castle_storeroom", "M": "bever_brick", "V": "bever_stairs"},
		"anchors": {"0": "chest:revival_seed#0", "1": "chest:potion#0", "2": "bever_foe_1", "3": "bever_foe_2"},
		"fixtures": [
			[1, 1, "barrel_stack"], [2, 1, "big_barrel"], [22, 1, "crate_stack"], [21, 1, "big_crate"],
			[8, 1, "bedroll"], [14, 1, "boulder"],
			[6, 1, "candles"], [17, 1, "candles"],
			[1, 7, "iron_cage"], [22, 7, "broken_table"],
			[9, 11, "boulder"], [14, 11, "barrel"], [15, 11, "crate"],
		],
		"rows": [
			"###M################V###",
			"#......#g.#gg#.1#......#",
			"#......#gg#0.#gg#......#",
			"#......#gg#gg#gg#......#",
			"#...2.....gggg.....3...#",
			"S.........gggg.........A",
			"#.........gggg.........#",
			"#.....o..........o.....#",
			"#..ggggg........ggggg..#",
			"#..ggggg..o..o..ggggg..#",
			"#..ggggg........ggggg..#",
			"#......................#",
			"########################",
		],
	},
	## The storeroom: the museum's spare goods stacked into a wall across it, with one gap. Grubb stands in the gap;
	## the twins' bedding is behind him.
	"castle_storeroom": {
		"wall": "#8c7660", "rug": "#4a3a30", "zone": "stone", "dark": true, "ancient": true, "blocks": true, "no_adobe": true,
		"doors": {"A": "castle_dungeon"},
		"anchors": {"0": "grubb", "1": "twin_tam", "2": "twin_saffi"},
		"fixtures": [
			[7, 1, "crate_stack"], [7, 2, "barrel_stack"], [7, 3, "big_crate"],
			[7, 5, "big_barrel"], [7, 6, "crate_stack"], [7, 7, "barrel_stack"],
			[1, 1, "bedroll"], [2, 1, "candles"], [1, 6, "bedroll"], [1, 7, "trunk"],
			[10, 1, "barrel"], [11, 1, "keg"], [12, 1, "crate"], [13, 1, "big_barrel"],
			[9, 7, "big_crate"], [13, 7, "barrel_stack"],
		],
		"rows": [
			"################",
			"#..............#",
			"#..............#",
			"#...1..........#",
			"#......0.......A",
			"#...2..........#",
			"#..............#",
			"#..............#",
			"################",
		],
	},
	## One "oldest" bever's den, the one who measures his beard in bricks: the wind stone at the back between his
	## candles, his bed of hay and his stores.
	"bever_brick": {
		"wall": "#8c7660", "rug": "#6a3f30", "zone": "stone", "dark": true, "ancient": true, "blocks": true, "no_adobe": true,
		"doors": {"A": "castle_dungeon"},
		"anchors": {"0": "wind_stone_1", "1": "bever_brick", "2": "brick_tally"},
		"fixtures": [
			[4, 1, "candles"], [6, 1, "candles"],
			[1, 1, "hay"], [2, 1, "trunk"], [9, 1, "crate_stack"], [10, 1, "barrel_stack"],
			[10, 6, "big_barrel"], [1, 6, "big_crate"],
		],
		"rows": [
			"############",
			"#....0.....#",
			"#..........#",
			"#....1.....#",
			"#2..rrr....A",
			"#...rrr....#",
			"#..........#",
			"############",
		],
	},
	## The other "oldest" bever's den, the one who remembers the castle before it had stairs: an old door barred
	## from behind in the back wall, from the days he means.
	"bever_stairs": {
		"wall": "#8c7660", "rug": "#3f4a40", "zone": "stone", "dark": true, "ancient": true, "blocks": true, "no_adobe": true,
		"doors": {"A": "castle_dungeon"},
		"anchors": {"0": "wind_stone_2", "1": "bever_stairs", "2": "stair_memory"},
		"locked": ["An old door, barred from the far side. Beside it someone has scratched a ladder, very carefully."],
		"fixtures": [
			[5, 1, "candles"], [7, 1, "candles"],
			[1, 1, "barrel_stack"], [10, 1, "trunk"], [9, 1, "hay"],
			[1, 6, "big_barrel"], [10, 6, "crate_stack"],
		],
		"rows": [
			"##L#########",
			"#..2..0....#",
			"#..........#",
			"#.....1....#",
			"A....rrr...#",
			"#....rrr...#",
			"#..........#",
			"############",
		],
	},
}
