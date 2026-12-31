extends "res://scripts/gfx/room_builder_furnishing.gd"
## Part of room_builder.gd: the things on the walls, the lights and the homes pass.



# ---------------------------------------------------------------- on the walls
## Hangs a piece on the wall of tile (x, y), facing `inside` (the room side), `up` metres up, shifted `side` along.
func _hang(name: String, x: int, y: int, inside: Vector2i, up: float, side: float) -> MeshInstance3D:
	var m := piece(name)
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = m
	var yaw := atan2(float(inside.x), float(inside.y))
	var bb := m.get_aabb()
	var c := Vector3(x + 0.5, up, y + 0.5) + Vector3(inside.x, 0, inside.y) * (T / 2.0 + bb.size.z / 2.0 + 0.005)
	c += Basis(Vector3.UP, yaw) * Vector3(side, 0, 0)
	mi.position = c
	mi.rotation.y = yaw
	if name == "wall_light":
		_add_fixture(x, y, inside, up, side)
	if wallish(x, y):
		_attach(x, y, mi)
	else:
		parent.add_child(mi)
	return mi


## Marks a just-hung clock (`--scene=interiors` counts them: one per room at most); true when there is one.
func _mark_clock(mi: Node3D) -> bool:
	if mi == null:
		return false
	mi.set_meta("wall_clock", true)
	return true


## A barn's lantern on wall tile (x, y), on its face towards `inside` (barn_builder.gd).
func _lantern(x: int, y: int, inside: Vector2i) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = load("res://scripts/gfx/barn_builder.gd").lantern()
	mi.position = Vector3(x + 0.5, 1.75, y + 0.5) + Vector3(inside.x, 0, inside.y) * (T / 2.0 + 0.005)
	mi.rotation.y = atan2(float(inside.x), float(inside.y))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_attach(x, y, mi)


## Paintings, clocks, mirrors, shelves and lights on the walls: along each room's back walls (the ones the camera
## looks at) and side walls, where nothing tall stands in front.
func _wall_decor() -> void:
	if home:
		_home_wall_decor()
		return
	var furn: Dictionary = map.get("furniture", {})
	var hung := {}
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			if code(x, y) != MapGen.IWALL:
				continue
			if scaraba_textiles and _wall_used.has(Vector2i(x, y)):
				continue
			for inside in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)]:
				var r: Vector2i = Vector2i(x, y) + inside
				var z := zone(r.x, r.y)
				if z == "" or z == "diner":
					continue
				# only on a straight stretch of wall, with nothing tall in front
				var along := Vector2i(inside.y, inside.x)
				if not (wallish(x + along.x, y + along.y) and wallish(x - along.x, y - along.y)):
					continue
				var front_kind: String = furn.get(r, "")
				var c := code(r.x, r.y)
				if c in [MapGen.SHELF, MapGen.BOOKSHELF, MapGen.BOARD, MapGen.TERMINAL, MapGen.HEALER, MapGen.FIREPLACE, MapGen.COUNTER,
						MapGen.STAIRS_UP, MapGen.STAIRS_DOWN] \
						or front_kind in ["fridge", "wardrobe", "pantry", "storage", "bookshelf", "shelf", "coat_stand", "bunk", "mirror"]:
					continue
				# never two things side by side, nor over a window's curtains
				if hung.has(Vector2i(x, y) + along) or hung.has(Vector2i(x, y) - along) or _by_window.has(Vector2i(x, y)):
					continue
				var before := parent.get_child_count() + (rows[y] as Node3D).get_child_count() if rows.has(y) else parent.get_child_count()
				var roll := rng.randf()
				if map.get("room", {}).get("barn", false):
					# a kennel barn: lanterns along the walls, no pictures
					if (x + y) % 3 == 0:
						_lantern(x, y, inside)
						hung[Vector2i(x, y)] = true
					continue
				match z:
					"bathroom":
						if front_kind == "basin":
							_hang("mirror", x, y, inside, 1.15, 0.0)
						elif roll < 0.25:
							_hang("wall_shelf", x, y, inside, 1.5, 0.0)
					"kitchen":
						if front_kind in ["counter", "kitchen_sink"] and roll < 0.45:
							_hang("wall_shelf_2", x, y, inside, 1.25, 0.0)
						elif front_kind == "" and roll < 0.2 and not _clock_hung:
							_clock_hung = _mark_clock(_hang("clock", x, y, inside, 1.75, 0.0))
					"back", "stone":
						if roll < 0.08:
							_hang("breaker_box", x, y, inside, 1.3, 0.0)
					_:
						if roll < 0.22:
							_hang(["painting_1", "painting_2", "painting_3", "painting_4", "painting_5"][rng.randi_range(0, 4)], x, y, inside, 1.35, 0.0)
						elif roll < 0.3 and not _clock_hung:
							_clock_hung = _mark_clock(_hang("clock", x, y, inside, 1.8, 0.0))
						elif roll < 0.38:
							_hang("wall_light", x, y, inside, 1.6, 0.0)
				var after := parent.get_child_count() + (rows[y] as Node3D).get_child_count() if rows.has(y) else parent.get_child_count()
				if after > before:
					hung[Vector2i(x, y)] = true


