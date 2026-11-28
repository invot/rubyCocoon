extends RefCounted
## The Brimwheel Brothers take over for a broken slot machine near Mesa Trail.
const Desert = preload("res://scripts/world/scaraba_desert.gd")
const Person = preload("res://scripts/gfx/voxel_person.gd")
const Textures = preload("res://scripts/gfx/voxel_textures.gd")
const Items = preload("res://scripts/data/item_db.gd")
const TITLE := "Brimwheel Brothers"
const FEE := 5
const DIAMOND_GOLD := 30
# Each row is the plaque on a fixed side of every box, clockwise from the front.
const SYMBOLS := [
	{"name": "Sun", "glyph": "☀", "color": Color("#f5bb4d"), "facing": Vector2i.DOWN, "prize": "minor_potion"},
	{"name": "Moon", "glyph": "☾", "color": Color("#a3e0e5"), "facing": Vector2i.LEFT, "prize": "spirit_drop"},
	{"name": "Diamond", "glyph": "◆", "color": Color("#f395aa"), "facing": Vector2i.UP, "prize": ""},
	{"name": "Star", "glyph": "★", "color": Color("#b6db8a"), "facing": Vector2i.RIGHT, "prize": "remedy_herb"},
]
const LOOKS := [
	{"model": "tf2", "shirt": "#ce704d", "pants": "#3c4554", "hair": "#493227", "skin": "#d2a579", "shoes": "#603e31"},
	{"model": "tf10", "shirt": "#477e78", "pants": "#494255", "hair": "#292620", "skin": "#b47850", "shoes": "#49392f"},
	{"model": "tf30", "shirt": "#87629b", "pants": "#3b504f", "hair": "#684531", "skin": "#e2b784", "shoes": "#513b36"},
]
const TRIM := ["#b9583e", "#30766a", "#78569b"]
const BRIM_SEGMENTS := 32
const BRIM_NOTCH := TAU * 3.0 / BRIM_SEGMENTS
static var _random := RandomNumberGenerator.new()


static func objects(map: Dictionary) -> Array:
	if not map.get("streamed_desert", false):
		return []
	var out := [{"kind": "story", "id": "desert_coin_draw", "name": TITLE,
		"pos": Desert.COIN_MACHINE, "scene": _machine(), "still": true}]
	for i in Desert.COIN_PERFORMERS.size():
		out.append({"kind": "story", "id": "desert_coin_draw", "name": TITLE,
			"pos": Desert.COIN_PERFORMERS[i], "scene": _performer(i), "still": true,
			"facing": SYMBOLS[i]["facing"], "fixed_facing": true})
	return out


static func talk(world) -> void:
	var camera: Camera3D = world.cam
	var was_free: bool = world.cam_free
	var original := camera.transform
	var focus: CameraAttributesPractical = camera.attributes
	var had_blur := focus.dof_blur_far_enabled
	world.cam_free = true
	focus.dof_blur_far_enabled = false
	var aim: Vector3 = world.tile_pos(Desert.COIN_PERFORMERS[1]) + Vector3(-0.6, 0.7, 0.75)
	var eye := aim + Vector3(1.45, 5.1, 8.8)
	var shot := Transform3D(Basis.looking_at(aim - eye), eye)
	var enter: Tween = world.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	enter.tween_property(camera, "transform", shot, 0.36)
	await enter.finished
	await _play(world)
	focus.dof_blur_far_enabled = had_blur
	world.cam_free = was_free
	if was_free:
		camera.transform = original


