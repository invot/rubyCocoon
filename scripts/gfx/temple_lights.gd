extends RefCounted
## The temples' lights: KayKit's wall torch, standing torch and candles (tools/import/import_kaykit.gd --hoard), each with a
## small glowing flame and, where asked, a warm light. The temples are dark (world.gd _build_room); these are what
## light them. Lights cast no shadows, and a room keeps to a handful of them for the Mobile renderer.

const DIR := "res://assets/props/kaykit_hoard_"
const FLAME := Color("#ffb04a")
const TORCH_SCALE := 1.45
## where the wall torch's basket is in its own mesh (the wall behind it at -z), at scale 1
const BASKET := Vector3(0.0, 0.4, 0.035)
## the standing torch: its torch head's scale, where the head sits on the post, and its light
const STAND_SCALE := 1.45
const STAND_HEAD_Y := 0.98
const STAND_LIGHT := Color("#ffb45e")
const STAND_ENERGY := 1.8
const STAND_REACH := 5.5
## a live fire's two flames (fire): the drop's colour, its golden heart's colour, and the drop's glow (the heart glows a
## little stronger)
const FIRE_OUTER := Color("#ff8a2c")
const FIRE_INNER := Color("#ffe08a")
const FIRE_GLOW := 2.4

static var _meshes := {}
static var _flame_mat: StandardMaterial3D
static var _flame_mesh: SphereMesh
static var _stand_cache: ArrayMesh
static var _stand_mats := {}
static var _fire_mesh: ArrayMesh
static var _fire_mats := {}


static func piece(name: String) -> Mesh:
	if not _meshes.has(name):
		_meshes[name] = load(DIR + name + ".res") if ResourceLoader.exists(DIR + name + ".res") else null
	return _meshes[name]


## A torch on a wall: at `at` (on the wall's face, at the height of its foot), leaning out along `out`. With `lit`, a
## warm light of `energy` reaching `reach`.
static func wall_torch(at: Vector3, out: Vector3, lit := true, energy := 1.3, reach := 5.0) -> Node3D:
	var root := Node3D.new()
	root.position = at
	root.basis = Basis.looking_at(-out, Vector3.UP)
	var mi := MeshInstance3D.new()
	mi.mesh = piece("torch_mounted")
	mi.scale = Vector3.ONE * TORCH_SCALE
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	var top := BASKET * TORCH_SCALE
	root.add_child(flame(top + Vector3(0, 0.05, 0), 0.11))
	if lit:
		root.add_child(light(top + Vector3(0, 0.25, 0.25), energy, reach))
	return root


## A standing torch: a wooden post with iron bands on a stone foot, KayKit's torch head on top, a live flame and, with
## `lit`, a warm light at the flame that pools on the floor round it. `at` is the post's foot on the floor.
static func standing_torch(at: Vector3, lit := true, energy := STAND_ENERGY, reach := STAND_REACH) -> Node3D:
	var root := Node3D.new()
	root.name = "StandingTorch"
	root.position = at
	var stand := MeshInstance3D.new()
	stand.name = "Stand"
	stand.mesh = _stand_mesh()
	stand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(stand)
	var head := MeshInstance3D.new()
	head.name = "Head"
	head.mesh = piece("torch_mounted")
	head.scale = Vector3.ONE * STAND_SCALE
	head.position = Vector3(0, STAND_HEAD_Y, 0.0)
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(head)
	var basket := Vector3(0, STAND_HEAD_Y + BASKET.y * STAND_SCALE, BASKET.z * STAND_SCALE)
	var fires := fire(basket + Vector3(0, -0.07, 0.02), 0.30)
	for f in fires:
		root.add_child(f)
	var l: OmniLight3D = null
	if lit:
		l = light(basket + Vector3(0, 0.26, 0.04), energy, reach)
		l.name = "Light"
		l.light_color = STAND_LIGHT
		l.omni_attenuation = 1.1
		l.light_specular = 0.25
		root.add_child(l)
	root.ready.connect(_burn.bind(fires, l, energy))
	return root


## Sets a standing torch burning: its flame licks up and settles and its light breathes, each torch a little out of step.
static func _burn(fires: Array, l: OmniLight3D, energy: float) -> void:
	var at := (fires[0] as Node3D).global_position if not fires.is_empty() else Vector3.ZERO
	var phase := fposmod(at.x * 0.37 + at.z * 0.61, 1.0) * 0.45
	for i in fires.size():
		var f: MeshInstance3D = fires[i]
		var base: Vector3 = f.scale
		var tw := f.create_tween().set_loops()
		tw.tween_interval(phase * (0.35 if i == 0 else 0.6))
		tw.tween_property(f, "scale", base * Vector3(0.9, 1.16, 0.9), 0.34 + 0.06 * i).set_trans(Tween.TRANS_SINE)
		tw.tween_property(f, "scale", base, 0.42 + 0.05 * i).set_trans(Tween.TRANS_SINE)
	if l != null:
		var lt := l.create_tween().set_loops()
		lt.tween_interval(phase)
		lt.tween_property(l, "light_energy", energy * 0.86, 0.4).set_trans(Tween.TRANS_SINE)
		lt.tween_property(l, "light_energy", energy * 1.06, 0.46).set_trans(Tween.TRANS_SINE)
		lt.tween_property(l, "light_energy", energy, 0.34).set_trans(Tween.TRANS_SINE)


