extends RefCounted
## The supplied, repaired Towns kit, fitted to existing tile plots and door anchors.
## Both interactive and scenery buildings use the streamed world building path.

const VT = preload("res://scripts/gfx/voxel_textures.gd")
const DIR := "res://assets/exteriors/cove_"
const Houses = preload("res://scripts/gfx/house_models.gd")
const Windows = preload("res://scripts/gfx/cartoon_windows.gd")
const MeshStore = preload("res://scripts/gfx/mesh_store.gd")
const Details = preload("res://scripts/gfx/cove_details.gd")
## the kit's plain roof red (see _name_clay)
const ROOF_CLAY := Color("#bb704d")
const STUCCO := {
	"red": Color("#b0463a"),
	"sky": Color("#a9cbd2"), "coral": Color("#e4ac99"),
	"sage": Color("#adc7a0"), "rose": Color("#e9bca2"),
	"butter": Color("#f0d695"), "lavender": Color("#efe7d2"),
	# the Beast Center's temple: pale dressed stone (voxel_buildings.gd SHRINE_STONE)
	"shrine": Color("#e9dfc8"),
}
## The plaster's finish: painted stucco with soft trowel sweeps (cove_stucco.gdshader), one material per paint.
const StuccoShader = preload("res://scripts/gfx/cove_stucco.gdshader")
static var _stucco_materials := {}
## The kit's own painted timber, which the windows' frames and sills match (the kit's "Cove painted wood").
const TIMBER := VT.WOOD
## The panes: sea glass, softer than the other towns' bright blue, so they sit quietly in the plaster.
const GLASS := Color("#7fa9ad")
## Upstairs panes on the two-storey houses: a lamp lit behind them.
const LAMPLIT := Color("#d9b375")
## The shops' awnings: clay canvas and cream, the colours of the roofs and plaster, rather than each shop's brand.
const AWNING := [Color("#c9714a"), Color("#f3e5c6")]
const DOORS := {
	"whole_house": Vector3(-0.03,1.12,3.60), "house_1": Vector3(0,1.02,3.61),
	"house_2": Vector3(-1.40,0.95,1.56), "house_3": Vector3(-0.246,0.95,2.89),
	"house_4": Vector3(-2.81,0.95,3.14), "hut_1": Vector3(-1.1905,1.1,2.18),
	"hut_3": Vector3(1.1435,1.1,2.07), "hut_4": Vector3(0.9475,1.1,4.28),
}
## Measured wall tops in the kit's metres. Fit doors and whole storeys to people,
## rather than leaving a full-size door under a compressed upper floor or eave.
const FLOORS := {
	"whole_house": [3.75, 7.5], "house_1": [2.80], "house_2": [2.72],
	"house_3": [2.925, 5.12], "house_4": [5.12],
	"hut_1": [3.14], "hut_3": [3.14], "hut_4": [3.2],
}
const GROUND_STOREY := 2.6
## The taller ground storey: the apothecary's (house_3), whose sign board over the awning (voxel_buildings.gd
## _shop_front, up to about 2.7) must sit on the wall under the eaves, not in the roof, and the Beast Center's (house_1),
## whose temple front (voxel_buildings.gd shrine_front: columns, a lintel and the stepped pediment with the pawprint)
## stands under the eaves the same way.
const SHOP_STOREY := 3.1
const SHOP_STOREY_MODELS := ["house_3", "house_1"]
const APOTHECARY_SETBACK := 1.2
const APOTHECARY_PORCH_WIDTH := 4.0
const UPPER_STOREY := 2.45
## The kit's own closed door is a slab and frame standing out from its wall (up to 0.25 of its metres): everything in
## its doorway in front of the wall (within DOOR_CUT across, up to a little over the doorway) is cut away, so the
## full-size door build() puts there lies on the wall like every other town's, over the kit's sealed infill.
const DOOR_CUT := Vector3(0.9,0.4,0.6)
const Cottage = preload("res://scripts/gfx/fisher_cottage.gd")
const Docks = preload("res://scripts/gfx/dock_builder.gd")
static var _meshes := {}
static var _board_materials := {}
static var _trim_materials := {}