static func _play(world) -> void:
	if GameState.gold < FEE:
		await Story.say(["It's %d gold for a spin. Come back when you've got enough." % FEE], TITLE)
		return
	if not await UI.ask("The reels are jammed. Pay %d gold and the brothers spin in their place. If they all face the same way, you win the prize for the matching symbol." % FEE, "", "Play", "Leave"):
		return
	GameState.gold -= FEE
	Sfx.play("buy")
	var result := _roll(_random)
	var last_spin: Tween
	for i in result.size():
		var figure := result[i]
		var performer: Dictionary = world.npcs[Desert.COIN_PERFORMERS[i]]
		var actor: Node3D = performer["node"]
		var body: Node3D = actor.get_node("Body")
		var start := body.rotation.y
		var end := start + TAU * (2 + i) + fposmod(-figure * PI / 2.0 - start, TAU)
		var snap := float(i) * 0.11
		var length := 0.90 + i * 0.28
		last_spin = world.create_tween()
		last_spin.tween_method(_turn.bind(body), start, end, length).set_delay(snap).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		last_spin.tween_callback(_land.bind(performer, SYMBOLS[figure]["facing"]))
	await last_spin.finished
	var figures := "%s, %s, %s." % [SYMBOLS[result[0]]["name"], SYMBOLS[result[1]]["name"], SYMBOLS[result[2]]["name"]]
	if result[0] == result[1] and result[1] == result[2]:
		var prize := _award_prize(result[0])
		Sfx.secret_chime()
		await UI.say([figures + " Three of a kind! You win %s." % prize])
	else:
		await UI.say([figures + " No match this time."])


static func _roll(random: RandomNumberGenerator) -> Array[int]:
	var last := SYMBOLS.size() - 1
	# The second and third brothers each have a one-in-four chance to match the first.
	return [random.randi_range(0, last), random.randi_range(0, last), random.randi_range(0, last)]


static func _turn(angle: float, body: Node3D) -> void:
	body.rotation.y = angle
	body.set_meta("yaw_to", angle)


static func _land(performer: Dictionary, facing: Vector2i) -> void:
	performer["facing"] = facing
	Person.face(performer["node"], facing)
	Sfx.play("tick")


static func _award_prize(figure: int) -> String:
	var item: String = SYMBOLS[figure]["prize"]
	if item.is_empty():
		GameState.gold += DIAMOND_GOLD
		return "%d gold" % DIAMOND_GOLD
	GameState.receive_item(item)
	return "a %s" % Items.item_name(item)


static func _performer(i: int) -> Node3D:
	var actor := Person.build(LOOKS[i])
	var body: Node3D = actor.get_node("Body")
	var straw := _finish("#d3a767")
	var trim := _finish(TRIM[i])
	var skeleton: Skeleton3D = actor.get_meta("skeleton")
	var head := skeleton.find_bone("head")
	var mount := BoneAttachment3D.new()
	mount.bone_idx = head
	skeleton.add_child(mount)
	var hat := Node3D.new()
	hat.name = "Hat"
	mount.add_child(hat)
	# The crown clears the hair at the brim and follows the same bone when the head tips.
	var head_scale := Person.SCALE * Person.HEAD_SCALE
	var head_y := skeleton.get_bone_global_rest(head).origin.y * Person.SCALE
	hat.position.y = (Person.height() - 0.04 - head_y) / head_scale
	hat.scale = Vector3.ONE / head_scale
	hat.rotation.y = [-0.21, 1.23, -0.93][i]
	_mesh(hat, Vector3.ZERO, _notched_brim(), straw)
	_cylinder(hat, Vector3(0, 0.107, 0), 0.179, 0.28, 0.218, straw)
	_cylinder(hat, Vector3(0, 0.041, 0), 0.252, 0.280, 0.066, trim)
	var wood := _finish("#805844", "planks_v")
	var brass := _finish("#d3a163", "brass")
	_box(body, Vector3(0, 0.65, 0.0), Vector3(0.68, 0.33, 0.49), wood)
	var panel := _finish("#233f47")
	for side in SYMBOLS.size():
		var plaque := Node3D.new()
		plaque.name = "Plaque%d" % side
		plaque.rotation.y = side * PI / 2.0
		var wide := side % 2 == 0
		var width := 0.56 if wide else 0.40
		plaque.position = Vector3(0, 0.65, 0) + plaque.basis.z * (0.251 if wide else 0.346)
		body.add_child(plaque)
		_box(plaque, Vector3.ZERO, Vector3(width, 0.28, 0.035), brass)
		_box(plaque, Vector3(0, 0, 0.023), Vector3(width - 0.07, 0.237, 0.025), panel)
		var figure := _label(plaque, Vector3(0, -0.003, 0.045), SYMBOLS[side]["glyph"], 48, 0.005)
		figure.name = "Figure"
		figure.modulate = SYMBOLS[side]["color"]
	for x in [-0.22, 0.22]:
		var strap := _box(body, Vector3(x, 0.93, 0.108), Vector3(0.06, 0.34, 0.035), wood)
		strap.rotation.x = -0.34
	Person.face(actor, SYMBOLS[i]["facing"])
	return actor


