extends RefCounted
## The water mages' sanctuary (temple_tides_sanctuary in scripts/data/maps/interior_maps.gd). Where their spring pool
## stood there is a deep well now, its water far below the floor, and a shallow channel is sunk into the floor along
## the west wall, widening at the front edge and open out of the room.
##
## The template's well and channel tiles are IVOID in its rows, so the room builder leaves the floor open there; this
## builds the stone that lines them, and the water the Torrent lesson sends up the well and down the channel
## (Story._torrent_pour).

const RoomBuilder = preload("res://scripts/gfx/room_builder.gd")
const MapGen = preload("res://scripts/world/map_gen.gd")

## How far below the floor the well's water lies, how far the channel is sunk into it, and the well's kerb's height.
const DEPTH := 3.2
const RECESS := 0.26
const RIM := 0.2
## The channel's low kerb, above the room's floor.
const LIP := 0.06
const STONE := Color("#cdb896")
## The shaft's stone, near-black so the opening reads as deep from the room's own camera.
const SHADE := Color("#161d24")


## The well's shaft and kerb, the sunken channel's floor and kerbs, and the dark water far down the well.
static func build(world: Node3D, map: Dictionary, water: ShaderMaterial) -> Node3D:
	var room: Dictionary = map["room"]
	if not room.has("well_rect"):
		return null
	var well := _rect(room["well_rect"])
	var root := Node3D.new()
	root.name = "SanctuaryWell"
	world.add_child(root)
	var x0 := float(well.position.x)
	var z0 := float(well.position.y)
	var x1 := float(well.position.x + well.size.x)
	var z1 := float(well.position.y + well.size.y)
	var mid := Vector3((x0 + x1) / 2.0, 0.0, (z0 + z1) / 2.0)
	# the shaft, lined in shadowed stone and floored in the dark
	_slab(root, Vector3(mid.x, -DEPTH / 2.0, z0 + 0.07), Vector3(x1 - x0, DEPTH, 0.14), SHADE)
	_slab(root, Vector3(mid.x, -DEPTH / 2.0, z1 - 0.07), Vector3(x1 - x0, DEPTH, 0.14), SHADE.darkened(0.12))
	_slab(root, Vector3(x0 + 0.07, -DEPTH / 2.0, mid.z), Vector3(0.14, DEPTH, z1 - z0), SHADE.darkened(0.2))
	_slab(root, Vector3(x1 - 0.07, -DEPTH / 2.0, mid.z), Vector3(0.14, DEPTH, z1 - z0), SHADE.darkened(0.2))
	_slab(root, Vector3(mid.x, -DEPTH + 0.04, mid.z), Vector3(x1 - x0, 0.08, z1 - z0), Color("#141c24"))
	# the water far down, catching what light reaches it
	var pool := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(x1 - x0 - 0.3, z1 - z0 - 0.3)
	pool.mesh = plane
	pool.material_override = water
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.position = Vector3(mid.x, -DEPTH + 0.62, mid.z)
	root.add_child(pool)
	# the pale kerb round the mouth, down to the channel's floor where the channel runs under its side
	var kerb_h := RIM + RECESS
	var kerb_y := (RIM - RECESS) / 2.0
	_slab(root, Vector3(mid.x, kerb_y, z0), Vector3(x1 - x0 + 0.42, kerb_h, 0.22), STONE)
	_slab(root, Vector3(mid.x, kerb_y, z1), Vector3(x1 - x0 + 0.42, kerb_h, 0.22), STONE)
	_slab(root, Vector3(x0, kerb_y, mid.z), Vector3(0.22, kerb_h, z1 - z0), STONE)
	_slab(root, Vector3(x1, kerb_y, mid.z), Vector3(0.22, kerb_h, z1 - z0), STONE)
	# the faintest cold light off the water, far down: the shaft stays black from the room, so the eye reads a drop
	var glow := OmniLight3D.new()
	glow.light_color = Color("#4f9cc8")
	glow.light_energy = 0.25
	glow.omni_range = 1.9
	glow.position = Vector3(mid.x, -DEPTH + 0.75, mid.z)
	root.add_child(glow)
	# the sunken channel: its stone floor, and a low kerb wherever it meets the room or a wall
	var wet := {}
	var recess: Array = []
	for r in room.get("recess_rects", []):
		var rect := _rect(r)
		recess.append(rect)
		for p in _tiles(rect):
			wet[p] = true
	for p: Vector2i in wet:
		_slab(root, Vector3(p.x + 0.5, -RECESS, p.y + 0.5), Vector3(1.0, 0.06, 1.0), STONE.darkened(0.1))
		for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
			var q: Vector2i = p + d
			# (open where the water comes in from the well, and at the room's front edge, where it spills out)
			if wet.has(q) or well.has_point(q) or q.y >= int(map["h"]) - 1:
				continue
			var lip := Vector3(1.0, RECESS + LIP, 0.1) if d.y != 0 else Vector3(0.1, RECESS + LIP, 1.0)
			_slab(root, Vector3(p.x + 0.5 + d.x * 0.45, (LIP - RECESS) / 2.0, p.y + 0.5 + d.y * 0.45), lip, STONE)
	return root


