extends RefCounted
## The state of room_builder.gd: its signals, constants, variables, inner classes and static functions, and stand-ins for
## the functions that one part calls and a later part defines. The parts extend each other in this order:
## room_builder_base.gd -> room_builder_walls.gd -> room_builder_furnishing.gd -> room_builder_decor.gd -> room_builder_windows.gd -> room_builder_dressing.gd -> room_builder.gd.

## Builds the fixed parts of a building's interior from its map (see map_loader.gd _interior): the floors, thin walls
## with doorways, locked doors and windows, the furniture, the things hung on the walls and a light in each room.
## Everything is made of the PSX interior pack's pieces and textures (assets/interiors, baked by
## tools/import/import_psx_interior.gd), and the beds, seats, tables and cabinets of the furniture pack (baked and coloured by
## tools/import/import_psx_furniture.gd).
##
## Rooms: the map's "zone_rows" give each tile's kind of room (see ZONES), so a kitchen gets tiles and a bedroom
## carpet and wallpaper; each side of a wall takes the finish of the room it faces.
## Walls run through the middle of their tiles, a fifth of a tile thick, one mesh to each row of them. There is no
## front wall: the room is open towards the camera like a stage set, its floor ending in a dark edge half way across
## the front row, where the side walls stop too. So no wall ever stands between the camera and the player, and walls
## never fade; only tall furniture does, when the player is behind it (see fade).
## Furniture: adjacent matching tiles make one piece. Wall furniture faces inward; freestanding lounge seating
## opens towards the camera (the TV lives on the omitted fourth wall). See docs/interior_staging.md.

const MapGen = preload("res://scripts/world/map_gen.gd")
const Elev = preload("res://scripts/world/elevation.gd")
const DIR := "res://assets/interiors/"
const SOFT_SURFACE = preload("res://scripts/gfx/interior_surface.gdshader")
const SurfaceFinish = preload("res://scripts/gfx/surface_finish.gd")
## Rectangular area rugs, in tile units; rotations are included when fitting a room.
const RUG_SIZES := [Vector2i(3, 2), Vector2i(4, 3), Vector2i(5, 4), Vector2i(6, 5)]
const RUG_BLOCKED := [MapGen.IWALL, MapGen.IWINDOW, MapGen.IDOOR, MapGen.LOCKED, MapGen.IDIAG_A, MapGen.IDIAG_B,
	MapGen.STAIRS_UP, MapGen.STAIRS_DOWN, MapGen.IVOID, MapGen.LAVA, MapGen.FOUNTAIN, MapGen.WATER]
## wall thickness, height, the top of a doorway, a window's sill and top
const T := 0.2
const H := 2.8
const DOOR_H := 1.95
const SILL := 0.85
const WIN_TOP := 2.07
## the head of an open doorway onto a balcony
const BALCONY_H := 2.2
## how far the garden in a balcony doorway's window box lies below the doorway's sill: about half a storey (the
## user's 2026-11-15 direction), so you look down onto it over the little balcony's railing
const BALCONY_DROP := 1.35
## how far the floor's front edge drops, below the open front of the room
const EDGE := 0.35
## how steeply a stage room's camera looks down at the least (world.gd CAM_OFFSET_ROOM; nearer, it looks down more):
## what's below the floor, further behind the front edge than its depth over this, is hidden by the floor
const VIEW_SLOPE := 4.6 / 8.2
## doors you can go through are painted blue, locked ones red
const DOOR_OPENS := preload("res://scripts/gfx/house_models.gd").OPEN_DOOR
const DOOR_LOCKED := preload("res://scripts/gfx/house_models.gd").LOCKED_DOOR
## one texture repeat, in world units (a pack module)
const SPAN := 2.8
const WALLISH := [MapGen.IWALL, MapGen.IWINDOW, MapGen.IDOOR, MapGen.LOCKED, MapGen.IDIAG_A, MapGen.IDIAG_B]
const DIAGS := [MapGen.IDIAG_A, MapGen.IDIAG_B]

## Kinds of room: floor and wall textures (each building picks one of each, so no two houses look alike), and the
## colour of their light.
const ZONES := {
	"living": {"floor": ["floor_wood", "floor_wood_2"], "wall": ["wall_paper_2", "wall_plaster_2"], "light": "#ffdcae"},
	"bedroom": {"floor": ["floor_wood", "floor_carpet"], "wall": ["wall_paper", "wall_paper_2", "wall_plaster"], "light": "#ffd8b0"},
	"kitchen": {"floor": ["floor_tiles", "floor_carpet_2"], "wall": ["wall_plaster_2", "wall_plaster"], "light": "#fff0d8"},
	"bathroom": {"floor": ["floor_carpet_2", "floor_tiles"], "wall": ["wall_tiles"], "light": "#f4f8ff"},
	"hall": {"floor": ["floor_wood_2", "floor_wood"], "wall": ["wall_plaster", "wall_paper_2"], "light": "#ffe4c0"},
	"shop": {"floor": ["floor_wood", "floor_wood_2"], "wall": ["wall_plaster", "wall_plaster_2"], "light": "#ffe6c4"},
	"back": {"floor": ["floor_stone"], "wall": ["wall_brick", "wall_plaster_3"], "light": "#f0e0c0"},
	"office": {"floor": ["floor_carpet_2", "floor_wood_2"], "wall": ["wall_plaster_3", "wall_plaster"], "light": "#f4f0e8"},
	"grand": {"floor": ["floor_marble"], "wall": ["wall_marble"], "light": "#fff0d8"},
	"wood": {"floor": ["floor_wood_2"], "wall": ["wall_wood"], "light": "#ffd8a8"},
	"stone": {"floor": ["floor_stone"], "wall": ["wall_brick"], "light": "#d8c8ff"},
	"diner": {"floor": ["checker"], "wall": ["wall_plaster"], "light": "#fff4e8"},
}
const ZONE_CHARS := {"l": "living", "b": "bedroom", "k": "kitchen", "a": "bathroom", "h": "hall", "s": "shop",
	"o": "back", "f": "office", "g": "grand", "w": "wood", "t": "stone", "d": "diner"}

## Furniture: kind: m = models to choose from (the best fit for the space is picked), same = pieces that go together
## through a building (its chairs; its sofa and armchair, listed in matching order) are the building's own pick of
## the list, free = stands in the room rather than against a wall, fill = stretched along the wall to fill its tiles,
## long = its long side goes against the wall, short = its short end does (beds: the headboard),
## top = small things that may stand on it.
const KINDS := {
	"fireplace": {"m": [], "long": true},
	# the hero's standing mirror (standing_mirror.gd), built rather than a pack piece: against a back wall, taller than
	# the waist; looking in it opens the wardrobe (Places.prop)
	"mirror": {"m": []},
	"hot_tub": {"m": []}, "hot_tub_sign": {"m": []}, "ice_maker": {"m": []}, "plant_table": {"m": []},
	"luggage": {"m": []},
	# Dustwell Jail's own pieces (jail_props.gd)
	"cell_bars": {"m": []}, "cell_door": {"m": []}, "cell_door_open": {"m": []}, "cell_bucket": {"m": []},
	"cell_cot": {"m": []}, "cell_cot_foot": {"m": []}, "cell_floor": {"m": []},
	"wood_stove": {"m": []},
	"counter_gate": {"m": [], "free": true},
	"counter": {"m": ["counter"], "fill": true, "top": ["cup", "bottle", "plate_2", "milk", "apple", "el_microwave", "el_toaster", "", ""]},
	"kitchen_sink": {"m": ["kitchen_sink"], "fill": true},
	"stove": {"m": ["stove"], "fill": true, "top": ["pan", "pot", ""]},
	"fridge": {"m": ["fridge"]},
	"pantry": {"m": ["pantry"]},
	"toilet": {"m": ["toilet"]},
	"bathtub": {"m": ["bathtub"], "long": true},
	# (2026-11-15, the user's direction: furniture is boxy, stout and chubby, never thin legs or thin boards) a basin
	# is set into a cupboard (the kitchen's sink unit); the vanity stays
	"basin": {"m": ["kitchen_sink", "vanity"]},
	"washer": {"m": ["washer"]},
	"sofa": {"m": ["sofa_love", "sofa_box", "sofa_roll"], "long": true, "same": true},
	"armchair": {"m": ["armchair_roll", "armchair_club", "armchair_tub"], "same": true, "single": true},
	"tv": {"m": ["tv_stand"], "top": ["tv"], "always_top": true},
	# KayKit Furniture Bits (tools/import/import_kaykit_furniture.gd): chairs, stools, tables, beds, the chest of drawers,
	# houseplants, lamps and rugs; their cloth takes a colour (fabric_material)
	"chair": {"m": ["kk_chair_A", "kk_chair_C", "kk_stool_wood"], "chair": true,
		"single": true, "same": true},
	"stool": {"m": ["kk_stool", "kk_stool_wood"], "chair": true, "single": true, "same": true},
	"coffee_table": {"m": ["kk_table_low"], "free": true, "top": ["home/vase_flowers", "home/books_stack", "home/tea_set", "home/candles", "home/bowl_fruit", "cup", ""]},
	"side_coffee_table": {"m": ["kk_table_low_square"], "single": true, "free": true,
		"top": ["kk_lamp_table"], "always_top": true},
	"book_display": {"m": ["kk_table_low"], "free": true, "top": ["books"], "always_top": true},
	"table": {"m": ["kk_table_long", "kk_table_medium", "kk_table_small"], "free": true,
		"top": ["plate", "cup", "home/bowl_fruit", "home/tea_set", "home/vase_flowers", "books_2", ""]},
	# the water mages' table, laid for a meal between lessons (the Temple of Tides sanctuary): a plate at each end and
	# a bowl of fruit between them (the user's 2026-11-29 direction)
	"feast_table": {"m": ["kk_table_medium", "kk_table_long"], "free": true, "single": true,
		"top": ["home/bowl_fruit", "plate_2"], "always_top": true, "ends": true, "top_scale": 0.95},
	# (2026-11-15) a nightstand is the small two-drawer cupboard; the wider chests of drawers are dressers. "alt" are
	# what stands there instead when the first choice would be the same model as the piece beside it (_place)
	"nightstand": {"m": ["kk_cabinet_small"], "alt": ["side_table"], "top": ["home/table_lamp_gourd"], "always_top": true, "single": true},
	"dresser": {"m": ["kk_drawers"], "long": true, "top": ["teddy", "home/books_stack", "home/table_lamp_gourd", "home/photo_standing", "home/vase_round", "home/plant_succulent", "home/candles"]},
	# (2026-11-15) a low cupboard, a pouf and a basket of blankets: low pieces that may stand anywhere, the front included
	"cabinet": {"m": ["kk_cabinet_small"], "alt": ["side_table"], "single": true, "top": ["home/vase_flowers", "home/books_stack", "home/plant_succulent", "home/photo_standing"]},
	"pouf": {"m": ["home/pouf"], "single": true, "free": true},
	"basket": {"m": ["home/basket_blankets"], "single": true},
	# a makeshift bed on the floor: a thin pad, a blanket over its foot and a pillow (the saloon band's backstage)
	"bedroll": {"m": ["bedroll"], "single": true, "free": true},
	# the Oasis Saloon's concert hall and the band's storeroom (concert_hall.gd): a little table with a tiny lamp
	# (and drinks on some), a bank of steel lockers and a camp cot
	"concert_table": {"m": ["kk_table_small"], "free": true, "single": true, "top": ["kk_lamp_table"], "always_top": true,
		"top_scale": 0.6, "drinks": true},
	"lockers": {"m": ["lockers"], "fit": true},
	"cot": {"m": ["cot"]},
	# a chunky table, with a chest of drawers beside it where the desk has two tiles or more (desk_side)
	"desk": {"m": ["kk_table_small"], "desk_side": "kk_cabinet_small", "top": ["books", "pencils", "globe", "home/books_stack"]},
	# Rosa's desk in the Oasis Saloon: her takings in stacks of gold coins (the one place outside the dragons' hoards
	# with coins, the user's 2026-11-22 direction). Three tiles wide (the user's 2026-11-24 call): the longest table
	# that fits, her coins at one end and her papers at the other, each kept inside the top ("ends")
	"cash_desk": {"m": ["kk_table_long", "kk_table_medium", "kk_table_small"], "top": ["coin_stacks", "desk_papers"], "always_top": true, "ends": true},
	# The large chest keeps its baked 1.7-tile width within a two-tile footprint.
	"storage": {"m": ["kk_drawers"], "long": true},
	# a kennel barn's hay bales (barn_builder.gd)
	"hay": {"m": ["hay_stack"], "single": true},
	# the workshop and yard props DunGen places (2026-11-26, the user's direction: barrels, boxes, large stones): the
	# street pack's barrel and crate and the field pack's rocks, one to a tile and free to stand anywhere
	"barrel": {"m": ["ext/kaykit_barrel"], "single": true, "free": true},
	"crate": {"m": ["ext/kaykit_crate"], "single": true, "free": true},
	"boulder": {"m": ["nature/rock_big"], "alt": ["nature/rock_small", "nature/field_rock"], "single": true, "free": true},
	# DunGen's dungeon dressing (2026-11-26, the user's direction: plenty of props): the KayKit dungeon and hoard
	# pieces and the field pack's bones and stumps already in assets/props and assets/nature ("props/..." pieces),
	# each grown or shrunk to its "height" within its footprint; candles and the standing torch give a little light
	"keg": {"m": ["props/kaykit_well_keg"], "height": 0.95, "single": true, "free": true},
	"big_barrel": {"m": ["props/kaykit_well_barrel_large"], "height": 1.05, "single": true, "free": true},
	"barrel_stack": {"m": ["props/kaykit_well_barrel_small_stack"], "height": 1.1, "free": true},
	"crate_stack": {"m": ["props/kaykit_well_box_stacked"], "height": 1.5, "free": true},
	"big_crate": {"m": ["props/kaykit_well_box_large"], "height": 0.9, "single": true, "free": true},
	"trunk": {"m": ["props/kaykit_hoard_trunk_medium_B"], "alt": ["props/kaykit_hoard_trunk_large_A"], "height": 0.55, "single": true, "free": true},
	"broken_table": {"m": ["props/kaykit_well_table_medium_broken"], "height": 0.8, "free": true},
	"candles": {"m": ["props/kaykit_hoard_candle_triple"], "alt": ["props/kaykit_hoard_candle_lit", "props/kaykit_hoard_candle_melted"], "height": 0.5, "single": true, "free": true, "lamp": true},
	# (the standing torch is built by _torch_stand: a wooden post with KayKit's torch head, a live flame and a warm light)
	"torch_stand": {"m": ["props/kaykit_hoard_torch_mounted"], "single": true, "free": true, "alike": true},
	"statue": {"m": ["props/mossy_statue"], "height": 2.2, "single": true, "free": true},
	"tomb": {"m": ["props/tomb_2"], "height": 0.85, "free": true},
	"gravestone": {"m": ["props/grave_1w"], "height": 1.0, "single": true, "free": true},
	"iron_cage": {"m": ["props/iron_cage"], "height": 1.8, "free": true},
	"banner": {"m": ["props/banner"], "height": 1.9, "single": true},
	"sword_shield": {"m": ["props/kaykit_hoard_sword_shield"], "height": 0.9, "single": true},
	"ice_block": {"m": ["props/ice_block"], "height": 0.9, "single": true, "free": true},
	"totem": {"m": ["props/head_totem"], "height": 2.0, "free": true},
	"bones": {"m": ["nature/bones_1"], "alt": ["nature/bones_2", "nature/bones_3"], "height": 0.45, "single": true, "free": true},
	"stump": {"m": ["nature/stump"], "height": 0.5, "single": true, "free": true},
	"bush": {"m": ["nature/bush_1"], "alt": ["nature/bush_2", "nature/bush_3"], "height": 0.7, "single": true, "free": true},
	"mop": {"m": ["bucket"], "with": "broom", "single": true},
	"floor_lamp": {"m": ["home/floor_lamp_drum", "home/floor_lamp_tripod"], "lamp": true, "single": true},
	"coat_stand": {"m": [], "single": true},
	"trash": {"m": ["trash_bin"], "single": true},
	"bed": {"m": ["kk_bed_single_A", "kk_bed_single_B", "kk_bed_double_A", "kk_bed_double_B"], "short": true},
	"bunk": {"m": ["kk_bed_single_A", "kk_bed_single_B"], "short": true},
	"plant": {"m": ["kk_cactus_medium_A", "kk_cactus_medium_B"], "single": true},
	"large_plant": {"m": ["home/plant_pillow_tall"], "alt": ["home/plant_pillow_round"], "height": 1.9, "free": true},
	"bookshelf": {"m": ["bookcases/01-tall", "bookcases/02-low", "bookcases/03-library", "bookcases/04-cubbies"], "long": true},
	"shelf": {"m": ["shelves"], "long": true, "goods": true},
	"rug": {"m": ["kk_rug_rect", "kk_rug_stripes", "kk_rug_oval"], "free": true, "rug": true},
	"bench": {"m": ["ext/kaykit_stool_bench"], "fit": true, "free": true},
	"booth": {"m": ["el_booth"], "fit": true, "chair": true, "tint": "#e05050"},
	"diner_table": {"m": ["el_diner_table"], "free": true, "fit": true, "top": ["cup", "plate", "el_flowers", "cup_2", ""]},
	"computer": {"m": ["kk_table_small"], "top": ["el_monitor"], "always_top": true},
	# a red telephone, on a white placemat on a little chest of drawers (tools/bake/make_side_table.gd), out from the wall so
	# you can walk right up to it: calling Dad saves the game, calling Mom gets you a hint (see phone.gd).
	# top_scale = how much bigger than the pack's size what stands on it is; mat = the colour of a mat under it
	"phone": {"m": ["side_table"], "top": ["phone_rotary"], "always_top": true, "single": true, "free": true,
		"top_scale": 1.3, "mat": "#f6f3ec"},
}

