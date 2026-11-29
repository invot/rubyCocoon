extends Node3D
## Stage T8 of the look-pass pipeline (docs/visual_overhaul/look-pass.md): the small moving things that keep a
## painted town from reading as a still. Dust drifting in the light, chimney smoke over the houses and, where the map
## asks for them, fireflies. Everything here is decoration: none of it is baked, and a map without an "ambient" entry in
## its data keeps exactly the town it had.
##
## Counts follow the Graphics preset and the renderer (Compatibility and Mobile draw fewer, or none at all). The nodes
## are built before World._warm_shaders so their billboard material is compiled behind the arrival screen.

var world
var _motes: CPUParticles3D
var _fireflies: CPUParticles3D
var _puffs: Texture2D


func build(w, cfg: Dictionary) -> void:
	world = w
	_puffs = _soft_dot()
	var quality := String(Prefs.graphics_quality)
	var renderer := RenderingServer.get_current_rendering_method()
	var density := 1.0
	if renderer in ["gl_compatibility", "mobile"]:
		density = 0.55
	if quality == "min":
		density *= 0.35
	elif quality == "mid":
		density *= 0.7
	_build_motes(float(cfg.get("dust", 0.0)) * density)
	_build_smoke(int(round(float(cfg.get("smoke", 0)) * density)))
	if quality != "min" and renderer == "forward_plus":
		_build_fireflies(float(cfg.get("fireflies", 0.0)) * density)


func _process(_delta: float) -> void:
	if _motes != null and world != null and is_instance_valid(world.cam):
		# (the emitter follows the camera; its motes stay where they were born)
		_motes.global_position = world.cam.global_position + world.cam.global_transform.basis * Vector3(0, 0.8, -6.0)


## Sunlit dust: a slow, sparse drift of warm specks around the camera. The emitter rides the camera so the same few
## dozen motes are always somewhere in the shot, and the particles themselves are left in the world to float away.
func _build_motes(weight: float) -> void:
	var amount := int(clampf(weight * 90.0, 0.0, 160.0))
	if amount <= 0:
		return
	var p := CPUParticles3D.new()
	p.name = "DustMotes"
	p.amount = amount
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(10.0, 3.4, 8.0)
	p.direction = Vector3(0.25, 0.12, 0.08)
	p.spread = 38.0
	p.gravity = Vector3(0.0, 0.015, 0.0)
	p.initial_velocity_min = 0.06
	p.initial_velocity_max = 0.22
	p.scale_amount_min = 0.025
	p.scale_amount_max = 0.075
	p.angle_min = 0.0
	p.angle_max = 360.0
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _puffs
	mat.disable_fog = true
	mesh.material = mat
	p.mesh = mesh
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.94, 0.78, 0.0))
	ramp.add_point(0.25, Color(1.0, 0.94, 0.78, 0.42))
	ramp.add_point(0.7, Color(1.0, 0.9, 0.7, 0.3))
	ramp.set_color(ramp.get_point_count() - 1, Color(1.0, 0.9, 0.7, 0.0))
	p.color_ramp = ramp
	add_child(p)
	_motes = p
	_warm_mesh(mesh)


## Chimney smoke over the larger houses: soft warm-grey puffs that swell, lean with the wind and fade. Picking the
## buildings here (rather than every roof) keeps the skyline readable: the tallest homes and shops, one plume each.
## Placed from the map's own building rects and heights, not from built nodes: the scenery (and this) is built before
## the arrival view loads most buildings.
func _build_smoke(count: int) -> void:
	if count <= 0 or world == null or world.map.is_empty():
		return
	var candidates := []
	for b: Dictionary in world.map.get("buildings", []):
		if String(b.get("shop", "")) == "decor" or String(b.get("interior", "")) == "" or b.get("over_water", false):
			continue
		var w := float(b.get("w", 3))
		var d := float(b.get("h", 3))
		var hgt := float(b.get("cove_max_height", b.get("height", 4.2)))
		candidates.append([w * d, w, d, hgt, b])
	candidates.sort_custom(func(a, b): return a[0] > b[0])
	var picked := 0
	for c in candidates:
		if picked >= count:
			break
		var b: Dictionary = c[4]
		var w: float = c[1]
		var d: float = c[2]
		var base: Vector3 = world.tile_pos(Vector2i(int(b.get("x", 0)) + int(w) / 2, int(b.get("y", 0)) + int(d) / 2))
		# near a ridge end, where the builders put their chimneys
		var at: Vector3 = base + Vector3(-w * 0.22, float(c[3]) + 0.35, -d * 0.08)
		_plume(at, 1.0 + float(c[3]) * 0.06)
		picked += 1


func _plume(at: Vector3, size: float) -> void:
	var p := CPUParticles3D.new()
	p.name = "ChimneySmoke"
	p.amount = 16
	p.lifetime = 5.2
	p.preprocess = 5.2
	p.local_coords = false
	p.position = at
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.12
	p.direction = Vector3(0.35, 1.0, 0.12)
	p.spread = 9.0
	p.gravity = Vector3(0.09, 0.12, 0.02)
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 0.62
	p.damping_min = 0.02
	p.damping_max = 0.05
	p.scale_amount_min = 0.5 * size
	p.scale_amount_max = 0.8 * size
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(1.0, 2.4))
	p.scale_amount_curve = grow
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _puffs
	mesh.material = mat
	p.mesh = mesh
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.78, 0.74, 0.68, 0.0))
	ramp.add_point(0.12, Color(0.82, 0.79, 0.74, 0.32))
	ramp.add_point(0.62, Color(0.75, 0.73, 0.7, 0.2))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.72, 0.7, 0.68, 0.0))
	p.color_ramp = ramp
	add_child(p)
	_warm_mesh(mesh)


## Fireflies over the lawns at the map's edge, where the woods are: a few slow gold points, only on Max/Forward+.
func _build_fireflies(weight: float) -> void:
	var amount := int(clampf(weight * 14.0, 0.0, 40.0))
	if amount <= 0 or world == null or world.map.is_empty():
		return
	var p := CPUParticles3D.new()
	p.name = "Fireflies"
	p.amount = amount
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var w := float(world.map.get("w", 30))
	var h := float(world.map.get("h", 30))
	p.emission_box_extents = Vector3(w * 0.36, 1.2, h * 0.36)
	p.position = Vector3(w * 0.5, 1.1, h * 0.5)
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.08
	p.initial_velocity_max = 0.3
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.13
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _puffs
	mat.disable_fog = true
	mesh.material = mat
	p.mesh = mesh
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.78, 1.0, 0.42, 0.0))
	ramp.add_point(0.35, Color(0.86, 1.0, 0.45, 0.55))
	ramp.add_point(0.65, Color(0.86, 1.0, 0.45, 0.5))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.78, 1.0, 0.42, 0.0))
	p.color_ramp = ramp
	add_child(p)
	_fireflies = p
	_warm_mesh(mesh)


## A tiny instance of the billboard mesh for World._warm_shaders to compile behind the arrival screen. (CPUParticles3D
## is not a MeshInstance3D, so the warm-up scan would otherwise miss the sprite shader it draws with.)
func _warm_mesh(mesh: Mesh) -> void:
	var speck := MeshInstance3D.new()
	speck.name = "AmbientWarm"
	speck.mesh = mesh
	speck.scale = Vector3.ONE * 0.0005
	speck.position = Vector3(0, -100.0, 0)
	speck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(speck)


## Soft round billboard texture: white in the middle, fading to nothing at the rim.
static func _soft_dot() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 48
	t.height = 48
	return t