static func plan(b: Dictionary) -> Dictionary:
	if b.has("cottage"):
		return _cottage_plan(b)
	var key: String = b.get("cove_model","house_2")
	if not _meshes.has(key):
		_meshes[key] = load(DIR+key+".res")
		_name_clay(_meshes[key])
	var mesh: Mesh = _meshes[key]
	var bb := mesh.get_aabb()
	var door: Vector3 = DOORS[key]
	var w := float(b["w"])
	var d := float(b["d"])
	var setback := APOTHECARY_SETBACK if b.get("shop", "") == "apothecary" else 0.0
	var dx := float(b.get("cove_door_dx",float(b["door"].x)+0.5-float(b["x"])-w/2.0))
	var scale := minf((w/2.0+dx-0.12)/(door.x-bb.position.x),(w/2.0-dx-0.12)/(bb.end.x-door.x))
	scale = minf(scale,(d-0.2-setback)/(door.z-bb.position.z))
	scale = minf(scale,float(b.get("cove_max_height",4.8))/bb.size.y)
	var offset := Vector3(dx-door.x*scale,-bb.position.y*scale,d/2.0-0.12-setback-door.z*scale)
	var out := {"key":key,"scale":scale,"offset":offset,
		"height":_height(key,bb.end.y,scale),
		"rect":Rect2(Vector2(bb.position.x*scale+offset.x,bb.position.z*scale+offset.z),Vector2(bb.size.x,bb.size.z)*scale),
		"door_at":Vector3(offset.x+door.x*scale,Houses.DOOR_H/2.0,offset.z+door.z*scale),
		"door_size":Vector2(Houses.DOOR_H/Houses.DOOR_ASPECT,Houses.DOOR_H)}
	if setback > 0.0:
		var front := d/2.0-0.12-setback
		var deck := Rect2(dx-APOTHECARY_PORCH_WIDTH/2.0,front-0.12,APOTHECARY_PORCH_WIDTH,setback+0.12)
		out["porch"] = {"rect":deck,"top":2.7,"y":0.02}
		out["rect"] = (out["rect"] as Rect2).merge(deck)
	return out


## A home that is the painted cottage (fisher_cottage.gd) instead of one of the kit's houses: it fills its plot.
static func _cottage_plan(b: Dictionary) -> Dictionary:
	var w := float(b["w"])
	var d := float(b["d"])
	var dx := float(b["door"].x) + 0.5 - float(b["x"]) - w / 2.0
	var home: bool = b["cottage"] == "home"
	return {"rect": Rect2(-w / 2.0, -d / 2.0, w, d), "height": Cottage.HOME_RIDGE if home else Cottage.RIDGE,
		"door_at": Vector3(dx, 0.95, d / 2.0 - 0.4), "door_size": Vector2(0.96, 1.9)}


## Name the kit's plain clay roof material before anything draws it: surface_finish.gd gives every untextured material
## a soft near-white texture, which the roof shader would otherwise take for the kit's palette and paint the roof white.
static func _name_clay(mesh: Mesh) -> void:
	for si in mesh.get_surface_count():
		var material := mesh.surface_get_material(si) as StandardMaterial3D
		if material != null and material.resource_name == "" and material.albedo_texture == null \
				and material.albedo_color.is_equal_approx(ROOF_CLAY):
			material.resource_name = Details.CLAY_NAME


## Map the doorway, wall tops and upper floors independently; roof proportions stay intact.
static func _height(key: String, y: float, scale: float) -> float:
	var source: float = DOORS[key].y*2.0
	var target := Houses.DOOR_H
	if y <= source:
		return y/source*target
	for i in FLOORS[key].size():
		var next_source := float(FLOORS[key][i])
		var next_target := ground_storey(key) if i == 0 else target+maxf(UPPER_STOREY,(next_source-source)*scale)
		if y <= next_source:
			return lerpf(target,next_target,(y-source)/(next_source-source))
		source = next_source
		target = next_target
	return target+(y-source)*scale


