extends RefCounted
## Scaraba Desert landmarks from scaraba_desert.gd, built as story objects.
##   spring        the cold spring in its stone bowl: a drink heals the party (oasis_cold_spring)
##   hot_spring    a steaming pool: a soak heals the party (oasis_hot_spring)
##   reeds         the reed pool's marker: a quiet line, the oasis found (oasis_reed_pool)
##   cactus        the Singing Cactus: it sings only to someone standing beside it facing away (singing_cactus.gd)
##   shrine        the half-buried shrine's carving: the arch-wizard and the desert's test
##   statue        one of the Three Sleeping Statues ("beast": its likeness); they don't wake yet
##   star_mark     a star cut on one of Valkoog's landings ("size" 1-6)
##   conduit       the gear-iron pipe the wind bared once the air guardian was calmed at Valkoog
##   guide         the person in the hat a size too big beside every pool (scaraba_desert.gd OASES): a silly line,
##                 then a useful one that follows the chapter (the band's debt, the star, the trail, the town)
## The "desert_pyramid" spec: the sandstone dressing of its terraces (valkoog_pyramid.gd), as one silent
## story object on a tile nobody can stand beside.
const Pyramid = preload("res://scripts/gfx/valkoog_pyramid.gd")
const StarLocks = preload("res://scripts/world/star_locks.gd")
const VA = preload("res://scripts/gfx/voxel_assets.gd")
const ItemDB = preload("res://scripts/data/item_db.gd")
const Desert = preload("res://scripts/world/scaraba_desert.gd")
const Person = preload("res://scripts/gfx/voxel_person.gd")
const STATUES := {"owl": "an owl", "snake": "a coiled serpent", "cat": "a long-eared cat"}
## One for each pool in scaraba_desert.gd OASES, in its order: a big straw hat each, a silly line each.
const GUIDES := [
	{"name": "Hat Lady Oona", "model": "tf10", "shirt": "#c2683f", "pants": "#3c4554", "hair": "#493227",
		"skin": "#d2a579", "shoes": "#603e31", "straw": "#e2c489", "band": "#b9583e",
		"line": "This hat keeps the sun off my face. All of it. I haven't seen my own face since spring."},
	{"name": "Brim Bob", "model": "tf2", "shirt": "#477e78", "pants": "#494255", "hair": "#292620",
		"skin": "#b47850", "shoes": "#49392f", "straw": "#d8b875", "band": "#30766a",
		"line": "The hat's for the heat. The second hat under it is for the heat that gets past the first hat."},
	{"name": "Shade Sam", "model": "tf30", "shirt": "#87629b", "pants": "#3b504f", "hair": "#684531",
		"skin": "#e2b784", "shoes": "#513b36", "straw": "#e6cd94", "band": "#78569b",
		"line": "I've been out here so long the sand thinks I'm a rock. A very fashionable rock."},
	{"name": "Parasol Pip", "model": "tf13", "shirt": "#b93646", "pants": "#3a3040", "hair": "#241d18",
		"skin": "#d8a880", "shoes": "#4a3a2a", "straw": "#dcc07e", "band": "#b8863a",
		"line": "My hat's so wide the birds use it as a landing strip. I charge them in crumbs."},
	{"name": "Sunhat Sil", "model": "tf29", "shirt": "#3a6ab8", "pants": "#2a2a3a", "hair": "#5a3a24",
		"skin": "#e8c0a0", "shoes": "#3a3020", "straw": "#cfae63", "band": "#3a6ab8",
		"line": "I walked out here to find myself. Found the hat instead. Honestly, better trade."},
	{"name": "Umbrella Moss", "model": "tf62", "shirt": "#3a8a4a", "pants": "#3a4030", "hair": "#2a2418",
		"skin": "#c89870", "shoes": "#40382c", "straw": "#d6bb78", "band": "#6a8a3a",
		"line": "They say you can't fold a desert. I've been trying all week. This hat's the only thing holding me together."},
	{"name": "Wide-Brim Wen", "model": "tf74", "shirt": "#7a4aa8", "pants": "#2e2a3a", "hair": "#3a2a1a",
		"skin": "#b98a62", "shoes": "#463428", "straw": "#e0c68a", "band": "#a82a3a",
		"line": "Water! Wonderful stuff. My hat can't swim, so I do the drinking for both of us."},
]


