extends RefCounted
## The Temple of Tides sanctuary's spring basin and Torrent lesson effects.

const RoomBuilder = preload("res://scripts/gfx/room_builder.gd")
const STONE := Color("#8ea7ae")
const COPING := Color("#c2d5d3")
const INLAY := Color("#377b83")
const BRONZE := Color("#ba9a61")
const POOL_Y := -0.20
const ARC_STEPS := 24
const ARC_SIDES := 8
const DROPS_PER_JET := 4


static func build(world: Node3D, room: Dictionary, water: ShaderMaterial) -> void:
	var basin: Rect2i = room["fountain_rect"]
	var low := Vector2(basin.position)
	var high := Vector2(basin.end)
	var mid := (low + high) * 0.5
	var root := Node3D.new()
	root.name = "SanctuaryFountain"
	world.add_child(root)
	_box(root, Vector3(mid.x, -0.60, mid.y), Vector3(basin.size.x, 0.24, basin.size.y), INLAY.darkened(0.5))
	_pool(root, Vector3(mid.x, POOL_Y, mid.y), Vector2(basin.size), water)
	_rim(root, Vector2(low.x, low.y), Vector2(high.x, low.y))
	_rim(root, Vector2(low.x, high.y), Vector2(high.x, high.y))
	_rim(root, Vector2(high.x, low.y), Vector2(high.x, high.y))
	_rim(root, Vector2(low.x, low.y), Vector2(low.x, high.y))
	for corner in [low, Vector2(high.x, low.y), high, Vector2(low.x, high.y)]:
		_box(root, Vector3(corner.x, 0.15, corner.y), Vector3(0.50, 0.18, 0.50), COPING)
		_box(root, Vector3(corner.x, 0.251, corner.y), Vector3(0.25, 0.022, 0.25), INLAY).rotation.y = PI * 0.25

	# A floor-level bronze mouth and a ring of smaller outlets stay visible between casts.
	var nozzle := Vector3(mid.x, -0.14, mid.y)
	_disc(root, nozzle + Vector3.DOWN * 0.12, 0.96, 0.22, RoomBuilder.plain_material(INLAY))
	_disc(root, nozzle, 0.68, 0.12, RoomBuilder.plain_material(BRONZE))
	_disc(root, nozzle + Vector3.UP * 0.10, 0.32, 0.12, RoomBuilder.plain_material(BRONZE.lightened(0.23)))
	var opening := RoomBuilder.plain_material(INLAY.darkened(0.55))
	_disc(root, nozzle + Vector3.UP * 0.165, 0.21, 0.025, opening)
	for i in 10:
		var angle := TAU * i / 10.0
		_disc(root, nozzle + Vector3(cos(angle) * 0.51, 0.065, sin(angle) * 0.51), 0.061, 0.027, opening)


static func lesson_water(world: Node3D, map: Dictionary) -> Dictionary:
	var room: Dictionary = map["room"]
	var basin: Rect2i = room["fountain_rect"]
	var centre := Vector2(basin.get_center())
	var root := Node3D.new()
	root.name = "TorrentWater"
	root.position = Vector3(centre.x, POOL_Y, centre.y)
	world.add_child(root)

	var jets := Node3D.new()
	root.add_child(jets)
	var water := _water_material(Color("#58c5e6"), 0.88)
	var crest := _water_material(Color("#a4edf2"), 0.93)
	var streams: Array[Vector3] = []
	for ring in 2:
		var count := 10 if ring == 0 else 5
		for i in count:
			var angle := TAU * (i + ring * 0.33) / count
			var stretch := 1.0 if ring == 0 else 0.54
			var profile := Vector3(cos(angle) * 2.55 * stretch, 2.35 if ring == 0 else 4.05, sin(angle) * 1.56 * stretch)
			streams.append(profile)
			_mesh(jets, _jet_mesh(profile, 0.09 if ring == 0 else 0.145), water if ring == 0 else crest)

	var drop_mesh := SphereMesh.new()
	drop_mesh.radius = 0.035
	drop_mesh.height = 0.11
	drop_mesh.radial_segments = 6
	drop_mesh.rings = 3
	var drops := MultiMesh.new()
	drops.transform_format = MultiMesh.TRANSFORM_3D
	drops.mesh = drop_mesh
	drops.instance_count = streams.size() * DROPS_PER_JET
	var spray := MultiMeshInstance3D.new()
	spray.multimesh = drops
	spray.material_override = crest
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jets.add_child(spray)

	var foam := Node3D.new()
	root.add_child(foam)
	var ripple := TorusMesh.new()
	ripple.inner_radius = 0.30
	ripple.outer_radius = 0.37
	ripple.rings = 24
	ripple.ring_segments = 6
	var white := _water_material(Color("#bbf4f4"), 0.55)
	for profile in streams:
		var ring := _mesh(foam, ripple, white)
		ring.position = Vector3(profile.x, 0.021, profile.z)
		ring.scale.y = 0.34

	var effect := {"root": root, "jets": jets, "streams": streams, "drops": drops, "foam": foam, "time": 0.0}
	pour(effect, 0.0, 0.0)
	return effect