static func ground_storey(key: String) -> float:
	return SHOP_STOREY if key in SHOP_STOREY_MODELS else GROUND_STOREY


## Remove the source door slab and fit the closed building once per plot scale (read back from disk where baked:
## mesh_store.gd, about 275 ms of Cocoon Cove's first build).
static func warped(key: String, scale: float) -> Mesh:
	var ck := "%s@%.4f" % [key,scale]
	if _meshes.has(ck):
		return _meshes[ck]
	var dressed: Mesh = MeshStore.fetch("cove", ck, func() -> Mesh: return _make_warped(key, scale))
	_meshes[ck] = dressed
	return dressed


static func _make_warped(key: String, scale: float) -> Mesh:
	var m: Mesh = _meshes[key]
	var door: Vector3 = DOORS[key]
	var plastered := not key.begins_with("hut")
	var out := ArrayMesh.new()
	for si in m.get_surface_count():
		var arr := _without_door(m.surface_get_arrays(si),door)
		if (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			continue
		var material: Material = m.surface_get_material(si)
		# no half-timbering: the kit's flat strips on the walls are folded away
		if plastered and material != null and material.resource_name == "Cove painted wood":
			_strip_trim(arr)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns = arr[Mesh.ARRAY_NORMAL]
		# The old bake's sealing box extended to 3.08, above this roof's 2.80 eave.
		# Lower its cap inside the roof; preserve the walls that seal the door/windows.
		var sealing_box := key == "house_1" and material.resource_name == "cove_stucco" and vs.size() == 24
		for i in vs.size():
			var v := vs[i]
			if sealing_box:
				v.y = minf(v.y, 2.80)
			if ns != null:
				var slope := (_height(key,v.y+0.001,scale)-_height(key,v.y,scale))/0.001/scale
				var n: Vector3 = ns[i]
				ns[i] = Vector3(n.x,n.y/slope,n.z).normalized()
			vs[i] = Vector3(v.x,_height(key,v.y,scale)/scale,v.z)
		arr[Mesh.ARRAY_VERTEX] = vs
		if ns != null:
			arr[Mesh.ARRAY_NORMAL] = ns
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
		out.surface_set_name(out.get_surface_count()-1,m.surface_get_name(si))
		out.surface_set_material(out.get_surface_count()-1,m.surface_get_material(si))
	var upstairs := _upstairs(out, key) if plastered and FLOORS[key].size() > 1 else []
	return Windows.dress(out, [], true, VT.WOOD.lightened(0.14) if key.begins_with("hut") else TIMBER, false, GLASS, upstairs)


## A two-storey front laid out evenly about its door: the kit's own upstairs windows are taken out (their holes
## plastered over) and returned as a new row standing over the ground floor's, lamp-lit, for dress() to draw.
static func _upstairs(mesh: ArrayMesh, key: String) -> Array:
	var door: Vector3 = DOORS[key]
	var above: Array = []
	var below: Array = []
	for w in Windows.openings(mesh, [], true):
		if (w["n"] as Vector3).z > 0.7 and absf(w["p"].x - door.x) > 0.5:
			(above if w["p"].y * 1.0 > door.y * 3.0 else below).append(w)
	if above.is_empty() or below.is_empty():
		return []
	var half := 0.0
	for w in below:
		half += absf(w["p"].x - door.x) / below.size()
	var width := float(below[0]["w"])
	var height := float(above[0]["h"])
	var y: float = above[0]["p"].y
	_cut_and_plaster(mesh, above, door.z)
	var face := door.z + 0.07
	var out: Array = []
	# three upstairs on the wide house (one over the door), two on the narrower apothecary
	for x in [-half, 0.0, half] if half > 2.5 else [-half, half]:
		out.append({"p": Vector3(door.x + x, y, face), "n": Vector3.BACK, "w": width, "h": height, "glass": LAMPLIT})
	# and a ground window to match on the side that had none
	for side in [-1.0, 1.0]:
		if below.all(func(w): return signf(w["p"].x - door.x) != side):
			out.append({"p": Vector3(door.x + side * half, below[0]["p"].y, face), "n": Vector3.BACK,
				"w": width, "h": float(below[0]["h"]), "glass": GLASS})
	return out


## Remove everything standing on the wall where `windows` were, and lay plaster flush over each place.
static func _cut_and_plaster(mesh: ArrayMesh, windows: Array, face: float) -> void:
	var kept: Array = []
	var stucco: Material = null
	for si in mesh.get_surface_count():
		var mat := mesh.surface_get_material(si)
		var arr := mesh.surface_get_arrays(si)
		if mat != null and mat.resource_name == "cove_stucco":
			stucco = mat
		else:
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx = arr[Mesh.ARRAY_INDEX]
			if idx == null or (idx as PackedInt32Array).is_empty():
				idx = PackedInt32Array(range(vs.size()))
			var keep := PackedInt32Array()
			for t in range(0, idx.size() - 2, 3):
				var gone := false
				for w in windows:
					var inside := true
					for j in 3:
						var d: Vector3 = vs[idx[t + j]] - w["p"]
						if absf(d.x) > w["w"] / 2.0 + 0.45 or absf(d.y) > w["h"] / 2.0 + 0.55 \
								or vs[idx[t + j]].z < face - 0.05 or vs[idx[t + j]].z > face + 0.7:
							inside = false
							break
					gone = gone or inside
				if not gone:
					keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
			if keep.is_empty():
				continue
			arr[Mesh.ARRAY_INDEX] = keep
		kept.append([arr, mesh.surface_get_name(si), mat])
	var plaster := Windows.Shape.new()
	for w in windows:
		var c: Vector3 = w["p"]
		var h := Vector2(w["w"], w["h"]) / 2.0 + Vector2(0.12, 0.12)
		plaster.face([Vector3(c.x - h.x, c.y - h.y, face + 0.004), Vector3(c.x + h.x, c.y - h.y, face + 0.004),
			Vector3(c.x + h.x, c.y + h.y, face + 0.004), Vector3(c.x - h.x, c.y + h.y, face + 0.004)], Vector3.BACK, Color.WHITE)
	var patch := []
	patch.resize(Mesh.ARRAY_MAX)
	patch[Mesh.ARRAY_VERTEX] = plaster.vertices
	patch[Mesh.ARRAY_NORMAL] = plaster.normals
	kept.append([patch, "plaster_patch", stucco])
	mesh.clear_surfaces()
	for s in kept:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s[0])
		mesh.surface_set_name(mesh.get_surface_count() - 1, s[1])
		mesh.surface_set_material(mesh.get_surface_count() - 1, s[2])