static func _notched_brim() -> ArrayMesh:
	var edge := PackedVector3Array()
	for i in BRIM_SEGMENTS:
		var angle := TAU * i / BRIM_SEGMENTS
		var offset := absf(angle_difference(angle, BRIM_NOTCH))
		var radius := 0.48 - 0.17 * (1.0 - smoothstep(0.04, 0.35, offset))
		var curl := 0.105 * smoothstep(1.7, PI, offset)
		edge.append(Vector3(cos(angle) * radius, curl, sin(angle) * radius * 0.94))
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(-1)
	var thickness := Vector3.UP * 0.046
	for i in BRIM_SEGMENTS:
		var a := edge[i]
		var b := edge[(i + 1) % BRIM_SEGMENTS]
		for p in [Vector3.ZERO, a, b, -thickness, b - thickness, a - thickness,
				a - thickness, b - thickness, b, a - thickness, b, a]:
			mesh.add_vertex(p)
	mesh.generate_normals()
	return mesh.commit()


static func _machine() -> Node3D:
	var root := Node3D.new()
	var plum := _finish("#725267", "planks_v")
	var lacquer := _finish("#987589")
	var brass := _finish("#b38a55", "brass")
	var shadow := _finish("#392e36")
	var enamel := _finish("#cfbf99")
	var rust := _finish("#a3684c")
	var profile := PackedVector2Array([
		Vector2(0.07, -0.33), Vector2(1.56, -0.33), Vector2(1.62, -0.27), Vector2(1.62, 0.20),
		Vector2(1.57, 0.26), Vector2(1.27, 0.31), Vector2(1.18, 0.30), Vector2(0.77, 0.46),
		Vector2(0.72, 0.46), Vector2(0.12, 0.39), Vector2(0.07, 0.34),
	])
	_mesh(root, Vector3.ZERO, _cabinet_shell(profile), plum)
	for x in [-0.32, 0.32]:
		_box(root, Vector3(x, 0.06, 0.04), Vector3(0.13, 0.12, 0.68), shadow)
		_box(root, Vector3(x * 1.11, 0.46, 0.367), Vector3(0.042, 0.54, 0.065), lacquer).rotation.x = 0.10
	var crown := _cylinder(root, Vector3(0, 1.60, 0.018), 0.32, 0.32, 0.46, brass)
	crown.rotation.x = PI / 2.0
	var face := _cylinder(root, Vector3(0, 1.60, 0.254), 0.295, 0.295, 0.027, _finish("#c39c60"))
	face.rotation.x = PI / 2.0
	for i in 7:
		var angle := 0.23 + i * 0.44
		var at := Vector3(cos(angle) * 0.24, 1.61 + sin(angle) * 0.24, 0.277)
		_bulb(root, at, 0.033, shadow)
		if i not in [0, 4]:
			var glass: StandardMaterial3D = enamel if i != 5 else rust
			if i in [1, 3, 6]:
				glass = enamel.duplicate()
				glass.emission_enabled = true
				glass.emission = Color("#ffc478")
				glass.emission_energy_multiplier = 0.0
			var light := _bulb(root, at + Vector3(0, 0, 0.019), 0.025, glass)
			light.name = "MarqueeBulb%d" % i
			if glass.emission_enabled:
				light.ready.connect(_animate_bulb.bind(light, glass, i))
	var emblem := _box(root, Vector3(0, 1.725, 0.274), Vector3(0.105, 0.105, 0.024), lacquer)
	emblem.rotation.z = PI / 4.0
	_box(root, Vector3(0, 1.45, 0.27), Vector3(0.69, 0.20, 0.07), lacquer).rotation.x = -0.14
	_box(root, Vector3(0, 1.45, 0.312), Vector3(0.56, 0.128, 0.025), shadow).rotation.x = -0.14
	_box(root, Vector3(0, 1.26, 0.327), Vector3(0.73, 0.108, 0.073), lacquer)
	_box(root, Vector3(0.19, 1.27, 0.369), Vector3(0.20, 0.071, 0.019), brass)
	_box(root, Vector3(0.19, 1.27, 0.381), Vector3(0.133, 0.017, 0.012), shadow)
	_build_reel_window(root, brass, shadow, enamel)
	for i in 3:
		var button := _box(root, Vector3((i - 1) * 0.17, 0.766, 0.459), Vector3(0.113, 0.037, 0.077), [rust, shadow, lacquer][i])
		button.rotation.z = -0.15 if i == 2 else 0.0
	# The service door is missing, leaving a dark opening just above the payout tray.
	var access := Node3D.new()
	root.add_child(access)
	access.position = Vector3(0, 0.442, 0.432)
	access.rotation.x = 0.116
	_box(access, Vector3.ZERO, Vector3(0.54, 0.255, 0.016), shadow)
	for y in [-0.135, 0.135]:
		_box(access, Vector3(0, y, 0.005), Vector3(0.57, 0.028, 0.029), lacquer)
	for x in [-0.275, 0.275]:
		_box(access, Vector3(x, 0, 0.004), Vector3(0.032, 0.253, 0.027), lacquer)
	_box(access, Vector3(-0.17, -0.075, 0.009), Vector3(0.10, 0.065, 0.015), rust)
	_box(root, Vector3(0, 0.208, 0.43), Vector3(0.52, 0.106, 0.18), shadow)
	_box(root, Vector3(0, 0.242, 0.521), Vector3(0.50, 0.061, 0.026), brass)
	# A bent lever and worn fasteners are visible from the same side as the performers.
	var hub := _cylinder(root, Vector3(0.41, 0.92, 0.14), 0.093, 0.103, 0.106, brass)
	hub.rotation.z = PI / 2.0
	_stroke(root, Vector3(0.46, 0.93, 0.14), Vector3(0.52, 1.10, 0.20), 0.034, brass)
	_stroke(root, Vector3(0.52, 1.10, 0.20), Vector3(0.55, 1.06, 0.36), 0.032, brass)
	_bulb(root, Vector3(0.55, 0.044, 0.40), 0.054, rust)
	return root


