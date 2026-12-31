extends RefCounted
## The Oasis Saloon's concert hall and the band's storeroom (interior_maps.gd "saloon_stage" and "saloon_back", the
## user's 2026-11-24 layout), dressed by room_builder.gd:
##  - The stage's gear ("stage_gear"): the band's instruments (the Lowpoly Instrument Set, painted) and a few pieces of
##    sound and light equipment, all switched off and some knocked over (tools/import/import_music_gear.gd bakes them as
##    assets/props/music_<name>.res). Each piece's tiles go in the map's "scenery_blocks", so nobody walks through it.
##  - The audience's tables (furniture "concert_table"): a tiny lamp on each, and drinks on some.
##  - The storeroom's lockers, cots and shelves of cans and boxes, built here from boxes and cylinders in the painted
##    "color" material (voxel_buildings.gd Kit), so they're chubby like the rest of the furniture.

const VB = preload("res://scripts/gfx/voxel_buildings.gd")
const Decor = preload("res://scripts/gfx/home_decor.gd")
const BRASS := Color("#efb655")
const BURGUNDY := Color("#701f36")
const WALNUT := Color("#582d25")
const PIECES := ["drink_glass", "lockers", "cot", "can_stack", "box_stack"]

static var _meshes := {}


## A small version of the porch marquee on each face of the passage. Everything is local to the
## centre of the doorway, facing into the room. The drapes and trim stay on the wall as the leaves open.
static func theater_trim(rb, tile: Vector2i, c: Vector3, inside: Vector2i) -> void:
	var frontier = load("res://scripts/gfx/frontier_builder.gd")
	var k := VB.Kit.new()
	k.soft = true
	k.box("color", Vector3(0, 2.32, 0.17), Vector3(2.68, 0.60, 0.18), WALNUT, true)
	k.box("color", Vector3(0, 2.32, 0.26), Vector3(2.56, 0.54, 0.06), BRASS, true)
	k.box("color", Vector3(0, 2.32, 0.29), Vector3(2.47, 0.46, 0.04), BURGUNDY, true)
	k.box("color", Vector3(0, 2.65, 0.21), Vector3(2.79, 0.09, 0.28), BRASS, true)
	var bulb: StandardMaterial3D = rb.surface("brass", BRASS).duplicate()
	bulb.emission_enabled = true
	bulb.emission = Color("#ffcd79")
	bulb.emission_energy_multiplier = 1.25
	k.material_overrides["bulb"] = bulb
	for side: float in [-1.0, 1.0]:
		for i in 4:
			frontier._marquee_bulb(k, "bulb", Vector3(side * (0.67 + i * 0.16), 2.32, 0.32))
		frontier._star(k, Vector3(side * 0.44, 2.32, 0.32), 0.115, BRASS)
		# The gold tape at either curtain's waist and hem.
		for height in [0.17, 0.90]:
			k.box("color", Vector3(side * 1.10, height, 0.204), Vector3(0.35, 0.064, 0.075), BRASS, true)
		k.box("color", Vector3(side * 0.87, 0.975, 0.14), Vector3(0.035, 1.95, 0.026), BRASS)
	# Beamed eighth notes on the fascia.
	for p in [Vector3(-0.16, 2.20, 0.33), Vector3(0.10, 2.25, 0.33)]:
		k.blob("color", p, Vector3(0.092, 0.066, 0.028), BRASS)
		k.box("color", p + Vector3(0.067, 0.12, 0), Vector3(0.046, 0.25, 0.03), BRASS)
	VB._beam(k, "color", Vector3(-0.116, 2.426, 0.33), Vector3(0.19, 2.484, 0.33), 0.067, BRASS)
	var trim := MeshInstance3D.new()
	trim.name = "TheaterMarquee"
	trim.mesh = k.mesh()
	trim.position = c
	trim.rotation.y = atan2(float(inside.x), float(inside.y))
	var curtains := MeshInstance3D.new()
	curtains.mesh = rb._curtain_mesh(1.0, 2.04, 0.08)
	curtains.material_override = Decor.atlas_material(rb.scheme, {"fabric": "#b42743"})
	curtains.position.z = 0.17
	trim.add_child(curtains)
	rb._attach(tile.x, tile.y, trim)
	for offset in [Vector2i.UP, Vector2i.DOWN]:
		rb._wall_used[tile + offset] = true


