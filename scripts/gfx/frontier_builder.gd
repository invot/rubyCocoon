extends RefCounted
## Dustwell Oasis's old western main street (the "frontier" style: a town map's "style"), built of the house pack's
## wall sections (assets/exteriors, as house_builder.gd) and VBld.Kit boxes, after the western packs in CREDITS.md:
##   every timber building uses the church's vertical plank siding in a warm, bright colour (red, orange, yellow,
##   pink), with dark church timber on its trim, and
##   stands back from its plot's front behind a plank boardwalk under a porch roof on posts, all within the plot (no
##   porch over a path; the roof sits on the posts' tops). Shops wear a tall false front with a sign board carrying
##   their icon, and a porch roof striped in their colour; houses a tin gable roof.
##   The saloon (building_looks "frontier": "saloon") has swinging batwing doors (batwing_doors.gd), a balcony and a blinking porch marquee.
##   The jail ("jail", frontier_jail.gd) is a grey stone blockhouse with barred windows and a sheriff's star. The old church has baby-blue planks and a steeple.
##   The Beast Center is a little temple (voxel_buildings.gd's shrine pieces: pale stone, a stepped tiled roof with a
##   crystal at its peak, the pawprint on a stepped pediment) behind a colonnade where the other buildings have porches.
## Windows, doors and porch trimmings are frontier_details.gd.
## Missing-trainer posters are pinned to the porch posts (Story's poster boards are the ones you can read).
## A building's local origin is the centre of its plot at ground level; its front faces +z (as voxel_buildings.gd).

const Finish = preload("res://scripts/gfx/town_finish.gd")
const VBld = preload("res://scripts/gfx/voxel_buildings.gd")
const Details = preload("res://scripts/gfx/frontier_details.gd")
const Batwings = preload("res://scripts/gfx/batwing_doors.gd")
const Jail = preload("res://scripts/gfx/frontier_jail.gd")
const HouseBuilder = preload("res://scripts/gfx/house_builder.gd")
const VT = preload("res://scripts/gfx/voxel_textures.gd")
const VP = preload("res://scripts/gfx/voxel_props.gd")
const VM = preload("res://scripts/gfx/lowpoly_mesher.gd")
const TrainerCell = preload("res://scripts/story/trainer_cell.gd")

## siding paints: a sunset street
const PAINTS := {"red": "#d9544a", "orange": "#ec8a3a", "yellow": "#f2c14e", "pink": "#ef8fb0", "coral": "#f27866",
	"gold": "#f5a93c", "rose": "#e2708e", "mint": "#64b49e", "lavender": "#b99acc"}
const ORDER := ["red", "yellow", "pink", "orange", "coral", "gold", "rose"]
const TRIM := Color("#fbf1dc")
const SIDING := "dustwell_siding"
const TIMBER := "dustwell_trim"
const TIMBER_TINT := Color("#bfad9f")
## The siding tile repeats seven boards across 2.3 world units, with height mirrored along the grain.
const SIDING_UV := Vector3(1.0 / 2.3, 1.0 / 8.5, 1.0 / 2.3)
const TIMBER_UV := Vector3(1.0 / 4.0, 1.0 / 0.8, 1.0)
static var _timber_material: StandardMaterial3D
static var _garden_bed: ArrayMesh
static var _yard_plants := {}
const WOOD := Color("#8a5a36")
const DECK := Color("#b9844f")
const TIN := Color("#b4aca6")
const IRON := Color("#2a2a30")
const BRASS := Color("#f0c850")
const S := HouseBuilder.STOREY
const IN := HouseBuilder.INSET
const THICK := HouseBuilder.THICK
## the boardwalk's height, how far the front wall stands back from the plot's front, the porch posts' height above the
## boardwalk, and how far a false front rises above the roof
const PLINTH := 0.18
## the saloon's doorway: its width, its height above the boardwalk, and how deep the room behind it goes
const DOORWAY := 1.06
const DOOR_HEAD := 2.0
const RECESS := 0.65
const PORCH := 1.15
const POST_TOP := 2.45
const FALSE_FRONT := 1.3
const UIKit = preload("res://scripts/ui/ui_kit.gd")
const SeeThrough = preload("res://scripts/gfx/see_through.gd")
const CHURCH_PAINT_PATH := "res://assets/exteriors/dustwell_church_blue.png"


## Whether this style builds that building (the others are voxel_buildings.gd's, in the western style).
static func handles(shop: String) -> bool:
	return shop in ["center", "house", "home", "decor"] or shop in VBld.COMMERCIAL