## A doormat inside the front door.
func _mats_at_doors() -> void:
	var done := {}
	for y in h:
		for x in w:
			if code(x, y) != MapGen.MAT or done.has(Vector2i(x, y)):
				continue
			var n := 1
			while code(x + n, y) == MapGen.MAT:
				done[Vector2i(x + n, y)] = true
				n += 1
			var mi := MeshInstance3D.new()
			mi.mesh = piece("doormat")
			if mi.mesh != null:
				var bb := mi.mesh.get_aabb()
				mi.scale = Vector3(minf(1.6, n * 0.8) / bb.size.x, 1.0, 0.55 / bb.size.z)
				mi.position = Vector3(x + n / 2.0, 0.012, y - 0.2)
				parent.add_child(mi)
	# a front door in a side wall: its mat lies on the floor just inside, along the wall
	for t: Vector2i in map.get("front_doors", []):
		var mi2 := MeshInstance3D.new()
		mi2.mesh = piece("doormat")
		if mi2.mesh == null:
			continue
		var into := Vector2i(0, 1)
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]:
			if not wallish(t.x + d.x, t.y + d.y) and code(t.x + d.x, t.y + d.y) != MapGen.IVOID:
				into = d
				break
		var bb2 := mi2.mesh.get_aabb()
		mi2.scale = Vector3(0.8 / bb2.size.x, 1.0, 0.55 / bb2.size.z)
		mi2.rotation.y = atan2(float(into.x), float(into.y))
		mi2.position = Vector3(t.x + 0.5, 0.012, t.y + 0.5) + Vector3(into.x, 0, into.y) * 0.62
		parent.add_child(mi2)


## A wall light hung on wall tile (x, y), facing `inside`, `up` high and `side` along: it gets a light in _lights.
func _add_fixture(x: int, y: int, inside: Vector2i, up: float, side: float) -> void:
	var yaw := atan2(float(inside.x), float(inside.y))
	_fixtures.append({"at": Vector3(x + 0.5, up, y + 0.5) + Vector3(inside.x, 0, inside.y) * (T / 2.0 + 0.28)
		+ Basis(Vector3.UP, yaw) * Vector3(side, 0, 0), "in": Vector3(inside.x, 0, inside.y)})