## The office window looks across Rosa's cash desk. The box is only two tiles deep, so bring the
## bookshelf and lamp up behind the desk and keep the sightline to the books and paperwork open.
static func office_box(rb, tile: Vector2i) -> void:
	var c := Vector3(tile.x + 1.0, 0, tile.y + 0.5 - rb.T / 2.0)
	var desk: MeshInstance3D = rb._stand("kk_table_long", c + Vector3(0, 0, -0.84), 0.0)
	var top := desk.position + Vector3.UP * desk.mesh.get_aabb().end.y
	rb._stand("coin_stacks", top + Vector3(-0.41, 0, -0.10), 0.0)
	rb._stand("desk_papers", top + Vector3(0.32, 0, -0.08), -0.14)
	var books: MeshInstance3D = rb._stand("bookcases/01-tall", c + Vector3(-0.45, 0, -1.74), 0.0)
	rb._bookcase_materials(books)
	var lamp: MeshInstance3D = rb._stand("home/floor_lamp_tripod", c + Vector3(0.47, 0, -1.66), 0.0)
	rb._fixtures.append({"at": lamp.position + Vector3(0, 1.13, 0.14), "in": Vector3.BACK})


## A single wooden surround links the office door and the glazed opening on its right.
static func office_trim(rb, tile: Vector2i) -> void:
	var k := VB.Kit.new()
	k.soft = true
	var mid: float = (rb.SILL + rb.WIN_TOP) / 2.0
	var tall: float = rb.WIN_TOP - rb.SILL
	for side: float in [-1.0, 1.0]:
		k.box("color", Vector3(side * 0.935, rb.WIN_TOP / 2.0, 0.13), Vector3(0.11, rb.WIN_TOP, 0.09), WALNUT)
		k.box("color", Vector3(side * 0.935, mid, 0.18), Vector3(0.03, tall, 0.018), BRASS)
		k.box("color", Vector3(-1.50 + side * 0.46, 1.02, 0.137), Vector3(0.035, 2.04, 0.025), BRASS)
		k.box("color", Vector3(side * 0.44, 0.39, 0.135), Vector3(0.79, 0.48, 0.04), WALNUT.lightened(0.14), true)
	k.box("color", Vector3(0, 0.39, 0.105), Vector3(1.78, 0.78, 0.05), WALNUT, true)
	k.box("color", Vector3(0, rb.SILL - 0.045, 0), Vector3(2, 0.095, 0.49), WALNUT, true)
	k.box("color", Vector3(0, rb.SILL - 0.12, 0.14), Vector3(1.89, 0.06, 0.10), BRASS, true)
	k.box("color", Vector3(0, rb.WIN_TOP - 0.26, -0.14), Vector3(1.76, 0.045, 0.05), WALNUT)
	for x in [-0.45, 0.0, 0.45]:
		k.box("color", Vector3(x, rb.WIN_TOP - 0.12, -0.14), Vector3(0.04, 0.24, 0.05), WALNUT)
	k.box("color", Vector3(-0.50, 2.105, 0.14), Vector3(3.12, 0.12, 0.16), WALNUT, true)
	k.box("color", Vector3(-0.50, 2.177, 0.15), Vector3(3.20, 0.045, 0.20), BRASS, true)
	# A gilt nameboard with a pen and inkwell on its left.
	k.box("color", Vector3(-1.50, 2.405, 0.13), Vector3(1.68, 0.48, 0.12), WALNUT, true)
	k.box("color", Vector3(-1.50, 2.405, 0.20), Vector3(1.58, 0.40, 0.05), BRASS, true)
	k.box("color", Vector3(-1.50, 2.405, 0.23), Vector3(1.50, 0.33, 0.03), BURGUNDY, true)
	var ink := Vector3(-2.06, 2.32, 0.26)
	k.box("color", ink, Vector3(0.15, 0.085, 0.04), BRASS, true)
	VB._beam(k, "color", ink, ink + Vector3(0.16, 0.21, 0), 0.022, BRASS)
	k.poly("color", [ink + Vector3(0.048, 0.06, 0), ink + Vector3(0.062, 0.17, 0),
		ink + Vector3(0.19, 0.235, 0), ink + Vector3(0.145, 0.11, 0)], Vector3.BACK, Color("#ffefb5"))
	var trim := MeshInstance3D.new()
	trim.name = "OfficeWindow"
	trim.mesh = k.mesh()
	trim.position = Vector3(tile.x + 1.0, 0, tile.y + 0.5)
	load("res://scripts/gfx/frontier_builder.gd")._words(trim, "ROSA'S OFFICE", Vector3(-1.36, 2.405, 0.26), Color("#ffefb5"), 0.0019)
	rb._attach(tile.x, tile.y, trim)
	rb._lantern(tile.x - 2, tile.y, Vector2i.DOWN)
	rb._add_fixture(tile.x - 2, tile.y, Vector2i.DOWN, 1.75, 0.0)


