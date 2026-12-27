extends "res://scripts/battle/battle_base.gd"
## Part of battle.gd: the arena, the rings and the guests.



# ================================================================ stage
func _xf(pos: Vector3, rot_y := 0.0, s := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rot_y).scaled(Vector3(s, s, s)), pos)


func _multimesh(mesh: Mesh, xforms: Array, mat: Material = null) -> void:
	if xforms.is_empty() or mesh == null:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	# Perimeter scenery is batched and receives light without adding shadow-map work.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if mat:
		mi.material_override = mat
	add_child(mi)
	if scenery_visibility != null:
		scenery_visibility.register(mi, xforms)


func _build_stage() -> void:
	var arena: bool = cfg.get("arena", false)
	var dark: bool = indoor and not arena
	var env := Environment.new()
	if dark:
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("#0d0a12")
	else:
		var sky := Sky.new()
		var sm := ProceduralSkyMaterial.new()
		sm.sky_top_color = Color(biome["sky_top"])
		sm.sky_horizon_color = Color(biome["sky_hz"])
		sm.ground_horizon_color = Color(biome["sky_hz"])
		sm.ground_bottom_color = Color(biome["ground"]).darkened(0.5)
		sky.sky_material = sm
		env.background_mode = Environment.BG_SKY
		env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = OutdoorLight.ambient_color(biome, 0.4) if not dark else Color("#a898c8")
	env.ambient_light_energy = OutdoorLight.ambient_energy(biome) + 0.1 if not dark else 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 2.2
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_hdr_threshold = 0.9
	if not dark:
		OutdoorLight.grade(env)
	env.ssao_enabled = RenderingServer.get_current_rendering_method() != "mobile"
	env.ssao_intensity = 1.5
	env.fog_enabled = not dark
	env.fog_light_color = Color(biome["sky_hz"])
	env.fog_density = float(biome.get("fog", 0.004))
	env.fog_sky_affect = 0.0
	if dark:
		env.adjustment_enabled = true
		env.adjustment_saturation = 1.15
		env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	stage_env = env
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(biome["sun"]) if not dark else Color("#d8c8ff")
	sun.light_energy = OutdoorLight.sun_energy(biome) if not dark else 0.5
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 30.0
	sun.rotation_degrees = Vector3(-50, 30, 0)
	if not dark:
		OutdoorLight.aim(sun)
	stage_rim = StageLighting.apply(env, sun, biome, dark)
	add_child(stage_rim)
	add_child(sun)
	stage_sun = sun
	_stage_light = [env.ambient_light_energy, sun.light_energy, stage_rim.light_energy]

	var rng := RandomNumberGenerator.new()
	rng.seed = int(cfg.get("seed", randi()))
	var sandy: bool = biome["id"] in ["desert", "mesa", "western"]
	# a beast you've reeled in: you on a plank dock, the beach behind you, the beast out on the water
	var fishing: bool = cfg.get("fishing", false)
	var look := "grass"
	if fishing:
		look = "beach"
	elif arena:
		look = "arena"
	elif dark:
		look = "dark"
	elif sandy:
		look = "sand"
	var ground := MeshInstance3D.new()
	ground.mesh = StageLighting.floor_mesh(Vector2(80, 80))
	ground.material_override = StageLighting.ground_material(biome, look)
	ground.position = Vector3(0, 0, 1.5) if not fishing else Vector3(0, -0.6, -10)
	add_child(ground)
	if not dark:
		surround = Backdrop.build(biome, ground.material_override)
		add_child(surround)
	_build_ring("ally")
	if not wild:
		_build_ring("foe")
	# a low cobbled mound under the wild beasts (not out on the water)
	for center in ([] if not wild or fishing else [FOE_CENTER + _toward("foe") * 0.9]):
		var k := VBld.Kit.new()
		var col := Color(biome["path"] if not arena else biome["plaza"]) if not dark else Color("#5a5664")
		var tex := "cobble" if not dark else "stone_dark"
		var n := 14
		var top := []
		var foot := []
		for i in n:
			var a := TAU * i / n
			var wob := 1.0 + rng.randf_range(-0.05, 0.05)
			top.append(Vector3(cos(a) * 3.4 * wob, 0.14, sin(a) * 2.0 * wob))
			foot.append(Vector3(cos(a) * 3.8 * wob, -0.02, sin(a) * 2.35 * wob))
		for i in n:
			var j := (i + 1) % n
			k.poly(tex, [Vector3(0, 0.14, 0), top[i], top[j]], Vector3.UP, col)
			var out: Vector3 = (top[i] + top[j]).normalized()
			k.poly(tex, [top[i], top[j], foot[j], foot[i]], (out + Vector3(0, 0.6, 0)).normalized(), col.darkened(0.12))
		var mi := MeshInstance3D.new()
		mi.mesh = k.mesh()
		mi.position = center
		add_child(mi)
	if fishing:
		_fishing_scenery(rng)
	elif arena:
		_arena_scenery(rng)
	elif dark:
		_indoor_scenery(rng)
	else:
		_outdoor_scenery(rng)
	StageDressing.build(self, rng)

	cam = Camera3D.new()
	cam.fov = CAM_FOV
	add_child(cam)
	cam.position = _cam_pos()
	cam.look_at(_cam_look(), Vector3.UP)
	cam.current = true
	aim_mesh = MeshInstance3D.new()
	aim_mesh.mesh = ArrayMesh.new()
	aim_mesh.material_override = TargetArrow.material()
	aim_mesh.visible = false
	aim_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(aim_mesh)
	# Only the fighters cast shadows; even the dock, rings and wild mound are scenery.
	for geometry in find_children("*", "GeometryInstance3D", true, false):
		geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_trainers()



# ================================================================ rings
## Which way a team faces: the direction (in the ground plane) from its ring to the other side.
func _toward(team: String) -> Vector3:
	var d := (FOE_CENTER - ALLY_CENTER) if team == "ally" else (ALLY_CENTER - FOE_CENTER)
	d.y = 0.0
	return d.normalized()


func _facing(team: String) -> float:
	var d := _toward(team)
	return atan2(d.z, d.x)


## Your right, looking at the foe.
func _right() -> Vector3:
	var f := _toward("ally")
	return Vector3(-f.z, 0, f.x)


## Over your shoulder: behind you and off to your left, so you stand at the bottom right and the foe at the top left.
func _cam_pos() -> Vector3:
	return ALLY_CENTER - _toward("ally") * CAM_BACK - _right() * CAM_SIDE + Vector3(0, CAM_HIGH, 0)


func _cam_look() -> Vector3:
	return ALLY_CENTER.lerp(FOE_CENTER, CAM_T) + Vector3(0, 0.6, 0)


## Beasts face the other side, turned a little towards the camera.
func _beast_yaw(team: String) -> float:
	return -(_facing(team) + (-0.5 if team == "ally" else 0.35))


