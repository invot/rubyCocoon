extends RefCounted
## People, PS1/PS2 style: the hero and the townsfolk are the "townfolk collection" kit's people (scripts/gfx/
## townfolk.gd, baked by tools/import/import_townfolk.gd), all on the one skeleton, posed and walked here bone by bone:
## walking, running, standing about, talking (set_talking), sitting (set_pose "sit") and kneeling (set_pose "kneel").
##
## build(look) dresses a person for a look (see Townfolk.outfit): look "model" "tf<n>" is that person outright; face
## "hero" is the hero in the body and colours the character creator gave them; anyone else is one of the everyday
## townsfolk who suits the look's outfit, hair and hat, in its colours. A look may also put a waistcoat ("vest"), a
## gold star ("star") and a moustache ("mustache") on them. The same look always gives the same person.
## Rig: Person > Body (rotate for facing) > the townsperson, scaled from the kit's metres. Faces +Z.

const Townfolk = preload("res://scripts/gfx/townfolk.gd")
const VProps = preload("res://scripts/gfx/voxel_props.gd")
## Game units per kit metre: the townsfolk stand about 1.5 tall, a little shorter than the doors.
const SCALE := 0.86
## The kit's heads are huge (a toddler's proportions): drawn this much smaller.
const HEAD_SCALE := 0.86
## How far out from the sides the arms hang (the sideways part of their direction, against 1 down): clear of a
## round tummy.
const ARM_OUT := 0.36
## The kit's legs against the long legs this walk was first tuned for: its distances (how far the hips dip and a
## foot lifts) shrink to suit.
const LEGS := 0.62
## The kit's people all share a skeleton, so its measurements (see _rig) are worked out once.
const RIG_ID := "townfolk"
## Kneeling on one knee (a beaten trainer, set_pose "kneel"): how far forward the lowered thigh leans and the raised
## one points (radians from straight down), and how high the lowered knee stands off the floor (game units).
const KNEEL_DOWN := 0.15
const KNEEL_UP := 1.5
const KNEEL_PAD := 0.045

## A trainer's weapon in battle (item_db.gd WEAPONS): held ready between hits (set_ready), and used (set_action).
## Poses give each arm [how far it's raised forward, the elbow's bend, how far out to the side] (radians, as the walk
## swings them), the chest's turn (+ to the person's left), how low the hips sink, and which way the weapon points from
## the hand (in the person's own space: +x their left, +y up, +z ahead). The slingshot is in the left hand, the
## boomerang and the bat in the right.
const READY := {
	"slingshot": {"l": Vector3(1.45, 0.1, 0.08), "r": Vector3(1.3, 2.0, -0.3), "twist": 0.12, "crouch": 0.0,
		"dir": Vector3(0.0, 1.0, 0.25)},
	"boomerang": {"l": Vector3(0.35, 0.35, 0.05), "r": Vector3(1.55, 1.9, 0.6), "twist": -0.25, "crouch": 0.01,
		"dir": Vector3(-0.2, 1.0, -0.2)},
	"bat": {"l": Vector3(1.15, 1.6, -0.45), "r": Vector3(1.3, 1.9, 0.25), "twist": -0.45, "crouch": 0.03,
		"dir": Vector3(-0.25, 0.8, -0.5)},
	# a fishing rod (set_ready "rod" while fishing): in both hands together in front, the left just above the right,
	# angled up and out over the water (the arms turned well in, as the kit's arms are short)
	"rod": {"l": Vector3(1.0, 1.0, -1.5), "r": Vector3(0.7, 1.3, -1.35), "twist": 0.0, "crouch": 0.01,
		"dir": Vector3(0.0, 0.85, 1.0)},
}
## A use's keys: [seconds in, the pose then (what it leaves out, and null, is the ready pose)].
const ACTIONS := {
	# the slingshot: the band let go, the right hand snapping forward, then drawing back again
	"throw": [[0.0, null], [0.05, {"r": Vector3(1.4, 0.3, 0.0), "twist": 0.18}], [0.14, {"r": Vector3(1.4, 0.4, 0.0), "twist": 0.18}],
		[0.34, null]],
	# the boomerang: drawn further back, then flung side-arm with the chest turning through
	"boomerang": [[0.0, null], [0.07, {"r": Vector3(1.5, 2.2, 0.85), "twist": -0.45}], [0.16, {"r": Vector3(1.45, 0.3, -0.3), "twist": 0.4}],
		[0.24, {"r": Vector3(1.2, 0.5, -0.35), "twist": 0.35}], [0.42, null]],
	# and caught again, the hand reaching up for it
	"catch": [[0.0, null], [0.08, {"r": Vector3(1.75, 0.6, 0.3), "twist": 0.0}], [0.16, {"r": Vector3(1.7, 0.8, 0.3), "twist": 0.0}],
		[0.3, null]],
	# the bat: loaded back, swept round level in front (meeting the target as it points ahead), and followed through
	"swing": [[0.0, null], [0.07, {"twist": -0.65, "dir": Vector3(-0.6, 0.6, -0.5)}],
		[0.13, {"l": Vector3(1.35, 0.5, 0.2), "r": Vector3(1.35, 0.6, -0.2), "twist": 0.2, "crouch": 0.05, "dir": Vector3(-0.1, 0.1, 1.0)}],
		[0.19, {"l": Vector3(1.35, 0.45, 0.35), "r": Vector3(1.35, 0.55, -0.4), "twist": 0.75, "crouch": 0.04, "dir": Vector3(0.45, 0.05, 0.9)}],
		[0.28, {"l": Vector3(1.3, 0.7, 0.4), "r": Vector3(1.2, 0.8, -0.45), "twist": 0.85, "dir": Vector3(0.95, 0.2, -0.1)}],
		[0.46, null]],
	# the rod: swung back over the shoulder, flicked forward to send the line out, and settling again
	"cast": [[0.0, null], [0.2, {"l": Vector3(1.9, 1.5, -1.3), "r": Vector3(1.6, 1.8, -1.2), "twist": -0.15, "dir": Vector3(0.0, 1.0, -0.5)}],
		[0.34, {"l": Vector3(1.3, 0.6, -1.5), "r": Vector3(1.0, 0.9, -1.35), "twist": 0.1, "dir": Vector3(0.0, 0.3, 1.0)}],
		[0.65, null]],
	# striking as the float dips: the rod jerked up and back, leaning into it
	"strike": [[0.0, null], [0.1, {"l": Vector3(1.5, 1.2, -1.45), "r": Vector3(1.2, 1.5, -1.3), "twist": 0.0, "crouch": -0.01,
		"dir": Vector3(0.0, 1.0, 0.2)}], [0.4, {"l": Vector3(1.45, 1.2, -1.45), "r": Vector3(1.15, 1.5, -1.3), "dir": Vector3(0.0, 1.0, 0.3)}],
		[0.7, null]],
	# each turn of the reel: a tug, the rod lifting a little
	"reel": [[0.0, null], [0.08, {"l": Vector3(1.2, 1.1, -1.5), "r": Vector3(0.9, 1.4, -1.35), "dir": Vector3(0.0, 1.0, 0.55)}],
		[0.32, null]],
}
## How long the fishing rod is from the hand to its tip (the kit's metres: see _hold), and how far its butt runs back
## behind the hand.
const ROD_LEN := 1.45
const ROD_BUTT := 0.18
## When in a use the stone or boomerang leaves the hand, or the bat meets the target (seconds in).
const ACTION_HIT := {"throw": 0.05, "boomerang": 0.15, "catch": 0.0, "swing": 0.13}

static var _rigs := {}
## Cap badges made so far (see _badge), by shop.
static var _badges := {}