static func piece(name: String) -> ArrayMesh:
	if not _meshes.has(name):
		var k = VB.Kit.new()
		match name:
			"drink_glass":
				# a short tumbler of something amber (sarsaparilla, says Dusty)
				VB._column(k, "glass", Vector3.ZERO, 0.034, 0.09, 10, Color("#e8f0f2"))
				VB._column(k, "color", Vector3(0, 0.006, 0), 0.028, 0.055, 10, Color("#c97a2a"))
			"lockers":
				_lockers(k)
			"cot":
				_cot(k)
			"can_stack":
				# three tins of beans, two below and one on top
				for c in [Vector3(-0.05, 0, 0), Vector3(0.05, 0, 0), Vector3(0, 0.12, 0)]:
					VB._column(k, "color", c, 0.045, 0.12, 10, Color("#c9ccd4"))
					VB._column(k, "color", c + Vector3(0, 0.025, 0), 0.047, 0.07, 10, Color("#b8323e") if c.y == 0.0 else Color("#3d6fa8"))
			"box_stack":
				# a cardboard box with a lighter tape stripe, and a smaller one on it
				k.box("color", Vector3(0, 0.08, 0), Vector3(0.24, 0.16, 0.2), Color("#b88a55"), true)
				k.box("color", Vector3(0, 0.161, 0), Vector3(0.05, 0.004, 0.2), Color("#e2c48a"))
				k.box("color", Vector3(0.02, 0.21, 0.01), Vector3(0.16, 0.1, 0.14), Color("#a87a48"), true)
		_meshes[name] = k.mesh()
	return _meshes[name]


## A bank of eight painted steel lockers, four tiles long (the "fit" kind stretches it to its run), with vents, handles
## and number cards on their doors.
static func _lockers(k) -> void:
	var body := Color("#5f8794")
	var door := Color("#6d9aa6")
	k.box("color", Vector3(0, 0.06, 0), Vector3(4.0, 0.12, 0.46), Color("#3e4b54"), true)
	k.box("color", Vector3(0, 1.0, 0), Vector3(4.0, 1.76, 0.5), body, true)
	k.box("color", Vector3(0, 1.9, 0.01), Vector3(4.04, 0.05, 0.54), body.darkened(0.15))
	for i in 8:
		var x := -1.75 + 0.5 * i
		k.box("color", Vector3(x, 1.0, 0.255), Vector3(0.44, 1.66, 0.02), door)
		for j in 3:
			k.box("color", Vector3(x, 1.62 - 0.07 * j, 0.268), Vector3(0.26, 0.025, 0.01), Color("#2f3a42"))
		k.box("color", Vector3(x + 0.15, 1.0, 0.275), Vector3(0.05, 0.16, 0.03), Color("#c8ccd6"))
		k.box("color", Vector3(x, 1.34, 0.268), Vector3(0.14, 0.08, 0.01), Color("#f0e5cc"))