## Fold the kit's flat timber strips (thin, narrow, long pieces lying on a wall) away to nothing. Each separate piece
## is found by its touching corners.
static func _strip_trim(arr: Array) -> void:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx = arr[Mesh.ARRAY_INDEX]
	if idx == null or (idx as PackedInt32Array).is_empty():
		idx = PackedInt32Array(range(vs.size()))
	# (a plain Array: the lambda below must see the joins made after it)
	var root := []
	root.resize(vs.size())
	var first := {}
	for i in vs.size():
		var k := vs[i].snapped(Vector3.ONE*0.001)
		root[i] = first.get(k, i)
		if not first.has(k):
			first[k] = i
	var find := func(a: int) -> int:
		while root[a] != a:
			a = root[a]
		return a
	for t in range(0, idx.size()-2, 3):
		var r0: int = find.call(idx[t])
		for j in [1, 2]:
			var r: int = find.call(idx[t+j])
			if r != r0:
				root[r] = r0
	var boxes := {}
	for i in idx:
		var r: int = find.call(i)
		boxes[r] = (boxes[r] as AABB).expand(vs[i]) if boxes.has(r) else AABB(vs[i], Vector3.ZERO)
	for i in vs.size():
		var r: int = find.call(i)
		if not boxes.has(r):
			continue
		var box: AABB = boxes[r]
		var sizes := [box.size.x, box.size.y, box.size.z]
		sizes.sort()
		if sizes[0] <= 0.16 and sizes[1] >= 0.12 and sizes[1] <= 0.5 and sizes[2] >= 0.9:
			vs[i] = box.get_center()
	arr[Mesh.ARRAY_VERTEX] = vs


