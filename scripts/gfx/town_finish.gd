extends RefCounted
## The finish the towns share after Cocoon Cove's: tiling colour and normal maps (assets/exteriors/cove_detail) over
## the procedural building kit's surfaces, textured wall paint and painted shop boards.

const Details = preload("res://scripts/gfx/cove_details.gd")
const HouseBuilder = preload("res://scripts/gfx/house_builder.gd")
const Stucco = preload("res://scripts/gfx/cove_stucco.gdshader")
## kit surface: the detail material it takes (cove_details.gd SURFACES)
const KIT := {"planks": "detail_wood", "stone": "detail_stone", "brick": "detail_brick",
	"wood_beam": "detail_wood", "wood_beam_v": "detail_wood"}

static var _kit := {}
static var _walls := {}
static var _boards := {}


## Texture a kit's flat surfaces; their vertex colours still paint them.
static func dress(kit) -> void:
	for surface in KIT:
		if not _kit.has(surface):
			var mat := Details.material(KIT[surface]).duplicate() as ShaderMaterial
			mat.set_shader_parameter("linearize", 1.0)
			_kit[surface] = mat
		kit.material_overrides[surface] = _kit[surface]
	kit.material_overrides["tin"] = _tin()


## Corrugated sheets, painted by the kit's vertex colours: clean ribs without the dock tin's rust streaks.
static func _tin() -> ShaderMaterial:
	if not _kit.has("tin"):
		var mat := Details.material("detail_wood").duplicate() as ShaderMaterial
		mat.set_shader_parameter("albedo_tex", load(Details.TEX + "tin_plain.png"))
		mat.set_shader_parameter("normal_tex", load(Details.TEX + "tin_plain_n.png"))
		mat.set_shader_parameter("uv_scale", 0.65)
		mat.set_shader_parameter("bump", 1.0)
		mat.set_shader_parameter("linearize", 1.0)
		_kit["tin"] = mat
	return _kit["tin"]


## Clean sawn timber in `colour`, for posts, rails and trim.
static func timber(colour: Color) -> ShaderMaterial:
	var key := "timber:" + colour.to_html()
	if not _kit.has(key):
		var mat := Details.material("detail_wood").duplicate() as ShaderMaterial
		mat.set_shader_parameter("tint", colour)
		_kit[key] = mat
	return _kit[key]


## The house builder's wall materials, smooth: the pixel textures of voxel_textures.gd swapped for soft painted maps.
## Plaster stays flat paint. kind: [texture, repeats per unit]
const HOUSE_WALLS := {"brick": ["brick", 0.9], "stone": ["ashlar", 0.6], "stone_dark": ["ashlar", 0.6],
	"planks": ["siding", 0.68], "planks_v": ["wood", 0.8], "wood_dark": ["wood", 0.8], "timber": ["wood", 0.8],
	"bamboo": ["wood", 1.1], "tin": ["tin", 0.8], "plaster": ["", 1.0], "adobe": ["", 1.0]}


static func house_wall(kind: String, colour: Color) -> Material:
	if not HOUSE_WALLS.has(kind):
		return HouseBuilder.wall_material(kind, colour)
	var key := "house:" + kind + colour.to_html()
	if not _walls.has(key):
		var map: String = HOUSE_WALLS[kind][0]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = colour
		mat.roughness = 0.92
		if map != "":
			mat.albedo_texture = load(Details.TEX + map + ".png")
			mat.normal_enabled = true
			mat.normal_texture = load(Details.TEX + map + "_n.png")
			mat.normal_scale = 0.6
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_triplanar_sharpness = 8.0
			mat.uv1_scale = Vector3.ONE * float(HOUSE_WALLS[kind][1])
		_walls[key] = mat
	return _walls[key]


## Shingles in `colour` for a kit roof surface.
static func shingles(colour: Color) -> ShaderMaterial:
	var key := "roof:" + colour.to_html()
	if not _kit.has(key):
		var mat := Details.roof_material("coral").duplicate() as ShaderMaterial
		mat.set_shader_parameter("clay", colour)
		_kit[key] = mat
	return _kit[key]


## Painted walls: "brick" courses, or soft stucco for "plaster".
static func wall(kind: String, colour: Color) -> ShaderMaterial:
	var key := kind + colour.to_html()
	if not _walls.has(key):
		var mat := ShaderMaterial.new()
		mat.resource_name = "Town wall: " + kind
		mat.shader = Stucco
		mat.set_shader_parameter("paint", colour)
		# stucco keeps the shader's own soft trowel sweeps: a grain over it reads as grit
		if kind == "boards":
			mat.set_shader_parameter("albedo_tex", load(Details.TEX + "siding.png"))
			mat.set_shader_parameter("normal_tex", load(Details.TEX + "siding_n.png"))
			mat.set_shader_parameter("uv_scale", 0.68)
			mat.set_shader_parameter("relief_depth", 0.6)
		if kind == "brick":
			mat.set_shader_parameter("albedo_tex", load(Details.TEX + "brick.png"))
			mat.set_shader_parameter("normal_tex", load(Details.TEX + "brick_n.png"))
			mat.set_shader_parameter("uv_scale", 1.3)
			mat.set_shader_parameter("relief_depth", 0.7)
		_walls[key] = mat
	return _walls[key]