static func _animate_bulb(root: Node3D, glass: StandardMaterial3D, index: int) -> void:
	var pulse := root.create_tween().set_loops()
	if index == 3:
		# A loose contact gives a weak double flutter, then goes quiet.
		pulse.tween_interval(1.65)
		for strength in [0.48, 0.12, 0.38, 0.0]:
			pulse.tween_property(glass, "emission_energy_multiplier", strength, 0.13)
	else:
		pulse.tween_interval(0.63 if index == 1 else 1.08)
		pulse.tween_property(glass, "emission_energy_multiplier", 1.65, 0.14)
		pulse.tween_interval(0.48)
		pulse.tween_property(glass, "emission_energy_multiplier", 0.0, 0.16)


static func _build_reel_window(root: Node3D, brass: Material, shadow: Material, enamel: Material) -> void:
	var window := Node3D.new()
	root.add_child(window)
	window.position = Vector3(0, 0.985, 0.390)
	window.rotation.x = -0.37
	_box(window, Vector3.ZERO, Vector3(0.673, 0.385, 0.035), shadow)
	for y in [-0.18, 0.18]:
		_box(window, Vector3(0, y, 0.025), Vector3(0.682, 0.039, 0.045), brass)
	for x in [-0.32, 0.32]:
		_box(window, Vector3(x, 0, 0.025), Vector3(0.038, 0.36, 0.045), brass)
	_stroke(window, Vector3(-0.27, 0, 0.026), Vector3(0.28, 0, 0.026), 0.034, brass)
	for i in [0, 2]:
		var reel_at := Vector3((i - 1) * 0.188, 0.005 if i == 0 else -0.022, 0.058)
		var reel := _cylinder(window, reel_at, 0.119, 0.119, 0.13, enamel)
		reel.rotation.z = PI / 2.0 + (0.28 if i == 2 else 0.0)
		var icon := _label(window, reel_at + Vector3(0, 0, 0.123), SYMBOLS[i]["glyph"], 32, 0.0035)
		icon.modulate = Color("#8b624a")
		icon.rotation.z = -0.32 if i == 2 else 0.0
	# The left shard is still in the frame. The rest of the glass is gone.
	var pane := _finish("#a9c9bf")
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.albedo_color.a = 0.33
	var shard := SurfaceTool.new()
	shard.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point in [Vector3(-0.304, 0.165, 0.186), Vector3(-0.304, -0.16, 0.186), Vector3(-0.192, -0.16, 0.186),
			Vector3(-0.304, 0.165, 0.186), Vector3(-0.192, -0.16, 0.186), Vector3(-0.11, 0.047, 0.186),
			Vector3(-0.304, 0.165, 0.186), Vector3(-0.11, 0.047, 0.186), Vector3(-0.067, 0.165, 0.186)]:
		shard.set_normal(Vector3.BACK)
		shard.add_vertex(point)
	pane.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(window, Vector3.ZERO, shard.commit(), pane)
	# A few broad cracks across the left pane still read at the exploration camera's distance.
	var crack := _finish("#e4d6b6")
	var joint := Vector3(-0.11, 0.047, 0.191)
	_stroke(window, Vector3(-0.30, 0.157, 0.191), joint, 0.012, crack)
	_stroke(window, joint, Vector3(-0.19, -0.15, 0.191), 0.010, crack)
	_stroke(window, joint, Vector3(0.016, -0.025, 0.191), 0.008, crack)
	_stroke(window, Vector3(-0.20, 0.10, 0.191), Vector3(-0.19, 0.154, 0.191), 0.008, crack)