## A surface's arrays without the triangles lying wholly in the doorway in front of the wall (see DOOR_CUT).
static func _without_door(arr: Array, door: Vector3) -> Array:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx = arr[Mesh.ARRAY_INDEX]
	if idx == null or (idx as PackedInt32Array).is_empty():
		idx = PackedInt32Array(range(vs.size()))
	var keep := PackedInt32Array()
	for t in range(0,idx.size()-2,3):
		var cut := true
		for j in 3:
			var dv: Vector3 = vs[idx[t+j]]-door
			if absf(dv.x) > DOOR_CUT.x or dv.y > door.y+DOOR_CUT.y or dv.z < 0.02 or dv.z > DOOR_CUT.z:
				cut = false
				break
		if not cut:
			keep.append_array([idx[t],idx[t+1],idx[t+2]])
	arr[Mesh.ARRAY_INDEX] = keep
	return arr


static func build(b: Dictionary) -> Node3D:
	if b.has("cottage"):
		return Cottage.build(b, _cottage_plan(b)["door_at"].x, b["cottage"])
	var node := Node3D.new()
	var p: Dictionary = b.get("cove_plan",{})
	if p.is_empty():
		p = plan(b)
	var inst := MeshInstance3D.new()
	inst.mesh = warped(p["key"],float(p["scale"]))
	# One cached mesh can serve several houses without repainting its timber,
	# clay roof, window surrounds or blue/red door.
	var shop: String = b["shop"]
	# The Beast Center is a temple: pale stone, whatever paint its plot was given.
	var paint: String = "shrine" if shop == "center" else String(b.get("cove_stucco", "butter"))
	if not _stucco_materials.has(paint):
		var material := ShaderMaterial.new()
		material.resource_name = "Cove stucco: " + paint
		material.shader = StuccoShader
		material.set_shader_parameter("paint", STUCCO.get(paint, STUCCO["butter"]))
		# the temple's walls are dressed stone, the houses' trowelled plaster
		var finish := "ashlar" if paint == "shrine" else "siding"
		material.set_shader_parameter("albedo_tex", load(Details.TEX + finish + ".png"))
		material.set_shader_parameter("normal_tex", load(Details.TEX + finish + "_n.png"))
		material.set_shader_parameter("uv_scale", 0.55 if paint == "shrine" else 0.68)
		material.set_shader_parameter("relief_depth", 0.45 if paint == "shrine" else 0.6)
		_stucco_materials[paint] = material
	var hut := String(p["key"]).begins_with("hut")
	for surface in inst.mesh.get_surface_count():
		var material: Material = inst.mesh.surface_get_material(surface)
		if material != null and material.resource_name == "cove_stucco":
			inst.set_surface_override_material(surface, _stucco_materials[paint])
		elif material != null and material.resource_name == "Cove painted wood":
			# the dock shacks in weathered boards; on a house whatever timber is left (posts, gable ends) is painted
			# as the wall is, so it reads as part of the clapboard
			if hut:
				var light := (material as StandardMaterial3D).albedo_color.get_luminance() > Color("#89684b").get_luminance() + 0.02
				inst.set_surface_override_material(surface, _boards(light))
			else:
				inst.set_surface_override_material(surface, _stucco_materials[paint])
		elif _roof(material):
			var own := material as StandardMaterial3D
			var atlas: Texture2D = own.albedo_texture if own.resource_name != Details.CLAY_NAME else null
			inst.set_surface_override_material(surface, Details.roof_material(paint, atlas))
		elif inst.mesh.surface_get_name(surface) == "window_frame" and not hut:
			inst.set_surface_override_material(surface, _painted(Details.trim(paint)))
	inst.scale = Vector3.ONE*float(p["scale"])
	inst.position = p["offset"]
	node.add_child(inst)
	_detail(node, p, inst.mesh, paint, shop)
	var builders = load("res://scripts/gfx/voxel_buildings.gd")
	if p.has("porch"):
		_porch(node,p)
	# Use exactly the same 1.8-unit door, frame, texture and brass knob as the
	# other towns, set on the wall over the kit's sealed infill (its own door slab cut away: warped()).
	var at: Vector3 = p["door_at"]
	p = p.duplicate()
	p["door_at"] = Vector3(at.x,Houses.DOOR_H/2.0,at.z-0.01)
	p["door_size"] = Vector2(Houses.DOOR_H/Houses.DOOR_ASPECT,Houses.DOOR_H)
	p["skin"] = Houses.SKINS["coastal"][2]
	Houses._front_door(node,p,Houses.mesh("cape-cod"),bool(b.get("locked",false)))
	if b.get("locked",false):
		var kit = builders.Kit.new()
		builders._door_lock(kit,p["door_at"]+Vector3(0,0,0.08),p["door_size"].x,p["door_size"].y)
		var lock := MeshInstance3D.new()
		lock.mesh = kit.mesh()
		node.add_child(lock)
	if shop == "center":
		# The temple front every Beast Center has, on the kit's wall under its clay eaves: columns either side of the
		# door, a lintel, the stepped pediment with the pawprint roundel, banners and a crystal on the roof's ridge.
		var kit = builders.Kit.new()
		var face: float = at.z
		var eave: float = ground_storey(p["key"])
		builders.shrine_front(kit,at.x,0.0,face,Houses.DOOR_H+0.06,eave,builders.SHRINE_STONE,0.78)
		var rect: Rect2 = p["rect"]
		for side in [-1.0,1.0]:
			var x: float = at.x+side*1.5
			if x > rect.position.x+0.35 and x < rect.end.x-0.35:
				builders._shrine_banner(kit,Vector3(x,eave-0.1,face+0.03),0.36,0.7)
		var ridge: float = float(p["height"])
		kit.box("plaster",Vector3(rect.get_center().x,ridge+0.05,rect.get_center().y),Vector3(0.34,0.3,0.34),builders.SHRINE_STONE,true)
		builders.shrine_crystal(kit,Vector3(rect.get_center().x,ridge+0.2+0.3,rect.get_center().y),0.2,0.74)
		var front := MeshInstance3D.new()
		front.name = "ShrineFront"
		front.mesh = kit.mesh()
		node.add_child(front)
	if shop in ["apothecary","bookstore"]:
		# Reuse the game's striped shop fronts, colors and pixel sign icons.
		if shop == "bookstore":
			p["awning_width"] = p["door_size"].x+0.35
		p["painted_sign"] = true
		p["awning_a"] = AWNING[0]
		p["awning_b"] = AWNING[1]
		builders._shop_front(node,p,shop,builders.STYLES["coastal"])
	return node


