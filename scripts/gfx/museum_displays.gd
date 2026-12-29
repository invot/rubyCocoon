extends RefCounted
## The castle museum's own pieces (castle_museum_maps.gd "displays": tile -> {"kind": ...}), built by world.gd on an
## exhibit tile in place of the beast. Kinds: "placard" (a reading stand), "empty" (a bare plinth with a blank
## plate), "statue" ({"look": ...}, a person in stone), "flute" and "orb" ({"colour": ...}).

const VA = preload("res://scripts/gfx/voxel_assets.gd")
const VPer = preload("res://scripts/gfx/voxel_person.gd")

const STONE := Color("#d9c4a0")
const BRASS := Color("#b58a3c")
const CARD := Color("#f4eedc")
const INK := Color("#5a463a")
const WOOD := Color("#c08a50")
## the statue's one stone, shaded by how light the person's own colours are there, so the folds of a robe still show
const STONE_SHADER := """
shader_type spatial;
// (a cool grey, so it stands out from the museum's cream walls)
uniform vec3 dark : source_color = vec3(0.30, 0.30, 0.33);
uniform vec3 pale : source_color = vec3(0.76, 0.76, 0.75);
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
varying vec3 at;
void vertex() {
	at = VERTEX;
}
void fragment() {
	float l = sqrt(clamp(dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722)), 0.0, 1.0));
	// (the stone's grain, laid on from the front)
	float g = texture(grain, (at.xy + at.zz) * 1.6).r - 0.5;
	ALBEDO = mix(dark, pale, l) * (1.0 + g * 0.8);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
"""
## the exhibits' plinth: its height, and how far its face stands from its middle
const PLINTH_H := 0.7
const FACE := 0.37

static var _stone: ShaderMaterial