static var _meshes := {}
static var _mats := {}
## Smooth wall finishes replace the pack's coarse grain. Keep each material family's established colour.
const WALL_COLOURS := {
	"wall_paper": "#f0e4cf", "wall_paper_2": "#e9e4d6",
	"wall_plaster": "#eee7d9", "wall_plaster_2": "#f1e7d6", "wall_plaster_3": "#d9d9d4",
	"wall_tiles": "#e4ece9", "wall_marble": "#e7e5df", "wall_wood": "#b58b65", "wall_brick": "#a5a3aa",
}
static var _wall_papers := {}
## An ancient room (a temple's: "ancient" in its template, or any room whose key starts "temple"): smooth ashlar walls
## of the temple's stone, a heavy plinth and cornice instead of skirting, carved pilasters with flame sconces, stone
## portals instead of painted doors, worn stone flags underfoot and the warm light of the flames.
const SANDSTONE := Color("#cdb896")
const TempleLights = preload("res://scripts/gfx/temple_lights.gd")
const ConcertHall = preload("res://scripts/gfx/concert_hall.gd")
const FLAME := Color("#ffb04a")
## the stone courses' height, and a pilaster every this many tiles along a wall
const COURSE := 0.7
const PILASTER_EVERY := 3


static func wall_surface(tex: String, colour: Color) -> Material:
	if tex == "ashlar":
		return _ashlar(colour)
	if tex == "blocks":
		return _blocks(colour)
	if tex == "kelpwood":
		return load("res://scripts/gfx/island_buildings.gd").wood_material()
	var key := "smooth_wall:%s:%s" % [tex, colour.to_html()]
	if _mats.has(key):
		return _mats[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(WALL_COLOURS.get(tex, "#eee7d9")) * colour
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	if tex in ["wall_paper", "wall_paper_2"]:
		# A small, smoothly filtered repeating stripe, shared across every building using this paper.
		if not _wall_papers.has(tex):
			var gradient := Gradient.new()
			gradient.offsets = PackedFloat32Array([0.0, 0.08, 0.12, 0.46, 0.50, 0.58, 0.62, 0.96, 1.0])
			var stripe := Color("#e4d7c1") if tex == "wall_paper" else Color("#d7ded4")
			gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE, stripe, stripe, Color.WHITE, Color.WHITE, stripe, stripe, Color.WHITE])
			var paper := GradientTexture2D.new()
			paper.width = 256
			paper.height = 16
			paper.fill_from = Vector2.ZERO
			paper.fill_to = Vector2.RIGHT
			paper.gradient = gradient
			_wall_papers[tex] = paper
		mat.albedo_texture = _wall_papers[tex]
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mat.uv1_scale = Vector3(1.0 / 0.8, 1.0, 1.0)
	_mats[key] = mat
	return mat


## Smooth cut stone in `colour`, laid in courses: a faint soft joint every COURSE up the wall, nothing coarser.
static func _ashlar(colour: Color) -> Material:
	var key := "ashlar:" + colour.to_html()
	if _mats.has(key):
		return _mats[key]
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.05, 0.12, 0.88, 0.95, 1.0])
	var joint := Color(0.86, 0.84, 0.8)
	var lit := Color(1.0, 0.99, 0.97)
	gradient.colors = PackedColorArray([joint, Color.WHITE, lit, Color.WHITE, Color.WHITE, joint])
	var courses := GradientTexture2D.new()
	courses.width = 8
	courses.height = 64
	courses.fill_from = Vector2.ZERO
	courses.fill_to = Vector2.DOWN
	courses.gradient = gradient
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.albedo_texture = courses
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mat.uv1_scale = Vector3(1.0, 1.0 / COURSE, 1.0)
	_mats[key] = mat
	return mat


## The Beast Center's dressed stone blocks, the same as its outside (beast_temple.gd _blocks_on): courses BLOCK.y
## tall, blocks BLOCK.x long staggered course by course, soft darker joints between them and each block its own faint
## shade, painted smooth (no grain). The texture holds two courses of two blocks.
const BLOCK := Vector2(0.82, 0.42)


static func _blocks(colour: Color) -> Material:
	var key := "blocks:" + colour.to_html()
	if _mats.has(key):
		return _mats[key]
	var iw := 256
	var ih := 128
	var img := Image.create(iw, ih, false, Image.FORMAT_RGB8)
	var joint := 0.016 / (BLOCK.x * 2.0) * iw
	var shades := [0.98, 1.03, 1.0, 0.96, 1.02, 0.99]
	for y in ih:
		var row := y * 2 / ih
		var fy := float(y % (ih / 2)) + 0.5
		var dy := minf(fy, ih / 2.0 - fy) / (joint * 0.5)
		for x in iw:
			var sx := float(x) + (iw / 4.0 if row == 1 else 0.0)
			var fx := fmod(sx, iw / 2.0) + 0.5
			var dx := minf(fx, iw / 2.0 - fx) / joint
			var blk := int(sx / (iw / 2.0)) % 2 + row * 2
			# 0 in the joint, rising softly to 1 on the block's face
			var face := clampf(minf(dx, dy) - 0.6, 0.0, 1.0)
			var c: Color = Color.WHITE * float(shades[blk]) * lerpf(0.7, 1.0, face)
			c.a = 1.0
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mat.uv1_scale = Vector3(1.0 / (BLOCK.x * 2.0), 1.0 / (BLOCK.y * 2.0), 1.0)
	_mats[key] = mat
	return mat


## Patterned walls for a room that names its own wall material (DunGen's Brick, Wall tiles and Wood panelling): the
## same smooth paint as the towns' walls, with soft darker joints, so the material reads at a glance. Each entry is
## the pattern and the size in metres of the repeat the texture holds (two courses, two units across).
const PATTERNED_WALLS := {"wall_brick": "bricks", "wall_tiles": "tiles", "wall_wood": "boards"}
const PATTERN_REPEAT := {"bricks": Vector2(0.9, 0.44), "tiles": Vector2(0.6, 0.6), "boards": Vector2(0.56, 1.0)}


static func _patterned(kind: String, colour: Color) -> Material:
	var key := "pattern:%s:%s" % [kind, colour.to_html()]
	if _mats.has(key):
		return _mats[key]
	var iw := 128
	var ih := 128
	var img := Image.create(iw, ih, false, Image.FORMAT_RGB8)
	var shades := [0.97, 1.03, 1.0, 0.95]
	for y in ih:
		for x in iw:
			var row := y * 2 / ih
			var fy := float(y % (ih / 2)) + 0.5
			var sx := float(x) + (iw / 4.0 if kind == "bricks" and row == 1 else 0.0)
			var fx := fmod(sx, iw / 2.0) + 0.5
			var unit := int(sx / (iw / 2.0)) % 2 + row * 2
			# distance (pixels) to the nearest joint: courses and bricks, a tile grid, or boards' vertical seams only
			var d := minf(fx, iw / 2.0 - fx)
			if kind != "boards":
				d = minf(d, minf(fy, ih / 2.0 - fy))
			var face := clampf((d - 1.2) / 1.6, 0.0, 1.0)
			var shade: float = shades[unit] if kind != "tiles" else 1.0
			var c: Color = Color.WHITE * shade * lerpf(0.72 if kind != "tiles" else 0.86, 1.0, face)
			c.a = 1.0
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var rep: Vector2 = PATTERN_REPEAT[kind]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mat.uv1_scale = Vector3(1.0 / rep.x, 1.0 / rep.y, 1.0)
	_mats[key] = mat
	return mat


