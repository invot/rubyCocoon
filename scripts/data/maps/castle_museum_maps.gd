extends RefCounted
## The Scaraba Castle Museum (docs/scaraba-castle-plan.md, chapter beats C3 to C5): the ticket hall behind the castle's
## front door, one room for each Allweaver walked in order as a round (hall, Musa, Bryn, Juna, Tielle, the blank fifth,
## hall again), and the staff's back rooms with the old way down. All belong to sundown#12 (wave 4 registers them).
## Entries are shaped like interior_maps.gd's, with two extras:
##   "signs": {tile: text}       what reading that piece shows (map_loader.gd puts it in the map's "signs")
##   "displays": {tile: spec}    what stands on that exhibit tile instead of a beast (museum_displays.gd)
## Doors: "V" leads on round the museum, "U" leads back; in the hall "k" is the staff door to the back rooms.
## Anchors for wave 3: museum_clerk (behind the ticket desk), museum_guide, museum_jackals (the hall), museum_blank
## (the fifth room), back_rooms_talk (the back rooms).

## The museum's own words, by room (the plan's section 1; the fifth is blank).
const PLACARDS := {
	"placard_musa": "Beasts and people lived apart. Musa was the first to raise a beast as a partner, and the first to bring two together as one.",
	"placard_bryn": "Wild beasts would not listen. Bryn carved a flute and played something soft, and they stopped to hear it.",
	"placard_juna": "Eggs were lost to the cold. Juna built a machine that warmed them, and that could merge beasts safely.",
	"placard_tielle": "The wizards quarrelled. Tielle mastered every element, brought them together and ruled Rubia from Scaraba.",
	"placard_blank": "The last placard is blank.",
}

const WELCOME := "Scaraba Castle Museum. Five rooms, one for each Allweaver. Take them in order, starting by the left-hand arch."

## Tielle carved in stone: a mage, so bald, with no hat and no glasses.
const TIELLE_LOOK := {"robe": "plain", "hairdo": 8, "glasses": false}

const WALL := "#f3d6ac"
const RUG := "#2f6f78"