static func objects(map: Dictionary) -> Array:
	var out := []
	for s in map.get("desert_sights", []):
		var kind := String(s["kind"])
		var p := Vector2i(int(s["at"][0]), int(s["at"][1]))
		var o := {"kind": "story", "id": "desert_sight", "sight": kind, "name": "", "pos": p, "facing": Vector2i(0, 1), "still": true}
		match kind:
			"cactus":
				var c: Node3D = preload("res://scripts/gfx/singing_cactus.gd").new()
				c.tile = p
				o["scene"] = c
			"spring", "hot_spring":
				o["scene"] = _spring(kind == "hot_spring")
			"reeds":
				o["scene"] = _reed_post()
			"shrine":
				o["scene"] = _shrine()
			"statue":
				o.merge({"beast": String(s["beast"]), "scene": _statue(String(s["beast"]))}, true)
			"star_mark":
				o.merge({"size": int(s["size"]), "scene": _star_mark(int(s["size"]))}, true)
			"conduit":
				o["scene"] = _conduit()
			_:
				continue
		out.append(o)
	# A person in a large hat at every pool (something silly, then something that helps with the way on).
	if map.get("streamed_desert", false):
		for i in Desert.OASES.size():
			out.append({"kind": "story", "id": "desert_sight", "sight": "guide", "guide": i, "name": GUIDES[i]["name"],
				"pos": Desert.OASES[i] + Desert.OASIS_GUIDE, "facing": Vector2i.DOWN, "still": true, "scene": _guide(i)})
	# the pyramid's dressing: blocking, so it stays on its own tile (inside the temple's footprint) and nobody walks there
	var spec: Dictionary = map.get("desert_pyramid", {})
	if not spec.is_empty() and map.has("elev"):
		out.append({"kind": "story", "id": "desert_sight", "sight": "pyramid", "name": "", "facing": Vector2i(0, 1), "still": true,
			"blocking": true, "pos": Vector2i(int(spec["anchor"][0]), int(spec["anchor"][1])), "scene": Pyramid.dressing(map, spec)})
	return out


static func talk(world, n: Dictionary) -> void:
	match String(n.get("sight", "")):
		"spring":
			GameState.set_flag("oasis_cold_spring")
			GameState.heal_party()
			Sfx.play("heal")
			await Story.say(["Water wells up into the stone bowl, cold as winter even in this heat.",
				"Your beasts drink deep and shake themselves off, good as new."])
		"hot_spring":
			GameState.set_flag("oasis_hot_spring")
			GameState.heal_party()
			Sfx.play("heal")
			await Story.say(["A hot spring, bubbling up out of the sand! Your beasts wade in and soak until every ache is gone."])
		"reeds":
			GameState.set_flag("oasis_reed_pool")
			await Story.say(["Reeds rattle round a pool of clear water. Dragonflies skim it. It's the quietest place for miles."])
		"guide":
			var guide: Dictionary = GUIDES[int(n.get("guide", 0)) % GUIDES.size()]
			await Story.say([String(guide["line"]), _guide_tip()], String(n.get("name", "")))
		"cactus":
			await Story.say(["A tall old cactus. It seems to be holding its breath while you look at it."
				if not GameState.flag("cactus_heard") else "The cactus keeps quiet while you watch it. It only sings with your back turned."])
		"shrine":
			GameState.set_flag("shrine_read")
			await Story.say(["A shrine, sunk to its shoulders in the sand. A star is cut over its door, and words under it:",
				"\"The arch-wizard set the winds to keep the way. Let the desert test whoever crosses it: they shall find the way by the star, or not at all.\""])
		"statue":
			await Story.say(["A stone statue of %s, curled up fast asleep. Its eyes are shut tight." % STATUES.get(String(n.get("beast", "")), "a beast"),
				"There are two more like it nearby. Something tells you they'd wake for the right touch, but not yet."])

		"conduit":
			if GameState.flag("conduit_rubbed"):
				await Story.say(["The pipe runs north under the sand, stamped with its gear. You have the rubbing in your bag."])
				return
			GameState.set_flag("conduit_seen")
			await Story.say(["The wind has scoured the dune down to a pipe of gear-iron as thick as a barrel, running north under the sand.",
				"It's stamped with a gear in a circle. Gearheart's mark, out here in the middle of nowhere."])
			# the discovery goes back to Dalton as evidence (the plan's rubbing)
			GameState.set_flag("conduit_rubbed")
			GameState.receive_item("conduit_rubbing")
			Sfx.play("item")
			UI.toast("Received the %s!" % ItemDB.item_name("conduit_rubbing"), "item:conduit_rubbing")
			await Story.say(["You lay a page from your journal over the mark and rub it with a stub of charcoal.",
				"The gear comes away clean, and under it a line of letters: COGWORKS FREIGHT, SUBLEVEL 4. The rubbing goes in your bag."])
		"star_mark":
			GameState.set_flag("valkoog_landings")
			await Story.say(["A star is cut into the landing, wider than the one below it. Its points are numbered from the top, going round clockwise."
				if int(n.get("size", 1)) > 1 else "A small star is cut into the first landing, its points numbered from the top, going round clockwise."])