## A live fire's flame at `at` (its foot): a soft drop in `outer` with a heart in `inner`, unshaded and glowing, the
## drop at `glow` and the heart a little stronger. Both are effects ("untextured_fx").
static func fire(at: Vector3, size: float, outer := FIRE_OUTER, inner := FIRE_INNER, glow := FIRE_GLOW) -> Array:
	if _fire_mesh == null:
		_fire_mesh = _flame_drop()
	var key := "%s/%s/%.2f" % [outer.to_html(false), inner.to_html(false), glow]
	if not _fire_mats.has(key):
		var mats: Array[StandardMaterial3D] = []
		for i in 2:
			var c := outer if i == 0 else inner
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = c
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = glow + (0.8 if i == 1 else 0.0)
			mats.append(m)
		_fire_mats[key] = mats
	var mats: Array = _fire_mats[key]
	var out := []
	for i in 2:
		var s := size if i == 0 else size * 0.58
		var f := MeshInstance3D.new()
		f.name = "Flame" if i == 0 else "Heart"
		f.mesh = _fire_mesh
		f.material_override = mats[i]
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.add_to_group("untextured_fx")
		# (the golden heart sits proud of the drop's front, towards the camera)
		f.position = at + (Vector3.ZERO if i == 0 else Vector3(0, 0.055, 0.085))
		f.scale = Vector3(s, s * 1.9, s)
		out.append(f)
	return out


## A flame's drop, a unit tall from its foot: round below, drawn up to a soft point.
static func _flame_drop() -> ArrayMesh:
	var prof := [Vector2(0.0, 0.0), Vector2(0.3, 0.06), Vector2(0.48, 0.22), Vector2(0.48, 0.4), Vector2(0.36, 0.6),
		Vector2(0.2, 0.8), Vector2(0.07, 0.94), Vector2(0.0, 1.0)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 10
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		for j in prof.size() - 1:
			var p: Vector2 = prof[j]
			var q: Vector2 = prof[j + 1]
			var v00 := Vector3(cos(a0) * p.x, p.y, sin(a0) * p.x)
			var v10 := Vector3(cos(a1) * p.x, p.y, sin(a1) * p.x)
			var v01 := Vector3(cos(a0) * q.x, q.y, sin(a0) * q.x)
			var v11 := Vector3(cos(a1) * q.x, q.y, sin(a1) * q.x)
			# (clockwise seen from outside: the front faces)
			for v in [v00, v11, v01, v00, v10, v11]:
				st.set_normal(Vector3(v.x, 0.3, v.z).normalized())
				st.add_vertex(v)
	return st.commit()


## The standing torch's post, stone foot and iron bands in one mesh: wood on surface 0, trimmed stone and iron on
## surface 1 (vertex-coloured).
static func _stand_mesh() -> ArrayMesh:
	if _stand_cache != null:
		return _stand_cache
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_cyl(wood, Vector3(0, 0.57, 0), 0.06, 0.082, 0.82, 10)
	var trim := SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := Color("#655d78")
	var iron := Color("#453e38")
	_add_cyl(trim, Vector3(0, 0.08, 0), 0.17, 0.24, 0.16, 12, stone)
	_add_cyl(trim, Vector3(0, 0.19, 0), 0.13, 0.16, 0.06, 12, stone.darkened(0.12))
	_add_cyl(trim, Vector3(0, 0.30, 0), 0.082, 0.085, 0.06, 10, iron)
	_add_cyl(trim, Vector3(0, 0.80, 0), 0.072, 0.076, 0.055, 10, iron)
	_add_cyl(trim, Vector3(0, 0.955, 0), 0.092, 0.078, 0.07, 10, iron)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, wood.commit_to_arrays())
	mesh.surface_set_material(0, _stand_mat(true))
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, trim.commit_to_arrays())
	mesh.surface_set_material(1, _stand_mat(false))
	_stand_cache = mesh
	return mesh