func _center(team: String) -> Vector3:
	return ALLY_CENTER if team == "ally" else FOE_CENTER


## The ring's turn that puts `side`'s middle slot towards the foe. Slot k sits at angle psi - k * 45 deg, so the slots
## run anticlockwise seen from above: a side's top slot stands at its front right.
func _psi_for(team: String, side: int) -> float:
	return _facing(team) + deg_to_rad(90.0 * side)


func _slot_pos(team: String, k: int) -> Vector3:
	var a := float(ring_psi[team]) - deg_to_rad(45.0 * k)
	return _center(team) + Vector3(cos(a), 0.0, sin(a)) * RING_R


## The glowing circle and the eight pads of a ring (they turn together; the beasts on them are placed each turn).
func _build_ring(team: String, trainer_dais := true) -> void:
	var root := Node3D.new()
	root.position = _center(team)
	add_child(root)
	ring_root[team] = root
	var circle := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(RING_R * 2.0 + 2.9, RING_R * 2.0 + 2.9)
	circle.mesh = pm
	var cm := StandardMaterial3D.new()
	cm.albedo_texture = _circle_texture()
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.albedo_color = Color("#ffe39a") if team == "ally" else Color("#ffc890")
	cm.emission_enabled = true
	cm.emission = cm.albedo_color
	cm.emission_energy_multiplier = 1.4
	circle.material_override = cm
	circle.position.y = 0.03
	circle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(circle)
	# the trainer's own dais in the middle
	if trainer_dais:
		root.add_child(_dais())
	for k in Ring.SLOTS:
		var pad := _make_pad(k)
		var a := -deg_to_rad(45.0 * k)
		pad.position = Vector3(cos(a), 0.0, sin(a)) * RING_R
		pad.rotation.y = -a
		root.add_child(pad)
		pads[team][k] = pad
	ring_psi[team] = _psi_for(team, ally_side if team == "ally" else foe_side)
	root.rotation.y = -float(ring_psi[team])


## A pad: a six-sided stone plinth on a wider foot, trimmed in gold, with gold studs at its corners and a glowing sigil
## of its slot's element(s) on top.
func _make_pad(k: int) -> Node3D:
	var pad := Node3D.new()
	var stone := VT.material("stone")
	var foot := MeshInstance3D.new()
	foot.mesh = _hex_mesh(0.78, 0.84, 0.08)
	foot.material_override = stone
	foot.position.y = 0.04
	pad.add_child(foot)
	var body := MeshInstance3D.new()
	body.mesh = _hex_mesh(0.62, 0.7, 0.14)
	body.material_override = stone
	body.position.y = 0.15
	pad.add_child(body)
	var trim := MeshInstance3D.new()
	trim.mesh = _hex_mesh(0.645, 0.645, 0.04)
	trim.material_override = _gold_mat()
	trim.position.y = 0.235
	pad.add_child(trim)
	var studs := []
	for i in 6:
		var a := TAU * i / 6.0
		studs.append(Transform3D(Basis(), Vector3(cos(a) * 0.74, 0.11, sin(a) * 0.74)))
	var sm := SphereMesh.new()
	sm.radius = 0.055
	sm.height = 0.11
	sm.radial_segments = 6
	sm.rings = 3
	for x in studs:
		var st_mi := MeshInstance3D.new()
		st_mi.mesh = sm
		st_mi.material_override = _gold_mat()
		st_mi.transform = x
		pad.add_child(st_mi)
	var top := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(1.12, 1.12)
	top.mesh = q
	var tm := StandardMaterial3D.new()
	tm.albedo_texture = _sigil_texture(Ring.slot_elements(k))
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tm.emission_enabled = true
	tm.emission_texture = tm.albedo_texture
	tm.emission_energy_multiplier = 0.35
	tm.roughness = 0.6
	top.material_override = tm
	top.position.y = 0.262
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pad.add_child(top)
	pad.set_meta("sigil", tm)
	return pad


## The trainer's dais: a low round step with a gold rim.
func _dais() -> Node3D:
	var n := Node3D.new()
	var base := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.82
	cy.bottom_radius = 0.92
	cy.height = 0.1
	cy.radial_segments = 16
	cy.rings = 1
	base.mesh = cy
	base.material_override = VT.material("stone")
	base.position.y = 0.05
	n.add_child(base)
	var rim := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.76
	tor.outer_radius = 0.84
	tor.rings = 24
	tor.ring_segments = 4
	rim.mesh = tor
	rim.material_override = _gold_mat()
	rim.position.y = 0.1
	n.add_child(rim)
	return n


## Lights the sigils of the side facing the foe.
func _light_pads(team: String) -> void:
	var side := ally_side if team == "ally" else foe_side
	var on := Ring.side_slots(side)
	for k in pads[team]:
		var pad: Node3D = pads[team][k]
		var m: StandardMaterial3D = pad.get_meta("sigil")
		var ring: Dictionary = ally_ring if team == "ally" else foe_ring
		var occupied: bool = ring.get(k, null) != null
		m.emission_energy_multiplier = (1.5 if k in on else 0.3) if occupied else 0.06
		m.albedo_color = Color.WHITE if occupied else Color(0.32, 0.32, 0.32)


## Puts every beast of a ring on its pad (after the ring turns), facing the foe.
func _place_ring(team: String) -> void:
	if ring_root.has(team):
		(ring_root[team] as Node3D).rotation.y = -float(ring_psi[team])
	var r: Dictionary = ally_ring if team == "ally" else foe_ring
	for k in r:
		var b = r[k]
		if b == null or not nodes.has(b):
			continue
		var n: Node3D = nodes[b]
		var p := _slot_pos(team, k)
		n.position = Vector3(p.x, n.position.y, p.z)
		n.rotation.y = _beast_yaw(team)