func _lights() -> void:
	var seen := {}
	var regions := []
	for y in h:
		for x in w:
			var p := Vector2i(x, y)
			if seen.has(p) or wallish(x, y) or code(x, y) == MapGen.IVOID:
				continue
			var z := zone(x, y)
			var tiles := []
			var stack := [p]
			seen[p] = true
			while not stack.is_empty():
				var q: Vector2i = stack.pop_back()
				tiles.append(q)
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var r: Vector2i = q + d
					if r.x >= 0 and r.y >= 0 and r.x < w and r.y < h and not seen.has(r) and not wallish(r.x, r.y) and zone(r.x, r.y) == z:
						seen[r] = true
						stack.append(r)
			var lo := Vector2(INF, INF)
			var hi := Vector2(-INF, -INF)
			for q in tiles:
				lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
				hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
			var size := hi - lo + Vector2.ONE
			regions.append({"zone": z, "tiles": tiles, "lo": lo, "hi": hi})
			# big rooms get a light every few tiles
			var nx := maxi(1, int(round(size.x / 6.0)))
			var nz := maxi(1, int(round(size.y / 6.0)))
			for i in nx:
				for j in nz:
					var l := OmniLight3D.new()
					l.light_color = Color(ZONES.get(z, ZONES["shop"])["light"]) if not ancient else Color("#ffc890")
					# (a temple is dark: its torches light it, over a faint fill)
					l.light_energy = FILL_ENERGY if not temple else 0.18
					if parlour:
						# (a parlour is dim and violet, its curtains drawn: its candles light it)
						l.light_color = Color("#9a7ac8")
						l.light_energy = PARLOUR_FILL
					l.omni_range = maxf(size.x / nx, size.y / nz) * 0.9 + 2.0
					l.position = Vector3(lo.x + size.x * (i + 0.5) / nx, 2.4, lo.y + size.y * (j + 0.5) / nz)
					parent.add_child(l)
					lights.append(l)
	if temple or ancient or map.get("room", {}).get("barn", false):
		return
	if parlour:
		for c in _candle_glow:
			if _omni_count() >= MAX_OMNI:
				break
			var l := OmniLight3D.new()
			l.light_color = CANDLE_LIGHT
			l.light_energy = CANDLE_ENERGY
			l.omni_range = CANDLE_RANGE
			l.position = c
			parent.add_child(l)
			lights.append(l)
		return
	_daylight_lights()
	for reg in regions:
		_light_dark_corners(reg)
	for f in _fixtures:
		if _omni_count() >= MAX_OMNI:
			break
		var l := OmniLight3D.new()
		l.light_color = FIXTURE_LIGHT
		l.light_energy = FIXTURE_ENERGY
		l.omni_range = FIXTURE_RANGE
		l.position = f["at"]
		parent.add_child(l)
		lights.append(l)


func _omni_count() -> int:
	return lights.filter(func(l): return l is OmniLight3D).size()


## Daylight through the windows: a soft spot light just inside each one, tilted down into the room. Back-wall windows
## (the ones the camera looks at) come first when there are more than MAX_DAYLIGHT.
func _daylight_lights() -> void:
	var order := _daylight.duplicate()
	order.sort_custom(func(a, b): return int(a["in"].z > 0.5) > int(b["in"].z > 0.5))
	for i in mini(order.size(), MAX_DAYLIGHT):
		var d: Dictionary = order[i]
		var into: Vector3 = d["in"]
		if _spills_on_stairs(d, order):
			continue
		var l := SpotLight3D.new()
		l.light_color = DAYLIGHT
		l.light_energy = DAYLIGHT_ENERGY
		l.spot_range = DAYLIGHT_RANGE
		l.spot_angle = 75.0
		l.spot_attenuation = 1.6
		l.spot_angle_attenuation = 0.5
		# (a soft wash, not a bright patch: little shine off the floor)
		l.light_specular = 0.15
		# (out from the glass, up under the ceiling: nothing beside the window — its frame, curtains — sits close enough to
		# catch a hot spot)
		l.position = Vector3(d["at"].x, 2.55, d["at"].z) + into * 0.75
		# a spot light shines down its -Z: into the room and down
		l.basis = Basis.looking_at((into + Vector3.DOWN * 1.1).normalized(), Vector3.UP)
		parent.add_child(l)
		lights.append(l)