static func piece(name: String) -> Mesh:
	if name in ConcertHall.PIECES:
		return ConcertHall.piece(name)
	if name == "bedroll":
		return _bedroll()
	if name == "hay_stack":
		return load("res://scripts/gfx/barn_builder.gd").hay_stack()
	if name == "coin_stacks":
		return _coin_stacks()
	if name == "desk_papers":
		return _desk_papers()
	if name in ["kk_table_low_square", "kk_table_low_2x1", "kk_table_low_2x2"]:
		if not _meshes.has(name):
			var size: Vector2 = {"kk_table_low_square": Vector2(0.88, 0.88), "kk_table_low_2x1": Vector2(1.84, 0.88), "kk_table_low_2x2": Vector2(1.6, 1.6)}[name]
			_meshes[name] = _extend_coffee_table(size)
		return _meshes[name]
	if not _meshes.has(name):
		# "ext/..." is a street piece (assets/exteriors/): the town's bench; "nature/..." a field rock or a bush
		var path := DIR + name + ".res"
		if name.begins_with("ext/"):
			path = "res://assets/exteriors/" + name.substr(4) + ".res"
		elif name.begins_with("nature/"):
			path = "res://assets/nature/" + name.substr(7) + ".res"
		elif name.begins_with("props/"):
			path = "res://assets/props/" + name.substr(6) + ".res"
		_meshes[name] = load(path) if ResourceLoader.exists(path) else null
		if name == "kk_book_set" and _meshes[name] != null:
			_meshes[name] = _coloured_book_covers(_meshes[name])
		if _meshes[name] == null:
			push_warning("model missing: " + path)
	return _meshes[name]

## Rosa's takings: KayKit's coin stacks (the dragons' hoard pieces, tools/import/import_kaykit.gd --hoard) in a little
## cluster with a few loose coins, as one mesh to stand on her desk ("cash_desk").
static func _coin_stacks() -> ArrayMesh:
	if not _meshes.has("coin_stacks"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var mat: Material = null
		# (one compact, low pile for one end of the desk, so Rosa's face shows over the middle)
		for e in [["coin_stack_medium", -0.14, 0.02, 0.3], ["coin_stack_small", 0.04, 0.1, 1.9], ["coin_stack_medium", 0.16, -0.06, 0.8],
				["coin", -0.02, -0.1, 0.0], ["coin", 0.2, 0.12, 1.2]]:
			var path := "res://assets/props/kaykit_hoard_%s.res" % e[0]
			if not ResourceLoader.exists(path):
				continue
			var m: Mesh = load(path)
			var xf := Transform3D(Basis(Vector3.UP, float(e[3])).scaled(Vector3.ONE * COIN_SCALE), Vector3(float(e[1]), 0.0, float(e[2])))
			for s in m.get_surface_count():
				st.append_from(m, s, xf)
				if mat == null:
					mat = m.surface_get_material(s)
		var out := st.commit()
		if out.get_surface_count() > 0 and mat != null:
			out.surface_set_material(0, mat)
		_meshes["coin_stacks"] = out
	return _meshes["coin_stacks"]


## Rosa's paperwork for the other end of her desk: a loose stack of sheets, a ledger, an ink pot and a pen.
static func _desk_papers() -> ArrayMesh:
	if not _meshes.has("desk_papers"):
		var k = load("res://scripts/gfx/voxel_buildings.gd").Kit.new()
		for i in 4:
			k.box("color", Vector3(-0.08 + 0.02 * sin(i * 2.1), 0.004 + 0.006 * i, 0.02 * cos(i * 1.7)), Vector3(0.24, 0.005, 0.32),
				Color("#f4ecd8") if i % 2 == 0 else Color("#e8dcc0"), true)
		k.box("color", Vector3(0.14, 0.015, -0.04), Vector3(0.16, 0.03, 0.22), Color("#6a2a2a"), true)
		k.box("color", Vector3(0.14, 0.031, -0.04), Vector3(0.14, 0.004, 0.2), Color("#efe4cc"))
		k.box("color", Vector3(0.12, 0.03, 0.14), Vector3(0.06, 0.06, 0.06), Color("#1e1e2a"), true)
		k.box("color", Vector3(-0.06, 0.03, 0.02), Vector3(0.012, 0.012, 0.2), Color("#2a2a3a"))
		_meshes["desk_papers"] = k.mesh()
	return _meshes["desk_papers"]


## The coin stacks' size on Rosa's desk (the hoard's pieces are sized for a dragon's floor).
const COIN_SCALE := 0.4


## A makeshift bed on the floor (FURNITURE "+"): a thin striped pad, a blanket folded over its foot and a pillow.
static func _bedroll() -> ArrayMesh:
	if not _meshes.has("bedroll"):
		var k = load("res://scripts/gfx/voxel_buildings.gd").Kit.new()
		k.box("color", Vector3(0, 0.035, 0), Vector3(0.74, 0.07, 0.96), Color("#c9b48a"), true)
		k.box("color", Vector3(0, 0.072, 0.17), Vector3(0.78, 0.04, 0.6), Color("#8a3a3a"), true)
		k.box("color", Vector3(0, 0.1, -0.33), Vector3(0.5, 0.1, 0.24), Color("#efe6d4"), true)
		_meshes["bedroll"] = k.mesh()
	return _meshes["bedroll"]


## KayKit's neutral covers become blue; paper uses warm parchment rather than white.
static func _coloured_book_covers(source: Mesh) -> ArrayMesh:
	var result := ArrayMesh.new()
	for si in source.get_surface_count():
		var arrays := source.surface_get_arrays(si).duplicate(true)
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		for i in uvs.size():
			if uvs[i].x > 0.85 and uvs[i].y > 0.25 and uvs[i].y < 0.5:
				uvs[i].x = 0.25 + fposmod(uvs[i].x, 0.25)
			elif uvs[i].x > 0.85 and uvs[i].y < 0.25:
				uvs[i].x = 0.57 # Darker warm paper stays distinct from white covers in room light.
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var cover_material := ShaderMaterial.new()
		cover_material.shader = preload("res://scripts/gfx/book_palette.gdshader")
		cover_material.set_shader_parameter("albedo_tex", (source.surface_get_material(si) as BaseMaterial3D).albedo_texture)
		result.surface_set_material(si, cover_material)
	return result


## Extend the low KayKit table between its corners, retaining leg thickness, rounded edges,
## height, UVs and existing painted materials. The 2x2 adds depth to the same 2x1 construction.
static func _extend_coffee_table(size: Vector2) -> ArrayMesh:
	var source := piece("kk_table_low")
	var bb := source.get_aabb()
	var delta := (size - Vector2(bb.size.x, bb.size.z)) * 0.5
	var mesh := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface).duplicate(true)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in vertices.size():
			vertices[i].x += signf(vertices[i].x - bb.get_center().x) * delta.x
			vertices[i].z += signf(vertices[i].z - bb.get_center().z) * delta.y
		arrays[Mesh.ARRAY_VERTEX] = vertices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(surface, source.surface_get_material(surface))
	return mesh


## Cloth colours for the KayKit furniture's fabric (seats, blankets, a table lamp's foot): the old furniture's red,
## teal, green, mustard, blue, violet and rose.
const CLOTH := ["#d8584e", "#2f9a9a", "#5fae6a", "#e0a838", "#4f7fcf", "#9a6ac8", "#e88aa6"]


## The KayKit fabric material (assets/interiors/kaykit/fabric.tres: the pack's blue as plain grey) in `colour`.
static func fabric_material(colour: Color) -> Material:
	var key := "kk_fabric:" + colour.to_html()
	if not _mats.has(key):
		var mat: StandardMaterial3D = (load(DIR + "kaykit/fabric.tres") as StandardMaterial3D).duplicate()
		mat.albedo_color = colour
		_mats[key] = mat
	return _mats[key]


## Gives a KayKit piece's "fabric" surface (if it has one) `colour`.
static func tint_fabric(mi: MeshInstance3D, colour: Color) -> void:
	var mesh := mi.mesh as ArrayMesh
	if mesh == null:
		return
	for i in mesh.get_surface_count():
		if mesh.surface_get_name(i) == "fabric":
			mi.set_surface_override_material(i, fabric_material(colour))


## A surface material: one of the pack's textures (tiled once per SPAN of world units), tinted.
static func surface(tex: String, tint: Color, extra: Dictionary = {}) -> StandardMaterial3D:
	var key := "%s:%s" % [tex, tint.to_html()]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	var t: Texture2D = extra.get(tex, null)
	if t == null and ResourceLoader.exists(DIR + "tex/" + tex + ".png"):
		t = load(DIR + "tex/" + tex + ".png")
	m.albedo_texture = t
	m.albedo_color = tint
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	m.uv1_scale = Vector3(1.0 / SPAN, 1.0 / SPAN, 1.0) if tex != "checker" else Vector3(1.0, 1.0, 1.0)
	_mats[key] = m
	return m


## Quads collected per material, then made into one mesh.
class Mesher:
	var surf := {}
	var mats := {}

	## Corners in order round the quad; uv runs along u_dir and v_dir (world units) from the first corner's
	## projection onto them; shade darkens it (vertex colour).
	func quad(key: String, mat: Material, p: Array, n: Vector3, u_dir: Vector3, v_dir: Vector3, shade := 1.0) -> void:
		if not surf.has(key):
			surf[key] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedColorArray()]
			mats[key] = mat
		var a: Array = surf[key]
		var tris := [p[0], p[1], p[2], p[0], p[2], p[3]]
		var a0: Vector3 = p[0]
		var b0: Vector3 = p[1]
		var c0: Vector3 = p[2]
		if (b0 - a0).cross(c0 - a0).dot(n) > 0.0:
			tris = [p[0], p[2], p[1], p[0], p[3], p[2]]
		var col := Color(shade, shade, shade)
		for v in tris:
			a[0].append(v)
			a[1].append(n)
			a[2].append(Vector2((v as Vector3).dot(u_dir), (v as Vector3).dot(v_dir)))
			a[3].append(col)

	## One triangle (corners in any order), facing `n`.
	func tri(key: String, mat: Material, p: Array, n: Vector3, u_dir: Vector3, v_dir: Vector3, shade := 1.0) -> void:
		if not surf.has(key):
			surf[key] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedColorArray()]
			mats[key] = mat
		var a: Array = surf[key]
		var p0: Vector3 = p[0]
		var p1: Vector3 = p[1]
		var p2: Vector3 = p[2]
		var order := [p0, p1, p2] if (p1 - p0).cross(p2 - p0).dot(n) < 0.0 else [p0, p2, p1]
		var col := Color(shade, shade, shade)
		for v in order:
			a[0].append(v)
			a[1].append(n)
			a[2].append(Vector2((v as Vector3).dot(u_dir), (v as Vector3).dot(v_dir)))
			a[3].append(col)

	## An axis-aligned box's faces (no bottom), in one material.
	func box(key: String, mat: Material, c: Vector3, s: Vector3, shade := 1.0) -> void:
		var h := s * 0.5
		var x0 := c.x - h.x
		var x1 := c.x + h.x
		var y0 := c.y - h.y
		var y1 := c.y + h.y
		var z0 := c.z - h.z
		var z1 := c.z + h.z
		quad(key, mat, [Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1)], Vector3.UP, Vector3.RIGHT, Vector3.BACK, shade)
		quad(key, mat, [Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1)], Vector3.BACK, Vector3.RIGHT, Vector3.DOWN, shade * 0.95)
		quad(key, mat, [Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0)], Vector3.FORWARD, Vector3.LEFT, Vector3.DOWN, shade * 0.9)
		quad(key, mat, [Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0)], Vector3.RIGHT, Vector3.FORWARD, Vector3.DOWN, shade * 0.92)
		quad(key, mat, [Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0)], Vector3.LEFT, Vector3.BACK, Vector3.DOWN, shade * 0.92)

	func mesh() -> ArrayMesh:
		var m := ArrayMesh.new()
		for key in surf:
			var a: Array = surf[key]
			if (a[0] as PackedVector3Array).is_empty():
				continue
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = a[0]
			arrays[Mesh.ARRAY_NORMAL] = a[1]
			arrays[Mesh.ARRAY_TEX_UV] = a[2]
			arrays[Mesh.ARRAY_COLOR] = a[3]
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			m.surface_set_material(m.get_surface_count() - 1, mats[key])
		return m