## The roof edges, footing, chimney, door roof and lanterns laid over the kit house (cove_details.gd).
static func _detail(node: Node3D, p: Dictionary, shell: Mesh, paint: String, shop: String) -> void:
	var key := String(p["key"])
	var scale := float(p["scale"])
	var porch := p.has("porch")
	var front := shop in ["apothecary", "bookstore"]
	var ck := "%s@%.4f#detail:%s:%s:%s:%s:%s" % [key, scale, paint, shop == "center", front, porch, p["offset"]]
	if not _meshes.has(ck):
		_meshes[ck] = MeshStore.fetch("cove", ck, func() -> Mesh:
			var door: Vector3 = p["door_at"]
			return Details.make(shell, Transform3D(Basis.from_scale(Vector3.ONE * scale), p["offset"]),
				Vector3(door.x, 0.0, door.z), key, key.begins_with("hut"),
				shop == "center", front, porch, paint))
	var inst := MeshInstance3D.new()
	inst.name = "Detail"
	inst.mesh = _meshes[ck]
	for surface in inst.mesh.get_surface_count():
		var named: String = inst.mesh.surface_get_name(surface)
		var material: Material
		if named in ["detail_roof", "detail_tinroof"]:
			material = Details.roof_material(paint, null, named == "detail_tinroof")
		else:
			material = Details.material(named)
		inst.set_surface_override_material(surface, material)
	node.add_child(inst)