static func build(b: Dictionary) -> Node3D:
	var node := Node3D.new()
	var shop: String = b["shop"]
	var w: float = b["w"]
	var d: float = b["d"]
	var door_lx: float = float(b["door"].x) + 0.5 - (float(b["x"]) + w / 2.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = ("frontier:%s:%d:%d" % [shop, int(b.get("seed", 0)), int(b["x"])]).hash()
	var kind := String(b.get("frontier", shop))
	var paint := Color(PAINTS.get(String(b.get("paint", "")), PAINTS[ORDER[absi(int(b["x"]) * 7 + int(b["y"])) % ORDER.size()]]))
	var o := {"paint": paint, "locked": bool(b.get("locked", false)), "door_lx": door_lx, "shop": shop,
		"accent": Details.accent(String(b.get("paint", "")), rng), "backdrop": bool(b.get("backdrop", false))}
	if b.has("frontier_roof"):
		o["roof_tint"] = Color(b["frontier_roof"])
	match kind:
		"center":
			b["height"] = _beast_center(node, w, d, door_lx)
		"saloon":
			o.merge({"floors": 2, "front": "step", "balcony": true, "marquee": true, "batwings": true, "ground": "wide", "upper": "door"})
			b["height"] = _facade(node, w, d, rng, o)
		"jail":
			b["height"] = Jail.build(node, w, d, door_lx, bool(b.get("locked", false)))
		"studio":
			o.merge({"floors": 1, "front": "flat", "words": "DANCE", "ground": "wide", "awning": Color(VBld.SHOP_ROOF.get(shop, "#c84040"))})
			b["height"] = _facade(node, w, d, rng, o)
		"church":
			b["height"] = _church(node, w, d)
		"cottage":
			o.merge({"floors": 1, "front": b.get("frontier_gable", "front_gable"), "ground": "cottage", "window_boxes": true, "posters": false, "cosy": "home"})
			b["height"] = _facade(node, w, d, rng, o)
		"depot":
			o.merge({"floors": 2, "front": "step", "ground": "wide", "words": "FREIGHT", "posters": false, "plinth": "stone", "roof_tint": Color("#716b64")})
			b["height"] = _facade(node, w, d, rng, o)
		"yard_shed":
			o.merge({"floors": 1, "front": "gable", "ground": "cottage", "posters": false})
			b["height"] = _facade(node, w, d, rng, o)
		"house", "home", "decor":
			o.merge({"floors": 2 if w >= 5 and rng.randf() < 0.5 else 1, "front": "gable", "ground": "house", "upper": "house"})
			b["height"] = _facade(node, w, d, rng, o)
		_:
			# a store: a false front over a shop front, a flat above it in the bigger ones
			o.merge({"floors": 2 if w >= 5 else 1, "front": ["step", "arch", "flat"][rng.randi_range(0, 2)],
				"ground": "wide", "upper": "house", "awning": Color(VBld.SHOP_ROOF.get(shop, "#c84040"))})
			if shop in VBld.COMMERCIAL:
				o["icon"] = shop
			if b.has("words"):
				o["words"] = b["words"]
			b["height"] = _facade(node, w, d, rng, o)
	return node


## Measurements on the supplied church, in its source's units turned y-up (tools/import/import_dustwell_church.gd: x across,
## y up, z towards its front; its plank walls 80 either side of x = 0.5, its front's planks 1.5 ahead of z = 0, its back
## wall at -211, its eaves 193.6 up and its ridge 246), placed in the baked mesh by _on_church:
##   the air emblem where the door's cross was (on its planks) and the round plaque on the steeple's cap where the
##   cross stood on it: [texture, middle, size]
const CHURCH_EMBLEMS := [["air_emblem", Vector3(1.1, 55.4, 9.66), 37.9], ["air_plaque", Vector3(-0.94, 399.2, 2.14), 30.6]]
##   the planks that seal it behind its walls below its eaves (two corners), and up under the roof's ridge from
##   CHURCH_RIDGE_FROM, as far as its slopes allow ([half width, top]: narrow enough not to poke out through them)
const CHURCH_SEAL := [Vector3(-72.4, 1.5, -205.4), Vector3(73.5, 179.5, 1.5)]
const CHURCH_RIDGE_FROM := 175.0
const CHURCH_RIDGE := [[52.5, 204.2], [49.6, 207.7], [45.2, 211.5], [37.9, 215.9], [29.1, 221.7], [20.4, 226.1],
	[14.5, 230.5], [10.2, 234.8], [6.5, 239.2], [3.6, 243.6]]


## The old church the elemental mages kept, the bandits' now (Story's church bandits stand guard at its door): the
## supplied plank church with its belfry and steeple, one storey (assets/exteriors/western_church.res,
## baked by tools/import/import_dustwell_church.gd without its second storey and balcony, to fill its plot), its door in the
## middle of its front; its doors are barred (building_looks "knockable"). It stands south of Main Street and its
## steeple rises over it, so whatever of it stands between the camera and the hero dissolves around them, and all of
## it thins away while it stands between the camera and them (see_through.gd).
## The model's crosses are gone (tools/import/import_dustwell_church.gd): it was the elemental mages' church, and the air
## emblem hangs on its door and a round air plaque stands on the steeple's cap (tools/bake/bake_air_emblem.py). Returns
## the height of its top.
static func _church(node: Node3D, w: float, d: float) -> float:
	var model: Mesh = load("res://assets/exteriors/western_church.res") if ResourceLoader.exists("res://assets/exteriors/western_church.res") else null
	if model == null:
		return 3.0
	var mi := SeeThrough.new()
	mi.mesh = model
	var baked := model.surface_get_material(0) as BaseMaterial3D
	var paint: Texture2D = load(CHURCH_PAINT_PATH) if ResourceLoader.exists(CHURCH_PAINT_PATH) else null
	mi.material_override = _see_through(paint if paint != null else baked.albedo_texture if baked != null else null)
	mi.see_materials.append(mi.material_override)
	# (its corner lamps at the plot's front)
	var box := model.get_aabb()
	mi.position.z = d / 2.0 - box.end.z
	node.add_child(mi)
	var scale: Vector3 = model.get_meta("source_scale", Vector3.ONE)
	for e in CHURCH_EMBLEMS:
		var tex: Texture2D = load("res://assets/exteriors/%s.png" % e[0])
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * float(e[2]) * scale.x
		var em := MeshInstance3D.new()
		em.mesh = quad
		em.position = _on_church(model, e[1])
		em.material_override = _see_through(tex)
		mi.see_materials.append(em.material_override)
		mi.add_child(em)
	# sealed behind its walls: only planks show through the bell tower's open belfry and the gaps in its boards
	var k := VBld.Kit.new()
	k.soft = true
	var boxes := [CHURCH_SEAL]
	for step in CHURCH_RIDGE:
		boxes.append([Vector3(0.5 - step[0], CHURCH_RIDGE_FROM, CHURCH_SEAL[0].z), Vector3(0.5 + step[0], step[1], CHURCH_SEAL[1].z)])
	for corners in boxes:
		var a := _on_church(model, corners[0])
		var b := _on_church(model, corners[1])
		k.box("planks", (a + b) / 2.0, b - a, Color("#a4cae0"))
	var seal := MeshInstance3D.new()
	seal.mesh = k.mesh()
	# (it thins away with the church)
	for s in seal.mesh.get_surface_count():
		var sm := seal.mesh.surface_get_material(s) as BaseMaterial3D
		var see := _see_through(sm.albedo_texture if sm != null else null)
		seal.set_surface_override_material(s, see)
		mi.see_materials.append(see)
	seal.position.z = mi.position.z
	node.add_child(seal)
	return box.size.y


## Where a point on the supplied church (in its source's units, turned y-up: CHURCH_EMBLEMS) is in the baked mesh:
## lowered with everything above the second storey the bake left out, then moved and scaled as the bake did
## (tools/import/import_dustwell_church.gd keeps how on the mesh).
static func _on_church(model: Mesh, p: Vector3) -> Vector3:
	var cut: Vector2 = model.get_meta("source_cut", Vector2.ZERO)
	if cut != Vector2.ZERO and p.y > cut.x:
		p.y = cut.x if p.y < cut.y else p.y - (cut.y - cut.x)
	var off: Vector3 = model.get_meta("source_offset", Vector3.ZERO)
	var scale: Vector3 = model.get_meta("source_scale", Vector3.ONE)
	return (p - off) * scale


## The see-through landmark material (see_through.gdshader) over a colour texture.
static func _see_through(tex: Texture2D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/gfx/see_through.gdshader")
	mat.set_shader_parameter("albedo_tex", tex)
	return mat


## A store or house for the outskirts, past the map's edge: [node, radius].
static func backdrop(rng: RandomNumberGenerator) -> Array:
	var w := float(rng.randi_range(4, 6))
	var d := 4.0
	var shop := "house" if rng.randf() < 0.5 else "decor"
	# the door in the middle of its front (as on the street: the door is a map tile, the same coordinates as x)
	var x := rng.randi_range(0, 60)
	var b := {"shop": shop, "x": x, "y": 0, "w": w, "d": d, "door": Vector2i(x + int(w) / 2, 3), "seed": rng.randi(), "backdrop": true}
	if shop == "decor":
		b["frontier"] = "store"
	var node := build(b)
	for c in node.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return [node, maxf(w, d) * 0.5]


# ================================================================ the street's buildings
## A plank-sided building standing back behind its boardwalk and porch; returns the height of its top.
## o: paint, floors, front (step, arch, flat: a false front; gable: a house's tin roof), ground and upper (what fills
## the storeys' fronts: wide shop windows, house windows, or a door onto the balcony), balcony, awning (a shop's
## colour, for the porch roof's stripes), accent (shutters and door), icon, words, batwings, window_boxes, plinth,
## locked, door_lx, backdrop (past the map's edge: no porch things).
static func _facade(node: Node3D, w: float, d: float, rng: RandomNumberGenerator, o: Dictionary) -> float:
	var body := Node3D.new()
	body.position.z = -PORCH / 2.0
	node.add_child(body)
	var bd := d - PORCH
	var hb = HouseBuilder.new()
	hb.node = body
	hb.w = w
	hb.d = bd
	hb.rng.seed = rng.randi()
	var k := VBld.Kit.new()
	k.soft = true
	var paint: Color = o["paint"]
	var roof_colour: Color = o.get("roof_tint", Color("#b0584a") if paint.h > 0.9 or paint.h < 0.05 else Color("#a65a3e"))
	var mat: Material = Finish.wall("boards", paint)
	var timber: Material = Finish.timber(Color("#8a5c3c"))
	k.material_overrides[SIDING] = mat
	k.material_overrides[TIMBER] = timber
	hb.trim_mat = timber
	var door_lx: float = o["door_lx"]
	var floors := int(o["floors"])
	# (in the body's space: its front wall's face, the porch's posts and the plot's front edge)
	var zf := bd / 2.0 - IN
	var zp := bd / 2.0 + PORCH - 0.16
	var zfront := bd / 2.0 + PORCH - 0.03
	var x0 := -w / 2.0 + IN + THICK
	var x1 := w / 2.0 - IN - THICK
	# the floor, the boardwalk, and a step down at the door
	k.box("stone" if o.get("plinth", "") == "stone" else "planks", Vector3(0, PLINTH / 2.0, 0), Vector3(w - 0.08, PLINTH, bd - 0.08), Color("#c9a27a") if o.get("plinth", "") == "stone" else WOOD)
	k.box("planks", Vector3(0, PLINTH / 2.0, (zf + zfront - 0.32) / 2.0), Vector3(w - 0.04, PLINTH, zfront - 0.32 - zf), DECK)
	k.box("planks", Vector3(door_lx, PLINTH / 4.0, zfront - 0.16), Vector3(1.3, PLINTH / 2.0, 0.32), DECK.darkened(0.08))
	for sx in [-1.0, 1.0]:
		k.box("planks", Vector3(sx * (w / 2.0 - 0.6), PLINTH / 2.0, zfront - 0.16), Vector3(1.2, PLINTH, 0.32), DECK)
	var y := PLINTH
	# ---- the ground floor
	var dw := 1.5
	var accent: Color = o["accent"]
	if o.get("batwings", false) and not o["locked"]:
		_swing_doorway(body, k, hb, x0, x1, y, zf, door_lx, mat)
	else:
		_front_wall(hb, x0, x1, y, mat)
		Details.door(k, Vector3(door_lx, y, zf), 0.92, 2.0, accent)
		if o["locked"]:
			VBld._door_lock(k, Vector3(door_lx, y + 1.0, zf + 0.06), 0.8, 1.9)
	var ground := String(o.get("ground", "house"))
	var blooms := rng.randi_range(0, 4)
	var spots := []
	spots.append_array(_windows(k, x0, door_lx - dw / 2.0, y, zf, ground, accent, blooms, o.get("window_boxes", false) or ground == "house"))
	spots.append_array(_windows(k, door_lx + dw / 2.0, x1, y, zf, ground, accent, blooms + 2, o.get("window_boxes", false) or ground == "house"))
	Details.horseshoe(k, Vector3(door_lx, y + 2.3, zf + 0.05))
	_walls(hb, x0, x1, bd, y, mat)
	hb.corners(k, y, S, Color.WHITE, TIMBER, Vector3.UP)
	y += S
	# ---- the floor above
	if floors == 2:
		_trim_box(k, Vector3(0, y + 0.06, 0), Vector3(w - 0.12, 0.12, bd - 0.12))
		y += 0.12
		_front_wall(hb, x0, x1, y, mat)
		if String(o.get("upper", "")) == "door":
			# a door out onto the balcony
			Details.door(k, Vector3(door_lx, y, zf), 0.92, 2.0, accent)
			_windows(k, x0, door_lx - 0.75, y, zf, "house", accent, blooms + 1, false)
			_windows(k, door_lx + 0.75, x1, y, zf, "house", accent, blooms + 3, false)
		else:
			_windows(k, x0, x1, y, zf, "upper", accent, blooms + 1, true)
		_walls(hb, x0, x1, bd, y, mat)
		hb.corners(k, y, S, Color.WHITE, TIMBER, Vector3.UP)
		y += S
	var top := y
	# ---- the porch: a boardwalk roof on posts, or the saloon's balcony
	var post_top := PLINTH + (S if o.get("balcony", false) else POST_TOP)
	var posts := _posts(w, door_lx)
	for px in posts:
		_trim_box(k, Vector3(px, (PLINTH + post_top) / 2.0, zp), Vector3(0.14, post_top - PLINTH, 0.14), Vector3.UP)
	# hitching rails between the posts (not across the door)
	for i in posts.size() - 1:
		var a: float = posts[i]
		var bx: float = posts[i + 1]
		if door_lx > a and door_lx < bx:
			continue
		_trim_box(k, Vector3((a + bx) / 2.0, PLINTH + 0.78, zp), Vector3(bx - a, 0.08, 0.07))
	# the beam along the posts' tops, braced to them
	_trim_box(k, Vector3(0, post_top + 0.07, zp), Vector3(w - 0.04, 0.14, 0.18))
	Details.braces(k, posts, post_top, zp)
	if o.get("balcony", false):
		# the balcony: its deck on the beam, a railing round it
		var bz := (zf + zp + 0.1) / 2.0
		k.box("planks", Vector3(0, post_top + 0.2, bz), Vector3(w - 0.04, 0.12, zp + 0.1 - zf), DECK)
		_railing(k, Vector3(-w / 2.0 + 0.05, post_top + 0.26, zp), Vector3(w / 2.0 - 0.05, post_top + 0.26, zp))
		for sx in [-1.0, 1.0]:
			_railing(k, Vector3(sx * (w / 2.0 - 0.05), post_top + 0.26, zf + 0.05), Vector3(sx * (w / 2.0 - 0.05), post_top + 0.26, zp))
		if o.get("marquee", false):
			_saloon_marquee(body, w - 1.6, Vector3(0.0, post_top + 0.63, zp + 0.052))
	else:
		# a shed roof from under the eave down onto the beam: striped in a shop's colour, else tin
		var yw := minf(PLINTH + S - 0.04, post_top + 0.55)
		var yb := post_top + 0.14
		var awning: Variant = o.get("awning", null)
		var porch_tin := TIN.lerp(roof_colour, 0.44) if o.has("roof_tint") else TIN
		var x := -w / 2.0
		var i := 0
		while x < w / 2.0 - 0.01:
			var x2 := minf(x + (0.45 if awning != null else w), w / 2.0)
			var col: Color = (awning if i % 2 == 0 else Color("#f4f0e4")) if awning != null else porch_tin
			k.poly("color" if awning != null else "tin", [Vector3(x, yw, zf), Vector3(x2, yw, zf), Vector3(x2, yb, zp + 0.12), Vector3(x, yb, zp + 0.12)],
				Vector3(0, 0.95, 0.3), col)
			x = x2
			i += 1
		# ribs down the tin, and a scalloped hem along the front edge
		if awning == null:
			var ribs := int(w / 0.4)
			for r in ribs + 1:
				var rx := -w / 2.0 + 0.03 + (w - 0.06) * r / ribs
				k.poly("color", [Vector3(rx - 0.025, yw + 0.025, zf), Vector3(rx + 0.025, yw + 0.025, zf), Vector3(rx + 0.025, yb + 0.025, zp + 0.12),
					Vector3(rx - 0.025, yb + 0.025, zp + 0.12)], Vector3(0, 0.95, 0.3), porch_tin.lightened(0.2))
		Details.valance(k, -w / 2.0, w / 2.0, yb, zp + 0.125, awning if awning != null else accent, Color("#fbf1dc"))
	if not o.get("backdrop", false):
		_porch_things(k, w, zf, zp, posts, post_top, door_lx, spots, o, rng)
	if o.get("posters", true):
		_posters(k, posts, door_lx, zp + 0.08, rng)
	# ---- the roof
	var ridge := top
	var front := String(o.get("front", "flat"))
	if front == "gable":
		ridge = VBld._gable(k, w, bd - 0.1, top + 0.04, 0.55, 0.22, "tin", roof_colour, SIDING, Color.WHITE, Color.WHITE, TIMBER)
		Details.chimney(k, Vector3(w * 0.28, top + 0.1, -0.15), 0.85)
	elif front == "front_gable":
		# Turn the shared gable so its ridge runs back from the porch and its framed end faces the lane.
		var roof := VBld.Kit.new()
		roof.soft = true
		roof.material_overrides = k.material_overrides
		ridge = VBld._gable(roof, bd, w - 0.1, top + 0.04, 0.67, 0.17, "tin", roof_colour, SIDING, Color.WHITE, Color.WHITE, TIMBER)
		var roof_instance := MeshInstance3D.new()
		roof_instance.mesh = roof.mesh()
		roof_instance.rotation.y = PI / 2.0
		body.add_child(roof_instance)
		Details.chimney(k, Vector3(w * 0.3, top + 0.1, -0.3), 0.85)
		var vent := Vector3(0, top + 0.55, zf + 0.03)
		_trim_box(k, vent, Vector3(0.55, 0.34, 0.08))
		k.box("color", vent + Vector3(0, 0, 0.04), Vector3(0.43, 0.23, 0.02), Color("#442d24"))
		for offset in [-0.07, 0.0, 0.07]:
			_trim_box(k, vent + Vector3(0, offset, 0.05), Vector3(0.41, 0.03, 0.025))
	else:
		# a tin roof behind a false front
		k.box("tin", Vector3(0, top + 0.08, -0.1), Vector3(w - 0.16, 0.12, bd - 0.3), o.get("roof_tint", TIN))
		ridge = _false_front(node, k, w, zf, top, front, o)
		Details.chimney(k, Vector3(-w * 0.3, top + 0.1, -0.35), 1.7)
	# lanterns either side of the door
	for sx in [-1.0, 1.0]:
		var lx: float = door_lx + sx * 0.74
		if lx > x0 + 0.1 and lx < x1 - 0.1:
			k.box("color", Vector3(lx, PLINTH + 2.0, zf + 0.06), Vector3(0.08, 0.08, 0.12), IRON)
			k.box("glow", Vector3(lx, PLINTH + 1.86, zf + 0.14), Vector3(0.15, 0.22, 0.15), Color("#ffd890"))
	hb.finish()
	var km := MeshInstance3D.new()
	km.mesh = k.mesh()
	body.add_child(km)
	return ridge


static func _trim_box(k: VBld.Kit, centre: Vector3, size: Vector3, grain := Vector3.RIGHT) -> void:
	k.box(TIMBER, centre, size, Color.WHITE, false, grain)


## A two-tile timber planter with small flowering agaves for Dustwell's fenced gardens.
static func garden_bed() -> ArrayMesh:
	if _garden_bed != null:
		return _garden_bed
	var k := VBld.Kit.new()
	k.soft = true
	k.box("planks", Vector3(0, 0.14, 0), Vector3(1.78, 0.28, 0.80), Color("#a36b46"))
	k.box("ground_path", Vector3(0, 0.14, 0), Vector3(1.64, 0.29, 0.66), Color("#72503b"))
	for side in [-1, 1]:
		k.box("planks", Vector3(0, 0.29, side * 0.36), Vector3(1.81, 0.10, 0.09), WOOD)
		k.box("planks", Vector3(side * 0.86, 0.29, 0), Vector3(0.09, 0.10, 0.73), WOOD)
	for i in 4:
		var root := Vector3(-0.60 + i * 0.40, 0.29, 0.05 if i % 2 == 0 else -0.05)
		for j in 6:
			var angle := float(j) * TAU / 6.0 + i * 0.71
			var direction := Vector3(cos(angle), 0.0, sin(angle))
			var side := direction.cross(Vector3.UP) * 0.055
			var rise := 0.22 + 0.055 * float(j % 3)
			var ridge := root + direction * 0.085 + Vector3.UP * rise * 0.60
			var tip := root + direction * 0.19 + Vector3.UP * rise
			k.poly("color", [root, ridge + side, tip, ridge], Vector3.UP, Color("#719750"))
			k.poly("color", [root, ridge, tip, ridge - side], Vector3.UP, Color("#465f36"))
		if i % 2 == 0:
			k.box("color", root + Vector3.UP * 0.21, Vector3(0.035, 0.42, 0.035), Color("#6a7940"))
			k.box("color", root + Vector3.UP * 0.43, Vector3(0.14, 0.13, 0.14), Color("#d77465"))
			k.box("color", root + Vector3.UP * 0.50, Vector3(0.075, 0.06, 0.075), Color("#f2bc70"))
	_garden_bed = k.mesh()
	return _garden_bed


## Low-poly plants for Dustwell's cottage yards, in the look of voxel_props.gd's cacti (world.gd YARD_PLANTS):
## 0 an agave (a rosette of blue-green spikes with dry tips), 1 a prickly pear (flat pads stacked up, some turned
## side-on, with pink fruit along their tops).
static func yard_plant(variant: int) -> ArrayMesh:
	if _yard_plants.has(variant):
		return _yard_plants[variant]
	var mesh: ArrayMesh
	if variant == 0:
		var g := VM.Grid.new(24, 14, 24)
		var leaf := g.add_color(Color("#72a08a"))
		var shade := g.add_color(Color("#4f7c68"))
		var tip := g.add_color(Color("#c49a5a"))
		var c := Vector3(12, 1, 12)
		# a low ring of long leaves, and a steeper ring of short ones inside it: [leaves, reach, rise, turn]
		for ring in [[9, 9.5, 3.5, 0.0], [6, 6.0, 10.0, 0.35]]:
			for i in int(ring[0]):
				var a: float = TAU * i / float(ring[0]) + float(ring[3])
				var end := c + Vector3(cos(a) * float(ring[1]), float(ring[2]), sin(a) * float(ring[1]))
				g.capsule(c, end, 1.9, 0.6, leaf)
				g.ellipsoid(end, Vector3(0.9, 0.9, 0.9), tip)
		g.paint_if(shade, leaf, func(x, y, z): return y <= 2 or (x * 3 + z) % 5 == 0)
		mesh = VM.build(g, VP.VS)
	else:
		var g := VM.Grid.new(22, 26, 22)
		var pad := g.add_color(Color("#6aa84e"))
		var dark := g.add_color(Color("#4a8238"))
		var fruit := g.add_color(Color("#d8457a"))
		# [middle, half sizes]: pads face the front, or turn side-on
		var pads := [[Vector3(11, 6, 11), Vector3(4.5, 6, 1.6)], [Vector3(7, 15, 11), Vector3(3.8, 5, 1.5)],
			[Vector3(15, 14, 11), Vector3(1.5, 5, 3.8)], [Vector3(10, 21, 11), Vector3(3, 4, 1.4)],
			[Vector3(16, 6, 8), Vector3(1.5, 4.5, 3.2)]]
		for p in pads:
			g.ellipsoid(p[0], p[1], pad)
		g.paint_if(dark, pad, func(x, y, z): return (x + y * 2 + z) % 4 == 0)
		for p in pads:
			var size: Vector3 = p[1]
			var top: Vector3 = p[0] + Vector3(0, size.y - 0.5, 0)
			var along := Vector3(1.5, 0, 0) if size.x > size.z else Vector3(0, 0, 1.5)
			g.ellipsoid(top - along, Vector3(1.1, 1.2, 1.1), fruit)
			g.ellipsoid(top + along - Vector3(0, 0.6, 0), Vector3(1.1, 1.2, 1.1), fruit)
		mesh = VM.build(g, VP.VS)
	_yard_plants[variant] = mesh
	return mesh


## The balcony rail carries a wide burgundy sign with two banks of warm marquee bulbs.
static func _saloon_marquee(parent: Node3D, width: float, centre: Vector3) -> void:
	var sign := MeshInstance3D.new()
	sign.name = "SaloonMarquee"
	sign.position = centre
	var k := VBld.Kit.new()
	k.soft = true
	var gold := Color("#f4b869")
	k.box("color", Vector3.ZERO, Vector3(width, 1.16, 0.13), Color("#752934"), true)
	k.box("color", Vector3(0, 0, 0.066), Vector3(width - 0.12, 1.04, 0.03), gold, true)
	k.box("color", Vector3(0, 0, 0.082), Vector3(width - 0.22, 0.94, 0.03), Color("#451c2d"), true)
	var lamps: Array[StandardMaterial3D] = []
	var keys := ["saloon_bulbs_a", "saloon_bulbs_b"]
	for phase in keys.size():
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#d59150")
		mat.emission_enabled = true
		mat.emission = Color("#ffce75")
		mat.emission_energy_multiplier = 1.55 if phase == 0 else 0.12
		mat.roughness = 0.6
		k.material_overrides[keys[phase]] = mat
		lamps.append(mat)
	var edge := width / 2.0 - 0.18
	for i in 17:
		var x := lerpf(-edge, edge, float(i) / 16.0)
		_marquee_bulb(k, keys[i % 2], Vector3(x, 0.42, 0.102))
		_marquee_bulb(k, keys[(i + 1) % 2], Vector3(x, -0.42, 0.102))
	for side in [-1, 1]:
		for i in 3:
			_marquee_bulb(k, keys[i % 2], Vector3(edge * side, (i - 1) * 0.21, 0.102))
		_star(k, Vector3(side * (edge - 0.31), -0.04, 0.100), 0.15, gold)
	sign.mesh = k.mesh()
	_words(sign, "OASIS", Vector3(0, 0.27, 0.106), gold.lightened(0.32), 0.0058)
	_words(sign, "SALOON", Vector3(0, -0.06, 0.106), Color("#fff0bb"), 0.0115)
	sign.ready.connect(func() -> void:
		var blink := sign.create_tween().set_loops()
		blink.tween_interval(0.52)
		blink.tween_property(lamps[0], "emission_energy_multiplier", 0.12, 0.12)
		blink.parallel().tween_property(lamps[1], "emission_energy_multiplier", 1.55, 0.12)
		blink.tween_interval(0.52)
		blink.tween_property(lamps[0], "emission_energy_multiplier", 1.55, 0.12)
		blink.parallel().tween_property(lamps[1], "emission_energy_multiplier", 0.12, 0.12)
	)
	parent.add_child(sign)


static func _marquee_bulb(k: VBld.Kit, key: String, centre: Vector3) -> void:
	for i in 8:
		var a := Vector2.from_angle(float(i) * TAU / 8.0) * 0.054
		var b := Vector2.from_angle(float(i + 1) * TAU / 8.0) * 0.054
		k.poly(key, [centre + Vector3(0, 0, 0.012), centre + Vector3(a.x, a.y, 0), centre + Vector3(b.x, b.y, 0)], Vector3.BACK)


## Fills a span of a front with windows (wide: shop windows; house; barred: small ones for the bars), or plain wall
## where none fit; returns each window's [centre, share of the wall].
static func _openings(hb, a: float, b: float, y: float, mat: Material, kind: String) -> Array:
	var span := b - a
	if span < 0.05:
		return []
	var list: Array = {"wide": VBld.PACK_WIDE, "house": VBld.PACK_WINDOWS,
		"barred": ["win_small_1"], "cottage": ["win_small_1"]}.get(kind, VBld.PACK_WINDOWS)
	var unit := 2.6 if kind == "wide" else (1.3 if kind == "cottage" else 1.7)
	var n := int(span / unit)
	if n < 1 and kind == "wide" and span >= 1.5:
		list = VBld.PACK_WINDOWS
		n = 1
	if n < 1:
		hb.place("wall_2" if span > 1.4 else "wall_1", Vector2i(0, 1), (a + b) / 2.0, span, y, mat)
		return []
	var share := span / n
	var pick: String = list[hb.rng.randi_range(0, list.size() - 1)]
	var out := []
	for i in n:
		var c := a + share * (i + 0.5)
		hb.place(pick, Vector2i(0, 1), c, share, y, mat)
		out.append([c, share])
	return out


## The saloon's open doorway: the front wall in two halves with a gap between them, a dim barroom recessed behind it,
## and the batwing doors hung in the frame (the node "Batwings", at the middle of the doorway's foot).
static func _swing_doorway(body: Node3D, k: VBld.Kit, hb, x0: float, x1: float, y: float, zf: float, door_lx: float, mat: Material) -> void:
	var half := DOORWAY / 2.0
	for span in [[x0, door_lx - half], [door_lx + half, x1]]:
		_front_wall(hb, span[0], span[1], y, mat)
	var head := y + DOOR_HEAD
	k.box(SIDING, Vector3(door_lx, (head + y + S) / 2.0, zf - THICK / 2.0), Vector3(DOORWAY, y + S - head, THICK))
	# the room beyond: boards underfoot, dark walls, a shelf of bottles under a lamp at the back
	var back := zf - RECESS
	var dim := Color("#3a231a")
	k.box("planks", Vector3(door_lx, y + 0.006, (zf + back) / 2.0), Vector3(DOORWAY, 0.012, RECESS), WOOD.darkened(0.25))
	k.box("color", Vector3(door_lx, y + DOOR_HEAD / 2.0, back), Vector3(DOORWAY + 0.1, DOOR_HEAD, 0.04), dim)
	for sx in [-1.0, 1.0]:
		k.box("color", Vector3(door_lx + sx * (half + 0.02), y + DOOR_HEAD / 2.0, (zf + back) / 2.0 - 0.01), Vector3(0.04, DOOR_HEAD, RECESS), dim.lightened(0.07))
	k.box("color", Vector3(door_lx, head + 0.02, (zf + back) / 2.0), Vector3(DOORWAY + 0.1, 0.04, RECESS), dim)
	k.box("planks", Vector3(door_lx, y + 1.2, back + 0.08), Vector3(DOORWAY - 0.12, 0.05, 0.12), WOOD)
	var bottles := [Color("#5f9a6a"), Color("#c8702e"), Color("#8a3a4a"), Color("#d8a840"), Color("#4f7f9a")]
	for i in bottles.size():
		var x := door_lx - 0.34 + i * 0.17
		k.box("color", Vector3(x, y + 1.33, back + 0.09), Vector3(0.07, 0.2, 0.07), bottles[i])
		k.box("color", Vector3(x, y + 1.47, back + 0.09), Vector3(0.03, 0.08, 0.03), bottles[i])
	k.box("glow", Vector3(door_lx, y + 1.78, back + 0.06), Vector3(0.16, 0.12, 0.06), Color("#ffc870"))
	# the frame round the opening, and the doormat
	for sx in [-1.0, 1.0]:
		k.box("planks", Vector3(door_lx + sx * (half + 0.055), y + DOOR_HEAD / 2.0, zf + 0.04), Vector3(0.11, DOOR_HEAD, 0.12), TRIM)
	k.box("planks", Vector3(door_lx, head + 0.07, zf + 0.05), Vector3(DOORWAY + 0.34, 0.14, 0.14), WOOD)
	k.box("color", Vector3(door_lx, y + 0.012, zf + 0.24), Vector3(0.74, 0.024, 0.28), Color("#a85a4a"))
	k.box("color", Vector3(door_lx, y + 0.02, zf + 0.24), Vector3(0.59, 0.016, 0.18), Color("#d9a066"))
	var doors: Node3D = Batwings.pair(DOORWAY)[0]
	doors.position = Vector3(door_lx, y, zf + 0.02)
	body.add_child(doors)


## A storey's plain front wall, behind the framed windows and door (frontier_details.gd).
static func _front_wall(hb, x0: float, x1: float, y: float, mat: Material) -> void:
	hb.place("wall_2", Vector2i(0, 1), (x0 + x1) / 2.0, x1 - x0, y, mat)


## The framed windows along a span of the front at wall face z; returns each one's [centre, width].
static func _windows(k: VBld.Kit, a: float, b: float, y: float, z: float, kind: String, accent: Color, blooms: int, boxes: bool) -> Array:
	var span := b - a
	if span < 0.62:
		return []
	var unit := 2.6 if kind == "wide" else 1.55
	var n := maxi(1, int(span / unit))
	var share := span / n
	var out := []
	for i in n:
		var c := a + share * (i + 0.5)
		if kind == "wide" and share >= 1.25:
			var ww := minf(share - 0.3, 1.9)
			Details.shop_window(k, Vector3(c, y + 1.33, z), ww, 1.16, accent, blooms + i)
			out.append([c, ww])
			continue
		var shutters := share >= 1.2
		var ww := clampf(share - (0.66 if shutters else 0.26), 0.4, 0.8)
		var o := {"shutter": accent, "shutters": shutters, "arch": kind == "upper"}
		if boxes:
			o["box"] = blooms + i
		Details.window(k, Vector3(c, y + 1.36, z), ww, 1.0, o)
		out.append([c, ww])
	return out


## The things that make a porch lived in: pots by the door, hanging baskets from the beam, and a bench, barrel or
## crate where there's room.
static func _porch_things(k: VBld.Kit, w: float, zf: float, zp: float, posts: Array, post_top: float, door_lx: float,
		spots: Array, o: Dictionary, rng: RandomNumberGenerator) -> void:
	var v := rng.randi_range(0, 5)
	for sx in [-1.0, 1.0]:
		var px: float = door_lx + sx * 0.76
		if absf(px) < w / 2.0 - 0.3:
			Details.potted(k, Vector3(px, PLINTH, zf + 0.2), v + (0 if sx < 0 else 1))
	for i in posts.size() - 1:
		var mx: float = (posts[i] + posts[i + 1]) / 2.0
		if absf(mx - door_lx) > 1.0 and not o.get("balcony", false):
			Details.hanging_basket(k, Vector3(mx, post_top, zp), v + i)
	# against the wall under a window, or by the porch's end
	for i in spots.size():
		var sp: Array = spots[i]
		if o.get("cosy", "") == "home" or (i + v) % 3 == 0:
			if String(o.get("ground", "")) != "wide":
				Details.barrel(k, Vector3(signf(sp[0] - door_lx) * (w / 2.0 - 0.36), PLINTH, zp - 0.36))
				break
		else:
			Details.bench(k, Vector3(sp[0], PLINTH, zf + 0.34), minf(float(sp[1]) + 0.2, 0.95), WOOD.lightened(0.2))
			break


## A storey's back and sides: plain walls.
static func _walls(hb, x0: float, x1: float, bd: float, y: float, mat: Material) -> void:
	hb.place("wall_2", Vector2i(0, -1), 0.0, x1 - x0, y, mat)
	var z0 := -bd / 2.0 + IN + THICK
	var z1 := bd / 2.0 - IN - THICK
	for sx in [-1, 1]:
		hb.place("wall_2", Vector2i(sx, 0), (z0 + z1) / 2.0, z1 - z0, y, mat)


## Where the porch posts stand along the front: at both ends and about every 1.8 between, never in front of the door.
static func _posts(w: float, door_lx: float) -> Array:
	var a := -w / 2.0 + 0.1
	var b := w / 2.0 - 0.1
	var n := maxi(1, int(round((b - a) / 1.8)))
	var out := []
	for i in n + 1:
		var px := a + (b - a) * float(i) / n
		if i > 0 and i < n and absf(px - door_lx) < 0.95:
			px = door_lx + signf(px - door_lx + 0.001) * 0.95
		out.append(px)
	return out


## A plain plank railing from p0 to p1 (its foot), with a top rail and pickets.
static func _railing(k: VBld.Kit, p0: Vector3, p1: Vector3) -> void:
	var len := p0.distance_to(p1)
	var mid := (p0 + p1) / 2.0
	var along_x := absf(p1.x - p0.x) > absf(p1.z - p0.z)
	_trim_box(k, mid + Vector3(0, 0.82, 0), Vector3(len if along_x else 0.08, 0.08, 0.08 if along_x else len),
		Vector3.RIGHT if along_x else Vector3.BACK)
	var n := maxi(2, int(len / 0.28))
	for i in n + 1:
		var p := p0.lerp(p1, float(i) / n)
		_trim_box(k, p + Vector3(0, 0.4, 0), Vector3(0.05, 0.8, 0.05), Vector3.UP)


## The false front over a store: a tall board across the street side, stepped up in the middle, arched or flat, with a
## cornice, a sign board (the shop's icon, or words), and for the jail a sheriff's star. Returns its top.
static func _false_front(node: Node3D, k: VBld.Kit, w: float, zf: float, top: float, shape: String, o: Dictionary) -> float:
	var z := zf + 0.08
	var base := top - 0.25
	var hi := top + FALSE_FRONT
	var side_hi := hi - (0.42 if shape in ["step", "arch"] else 0.0)
	k.box(SIDING, Vector3(0, (base + side_hi) / 2.0, z), Vector3(w + 0.08, side_hi - base, 0.16))
	_trim_box(k, Vector3(0, side_hi + 0.05, z + 0.02), Vector3(w + 0.2, 0.1, 0.24))
	var peak := side_hi + 0.1
	if shape == "step":
		var sw := minf(w * 0.5, 2.6)
		k.box(SIDING, Vector3(0, (side_hi + hi) / 2.0, z), Vector3(sw, hi - side_hi, 0.16))
		_trim_box(k, Vector3(0, hi + 0.05, z + 0.02), Vector3(sw + 0.14, 0.1, 0.24))
		peak = hi + 0.1
	elif shape == "arch":
		var r := minf(w * 0.24, 1.2)
		var seg := 10
		for i in seg:
			var a0 := PI * float(i) / seg
			var a1 := PI * float(i + 1) / seg
			k.poly(SIDING, [Vector3(0, side_hi, z + 0.08), Vector3(cos(a0) * r, side_hi + sin(a0) * r * 0.5, z + 0.08), Vector3(cos(a1) * r, side_hi + sin(a1) * r * 0.5, z + 0.08)], Vector3.BACK)
			_trim_box(k, Vector3(cos((a0 + a1) / 2.0) * r, side_hi + sin((a0 + a1) / 2.0) * r * 0.5 + 0.04, z + 0.1), Vector3(0.36, 0.08, 0.1))
		peak = side_hi + r * 0.5 + 0.1
	# the sign board, centred on the front
	var sy := base + (side_hi - base) * 0.55
	var brand := Color(VBld.SHOP_ROOF.get(String(o.get("icon", "")), "#5a3424"))
	var board := Finish.board(String(o["icon"]), VBld.SIGN_SIZE) if o.has("icon") and not o.has("words") else null
	if o.has("words"):
		var text := String(o["words"])
		# every board is one height, and no narrower than a shop's
		var bw := minf(w - 0.5, maxf(VBld.SIGN_SIZE.x, 0.42 * text.length() + 0.5))
		_trim_box(k, Vector3(0, sy, z + 0.15), Vector3(bw, VBld.SIGN_SIZE.y, 0.16))
		k.box("color", Vector3(0, sy, z + 0.235), Vector3(bw - 0.14, 0.5, 0.02), Color("#5a3424") if not o.has("icon") else brand.darkened(0.25))
		Finish.frame(k, Vector3(0, sy, z + 0.245), Vector2(bw, VBld.SIGN_SIZE.y))
		_words(node, text, Vector3(0, sy, z + 0.25 - PORCH / 2.0), Color("#ffe7a8"))
	elif board != null:
		board.position = Vector3(0, sy, z + 0.16 - PORCH / 2.0)
		node.add_child(board)
	elif o.has("icon"):
		_trim_box(k, Vector3(0, sy, z + 0.1), Vector3(VBld.SIGN_SIZE.x, VBld.SIGN_SIZE.y, 0.06))
		k.box("color", Vector3(0, sy, z + 0.135), Vector3(1.5, 0.42, 0.02), brand.darkened(0.25))
		var icon := MeshInstance3D.new()
		icon.mesh = VP.icon(String(o["icon"]))
		icon.position = Vector3(0, sy - 0.02, VBld._on_face(icon.mesh, z + 0.15) - PORCH / 2.0)
		node.add_child(icon)
	if o.get("marquee", false):
		_star(k, Vector3(0, peak - 0.31, z + 0.1), 0.20, BRASS)
	# trim that makes the front dressy: brackets under the cornice, diamonds by the sign, finials on its corners
	var accent: Color = o["accent"]
	var count := int(w / 0.55)
	for i in count + 1:
		var bx := -w / 2.0 + 0.1 + (w - 0.2) * i / count
		k.box("color", Vector3(bx, side_hi - 0.06, z + 0.11), Vector3(0.1, 0.12, 0.08), Color("#fbf1dc"))
	for sx in [-1.0, 1.0]:
		if w >= 4.0:
			Details.diamond(k, Vector3(sx * (w / 2.0 - 0.4), sy, z + 0.1), 0.19, Color("#fbf1dc"), accent)
		_trim_box(k, Vector3(sx * (w / 2.0 - 0.06), (base + side_hi) / 2.0, z + 0.05), Vector3(0.14, side_hi - base, 0.18), Vector3.UP)
		k.blob("color", Vector3(sx * (w / 2.0 - 0.02), side_hi + 0.22, z + 0.02), Vector3(0.09, 0.12, 0.09), accent, 8, 5)
	return peak


## Big painted letters on a sign board, in the shared semibold heading font.
static func _words(node: Node3D, text: String, p: Vector3, col: Color, pixel_size := 0.0068) -> void:
	var l := Label3D.new()
	load("res://scripts/gfx/world_lettering.gd").apply(l, text)
	l.font_size = 64
	l.pixel_size = pixel_size
	l.outline_size = 0
	l.modulate = col
	l.position = p
	node.add_child(l)


## A five-pointed star badge facing the street.
static func _star(k: VBld.Kit, c: Vector3, r: float, col: Color) -> void:
	var pts := []
	for i in 10:
		var a := PI / 2.0 + TAU * float(i) / 10.0
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector3(cos(a) * rr, sin(a) * rr, 0))
	for i in 10:
		k.poly("color", [c, pts[i], pts[(i + 1) % 10]], Vector3.BACK, col)
	k.box("color", c - Vector3(0, 0, 0.02), Vector3(r * 0.5, r * 0.5, 0.02), col.darkened(0.3))


## Missing-trainer posters pinned to the porch posts beside the door (one face for each trainer). Once the trainers
## are home, each has FOUND stamped across it.
static func _posters(k: VBld.Kit, posts: Array, door_lx: float, z: float, rng: RandomNumberGenerator) -> void:
	var found := _trainers_home()
	for px in posts:
		if absf(float(px) - door_lx) > 2.2 or rng.randf() < 0.35:
			continue
		poster(k, Vector3(float(px), PLINTH + 1.45, z), rng.randi_range(0, 2), found, 0.8)


## One poster: a cream sheet with MISSING's red band, the trainer's picture in their shirt and hair colours, and lines
## of print; `found` adds the green FOUND band. `c` is the middle of its face.
static func poster(k: VBld.Kit, c: Vector3, who: int, found: bool, s := 1.0) -> void:
	var look: Dictionary = TrainerCell.LOOKS[who % TrainerCell.LOOKS.size()]
	k.box("color", c, Vector3(0.4, 0.54, 0.02) * s, Color("#f6ecd2"))
	k.box("color", c + Vector3(0, 0.2, 0.012) * s, Vector3(0.34, 0.08, 0.01) * s, Color("#c8382e"))
	k.box("color", c + Vector3(0, 0.04, 0.012) * s, Vector3(0.2, 0.2, 0.01) * s, Color(look["shirt"]))
	k.box("color", c + Vector3(0, 0.1, 0.016) * s, Vector3(0.1, 0.08, 0.01) * s, Color(look["hair"]))
	k.box("color", c + Vector3(0, 0.05, 0.018) * s, Vector3(0.08, 0.07, 0.01) * s, Color(look["skin"]))
	for i in 2:
		k.box("color", c + Vector3(0, -0.12 - i * 0.06, 0.012) * s, Vector3(0.28 - i * 0.08, 0.025, 0.01) * s, Color("#6a5a4a"))
	if found:
		k.box("color", c + Vector3(0, -0.02, 0.022) * s, Vector3(0.44, 0.1, 0.01) * s, Color("#3f9a52"))


## A notice board on two posts under a little plank roof, MISSING painted along its top, with one trainer's poster
## (`who`), or all three (-1), pinned to it: Story's poster boards, which you can read. Faces +z.
static func poster_board(who: int, found: bool) -> Node3D:
	var node := Node3D.new()
	var k := VBld.Kit.new()
	k.soft = true
	for sx in [-0.48, 0.48]:
		k.box("planks", Vector3(sx, 0.85, 0), Vector3(0.1, 1.7, 0.1), WOOD)
	k.box("planks", Vector3(0, 1.08, 0.02), Vector3(1.12, 0.92, 0.06), DECK.lightened(0.05))
	k.box("planks", Vector3(0, 1.62, 0.04), Vector3(1.2, 0.18, 0.1), TRIM)
	k.box("planks", Vector3(0, 1.76, -0.02), Vector3(1.32, 0.06, 0.3), WOOD.darkened(0.1))
	if who >= 0:
		poster(k, Vector3(0, 1.06, 0.06), who, found, 1.45)
	else:
		for i in 3:
			poster(k, Vector3(-0.35 + i * 0.35, 1.06, 0.06), i, found, 0.78)
	var mi := MeshInstance3D.new()
	mi.mesh = k.mesh()
	node.add_child(mi)
	var l := Label3D.new()
	load("res://scripts/gfx/world_lettering.gd").apply(l, "FOUND" if found else "MISSING")
	l.font_size = 64
	l.pixel_size = 0.0034
	l.outline_size = 0
	l.modulate = Color("#3f9a52") if found else Color("#c8382e")
	l.position = Vector3(0, 1.62, 0.1)
	node.add_child(l)
	return node


static func _trainers_home() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var gs: Node = tree.root.get_node_or_null("GameState") if tree != null else null
	return gs != null and bool(gs.call("flag", "trainers_freed"))


# ================================================================ the Beast Center
## The Beast Center: the temple every town has (voxel_buildings.gd "Beast Center: a small temple"), standing back
## behind a colonnade where its neighbours have porches: walls of pale stone on a stone platform, round stone columns
## carrying a stone beam and a tiled porch roof, and over the door, where a store's false front would step up, the
## stepped pediment with the pawprint roundel; a stepped tiled roof with a crystal at its peak. Returns its top.
static func _beast_center(node: Node3D, w: float, d: float, door_lx: float) -> float:
	var body := Node3D.new()
	body.position.z = -PORCH / 2.0
	node.add_child(body)
	var bd := d - PORCH
	var hb = HouseBuilder.new()
	hb.node = body
	hb.w = w
	hb.d = bd
	hb.rng.seed = int(w * 13.0 + d)
	hb.stone_windows = true
	var k := VBld.Kit.new()
	k.soft = true
	var stone := VBld.SHRINE_STONE.lerp(Color("#e8c9a0"), 0.3)
	var tile := VBld.SHRINE_TILE.lerp(Color("#c8703c"), 0.4)
	var mat: Material = HouseBuilder.wall_material("plaster", stone)
	var zf := bd / 2.0 - IN
	var zp := bd / 2.0 + PORCH - 0.2
	var zfront := bd / 2.0 + PORCH - 0.03
	var x0 := -w / 2.0 + IN + THICK
	var x1 := w / 2.0 - IN - THICK
	# the platform: stone under the hall and the colonnade, a broad step down at the door
	var flag := stone.darkened(0.2)
	k.box("stone", Vector3(0, PLINTH / 2.0, 0), Vector3(w - 0.08, PLINTH, bd - 0.08), flag)
	k.box("stone", Vector3(0, PLINTH / 2.0, (zf + zfront - 0.32) / 2.0), Vector3(w - 0.04, PLINTH, zfront - 0.32 - zf), flag.lightened(0.08))
	k.box("stone", Vector3(door_lx, PLINTH / 4.0, zfront - 0.16), Vector3(1.6, PLINTH / 2.0, 0.32), flag)
	for sx in [-1.0, 1.0]:
		k.box("stone", Vector3(sx * (w / 2.0 - 0.6), PLINTH / 2.0, zfront - 0.16), Vector3(1.2, PLINTH, 0.32), flag.lightened(0.08))
	var y := PLINTH
	var dw := 1.5
	hb.place("door_6", Vector2i(0, 1), door_lx, dw, y, mat)
	k.box("color", Vector3(door_lx + 0.27, y + 0.95, zf + 0.05), Vector3(0.07, 0.07, 0.07), BRASS)
	_openings(hb, x0, door_lx - dw / 2.0, y, mat, "house")
	_openings(hb, door_lx + dw / 2.0, x1, y, mat, "house")
	_walls(hb, x0, x1, bd, y, mat)
	VBld._shrine_corners(k, w, bd, y, S, stone)
	var top := VBld._shrine_frieze(k, w, bd, y + S, stone, 0.5)
	var peak := VBld.shrine_roof(k, w, bd, top, "tile", tile, stone)
	# the colonnade: round columns on square bases, a stone beam on their tops, and a tiled roof from the wall to it
	var post_top := PLINTH + POST_TOP
	var posts := _posts(w, door_lx)
	for px in posts:
		k.box("plaster", Vector3(px, PLINTH + 0.08, zp), Vector3(0.34, 0.16, 0.34), stone.darkened(0.12))
		VBld._column(k, "plaster", Vector3(px, PLINTH + 0.16, zp), 0.115, post_top - PLINTH - 0.28, 10, stone.lightened(0.03), PI / 10.0)
		k.box("plaster", Vector3(px, post_top - 0.06, zp), Vector3(0.34, 0.12, 0.34), stone.darkened(0.06))
	k.box("plaster", Vector3(0, post_top + 0.09, zp), Vector3(w - 0.04, 0.18, 0.3), stone, true)
	k.box("color", Vector3(0, post_top + 0.03, zp + 0.006), Vector3(w - 0.03, 0.05, 0.3), VBld.SHRINE_GOLD.darkened(0.1))
	var yw := PLINTH + S - 0.04
	VBld._slope(k, "tile", [Vector3(-w / 2.0, post_top + 0.18, zp + 0.17), Vector3(w / 2.0, post_top + 0.18, zp + 0.17), Vector3(w / 2.0, yw, zf),
		Vector3(-w / 2.0, yw, zf)], tile, Vector3.RIGHT)
	_posters(k, posts, door_lx, zp + 0.125, RandomNumberGenerator.new())
	# over the door, where a store's false front would stand: the stepped pediment with the pawprint
	var hi := VBld.shrine_pediment(k, Vector3(door_lx, post_top + 0.18, zp), minf(3.0, w - 1.0), 0.3, 0.9, stone)
	for sx in [-1.0, 1.0]:
		var bx: float = door_lx + sx * 1.3
		if absf(bx) < w / 2.0 - 0.4:
			VBld._shrine_banner(k, Vector3(bx, y + S - 0.2, zf + 0.03), 0.36, 0.7)
	var l := OmniLight3D.new()
	l.light_color = Color("#ffd8a0")
	l.light_energy = 0.7
	l.omni_range = 3.5
	l.position = Vector3(door_lx, 1.6, zp)
	body.add_child(l)
	hb.finish()
	var km := MeshInstance3D.new()
	km.mesh = k.mesh()
	body.add_child(km)
	return maxf(hi + 0.1, peak)