var map: Dictionary
var parent: Node3D
var rng := RandomNumberGenerator.new()
var w := 0
var h := 0
var tint := Color.WHITE
## the room's own floor colour ("floor_colour"), white for the material's own
var floor_tint := Color.WHITE
var textures := {}
var default_zone := "shop"
var trim := Color("#5a3a26")
var ancient := false
## a temple's room ("temple..."): ancient, and dark, lit by its torches
var temple := false
## an ancient room laid in dressed blocks rather than smooth ashlar (the Beast Center's, matching its outside)
var blocks := false
## stairs in stone, as an ancient room's (a parapet and kerb instead of a wooden rail): the template's "stone_stairs"
## (the whitewashed Dustwell nave's worn steps down beside its well)
var stone_stairs := false
## a Spanish mission's finish (the template's "mission"): see _mission_decor
var mission := false
## an adobe house's finish (Scaraba's rooms, map_loader.gd _interior): see _adobe_decor
var adobe := false
var scaraba_textiles := false
## a fortune teller's parlour (the template's "parlour"): see _parlour_decor
var parlour := false
## where the parlour's candles stand (tops of its cupboards, its window sills)
var _candle_spots := []
## an ancient room's stone (SANDSTONE, touched by the template's wall colour)
var stone := SANDSTONE
## per row of walls: a node, and the mesher its walls go into
var rows := {}
var _row_meshers := {}
## black walls ("black_walls": [[x, y], …]) and false walls ("false_walls"): wall tiles drawn flat black, or not
## drawn at all (see _black_walls and _wall_caps)
var _blackw := {}
var _falsew := {}
var floor_mesher := Mesher.new()
var lights: Array = []
## where daylight comes in, one per window ({"at": the glass's room-side middle, "in": the way into the room}), and the
## wall lights hung so far ({"at", "in"}): _lights gives each its light (the user's 2026-11-16 direction)
var _daylight := []
var _fixtures := []
## wall tiles something hangs on (_attach), so a wall light added for a dark corner never crowds it
var _wall_used := {}
var pick_seed := 0

## furniture at least this tall (metres) fades when the player is behind it (see add_prop): {nodes, x, z (its
## middle), half_w, a (opacity)}
const TALL := 1.2
var _props: Array = []
var _snap := true
## the doors you can go through, by their tile: {"node" (the leaf, on its hinge), "yaw" (its turn when open), "past"
## (what shows through the doorway once it's open; a front door has none)}; see open_door
var door_leaves := {}
## the doors drawn red until a flag is set, by tile (room_builder_walls.gd unlock_doors)
var shut_leaves := {}
## the lowest floor in the room, found once (see _lowest)
var _low_y := INF
## the model each furnished tile got (_place), so no piece stands beside one exactly like it
var _placed := {}
## Layout failures consumed by the real-renderer interior audit.
var furniture_problems: Array[String] = []
## what was set on top of each furnished tile
var _placed_tops := {}


## Builds everything into `p`. extra: textures by name to use instead of the pack's ("checker").
static func build(m: Dictionary, p: Node3D, seed: int, extra := {}) -> RefCounted:
	var rb = _begin(m, p, seed, extra)
	if rb._special():
		return rb
	for step: Callable in rb._build_steps():
		step.call()
	rb._finish_meshes()
	return rb


## The same room, built a step at a time: `checkpoint` (a coroutine, the world's _build_checkpoint) is awaited between
## steps, so a film set's room can go up behind the swirl without stopping it turning. The steps and their order are
## build()'s, so the room comes out the same.
static func build_sliced(m: Dictionary, p: Node3D, seed: int, extra: Dictionary, checkpoint: Callable) -> RefCounted:
	var rb = _begin(m, p, seed, extra)
	if rb._special():
		return rb
	for step: Callable in rb._build_steps():
		step.call()
		await checkpoint.call()
	rb._finish_meshes()
	return rb


static func _begin(m: Dictionary, p: Node3D, seed: int, extra: Dictionary) -> RefCounted:
	var rb = load("res://scripts/gfx/room_builder.gd").new()
	rb.map = m
	rb.parent = p
	rb.rng.seed = seed
	rb.pick_seed = seed
	rb.w = m["w"]
	rb.h = m["h"]
	rb.textures = extra
	rb.default_zone = m.get("zone_default", "shop")
	rb.home = is_home(m)
	rb.scheme = rb._pick_scheme()
	var room: Dictionary = m.get("room", {})
	# the template's wall colour tints the wall textures a little
	rb.tint = Color.WHITE.lerp(Color(str(room.get("wall", "#ffffff"))), 0.35)
	rb.floor_tint = Color(str(room.get("floor_colour", "#ffffff")))
	rb.trim = Color(str(room.get("trim", "#5a3a26")))
	rb.mission = room.get("mission", false)
	rb.adobe = room.get("adobe", false)
	rb.scaraba_textiles = room.get("scaraba_textiles", false)
	rb.parlour = room.get("parlour", false)
	if rb.parlour:
		# (a parlour's walls take far more of its dusky colour)
		rb.tint = Color.WHITE.lerp(Color(str(room.get("wall", "#ffffff"))), 0.7)
	rb.ancient = room.get("ancient", String(m.get("room_key", "")).begins_with("temple"))
	# (a room can say it's a temple's without the key saying so: Valkoog's halls, "temple": true)
	rb.temple = room.get("temple", String(m.get("room_key", "")).begins_with("temple"))
	rb.stone = SANDSTONE.lerp(Color(str(room.get("wall", "#cdb896"))), 0.22)
	rb.blocks = room.get("blocks", false)
	rb.stone_stairs = rb.ancient or room.get("stone_stairs", false)
	if rb.blocks:
		# (the template's own stone, as it is outside)
		rb.stone = Color(str(room.get("wall", "#b9b5ad")))
	return rb


const MIRROR_Z := 0.6
var _mirror_space: Node3D
var _mirror_actors: Array[Dictionary] = []


# ---------------------------------------------------------------- fading furniture
## Tall furniture between the camera and the player fades: clear once it's ahead of them (nearer the camera), solid
## beside and behind them. The clear part: CONE_BASE tiles either side at the player, widening by CONE_SLOPE per tile
## ahead, its edge softened over CONE_SOFT.
const CONE_BASE := 1.1
const CONE_SLOPE := 0.7
const CONE_SOFT := 0.6
const FADE_SPEED := 3.0


## A floor finish: one of the pack's floors (the game's own colours unless the room names one, "floor_colour", which
## takes the floor's pattern with it: the planks' gaps and the carpet's weave in a darker shade of it).
static func floor_surface(tex: String, tint := Color.WHITE) -> ShaderMaterial:
	var key := "soft_floor:" + tex + ":" + tint.to_html()
	if _mats.has(key):
		return _mats[key]
	var finish := 0
	var base := Color("#ba9068")
	var accent := Color("#d0aa7b")
	match tex:
		"floor_cave":
			finish = 6
			base = Color("#8c8277")
			accent = base
		"floor_wood_2":
			base = Color("#a67b55")
			accent = Color("#c49a6d")
		"floor_carpet", "floor_carpet_2":
			finish = 1
			base = Color("#b6aaa0") if tex == "floor_carpet" else Color("#b4b9ad")
		"floor_tiles":
			finish = 2
			base = Color("#ded5c3")
			accent = Color("#c6bcaa")
		"floor_ring":
			finish = 1
			base = Color("#ccb890")
		"floor_ancient":
			finish = 3
			base = Color("#b9a98a")
			accent = Color("#a39274")
		"floor_terracotta":
			# a mission's glazed terracotta tiles
			finish = 2
			base = Color("#c7754f")
			accent = Color("#a9603f")
		"floor_marble", "floor_stone":
			finish = 3
			base = Color("#d8d3c9") if tex == "floor_marble" else Color("#a7a5a2")
			accent = base.darkened(0.12)
		"checker":
			finish = 4
			base = Color("#ece7db")
			accent = Color("#343337")
	if tint != Color.WHITE:
		# (the room's own floor colour: the pattern stays, in the picked colour and a darker shade)
		base = tint
		accent = tint.darkened(0.7) if tex == "checker" else tint.darkened(0.16)
	var mat := ShaderMaterial.new()
	mat.shader = SOFT_SURFACE
	mat.set_shader_parameter("finish", finish)
	mat.set_shader_parameter("finish_tex", SurfaceFinish.texture("fabric" if finish == 1 else "soft"))
	mat.set_shader_parameter("finish_level", SurfaceFinish.mean("fabric" if finish == 1 else "soft"))
	mat.set_shader_parameter("base_colour", base)
	mat.set_shader_parameter("accent_colour", accent)
	_mats[key] = mat
	return mat


## True for a stretch of path a wall fall runs across (a water puzzle without lattices): it sinks under the water while
## the fall runs and rises again when it stops, so the room leaves an open shaft there for tide_water.gd's slab.
static func rising_path(m: Dictionary, p: Vector2i) -> bool:
	return m.get("fall_spots", {}).has(p) and m.get("lattices", {}).is_empty()


## True for the basin a wall fall lands in (a water puzzle without lattices): sunk to the room's lowest floor, so the
## pool's water fills it level with the rest.
static func sunk_basin(m: Dictionary, p: Vector2i) -> bool:
	return m.get("basins", {}).has(p) and not m.get("fall_spots", {}).is_empty() and m.get("lattices", {}).is_empty()


## True for a tile whose floor is down at the room's lowest, under a water puzzle's wall falls.
static func sunk_tile(m: Dictionary, p: Vector2i) -> bool:
	return rising_path(m, p) or sunk_basin(m, p)


## Carved pilasters along an ancient room's walls, every PILASTER_EVERY tiles out from the middle of each wall, a
## flame burning on every other one: a KayKit torch in a temple (temple_lights.gd), a bronze bowl elsewhere; none beside a doorway or a window, and always in
## mirrored pairs. The temples are dark: the torches light them, at most MAX_TORCH_LIGHTS lit ones in a room (for
## the Mobile renderer's lights per mesh), spread evenly round it; the rest just burn.
const MAX_TORCH_LIGHTS := 6


## A little balcony half a tile deep outside an open doorway that looks into a window box (the user's 2026-11-15
## direction): a stone slab on corbels whose top is the room's own floor, carried on through the doorway with no
## threshold or seam, running half a tile past the doorway at each end, with a wrought-iron railing round its open
## edges. Neighbouring doorways' balconies that meet join into one, with no railing between them. `c` is the
## doorway's foot at the wall's middle.
const JULIET_DEEP := 0.5
const JULIET_W := 2.0


# ---------------------------------------------------------------- a Spanish mission's finish (Hotel Mariposa)
const MISSION_WOOD := Color("#4a2c1a")
const MISSION_IRON := Color("#2d2622")
const DADO_TOP := 0.8
const DESK_TOP := 1.02


## Glazed blue-and-white azulejo tiles with ochre rings, for a mission room's dado: drawn once, soft-edged like the
## rest of the painted textures, four tiles to a metre.
static func azulejo_material() -> StandardMaterial3D:
	if _mats.has("azulejo"):
		return _mats["azulejo"]
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var base := Color("#f4efe3")
	var blue := Color("#2c5c9c")
	var ochre := Color("#d9a441")
	var grout := Color("#d8d0c0")
	for py in n:
		for px in n:
			var u := (px + 0.5) / n - 0.5
			var v := (py + 0.5) / n - 0.5
			var col := base
			var ring := absf(absf(u) + absf(v) - 0.28)
			var dot := Vector2(u, v).length()
			var corner := Vector2(0.5 - absf(u), 0.5 - absf(v)).length()
			var ink := maxf(1.0 - smoothstep(0.02, 0.045, ring), 1.0 - smoothstep(0.07, 0.1, dot))
			ink = maxf(ink, (1.0 - smoothstep(0.17, 0.2, corner)) * 0.85)
			col = col.lerp(blue, ink)
			col = col.lerp(ochre, 1.0 - smoothstep(0.015, 0.035, absf(corner - 0.25)))
			col = col.lerp(grout, smoothstep(0.465, 0.5, maxf(absf(u), absf(v))))
			img.set_pixel(px, py, col)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.vertex_color_use_as_albedo = true
	m.uv1_scale = Vector3(4.0, 4.0, 1.0)
	m.roughness = 0.35
	_mats["azulejo"] = m
	return m


## A candle flame or lamp: a warm colour that glows.
static func flame_material() -> StandardMaterial3D:
	if _mats.has("mission_flame"):
		return _mats["mission_flame"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#ffe3a0")
	m.emission_enabled = true
	m.emission = Color("#ffc96a")
	m.emission_energy_multiplier = 1.6
	_mats["mission_flame"] = m
	return m


# ---------------------------------------------------------------- a fortune teller's parlour
## A fortune teller's parlour (the template's "parlour", the user's 2026-11-16 direction): dim, spooky and cute. Its
## curtains are drawn (_curtains), a faint violet fill stands in for daylight and candles light it: clusters on its
## cupboards and candle sconces on its side walls. Cloth hangs everywhere: swags gathered along the top of every wall,
## tapestries, poufs in its cloths, and baskets, books and cupboards of candles all about its floor.
const PARLOUR_FILL := 0.12
const PARLOUR_CURTAIN := Color("#7a2448")
const PARLOUR_CLOTHS := [Color("#7a2448"), Color("#3e2f74"), Color("#b5822e"), Color("#4f6e5a")]
const CANDLE_LIGHT := Color("#ffb45a")
const CANDLE_ENERGY := 0.55
const CANDLE_RANGE := 2.3
const WAX := Color("#f2e4c4")
## the parlour's prints' colourways: pale lilac with green and purple, pale mint with purple and green
const PARLOUR_PRINTS := ["#e6dcf0,#6fb35e,#7a3fb0,#2a1a3a", "#dcefd8,#8e4fc8,#4f9a5a,#2a1a3a"]
## where the parlour's candle glows go (_lights)
var _candle_glow := []


## A chunky wax candle `height` tall with its little flame, standing on `at` (also the crystal ball's table, world.gd).
static func candle(at: Vector3, height: float, radius: float) -> Node3D:
	var root := Node3D.new()
	root.position = at
	var wax := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius * 1.05
	cm.height = height
	cm.radial_segments = 12
	cm.rings = 1
	wax.mesh = cm
	wax.material_override = surface("wall_plaster", WAX)
	wax.position.y = height / 2.0
	wax.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wax)
	var flame := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.02
	fm.height = 0.07
	fm.radial_segments = 8
	fm.rings = 4
	flame.mesh = fm
	flame.material_override = flame_material()
	flame.position.y = height + 0.04
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(flame)
	return root