## Turns a ring so `side` faces the foe (a short spin), and makes that side's beasts the active three.
func _turn_ring(team: String, side: int, player_chosen := false) -> void:
	var from := float(ring_psi[team])
	var to := _psi_for(team, side)
	to = from + wrapf(to - from, -PI, PI)
	if team == "ally":
		ally_side = side
		if player_chosen:
			GameState.preferred_ring_side = side
	else:
		foe_side = side
	Sfx.play("page")
	var tw := create_tween()
	tw.tween_method(func(v: float): ring_psi[team] = v; _place_ring(team), from, to, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	ring_psi[team] = to
	_place_ring(team)
	_sync_slots()
	_light_pads(team)
	_refresh()


## The three active rows of each side, from the rings (top corner, middle, bottom corner).
func _sync_slots() -> void:
	var a := []
	for k in Ring.side_slots(ally_side):
		a.append(ally_ring.get(k, null))
	ally_slots = a
	if not wild:
		var f := []
		for k in Ring.side_slots(foe_side):
			f.append(foe_ring.get(k, null))
		foe_slots = f


## True if a trainer can be attacked directly: the middle beast of the side facing the foe is down, or missing.
## Wild beasts have no trainer to attack.
func _side_open(team: String) -> bool:
	if team == "foe" and wild:
		return false
	return Ring.middle_open(ally_slots if team == "ally" else foe_slots)


## Who an action aimed at `target` (a beast of `team_hit`, "trainer", or null) lands on now that its turn has come
## (Ring.retarget): the target if it still stands on the side facing the attacker, else the nearest standing beast
## there, else "trainer" when `can_strike` and that side's middle is open, else null: the action is dropped.
## `from` is the beast acting (null for a trainer). Lessons never turn a blow on a trainer by themselves.
func _retarget(target, team_hit: String, from = null, can_strike := true):
	var rows: Array = ally_slots if team_hit == "ally" else foe_slots
	var wanted := Ring.NO_TARGET
	if typeof(target) == TYPE_STRING:
		wanted = Ring.TRAINER
	elif target != null:
		wanted = rows.find(target)
	var has_trainer := can_strike and not (team_hit == "foe" and wild) and (not tutorial or wanted == Ring.TRAINER)
	var from_row: int = _mine(from).find(from) if from != null else -1
	var k := Ring.retarget(rows, wanted, from_row, has_trainer)
	if k == Ring.TRAINER:
		return "trainer"
	return rows[k] if k >= 0 else null


func _team(b) -> String:
	return String(_st(b)["side"])


## The element a beast fights with right now (see ring.gd); a wild beast fights with its own.
func _fight_el(b) -> String:
	if _team(b) == "foe" and wild:
		return "ghost" if b.ghost else String(b.element)
	return Ring.fighting_element(b, ally_side if _team(b) == "ally" else foe_side)


func _guard_el(b) -> String:
	if _team(b) == "foe" and wild:
		return String(b.element)
	return Ring.guarding_element(b, ally_side if _team(b) == "ally" else foe_side)


## The moves a beast can use this round: those of the element it fights with, and neutral ones (always including a
## plain attack, in case it has none).
func _usable_moves(b) -> Array:
	var el := _fight_el(b)
	var out := []
	for mv in b.battle_moves():
		var m := MoveDB.get_move(mv)
		if m["el"] == "neutral" or m["el"] == el:
			out.append(mv)
	if not out.any(func(mv): return MoveDB.mp_cost(mv) == 0 and MoveDB.get_move(mv)["kind"] == "attack" and MoveDB.get_move(mv)["el"] == "neutral"):
		out.append("tackle")
	return out


## Where a wild beast stands (row i of up to three), in a loose line in front of the foe's side.
func _wild_pos(i: int) -> Vector3:
	var d := _toward("foe")
	var perp := Vector3(-d.z, 0, d.x)
	if guardian_tk != "":
		# the guardian at the back in the middle, its helpers in front to either side
		if i == 0:
			return FOE_CENTER - d * 0.7
		return FOE_CENTER + d * 1.3 + perp * (1.7 if i == 1 else -1.7)
	var n := mini(3, foes.size())
	var off := (float(i) - float(n - 1) / 2.0) * 2.1
	return FOE_CENTER + d * 0.9 + perp * off


func _outdoor_scenery(rng: RandomNumberGenerator) -> void:
	var trees: Array = biome["trees"]
	var by_asset := {}
	for i in 6:
		var e: Array = trees[rng.randi_range(0, trees.size() - 1)]
		var name: String = e[0]
		var angle := PI + PI * (i + 0.5) / 6.0
		var radius := rng.randf_range(10.5, 11.5)
		var x := cos(angle) * radius
		var z := 1.5 + sin(angle) * radius
		var s := VA.fit_scale(name, rng.randf_range(2.2, 3.0))
		if not by_asset.has(name):
			by_asset[name] = []
		by_asset[name].append(_xf(Vector3(x, -VA.aabb(name).position.y * s, z), rng.randi_range(0, 3) * PI / 2.0, s))
	for i in 4:
		var rocks: Array = biome["rocks"]
		var rn: String = rocks[rng.randi_range(0, rocks.size() - 1)]
		var s2 := VA.fit_scale(rn, -1.0, rng.randf_range(0.9, 1.6))
		var x2 := rng.randf_range(-12, 12)
		if absf(x2) < 7.5:
			x2 = 7.5 * signf(x2 + 0.01) + x2 * 0.3
		if not by_asset.has(rn):
			by_asset[rn] = []
		by_asset[rn].append(_xf(Vector3(x2, -VA.aabb(rn).position.y * s2, rng.randf_range(-6, -3.5)), rng.randi_range(0, 3) * PI / 2.0, s2))
	for name in by_asset:
		_multimesh(VA.mesh(name), by_asset[name])
	var shrubs: Array = biome.get("shrubs", [])
	var bushes := {}
	for i in (14 if not shrubs.is_empty() else 0):
		var name: String = shrubs[i % shrubs.size()]
		var s := VA.fit_scale(name, rng.randf_range(0.8, 1.3))
		# The whole lane between the parties and both rings remains open.
		var p := Vector3((1.0 if i%2 == 0 else -1.0)*rng.randf_range(8.5, 13.0), -VA.aabb(name).position.y*s, rng.randf_range(-8, 11))
		if not bushes.has(name):
			bushes[name] = []
		bushes[name].append(_xf(p, rng.randf_range(0, TAU), s))
	for name in bushes:
		_multimesh(VA.mesh(name), bushes[name])
	if biome["id"] in ["coast", "quarter", "island", "river", "reef"]:
		var water := MeshInstance3D.new()
		var wp := PlaneMesh.new()
		wp.size = Vector2(80, 14)
		wp.subdivide_width = 79
		wp.subdivide_depth = 13
		water.mesh = wp
		water.material_override = _clear_water(Color(biome["water"]), 1.5)
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		water.extra_cull_margin = 0.1
		# The entire wave stays above the flat stage. Otherwise orbit views expose clipped blue triangles.
		water.position = Vector3(0, 0.08, -24)
		add_child(water)


## The fishing battle: open water from just past your ring out to a far shore of trees, your ring on a plank dock
## running out from the beach, mooring posts along it, a few rocks in the water, and ripples round the beast you hooked.
func _fishing_scenery(rng: RandomNumberGenerator) -> void:
	var f := _toward("ally")
	var side := Vector3(-f.z, 0, f.x)
	var water_col := String(biome.get("water", "#3a90e0"))
	# the water a little below the dock (the sandy bed sinks out of sight under it), and the beach on your side of a
	# shoreline just behind your ring
	var turn := -atan2(f.z, f.x) + PI / 2.0
	var shore := ALLY_CENTER - f * 4.0
	var water := MeshInstance3D.new()
	var wp := PlaneMesh.new()
	wp.size = Vector2(110, 110)
	wp.subdivide_width = 109
	wp.subdivide_depth = 109
	water.mesh = wp
	water.material_override = _clear_water(Color(water_col))
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.extra_cull_margin = 0.1
	water.position = FOE_CENTER + Vector3(0, -0.15, 0)
	add_child(water)
	var beach := MeshInstance3D.new()
	beach.mesh = StageLighting.floor_mesh(Vector2(90, 40))
	beach.material_override = StageLighting.ground_material(biome, "beach")
	beach.position = shore - f * 20.0
	beach.rotation.y = turn
	add_child(beach)
	# the dock: planks across, from the beach out past your ring, with mooring posts down each side
	var k := VBld.Kit.new()
	var wood := Color("#9a7448")
	var start := -4.4
	var stop := 3.4
	var half := 3.0
	var t := start
	var i := 0
	while t < stop:
		var c := ALLY_CENTER + f * t
		var col := wood if i % 3 != 1 else wood.darkened(0.12)
		var corners := [c - side * half, c + side * half, c + side * half + f * 0.28, c - side * half + f * 0.28]
		for q in 4:
			corners[q].y = 0.02
		k.poly("planks", corners, Vector3.UP, col)
		t += 0.3
		i += 1
	for s in [-1.0, 1.0]:
		var d := start + 0.6
		while d < stop:
			var pp: Vector3 = ALLY_CENTER + f * d + side * s * (half + 0.12) + Vector3(0, 0.2, 0)
			k.box("color", pp, Vector3(0.22, 0.7, 0.22), Color("#5a3e26"))
			d += 2.2
	# the dock's edge, a beam along each side
	for s2 in [-1.0, 1.0]:
		var a: Vector3 = ALLY_CENTER + f * start + side * s2 * half
		var b: Vector3 = ALLY_CENTER + f * stop + side * s2 * half
		k.poly("color", [a + Vector3(0, 0.02, 0), b + Vector3(0, 0.02, 0), b + Vector3(0, -0.35, 0), a + Vector3(0, -0.35, 0)], side * s2, Color("#6a4a2a"))
	var dock := MeshInstance3D.new()
	dock.mesh = k.mesh()
	add_child(dock)
	# rocks in the water and a far shore of trees
	var by_asset := {}
	var rocks: Array = biome.get("rocks", ["rock_small"])
	for n in 6:
		var rn: String = rocks[rng.randi_range(0, rocks.size() - 1)]
		var s3 := VA.fit_scale(rn, -1.0, rng.randf_range(0.8, 1.5))
		var p := FOE_CENTER + side * rng.randf_range(-11.0, 11.0) + f * rng.randf_range(2.0, 9.0)
		if (p - FOE_CENTER).length() < 4.0:
			p += side * 5.0
		if not by_asset.has(rn):
			by_asset[rn] = []
		by_asset[rn].append(_xf(p + Vector3(0, -VA.aabb(rn).position.y * s3 - 0.25, 0), rng.randi_range(0, 3) * PI / 2.0, s3))
	var trees: Array = biome.get("trees", [["palm", 1]])
	for n in 4:
		var e: Array = trees[rng.randi_range(0, trees.size() - 1)]
		var name: String = e[0]
		var angle := PI + PI * (n + 0.5) / 4.0
		var p2 := Vector3(cos(angle) * 11.5, 0, 1.5 + sin(angle) * 11.5)
		var s4 := VA.fit_scale(name, rng.randf_range(2.2, 3.0))
		if not by_asset.has(name):
			by_asset[name] = []
		by_asset[name].append(_xf(p2 + Vector3(0, -VA.aabb(name).position.y * s4, 0), rng.randi_range(0, 3) * PI / 2.0, s4))
	for name in by_asset:
		_multimesh(VA.mesh(name), by_asset[name])
	# ripples round the beasts out on the water
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(1, 1, 1, 0.55)
	for j in mini(3, foes.size()):
		for r in 2:
			var ring := MeshInstance3D.new()
			var tor := TorusMesh.new()
			tor.inner_radius = 0.75 + r * 0.45
			tor.outer_radius = 0.85 + r * 0.45
			tor.rings = 28
			tor.ring_segments = 4
			tor.material = rm
			ring.mesh = tor
			ring.position = _wild_pos(j) + Vector3(0, -0.12, 0)
			add_child(ring)


## The same clear, animated water as the world. Only the far background strip lacks a physical bed.
func _clear_water(col: Color, backdrop := 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WaterShader
	mat.set_shader_parameter("frames", VT.frames("water"))
	mat.set_shader_parameter("tint", col)
	mat.set_shader_parameter("opacity", 0.96)
	# The battle's sandy stage is shallow throughout; a stronger tint keeps it reading as water from above.
	mat.set_shader_parameter("absorption_strength", 2.7)
	mat.set_shader_parameter("backdrop_depth", backdrop)
	return mat


func _arena_scenery(rng: RandomNumberGenerator) -> void:
	var xs := []
	var bx := []
	var tx := []
	var ps := VA.fit_scale("stone_pillar", 4.2)
	var bs := VA.fit_scale("banner", 3.0)
	var ts := VA.fit_scale("torch", 1.6)
	for i in 6:
		var angle := PI + PI * (i + 0.5) / 6.0
		var at := Vector3(cos(angle) * 11.5, 0, 1.5 + sin(angle) * 11.5)
		xs.append(_xf(at + Vector3.UP * (-VA.aabb("stone_pillar").position.y * ps), angle, ps))
		bx.append(_xf(at + Vector3(cos(angle + 0.1), 0, sin(angle + 0.1)) * 0.7 + Vector3.UP * (-VA.aabb("banner").position.y * bs), angle, bs))
		if i % 2 == 0:
			tx.append(_xf(at * Vector3(0.94, 1, 0.94) + Vector3.UP * (-VA.aabb("torch").position.y * ts), angle, ts))
	_multimesh(VA.mesh("stone_pillar"), xs)
	_multimesh(VA.mesh("banner"), bx)
	_multimesh(VA.mesh("torch"), tx)


func _indoor_scenery(rng: RandomNumberGenerator) -> void:
	var map_id: String = cfg.get("map", "")
	var glow := Color("#b090ff")
	if map_id.contains("#"):
		var m: Dictionary = {}
		if is_instance_valid(GameState.main) and GameState.main.world != null:
			m = GameState.main.world.map
		var b: Dictionary = m.get("building", {})
		if b.has("glow"):
			glow = Color(b["glow"])
	# A sealed stage room: the battle camera stays within these walls and below the ceiling.
	var wall_mat := VT.material("stone_dark")
	for part in [[Vector3(48, 12, 1), Vector3(0, 6, -22)], [Vector3(48, 12, 1), Vector3(0, 6, 25)],
		[Vector3(1, 12, 48), Vector3(-24, 6, 1.5)], [Vector3(1, 12, 48), Vector3(24, 6, 1.5)],
		[Vector3(48, 1, 48), Vector3(0, 12, 1.5)]]:
		var wall := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = part[0]
		wall.mesh = mesh
		wall.material_override = wall_mat
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wall.position = part[1]
		add_child(wall)
	var px := []
	var ps := VA.fit_scale("stone_pillar", 5.0)
	for i in 7:
		px.append(_xf(Vector3(-13.5 + i * 4.5, -VA.aabb("stone_pillar").position.y * ps, -8.2), 0.0, ps))
	_multimesh(VA.mesh("stone_pillar"), px)
	var fill := OmniLight3D.new()
	fill.light_color = glow.lerp(Color.WHITE, 0.2)
	fill.light_energy = 0.55
	fill.omni_range = 14.0
	fill.position = Vector3(0, 5, 3)
	add_child(fill)


func _build_trainers() -> void:
	player_rig = VPer.build(GameState.hero_look())
	player_rig.position = PLAYER_POS + Vector3(0, 0.1, 0)
	# your back to the camera, facing the foe
	VPer.face(player_rig, Vector2i(0, 1))
	var f := _toward("ally")
	player_rig.rotation.y = atan2(f.x, f.z)
	add_child(player_rig)
	_build_shield_orbs("ally")
	shield_bubble = MeshInstance3D.new()
	shield_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sp := SphereMesh.new()
	sp.radius = 0.95
	sp.height = 1.9
	sp.radial_segments = 12
	sp.rings = 6
	shield_bubble.mesh = sp
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.45, 0.95, 1.0, 0.0)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	shield_bubble.material_override = bm
	shield_bubble.position = PLAYER_POS + Vector3(0, 0.9, 0)
	add_child(shield_bubble)
	_update_shield()
	if wild:
		return
	var look: Dictionary = trainer.get("look", {})
	var g := _toward("foe")
	if String(trainer.get("robot_body", "")) != "":
		rival_rig = Node3D.new()
		rival_rig.add_child(VA.instance(String(trainer["robot_body"]), 1.9))
		rival_rig.rotation.y = atan2(-g.x, -g.z)
	else:
		rival_rig = VPer.build(look)
		VPer.face(rival_rig, Vector2i(0, 1))
		rival_rig.rotation.y = atan2(g.x, g.z) - 0.25
	if rival_rig:
		rival_rig.position = RIVAL_POS + Vector3(0, 0.1, 0)
		add_child(rival_rig)
	_build_shield_orbs("foe")
	rival_bubble = MeshInstance3D.new()
	rival_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rival_bubble.mesh = shield_bubble.mesh
	var rbm: StandardMaterial3D = (shield_bubble.material_override as StandardMaterial3D).duplicate()
	rbm.albedo_color = Color(1.0, 0.75, 0.45, 0.0)
	rival_bubble.material_override = rbm
	rival_bubble.position = RIVAL_POS + Vector3(0, 0.9, 0)
	add_child(rival_bubble)


## What the trainer's shield points are called in this battle: Valkoog's Air Shield (the windward charm's), or a plain
## shield everywhere else.
func shield_label() -> String:
	return "AIR SHIELD" if air_shield else "SHIELD"


func is_guest(b) -> bool:
	return b != null and typeof(b) == TYPE_OBJECT and guests.has(b)


## The guests take their places behind you, either side of your trainer, facing the foe.
func _spawn_guests() -> void:
	var back := -_toward("ally")
	var side := _right()
	var f := _toward("ally")
	for i in guests.size():
		var g = guests[i]
		var root := Node3D.new()
		var holder := Node3D.new()
		holder.name = "Model"
		root.add_child(holder)
		root.set_meta("lift", 0.0)
		var flash := StandardMaterial3D.new()
		flash.albedo_color = Color(1, 1, 1, 0)
		flash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		root.set_meta("flash", flash)
		var person: Node3D = VPer.build(g.look)
		person.scale = Vector3.ONE * 0.72
		VPer.face(person, Vector2i(0, 1))
		holder.add_child(person)
		for gi in holder.find_children("*", "GeometryInstance3D", true, false):
			if not gi is CPUParticles3D:
				gi.material_overlay = flash
		root.rotation.y = atan2(f.x, f.z)
		root.position = ALLY_CENTER + back * 0.75 + side * (1.0 if i % 2 == 0 else -1.0)
		root.set_meta("height", 1.5)
		add_child(root)
		root.scale = Vector3(0.15, 0.15, 0.15)
		var tw := create_tween()
		tw.tween_property(root, "scale", Vector3.ONE * 0.78, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		nodes[g] = root
		_hp_seen[g] = g.hp
		var s := _st(g)
		s["side"] = "ally"
		s["down"] = false


## The guests' own actions this round: whoever most needs a heal gets it while an ally is below the line, and everyone
## else casts an air spell at a standing foe.
func _guest_acts() -> Array:
	var out := []
	if guests.is_empty() or result != "":
		return out
	var hurt = _guest_hurt()
	for g in guests:
		if g.hp <= 0:
			continue
		var heal: String = g.heal_move()
		if hurt != null and heal != "":
			out.append({"type": "guest", "actor": g, "move": heal, "target": hurt, "prio": 1})
			continue
		var standing := _alive(foe_slots)
		if standing.is_empty():
			continue
		out.append({"type": "guest", "actor": g, "move": g.attack_move(), "target": standing.pick_random(), "prio": 0})
	return out


## The ally who most needs a guest's heal: a party beast or the other guest, and only below the line.
func _guest_hurt():
	var worst = null
	for b in _alive(ally_slots) + _alive(guests):
		if b.hp_ratio() >= GUEST_HEAL_BELOW:
			continue
		if worst == null or b.hp_ratio() < worst.hp_ratio():
			worst = b
	return worst


## A guest's action, resolved among your side's own: its air spell or its heal, through the shared move rules.
func _do_guest(a: Dictionary) -> void:
	var g = a.get("actor", null)
	if g == null or g.hp <= 0:
		return
	var mv := String(a.get("move", ""))
	var m := MoveDB.get_move(mv)
	var t = a.get("target", null)
	var kind := String(m.get("kind", ""))
	if kind == "attack" and (t == null or (typeof(t) == TYPE_OBJECT and t.hp <= 0)):
		# the foe it chose has fallen since: on to another one standing
		var standing := _alive(foe_slots)
		if standing.is_empty():
			return
		t = standing.pick_random()
	elif kind in ["heal", "cleanse"] and (t == null or (typeof(t) == TYPE_OBJECT and t.hp <= 0)):
		t = _guest_hurt()
	if t == null:
		return
	_message_subject = null
	_set_acting(g)
	_camera_shot("cast", g)
	await msg("%s cast %s!" % [g.nickname, m["name"]], 0.6)
	await _cast(g, m, [t])
	await _apply_move(g, t, mv, m)
	_casting = false
	_set_acting(null)


func _update_shield() -> void:
	for team in _shield_orbs:
		var targeted := _target_refs.has("trainer_self") or _target_refs.has("trainer") if team == "ally" else _target_refs.has("foe_trainer")
		var show: bool = targeted or _time < float(_shield_until[team])
		var count: int = GameState.shield if team == "ally" else foe_shield
		var origin: Vector3 = PLAYER_POS if team == "ally" else RIVAL_POS
		# The tag takes the roomier side of the screen; shield orbs use the other side of the trainer.
		var orb_side := -1.0 if cam.unproject_position(origin).x < cam.get_viewport().get_visible_rect().size.x * 0.5 else 1.0
		var incoming = _ref_pos(_aim_from)
		if targeted and incoming != null:
			orb_side = 1.0 if cam.unproject_position(incoming).x >= cam.unproject_position(origin).x else -1.0
		for i in _shield_orbs[team].size():
			var orb: MeshInstance3D = _shield_orbs[team][i]
			orb.visible = show
			orb.position = origin + Vector3.UP * (1.25 + i * 0.27) + cam.global_basis.x * 0.8 * orb_side
			var mat: StandardMaterial3D = orb.material_override
			mat.albedo_color = UIKit.ACCENT if i < count else UIKit.DARK
			mat.emission = UIKit.ACCENT if i < count else UIKit.DIM * 0.2


func _build_shield_orbs(team: String) -> void:
	var list := []
	var count: int = GameState.max_shield if team == "ally" else _trainer_shield()
	for i in count:
		var orb := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.11
		sphere.height = 0.22
		sphere.radial_segments = 12
		sphere.rings = 6
		orb.mesh = sphere
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.emission_enabled = true
		orb.material_override = mat
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		orb.visible = false
		add_child(orb)
		list.append(orb)
	_shield_orbs[team] = list


func _process(delta: float) -> void:
	_time += delta
	_recolor_outlines()
	for b in nodes:
		var n: Node3D = nodes[b]
		if is_instance_valid(n) and n.has_meta("phase"):
			var m: Node3D = n.get_node_or_null("Model")
			if m:
				m.position.y = float(n.get_meta("lift")) + absf(sin(_time * 2.4 + float(n.get_meta("phase")))) * 0.05
	# trainers stand about, or run (with the bat: _run_to)
	for rig in [player_rig, rival_rig]:
		if not is_instance_valid(rig):
			continue
		var gait: Array = _gaits.get(rig, [0.0, 0.0])
		if float(gait[0]) > 0.0:
			gait[1] = float(gait[1]) + VPer.phase_for(delta * float(gait[0]), float(gait[0]))
		VPer.animate(rig, float(gait[1]), float(gait[0]))
	if is_instance_valid(cam):
		if camera_director != null:
			camera_director.step(delta)
		if scenery_visibility != null:
			scenery_visibility.step(delta)
		_sync_front_cam()
	_update_shield()
	_draw_arcs()


## Where someone (or somewhere) aimed at stands, on the ground: a beast, a trainer ("foe_trainer"; "trainer" or
## "trainer_self" for you), or a slot of your ring (an int: a Move's), or null.
func _ref_pos(ref):
	if ref == null:
		return null
	if typeof(ref) == TYPE_INT:
		return _slot_pos("ally", ref)
	if typeof(ref) == TYPE_STRING:
		return RIVAL_POS if ref == "foe_trainer" else (PLAYER_POS if ref in ["trainer", "trainer_self"] else null)
	if nodes.has(ref) and is_instance_valid(nodes[ref]):
		return (nodes[ref] as Node3D).position
	return null


func _ref_height(ref) -> float:
	if typeof(ref) == TYPE_INT:
		return 0.2
	if typeof(ref) == TYPE_STRING:
		return 1.65
	if nodes.has(ref):
		var node: Node3D = nodes[ref]
		return float(node.get_meta("height")) * node.scale.y * (0.45 if _st(ref)["down"] else 1.0)
	return 1.0


## Who is highlighted. Trainers and beasts get a flat outline round their silhouette, drawn by the HUD from the
## front render (floating_hud.gd); a ring pad (a Move's slot) keeps a hull outline. Hit flashes are untouched.
func _select_hud_actor(ref) -> void:
	_select_actors([] if ref == null else [ref])


## Your trainer is outlined in the gem; beasts, pads and the rival in the element their ring's facing side fights
## with (a wild beast: its own element).
func outline_color(ref) -> Color:
	if typeof(ref) == TYPE_STRING and ref != "foe_trainer":
		return UIKit.ACCENT
	if typeof(ref) == TYPE_OBJECT and wild and _team(ref) == "foe":
		return Elements.color(_fight_el(ref))
	var ours: bool = typeof(ref) == TYPE_INT or (typeof(ref) == TYPE_OBJECT and _team(ref) == "ally")
	return Elements.color(Ring.side_element(ally_side if ours else foe_side))


func _recolor_outlines() -> void:
	for ref in _outline_mats:
		(_outline_mats[ref] as ShaderMaterial).set_shader_parameter("gem", outline_color(ref))


func _select_actors(refs: Array) -> void:
	if refs == _selected_refs:
		_recolor_outlines()
		return
	for mesh in _outline_overlays:
		if is_instance_valid(mesh):
			mesh.material_overlay = _outline_overlays[mesh]
	_outline_overlays.clear()
	_outline_mats.clear()
	_selected_refs = refs.duplicate()
	for ref in refs:
		if typeof(ref) != TYPE_INT:
			continue
		var root: Node3D = pads["ally"].get(ref, null)
		if root == null:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = Outline
		mat.set_shader_parameter("gem", outline_color(ref))
		_outline_mats[ref] = mat
		for mesh in root.find_children("*", "MeshInstance3D", true, false):
			_outline_overlays[mesh] = mesh.material_overlay
			mesh.material_overlay = mat


func _set_acting(ref) -> void:
	_acting_ref = ref
	if ref != null:
		_camera_shot("attacker", ref)
	_hide_targets()
	_select_hud_actor(null)
	if floating != null:
		floating.clear_choice()


func _camera_shot(name: String, actor = null, target = null) -> void:
	if camera_director != null:
		camera_director.play(name, actor, target)


## Brings the camera back to its resting view and waits until it is there, so a turn's choices never open while it is
## still on the last action (held shots such as a cast, beat or summon don't return by themselves).
func _camera_home() -> void:
	if camera_director == null:
		return
	var resting := ["home", "choose", "return"]
	if not (camera_director.shot in resting) or not (camera_director.pending == "" or camera_director.pending in resting):
		camera_director.play("return")
	var waited := 0.0
	while not camera_director.settled() and waited < 2.5:
		await get_tree().process_frame
		waited += get_process_delta_time()
	camera_home_at_turn = camera_director.settled()


## The models drawn for someone: a beast's own geometry (the parts its hit flash covers), or a trainer's rig.
func _model_geometry(ref) -> Array:
	var out := []
	if typeof(ref) == TYPE_OBJECT and nodes.has(ref) and is_instance_valid(nodes[ref]):
		var flash = nodes[ref].get_meta("flash", null)
		for gi in _geometry_under(nodes[ref], "GeometryInstance3D"):
			if not gi is CPUParticles3D and gi.material_overlay == flash:
				out.append(gi)
	elif typeof(ref) == TYPE_STRING:
		var rig: Node3D = rival_rig if ref == "foe_trainer" else player_rig
		if is_instance_valid(rig):
			out = _geometry_under(rig, "MeshInstance3D")
	return out


func _geometry_under(root: Node3D, type: String) -> Array:
	var now := Engine.get_process_frames()
	var key := root.get_instance_id()
	var held = _geometry_cache.get(key)
	if held != null and now - int(held[0]) < GEOMETRY_FRAMES and held[1].all(func(n): return is_instance_valid(n)):
		return held[1]
	var found := root.find_children("*", type, true, false)
	_geometry_cache[key] = [now, found]
	return found


## Someone's on-screen box (logical UI units) from their models' bounds; empty when they have none.
func screen_bounds(ref) -> Rect2:
	var k: Vector2 = hud.get_viewport_rect().size / cam.get_viewport().get_visible_rect().size
	var box := Rect2()
	var first := true
	for gi: GeometryInstance3D in _model_geometry(ref):
		if not gi.is_visible_in_tree():
			continue
		var aabb: AABB = gi.global_transform * gi.get_aabb()
		for i in 8:
			var corner := aabb.get_endpoint(i)
			if cam.is_position_behind(corner):
				continue
			var at := cam.unproject_position(corner) * k
			if first:
				box = Rect2(at, Vector2.ZERO)
				first = false
			else:
				box = box.expand(at)
	return box


func front_texture() -> Texture2D:
	if _front_vp == null:
		_front_vp = SubViewport.new()
		_front_vp.world_3d = cam.get_viewport().find_world_3d()
		_front_vp.transparent_bg = true
		_front_vp.msaa_3d = Viewport.MSAA_2X
		_front_vp.audio_listener_enable_3d = false
		_front_vp.handle_input_locally = false
		_front_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_front_vp)
		_front_cam = Camera3D.new()
		_front_cam.cull_mask = FRONT_LAYER
		var env := Environment.new()
		env.background_mode = Environment.BG_CLEAR_COLOR
		env.background_color = Color(0, 0, 0, 0)
		_front_cam.environment = env
		_front_vp.add_child(_front_cam)
		_front_cam.current = true
		# The camera director is a child and may move after the battle's _process.
		# Sample its final transform immediately before rendering both viewports,
		# otherwise the HUD masks use the previous view for one frame.
		RenderingServer.frame_pre_draw.connect(_sync_front_cam)
	return _front_vp.get_texture()


## Who is drawn in front of the HUD's bars this frame.
func set_front(refs: Array) -> void:
	var want := []
	for ref in refs:
		want.append_array(_model_geometry(ref))
	for gi in _front_geometry:
		if is_instance_valid(gi) and not want.has(gi):
			gi.layers &= ~FRONT_LAYER
	for gi: GeometryInstance3D in want:
		gi.layers |= FRONT_LAYER
	_front_geometry = want
	if _front_vp == null:
		if want.is_empty():
			return
		front_texture()
	_front_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if not want.is_empty() else SubViewport.UPDATE_DISABLED
	_sync_front_cam()


func _sync_front_cam() -> void:
	if _front_vp == null or _front_vp.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		return
	var main_vp := cam.get_viewport()
	_front_vp.msaa_3d = main_vp.msaa_3d
	_front_vp.screen_space_aa = main_vp.screen_space_aa
	if main_vp is SubViewport:
		_front_vp.size = (main_vp as SubViewport).size
	else:
		_front_vp.size = Vector2i(main_vp.get_visible_rect().size)
	_front_cam.global_transform = cam.global_transform
	_front_cam.fov = cam.fov
	_front_cam.near = cam.near
	_front_cam.far = cam.far
	_front_cam.h_offset = cam.h_offset
	_front_cam.v_offset = cam.v_offset


## Logical UI coordinates, accounting for the full-resolution 3D SubViewport.
func screen_anchor(ref, fraction := 1.0) -> Vector2:
	var at = _ref_pos(ref)
	if at == null:
		return Vector2.ZERO
	return cam.unproject_position(at + Vector3.UP * _ref_height(ref) * fraction) * hud.get_viewport_rect().size / cam.get_viewport().get_visible_rect().size


## Pick the nearest visible silhouette with a generous touch footprint; only legal row targets are considered.
func pick_ref(at: Vector2, refs: Array):
	var best = null
	var nearest := INF
	for ref in refs:
		if _ref_pos(ref) == null:
			continue
		var head := screen_anchor(ref)
		var foot := screen_anchor(ref, 0.0)
		var center := head.lerp(foot, 0.5)
		var radius := maxf(40.0 if UIKit.touch_ui() else 28.0, head.distance_to(foot) * 0.55)
		var distance := at.distance_to(center)
		if distance < radius and distance < nearest:
			nearest = distance
			best = ref
	return best


## Translucent yellow 3D arrows. Geometry changes only when its endpoints move; camera motion never rebuilds a ribbon.
func _draw_arcs() -> void:
	var origin = _ref_pos(_aim_from)
	if origin == null or _target_refs.is_empty():
		aim_mesh.visible = false
		_aim_geometry.clear()
		return
	# It rises from behind the chooser (pushed away from the camera), so they stand in front of it, not under it.
	var away := -cam.global_transform.basis.z
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.0001 else Vector3.FORWARD
	var h := _ref_height(_aim_from)
	var from: Vector3 = origin + Vector3.UP * h * 0.6 + away * clampf(h * 0.45, 0.35, 0.9)
	var ends := []
	for ref in _target_refs:
		var at = _ref_pos(ref)
		if at != null:
			ends.append(at + Vector3.UP * (_ref_height(ref) + 0.14))
	var geometry: Array = [from] + ends
	if geometry != _aim_geometry:
		_aim_geometry = geometry
		aim_mesh.mesh = TargetArrow.build(from, ends)
	aim_mesh.visible = not ends.is_empty()


## Aim the arch from the acting beast or trainer to the selected target(s).
func _show_targets(list: Array, sel: int, source = "trainer_self") -> void:
	_aim_from = source
	_target_refs = []
	for i in list.size():
		if sel < 0 or i == sel:
			var t = list[i]
			_target_refs.append(t["ref"] if typeof(t) == TYPE_DICTIONARY else t)
	# the chooser keeps its outline while it aims
	_select_actors(([source] if source != null and _ref_pos(source) != null and not _target_refs.has(source) else []) + _target_refs)
	if floating != null:
		floating.clear_choice()
	_update_shield()


func _hide_targets() -> void:
	_target_refs = []
	_aim_from = null
	_aim_option = {}
	if floating != null and floating.aiming:
		floating.clear_choice()
	_select_hud_actor(null)
	_update_shield()


## Shows a beast: on its pad (slot = its ring slot) for a trainer's ring, or in the wild line (slot = 0..2).
func _spawn(b, side: String, slot: int, animate := true) -> void:
	var root := Node3D.new()
	var holder := Node3D.new()
	holder.name = "Model"
	root.add_child(holder)
	var lift := 0.16
	var big := 1.0
	if b == guardian_b:
		# a temple guardian towers over its helpers, and the winged ones hover
		big = 1.7
		if guardian_tk in ["water", "air", "fire"]:
			lift = 0.7
	holder.position.y = lift
	root.rotation.y = _beast_yaw(side)
	var ringed: bool = side == "ally" or not wild
	root.position = _slot_pos(side, slot) if ringed else _wild_pos(slot)
	root.set_meta("slot", slot)
	root.set_meta("lift", lift)
	var flash := StandardMaterial3D.new()
	flash.albedo_color = Color(1, 1, 1, 0)
	flash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	root.set_meta("flash", flash)
	_build_model(root, b)
	add_child(root)
	nodes[b] = root
	_hp_seen[b] = b.hp
	var final_scale := Vector3.ONE * (1.15 if ringed else 1.25) * big
	if animate:
		root.scale = Vector3(0.2, 0.2, 0.2)
		var tw := create_tween()
		tw.tween_property(root, "scale", final_scale, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		root.scale = final_scale
	var s := _st(b)
	s["side"] = side
	s["down"] = b.hp <= 0
	if b.hp <= 0:
		# already down when the battle began: lying on its pad
		_lie_down(b, false)
	if side == "foe":
		GameState.mark_seen(b)
	else:
		participants[b] = true


## Builds a beast's model in its node's holder ("Model"), in place of any it had: the new beasts animated (beast_rig.gd:
## bobbing and blinking on their own; meta "rig"), the legendaries' PSX models and the robots bobbing in _process
## (meta "phase"). Every piece but a ghost's smoke takes the node's flash overlay (_hit_fx, and dimming the beasts not
## aimed at).
func _build_model(root: Node3D, b) -> void:
	var holder: Node3D = root.get_node("Model")
	for c in holder.get_children():
		holder.remove_child(c)
		c.queue_free()
	holder.position = Vector3(0, float(root.get_meta("lift")), 0)
	var model: Node3D = BeastModel.rig(b.genes)
	var height := 1.2
	if model != null:
		height = BeastModel.height(model)
		root.set_meta("rig", model)
		root.remove_meta("phase")
	else:
		if b.genes.has("model"):
			# a robot (assets/robots): faces +x like the beasts
			model = VA.instance(String(b.genes["model"]), 1.3 * float(b.genes.get("size", 1.0)))
			height = 1.3 * float(b.genes.get("size", 1.0))
		else:
			var mi := MeshInstance3D.new()
			mi.mesh = VB.mesh(b.genes)
			model = mi
			height = mi.mesh.get_aabb().end.y
		root.remove_meta("rig")
		root.set_meta("phase", randf() * TAU)
	holder.add_child(model)
	root.set_meta("height", height + float(root.get_meta("lift")))
	for gi in holder.find_children("*", "GeometryInstance3D", true, false):
		if not gi is CPUParticles3D:
			gi.material_overlay = root.get_meta("flash")


## A beast's rig on the field, or null (not on it, or drawn the old way).
func _rig(b) -> Node3D:
	if not nodes.has(b) or not is_instance_valid(nodes[b]) or not nodes[b].has_meta("rig"):
		return null
	var r = nodes[b].get_meta("rig")
	return r if is_instance_valid(r) else null


## Refresh the battle's model after its end-of-battle evolution reveal.
func _remodel(b) -> void:
	if not nodes.has(b):
		return
	var n: Node3D = nodes[b]
	_build_model(n, b)
	var flash: StandardMaterial3D = n.get_meta("flash")
	flash.albedo_color = Color(1, 1, 1, 0.9)
	var tw := create_tween()
	tw.tween_property(flash, "albedo_color", Color(1, 1, 1, 0.0), 0.5)
	var sc := n.scale
	var tw2 := create_tween()
	tw2.tween_property(n, "scale", sc * 1.2, 0.12).set_ease(Tween.EASE_OUT)
	tw2.tween_property(n, "scale", sc, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A fainted beast on its pad: a new beast lies down to rest (beast_rig.gd), an old model keels over on its side
## (eased, or there at once).
func _lie_down(b, ease := true) -> void:
	var rig := _rig(b)
	if rig != null:
		# knocked out: down quicker than to rest, slumped, its eyes shut (beast_rig.gd faint())
		rig.faint()
		if not ease:
			rig.settle()
		return
	BeastModel.pose_guard(_model(b), false)
	var n: Node3D = nodes[b]
	# the model (not its node) rolls onto its side on the pad top, raised by as much as its flank sinks below it
	var h: Node3D = n.get_node("Model")
	var box := _local_box(h)
	var to_y := float(n.get_meta("lift")) + maxf(0.0, box.end.z * sin(LIE_ROLL) - box.position.y * cos(LIE_ROLL))
	if not ease:
		h.rotation.x = LIE_ROLL
		h.position.y = to_y
		return
	var tw := create_tween()
	tw.tween_property(h, "rotation:x", LIE_ROLL, 0.35)
	tw.parallel().tween_property(h, "position:y", to_y, 0.35)


## The bounds of everything drawn under `node`, in its own space (before its own transform).
func _local_box(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var inv := node.global_transform.affine_inverse() if node.is_inside_tree() else Transform3D.IDENTITY
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).mesh == null:
			continue
		var rel := inv * (mi as Node3D).global_transform if node.is_inside_tree() else (mi as Node3D).transform
		var b: AABB = rel * (mi as MeshInstance3D).mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _despawn(b) -> void:
	if not nodes.has(b):
		return
	var n: Node3D = nodes[b]
	nodes.erase(b)
	var tw := create_tween()
	tw.tween_property(n, "scale", Vector3(0.1, 0.1, 0.1), 0.2)
	tw.tween_callback(n.queue_free)


func _st(b) -> Dictionary:
	if not st.has(b):
		st[b] = {
			"stages": {"atk": 0, "def": 0, "spr": 0, "spd": 0, "eva": 0, "acc": 0},
			"shield": 0, "taunt": 0, "regen": 0, "counter": 0, "vanish": false, "wraith": 0,
			"cd": {}, "sturdy": false, "phoenix": false, "side": "ally", "down": false, "defend": false,
		}
	return st[b]