static func build(spec: Dictionary, center: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "MuseumDisplay"
	root.position = center
	var kind := String(spec.get("kind", "empty"))
	if kind == "placard":
		_stand(root)
		return root
	_plinth(root)
	_plate(root, kind == "empty")
	match kind:
		"statue":
			_statue(root, spec.get("look", {}))
		"flute":
			_flute(root)
		"orb":
			_orb(root, Color(String(spec.get("colour", "#ffffff"))))
	return root


static func _plinth(root: Node3D) -> void:
	var m: Mesh = VA.mesh("stone_pillar")
	if m == null:
		_box(root, Vector3(0, PLINTH_H / 2.0, 0), Vector3(0.72, PLINTH_H, 0.72), STONE)
		return
	var mi := MeshInstance3D.new()
	mi.mesh = m
	var bb := m.get_aabb()
	mi.scale = Vector3(0.72 / maxf(bb.size.x, 0.001), PLINTH_H / maxf(bb.size.y, 0.001), 0.72 / maxf(bb.size.z, 0.001))
	mi.position = -Vector3(bb.get_center().x * mi.scale.x, bb.position.y * mi.scale.y, bb.get_center().z * mi.scale.z)
	root.add_child(mi)


## The brass plate and card on the plinth's front, leaning back a little. A blank one has no writing.
static func _plate(root: Node3D, blank: bool) -> void:
	var plate := Node3D.new()
	plate.position = Vector3(0, 0.42, FACE + 0.02)
	plate.rotation.x = -0.25
	root.add_child(plate)
	_card(plate, 0.46, 0.3, blank)


## A slim reading stand: a foot, a post and a slanted card at a reader's height.
static func _stand(root: Node3D) -> void:
	_box(root, Vector3(0, 0.04, 0), Vector3(0.46, 0.08, 0.36), STONE.darkened(0.25))
	_box(root, Vector3(0, 0.44, 0), Vector3(0.16, 0.74, 0.16), STONE.darkened(0.1))
	var top := Node3D.new()
	top.position = Vector3(0, 0.88, 0.02)
	top.rotation.x = -0.95
	root.add_child(top)
	_card(top, 0.7, 0.46, false)


static func _card(at: Node3D, width: float, height: float, blank: bool) -> void:
	_box(at, Vector3.ZERO, Vector3(width, height, 0.04), BRASS)
	_box(at, Vector3(0, 0, 0.025), Vector3(width - 0.06, height - 0.06, 0.012), CARD)
	if blank:
		return
	for i in 4:
		var long := width - (0.14 if i < 3 else 0.28)
		_box(at, Vector3(-(width - 0.14 - long) / 2.0, height * (0.26 - 0.17 * float(i)), 0.033),
			Vector3(long, height * 0.05, 0.004), INK)


## A person carved in stone, facing the room.
## The statue's stone: broad mottling with a fine speckle over it (the painted textures are too even to read this small)
static func _grain() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_VALUE
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.frequency = 1.0 / 16.0
	var broad := noise.get_seamless_image(128, 128)
	noise.seed = 7
	noise.frequency = 1.0 / 4.0
	var fine := noise.get_seamless_image(128, 128)
	var image := Image.create_empty(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var v := clampf(0.5 + (broad.get_pixel(x, y).r - 0.5) * 0.55 + (fine.get_pixel(x, y).r - 0.5) * 0.65, 0.0, 1.0)
			image.set_pixel(x, y, Color(v, v, v))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _statue(root: Node3D, look: Dictionary) -> void:
	var person: Node3D = VPer.build(look)
	VPer.face(person, Vector2i(0, 1))
	person.position.y = PLINTH_H
	person.scale *= 1.15
	if _stone == null:
		var shader := Shader.new()
		shader.code = STONE_SHADER
		_stone = ShaderMaterial.new()
		_stone.shader = shader
		_stone.set_shader_parameter("grain", _grain())
	for part in person.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).material_override = _stone
	root.add_child(person)


## Bryn's carved flute, lying on two pegs over a teal cloth.
static func _flute(root: Node3D) -> void:
	_box(root, Vector3(0, PLINTH_H + 0.02, 0), Vector3(0.84, 0.04, 0.34), Color("#2f6f78"))
	for side in [-1, 1]:
		_box(root, Vector3(0.28 * side, PLINTH_H + 0.11, 0), Vector3(0.07, 0.14, 0.14), STONE.darkened(0.3))
	var flute := Node3D.new()
	flute.position = Vector3(0, PLINTH_H + 0.25, 0)
	flute.rotation = Vector3(0, 0, 0.1)
	root.add_child(flute)
	_rod(flute, Vector3.ZERO, 0.055, 0.92, WOOD)
	for x in [-0.44, -0.2, 0.42]:
		_rod(flute, Vector3(x, 0, 0), 0.066, 0.045, BRASS)
	for i in 6:
		_box(flute, Vector3(-0.08 + 0.08 * float(i), 0.035, 0.042), Vector3(0.03, 0.03, 0.02), INK)


## A lit stone of one element in a brass cup.
static func _orb(root: Node3D, colour: Color) -> void:
	_rod_up(root, Vector3(0, PLINTH_H + 0.06, 0), 0.13, 0.12, BRASS)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.emission_enabled = true
	mat.emission = colour
	mat.emission_energy_multiplier = 0.55
	var ball := SphereMesh.new()
	ball.radius = 0.19
	ball.height = 0.38
	ball.radial_segments = 16
	ball.rings = 8
	var mi := MeshInstance3D.new()
	mi.mesh = ball
	mi.material_override = mat
	mi.position = Vector3(0, PLINTH_H + 0.27, 0)
	root.add_child(mi)


static func _mat(colour: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 0.9
	return mat


static func _box(at: Node3D, pos: Vector3, size: Vector3, colour: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_put(at, mesh, pos, colour)


## A round rod lying along x.
static func _rod(at: Node3D, pos: Vector3, radius: float, length: float, colour: Color) -> void:
	_rod_up(at, pos, radius, length, colour).rotation.z = PI / 2.0


static func _rod_up(at: Node3D, pos: Vector3, radius: float, length: float, colour: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 12
	mesh.rings = 1
	return _put(at, mesh, pos, colour)


static func _put(at: Node3D, mesh: Mesh, pos: Vector3, colour: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(colour)
	mi.position = pos
	at.add_child(mi)
	return mi