static var _swag_meshes := {}


## A swag of gathered cloth hung along a wall: `length` along x, facing +z, its top edge at y = 0 dipping a little in
## the middle, `band` deep and sagging `sag` more at the bottom, bellying out from the wall; in the decor atlas's
## pleated cloth (its folds running along the swag), both sides.
static func _swag_mesh(length: float, band: float, sag: float) -> ArrayMesh:
	var key := "%.3f:%.3f:%.3f" % [length, band, sag]
	if _swag_meshes.has(key):
		return _swag_meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var red := Color(1, 0, 0, 0)
	var segs := 12
	var layers := 4
	for j in layers:
		for i in segs:
			var pts := []
			var uvs := []
			for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var t := float(c[0]) / segs
				var v := float(c[1]) / layers
				var dip := 4.0 * t * (1.0 - t)
				var y := -dip * 0.06 - v * (band + sag * dip)
				# (it bellies out from the wall towards its lower edge)
				var z := 0.02 + v * dip * 0.12
				pts.append(Vector3((t - 0.5) * length, y, z))
				# (the atlas's pleats run across its cell: laid across the swag, they gather along it)
				uvs.append(Vector2(lerpf(PLEAT_UV[0], PLEAT_UV[2], 0.25 + v * 0.5), lerpf(PLEAT_UV[1], PLEAT_UV[3], t)))
			var n: Vector3 = ((pts[1] as Vector3) - pts[0]).cross((pts[3] as Vector3) - pts[0]).normalized()
			if n.z < 0.0:
				n = -n
			_st_quad(st, pts, uvs, n, red)
			_st_quad(st, pts.map(func(p): return p + Vector3(0, 0, -0.004)), uvs, -n, red)
	var mesh := st.commit()
	_swag_meshes[key] = mesh
	return mesh


const ADOBE_EARTH := Color("#c99a6c")
const ADOBE_WOOD := Color("#5e3c24")
const SCARABA_CLOTHS := [Color("#ad5341"), Color("#356e78"), Color("#c18d43"), Color("#5d526d")]
const SCARABA_HANGING_Y := 1.68
const TAPESTRY_ROD_Y := 0.36


static func _scaraba_hanging_scale(inside: Vector2i) -> float:
	return 1.15 if inside.y != 0 else 0.95


# ---------------------------------------------------------------- stairs
## A house's stairs (a stage room's; a dungeon's are world.gd's stone steps): a flight up (>) or a stairwell down (<)
## along a row of three tiles, four steps to a tile, flush with the walls beside it. A flight up climbs to the top of
## the wall, towards the end that meets one: its treads and risers in the room's floor, its side in the room's wall
## finish, a handrail up its open side. A stairwell down is a hole in the floor (see _floors) with the flight going
## down in it from the top step, where you go in, and a rail along its open side and round its far end.
static func has_flights(m: Dictionary) -> bool:
	return m.get("stage", false) or m.get("stair_flights", false)


## The flight of stairs (or the stairwell) in map `m` that tile `t` is part of: {"foot" and "top" (its end tiles),
## "up" (the way it climbs, a unit step), "n" (how many tiles long it is)}. It climbs towards the end that meets a wall
## (with none, the end further along the row or column).
static func flight(m: Dictionary, t: Vector2i) -> Dictionary:
	var c := MapGen.get_t(m, t.x, t.y)
	var along := Vector2i(1, 0) if MapGen.get_t(m, t.x - 1, t.y) == c or MapGen.get_t(m, t.x + 1, t.y) == c else Vector2i(0, 1)
	var a := t
	while MapGen.get_t(m, a.x - along.x, a.y - along.y) == c:
		a -= along
	var n := 1
	while MapGen.get_t(m, a.x + along.x * n, a.y + along.y * n) == c:
		n += 1
	var b: Vector2i = a + along * (n - 1)
	if not _walled(m, b + along) and _walled(m, a - along):
		return {"foot": b, "top": a, "up": -along, "n": n}
	return {"foot": a, "top": b, "up": along, "n": n}


## Where a stage room's stairs can be stepped onto from: {each stair tile: the tiles beside it you can step onto it
## from}, none for most of them. A flight up only from the tile before its foot (its handrail runs the whole of its open
## side, a wall the other); a stairwell down only from beside its top step on its open side (the rail runs round the
## rest), or past its top end if no wall is there. (See world.gd _can_step.)
static func stair_ways_in(m: Dictionary) -> Dictionary:
	var ways := {}
	if not has_flights(m):
		return ways
	for y in m["h"]:
		for x in m["w"]:
			var c := MapGen.get_t(m, x, y)
			if c != MapGen.STAIRS_UP and c != MapGen.STAIRS_DOWN:
				continue
			var t := Vector2i(x, y)
			var f := flight(m, t)
			var up: Vector2i = f["up"]
			var across := Vector2i(absi(up.y), absi(up.x))
			# the open side, towards the room: away from the wall it runs along (as the rail is, see _flight and _well)
			var open := across if _walled(m, t - across) else -across
			var from := []
			if c == MapGen.STAIRS_UP and t == f["foot"]:
				from.append(t - up if not _walled(m, t - up) else t + open)
			elif c == MapGen.STAIRS_DOWN and t == f["top"]:
				from.append(t + open)
				if not _walled(m, t + up):
					from.append(t + up)
			ways[t] = from
	return ways


## Whether tile `t` of map `m` is a wall (or a doorway or a window in one: WALLISH).
static func _walled(m: Dictionary, t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < m["w"] and t.y < m["h"] and MapGen.get_t(m, t.x, t.y) in WALLISH


## An ancient room's flight of steps (a temple's, a vault's: _flight) has a solid stone parapet up its open side
## instead of a wooden handrail: a fifth of a tile thick, centred `across` from the flight's middle line, rising from a
## squat newel block at the foot a hand's breadth over the treads, under a pale coping, and cut level where it meets
## the top of the wall the flight climbs into. `foot` is the middle of the flight's foot tile.
const PARAPET := 0.72
const PARAPET_T := 0.2


## An ancient room's stairwell down (_well) is ringed by a low stone kerb instead of a wooden rail: along its open
## side but for the top step, where you go in (a squat post marks where it starts), and round its far end. The kerb
## runs on down into the well, so no gap shows under it.
const KERB := 0.42


# ---------------------------------------------------------------- furniture
static func furniture_groups(m: Dictionary) -> Array:
	var out := []
	var furn: Dictionary = m.get("furniture", {})
	var seen := {}
	for p in furn:
		if seen.has(p):
			continue
		var kind: String = furn[p]
		# the tiles of one piece: the same kind, side by side
		var group := []
		var stack := [p]
		seen[p] = true
		while not stack.is_empty():
			var q: Vector2i = stack.pop_back()
			group.append(q)
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var r: Vector2i = q + d
				if not seen.has(r) and furn.get(r, "") == kind:
					seen[r] = true
					stack.append(r)
		if (KINDS[kind].get("fill", false) or KINDS[kind].get("single", false) or (KINDS[kind].has("home_m") and is_home(m))) 				and group.size() > 1:
			# a run of counters is a cabinet per tile; chairs, plants and lamps side by side are one each
			for q in group:
				out.append({"kind": kind, "tiles": [q]})
		else:
			out.append({"kind": kind, "tiles": group})

	return out


## Check every wall touching the footprint, including side walls at a corner.
static func bookshelf_by_window(m: Dictionary, group: Array) -> bool:
	for p: Vector2i in group:
		for d in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
			if not p + d in group and MapGen.get_t(m, p.x + d.x, p.y + d.y) == MapGen.IWINDOW:
				return true
	return false


## Old r tiles locate an area rug; they no longer stretch a narrow carpet mesh along their bounding box.
## Fit one of the agreed tile sizes nearby, clear of walls, stairwells, hazards and other rugs.
static func rug_rectangles(m: Dictionary) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	# (a room may lay its area rugs exactly instead, "rug_rects": [[x, y, w, h], ...], such as the parlour's, centred)
	for r in m.get("room", {}).get("rug_rects", []):
		out.append(Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])))
	if not out.is_empty():
		return out
	for part in furniture_groups(m):
		if part["kind"] != "rug":
			continue
		var layout := furniture_layout(m, "rug", part["tiles"])
		var old_size: Vector2 = layout["size"]
		var old_center := Vector2(layout["lo"]) + old_size * 0.5
		var best := Rect2i()
		var best_score := INF
		for preset in RUG_SIZES:
			for size in [preset, Vector2i(preset.y, preset.x)]:
				for y in range(1, int(m["h"]) - int(size.y)):
					for x in range(1, int(m["w"]) - int(size.x)):
						var rect := Rect2i(Vector2i(x, y), size)
						var distance := (Vector2(rect.position) + Vector2(size) * 0.5).distance_squared_to(old_center)
						var shape := (Vector2(size) - old_size).length_squared()
						var target_area := maxi(12, (part["tiles"] as Array).size())
						var score := distance * 1.5 + shape * 0.2 + absf(size.x * size.y - target_area) * 0.8
						if score >= best_score or out.any(func(other): return other.intersects(rect)):
							continue
						var clear := true
						for ry in range(y, y + int(size.y)):
							for rx in range(x, x + int(size.x)):
								if MapGen.get_t(m, rx, ry) in RUG_BLOCKED:
									clear = false
						if clear:
							best = rect
							best_score = score
		if best.has_area():
			out.append(best)
	return out


## A room's runners ("runners": [[x, y, w, h], ...] in its template): long narrow rugs laid exactly where authored,
## such as the hotel lobby's from the front door to the hallway (the user's 2026-11-15 direction). Unlike area rugs
## they keep their own footprint; check_maps still keeps them clear of walls, stairs and hazards.
static func runner_rects(m: Dictionary) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for r in m.get("room", {}).get("runners", []):
		out.append(Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])))
	return out


## A soft, untextured colour (a placemat), shared by everything of that colour.
static func plain_material(colour: Color) -> StandardMaterial3D:
	var key := "plain:%s" % colour.to_html()
	if not _mats.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = colour
		mat.roughness = 1.0
		_mats[key] = mat
	return _mats[key]