## What the person in the hat tells you, after the silly line: the next thing the desert asks of you.
static func _guide_tip() -> String:
	if not GameState.flag("band_freed"):
		return "The pale track from the Mesa Trail ends at five stone plates. Five folk must stand on them at once. Four musicians would just do it, if someone settled their tab at the Oasis Saloon."
	if not Desert.open(GameState.flags):
		return "Now ask each of the Rubywave Five for a different plate, then take the one left over. The way north opens from there."
	if not GameState.flag("desert_crossed"):
		return "The trail to Scaraba is the pale sand. Stick to it. Out in the open dunes, the desert walks you in circles."
	return "Scaraba's gate is north of here. Rosa's saloon in town pours the coldest drink in the desert."


## The person in the hat: a townsperson under a straw hat deliberately a size too large for them.
static func _guide(i: int) -> Node3D:
	var g: Dictionary = GUIDES[i]
	var actor := Person.build({"model": g["model"], "shirt": g["shirt"], "pants": g["pants"], "hair": g["hair"],
		"skin": g["skin"], "shoes": g["shoes"]})
	var straw := _mat(Color(g["straw"]))
	var band := _mat(Color(g["band"]))
	var skeleton: Skeleton3D = actor.get_meta("skeleton")
	var head := skeleton.find_bone("head")
	var mount := BoneAttachment3D.new()
	mount.bone_idx = head
	skeleton.add_child(mount)
	var hat := Node3D.new()
	hat.name = "Hat"
	mount.add_child(hat)
	# (it sits on the head's bone, so the crown clears the hair and tips with a nod, as the Brimwheel brothers' do)
	var head_scale := Person.SCALE * Person.HEAD_SCALE
	var head_y := skeleton.get_bone_global_rest(head).origin.y * Person.SCALE
	hat.position.y = (Person.height() - 0.01 - head_y) / head_scale
	hat.scale = Vector3.ONE / head_scale
	# (worn tipped back, so the face is still in the shade under it)
	hat.rotation = Vector3(-0.30, -0.28 + 0.19 * i, 0)
	var brim := CylinderMesh.new()
	brim.top_radius = 0.40
	brim.bottom_radius = 0.46
	brim.height = 0.055
	brim.radial_segments = 24
	_mesh(hat, brim, Vector3(0, 0.02, 0), straw)
	var crown := CylinderMesh.new()
	crown.top_radius = 0.17
	crown.bottom_radius = 0.27
	crown.height = 0.32
	crown.radial_segments = 20
	_mesh(hat, crown, Vector3(0, 0.185, 0), straw)
	var ribbon := CylinderMesh.new()
	ribbon.top_radius = 0.272
	ribbon.bottom_radius = 0.279
	ribbon.height = 0.07
	ribbon.radial_segments = 20
	_mesh(hat, ribbon, Vector3(0, 0.08, 0), band)
	Person.face(actor, Vector2i.DOWN)
	return actor


