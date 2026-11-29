extends RefCounted
## Stage T7 of the town look-pass pipeline (docs/visual_overhaul/look-pass.md): draw the painterly reprojected units
## baked by look_pass.gd (T1b/T4) and polish_bake.gd (T6) in place of the generated ground, cliffs, street furniture
## and building shells.
##
## Nothing here authors geometry: the original meshes are only hidden once a baked unit with the same map fingerprint
## exists, so an absent, stale or failed bake leaves the town exactly as it was. Collision, doors, people, beasts,
## glass, signs' lettering, water, foliage and interactive props are untouched.

const Key = preload("res://scripts/gfx/polish_key.gd")

## Towns with a painted unit set. (Cocoon Cove is the pilot.)
const TOWNS := ["caccoon"]
## The baked texture is read as a plain image, so a fresh bake needs no editor import step.
const MATERIALS := "material"

static var enabled := not ("--no-polish" in OS.get_cmdline_user_args())
static var _towns := {}
static var _units := {}
static var _materials := {}
static var _warned := {}


## The baked units of `map_id`, or {} when the town has none, the manifest is stale, or T7 is off.
static func units_for(map_id: String, _map: Dictionary) -> Dictionary:
	if not enabled:
		return {}
	if _units.has(map_id):
		return _units[map_id]
	var found := {}
	var current := Key.fingerprint_for(map_id)
	for town: String in TOWNS:
		var data := _town(town)
		var entry = data.get("maps", {}).get(map_id, {})
		if not entry is Dictionary or entry.is_empty():
			continue
		var stored := String(entry.get("fingerprint", ""))
		if stored == "" or stored != current:
			if not _warned.has(town):
				_warned[town] = true
				push_warning("The painted town in assets/polish/%s is from other map data or builders: rerun the look pass and polish_bake." % town)
			continue
		found = entry.get("units", {})
		found["_town"] = town
		print("polish: %s from assets/polish/%s: %d baked unit(s)" % [map_id, town, found.size() - 1])
		break
	_units[map_id] = found
	return found


static func _town(town: String) -> Dictionary:
	if _towns.has(town):
		return _towns[town]
	var path := Key.dir_for(town) + "manifest.json"
	var data = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
	if not data is Dictionary:
		data = {}
	_towns[town] = data
	return data


static func _material(unit: Dictionary) -> Material:
	var path := String(unit.get("texture", ""))
	if path == "":
		return null
	if _materials.has(path):
		return _materials[path]
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if img == null:
		return null
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.metallic_specular = 0.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# The paint was made from flat, unlit views, so there is no sun in it to double. Keep the material lit: the town's
	# real sun, cast shadows and ambient give the painted surfaces their form back (an unshaded bake reads flat).
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.metallic_specular = 0.15
	# A UV atlas packs unrelated charts side by side; mipmaps average across those neighbours and turn a stone wall
	# into a patchwork of roof and glass colours. Filter linearly, without mips, so every chart keeps its own paint.
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_materials[path] = mat
	return mat


static func _spawn(unit: Dictionary, parent: Node3D, xf: Transform3D) -> MeshInstance3D:
	var mesh := load(String(unit.get("mesh", ""))) as Mesh
	var mat := _material(unit)
	if mesh == null or mat == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "Polish_" + String(unit.get("key", "unit"))
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.set_meta("polish_baked", true)
	parent.add_child(mi)
	return mi


static func _xf(unit: Dictionary) -> Transform3D:
	var t: Array = unit.get("transform", [])
	if t.size() < 12:
		return Transform3D()
	return Transform3D(Basis(Vector3(t[3], t[4], t[5]), Vector3(t[6], t[7], t[8]), Vector3(t[9], t[10], t[11])),
		Vector3(t[0], t[1], t[2]))