## The placement used by both rendering and the map audit, without loading any meshes.
static func furniture_layout(m: Dictionary, kind: String, group: Array) -> Dictionary:
	var k: Dictionary = KINDS.get(kind, {})
	var lo := Vector2i(group[0])
	var hi := Vector2i(group[0])
	for q in group:
		lo = Vector2i(mini(lo.x, q.x), mini(lo.y, q.y))
		hi = Vector2i(maxi(hi.x, q.x), maxi(hi.y, q.y))
	var size := Vector2(hi.x - lo.x + 1, hi.y - lo.y + 1)
	# the wall it backs onto: the side with the most wall along it
	var back := Vector2i.ZERO
	if not k.get("free", false):
		var best := 0
		for d in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			var n := 0
			for q in group:
				var r: Vector2i = q + d
				if (_walled(m, r) or r.x < 0 or r.y < 0 or r.x >= int(m["w"]) or r.y >= int(m["h"])) and not group.has(r):
					n += 1
			# beds go head first against the wall, long things side on
			var along_len := size.x if d.y != 0 else size.y
			var across_len := size.y if d.y != 0 else size.x
			if k.get("short", false) and along_len > across_len:
				n -= 100
			if k.get("long", false) and along_len < across_len:
				n -= 100
			if n > best:
				best = n
				back = d
	# backed against a wall: pushed right up to it
	var against := back != Vector2i.ZERO
	if kind in ["sofa", "armchair"] and back.x == 0:
		# Side-wall seats retain their inward facing; loose seats face the implied fourth-wall TV.
		back = Vector2i(0, -1)
		against = group.any(func(q): return _walled(m, q + back))

	var table_facing := false
	var lounge_table := Vector2i(-1, -1)
	if kind in ["sofa", "armchair"]:
		# Lounge seats face a nearby aligned coffee table, including across a one-tile aisle.
		var found_table := false
		for distance in [1, 2]:
			for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				for q in group:
					var target: Vector2i = q + d * distance
					if m.get("furniture", {}).get(target, "") != "coffee_table":
						continue
					if distance == 2 and MapGen.get_t(m, q.x + d.x, q.y + d.y) in RUG_BLOCKED:
						continue
					back = -d
					against = false
					found_table = true
					table_facing = true
					lounge_table = target
					break
				if found_table:
					break
			if found_table:
				break

	if k.get("chair", false):
		# a chair faces the table beside it (its back away from it)
		for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var r: Vector2i = lo + d
			if m.get("furniture", {}).get(r, "") in ["table", "feast_table", "desk", "coffee_table", "diner_table", "concert_table"]:
				back = -d
				against = false
				# (unless the room's seats all face one way: the concert hall's face the stage, a table between them)
				if m.get("room", {}).has("seats_face"):
					var sf: Array = m["room"]["seats_face"]
					back = -Vector2i(int(sf[0]), int(sf[1]))
				break
	# the model turned so its back (-z) faces `back`
	var yaw := 0.0
	if back != Vector2i.ZERO:
		yaw = atan2(float(-back.x), float(-back.y))
	elif k.get("free", false) and size.y > size.x:
		yaw = PI / 2.0
	yaw = float(m.get("room", {}).get("furniture_yaws", {}).get(lo, yaw))
	# a turn set in DunGen ("prop_yaws", map_loader.gd's "furniture_turns"): it faces that way, its back to whatever
	# wall is behind it now
	var turns: Dictionary = m.get("room", {}).get("furniture_turns", {})
	if turns.has(lo):
		yaw = float(turns[lo])
		back = Vector2i(roundi(-sin(yaw)), roundi(-cos(yaw)))
		against = group.any(func(q): return _walled(m, q + back) and not group.has(q + back))
	return {"lo": lo, "size": size, "back": back, "against": against, "yaw": yaw, "table_facing": table_facing,
		"lounge_table": lounge_table}


## What stands on each shop's counter, besides the till: a few things from its trade.
const COUNTER_GOODS := {
	"apothecary": ["bottle", "bottle_2", "product_1", "product_3", "el_vase", "kk_cactus_small_A"],
	"bookstore": ["books", "books_2", "book", "el_photo", "el_vase"],
	"cafe": ["el_coffee_maker", "el_slush", "cup", "cup_2", "plate", "el_flowers"],
	"electronics": ["phone", "radio", "books_2", "product_2"],
	"music_shop": ["radio", "books", "el_photo"],
	"center": ["cup", "plate_2", "el_flowers"],
	"beast_gear": ["product_2", "product_4"],
	"trainer_gear": ["product_2", "book"],
}


## Shop counters are store counters: the 6TWELVE shop's dark-wood counter with its glass-fronted displays of sweets,
## facing the customers (the open side, away from the staff), cut into pieces of three to six tiles along each run of
## counter tiles; a run of one or two tiles (the ends of a U round a desk) is a kitchen base unit with a marble top.
## On top: one till by the person working there, its keys and screen turned to them (a cash register; the electronics
## shop's terminal is a computer; the Beast Center's nurse has none: anything there hid her face), and a few things
## from the trade.
const TILL := {"electronics": "el_monitor", "center": ""}
## How high things stand on the counters: the display counter's glass worktop (its model also has a small raised
## block up to 1.0, so its bounding box is no guide), and the single base unit, which is scaled to 1.0 tall.
const DISPLAY_TOP := 0.795
const BASE_UNIT_TOP := 1.0
## Where along the display counter model (x, in its own units) that raised block stands: nothing is set down on it.
const DISPLAY_BLOCK := Vector2(0.41, 1.07)


## How far along a counter run something `half` wide at `at` must slide to clear the display counters' raised blocks
## ([middle, half length] along the run), staying between the run's end tiles (`ends`); 0 if it's already clear.
static func _off_block(at: float, half: float, blocks: Array, ends: Vector2) -> float:
	for blk in blocks:
		var gap := half + float(blk[1]) + 0.03
		var d := at - float(blk[0])
		if absf(d) >= gap:
			continue
		var lo := minf(ends.x, ends.y)
		var hi := maxf(ends.x, ends.y)
		# out the nearer side, unless that runs off the end of the counter
		var push := (gap - d) if d >= 0.0 else (-gap - d)
		if at + push < lo or at + push > hi:
			push = (-gap - d) if d >= 0.0 else (gap - d)
		return push
	return 0.0


# ---------------------------------------------------------------- lights
## Rooms are lit by their windows and their lights (the user's 2026-11-16 direction): a soft warm fill near the
## ceiling of each room (each run of floor between walls of one kind of room), daylight falling in through every
## window, a glow from every wall light and lamp, and, where part of a room is still far from all of them, a wall
## light of its own on a back or side wall (never at the front of the room, by the camera). The Mobile renderer
## lights a mesh with at most 8 omni and 8 spot lights, and a room's floor is one mesh: windows are spot lights (at
## most MAX_DAYLIGHT), the rest omni lights (at most MAX_OMNI in all, once the fills are counted).
const MAX_DAYLIGHT := 8
const MAX_OMNI := 8
const FILL_ENERGY := 0.5
const DAYLIGHT := Color("#fff6ea")
const DAYLIGHT_ENERGY := 3.0
const DAYLIGHT_RANGE := 4.8
const FIXTURE_LIGHT := Color("#ffcf8a")
const FIXTURE_ENERGY := 1.0
const FIXTURE_RANGE := 2.8
## a floor tile further than this past every light's reach counts as a dark corner
const DARK_REACH := 2.6


# ---------------------------------------------------------------- homes (2026-11-15 interiors pass)
## Rooms that are someone's home (by template key): their decor comes from the home decor kit in the room's colour
## scheme (home_decor.gd), their walls take the scheme's paint, they get cubbies and closets in their walls, and
## nothing in them fades: anything the player can walk behind is no taller than the hero's waist (WAIST).
const HOME_KEYS := ["home", "house_two", "house_up", "studio_a", "studio_b", "uncle_home", "kit_cabin", "shack"]
## The hero is about 1.44 tall; this is about their waist. Furniture with walkable floor straight behind it (north)
## stays below it in a home, so it never hides the player and never needs fading.
const WAIST := 0.85
## A piece at most this much taller than WAIST is lowered to it at the front (armchairs, 0.90); taller ones may not
## stand there.
const WAIST_GIVE := 1.12
## A window: the hole through the wall (half its width) and how deep the glass sits behind the room-side face (the
## wall is T thick; the reveal carries on behind it, where nothing else is); the painted casing round it.
const WIN_HALF := 0.36
const WIN_DEPTH := 0.3
const SCARABA_WIN_TOP := SILL + WIN_HALF * 2.0
const SCARABA_REVEAL_SPLAY := 0.12
const SCARABA_SILL_LIP := 0.045
const SCARABA_CURTAIN_GAP := 0.27
const CASING := 0.07
## A small cubby in a wall (a shelf niche) and a closet (a floor-to-head recess with shelves).
const CUBBY := {"half": 0.3, "y0": 0.98, "y1": 1.62, "depth": 0.3}
const CLOSET := {"y1": 2.08, "depth": 0.48}
## how thick a closet's shelves are: chunky, never thin boards
const SHELF_T := 0.09
## A raised platform (the user's direction, 2026-11-15: mostly in cafes, large, along a whole side or in a corner of
## the room, with railings and steps where you walk up). A template's "dais": [{"rect": [x, y, w, h], "steps":
## [[x, y], ...]}, ...]: the rect is one step up (DAIS_H), walked on like any floor (map_loader.gd makes it the room's
## "heights"); each step tile, on its edge, is cut into it and rises from the floor beside it. Railings run along its edges over open floor, except
## at the steps. People on it sit on floor cushions (map_loader.gd).
const DAIS_H := 0.3
const HomeDecor = preload("res://scripts/gfx/home_decor.gd")
const StandingMirror = preload("res://scripts/gfx/standing_mirror.gd")

var home := false
var scheme := HomeDecor.DEFAULT_SCHEME
## wall tiles holding a cubby or a closet: {Vector2i: {"inside": Vector2i, "kind": "cubby" or "closet", "x0", "w"}}
var _cubbies := {}
var tide_panel: MeshInstance3D
var tide_cubby_light: OmniLight3D
## The treasure's cubby (TidePuzzles.CHEST_CUBBY_TILE), opened by the drain lever.
var tide_chest_panel: MeshInstance3D
var tide_chest_light: OmniLight3D
## The panel's height shut, and how many steps it stands lowered now (one per maze lever set right, tide_puzzles.gd).
var tide_panel_y := 0.0
var tide_step := 0
var _tide_tween: Tween
## How far the panel sinks, and how bright the cubby glows, for each lever set right; open, it sinks 1.6 and glows 2.
const TIDE_STEP_DROP := 0.25
const TIDE_STEP_GLOW := 0.35
## The chest needs room for its lid; the wall switch sits within arm's reach.
const TIDE_CUBBY_DEPTH := 1.2
const TIDE_LEVER_DEPTH := 0.55
## Every occupied wall tile addresses its shared sliding leaf.
var shelf_doors := {}
## wall tiles beside a window (its curtains hang over them)
var _by_window := {}
## true once a clock hangs in this room: never more than one clock on a room's walls (the user's 2026-11-15 rule)
var _clock_hung := false
var _prints_used := []


static func is_home(m: Dictionary) -> bool:
	if m.get("room", {}).get("home", false):
		return true
	var key := String(m.get("room_key", ""))
	for k in HOME_KEYS:
		if key == k or key.begins_with(k + "_"):
			return true
	return false


## Whether the player can stand straight behind (north of) a piece on tiles lo .. lo + size: walkable floor in any
## of its columns just beyond its back. Such a piece would hide them, so in a home it stays below WAIST.
static func behind_open(m: Dictionary, lo: Vector2i, size: Vector2) -> bool:
	for x in range(lo.x, lo.x + int(size.x)):
		if MapGen.get_t(m, x, lo.y - 1) in [MapGen.IFLOOR, MapGen.ITILE, MapGen.RUG, MapGen.MAT]:
			return true
	return false


## Every piece in a home that rises above WAIST with floor behind it (tools/check_maps.gd reports these).
static func front_tall(m: Dictionary) -> Array:
	var out := []
	if not is_home(m):
		return out
	for part in furniture_groups(m):
		var kind: String = part["kind"]
		if kind == "rug":
			continue
		var layout := furniture_layout(m, kind, part["tiles"])
		if not behind_open(m, layout["lo"], layout["size"]):
			continue
		var lowest := INF
		for n in KINDS[kind].get("home_m", KINDS[kind]["m"]):
			var mesh := piece(n)
			if mesh != null:
				lowest = minf(lowest, mesh.get_aabb().size.y)
		if lowest > WAIST * WAIST_GIVE:
			out.append("%s at %s (%.2f tall)" % [kind, layout["lo"], lowest])
	return out


# ---------------------------------------------------------------- window boxes
## Every window looks out into a sealed box of its region's nature (the user's direction, 2026-11-15): as deep, and
## carrying on as far past its end windows (never behind a door), as its windows' size asks (BOX_SIZES; BOX_DEEP and
## BOX_PAST are the largest), with a grass floor, the region's own
## pre-blurred landscape (tools/bake/bake_window_views.gd) round its back and ends, and its outsides and lid black like the
## room's background (world.gd) so none of it shows from the camera.
const BOX_DEEP := 3
const BOX_PAST := 2
const BOX_BLACK := Color("#0d0a10")
## how far a box's plants and rocks keep from its walls (the room's wall and its landscape)
const BOX_CLEAR := 0.05
const VIEWS := "res://assets/interiors/window_views/"
## how much of the landscape's height (from its foot) shows, and how many units one repeat of it spans
const VIEW_SHOWN := 0.7
const VIEW_SPAN := 8.0
const BOX_ROCKS := ["rock_small", "stone_2", "stone_3"]
const BOX_TUFTS := ["grass_leaf_0", "grass_leaf_1", "grass_leaf_2"]
const BOX_DRY := ["desert", "mesa", "western", "volcano"]
const VA = preload("res://scripts/gfx/voxel_assets.gd")
## window tiles that look out into a box (their glass is clear)
var _boxed := {}
## the boxes' plants, rocks and fences: mesh -> transforms, batched once per room
var _box_props := {}


## The window box rules (docs/interior_staging.md rule 13): a box's depth and how far it carries on past its end
## windows follow the size of its windows. A full-height window shows a lot of ground and wants the full depth; an
## ordinary window shows less and may have a shallower box. Each prefers its `deep` and, where other rooms or boxes are
## in the way, makes do with less, down to `min`; below that the window has no box (and the checker says so, unless no
## camera position can see through it: tools/check_maps.gd _window_box_check).
const BOX_SIZES := {
	"tall": {"deep": 3, "min": 2, "past": 2},
	"window": {"deep": 2, "min": 1, "past": 1},
}
## the box planned behind each boxed window tile: {start, n, out, deep}
var _box_of := {}


