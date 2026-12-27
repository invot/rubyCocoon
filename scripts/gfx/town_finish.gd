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


## Corrugated sheets, painted by the kit's vertex colours.
static func _tin() -> ShaderMaterial:
	if not _kit.has("tin"):
		var mat := Details.material("detail_wood").duplicate() as ShaderMaterial
		# the ribs only: the tin texture's own rust over a dark paint reads as grime
		mat.set_shader_parameter("albedo_tex", null)
		mat.set_shader_parameter("normal_tex", load(Details.TEX + "tin_n.png"))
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


## The shop's painted board, one size in every town (voxel_buildings.gd SIGN_SIZE), or null where none is painted.
static func board(shop: String, size: Vector2) -> MeshInstance3D:
	var path := Details.TEX + "sign_%s.png" % shop
	if not ResourceLoader.exists(path):
		return null
	if not _boards.has(shop):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load(path)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.roughness = 0.85
		var quad := QuadMesh.new()
		quad.size = size
		quad.material = mat
		_boards[shop] = quad
	var face := MeshInstance3D.new()
	face.mesh = _boards[shop]
	return face