## A side window just in front of a flight of stairs would wash the back wall behind it, a bright patch under the top
## steps with no lamp to explain it. It goes unlit when the next window along is there to light the same floor.
func _spills_on_stairs(d: Dictionary, all: Array) -> bool:
	var at: Vector3 = d["at"]
	var into: Vector3 = d["in"]
	if into.x == 0.0:
		return false
	var q: Vector3 = at + into * 0.5
	if code(floori(q.x), floori(q.z) - 1) != MapGen.STAIRS_UP:
		return false
	return all.any(func(o): return o["in"] == into and o["at"].is_equal_approx(at + Vector3(0, 0, 1)))


## Where part of a room's floor is still far from every light, hang a wall light on the nearest free back or side
## wall (never on the front half of a side wall, by the camera), at most two per room.
func _light_dark_corners(reg: Dictionary) -> void:
	if (reg["tiles"] as Array).size() < 6 or String(reg["zone"]) in ["bathroom", "diner", "back", "stone"]:
		return
	var lo: Vector2 = reg["lo"]
	var hi: Vector2 = reg["hi"]
	var front := lo.y + (hi.y - lo.y) * 0.5
	var furn: Dictionary = map.get("furniture", {})
	for _n in 2:
		# (the fixtures' own lights come after this, so count them as already lit)
		if _omni_count() + _fixtures.size() >= MAX_OMNI:
			return
		var src := []
		for l in lights:
			if l is OmniLight3D:
				src.append([Vector2(l.position.x, l.position.z), (l as OmniLight3D).omni_range * 0.5])
			elif l is SpotLight3D:
				var g: Vector3 = l.position - l.basis.z * 1.8
				src.append([Vector2(g.x, g.z), 2.2])
		for f in _fixtures:
			src.append([Vector2(f["at"].x, f["at"].z), FIXTURE_RANGE * 0.6])
		var worst := Vector2i(-1, -1)
		var worst_d := DARK_REACH
		for q: Vector2i in reg["tiles"]:
			var c := Vector2(q.x + 0.5, q.y + 0.5)
			var d := INF
			for s2 in src:
				d = minf(d, c.distance_to(s2[0]) - float(s2[1]) + DARK_REACH)
			if d > worst_d:
				worst_d = d
				worst = q
		if worst.x < 0:
			return
		# the nearest free wall facing into this room: the back wall, or a side wall's back half
		var best := {}
		var best_d := 4.0
		for q: Vector2i in reg["tiles"]:
			for inside in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)]:
				var wt: Vector2i = q - inside
				if code(wt.x, wt.y) != MapGen.IWALL or (inside.y == 0 and q.y > front):
					continue
				var along := Vector2i(inside.y, inside.x)
				if not (wallish(wt.x + along.x, wt.y + along.y) and wallish(wt.x - along.x, wt.y - along.y)):
					continue
				if _wall_used.has(wt) or _wall_used.has(wt + along) or _wall_used.has(wt - along) \
						or _by_window.has(wt) or _cubbies.has(wt) or _boxed.has(wt):
					continue
				if code(q.x, q.y) in [MapGen.SHELF, MapGen.BOOKSHELF, MapGen.BOARD, MapGen.TERMINAL, MapGen.HEALER,
						MapGen.FIREPLACE, MapGen.COUNTER, MapGen.STAIRS_UP, MapGen.STAIRS_DOWN] \
						or String(furn.get(q, "")) in ["fridge", "wardrobe", "pantry", "storage", "bookshelf", "shelf", "bunk", "dresser"]:
					continue
				var d := Vector2(q.x, q.y).distance_to(Vector2(worst.x, worst.y))
				if d < best_d:
					best_d = d
					best = {"wall": wt, "inside": inside}
		if best.is_empty():
			return
		var wt2: Vector2i = best["wall"]
		var before := _fixtures.size()
		if home:
			_hang_decor("wall_sconce", wt2.x, wt2.y, best["inside"], 1.7, 0.0)
		else:
			_hang("wall_light", wt2.x, wt2.y, best["inside"], 1.75, 0.0)
		if _fixtures.size() == before:
			return