static func pour(effect: Dictionary, amount: float, delta: float) -> void:
	var height := smoothstep(0.0, 0.65, amount)
	effect["time"] += delta
	var t: float = effect["time"]
	var jets: Node3D = effect["jets"]
	jets.visible = height > 0.015
	jets.scale.y = maxf(0.015, height)
	if jets.visible:
		var streams: Array[Vector3] = effect["streams"]
		var drops: MultiMesh = effect["drops"]
		for i in streams.size():
			var jet: MeshInstance3D = jets.get_child(i)
			var pulse := 1.0 + 0.035 * sin(t * 6.4 + i * 1.8)
			jet.scale.y = pulse
			for d in DROPS_PER_JET:
				var phase := fposmod(t * 1.22 + i * 0.39 + d * 0.23, 1.0)
				var p := _arc_point(streams[i], phase)
				p.y = p.y * pulse + 0.11 * sin(PI * phase)
				p += Vector3(0.15 * sin(i + d), 0.0, 0.14 * cos(i * 2 + d)) * phase
				drops.set_instance_transform(i * DROPS_PER_JET + d, Transform3D(Basis.IDENTITY, p))

	var foam: Node3D = effect["foam"]
	foam.visible = amount > 0.33
	if foam.visible:
		for ring in foam.get_children():
			var ripple_size := 0.65 + 0.62 * fposmod(t * 2.2 + ring.get_index() * 0.41, 1.0)
			ring.scale.x = ripple_size
			ring.scale.z = ripple_size


static func _arc_point(profile: Vector3, t: float) -> Vector3:
	var radial := lerpf(0.18, 1.0, t)
	return Vector3(profile.x * radial, 0.25 * (1.0 - t) + profile.y * pow(sin(PI * t), 0.82), profile.z * radial)


static func _jet_mesh(profile: Vector3, width: float) -> ArrayMesh:
	var radial := Vector3(profile.x, 0.0, profile.z).normalized()
	var side := radial.cross(Vector3.UP)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in ARC_STEPS + 1:
		var t := float(s) / ARC_STEPS
		var centre := _arc_point(profile, t)
		var tangent := (_arc_point(profile, minf(1.0, t + 0.01)) - _arc_point(profile, maxf(0.0, t - 0.01))).normalized()
		var up := side.cross(tangent)
		var radius := width * lerpf(1.0, 0.37, t)
		for k in ARC_SIDES:
			var angle := TAU * k / ARC_SIDES
			var normal := side * cos(angle) + up * sin(angle)
			surface.set_normal(normal)
			surface.add_vertex(centre + normal * radius)
	for s in ARC_STEPS:
		for k in ARC_SIDES:
			var a := s * ARC_SIDES + k
			var b := s * ARC_SIDES + (k + 1) % ARC_SIDES
			for index in [a, b, b + ARC_SIDES, a, b + ARC_SIDES, a + ARC_SIDES]:
				surface.add_index(index)
	return surface.commit()


static func _water_material(tint: Color, alpha: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(tint, alpha)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.22
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = 0.4
	return material


static func _rim(root: Node3D, start: Vector2, end: Vector2) -> void:
	var mid := (start + end) * 0.5
	var span := (end - start).abs()
	var horizontal := span.x > span.y
	for course in [[-0.22, 0.60, 0.23, STONE], [0.085, 0.07, 0.31, INLAY], [0.16, 0.11, 0.38, COPING]]:
		var width: float = course[2]
		var size := Vector3(span.x + width, course[1], width) if horizontal else Vector3(width, course[1], span.y + width)
		_box(root, Vector3(mid.x, course[0], mid.y), size, course[3])


static func _pool(root: Node3D, at: Vector3, size: Vector2, material: ShaderMaterial) -> void:
	var plane := PlaneMesh.new()
	plane.size = size
	_mesh(root, plane, material).position = at


static func _disc(root: Node3D, at: Vector3, radius: float, height: float, material: Material) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius * 1.06
	cylinder.height = height
	cylinder.radial_segments = 20
	var disc := _mesh(root, cylinder, material)
	disc.position = at
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


static func _box(root: Node3D, at: Vector3, size: Vector3, colour: Color) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var stone := _mesh(root, box, RoomBuilder.plain_material(colour))
	stone.position = at
	stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return stone


static func _mesh(root: Node3D, shape: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = shape
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(instance)
	return instance