## A camp cot one tile wide and two long (along z, its pillow at -z): a stout wooden frame on six legs, a canvas sling,
## a wool blanket over its foot and a pillow.
static func _cot(k) -> void:
	var wood := Color("#7a5434")
	for x in [-0.36, 0.36]:
		k.box("color", Vector3(x, 0.32, 0), Vector3(0.08, 0.08, 1.9), wood, true)
		for z in [-0.88, 0.0, 0.88]:
			k.box("color", Vector3(x, 0.15, z), Vector3(0.08, 0.3, 0.08), wood, true)
	for z in [-0.92, 0.92]:
		k.box("color", Vector3(0, 0.32, z), Vector3(0.8, 0.07, 0.07), wood, true)
	k.box("color", Vector3(0, 0.345, 0), Vector3(0.66, 0.04, 1.8), Color("#8c8a5e"), true)
	k.box("color", Vector3(0, 0.385, 0.38), Vector3(0.72, 0.05, 1.0), Color("#9a3a3a"), true)
	k.box("color", Vector3(0, 0.41, -0.7), Vector3(0.48, 0.1, 0.3), Color("#efe6d4"), true)


## Drinks on some of the concert tables (beside their tiny lamp, towards the chairs at each end), as the room's rng picks.
static func dress_table(rb, pos: Vector3, top_y: float, yaw: float, pieces: Array) -> void:
	var n: int = [0, 1, 1, 2][rb.rng.randi_range(0, 3)]
	var sides := [-1.0, 1.0]
	sides.shuffle()
	for i in n:
		var g := MeshInstance3D.new()
		g.mesh = piece("drink_glass")
		g.position = pos + Basis(Vector3.UP, yaw) * Vector3(float(sides[i]) * rb.rng.randf_range(0.2, 0.26), 0, rb.rng.randf_range(-0.1, 0.12)) + Vector3(0, top_y, 0)
		rb.parent.add_child(g)
		pieces.append(g)


## The storeroom's shelves ("goods": "pantry"): tins and boxes along each shelf. Returns them.
static func pantry_goods(rb, pos: Vector3, yaw: float, bb: AABB, sc: Vector3) -> Array:
	var out := []
	var basis := Basis(Vector3.UP, yaw)
	var width := bb.size.x * sc.x
	for shelf_y in [0.06, 0.36, 0.66]:
		var x := -width / 2.0 + 0.16
		while x < width / 2.0 - 0.14:
			var t := MeshInstance3D.new()
			t.mesh = piece(["can_stack", "box_stack", "can_stack"][rb.rng.randi_range(0, 2)])
			t.position = pos + basis * Vector3(x, bb.size.y * sc.y * shelf_y, 0.0)
			t.rotation.y = yaw + rb.rng.randf_range(-0.2, 0.2)
			rb.parent.add_child(t)
			out.append(t)
			x += rb.rng.randf_range(0.24, 0.3)
	return out


## The stage's gear (the room's "stage_gear"): each {"piece": music_<piece>, "at": [x, y] tile, "off": [x, z] from its
## middle, "yaw" and "tilt" ([about x, about z]) in degrees (tilted pieces lean or lie, the lowest point on the floor),
## "blocks": the tiles it stands on (its own tile if none)}.
static func dress_stage(rb) -> void:
	var room: Dictionary = rb.map.get("room", {})
	if not room.has("stage_gear"):
		return
	if not rb.map.has("scenery_blocks"):
		rb.map["scenery_blocks"] = {}
	for g in room["stage_gear"]:
		var path := "res://assets/props/music_%s.res" % g["piece"]
		if not ResourceLoader.exists(path):
			push_warning("missing stage gear: " + path)
			continue
		var mesh: Mesh = load(path)
		var at := Vector2i(int(g["at"][0]), int(g["at"][1]))
		var tilt: Array = g.get("tilt", [0, 0])
		var basis := Basis(Vector3.UP, deg_to_rad(float(g.get("yaw", 0.0)))) \
			* Basis.from_euler(Vector3(deg_to_rad(float(tilt[0])), 0, deg_to_rad(float(tilt[1]))))
		var low := (Transform3D(basis, Vector3.ZERO) * mesh.get_aabb()).position.y
		var off: Array = g.get("off", [0, 0])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.basis = basis
		mi.position = Vector3(at.x + 0.5 + float(off[0]), rb.dais_at(rb.map, at) - low, at.y + 0.5 + float(off[1]))
		rb.parent.add_child(mi)
		for b in g.get("blocks", [g["at"]]):
			rb.map["scenery_blocks"][Vector2i(int(b[0]), int(b[1]))] = true