## Builds a rig. Children: Body (rotate for facing) > the townsperson.
static func build(look: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Person"
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	_dress_body(root, look)
	if look.get("critter", "") == "mole":
		preload("res://scripts/gfx/mole_model.gd").dress(root)
	elif look.get("critter", "") == "beaver":
		preload("res://scripts/gfx/beaver_model.gd").dress(root)
	animate(root, 0.0, 0.0, 0.0)
	return root


## How much bigger or smaller than the rest a look is drawn (its "scale"; the hero's name can make it shorter, see
## GameState.hero_look). The whole person is scaled, so the walk stays in proportion.
static func _size(rig: Node3D, look: Dictionary) -> void:
	rig.scale = Vector3.ONE * float(look.get("scale", 1.0))


## Dresses a rig for a look, again on the same rig if it changes (the character creator): who they are and the
## colours they wear.
static func dress(rig: Node3D, look: Dictionary) -> void:
	var o := Townfolk.outfit(look)
	_size(rig, look)
	if rig.has_meta("parts") and rig.get_meta("parts") == o["parts"]:
		var model: Node3D = rig.get_node("Body").get_child(0)
		var mat := Townfolk.material(o["colours"])
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = mat
		return
	_dress_body(rig, look)
	animate(rig, 0.0, 0.0, 0.0)


static func _dress_body(rig: Node3D, look: Dictionary) -> void:
	var body: Node3D = rig.get_node("Body")
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	var o := Townfolk.outfit(look)
	_size(rig, look)
	if look.get("outfit") == "suit":
		# Keep the actor's face and hair, fitting plain long sleeves and trousers under the vest.
		var kinds: Array = Townfolk.data()["parts"]
		var head_parts: Array = o.parts.filter(func(id) -> bool: return kinds[int(id)]["kind"] in ["head", "hair"])
		var tailoring := {"body": "female", "shirt_style": 5, "pants_style": 7, "shoes_style": 5}
		o.parts = Townfolk._hero_clothes(tailoring, o.person, head_parts)
		o.colours["trim"] = o.colours["top"]
		o.colours["bottom_trim"] = o.colours["bottom"]
	var model := Townfolk.assemble(o["parts"], o["colours"])
	model.scale = Vector3.ONE * SCALE
	body.add_child(model)
	rig.set_meta("model", RIG_ID)
	rig.set_meta("person", o["person"])
	rig.set_meta("parts", o["parts"])
	var sk: Skeleton3D = model.get_node(model.get_meta("skeleton"))
	rig.set_meta("skeleton", sk)
	var head := sk.find_bone(model.get_meta("bones")["head"])
	sk.set_bone_pose_scale(head, Vector3.ONE * HEAD_SCALE)
	# a uniform cap's badge (look "logo": a shop whose sign it shows), on the head so it nods and turns with it
	if look.get("cap", false) and look.has("logo"):
		var att := BoneAttachment3D.new()
		att.bone_name = model.get_meta("bones")["head"]
		sk.add_child(att)
		var badge := MeshInstance3D.new()
		badge.mesh = _badge(String(look["logo"]))
		badge.position = Townfolk.CAP_BADGE - Townfolk.fit(Townfolk.BONES[head][2])
		badge.rotation.x = Townfolk.CAP_BADGE_TILT
		att.add_child(badge)


	# a sheriff's waistcoat (look "vest": its colour), buttoned over the shirt on the chest so it moves with it
	if look.has("vest"):
		var vest_at := sk.find_bone("chest")
		if vest_at >= 0:
			var v_att := BoneAttachment3D.new()
			v_att.bone_name = "chest"
			sk.add_child(v_att)
			var vest := MeshInstance3D.new()
			vest.mesh = _vest(Color(look["vest"]))
			# the mesh is modelled in the body's own metres, so cancel the bone's rest height and let it sit as drawn
			vest.position = -Townfolk.fit(Townfolk.BONES[vest_at][2])
			v_att.add_child(vest)
			if look.has("tie"):
				var collar := MeshInstance3D.new()
				collar.mesh = _shirt_and_tie(Color(look["tie"]))
				vest.add_child(collar)

	# a sheriff's star (look "star": its colour), pinned on the chest so it moves with it
	if look.has("star"):
		var chest_at := sk.find_bone("chest")
		if chest_at >= 0:
			var star_att := BoneAttachment3D.new()
			star_att.bone_name = "chest"
			sk.add_child(star_att)
			var star := MeshInstance3D.new()
			star.mesh = _star(Color(look["star"]))
			star.position = SHERIFF_STAR_AT - Townfolk.fit(Townfolk.BONES[chest_at][2])
			star.rotation.y = SHERIFF_STAR_TURN
			star_att.add_child(star)

	# a moustache (look "mustache": its colour), under the nose, on the head so it nods and turns with it
	if look.has("mustache"):
		var head_at := sk.find_bone(model.get_meta("bones")["head"])
		if head_at >= 0:
			var m_att := BoneAttachment3D.new()
			m_att.bone_name = model.get_meta("bones")["head"]
			sk.add_child(m_att)
			var m := MeshInstance3D.new()
			m.mesh = _mustache(Color(look["mustache"]))
			m.position = SHERIFF_MUSTACHE_AT - Townfolk.fit(Townfolk.BONES[head_at][2])
			m_att.add_child(m)

	# a robe's emblem (look "emblem": a shop whose sign it shows, in "emblem_colour"), on the chest so it moves with it
	if look.has("emblem"):
		var att2 := BoneAttachment3D.new()
		att2.bone_name = model.get_meta("bones").get("chest", "chest")
		sk.add_child(att2)
		var em := MeshInstance3D.new()
		em.mesh = _emblem(String(look["emblem"]), Color(look.get("emblem_colour", "#f0c050")))
		var chest := sk.find_bone(String(att2.bone_name))
		em.position = EMBLEM_AT - Townfolk.fit(Townfolk.BONES[chest][2]) if chest >= 0 else EMBLEM_AT
		att2.add_child(em)


## Where a robe's emblem sits: on the front of the robe, below the chest (metres, as baked: see Townfolk.fit).
const EMBLEM_AT := Vector3(0, 0.66, 0.222)
## A sheriff's star: on the left breast of the chest (metres, as baked: see Townfolk.fit), turned a little outwards
## with the curve of the ribs (radians), and a drooping moustache under the nose (metres, as baked). The meshes are
## built in the kit's own metres, so both scale with the person.
const SHERIFF_STAR_AT := Vector3(0.112, 0.832, 0.214)
const SHERIFF_STAR_TURN := 0.12
const SHERIFF_MUSTACHE_AT := Vector3(0, 1.262, 0.352)
## Sheriff's waistcoats, stars and moustaches made so far, by colour (see _vest, _star, _mustache).
static var _vests := {}
static var _stars := {}
static var _moustaches := {}


## A waistcoat: a closed shell round the torso, its top edge dipping to a V of shirt at the neck, with buttons down
## the front (baked metres, as the kit parts: see Townfolk.fit).
static func _vest(col: Color) -> Mesh:
	var key := col.to_html()
	if _vests.has(key):
		return _vests[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# a shell round the torso, its top edge dipping to a V at the neck where the shirt shows
	var ring := [
		Vector3(0.062, 0.875, 0.202), Vector3(0.155, 0.94, 0.204), Vector3(0.212, 0.95, 0.11),
		Vector3(0.215, 0.95, -0.09), Vector3(0.145, 0.95, -0.17), Vector3(0.0, 0.95, -0.178),
		Vector3(-0.145, 0.95, -0.17), Vector3(-0.215, 0.95, -0.09), Vector3(-0.212, 0.95, 0.11),
		Vector3(-0.155, 0.94, 0.204), Vector3(-0.062, 0.875, 0.202)]
	var y0 := 0.605
	var zc := 0.005
	var n := ring.size()
	var inner := func(p: Vector3) -> Vector3:
		return Vector3(p.x * 0.93, p.y, zc + (p.z - zc) * 0.93)
	for i in n:
		var t0: Vector3 = ring[i]
		var t1: Vector3 = ring[(i + 1) % n]
		var b0 := Vector3(t0.x, y0, t0.z)
		var b1 := Vector3(t1.x, y0, t1.z)
		var i0: Vector3 = inner.call(t0)
		var i1: Vector3 = inner.call(t1)
		var ib0 := Vector3(i0.x, y0, i0.z)
		var ib1 := Vector3(i1.x, y0, i1.z)
		var e := t1 - t0
		var nrm := Vector3(e.z, 0, -e.x).normalized()
		if nrm.dot((t0 + t1) * 0.5 - Vector3(0, 0, zc)) < 0:
			nrm = -nrm
		_quad(st, b0, b1, t1, t0, nrm)
		_quad(st, t0, t1, i1, i0, Vector3.UP)
		_quad(st, ib1, ib0, b0, b1, Vector3.DOWN)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.8
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := st.commit()
	mesh.surface_set_material(0, m)
	# brass buttons down the buttoned front, a second surface of their own metal
	var bs := SurfaceTool.new()
	bs.begin(Mesh.PRIMITIVE_TRIANGLES)
	for by in [0.66, 0.725, 0.79]:
		_box(bs, Vector3(0, by, 0.208), Vector3(0.026, 0.026, 0.014))
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color("#c8a860")
	bm.metallic = 0.25
	bm.roughness = 0.45
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bs.set_material(bm)
	bs.commit(mesh)
	_vests[key] = mesh
	return mesh


## Shirt front and knotted tie above the waistcoat buttons, in the same baked metres.
static func _shirt_and_tie(col: Color) -> Mesh:
	var mesh := ArrayMesh.new()
	for shirt in [true, false]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var mat := StandardMaterial3D.new()
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color("#fff6e7") if shirt else col
		st.set_material(mat)
		if shirt:
			_face(st, Vector3(-0.145, 0.96, 0.215), Vector3(0, 0.77, 0.215), Vector3(0.145, 0.96, 0.215), Vector3.BACK)
		else:
			_box(st, Vector3(0, 0.927, 0.227), Vector3(0.061, 0.061, 0.022), PI / 4)
			_quad(st, Vector3(-0.019, 0.90, 0.23), Vector3(-0.044, 0.775, 0.23),
				Vector3(0.044, 0.775, 0.23), Vector3(0.019, 0.90, 0.23), Vector3.BACK)
			_face(st, Vector3(-0.044, 0.775, 0.23), Vector3(0, 0.735, 0.23), Vector3(0.044, 0.775, 0.23), Vector3.BACK)
		st.commit(mesh)
	return mesh


## A five-pointed star, raised in the middle: a gold badge for a look with a "star".
static func _star(col: Color) -> Mesh:
	var key := col.to_html()
	if _stars.has(key):
		return _stars[key]
	var outer := 0.076
	var inner := 0.031
	var depth := 0.014
	var pts := []
	for i in 10:
		var r := outer if i % 2 == 0 else inner
		var a := -PI / 2.0 + TAU * i / 10.0
		pts.append(Vector2(cos(a) * r, sin(a) * r))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in [1.0, -1.0]:
		var n := Vector3(0, 0, face)
		for i in 10:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % 10]
			_face(st, Vector3(0, 0, depth * face), Vector3(a.x, a.y, depth * face), Vector3(b.x, b.y, depth * face), n)
	for i in 10:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % 10]
		var out := Vector3(a.y - b.y, b.x - a.x, 0).normalized()
		_quad(st, Vector3(a.x, a.y, -depth), Vector3(b.x, b.y, -depth), Vector3(b.x, b.y, depth), Vector3(a.x, a.y, depth), out)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = 0.15
	m.roughness = 0.45
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := st.commit()
	mesh.surface_set_material(0, m)
	_stars[key] = mesh
	return mesh