## The lesson's water, ready to pour: the geyser out of the well, the sheet over its kerb into the channel, the run
## down the channel, and the foam where it lands. pour() drives it; Story._torrent_pour frees its root afterwards.
static func lesson_water(world: Node3D, map: Dictionary) -> Dictionary:
	var room: Dictionary = map["room"]
	var well := _rect(room["well_rect"])
	# (its own bright water, not the pools': a thin sheet in the channel is too shallow for the pools' depth shader)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.36, 0.78, 0.95, 0.8)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.12
	water.metallic_specular = 0.7
	water.cull_mode = BaseMaterial3D.CULL_DISABLED
	water.emission_enabled = true
	water.emission = Color(0.24, 0.6, 0.88)
	water.emission_energy_multiplier = 0.35
	var root := Node3D.new()
	root.name = "TorrentWater"
	world.add_child(root)
	var mid := Vector3(well.position.x + well.size.x / 2.0, 0.0, well.position.y + well.size.y / 2.0)
	# the geyser out of the well
	var jet := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.09
	cyl.bottom_radius = 0.3
	cyl.height = 1.0
	cyl.radial_segments = 10
	jet.mesh = cyl
	jet.material_override = water
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.visible = false
	root.add_child(jet)
	# where the water tips into the channel: over the well's side that the channel starts at
	var recess: Array = []
	for r in room.get("recess_rects", []):
		recess.append(_rect(r))
	var spill := Vector3(mid.x, 0.0, well.position.y + well.size.y)
	var across_x := true
	for rect: Rect2i in recess:
		for p in _tiles(rect):
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not well.has_point(p + d):
					continue
				if d.x != 0:
					spill = Vector3(float(well.position.x) if d.x < 0 else float(well.position.x + well.size.x), 0.0, p.y + 0.5)
					across_x = true
				else:
					spill = Vector3(p.x + 0.5, 0.0, float(well.position.y) if d.y < 0 else float(well.position.y + well.size.y))
					across_x = false
	var sheet := MeshInstance3D.new()
	var sheet_box := BoxMesh.new()
	var low := -RECESS + 0.2
	var high := RIM + 0.24
	sheet_box.size = Vector3(0.05, high - low, 0.86) if across_x else Vector3(0.86, high - low, 0.05)
	sheet.mesh = sheet_box
	sheet.material_override = water
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var out := Vector3(0.14 if spill.x <= mid.x else -0.14, 0.0, 0.0) if across_x else Vector3(0.0, 0.0, 0.14 if spill.z <= mid.z else -0.14)
	sheet.position = spill + out + Vector3(0, (high + low) / 2.0, 0)
	sheet.visible = false
	root.add_child(sheet)
	# the run down the channel, grown south from its head
	var origin := Vector3(INF, 0, INF)
	for rect: Rect2i in recess:
		origin.x = minf(origin.x, float(rect.position.x))
		origin.z = minf(origin.z, float(rect.position.y))
	var verts := PackedVector3Array()
	for rect: Rect2i in recess:
		for p in _tiles(rect):
			var a := Vector3(p.x - origin.x, 0, p.y - origin.z)
			verts.append_array([a, a + Vector3(1, 0, 0), a + Vector3(1, 0, 1), a, a + Vector3(1, 0, 1), a + Vector3(0, 0, 1)])
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var run_mesh := ArrayMesh.new()
	run_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var run := MeshInstance3D.new()
	run.mesh = run_mesh
	run.material_override = water
	run.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	run.position = Vector3(origin.x, low, origin.z)
	run.visible = false
	root.add_child(run)
	# the foam where the sheet lands
	var splash := MeshInstance3D.new()
	var foam := CylinderMesh.new()
	foam.top_radius = 0.44
	foam.bottom_radius = 0.5
	foam.height = 0.04
	foam.radial_segments = 12
	splash.mesh = foam
	splash.material_override = water
	splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	splash.position = spill + out * 3.0 + Vector3(0, low + 0.02, 0)
	splash.visible = false
	root.add_child(splash)
	return {"root": root, "jet": jet, "mouth": Vector3(mid.x, RIM, mid.z), "sheet": sheet, "run": run,
		"splash": splash, "time": 0.0}


## How much of the water is running, 0 (still) to 1 (full): the geyser leaps, the sheet tips over the kerb, and the
## channel fills from its head down to the room's edge.
static func pour(w: Dictionary, amount: float, delta := 0.0) -> void:
	var a := clampf(amount, 0.0, 1.0)
	var grow := smoothstep(0.0, 0.4, a)
	var height := 2.1 * grow
	var jet: MeshInstance3D = w["jet"]
	jet.visible = grow > 0.02
	jet.scale = Vector3(1.0, maxf(0.02, height), 1.0)
	jet.position = w["mouth"] + Vector3(0, height / 2.0 - 0.1, 0)
	var sheet: MeshInstance3D = w["sheet"]
	sheet.visible = a > 0.28
	var fill := smoothstep(0.2, 0.95, a)
	var run: MeshInstance3D = w["run"]
	run.visible = fill > 0.02
	run.scale.z = maxf(0.02, fill)
	var splash: MeshInstance3D = w["splash"]
	splash.visible = fill > 0.7
	w["time"] = float(w.get("time", 0.0)) + float(delta) if delta > 0.0 else float(w.get("time", 0.0)) + 0.016
	splash.scale = Vector3.ONE * (0.85 + 0.15 * sin(float(w["time"]) * 9.0))


static func _slab(parent: Node3D, at: Vector3, size: Vector3, colour: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = RoomBuilder.plain_material(colour)
	mi.position = at
	parent.add_child(mi)
	return mi


static func _rect(v) -> Rect2i:
	return Rect2i(int(v[0]), int(v[1]), int(v[2]), int(v[3]))


static func _tiles(r: Rect2i) -> Array:
	var out := []
	for y in range(r.position.y, r.position.y + r.size.y):
		for x in range(r.position.x, r.position.x + r.size.x):
			out.append(Vector2i(x, y))
	return out