## Every outward-looking window of map `m`, by tile: {"out" (the side the outside is on), "back" (on the back wall),
## "box" (its planned box, or null)}. For the checker; builds nothing.
static func window_boxes_of(m: Dictionary) -> Dictionary:
	var rb = load("res://scripts/gfx/room_builder.gd").new()
	rb.map = m
	rb.w = m["w"]
	rb.h = m["h"]
	rb.default_zone = m.get("zone_default", "shop")
	rb.scaraba_textiles = m.get("room", {}).get("scaraba_textiles", false)
	rb._plan_boxes()
	var found := {}
	for y in rb.h:
		for x in rb.w:
			var t := Vector2i(x, y)
			if rb.code(x, y) != MapGen.IWINDOW:
				continue
			for out: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0)]:
				if rb.zone(x + out.x, y + out.y) == "" and rb.zone(x - out.x, y - out.y) != "":
					found[t] = {"out": out, "back": out.y != 0, "outside": rb._outside(t + out), "box": rb._box_of.get(t)}
					break
	return found


static var _pane_glass: ShaderMaterial


## Floor-to-ceiling glazing with a continuous, existing island landscape beyond the recessed panes. Windows along a
## wall pair up, each two tiles wide (a lone tile left at a run's end stays one wide), in stout, chunky frames: a
## thick frame round the glass, a deep kick rail along the floor and a broad casing on the room face, with a
## stocky pier of wall between neighbours.
const NATURE_PIER := 0.1
const NATURE_FRAME := 0.15


static var _curtain_meshes := {}
## The decor atlas's pleated-cloth and turned-wood cells (assets/interiors/home/ layout; x0, y0, x1, y1).
const PLEAT_UV := [0.1309, 0.0059, 0.2441, 0.1191]
const WOOD_UV := [0.1309, 0.2559, 0.2441, 0.3691]
const CURTAIN_ROD_OFFSET := 0.02


## Adds a quad (corners in order) facing `n` to `st`, every corner with vertex colour `col` and the uv given.
static func _st_quad(st: SurfaceTool, q: Array, uvs: Array, n: Vector3, col: Color) -> void:
	var e1: Vector3 = (q[1] as Vector3) - q[0]
	var e2: Vector3 = (q[2] as Vector3) - q[0]
	# (Godot's front faces wind clockwise as seen from outside)
	var order := [0, 2, 1, 0, 3, 2] if e1.cross(e2).dot(n) > 0.0 else [0, 1, 2, 0, 2, 3]
	for k in order:
		st.set_color(col)
		st.set_normal(n)
		st.set_uv(uvs[k])
		st.add_vertex(q[k])


## The rod and two pleated panels, facing +z, centred on x = 0, in the decor kit's atlas (the panels tinted by its
## fabric channel, the rod by its wood): the panels hang beside x = +-inner (the casing's outer edge), top to foot,
## or (closed) cover the casing, with an optional opening between their inner edges.
static func _curtain_mesh(inner: float, top: float, foot: float, closed := false, gap := 0.0) -> ArrayMesh:
	var key := "%.3f:%.3f:%.3f:%s:%.3f" % [inner, top, foot, closed, gap]
	if _curtain_meshes.has(key):
		return _curtain_meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var panel_w := 0.3 if not closed else inner + 0.2
	var folds := 6 if not closed else 9
	var inner_edge := inner - 0.04
	var outer_edge := inner_edge + panel_w
	var half := outer_edge + 0.10
	if gap > 0.0:
		inner_edge = gap / 2.0
		outer_edge = inner
		half = inner + 0.015
	elif closed:
		inner_edge = -0.015
		outer_edge = panel_w - 0.015
		half = panel_w + 0.06
	var red := Color(1, 0, 0, 0)
	var blue := Color(0, 0, 1, 0)
	for s in [-1.0, 1.0]:
		var x0: float = s * inner_edge
		var x1: float = s * outer_edge
		for i in folds * 2:
			var ta := float(i) / float(folds * 2)
			var tb := float(i + 1) / float(folds * 2)
			# (drawn panels overlap in the middle: the right one hangs a little in front)
			var zo := 0.014 if closed and gap == 0.0 and s > 0.0 else 0.0
			var za := (0.035 if i % 2 == 0 else 0.0) + zo
			var zb := (0.0 if i % 2 == 0 else 0.035) + zo
			var xa := lerpf(x0, x1, ta)
			var xb := lerpf(x0, x1, tb)
			# the hem flares out a little
			var flare: float = 0.03 * s
			var q := [Vector3(xa, top, za), Vector3(xb, top, zb), Vector3(xb + flare * tb, foot, zb), Vector3(xa + flare * ta, foot, za)]
			var uvs := [Vector2(lerpf(PLEAT_UV[0], PLEAT_UV[2], ta), PLEAT_UV[1]), Vector2(lerpf(PLEAT_UV[0], PLEAT_UV[2], tb), PLEAT_UV[1]),
				Vector2(lerpf(PLEAT_UV[0], PLEAT_UV[2], tb), PLEAT_UV[3]), Vector2(lerpf(PLEAT_UV[0], PLEAT_UV[2], ta), PLEAT_UV[3])]
			var n: Vector3 = ((q[1] as Vector3) - q[0]).cross((q[3] as Vector3) - q[0]).normalized()
			if n.z < 0.0:
				n = -n
			_st_quad(st, q, uvs, n, red)
			var qb := q.map(func(v): return v + Vector3(0, 0, -0.004))
			_st_quad(st, qb, uvs, -n, red)
	# the rod (a square bar) and a knob on each end
	var r := 0.022
	var rod := Vector3(0, top + CURTAIN_ROD_OFFSET, 0.02)
	var mid_uv := Vector2(lerpf(WOOD_UV[0], WOOD_UV[2], 0.5), lerpf(WOOD_UV[1], WOOD_UV[3], 0.5))
	var wood_uvs := [mid_uv, mid_uv, mid_uv, mid_uv]
	for f in [[Vector3.UP, Vector3.BACK], [Vector3.BACK, Vector3.DOWN], [Vector3.DOWN, Vector3.FORWARD], [Vector3.FORWARD, Vector3.UP]]:
		var n2: Vector3 = f[0]
		var side: Vector3 = f[1]
		var o: Vector3 = rod + n2 * r
		_st_quad(st, [o - Vector3(half, 0, 0) - side * r, o + Vector3(half, 0, 0) - side * r, o + Vector3(half, 0, 0) + side * r,
			o - Vector3(half, 0, 0) + side * r], wood_uvs, n2, blue)
	for s in [-1.0, 1.0]:
		var cc: Vector3 = rod + Vector3(s * (half + 0.035), 0, 0)
		var e := 0.04
		for f in [[Vector3.UP, Vector3.RIGHT, Vector3.BACK], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK], [Vector3.BACK, Vector3.RIGHT, Vector3.UP],
				[Vector3.FORWARD, Vector3.RIGHT, Vector3.UP], [Vector3.RIGHT, Vector3.BACK, Vector3.UP], [Vector3.LEFT, Vector3.BACK, Vector3.UP]]:
			var n3: Vector3 = f[0]
			var u: Vector3 = f[1]
			var v: Vector3 = f[2]
			var o3: Vector3 = cc + n3 * e
			_st_quad(st, [o3 - u * e - v * e, o3 + u * e - v * e, o3 + u * e + v * e, o3 - u * e + v * e], wood_uvs, n3, blue)
	var mesh := st.commit()
	_curtain_meshes[key] = mesh
	return mesh


# ---------------------------------------------------------------- platforms
## A room's platforms as "heights" rows (elevation.gd): their tiles at level 1, their steps ramps rising onto them.
static func dais_heights(room: Dictionary, w: int, h: int) -> Array:
	var grid := []
	for y in h:
		var row := []
		row.resize(w)
		row.fill("0")
		grid.append(row)
	for d in room.get("dais", []):
		var r := _dais_rect(d)
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				if x >= 0 and y >= 0 and x < w and y < h:
					grid[y][x] = "1"
		for st in d.get("steps", []):
			var t := Vector2i(int(st[0]), int(st[1]))
			# the way up: into the platform. Steps are inset (the user's direction, 2026-11-15): a step tile on the
			# platform's edge is cut into it, rising from the open floor beside it; one just outside rises onto it
			# (a step that could rise two ways climbs east or west, so its treads lie along the floor's boards, which
			# run north-south: the user's rule, 2026-11-15)
			var dir := Vector2i.ZERO
			# (a step may name its way up, "^" "v" "<" ">", where the open floor is on one side only: the hotel spa's
			# corner step beside the pool climbs north from the floor, not west out of the water)
			var named := {"^": Vector2i(0, -1), "v": Vector2i(0, 1), "<": Vector2i(-1, 0), ">": Vector2i(1, 0)}
			for q in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
				if st.size() > 2:
					dir = named.get(str(st[2]), Vector2i.ZERO)
					break
				if r.has_point(t) and r.has_point(t + q) and not r.has_point(t - q):
					dir = q
				elif not r.has_point(t) and r.has_point(t + q):
					dir = q
			grid[t.y][t.x] = {Vector2i(0, -1): "^", Vector2i(0, 1): "v", Vector2i(-1, 0): "<", Vector2i(1, 0): ">"}.get(dir, "0")
	return grid.map(func(row): return "".join(row))


static func _dais_rect(d) -> Rect2i:
	var r: Array = d["rect"] if d is Dictionary else d
	return Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3]))


## How high a platform raises tile `t` (0 off them, the middle of a step on one).
static func dais_at(m: Dictionary, t: Vector2i) -> float:
	if not m.get("room", {}).has("dais"):
		return 0.0
	return Elev.surface(m, t)


# ---------------------------------------------------------------- one wood for a room
## A room whose template names a "wood" (the cafe: the user's direction, 2026-11-15, all its wood one colour except
## the floor) has every wooden piece's wood tones recoloured to it (wood_tone.gdshader): tables, stools, counters,
## shelves and cabinets; railings and frames take it directly (_rail_mat, _hang_frame).
const WOOD_PIECES := ["kk_table", "kk_stool", "kk_chair", "kk_shelf", "kk_cabinet", "kk_drawers", "kaykit_stool_bench",
	"interiors/counter.res", "interiors/shelves.res", "interiors/el_display.res"]
const WOOD_SHADER := preload("res://scripts/gfx/wood_tone.gdshader")
static var _wood_refs := {}


## A texture recoloured to `wood` (cached), or null if it has no wood in it.
static func _wood_tone(tex: Texture2D, wood: Color) -> Material:
	var key := "wood:%s:%s" % [tex.get_rid().get_id(), wood.to_html()]
	if _mats.has(key):
		return _mats[key]
	if not _wood_refs.has(tex):
		_wood_refs[tex] = _wood_ref(tex)
	var ref: float = _wood_refs[tex]
	var m: ShaderMaterial = null
	if ref > 0.0:
		m = ShaderMaterial.new()
		m.shader = WOOD_SHADER
		m.set_shader_parameter("albedo_tex", tex)
		m.set_shader_parameter("wood", wood)
		m.set_shader_parameter("ref", ref)
	_mats[key] = m
	return m


## The usual (linear) brightness of a texture's wood tones, by the shader's own measure; 0 if it has none.
static func _wood_ref(tex: Texture2D) -> float:
	var img := tex.get_image()
	if img == null:
		return 0.0
	if img.is_compressed():
		img.decompress()
	var step := maxi(1, int(sqrt(img.get_width() * img.get_height() / 4096.0)))
	var sum := 0.0
	var wsum := 0.0
	for y in range(0, img.get_height(), step):
		for x in range(0, img.get_width(), step):
			var c := img.get_pixel(x, y).srgb_to_linear()
			var hh := c.h
			var wt := smoothstep(0.005, 0.03, hh) * (1.0 - smoothstep(0.12, 0.16, hh)) * smoothstep(0.25, 0.4, c.s) * smoothstep(0.01, 0.03, c.v)
			sum += wt * (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b)
			wsum += wt
	return sum / wsum if wsum > 1.0 else 0.0


## How far out from its middle a mesh's side stands at height y and depth z (in its own units): a bed's mattress.
static func _surface_side(mesh: Mesh, y: float, z: float, bb: AABB) -> float:
	var key := "side:%s:%.2f:%.2f" % [mesh.get_rid().get_id(), y, z]
	if _tops.has(key):
		return _tops[key]
	var tm := mesh.generate_triangle_mesh()
	var side := bb.size.x * 0.5
	var hit := tm.intersect_ray(Vector3(bb.end.x + 1.0, y, z), Vector3.LEFT)
	if not hit.is_empty():
		side = float(hit["position"].x) - bb.get_center().x
	_tops[key] = side
	return side