## A drooping horseshoe moustache: a bar under the nose and two ends hanging past the mouth.
static func _mustache(col: Color) -> Mesh:
	var key := col.to_html()
	if _moustaches.has(key):
		return _moustaches[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0, 0, 0), Vector3(0.12, 0.056, 0.03))
	_box(st, Vector3(-0.084, -0.018, 0.002), Vector3(0.14, 0.05, 0.03), 0.5)
	_box(st, Vector3(0.084, -0.018, 0.002), Vector3(0.14, 0.05, 0.03), -0.5)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.85
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := st.commit()
	mesh.surface_set_material(0, m)
	_moustaches[key] = mesh
	return mesh


## A box of `size` centred on `at`, turned `turn` radians about z, as triangles (see _star, _mustache).
static func _box(st: SurfaceTool, at: Vector3, size: Vector3, turn := 0.0) -> void:
	var h := size * 0.5
	var rot := Basis(Vector3(0, 0, 1), turn)
	var faces := [
		[Vector3(0, 0, 1), Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)],
		[Vector3(0, 0, -1), Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z)],
		[Vector3(1, 0, 0), Vector3(h.x, -h.y, h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z)],
		[Vector3(-1, 0, 0), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z)],
		[Vector3(0, 1, 0), Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z)],
		[Vector3(0, -1, 0), Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z)],
	]
	for f in faces:
		var n: Vector3 = rot * f[0]
		_face(st, at + rot * f[1], at + rot * f[2], at + rot * f[3], n)
		_face(st, at + rot * f[1], at + rot * f[3], at + rot * f[4], n)


static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	for v in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(v)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	_face(st, a, b, c, n)
	_face(st, a, c, d, n)
## Robe emblems made so far (see _emblem), by shop and colour.
static var _emblems := {}


## A robe's emblem: the picture from the shop's sign (voxel_props.gd plaque_path) alone, cut out in one colour, a
## flat square facing +z.
static func _emblem(shop: String, col: Color) -> Mesh:
	var key := shop + col.to_html()
	if _emblems.has(key):
		return _emblems[key]
	var src := (load(VProps.plaque_path(shop)) as Texture2D).get_image()
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	const SIZE := 128
	src.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	# (the sign's field colour, above its picture: everything inside the ring that differs from it is the picture)
	var field := src.get_pixel(SIZE / 2, SIZE * 15 / 100)
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(col, 0.0))
	for y in SIZE:
		for x in SIZE:
			if Vector2(x - SIZE / 2, y - SIZE / 2).length() > SIZE * 0.375:
				continue
			var px := src.get_pixel(x, y)
			var off := maxf(absf(px.r - field.r), maxf(absf(px.g - field.g), absf(px.b - field.b)))
			img.set_pixel(x, y, Color(col, clampf((off - 0.1) * 6.0, 0.0, 1.0)))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.metallic = 0.4
	m.roughness = 0.45
	var q := QuadMesh.new()
	q.size = Vector2(0.32, 0.32)
	q.material = m
	_emblems[key] = q
	return q


## A cap's badge: the shop's round sign, a flat square facing +z.
static func _badge(shop: String) -> Mesh:
	if _badges.has(shop):
		return _badges[shop]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(VProps.plaque_path(shop))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.roughness = 0.9
	var q := QuadMesh.new()
	q.size = Vector2(0.24, 0.24)
	q.material = m
	_badges[shop] = q
	return q


## Turns a person to look along `dir` (any of the eight ways); smooth: over a moment, as they're animated (see
## animate), rather than at once.
static func face(rig: Node3D, dir: Vector2i, smooth := false) -> void:
	face_yaw(rig, atan2(float(dir.x), float(dir.y)) if dir != Vector2i.ZERO else 0.0, smooth)


static func face_yaw(rig: Node3D, ang: float, smooth := false) -> void:
	var body: Node3D = rig.get_node("Body")
	body.set_meta("yaw_to", ang)
	if not smooth:
		body.rotation.y = ang


## Whether a person sits ("sit": on a seat `seat` game units off the ground, its front the way they face), kneels
## ("kneel": down on one knee, head bowed and a hand on the other knee, catching their breath: beaten, not hurt) or
## stands ("": standing about, or walking). They settle into it over a moment (see animate); at_once: straight away.
static func set_pose(rig: Node3D, pose: String, seat := 0.36, at_once := false) -> void:
	rig.set_meta("pose", pose)
	rig.set_meta("seat", seat)
	if at_once:
		rig.set_meta("sit_w", 1.0 if pose == "sit" else 0.0)
		rig.set_meta("kneel_w", 1.0 if pose == "kneel" else 0.0)


static func pose_of(rig: Node3D) -> String:
	return String(rig.get_meta("pose", ""))


## Close the painted eyes on this one posed rig. Shared meshes and wardrobe materials stay unchanged. Worried: a
## troubled sleep (the prologue's dream coming on): the brows raised towards the middle and the smile painted out
## for a small downturned mouth.
static func sleeping_eyes(rig: Node3D, worried := false) -> void:
	for part in rig.find_children("*", "MeshInstance3D", true, false):
		var instance := part as MeshInstance3D
		if not instance.mesh is ArrayMesh:
			continue
		var original: ArrayMesh = instance.mesh
		var copy := ArrayMesh.new()
		var bounds := {}
		var brows := {}
		var mouth := Rect2()
		var has_mouth := false
		var face_vertices := PackedVector3Array()
		for surface in original.get_surface_count():
			var arrays := original.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var slots: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
			var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			for i in slots.size():
				if int(slots[i].x + 0.5) != 3:
					continue
				var side := signi(roundi(vertices[i].x * 1000))
				var rect: Rect2 = bounds.get(side, Rect2(Vector2(vertices[i].x, vertices[i].y), Vector2.ZERO))
				bounds[side] = rect.expand(Vector2(vertices[i].x, vertices[i].y))
			for i in slots.size():
				var side := signi(roundi(vertices[i].x * 1000))
				if bounds.has(side) and vertices[i].z > 0.15 and (bounds[side] as Rect2).grow(0.045).has_point(Vector2(vertices[i].x, vertices[i].y)):
					face_vertices.append(vertices[i])
					slots[i] = Vector2(1, 1)
			if worried and not bounds.is_empty():
				var eyes: Rect2 = bounds.values()[0]
				for r in bounds.values():
					eyes = eyes.merge(r)
				for i in slots.size():
					var at := Vector2(vertices[i].x, vertices[i].y)
					if vertices[i].z <= 0.15:
						continue
					var slot := int(slots[i].x + 0.5)
					# a brow (townfolk.gd _fix_eyes: the hair's slot at 0.85, in the eye line's dark)
					var over_eye := at.y > eyes.get_center().y and at.y < eyes.end.y + 0.09 and absf(at.x) < eyes.end.x + 0.03
					if slot == 2 and absf(slots[i].y - 0.85) < 0.03 and over_eye and i < colours.size() and colours[i].get_luminance() < 0.08:
						var side := signi(roundi(vertices[i].x * 1000))
						brows[side] = (brows[side] as Rect2).expand(at) if brows.has(side) else Rect2(at, Vector2.ZERO)
						slots[i] = Vector2(1, 1)
						face_vertices.append(vertices[i])
					# the mouth: the kit's own paint below and between the eyes
					elif slot == 0 and absf(at.x) < eyes.end.x and at.y < eyes.position.y and at.y > eyes.position.y - 0.16:
						mouth = mouth.expand(at) if has_mouth else Rect2(at, Vector2.ZERO)
						has_mouth = true
						slots[i] = Vector2(1, 1)
						face_vertices.append(vertices[i])
			arrays[Mesh.ARRAY_TEX_UV2] = slots
			copy.add_surface_from_arrays(original.surface_get_primitive_type(surface), arrays, [], {}, original.surface_get_format(surface))
			copy.surface_set_material(surface, original.surface_get_material(surface))
		instance.mesh = copy
		if bounds.is_empty():
			continue
		var sk: Skeleton3D = rig.get_meta("skeleton")
		var lids := BoneAttachment3D.new()
		lids.bone_name = "head"
		sk.add_child(lids)
		var head_rest := sk.get_bone_global_rest(sk.find_bone("head")).affine_inverse()
		var painter = load("res://scripts/story/prison_stage.gd").new()
		for side in bounds:
			var rect: Rect2 = bounds[side]
			var lid := []
			for i in 9:
				var t := float(i) / 8.0
				lid.append(Vector2(lerpf(rect.position.x, rect.end.x, t), rect.get_center().y - 0.02 + sin(t * PI) * 0.01))
			_face_line(lids, painter, lid, face_vertices, head_rest, "40313d", 0.004)
			if worried:
				# the brow over this eye, its inner end (towards the nose) lifted
				var brow: Rect2 = brows.get(side, Rect2(rect.position.x, rect.end.y + 0.03, rect.size.x, 0.0))
				var inner := brow.position.x if side > 0 else brow.end.x
				var outer := brow.end.x if side > 0 else brow.position.x
				var y := brow.get_center().y
				var line := []
				for i in 7:
					var t := float(i) / 6.0
					line.append(Vector2(lerpf(outer, inner, t), y - 0.012 + t * 0.028 - sin(t * PI) * 0.003))
				_face_line(lids, painter, line, face_vertices, head_rest, "40313d", 0.0045)
		if worried and has_mouth:
			# a small, downturned mouth: its corners lower than its middle
			var c := mouth.get_center()
			var half := minf(mouth.size.x * 0.5, 0.03)
			var line := []
			for i in 7:
				var t := float(i) / 6.0
				line.append(Vector2(c.x - half + 2.0 * half * t, c.y - 0.004 + sin(t * PI) * 0.008))
			_face_line(lids, painter, line, face_vertices, head_rest, "6a3440", 0.004)
		painter.free()