const ROOMS := {
	## The ticket hall: the desk facing you with the clerk boxed in behind it, the way round by the two back arches, the
	## staff door in the right wall and the castle's front door in the left.
	"castle_museum": {
		"wall": WALL, "rug": RUG, "stage": true,
		"doors": {"V": "placard_musa", "U": "placard_blank", "k": "castle_back_rooms"},
		"arch_doors": ["V", "U"], "staff_doors": ["k"],
		"locked_doors": {"k": "sheriff_seen"},
		"locked_lines": {"castle_back_rooms": ["The door says STAFF ONLY. It is locked."]},
		"anchors": {"1": "museum_clerk", "2": "museum_guide", "3": "museum_jackals"},
		"signs": {Vector2i(4, 1): WELCOME},
		"rows": [
			"##V#######U##",
			"#p..G|1|...p#",
			"w....CCC....k",
			"#...2rrr....#",
			"w....rrr.3..#",
			"DP..........#",
			"#.p..=.=..p.#",
			"#############",
		],
	},
	## Musa: two beasts side by side on their plinths, the placard between them.
	"placard_musa": {
		"wall": WALL, "rug": RUG, "stage": true,
		"doors": {"U": "castle_museum", "V": "placard_bryn"}, "arch_doors": ["U", "V"],
		"signs": {Vector2i(5, 1): PLACARDS["placard_musa"]},
		"displays": {Vector2i(5, 1): {"kind": "placard"}},
		"rows": [
			"###w###w###",
			"#..e.e.e..#",
			"U.........V",
			"#...rrr...#",
			"#...rrr...#",
			"#p.......p#",
			"###########",
		],
	},
	## Bryn: the carved flute, and two wild beasts stopped to hear it.
	"placard_bryn": {
		"wall": WALL, "rug": RUG, "stage": true,
		"doors": {"U": "placard_musa", "V": "placard_juna"}, "arch_doors": ["U", "V"],
		"signs": {Vector2i(5, 1): PLACARDS["placard_bryn"]},
		"displays": {Vector2i(5, 1): {"kind": "flute"}},
		"rows": [
			"###w###w###",
			"#.e..e..e.#",
			"U.........V",
			"#...rrr...#",
			"#...rrr...#",
			"#=.......=#",
			"###########",
		],
	},
	## Juna: her machine, the warm cradle on one side and the merging stone on the other.
	"placard_juna": {
		"wall": WALL, "rug": RUG, "stage": true,
		"doors": {"U": "placard_bryn", "V": "placard_tielle"}, "arch_doors": ["U", "V"],
		"signs": {Vector2i(3, 1): PLACARDS["placard_juna"], Vector2i(5, 1): PLACARDS["placard_juna"],
			Vector2i(7, 1): PLACARDS["placard_juna"]},
		"displays": {Vector2i(5, 1): {"kind": "placard"}},
		"rows": [
			"###w###w###",
			"#..I.e.A..#",
			"U.........V",
			"#...rrr...#",
			"#...rrr...#",
			"#p.......p#",
			"###########",
		],
	},
	## Tielle: the statue, with a lit stone of each of the four elements.
	"placard_tielle": {
		"wall": WALL, "rug": RUG, "stage": true,
		"doors": {"U": "placard_juna", "V": "placard_blank"}, "arch_doors": ["U", "V"],
		"signs": {
			Vector2i(2, 1): "A stone for fire, one of the four elements Tielle mastered.",
			Vector2i(3, 1): "A stone for water, one of the four elements Tielle mastered.",
			Vector2i(5, 1): PLACARDS["placard_tielle"],
			Vector2i(7, 1): "A stone for earth, one of the four elements Tielle mastered.",
			Vector2i(8, 1): "A stone for air, one of the four elements Tielle mastered.",
		},
		"displays": {
			Vector2i(2, 1): {"kind": "orb", "colour": "#d8604a"},
			Vector2i(3, 1): {"kind": "orb", "colour": "#4a86c8"},
			Vector2i(5, 1): {"kind": "statue", "look": TIELLE_LOOK},
			Vector2i(7, 1): {"kind": "orb", "colour": "#7aa84a"},
			Vector2i(8, 1): {"kind": "orb", "colour": "#e8f4f0"},
		},
		"rows": [
			"###w###w###",
			"#.ee.e.ee.#",
			"U.........V",
			"#...rrr...#",
			"#...rrr...#",
			"#p.......p#",
			"###########",
		],
	},
	## The fifth: a bare plinth and a blank plate.
	"placard_blank": {
		"wall": WALL, "rug": RUG, "stage": true,
		"doors": {"U": "placard_tielle", "V": "castle_museum"}, "arch_doors": ["U", "V"],
		"anchors": {"1": "museum_blank"},
		"signs": {Vector2i(5, 1): PLACARDS["placard_blank"]},
		"displays": {Vector2i(5, 1): {"kind": "empty"}},
		"fixtures": [[3, 1, "candles"], [7, 1, "candles"]],
		"rows": [
			"###w###w###",
			"#....e....#",
			"U.........V",
			"#...rrr...#",
			"#...rrr1..#",
			"#=.......=#",
			"###########",
		],
	},
	## The staff's storage room: stores and ledgers, and at the back the old door down into the dungeons (2B's room),
	## hidden behind a stock shelf until the hero swings it aside (scaraba_town.gd "storage_shelves").
	"castle_back_rooms": {
		"wall": WALL, "rug": RUG, "zone": "back", "stage": true,
		"doors": {"U": "castle_museum", "V": "castle_dungeon"}, "arch_doors": ["V"],
		"anchors": {"1": "back_rooms_talk"},
		"fixtures": [[1, 6, "trunk"], [9, 5, "statue"], [9, 1, "candles"]],
		"rows": [
			"########V##",
			"#sss.BB...#",
			"#.........w",
			"U.........#",
			"#..tt.1...w",
			"#FF.......#",
			"#........[#",
			"###########",
		],
	},
}