## A patchwork quilt draped over a bed (half: the mattress's half-width, drop: how far it hangs down each side,
## depth: along the bed), as one soft sweep: its top on y = 0 across the mattress, rounding over the edges and down
## both sides, a little flared at the hem, with rounded hems front and back and a rolled fold along the back (-z).
## Built in the home decor atlas's patchwork cell, fabric-tinted (vertex colour red), so it takes the room's scheme.
static var _quilts := {}
const QUILT_CELL := Rect2(0.758, 0.009, 0.109, 0.107)
static func draped_quilt(half: float, drop: float, depth: float) -> ArrayMesh:
	var key := "%.3f:%.3f:%.3f" % [half, drop, depth]
	if _quilts.has(key):
		return _quilts[key]
	const TH := 0.045  # the cloth's thickness
	const R := 0.07  # how round it falls over the mattress's edges
	const FLARE := 0.03  # how far the hem stands out from the bed's side
	var hx := half + TH * 0.5 + 0.012
	var y0 := TH * 0.5 + 0.003
	# the cloth's middle line across the bed, from the left hem up, over and down to the right hem
	var path: Array[Vector2] = []
	var hang := maxf(drop - R, 0.02)
	for i in 6:
		var t := 1.0 - i / 6.0
		path.append(Vector2(-hx - FLARE * t * t, y0 - R - hang * t))
	for i in 7:
		var a := PI - (PI * 0.5) * i / 6.0
		path.append(Vector2(-hx + R + R * cos(a), y0 - R + R * sin(a)))
	for i in range(1, 8):
		path.append(Vector2(lerpf(-hx + R, hx - R, i / 8.0), y0))
	for i in 7:
		var a := PI * 0.5 - (PI * 0.5) * i / 6.0
		path.append(Vector2(hx - R + R * cos(a), y0 - R + R * sin(a)))
	for i in range(1, 7):
		var t := i / 6.0
		path.append(Vector2(hx + FLARE * t * t, y0 - R - hang * t))
	# a round cross-section along the bed, as (out, z, normal out, normal z): the slab with rounded hems
	var slab := []
	var hz := depth * 0.5 - TH * 0.5
	for i in 9:
		var a := -PI * 0.5 + PI * i / 8.0
		slab.append([TH * 0.5 * sin(a), hz + TH * 0.5 * cos(a), sin(a), cos(a)])
	for i in 9:
		var a := PI * 0.5 + PI * i / 8.0
		slab.append([TH * 0.5 * sin(a), -hz + TH * 0.5 * cos(a), sin(a), cos(a)])
	var roll := []
	var rr := 0.05
	for i in 13:
		var a := TAU * i / 12.0
		roll.append([TH * 0.5 + rr * 0.55 + rr * sin(a), -depth * 0.5 + rr + rr * cos(a), sin(a), cos(a)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sweep(st, path, slab, true, depth)
	_sweep(st, path, roll, true, depth)
	st.generate_tangents()
	var mesh := st.commit()
	_quilts[key] = mesh
	return mesh


## A loop (rows of out, z, normal out, normal z, closed) swept along a path across the bed, as quads; the open ends
## at the hems capped flat when `cap`.
static func _sweep(st: SurfaceTool, path: Array[Vector2], loop: Array, cap: bool, depth: float) -> void:
	var lens := [0.0]
	for i in range(1, path.size()):
		lens.append(lens[i - 1] + path[i].distance_to(path[i - 1]))
	var total: float = lens[-1]
	var ups := []
	for i in path.size():
		var t := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		ups.append(Vector2(-t.y, t.x))
	var vert := func(i: int, k: int) -> Array:
		var n: Vector2 = ups[i]
		var l: Array = loop[k]
		var o: float = l[0]
		var p := Vector3(path[i].x + n.x * o, path[i].y + n.y * o, float(l[1]))
		var nn: Vector3 = (Vector3(n.x, n.y, 0) * float(l[2]) + Vector3(0, 0, float(l[3]))).normalized()
		var uv: Vector2 = QUILT_CELL.position + Vector2(float(lens[i]) / total * QUILT_CELL.size.x, (l[1] / depth + 0.5) * QUILT_CELL.size.x * depth / total)
		return [p, nn, uv]
	var put := func(v: Array) -> void:
		st.set_color(Color(1, 0, 0, 0))
		st.set_normal(v[1])
		st.set_uv(v[2])
		st.add_vertex(v[0])
	for i in path.size() - 1:
		for k in loop.size():
			var k2 := (k + 1) % loop.size()
			var a: Array = vert.call(i, k)
			var b: Array = vert.call(i + 1, k)
			var c: Array = vert.call(i + 1, k2)
			var d: Array = vert.call(i, k2)
			for v in [a, d, c, a, c, b]:
				put.call(v)
	if not cap:
		return
	for end in [0, path.size() - 1]:
		var n3 := Vector3((path[1] - path[0]).x, (path[1] - path[0]).y, 0).normalized() * -1.0 if end == 0 else Vector3((path[end] - path[end - 1]).x, (path[end] - path[end - 1]).y, 0).normalized()
		var mid := Vector3(path[end].x, path[end].y, 0)
		for k in loop.size():
			var a: Array = vert.call(end, k)
			var b: Array = vert.call(end, (k + 1) % loop.size())
			var tri := [mid, a[0], b[0]] if end == 0 else [mid, b[0], a[0]]
			for p in tri:
				put.call([p, n3, a[2]])


## The highest point of `mesh`'s top surface (in its own units) under a patch around (x, z0..z1), x ± half: what
## something laid on it rests on. Cached per mesh and patch.
static var _tops := {}
static func _surface_top(mesh: Mesh, x: float, z0: float, z1: float, half: float) -> float:
	var key := "%s:%.2f:%.2f:%.2f:%.2f" % [mesh.get_rid().get_id(), x, z0, z1, half]
	if _tops.has(key):
		return _tops[key]
	var tm := mesh.generate_triangle_mesh()
	var top := 0.0
	for i in 5:
		for j in 3:
			var p := Vector3(x + half * (i / 2.0 - 1.0), mesh.get_aabb().end.y + 1.0, lerpf(z0, z1, j / 2.0))
			var hit := tm.intersect_ray(p, Vector3.DOWN)
			if not hit.is_empty():
				top = maxf(top, float(hit["position"].y))
	_tops[key] = top
	return top


## KayKit Furniture Bits' own warm brown wood (the middle of furniture.png's wood swatch).
const KAYKIT_WOOD := Color("#a3624a")
## How far apart in luminance a picture frame and its wall must be, so the frame stands out from the paint.
const FRAME_CONTRAST := 0.28


## Things that can stand on a dressed shelf (the user's direction: plenty of variety).
const SHELF_THINGS := ["home/books_stack", "kk_book_set", "home/vase_round", "home/vase_bud", "home/plant_succulent",
	"home/candles", "home/photo_standing", "teddy", "home/bowl_fruit", "home/tea_set", "kk_pillow_A", "books", "globe",
	"kk_cactus_small_A", "kk_cactus_small_B", "home/vase_flowers"]


## Half the thickness of a counter gate's leaves, to the faces of their panels.
const GATE_FACE := 0.085


## What a counter gate's end meets at tile t: "wall", "counter" (a shop counter or a kitchen counter) or "" (nothing
## to hang from).
static func _gate_anchor(m: Dictionary, t: Vector2i) -> String:
	if _walled(m, t):
		return "wall"
	if MapGen.get_t(m, t.x, t.y) == MapGen.COUNTER or m.get("furniture", {}).get(t, "") == "counter":
		return "counter"
	return ""


## How a counter gate (|) hangs (the user's 2026-11-18 direction): across its passage from one anchor to the other,
## a counter or a wall at each end of its run of tiles, best from the back of a counter to the back wall; never
## stopping short in the middle of its tile. "along": the way its leaves run (east or south); "ends": what each end
## meets; "side": the tile edge it stands at (-1 or 1 across it), flush with the end of the counter it meets so the
## counter and gate close the staff side in one line, or 0 in the middle when no counter ends at either edge;
## "anchored": false when neither way has an anchor at both ends (check_maps reports it).
static func gate_fit(m: Dictionary, group: Array) -> Dictionary:
	var layout := furniture_layout(m, "counter_gate", group)
	var lo: Vector2i = layout["lo"]
	var size: Vector2 = layout["size"]
	var hi := lo + Vector2i(size) - Vector2i.ONE
	var best := {"lo": lo, "hi": hi, "along": Vector2i(1, 0) if size.x >= size.y else Vector2i(0, 1), "ends": ["", ""],
		"side": 0, "anchored": false}
	var best_score := -1
	for a: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
		# a run of several tiles only runs along itself
		if (a.x == 1 and size.y > 1) or (a.y == 1 and size.x > 1):
			continue
		var tips: Array[Vector2i] = [lo - a, hi + a]
		var ends := [_gate_anchor(m, tips[0]), _gate_anchor(m, tips[1])]
		if "" in ends:
			continue
		var p := Vector2i(a.y, a.x)
		# the edge where a counter at either end stops (its run doesn't carry on that way)
		var flush := []
		for sd in [-1, 1]:
			for e in 2:
				if ends[e] == "counter" and _gate_anchor(m, tips[e] + p * sd) != "counter":
					flush.append(sd)
					break
		var side := 0
		if flush.size() == 1:
			side = flush[0]
		elif flush.size() == 2:
			# (a one-tile counter: the public side, where the floor beside the gate is open)
			for sd in [-1, 1]:
				if MapGen.walkable(MapGen.get_t(m, lo.x + p.x * sd, lo.y + p.y * sd)):
					side = sd
					break
		# best closing a passage between open tiles, then hanging from counters
		var score := ends.count("counter") * 2 + (1 if side != 0 else 0)
		for sd in [-1, 1]:
			if MapGen.walkable(MapGen.get_t(m, lo.x + p.x * sd, lo.y + p.y * sd)):
				score += 4
		if score > best_score:
			best_score = score
			best = {"lo": lo, "hi": hi, "along": a, "ends": ends, "side": side, "anchored": true}
	return best


## Guests' cases, neatly stacked against the back wall (the user's 2026-11-15 direction): chunky painted suitcases,
## biggest at the bottom and squared up, each with a darker strap and a handle, in a few travel colours.
const LUGGAGE_COLOURS := ["#a8693f", "#3f8a8c", "#d9a441", "#8c3b3b", "#3b4f7a", "#e3d3b4"]
## [width, height, depth] of each case from the bottom up; a tile picks one of these stacks
const LUGGAGE_STACKS := [
	[[0.84, 0.3, 0.58], [0.7, 0.26, 0.5], [0.52, 0.22, 0.4]],
	[[0.8, 0.32, 0.6], [0.62, 0.28, 0.48]],
	[[0.86, 0.28, 0.56], [0.74, 0.26, 0.5], [0.6, 0.24, 0.44], [0.44, 0.2, 0.34]],
]


# ================================================================ defined in a later part

func add_prop(nodes: Array, lo: Vector2i, size: Vector2) -> void:
	pass

func _attach(_x: int, y: int, node: Node3D) -> void:
	pass

func code(x: int, y: int) -> int:
	return 0

func wallish(x: int, y: int) -> bool:
	return false

func zone(x: int, y: int) -> String:
	return ""

func zone_side(x: int, y: int, d: Vector2i, half: Vector2i) -> String:
	return ""

func floor_mat(z: String) -> Material:
	return null

func wall_mat(z: String) -> Material:
	return null

func _floor_quad(x: int, y: int, ox: float, oz: float, sx: float, sz: float, z: String, lv := 0.0) -> void:
	pass

func _foot(x: int, y: int) -> float:
	return 0.0

func _diag_sides(x: int, y: int) -> Array:
	return []

func _diag_joins(dx: int, dy: int, wx: int, wy: int) -> bool:
	return false

func _counter_phone(at: Vector3, yaw: float, top: float) -> void:
	pass

func _sch(what: String) -> Color:
	return Color()

func _decor_mats(mi: MeshInstance3D) -> void:
	pass

func _stand(name: String, at: Vector3, yaw: float, sc := 1.0) -> MeshInstance3D:
	return null

func _recess(x: int, y: int, inside: Vector2i, y0: float, y1: float, half: float, depth: float, closed: bool,
		lining: Material = null, span := 1, splay := 0.0) -> void:
	pass

func _recessed_window(x: int, y: int, inside: Vector2i) -> void:
	pass

func _cubby_wall(x: int, y: int) -> void:
	pass

func _dress(kind: String, mi: MeshInstance3D, bb: AABB, sc: Vector3) -> Array:
	return []

func _home_wall_decor() -> void:
	pass

func _frame_wood() -> Color:
	return Color()

func _counter_gate(group: Array) -> void:
	pass

func _into_room_side(x: int, y: int, horiz: bool) -> Vector2i:
	return Vector2i()