## A painted line on the face, drawn as thin strokes through `points` (the face's x, y; each sat just on the face's
## surface there, found from the nearest of `face_vertices`), riding the head bone (on `holder`).
static func _face_line(holder: Node3D, painter, points: Array, face_vertices: PackedVector3Array, head_rest: Transform3D,
		colour: String, radius: float) -> void:
	var previous := Vector3.ZERO
	for i in points.size():
		var point: Vector2 = points[i]
		var distance := INF
		var depth := 0.15
		for vertex in face_vertices:
			var d := point.distance_squared_to(Vector2(vertex.x, vertex.y))
			if d < distance:
				distance = d
				depth = vertex.z
		var at := head_rest * Vector3(point.x, point.y, depth + 0.002)
		if i > 0:
			var stroke := CylinderMesh.new()
			stroke.top_radius = radius
			stroke.bottom_radius = radius
			stroke.height = previous.distance_to(at) + 0.003
			stroke.radial_segments = 8
			var line = painter.piece(holder, stroke, (previous + at) * 0.5, Vector3.ONE, colour)
			line.quaternion = Quaternion(Vector3.UP, (at - previous).normalized())
		previous = at


## Whether a person is talking: gesturing as they speak, nodding along (sitting or standing).
static func set_talking(rig: Node3D, on: bool, at_once := false) -> void:
	rig.set_meta("talking", on)
	if at_once:
		rig.set_meta("talk_w", 1.0 if on else 0.0)


## How far up a ladder one whole climbing cycle carries a person (game units): each foot steps up two rungs (the well's
## ladders have a rung every 0.24, well_cave.gd ladder), the feet taking turns, so a foot lands on every rung.
const CLIMB_STEP := 0.48
## The part of a climbing cycle a foot (and the opposite hand) holds its rung, before reaching up for the next one.
const CLIMB_HOLD := 0.72
## How far the body leans in to a steep ladder (radians); in to a leaning one, further, towards its rungs.
const CLIMB_LEAN := 0.2


## Whether a person is on a ladder, facing it: climbing it, the hands reach up for the rungs and the knees come up to
## step onto them, one side and then the other (the left hand with the right foot), head tipped up to look where
## they're going (`up`) or down over their shoulder at the way down. They settle into it over a moment (see
## animate). While climbing, animate's `phase` counts the height climbed: a whole turn every CLIMB_STEP, going down
## as they climb down (climb_phase), so the hands and feet hold their rungs instead of sliding along them. `slope`:
## how steeply the ladder leans (rise over run), so a raised foot lands further in on a leaning ladder.
static func set_climb(rig: Node3D, on: bool, up := true, slope := 1.6, at_once := false) -> void:
	rig.set_meta("climbing", on)
	rig.set_meta("climb_up", up)
	rig.set_meta("climb_slope", maxf(slope, 0.3))
	if at_once:
		rig.set_meta("climb_w", 1.0 if on else 0.0)


## The climbing phase (radians) after climbing `rise` (game units; negative going down), for animate.
static func climb_phase(rise: float) -> float:
	return rise * TAU / CLIMB_STEP


## How far a person reaches out with their right hand, 0 (not at all) to 1 (arm straight out ahead, hand open), as
## whoever drives them sets it from moment to moment (the intro's Vexmora calling up a ghost).
static func set_reach(rig: Node3D, w: float) -> void:
	rig.set_meta("reach_w", clampf(w, 0.0, 1.0))


## A trainer takes up a weapon and holds it ready ("slingshot", "boomerang" or "bat"; "" puts it away), settling into
## the stance over a moment (see READY); at_once: straight away.
static func set_ready(rig: Node3D, weapon: String, at_once := false) -> void:
	rig.set_meta("ready", weapon)
	if weapon != "":
		rig.set_meta("ready_kind", weapon)
		_hold(rig, weapon)
	if at_once:
		rig.set_meta("ready_w", 1.0 if weapon != "" else 0.0)


## A trainer uses their weapon once (see ACTIONS: "throw", "boomerang", "catch", "swing"), starting now on the clock
## animate runs on (or at `start` on it).
static func set_action(rig: Node3D, kind: String, start := -1.0) -> void:
	rig.set_meta("act", kind)
	rig.set_meta("act_t", clock(rig) if start < 0.0 else start)


## Shows or hides the weapon in the hand (a boomerang in flight isn't in it).
static func show_weapon(rig: Node3D, on: bool) -> void:
	var prop: Node3D = (rig.get_meta("weapon_prop") if rig.has_meta("weapon_prop") else null)
	if prop != null and is_instance_valid(prop):
		prop.set_meta("shown", on)


## Where the weapon in the hand is now (its grip), in world space; the rig's own position if it holds none.
static func weapon_point(rig: Node3D) -> Vector3:
	var prop: Node3D = (rig.get_meta("weapon_prop") if rig.has_meta("weapon_prop") else null)
	if prop != null and is_instance_valid(prop) and prop.is_inside_tree():
		return prop.global_position
	return rig.global_position + Vector3.UP * hand_height()


## Where the tip of the fishing rod in the hand is now, in world space (where the line leaves it); null if it holds
## none.
static func rod_tip(rig: Node3D) -> Variant:
	var prop: Node3D = (rig.get_meta("weapon_prop") if rig.has_meta("weapon_prop") else null)
	if prop == null or not is_instance_valid(prop) or not prop.is_inside_tree() or not prop.visible:
		return null
	var tip := prop.get_node_or_null("Tip") as Node3D
	return tip.global_position if tip != null else null


## The clock a person's animation runs on when animate isn't given one (offset per person).
static func clock(rig: Node3D) -> float:
	return Time.get_ticks_msec() / 1000.0 + float(rig.get_instance_id() % 1000) * 0.61


## The weapon a person holds, made the first time (a slingshot's fork, a boomerang, a bat), on the skeleton; animate
## puts it in the hand each frame.
static func _hold(rig: Node3D, weapon: String) -> void:
	var old: Node3D = (rig.get_meta("weapon_prop") if rig.has_meta("weapon_prop") else null)
	if old != null and is_instance_valid(old):
		if String(old.get_meta("kind", "")) == weapon:
			return
		old.queue_free()
	var sk: Skeleton3D = (rig.get_meta("skeleton") if rig.has_meta("skeleton") else null)
	if sk == null:
		return
	var prop := Node3D.new()
	prop.name = "Weapon"
	prop.set_meta("kind", weapon)
	prop.set_meta("shown", true)
	prop.visible = false
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#b9824e") if weapon != "boomerang" else Color("#d9a066")
	wood.roughness = 0.75
	if weapon == "rod":
		wood.albedo_color = Color("#8a5a32")
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#5a3a22") if weapon != "boomerang" else Color("#2f86b4")
	dark.roughness = 0.8
	# (the kit's skeleton is in its own metres; the person is drawn SCALE of that)
	var add := func(mesh: Mesh, mat: Material, xf: Transform3D) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.transform = xf
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		prop.add_child(mi)
	match weapon:
		"rod":
			# a long tapering pole, a cork grip round the hand and a little reel just ahead of it; "Tip" is where the
			# line leaves it
			var pole := CylinderMesh.new()
			pole.top_radius = 0.007
			pole.bottom_radius = 0.02
			pole.height = ROD_LEN + ROD_BUTT
			pole.radial_segments = 8
			pole.rings = 1
			add.call(pole, wood, Transform3D(Basis.IDENTITY, Vector3(0, (ROD_LEN - ROD_BUTT) / 2.0, 0)))
			var cork := StandardMaterial3D.new()
			cork.albedo_color = Color("#d2a878")
			cork.roughness = 0.9
			var grip := CylinderMesh.new()
			grip.top_radius = 0.027
			grip.bottom_radius = 0.03
			grip.height = 0.3
			grip.radial_segments = 8
			add.call(grip, cork, Transform3D(Basis.IDENTITY, Vector3(0, -0.02, 0)))
			var reel := CylinderMesh.new()
			reel.top_radius = 0.045
			reel.bottom_radius = 0.045
			reel.height = 0.035
			reel.radial_segments = 10
			add.call(reel, dark, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0, 0.17, -0.055)))
			var tip := Node3D.new()
			tip.name = "Tip"
			tip.position = Vector3(0, ROD_LEN, 0)
			prop.add_child(tip)
		"bat":
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.055
			cyl.bottom_radius = 0.026
			cyl.height = 0.78
			cyl.radial_segments = 10
			cyl.rings = 1
			add.call(cyl, wood, Transform3D(Basis.IDENTITY, Vector3(0, 0.33, 0)))
			var knob := CylinderMesh.new()
			knob.top_radius = 0.034
			knob.bottom_radius = 0.034
			knob.height = 0.03
			knob.radial_segments = 10
			add.call(knob, dark, Transform3D(Basis.IDENTITY, Vector3(0, -0.07, 0)))
			var grip := CylinderMesh.new()
			grip.top_radius = 0.03
			grip.bottom_radius = 0.03
			grip.height = 0.16
			grip.radial_segments = 10
			add.call(grip, dark, Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0)))
		"boomerang":
			var arm := BoxMesh.new()
			arm.size = Vector3(0.07, 0.3, 0.022)
			for s in [-1.0, 1.0]:
				var b := Basis(Vector3.BACK, s * 0.85)
				add.call(arm, wood, Transform3D(b, b * Vector3(0, 0.13, 0)))
			var band := BoxMesh.new()
			band.size = Vector3(0.075, 0.05, 0.026)
			add.call(band, dark, Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0)))
		_:
			var stick := BoxMesh.new()
			stick.size = Vector3(0.035, 0.16, 0.035)
			add.call(stick, wood, Transform3D(Basis.IDENTITY, Vector3(0, 0.04, 0)))
			for s in [-1.0, 1.0]:
				var b := Basis(Vector3.BACK, s * 0.5)
				add.call(stick, wood, Transform3D(b.scaled(Vector3(1, 0.75, 1)), Vector3(s * 0.04, 0.17, 0)))
			var bandm := BoxMesh.new()
			bandm.size = Vector3(0.15, 0.012, 0.012)
			add.call(bandm, dark, Transform3D(Basis.IDENTITY, Vector3(0, 0.22, 0)))
	sk.add_child(prop)
	rig.set_meta("weapon_prop", prop)