## The room's colour scheme: the template's own ("scheme"), else one of the schemes made for its kind of room,
## picked from the building's seed.
func _pick_scheme() -> String:
	var own := String(map.get("room", {}).get("scheme", ""))
	if own != "":
		return own
	var kind := default_zone if default_zone in ["living", "bedroom", "kitchen", "bathroom", "hall"] else "living"
	var opts := []
	var all := HomeDecor.schemes()
	for k in all:
		if kind in all[k]["rooms"]:
			opts.append(k)
	opts.sort()
	return opts[posmod(pick_seed, opts.size())] if not opts.is_empty() else HomeDecor.DEFAULT_SCHEME


func _sch(what: String) -> Color:
	return Color(HomeDecor.scheme(scheme)[what])


## A home's painted wall: the scheme's paint (keeping the room's stripe where it has wallpaper).
func _home_wall(tex: String) -> Material:
	var base := Color(WALL_COLOURS.get(tex, "#eee7d9"))
	var want := _sch("wall")
	return wall_surface(tex, Color(want.r / base.r, want.g / base.g, want.b / base.b))


## The kit's materials on a piece from assets/interiors/home/ (others are left as they are).
func _decor_mats(mi: MeshInstance3D) -> void:
	if mi.mesh == null or not "/home/" in mi.mesh.resource_path:
		return
	var name := mi.mesh.resource_path.get_file().get_basename()
	var made := HomeDecor.make(name, scheme, _next_print() if mi.mesh.get_surface_count() > 1 else "", _colourway())
	if made == null:
		return
	for i in mi.mesh.get_surface_count():
		mi.set_surface_override_material(i, made.get_surface_override_material(i))
	made.free()


## Prints never repeat in a room; only the player's bedroom shows the rocket (over the bed).
func _next_print() -> String:
	var avoid: Array = _prints_used.duplicate()
	avoid.append(HomeDecor.ROCKET)
	var got := HomeDecor.pick_prints(pick_seed + _prints_used.size() * 7919, 1, avoid)
	if got.is_empty():
		# (a room with more frames than there are prints starts again, in a new order)
		_prints_used.clear()
		got = HomeDecor.pick_prints(pick_seed + 104729, 1, [HomeDecor.ROCKET])
		if got.is_empty():
			return ""
	_prints_used.append(got[0])
	return got[0]


## Roughly one home in four (and the player's own room) shows its prints in the bold jewel colourway.
func _colourway() -> String:
	return "jewel_pop" if posmod(pick_seed, 4) == 0 or String(map.get("room_key", "")) == "home_bed" else scheme


## A decor piece hung on the room face of wall tile (x, y) facing `inside`, its origin `up` high and `side` along.
func _hang_decor(name: String, x: int, y: int, inside: Vector2i, up: float, side: float, print_id := "", sc := 1.0) -> MeshInstance3D:
	var mi := HomeDecor.make(name, scheme, print_id if print_id != "" else (_next_print() if HomeDecor.crop_of(name) != "" else ""), _colourway())
	if mi == null:
		return null
	var yaw := atan2(float(inside.x), float(inside.y))
	mi.position = Vector3(x + 0.5, up, y + 0.5) + Vector3(inside.x, 0, inside.y) * (T / 2.0 + 0.004) \
		+ Basis(Vector3.UP, yaw) * Vector3(side, 0, 0)
	mi.rotation.y = yaw
	mi.scale = Vector3.ONE * sc
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if name == "wall_sconce":
		_add_fixture(x, y, inside, up, side)
	_attach(x, y, mi)
	return mi


## A small thing (a decor piece or a pack piece) standing at `at`, turned `yaw`.
func _stand(name: String, at: Vector3, yaw: float, sc := 1.0) -> MeshInstance3D:
	var mesh := piece(name)
	if mesh == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	mi.rotation.y = yaw
	mi.scale = Vector3.ONE * sc
	_decor_mats(mi)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