static func _mat(c: Color, rough := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


static func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _spring(hot: bool) -> Node3D:
	var root := Node3D.new()
	var rim := CylinderMesh.new()
	rim.top_radius = 0.46
	rim.bottom_radius = 0.52
	rim.height = 0.34
	rim.radial_segments = 12
	_mesh(root, rim, Vector3(0, 0.17, 0), _mat(Color("#9a8a74") if not hot else Color("#8a6a5a")))
	var pool := CylinderMesh.new()
	pool.top_radius = 0.38
	pool.bottom_radius = 0.38
	pool.height = 0.04
	pool.radial_segments = 12
	_mesh(root, pool, Vector3(0, 0.33, 0), preload("res://scripts/gfx/duck.gd").water(Color("#5ab8d8") if not hot else Color("#8ad0c8")))
	if hot:
		var steam := CPUParticles3D.new()
		steam.amount = 10
		steam.lifetime = 2.2
		steam.direction = Vector3.UP
		steam.spread = 12.0
		steam.initial_velocity_min = 0.3
		steam.initial_velocity_max = 0.5
		steam.gravity = Vector3.ZERO
		steam.scale_amount_min = 0.6
		steam.scale_amount_max = 1.2
		var puff := SphereMesh.new()
		puff.radius = 0.12
		puff.height = 0.24
		var pm := _mat(Color(1, 1, 1, 0.35))
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff.material = pm
		steam.mesh = puff
		steam.position.y = 0.4
		root.add_child(steam)
	return root


static func _reed_post() -> Node3D:
	var root := Node3D.new()
	var reed := CylinderMesh.new()
	reed.top_radius = 0.02
	reed.bottom_radius = 0.035
	reed.height = 1.1
	reed.radial_segments = 4
	var green := _mat(Color("#6a8a3a"))
	for i in 7:
		var a := i * TAU / 7.0
		var mi := _mesh(root, reed, Vector3(cos(a) * 0.22, 0.55, sin(a) * 0.22), green)
		mi.rotation.z = cos(a) * 0.12
		mi.rotation.x = sin(a) * 0.12
	return root


static func _shrine() -> Node3D:
	var root := Node3D.new()
	var sand := _mat(Color("#b8a284"))
	var block := BoxMesh.new()
	block.size = Vector3(0.9, 0.7, 0.7)
	_mesh(root, block, Vector3(0, 0.3, 0), sand)
	var cap := BoxMesh.new()
	cap.size = Vector3(1.05, 0.14, 0.82)
	_mesh(root, cap, Vector3(0, 0.71, 0), _mat(Color("#b08858")))
	var door := BoxMesh.new()
	door.size = Vector3(0.36, 0.42, 0.04)
	_mesh(root, door, Vector3(0, 0.22, 0.34), _mat(Color("#3a2a1a")))
	var carve := _mat(Color("#6a4a2a"))
	carve.cull_mode = BaseMaterial3D.CULL_DISABLED
	var star := _mesh(root, StarLocks.star_mesh(0.14, 0.0), Vector3(0, 0.55, 0.355), carve)
	star.rotation.x = PI / 2.0
	# a drift of sand banked up against it
	var drift := SphereMesh.new()
	drift.radius = 0.6
	drift.height = 0.5
	var dm := _mesh(root, drift, Vector3(0.15, 0.0, -0.1), _mat(Color("#e0c08a")))
	dm.scale = Vector3(1.4, 1.0, 1.1)
	# (a shrine stands taller than the hero, even half buried)
	root.scale = Vector3.ONE * 1.7
	return root


## A sleeping beast in stone: plain rounded shapes, eyes shut (two dark slits).
static func _statue(beast: String) -> Node3D:
	var root := Node3D.new()
	var stone := _mat(Color("#a89880"))
	var plinth := BoxMesh.new()
	plinth.size = Vector3(0.8, 0.24, 0.8)
	_mesh(root, plinth, Vector3(0, 0.12, 0), stone)
	var body := SphereMesh.new()
	body.radius = 0.34
	body.height = 0.56
	var b := _mesh(root, body, Vector3(0, 0.5, 0), stone)
	var head := SphereMesh.new()
	head.radius = 0.2
	head.height = 0.36
	var hy := 0.86
	match beast:
		"snake":
			b.scale = Vector3(1.2, 0.6, 1.2)
			hy = 0.72
		"cat":
			for side in [-1, 1]:
				var ear := CylinderMesh.new()
				ear.top_radius = 0.0
				ear.bottom_radius = 0.07
				ear.height = 0.2
				_mesh(root, ear, Vector3(0.1 * side, 1.08, 0.12), stone)
		"owl":
			b.scale = Vector3(1.0, 1.2, 1.0)
			hy = 0.98
	_mesh(root, head, Vector3(0, hy, 0.12), stone)
	var slit := BoxMesh.new()
	slit.size = Vector3(0.08, 0.015, 0.02)
	for side in [-1, 1]:
		_mesh(root, slit, Vector3(0.07 * side, hy + 0.03, 0.3), _mat(Color("#3a3028")))
	return root


static func _star_mark(size: int) -> Node3D:
	var root := Node3D.new()
	var plate := CylinderMesh.new()
	plate.top_radius = 0.3 + size * 0.025
	plate.bottom_radius = plate.top_radius
	plate.height = 0.06
	plate.radial_segments = 10
	_mesh(root, plate, Vector3(0, 0.03, 0), _mat(Color("#b8925a")))
	var glow := _mat(Color("#7fe8d0"))
	glow.emission_enabled = true
	glow.emission = Color("#7fe8d0")
	glow.emission_energy_multiplier = 0.5
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(root, StarLocks.star_mesh(0.18 + size * 0.025, 0.07), Vector3.ZERO, glow)
	return root


static func _conduit() -> Node3D:
	var root := Node3D.new()
	var pipe := CylinderMesh.new()
	pipe.top_radius = 0.3
	pipe.bottom_radius = 0.3
	pipe.height = 1.0
	pipe.radial_segments = 12
	var iron := _mat(Color("#6a6460"), 0.6)
	iron.metallic = 0.5
	var mi := _mesh(root, pipe, Vector3(0, 0.12, 0), iron)
	mi.rotation.z = PI / 2.0
	var flange := CylinderMesh.new()
	flange.top_radius = 0.36
	flange.bottom_radius = 0.36
	flange.height = 0.08
	flange.radial_segments = 12
	for side in [-1, 1]:
		var f := _mesh(root, flange, Vector3(0.42 * side, 0.12, 0), iron)
		f.rotation.z = PI / 2.0
	return root