## The weapon pose now (see READY, ACTIONS): {w (how much of it), l, r, twist, crouch, dir}, or {} for none.
static func _weapon_pose(rig: Node3D, t: float, ready_w: float) -> Dictionary:
	var kind := String(rig.get_meta("ready_kind", ""))
	var act := String(rig.get_meta("act", ""))
	var at := t - float(rig.get_meta("act_t", -100.0))
	var keys: Array = ACTIONS.get(act, [])
	var acting := not keys.is_empty() and at >= 0.0 and at < float(keys.back()[0])
	if (ready_w <= 0.0 and not acting) or not READY.has(kind):
		return {}
	var base: Dictionary = READY[kind]
	var pose := base.duplicate()
	pose["w"] = ready_w
	if acting:
		var i := 0
		while i < keys.size() - 2 and at >= float(keys[i + 1][0]):
			i += 1
		var a: Dictionary = base.merged(keys[i][1] if keys[i][1] != null else {}, true)
		var b: Dictionary = base.merged(keys[i + 1][1] if keys[i + 1][1] != null else {}, true)
		var u := smoothstep(0.0, 1.0, clampf((at - float(keys[i][0])) / maxf(0.001, float(keys[i + 1][0]) - float(keys[i][0])), 0.0, 1.0))
		for k in ["l", "r", "dir"]:
			pose[k] = (a[k] as Vector3).lerp(b[k], u)
		for k in ["twist", "crouch"]:
			pose[k] = lerpf(float(a[k]), float(b[k]), u)
		# (a use without the stance blends in from the person's own arms, and back)
		var end := float(keys.back()[0])
		pose["w"] = maxf(ready_w, minf(smoothstep(0.0, 0.05, at), 1.0 - smoothstep(end - 0.1, end, at)))
	return pose


## Puts the weapon in its hand, pointing the way the pose says.
static func _place_weapon(rig: Node3D, sk: Skeleton3D, r: Dictionary, pose: Dictionary) -> void:
	var prop: Node3D = (rig.get_meta("weapon_prop") if rig.has_meta("weapon_prop") else null)
	if prop == null or not is_instance_valid(prop):
		return
	prop.visible = not pose.is_empty() and float(pose["w"]) > 0.5 and bool(prop.get_meta("shown", true))
	if not prop.visible:
		return
	var left := String(prop.get_meta("kind")) == "slingshot"
	var hand_i := sk.find_bone("l_hand" if left else "r_hand")
	if hand_i < 0:
		return
	var hand := sk.get_bone_global_pose(hand_i).origin
	var fore := sk.get_bone_global_pose(sk.get_bone_parent(hand_i)).origin
	var lat: Vector3 = r["lat"]
	var up: Vector3 = r["up"]
	var fwd: Vector3 = r["fwd"]
	var d: Vector3 = pose["dir"]
	var y := (lat * d.x + up * d.y + fwd * d.z).normalized()
	var grip := hand + (hand - fore).normalized() * 0.04
	if String(prop.get_meta("kind")) == "rod":
		# held in both hands, together in front, one above the other: the rod runs between them
		var other := sk.find_bone("l_hand")
		if other >= 0:
			var lh := sk.get_bone_global_pose(other).origin
			var lf := sk.get_bone_global_pose(sk.get_bone_parent(other)).origin
			grip = (grip + lh + (lh - lf).normalized() * 0.04) / 2.0
	var z := (fwd - y * fwd.dot(y))
	z = z.normalized() if z.length() > 0.05 else lat
	prop.transform = Transform3D(Basis(y.cross(z), y, z), grip)


## What posing a person's skeleton needs, worked out once from its rest pose, in the skeleton's own space (whatever
## its axes and units): the side-to-side axis the limbs swing about, and for each limb bone its index, its parent's
## rest rotation and its own; the arms also get the turn that lowers them from the kit's T pose to hang at the
## sides, just clear of the body and a touch forward.
static func _rig(rig: Node3D) -> Dictionary:
	var id: String = rig.get_meta("model")
	if _rigs.has(id):
		return _rigs[id]
	var sk: Skeleton3D = rig.get_meta("skeleton")
	var model: Node3D = rig.get_node("Body").get_child(0)
	var map: Dictionary = model.get_meta("bones")
	# the skeleton's axes as seen from the person (y up, facing +z)
	var basis := Basis.IDENTITY
	var n: Node = sk
	while n != model:
		basis = (n as Node3D).transform.basis * basis
		n = n.get_parent()
	var inv := basis.orthonormalized().inverse()
	var lat := (inv * Vector3.RIGHT).normalized()
	var down := (inv * Vector3.DOWN).normalized()
	var fwd := (inv * Vector3.BACK).normalized()
	var info := {"lat": lat, "up": -down, "fwd": fwd}
	var rot := func(i: int) -> Quaternion:
		return _global_rest(sk, i).basis.orthonormalized().get_rotation_quaternion() if i >= 0 else Quaternion.IDENTITY
	var bone := func(i: int) -> Dictionary:
		return {"i": i, "parent": rot.call(sk.get_bone_parent(i)), "local": sk.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()}
	var hips_i := sk.find_bone(map["hips"])
	var hips := _global_rest(sk, hips_i).origin
	for role in ["l_arm", "r_arm", "l_forearm", "r_forearm", "l_thigh", "r_thigh", "l_shin", "r_shin"]:
		info[role] = bone.call(sk.find_bone(map[role]))
	# the torso: the hips, then the chain of spine bones up to the head (posed in turn, each on the one below)
	info["hips"] = bone.call(hips_i)
	var head_i := sk.find_bone(map["head"])
	info["head"] = bone.call(head_i)
	var spine := []
	var j := sk.get_bone_parent(head_i)
	while j >= 0 and j != hips_i:
		spine.push_front(bone.call(j))
		j = sk.get_bone_parent(j)
	info["spine"] = spine
	for side in ["l", "r"]:
		var arm: int = info[side + "_arm"]["i"]
		var fore: int = info[side + "_forearm"]["i"]
		var a := _global_rest(sk, arm).origin
		var dir := (_global_rest(sk, fore).origin - a).normalized()
		var out := signf((a - hips).dot(lat))
		info[side + "_arm"]["out"] = out
		var hang := (down + lat * out * ARM_OUT + fwd * 0.03).normalized()
		info[side + "_arm"]["down"] = Quaternion(dir, hang)
	# the legs measured in the Body's space (y up, facing +z, standing on y = 0), to place the feet: where the hip and
	# ankle are, how long the thigh and shin are and how far forward each points at rest, the foot's length; the ankle
	# is the toe's parent (or the toe itself, if the foot is one bone)
	var to_body := model.transform
	var chain := Transform3D.IDENTITY
	n = sk
	while n != model:
		chain = (n as Node3D).transform * chain
		n = n.get_parent()
	to_body = to_body * chain
	for side in ["l", "r"]:
		var shin_i: int = info[side + "_shin"]["i"]
		var toe_i := sk.find_bone(map[side + "_foot"])
		var ank_i := sk.get_bone_parent(toe_i)
		if ank_i == shin_i or ank_i < 0:
			ank_i = toe_i
		var hip_p := to_body * _global_rest(sk, info[side + "_thigh"]["i"]).origin
		var knee_p := to_body * _global_rest(sk, shin_i).origin
		var ank_p := to_body * _global_rest(sk, ank_i).origin
		var toe_p := to_body * _global_rest(sk, toe_i).origin
		info[side + "_ankle"] = bone.call(ank_i)
		info[side + "_leg"] = {"hip": hip_p, "ankle": ank_p, "thigh": hip_p.distance_to(knee_p), "shin": knee_p.distance_to(ank_p),
			"a0": atan2(knee_p.z - hip_p.z, hip_p.y - knee_p.y), "s0": atan2(ank_p.z - knee_p.z, knee_p.y - ank_p.y),
			"foot": maxf(0.05, Vector2(toe_p.z - ank_p.z, toe_p.y - ank_p.y).length())}
	_rigs[id] = info
	return info


## A bone's rest transform in skeleton space, put together from the rests along its chain (asking the skeleton
## instead, before it is in the scene tree, leaves the first pose set on it unseen).
static func _global_rest(sk: Skeleton3D, i: int) -> Transform3D:
	var xf := Transform3D.IDENTITY
	while i >= 0:
		xf = sk.get_bone_rest(i) * xf
		i = sk.get_bone_parent(i)
	return xf