static func _cabinet_shell(profile: PackedVector2Array) -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(-1)
	var cap := Geometry2D.triangulate_polygon(profile)
	for i in range(0, cap.size(), 3):
		for corner in [0, 2, 1]:
			var p := profile[cap[i + corner]]
			mesh.add_vertex(Vector3(0.39, p.x, p.y))
		for corner in [0, 1, 2]:
			var p := profile[cap[i + corner]]
			mesh.add_vertex(Vector3(-0.39, p.x, p.y))
	for i in profile.size():
		var a := profile[i]
		var b := profile[(i + 1) % profile.size()]
		var left_a := Vector3(-0.39, a.x, a.y)
		var right_a := Vector3(0.39, a.x, a.y)
		var left_b := Vector3(-0.39, b.x, b.y)
		var right_b := Vector3(0.39, b.x, b.y)
		for p in [left_a, right_a, right_b, left_a, right_b, left_b]:
			mesh.add_vertex(p)
	mesh.generate_normals()
	return mesh.commit()


static func _bulb(root: Node3D, at: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	return _mesh(root, at, mesh, mat)


static func _stroke(root: Node3D, start: Vector3, end: Vector3, width: float, mat: Material) -> void:
	var piece := _box(root, (start + end) * 0.5, Vector3(width, width, start.distance_to(end)), mat)
	piece.basis = Basis.looking_at(end - start)


static func _finish(color: String, texture := "soft") -> StandardMaterial3D:
	var mat: StandardMaterial3D = Textures.material(texture).duplicate()
	mat.albedo_color *= Color(color)
	return mat


static func _box(root: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(root, at, mesh, mat)


static func _cylinder(root: Node3D, at: Vector3, top: float, bottom: float, height: float, mat: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 24
	return _mesh(root, at, mesh, mat)


static func _mesh(root: Node3D, at: Vector3, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var prop := MeshInstance3D.new()
	prop.mesh = mesh
	prop.material_override = mat
	prop.position = at
	root.add_child(prop)
	return prop


static func _label(root: Node3D, at: Vector3, text: String, size: int, pixels: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.font_size = size
	label.pixel_size = pixels
	label.outline_size = 1
	root.add_child(label)
	return label