## Replaces every fully baked 16x16 ground/cliff chunk and the street furniture standing on it. A chunk that runs
## past the map's edge (the terrain's margin) has no baked unit and keeps its generated mesh.
static func dress_terrain(world, map_id: String) -> void:
	if world == null or map_id == "" or world.get("interior"):
		return
	var units := units_for(map_id, world.map)
	if units.is_empty():
		return
	var chunks := {}
	for k: String in units:
		if k.begins_with("_") or not units[k] is Dictionary:
			continue
		var u: Dictionary = units[k]
		if String(u.get("kind", "")) == "chunk":
			chunks[k] = u
	if chunks.is_empty():
		return
	var w := int(world.map["w"])
	var h := int(world.map["h"])
	var spawns := {}
	var spawn_rects: Array[Rect2] = []
	var street := []
	for gi: GeometryInstance3D in world.find_children("*", "MeshInstance3D", true, false):
		var mi := gi as MeshInstance3D
		if mi == null:
			continue
		if mi.has_meta("polish_street"):
			street.append(mi)
			continue
		if not mi.has_meta("polish_kind"):
			continue
		var rect: Rect2i = mi.get_meta("polish_rect")
		if rect.position.x < 0 or rect.position.y < 0 or rect.end.x > w or rect.end.y > h:
			continue
		var subs := _sub_rects(rect)
		var complete := true
		for r: Rect2i in subs:
			var key := "chunk_%d_%d" % [r.position.x / Key.CHUNK, r.position.y / Key.CHUNK]
			if not chunks.has(key):
				complete = false
				break
		if not complete:
			continue
		mi.hide()
		for r: Rect2i in subs:
			var key := "chunk_%d_%d" % [r.position.x / Key.CHUNK, r.position.y / Key.CHUNK]
			if spawns.has(key):
				continue
			var u: Dictionary = chunks[key]
			if _spawn(u, world, _xf(u)) != null:
				spawns[key] = true
				var ur: Array = u.get("rect", [])
				if ur.size() >= 4:
					spawn_rects.append(Rect2(float(ur[0]), float(ur[1]), float(ur[2]), float(ur[3])))
	print("polish: %s: %d baked chunk(s) drawn" % [map_id, spawns.size()])
	# street furniture is merged into its chunk's bake: hide it only where that chunk now draws
	for mi: MeshInstance3D in street:
		var p := Vector2(mi.global_position.x, mi.global_position.z)
		for r: Rect2 in spawn_rects:
			if r.grow(0.75).has_point(p):
				mi.hide()
				break


static func _sub_rects(rect: Rect2i) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	var z := rect.position.y
	while z < rect.end.y:
		var x := rect.position.x
		while x < rect.end.x:
			out.append(Rect2i(x, z, mini(Key.CHUNK, rect.end.x - x), mini(Key.CHUNK, rect.end.y - z)))
			x += Key.CHUNK
		z += Key.CHUNK
	return out


## Replaces a building's opaque shell with its baked painterly mesh. Glass, lettering, glows and anything that moves
## stay live, and the original meshes are hidden only if the bake can actually be drawn.
static func dress_building(world, map_id: String, f: Dictionary) -> void:
	if world == null or map_id == "" or world.get("interior"):
		return
	var node: Node3D = f.get("node")
	if not is_instance_valid(node):
		return
	var units := units_for(map_id, world.map)
	if units.is_empty():
		return
	var b: Dictionary = f["b"]
	var interior := String(b.get("interior", ""))
	var index := int(interior.get_slice("#", 1)) if "#" in interior else -1
	var key := "building_%d" % index if index >= 0 else "scenery_%d_%d" % [int(b.get("x", 0)), int(b.get("y", 0))]
	var unit = units.get(key, {})
	if not unit is Dictionary or unit.is_empty():
		return
	var mat := _material(unit)
	var mesh := load(String(unit.get("mesh", ""))) as Mesh
	if mat == null or mesh == null:
		return
	# the baked vertices are local to this node
	var spawn_xf := Transform3D()
	var hidden := []
	for gi: GeometryInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var mi := gi as MeshInstance3D
		if mi == null or mi.has_meta("polish_baked") or not _opaque(mi):
			continue
		if _moving(world, node, mi):
			continue
		hidden.append(mi)
	var mi := MeshInstance3D.new()
	mi.name = "Polish_" + key
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = spawn_xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.set_meta("polish_baked", true)
	node.add_child(mi)
	for old: MeshInstance3D in hidden:
		old.hide()
	var meshes: Array = f.get("meshes", [])
	meshes.append(mi)
	f["meshes"] = meshes


static func _opaque(mi: MeshInstance3D) -> bool:
	if mi.mesh == null:
		return false
	var any := false
	for s in mi.mesh.get_surface_count():
		var mat := mi.get_active_material(s)
		if mat is BaseMaterial3D:
			if (mat as BaseMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				continue
			if (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
		any = true
	return any


static func _moving(world, root: Node, mi: MeshInstance3D) -> bool:
	var n: Node = mi
	while n != null:
		if n.has_meta("polish_skip") or n.has_meta("spin") or n.has_meta("bob"):
			return true
		for list in [world.get("spinners"), world.get("bobbers")]:
			if list is Array:
				for e in list:
					var target = e[0] if e is Array and e.size() > 0 else e
					if is_instance_valid(target) and target == n:
						return true
		n = n.get_parent()
	return false