## Turns one bone by a rotation given in skeleton space, on top of its rest pose; the parent's skeleton-space
## rotation (rest, or as just posed) is passed in. Returns the bone's new skeleton-space rotation.
static func _turn(sk: Skeleton3D, bone: Dictionary, parent: Quaternion, by: Quaternion) -> Quaternion:
	var g: Quaternion = by * parent * bone["local"]
	sk.set_bone_pose_rotation(bone["i"], parent.inverse() * g)
	return g


## How people walk, after the animators' rules for a walk cycle. The cadence follows the speed and the stride lengthens
## with it (step_length), so a planted foot stays put instead of skating. Each foot follows its own path: the heel
## strikes with the toes up, the foot rolls flat, the heel peels up for the toe-off, then the foot swings through,
## lifting; the knee bends just enough for the leg to reach it. The hips (and so the head) stay at one height through
## the stride; they twist with the stride while the chest twists back; the arms swing against the legs and trail them a
## little, the forearms trailing the arms; the head stays level, looking ahead. A stroll (speed about 1.7) blends into
## the hero's jog (4.6: leaning in, a moment in the air between steps, elbows bent and pumping) and a sprint (7.8).
## Standing, a person breathes, shifts their weight and looks about; talking (set_talking), they gesture with one
## hand and then the other, nodding and tilting their head; sitting (set_pose), they settle onto their seat, hands on
## their knees; kneeling, they sink onto one knee, the other foot planted ahead, a hand on that knee, head bowed and
## shoulders heaving.
## That runs on `t` (seconds; by default the clock, offset per person so a crowd doesn't move in step), so call this
## every frame to see it; `t` also eases turns (face) and poses.
## phase: radians, a step every half turn (see phase_for); speed: game units a second, 0 standing.
static func animate(rig: Node3D, phase: float, speed: float, t := -1.0) -> void:
	if not rig.has_meta("skeleton"):
		return
	var sk: Skeleton3D = rig.get_meta("skeleton")
	var r := _rig(rig)
	var lat: Vector3 = r["lat"]
	var up: Vector3 = r["up"]
	var fwd: Vector3 = r["fwd"]
	var body: Node3D = rig.get_node("Body")
	if t < 0.0:
		t = Time.get_ticks_msec() / 1000.0 + float(rig.get_instance_id() % 1000) * 0.61
	# turning to a new facing: quickly, but not all at once
	var dt := clampf(t - float(rig.get_meta("clock", t)), 0.0, 0.1)
	rig.set_meta("clock", t)
	var yaw_to: float = body.get_meta("yaw_to", body.rotation.y)
	if dt <= 0.0 or absf(angle_difference(body.rotation.y, yaw_to)) < 0.02:
		body.rotation.y = yaw_to
	else:
		body.rotation.y = lerp_angle(body.rotation.y, yaw_to, 1.0 - exp(-dt * 18.0))
	# easing into and out of talking and sitting
	var pose := pose_of(rig)
	var talk_w := move_toward(float(rig.get_meta("talk_w", 0.0)), 1.0 if rig.get_meta("talking", false) else 0.0, dt * 3.0)
	var sit_w := move_toward(float(rig.get_meta("sit_w", 0.0)), 1.0 if pose == "sit" else 0.0, dt * 2.5)
	var kneel_w := move_toward(float(rig.get_meta("kneel_w", 0.0)), 1.0 if pose == "kneel" else 0.0, dt * 1.8)
	rig.set_meta("talk_w", talk_w)
	rig.set_meta("sit_w", sit_w)
	rig.set_meta("kneel_w", kneel_w)
	# (sinking down eases in and out)
	var kw := smoothstep(0.0, 1.0, kneel_w)
	# on a ladder (set_climb), taking hold of it
	var climb_w := move_toward(float(rig.get_meta("climb_w", 0.0)), 1.0 if rig.get_meta("climbing", false) else 0.0, dt * 5.0)
	rig.set_meta("climb_w", climb_w)
	var cw := smoothstep(0.0, 1.0, climb_w)
	var climb_lean := maxf(CLIMB_LEAN, 0.7 * (PI / 2.0 - atan(float(rig.get_meta("climb_slope", 1.6)))))
	# a weapon held ready (a battle), and its use: over the arms, the chest's turn and the knees
	var ready_w := move_toward(float(rig.get_meta("ready_w", 0.0)), 1.0 if String(rig.get_meta("ready", "")) != "" else 0.0, dt * 5.0)
	rig.set_meta("ready_w", ready_w)
	var wpose := _weapon_pose(rig, t, smoothstep(0.0, 1.0, ready_w)) if rig.has_meta("ready_kind") else {}
	var ww := float(wpose.get("w", 0.0)) * (1.0 - kw) * (1.0 - sit_w)
	speed = maxf(speed, 0.0) * (1.0 - sit_w) * (1.0 - kneel_w) * (1.0 - cw)
	# how much of a gait there is (0 standing), how much of it is a run, how much a sprint
	var m := clampf(speed / 1.2, 0.0, 1.0)
	var run := smoothstep(2.4, 4.2, speed)
	var sprint := smoothstep(4.6, 7.8, speed)
	var still := (1.0 - m) * (1.0 - cw)
	var breath := sin(t * 2.2)
	var shift := sin(t * 0.85) * (1.0 - talk_w * 0.5)
	# the part of each step a foot is on the ground, how far it travels back meanwhile, and how far ahead it lands
	var duty := lerpf(0.62, 0.36, run) - 0.06 * sprint
	var reach := 2.0 * duty * step_length(speed) * m
	var front := reach * lerpf(0.42, 0.34, run)
	var lift := lerpf(0.1, 0.3, run) * m * LEGS
	var heel := lerpf(0.3, 0.08, run)
	var toe_off := lerpf(0.55, 0.45, run)
	# where the left leg is in its cycle, 0 as its heel strikes; the right leg is half a cycle on
	var u := fposmod(phase / TAU, 1.0)
	# knees a little bent on the move, a little more to run; standing, shifting the weight dips the hips a touch
	var body_y := (-lerpf(0.012, 0.05, run) * m - 0.008 * still * (0.5 + 0.5 * shift)) * LEGS
	body_y -= float(wpose.get("crouch", 0.0)) * ww * LEGS
	# the head stays at one height through the stride: the hips ride as high as the planted foot lets them at its
	# furthest reach (landing ahead, or rolled onto its toes behind), all the way through, and the knees take up the
	# rest; holding them down only while a foot was planted made them jump up as it left the ground
	if m > 0.0:
		for side in ["l", "r"]:
			var leg: Dictionary = r[side + "_leg"]
			var long: float = (float(leg["thigh"]) + float(leg["shin"])) * 0.995
			var ankle: Vector3 = leg["ankle"]
			var hip: Vector3 = leg["hip"]
			for i in 9:
				var k := i / 8.0
				var toe := (-heel * (1.0 - smoothstep(0.0, 0.25, k)) + toe_off * smoothstep(0.6, 1.0, k)) * m
				var ty: float = ankle.y + float(leg["foot"]) * sin(maxf(toe, 0.0))
				var dz: float = ankle.z + front - reach * k - hip.z
				body_y = minf(body_y, ty + sqrt(maxf(0.0, long * long - dz * dz)) - hip.y)
	var feet := {}
	for side in ["l", "r"]:
		var leg: Dictionary = r[side + "_leg"]
		var w := fposmod(u + (0.0 if side == "l" else 0.5), 1.0)
		var z := 0.0
		var y := 0.0
		var toe := 0.0
		var planted := w < duty
		if planted:
			var k := w / duty
			z = front - reach * k
			toe = -heel * (1.0 - smoothstep(0.0, 0.25, k)) + toe_off * smoothstep(0.6, 1.0, k)
		else:
			var k := (w - duty) / (1.0 - duty)
			z = lerpf(front - reach, front, 0.5 - 0.5 * cos(PI * k))
			y = lift * sin(PI * pow(k, 0.75))
			toe = lerpf(toe_off, -heel, smoothstep(0.0, 0.8, k))
		toe *= m
		# rolling up onto the toes lifts the ankle
		y += float(leg["foot"]) * sin(maxf(toe, 0.0))
		var ankle: Vector3 = leg["ankle"]
		var hip: Vector3 = leg["hip"]
		var target := Vector2(ankle.z + z, ankle.y + y)
		if cw > 0.0:
			# on a ladder: the foot stands on its rung as the body climbs past it (sinking down beside the body), then
			# the knee comes up and it steps onto the rung above; the higher the rung, the further in it is
			var c := fposmod(u + (0.0 if side == "l" else 0.5), 1.0)
			var k := 1.0 - c / CLIMB_HOLD if c < CLIMB_HOLD else smoothstep(0.0, 1.0, (c - CLIMB_HOLD) / (1.0 - CLIMB_HOLD))
			var rise := CLIMB_STEP * CLIMB_HOLD * k
			var rung := Vector2(ankle.z + 0.05 + rise / float(rig.get_meta("climb_slope", 1.6)), ankle.y + 0.015 + rise)
			target = target.lerp(rung, cw)
			toe = lerpf(toe, 0.0, cw)
		feet[side] = [target, toe]
	# sitting: the hips come down onto the seat, a little back from the edge; kneeling, down over the lowered knee
	var seat := float(rig.get_meta("seat", 0.36))
	var hip_y: float = r["l_leg"]["hip"].y
	var kneel_hips: float = KNEEL_PAD + float(r["r_leg"]["thigh"]) * cos(KNEEL_DOWN)
	var hips_at := lerpf(lerpf(body_y, seat + 0.03 - hip_y, sit_w), kneel_hips - hip_y, kw)
	body.position = Vector3(0, hips_at, lerpf(0.0, -0.06, sit_w)).rotated(Vector3.UP, body.rotation.y)
	# the hips twist so the leg that lands leads; they dip on the side of the leg in the air
	var twist := -lerpf(0.11, 0.16, run) * m * cos(TAU * u)
	var roll := lerpf(0.045, 0.025, run) * m * sin(TAU * u) + 0.03 * still * shift * (1.0 - sit_w) * (1.0 - kw)
	# on a ladder the hips shift a little towards the foot on the higher rung
	roll += 0.05 * cw * sin(TAU * u)
	# talking: one hand comes up to make a point, then the other, a few seconds each
	var gest := t * 0.42 + float(rig.get_instance_id() % 7)
	var hand := fposmod(floorf(gest), 2.0)
	var beat := smoothstep(0.0, 0.25, fposmod(gest, 1.0)) * (1.0 - smoothstep(0.75, 1.0, fposmod(gest, 1.0))) * talk_w
	var posed := {}
	var hips: Dictionary = r["hips"]
	var g := _turn(sk, hips, hips["parent"], Quaternion(up, twist + 0.06 * beat * (1.0 if hand == 0.0 else -1.0)) * Quaternion(fwd, roll))
	posed[hips["i"]] = g
	# the chest leans into the pace and twists back past straight, so the shoulders turn against the hips; sitting
	# up straight, a little forward
	var lean := lerpf(0.06, 0.3, run) * m + 0.08 * sprint + breath * 0.025 * still + 0.08 * sit_w + 0.04 * talk_w * sin(t * 1.3)
	# kneeling: hunched over, catching their breath
	lean += kw * (0.4 + 0.045 * sin(t * 3.4))
	# climbing: leaning in to the ladder
	lean += cw * climb_lean
	var spine: Array = r["spine"]
	var each := 1.0 / maxf(1.0, spine.size())
	var chest_turn := float(wpose.get("twist", 0.0)) * ww
	for bone in spine:
		g = _turn(sk, bone, g, Quaternion(lat, lean * each) * Quaternion(up, (chest_turn - 1.5 * twist) * each) * Quaternion(fwd, -0.8 * roll * each))
		posed[bone["i"]] = g
	# the head keeps looking ahead, steady through the steps; talking, it nods along and tilts
	var head: Dictionary = r["head"]
	var nod := talk_w * (0.06 * sin(t * 4.1) * sin(t * 1.7) - 0.04) + 0.3 * kw
	# up a ladder, looking up it; down one, down past the feet
	nod += cw * (-0.3 if rig.get_meta("climb_up", true) else 0.3) - cw * 0.3 * climb_lean
	var look := sin(t * 0.53) * 0.14 * still * (1.0 - 0.7 * talk_w) * (1.0 - kw)
	_turn(sk, head, g, Quaternion(up, 0.5 * twist + look)
		* Quaternion(lat, -0.7 * lean + nod + sin(t * 1.1) * 0.02 * still) * Quaternion(fwd, 0.2 * roll + 0.07 * talk_w * sin(t * 0.9)))
	# each leg bent to reach its foot (the thigh and shin as a two-bone chain, in the Body's side view); sitting, the
	# thighs come forward along the seat and the shins hang down
	for side in ["l", "r"]:
		var leg: Dictionary = r[side + "_leg"]
		var thigh: Dictionary = r[side + "_thigh"]
		var shin: Dictionary = r[side + "_shin"]
		var target: Vector2 = feet[side][0]
		var hip: Vector3 = leg["hip"]
		var d := target - Vector2(hip.z, hip.y + body_y)
		var lt: float = leg["thigh"]
		var ls: float = leg["shin"]
		var dist := clampf(d.length(), absf(lt - ls) + 0.01, (lt + ls) * 0.999)
		var bend := PI - acos(clampf((lt * lt + ls * ls - dist * dist) / (2.0 * lt * ls), -1.0, 1.0))
		# how far forward the thigh and the shin point, from straight down
		var a := atan2(d.x, -d.y) + acos(clampf((lt * lt + dist * dist - ls * ls) / (2.0 * lt * dist), -1.0, 1.0))
		var s := a - bend
		var toe: float = feet[side][1]
		if sit_w > 0.0:
			# a knee a touch apart from the other, one foot a little ahead
			var sgn := 1.0 if side == "l" else -1.0
			a = lerpf(a, PI / 2.0 - 0.06, sit_w)
			s = lerpf(s, 0.08 + 0.1 * sgn * sin(t * 0.3), sit_w)
			toe = lerpf(toe, 0.0, sit_w)
		if kw > 0.0:
			# kneeling: the right knee down, its shin back along the floor and the foot flat behind; the left thigh
			# forward, its shin reaching down to the floor so the foot is planted ahead
			if side == "r":
				a = lerpf(a, KNEEL_DOWN, kw)
				s = lerpf(s, -PI / 2.0 - 0.2, kw)
				toe = lerpf(toe, 1.2, kw)
			else:
				var knee_y := kneel_hips - lt * cos(KNEEL_UP)
				a = lerpf(a, KNEEL_UP, kw)
				s = lerpf(s, acos(clampf((knee_y - float(leg["ankle"].y)) / ls, -1.0, 1.0)), kw)
				toe = lerpf(toe, 0.0, kw)
		var tg := _place_bone(sk, thigh, _posed_rot(sk, sk.get_bone_parent(thigh["i"]), posed),
			Quaternion(lat, -(a - float(leg["a0"]))) * thigh["parent"] * thigh["local"])
		var sg := _place_bone(sk, shin, tg, Quaternion(lat, -(s - float(leg["s0"]))) * shin["parent"] * shin["local"])
		var ank: Dictionary = r[side + "_ankle"]
		_place_bone(sk, ank, sg, Quaternion(lat, toe) * ank["parent"] * ank["local"])
	# arms swing against the legs, a little behind them, and as in life further back than forward (the swing centred a
	# little behind the hip); walking, the forearm lifts a little as the arm comes forward; a run bends the elbows to a
	# steady angle and swings from the shoulder less, the hands passing the hips, never reaching out in front
	# (the kit's arms are short: they swing a little further to show)
	var arm_amp := lerpf(0.32, 0.5, run) * m + 0.12 * sprint
	var arm_back := lerpf(0.06, 0.2, run) * m
	var ahead_part := lerpf(0.75, 0.6, run)
	var elbow := lerpf(0.18, 1.35, run) * m + 0.12 * still
	var arm_reach := float(rig.get_meta("reach_w", 0.0))
	for side in ["l", "r"]:
		var sgn := 1.0 if side == "l" else -1.0
		# 1 at the arm's furthest forward: the left arm leads as the right heel lands
		var ahead := -sgn * cos(TAU * (u - 0.06))
		var trail := -sgn * cos(TAU * (u - 0.14))
		var arm: Dictionary = r[side + "_arm"]
		var a_swing := arm_amp * ahead * (ahead_part if ahead > 0.0 else 1.0) - arm_back + sin(t * 2.2 + sgn) * 0.03 * still
		var bend := elbow + lerpf(0.22, 0.08, run) * m * maxf(0.0, trail)
		var spread := 0.0
		# sitting: hands on the knees
		a_swing = lerpf(a_swing, 0.75, sit_w)
		bend = lerpf(bend, 0.55, sit_w)
		spread -= 0.12 * sit_w
		# kneeling: the left hand on the raised knee, the right hanging down beside the lowered one
		a_swing = lerpf(a_swing, 0.95 if side == "l" else 0.25, kw)
		bend = lerpf(bend, 0.7 if side == "l" else 0.2, kw)
		# hanging on (meta "hang_w", 0-1): both arms straight up overhead, gripping something above
		# on a ladder: the hand holds its rung as the body climbs past it, the elbow bending, then reaches up for the
		# next (the left hand with the right foot)
		if cw > 0.0:
			var c := fposmod(u + (0.5 if side == "l" else 0.0), 1.0)
			var k := 1.0 - c / CLIMB_HOLD if c < CLIMB_HOLD else smoothstep(0.0, 1.0, (c - CLIMB_HOLD) / (1.0 - CLIMB_HOLD))
			a_swing = lerpf(a_swing, lerpf(1.75, 2.75, k), cw)
			bend = lerpf(bend, lerpf(1.25, 0.3, k), cw)
			spread = lerpf(spread, -0.08, cw)
		var hang_w := float(rig.get_meta("hang_w", 0.0))
		a_swing = lerpf(a_swing, 3.1, hang_w)
		bend = lerpf(bend, -0.2, hang_w)
		spread = lerpf(spread, 0.12, hang_w)
		# reaching out (set_reach): the right arm straight out ahead, a little to the side
		if side == "r":
			a_swing = lerpf(a_swing, 1.45, arm_reach)
			bend = lerpf(bend, 0.08, arm_reach)
			spread = lerpf(spread, 0.2, arm_reach)
		# talking: the hand making its point comes up in front, the forearm raised, palm turning out; the other rests
		var mine := beat * (1.0 - kw) if (hand == 0.0) == (side == "l") else 0.0
		a_swing = lerpf(a_swing, 0.55 + 0.1 * sin(t * 3.3), mine)
		bend = lerpf(bend, 1.2 + 0.25 * sin(t * 5.2), mine)
		spread += 0.25 * mine
		# holding and using a weapon
		if ww > 0.0:
			var aim: Vector3 = wpose[side]
			a_swing = lerpf(a_swing, aim.x, ww)
			bend = lerpf(bend, aim.y, ww)
			spread = lerpf(spread, aim.z, ww)
		var ag := _turn(sk, arm, arm["parent"], Quaternion(fwd, float(arm["out"]) * spread) * Quaternion(lat, -a_swing) * arm["down"])
		var fore: Dictionary = r[side + "_forearm"]
		_turn(sk, fore, ag, Quaternion(lat, -bend))
	if rig.has_meta("phone_prop"):
		_place_phone(rig, sk, r, dt)
	if rig.has_meta("critter_visual"):
		var visual: Node3D = rig.get_meta("critter_visual")
		# beaten, a critter slumps forward and squats down on its own feet (never sinking into the floor)
		# The lean is about the body's own side-to-side axis (a model turned to face ahead, as the beaver is, would
		# otherwise roll sideways and dip a foot into the floor), pivoting on the tips of its toes so nothing behind
		# them goes under.
		var slump := float(rig.get_meta("kneel_w", 0.0))
		if not visual.has_meta("rest_basis"):
			visual.set_meta("rest_basis", visual.basis)
		var pitch := Basis(Vector3.RIGHT, slump * 0.25)
		var squash := Basis.from_scale(Vector3(1.0 + 0.08 * slump, 1.0 - 0.18 * slump, 1.0 + 0.08 * slump))
		visual.basis = pitch * squash * (visual.get_meta("rest_basis") as Basis)
		var toes := Vector3(0.0, 0.0, float(rig.get_meta("critter_toes", 0.45)))
		# (it stands on its own feet, not the person's hips: the Body node drops for a person kneeling down onto one
		# knee, which would sink the critter into the floor)
		visual.position = toes - pitch * toes + Vector3(0.0, sin(phase) * 0.015 * (1.0 - slump) - body.position.y, 0.0)
	if rig.has_meta("beaver_animation"):
		preload("res://scripts/gfx/beaver_model.gd").animate(rig.get_meta("beaver_animation"), speed)
	if rig.has_meta("weapon_prop"):
		_place_weapon(rig, sk, r, wpose if ww > 0.5 else {})