## The dock shacks' walls: sea-weathered boards, `light` ones a shade lighter.
static func _boards(light: bool) -> ShaderMaterial:
	if not _board_materials.has(light):
		var material := Details.material("detail_wood").duplicate() as ShaderMaterial
		material.resource_name = "Cove weathered boards"
		material.set_shader_parameter("tint", Color("#a88a6a") if light else Color("#8b6a4e"))
		material.set_shader_parameter("bump", 1.0)
		_board_materials[light] = material
	return _board_materials[light]


## Painted woodwork: window frames and sills.
static func _painted(colour: Color) -> StandardMaterial3D:
	if not _trim_materials.has(colour):
		var material := StandardMaterial3D.new()
		material.resource_name = "Cove painted trim"
		material.albedo_color = colour
		material.roughness = 0.8
		_trim_materials[colour] = material
	return _trim_materials[colour]


## Whether a kit material is a roof's: the palette its roof reds come from, or the plain clay of the larger houses.
static func _roof(material: Material) -> bool:
	var m := material as StandardMaterial3D
	if m == null:
		return false
	return m.resource_name == Details.CLAY_NAME or (m.resource_name == "" and m.albedo_texture != null)


## A low, flush wood porch under the old town's shared striped shop awning.
## Both the deck and its posts stay inside the plot reserved by plan().
static func _porch(node: Node3D, p: Dictionary) -> void:
	var builders = load("res://scripts/gfx/voxel_buildings.gd")
	var kit = builders.Kit.new()
	var pc: Dictionary = p["porch"]
	var rect: Rect2 = pc["rect"]
	var center := rect.get_center()
	var height := float(pc["top"])
	var wood: Color = VT.WOOD
	kit.box("wood_deck",Vector3(center.x,0.01,center.y),Vector3(rect.size.x,0.02,rect.size.y),wood)
	for x in [rect.position.x+0.06,rect.end.x-0.06]:
		kit.box("wood_beam_v",Vector3(x,height/2.0,rect.end.y-0.06),Vector3(0.12,height,0.12),wood)
	for z in [p["door_at"].z-0.03,rect.end.y-0.06]:
		kit.box("wood_beam",Vector3(center.x,height-0.05,z),Vector3(rect.size.x+0.12,0.14,0.22),wood)
	var inst := MeshInstance3D.new()
	inst.mesh = kit.mesh()
	node.add_child(inst)


static func docks(map: Dictionary) -> Node3D:
	var gen = load("res://scripts/world/map_gen.gd")
	var builders = load("res://scripts/gfx/voxel_buildings.gd")
	var kit = builders.Kit.new()
	var posts := {}
	for y in int(map["h"]):
		for x in int(map["w"]):
			if gen.get_t(map,x,y) != gen.BRIDGE:
				continue
			# the deck itself is the wood family's deck boards, with their own seams (world.gd)
			for delta in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				if gen.get_t(map,x+delta.x,y+delta.y) != gen.WATER:
					continue
				var edge := Vector3(x+0.5+delta.x*0.48,0.52,y+0.5+delta.y*0.48)
				var size := Vector3(0.07,0.07,1.02) if delta.x != 0 else Vector3(1.02,0.07,0.07)
				# the rail stands open where a ladder comes up (the posts either side stay)
				if not (delta == Vector2i.DOWN and Docks.ladder_at(map, x, y)):
					kit.box("wood_beam",edge,size,VT.WOOD_DRIFT.lightened(0.14))
				if delta.x != 0:
					var px := x+(1 if delta.x>0 else 0)
					posts[Vector2i(px,y)] = true
					posts[Vector2i(px,y+1)] = true
				else:
					var pz := y+(1 if delta.y>0 else 0)
					posts[Vector2i(x,pz)] = true
					posts[Vector2i(x+1,pz)] = true
	for p in posts:
		kit.box("wood_beam_v",Vector3(p.x,-0.10,p.y),Vector3(0.13,1.42,0.13),VT.WOOD_DRIFT.darkened(0.08))
	var root := Node3D.new()
	var inst := MeshInstance3D.new()
	inst.mesh = kit.mesh()
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(inst)
	return root