## The picture is painted over the same timber as the exposed edge. Transparent
## plank seams in the artwork reveal the board underneath.
static func paint(mesh: ArrayMesh, texture: Texture2D, size: Vector2, z: float) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	quad.center_offset.z = z
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = texture
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.roughness = 0.85
	mat.detail_enabled = true
	mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	mat.detail_albedo = load(Details.TEX + "wood.png")
	# Sample along a single plank. The artwork already defines the horizontal seams.
	mat.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	var arrays := quad.get_mesh_arrays()
	var grain := PackedVector2Array()
	for uv in arrays[Mesh.ARRAY_TEX_UV]:
		grain.append(Vector2(0.015 + uv.y * 0.095, uv.x))
	arrays[Mesh.ARRAY_TEX_UV2] = grain
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)


const GOLD := Color("#f6bf50")
const HONEY := Color("#bb6d25")
const IVORY := Color("#fff0b1")


## Raised four-point stars echo the stars painted either side of the trade symbol.
static func _star(k, at: Vector3, r: float) -> void:
	var tip := at + Vector3.BACK * r * 0.42
	for i in 8:
		var a := Vector2.from_angle(i * PI / 4.0) * (r if i % 2 == 0 else r * 0.4)
		var b := Vector2.from_angle((i + 1) * PI / 4.0) * (r * 0.4 if i % 2 == 0 else r)
		var p := at + Vector3(a.x, a.y, 0)
		var q := at + Vector3(b.x, b.y, 0)
		k.poly("planks", [tip, p, q], (p - tip).cross(q - tip), IVORY if i in [1, 2] else GOLD)


## A rolled timber lip, brass corner pins and tapered gold flourishes.
## Lettered boards leave the central panel clear for their longer names.
static func frame(k, face: Vector3, size: Vector2, stars := false) -> void:
	var half := size * 0.5
	for side in [-1.0, 1.0]:
		var lip := face + Vector3(0, side * (half.y - 0.024), 0)
		k.box("planks", lip, Vector3(size.x - 0.11, 0.048, 0.065), Color("#86451f"), true)
		k.box("planks", lip + Vector3(0, -side * 0.016, 0.03), Vector3(size.x - 0.18, 0.017, 0.014), GOLD, true)
		for end in [-1.0, 1.0]:
			var pin := face + Vector3(end * (half.x - 0.085), side * (half.y - 0.085), 0.004)
			k.blob("planks", pin, Vector3(0.052, 0.052, 0.024), HONEY, 8, 3)
			k.blob("planks", pin + Vector3.BACK * 0.02, Vector3(0.031, 0.031, 0.023), IVORY, 8, 3)
		if stars:
			var c := face + Vector3(side * 0.52, 0, 0.005)
			_star(k, c, 0.102)
			for sy in [-1.0, 1.0]:
				var root := c + Vector3(0, sy * 0.128, 0)
				k.poly("planks", [root, root + Vector3(0, sy * 0.038, 0),
					root + Vector3(-side * 0.2, sy * 0.023, 0)], Vector3.BACK, GOLD)
				k.poly("planks", [root, root + Vector3(0, sy * 0.038, 0),
					root + Vector3(side * 0.105, sy * 0.023, 0)], Vector3.BACK, GOLD)


## Keep the old mounting plane inside the timber so both wall and hanging mounts connect.
static func board(shop: String, size: Vector2) -> MeshInstance3D:
	var path := Details.TEX + "sign_%s.png" % shop
	if not ResourceLoader.exists(path):
		return null
	if not _boards.has(shop):
		var kit = load("res://scripts/gfx/voxel_buildings.gd").Kit.new()
		kit.soft = true
		kit.box("planks", Vector3(0, 0, -0.01), Vector3(size.x, size.y, 0.16), Color("#a56839"), true)
		frame(kit, Vector3(0, 0, 0.073), size, true)
		var mesh: ArrayMesh = kit.mesh()
		paint(mesh, load(path), size, 0.073)
		_boards[shop] = mesh
	var sign_board := MeshInstance3D.new()
	sign_board.mesh = _boards[shop]
	return sign_board