## A receiver travels from the telephone to the chosen ear; the arm follows with two-bone IK.
static func begin_phone(rig: Node3D, side: String, from: Vector3, handset: MeshInstance3D = null) -> Node3D:
	var sk: Skeleton3D = rig.get_meta("skeleton")
	var prop := Node3D.new()
	prop.name = "PhoneReceiver"
	prop.set_meta("speech_origin", true)
	sk.add_child(prop)
	if handset != null:
		var base := handset.get_parent() as Node3D
		var grip: Vector3 = base.get_meta("grip")
		from = base.to_global(grip)
		prop.set_meta("cradle", base)
		prop.global_transform = Transform3D(base.global_basis, from)
		handset.reparent(prop, false)
		handset.position = -grip
		prop.set_meta("start_basis", prop.basis)
		prop.set_meta("horizontal", handset.get_meta("horizontal"))
	else:
		_fallback_receiver(prop)
	rig.set_meta("phone_prop", prop)
	rig.set_meta("phone_side", side)
	rig.set_meta("phone_from", from)
	rig.set_meta("phone_w", 0.0)
	rig.set_meta("phone_on", true)
	prop.global_position = from
	return prop


## Scripted calls without a physical phone nearby.
static func _fallback_receiver(prop: Node3D) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#c32f40")
	mat.roughness = 0.4
	for part in [Vector4(0.0, 0.0, 0.065, 0.26), Vector4(-0.12, -0.025, 0.13, 0.09), Vector4(0.12, -0.025, 0.13, 0.09)]:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(part.z, part.w, 0.085)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = Vector3(0, part.x, part.y)
		prop.add_child(mi)