## One capped cylinder's side and top, in `col`, added to `st`.
static func _add_cyl(st: SurfaceTool, center: Vector3, top_r: float, bottom_r: float, height: float, sides: int, col := Color.WHITE) -> void:
	var y0 := center.y - height * 0.5
	var y1 := center.y + height * 0.5
	var slope := (bottom_r - top_r) / maxf(height, 0.001)
	for i in sides:
		var a0 := TAU * float(i) / sides
		var a1 := TAU * float(i + 1) / sides
		var c0 := Vector3(cos(a0), 0.0, sin(a0))
		var c1 := Vector3(cos(a1), 0.0, sin(a1))
		var p00 := Vector3(center.x + c0.x * bottom_r, y0, center.z + c0.z * bottom_r)
		var p10 := Vector3(center.x + c1.x * bottom_r, y0, center.z + c1.z * bottom_r)
		var p01 := Vector3(center.x + c0.x * top_r, y1, center.z + c0.z * top_r)
		var p11 := Vector3(center.x + c1.x * top_r, y1, center.z + c1.z * top_r)
		var n0 := Vector3(c0.x, slope, c0.z).normalized()
		var n1 := Vector3(c1.x, slope, c1.z).normalized()
		for v in [[p00, n0], [p11, n1], [p01, n0], [p00, n0], [p10, n1], [p11, n1]]:
			st.set_color(col)
			st.set_normal(v[1])
			st.add_vertex(v[0])
		if top_r > 0.0:
			var top := Vector3(center.x, y1, center.z)
			for v in [[top, Vector3.UP], [p01, Vector3.UP], [p11, Vector3.UP]]:
				st.set_color(col)
				st.set_normal(v[1])
				st.add_vertex(v[0])


## The standing torch's wood (surface 0) or its trimmed stone and iron (surface 1), with a soft surface texture.
static func _stand_mat(wood: bool) -> StandardMaterial3D:
	var key := "wood" if wood else "trim"
	if _stand_mats.has(key):
		return _stand_mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/surfaces/%s.png" % ("wood_board_v" if wood else "soft"))
	m.albedo_color = Color("#9a6b42") if wood else Color.WHITE
	m.vertex_color_use_as_albedo = not wood
	m.roughness = 0.85 if wood else 0.75
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_triplanar = true
	m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3.ONE * (1.6 if wood else 2.0)
	_stand_mats[key] = m
	return m


## A candle (`kind`: "candle_lit", "candle_triple", "candle_thin_lit", "candle_melted") standing at `at`; `flames` are
## where its wicks are, in its own space; with `energy` > 0, a small warm light over it.
## `size` stretches it: x and z its thickness, y its height (the flame keeps to the candle's thickness).
static func candle(kind: String, at: Vector3, yaw := 0.0, size := Vector3.ONE, energy := 0.0, reach := 2.6) -> Node3D:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = yaw
	var m := piece(kind)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.scale = size
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	if m != null:
		var top := m.get_aabb().end.y * size.y
		var thick := (size.x + size.z) / 2.0
		root.add_child(flame(Vector3(0, top + 0.02, 0), 0.05 * clampf(thick, 0.7, 1.4)))
		if energy > 0.0:
			root.add_child(light(Vector3(0, top + 0.3, 0), energy, reach))
	return root


## A bundle of `count` candles standing together round `at`, every one a different height and thickness, tallest
## towards the middle; with `energy` > 0, one warm light over the bundle.
static func bundle(at: Vector3, count: int, rng: RandomNumberGenerator, energy := 0.0, reach := 3.0) -> Node3D:
	var root := Node3D.new()
	root.position = at
	var heights := []
	for i in count:
		heights.append(lerpf(0.45, 1.75, float(i) / maxf(1.0, count - 1)) + rng.randf_range(-0.08, 0.08))
	heights.reverse()
	var turn := rng.randf() * TAU
	var tallest := 0.0
	for i in count:
		var h: float = heights[i]
		var thick := rng.randf_range(0.75, 1.6)
		var kind := "candle_thin_lit" if thick < 1.05 else "candle_lit"
		if kind == "candle_lit":
			thick *= 0.75
			h *= 0.75
		# the tallest in the middle, the rest round it, shorter going out
		var r := 0.0 if i == 0 else 0.07 + 0.045 * i
		var a := turn + i * 2.39996
		var p := Vector3(cos(a) * r, 0.0, sin(a) * r)
		root.add_child(candle(kind, p, rng.randf() * TAU, Vector3(thick, h, thick)))
		tallest = maxf(tallest, piece(kind).get_aabb().end.y * h if piece(kind) != null else 0.0)
	if energy > 0.0:
		root.add_child(light(Vector3(0, tallest + 0.35, 0), energy, reach))
	return root


## A small flame: a soft glowing drop.
static func flame(at: Vector3, size: float) -> MeshInstance3D:
	if _flame_mat == null:
		_flame_mat = StandardMaterial3D.new()
		_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flame_mat.albedo_color = FLAME.lightened(0.2)
		_flame_mat.emission_enabled = true
		_flame_mat.emission = FLAME
		_flame_mat.emission_energy_multiplier = 3.0
		_flame_mesh = SphereMesh.new()
		_flame_mesh.radius = 0.5
		_flame_mesh.height = 1.0
		_flame_mesh.radial_segments = 8
		_flame_mesh.rings = 4
	var f := MeshInstance3D.new()
	f.mesh = _flame_mesh
	f.material_override = _flame_mat
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.position = at + Vector3(0, size * 0.4, 0)
	f.scale = Vector3(size, size * 1.8, size)
	return f


static func light(at: Vector3, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = Color("#ffbe78")
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	l.light_specular = 0.3
	return l