static func end_phone(rig: Node3D) -> void:
	if is_instance_valid(rig):
		rig.set_meta("phone_on", false)


## Also called on interaction exit if slow frames held back the arm animation.
static func finish_phone(rig: Node3D) -> void:
	if not is_instance_valid(rig) or not rig.has_meta("phone_prop"):
		return
	var prop: Node3D = rig.get_meta("phone_prop")
	if prop.has_meta("cradle"):
		var base = prop.get_meta("cradle")
		if is_instance_valid(base):
			var handset := prop.get_node("Handset") as Node3D
			handset.reparent(base, false)
			handset.transform = Transform3D.IDENTITY
	prop.visible = false
	rig.remove_meta("phone_prop")


static func _place_phone(rig: Node3D, sk: Skeleton3D, r: Dictionary, dt: float) -> void:
	var prop: Node3D = rig.get_meta("phone_prop")
	if not is_instance_valid(prop):
		rig.remove_meta("phone_prop")
		return
	var on: bool = rig.get_meta("phone_on", false)
	var w := move_toward(float(rig.get_meta("phone_w", 0.0)), 1.0 if on else 0.0, dt / (0.55 if on else 0.4))
	rig.set_meta("phone_w", w)
	if w <= 0.0 and not on:
		finish_phone(rig)
		return
	var side: String = rig.get_meta("phone_side")
	var arm: Dictionary = r[side + "_arm"]
	var fore: Dictionary = r[side + "_forearm"]
	var hand := sk.find_bone(side + "_hand")
	var out: float = arm["out"]
	var up: Vector3 = r["up"]
	var lat: Vector3 = r["lat"]
	var fwd: Vector3 = r["fwd"]
	var head := sk.get_bone_global_pose(r["head"]["i"]).origin
	var ear := head + lat * out * 0.25 + up * 0.11 + fwd * 0.015
	var start := sk.to_local(rig.get_meta("phone_from"))
	var target := start.lerp(ear, smoothstep(0.0, 1.0, w))
	var a := sk.get_bone_global_pose(arm["i"]).origin
	var b := sk.get_bone_global_pose(fore["i"]).origin
	var c := sk.get_bone_global_pose(hand).origin
	var upper := a.distance_to(b)
	var lower := b.distance_to(c)
	var dist := clampf(a.distance_to(target), absf(upper - lower) + 0.001, upper + lower - 0.001)
	var dir := (target - a).normalized()
	var pole := (fwd * 0.6 + lat * out - up * 0.5).normalized()
	pole = (pole - dir * pole.dot(dir)).normalized()
	var along := (upper * upper + dist * dist - lower * lower) / (2.0 * dist)
	var elbow := a + dir * along + pole * sqrt(maxf(0.0, upper * upper - along * along))
	var ag := sk.get_bone_global_pose(arm["i"]).basis.orthonormalized().get_rotation_quaternion()
	var fg := sk.get_bone_global_pose(fore["i"]).basis.orthonormalized().get_rotation_quaternion()
	var turn := Quaternion((b - a).normalized(), (elbow - a).normalized())
	var parent := sk.get_bone_global_pose(sk.get_bone_parent(arm["i"])).basis.orthonormalized().get_rotation_quaternion()
	_place_bone(sk, arm, parent, turn * ag)
	var fore_turn := Quaternion((turn * (c - b)).normalized(), (a + dir * dist - elbow).normalized())
	_place_bone(sk, fore, turn * ag, fore_turn * turn * fg)
	# The receiver's upper cap rests against the ear, its grip in the hand.
	var axes := Basis(lat, up, fwd)
	if prop.has_meta("cradle"):
		var initial: Basis = prop.get_meta("start_basis")
		# Turn the rotary handle upright and face the cups toward the chosen ear.
		var axis := Vector3.BACK if prop.get_meta("horizontal") else Vector3.UP
		var pose := Basis(axis, -out * PI / 2.0)
		axes = initial.orthonormalized().slerp(axes * pose, smoothstep(0.0, 1.0, w)).scaled(initial.get_scale())
	prop.transform = Transform3D(axes, target)


## How far one step carries a person at `speed` (game units a second): the faster, the longer the stride (a stroll's
## step is about 0.45, the hero's jog about 0.7, a sprint 0.95), quick little steps on the kit's short legs.
static func step_length(speed: float) -> float:
	return clampf(0.3 + 0.085 * speed, 0.38, 1.0)


## The walk's phase (radians) after going `dist` at `speed`: half a turn a step, so the feet keep pace with the ground.
static func phase_for(dist: float, speed: float) -> float:
	return dist * PI / step_length(speed)


## Poses one bone so it ends up turned `g` in skeleton space, under a parent now turned `parent`. Returns g.
static func _place_bone(sk: Skeleton3D, bone: Dictionary, parent: Quaternion, g: Quaternion) -> Quaternion:
	sk.set_bone_pose_rotation(bone["i"], parent.inverse() * g)
	return g


## A bone's skeleton-space rotation as posed this frame: the bones posed so far from `posed`, others from their parent.
static func _posed_rot(sk: Skeleton3D, i: int, posed: Dictionary) -> Quaternion:
	if i < 0:
		return Quaternion.IDENTITY
	if posed.has(i):
		return posed[i]
	return _posed_rot(sk, sk.get_bone_parent(i), posed) * sk.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()


## How tall a person stands (game units), to the top of the head.
static func height() -> float:
	var head_y: float = Townfolk.fit(Townfolk.BONES[Townfolk.bone_index("head")][2]).y
	return (head_y + (Townfolk.height() - head_y) * HEAD_SCALE) * SCALE


## How high a person holds something out in front of them (a fishing rod), game units off the ground.
static func hand_height() -> float:
	return (Townfolk.fit(Townfolk.BONES[Townfolk.bone_index("l_arm")][2]).y - 0.3) * SCALE
