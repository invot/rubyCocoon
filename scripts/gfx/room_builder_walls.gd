extends "res://scripts/gfx/room_builder_base.gd"

const Batwings = preload("res://scripts/gfx/batwing_doors.gd")
## Part of room_builder.gd: the walls and the finishes some rooms have of their own.

const LEAF_WIDTH := 0.82


# ---------------------------------------------------------------- walls
func _row(y: int) -> Mesher:
	if not _row_meshers.has(y):
		_row_meshers[y] = Mesher.new()
		var n := Node3D.new()
		n.name = "WallRow%d" % y
		parent.add_child(n)
		rows[y] = n
	return _row_meshers[y]


func _walls() -> void:
	_blackw.clear()
	_falsew.clear()
	var theater: Vector2i = map["room"].get("theater_door", Vector2i(-1, -1))
	for e in map.get("room", {}).get("black_walls", []):
		_blackw[Vector2i(int(e[0]), int(e[1]))] = true
	for e in map.get("room", {}).get("false_walls", []):
		_falsew[Vector2i(int(e[0]), int(e[1]))] = true
	for y in h:
		for x in w:
			if _blackw.has(Vector2i(x, y)) or _falsew.has(Vector2i(x, y)):
				continue
			if y == 0 and x > 0 and x < w - 1 and map["room"].get("mirror_wall", false):
				continue
			var c := code(x, y)
			if not c in WALLISH:
				continue
			var dungeon: bool = map.get("room", {}).get("dungeon_walls", false)
			if y == h - 1:
				# no front wall: only the walls running back from it come on, to the floor's front edge
				if wallish(x, y - 1) and not c in DIAGS:
					if dungeon:
						_dungeon_wall(x, y, _foot(x, y), float(map.get("room", {}).get("wall_height", H)), true, false, true, false)
					else:
						_bars(x, y, _foot(x, y), float(map.get("room", {}).get("wall_height", H)), false, true, false, false, true, false)
				continue
			var top := float(map.get("room", {}).get("wall_height", H))
			var e := wallish(x + 1, y)
			var wv := wallish(x - 1, y)
			var n := wallish(x, y - 1)
			var s := wallish(x, y + 1)
			var horiz := e or wv or (not n and not s)
			var vert := n or s
			if c in DIAGS:
				# corner to corner across the tile, each face finished like the room it faces
				var sides := _diag_sides(x, y)
				var p0 := Vector2(x, y + 1) if c == MapGen.IDIAG_A else Vector2(x, y)
				var p1 := Vector2(x + 1, y) if c == MapGen.IDIAG_A else Vector2(x + 1, y + 1)
				_slant(y, p0, p1, _foot(x, y), top, sides[0][1], sides[1][1], c)
				continue
			if c == MapGen.IWALL:
				# a diagonal wall next door, corner to corner: carry it on to this tile's centre
				for q in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
					var dx: int = x + q.x
					var dy: int = y + q.y
					if code(dx, dy) in DIAGS and _diag_joins(dx, dy, x, y):
						var sides2 := _diag_sides(dx, dy)
						var ctr := Vector2(x + 0.5, y + 0.5)
						_slant(y, ctr, ctr + Vector2(q.x, q.y) * 0.5, _foot(x, y), top, sides2[0][1], sides2[1][1], code(dx, dy))
			match c:
				MapGen.IWALL:
					if dungeon:
						_dungeon_wall(x, y, _foot(x, y), top, n, e, s, wv)
					elif _cubbies.has(Vector2i(x, y)):
						_cubby_wall(x, y)
					elif x == theater.x and absi(y - theater.y) == 1:
						# Stop the side wall at the outer jamb below the lintel. Both flanks stay solid map tiles.
						_bars(x, y, _foot(x, y), DOOR_H, false, true, false, false, y < theater.y, y > theater.y)
						_bars(x, y, DOOR_H, top, horiz, vert, e, wv, n, s)
					else:
						_bars(x, y, _foot(x, y), top, horiz, vert, e, wv, n, s)
				MapGen.IWINDOW:
					if map.get("balcony_doors", {}).has(Vector2i(x, y)):
						var sill := Elev.surface(map, Vector2i(x, y))
						if sill > _foot(x, y):
							# (its dark top cut sinks under the floor carried through the doorway, so no seam shows)
							_bars(x, y, _foot(x, y), sill, horiz, vert, e, wv, n, s, 0.03)
						_bars(x, y, sill + BALCONY_H, top, horiz, vert, e, wv, n, s)
						_balcony_door(x, y, horiz)
					elif top < H:
						_bars(x, y, 0.0, top, horiz, vert, e, wv, n, s)
					elif map.get("room", {}).get("full_height_windows", false) and not scaraba_textiles:
						_window(x, y, horiz)
					else:
						# (its dark cut sits under the sill, which caps it, rather than flickering in the sill's top)
						_bars(x, y, _foot(x, y), SILL + Elev.surface(map, Vector2i(x, y)), horiz, vert, e, wv, n, s, 0.06)
						var head := SCARABA_WIN_TOP if scaraba_textiles else WIN_TOP
						_bars(x, y, head + Elev.surface(map, Vector2i(x, y)), top, horiz, vert, e, wv, n, s)
						_window(x, y, horiz)
				MapGen.IDOOR, MapGen.LOCKED:
					if top > DOOR_H and dungeon:
						# (only the run of the wall over the door, not its corners)
						_dungeon_wall(x, y, DOOR_H + Elev.surface(map, Vector2i(x, y)), top, vert, horiz, vert, horiz)
					elif top > DOOR_H:
						_bars(x, y, DOOR_H + Elev.surface(map, Vector2i(x, y)), top, horiz, vert, e, wv, n, s)
					_doorway(x, y, horiz, c == MapGen.LOCKED)
	_dungeon_caps()
	_black_walls()
	_wall_caps()


## Black walls ("black_walls": [[x, y], …]): wall tiles drawn in flat, unlit black instead of the room's finish, so
## the backs of whatever stands in front of them never show (a stage's backing, the box of a detail). Their tile stays
## a wall for walking and for the room's shape; only the finish changes.
func _black_walls() -> void:
	if _blackw.is_empty():
		return
	var top := float(map.get("room", {}).get("wall_height", H))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector2i in _blackw:
		if not code(p.x, p.y) in WALLISH:
			continue
		var y0 := _foot(p.x, p.y)
		var e := wallish(p.x + 1, p.y)
		var wv := wallish(p.x - 1, p.y)
		var n := wallish(p.x, p.y - 1)
		var s := wallish(p.x, p.y + 1)
		var horiz := e or wv or (not n and not s)
		var vert := n or s
		var cx := p.x + 0.5
		var cz := p.y + 0.5
		if horiz:
			for side in [-1.0, 1.0]:
				var zf: float = cz + side * T * 0.5
				_black_quad(st, Vector3(p.x, y0, zf), Vector3(p.x + 1, y0, zf), Vector3(p.x + 1, top, zf), Vector3(p.x, top, zf))
		if vert:
			for side in [-1.0, 1.0]:
				var xf: float = cx + side * T * 0.5
				_black_quad(st, Vector3(xf, y0, p.y), Vector3(xf, y0, p.y + 1), Vector3(xf, top, p.y + 1), Vector3(xf, top, p.y))
		_black_quad(st, Vector3(p.x, top, p.y), Vector3(p.x + 1, top, p.y), Vector3(p.x + 1, top, p.y + 1), Vector3(p.x, top, p.y + 1))
	_black_mesh(st)


## Black wall caps ("black_caps"): a black ceiling tile over every wall tile of the room, carried four tiles out
## behind the back and side walls, so from the camera the wall tops end in black rather than in the backdrop. The
## open front row is left uncapped. A cave's own black roof (well_cave.gd) is separate.
func _wall_caps() -> void:
	if not map.get("room", {}).get("black_caps", false):
		return
	var top := float(map.get("room", {}).get("wall_height", H)) + 0.02
	var span := 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in h:
		for x in w:
			if not wallish(x, y) or _falsew.has(Vector2i(x, y)) or y == h - 1:
				continue
			_black_quad(st, Vector3(x, top, y), Vector3(x + 1, top, y), Vector3(x + 1, top, y + 1), Vector3(x, top, y + 1))
			if y == 0:
				_black_quad(st, Vector3(x, top, -span), Vector3(x + 1, top, -span), Vector3(x + 1, top, y), Vector3(x, top, y))
			if x == 0:
				_black_quad(st, Vector3(-span, top, y), Vector3(x, top, y), Vector3(x, top, y + 1), Vector3(-span, top, y + 1))
			if x == w - 1:
				_black_quad(st, Vector3(x + 1, top, y), Vector3(x + 1 + span, top, y), Vector3(x + 1 + span, top, y + 1), Vector3(x + 1, top, y + 1))
	_black_mesh(st)


func _black_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, c, b, a, d, c]:
		st.add_vertex(v)


func _black_mesh(st: SurfaceTool) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#0d0a10")
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## A dungeon room's back corners ("dungeon_walls"): a black lid over each corner square of wall and the wall behind it,
## in the backdrop's colour, so the tops and backs of the walls round the corner never show.
func _dungeon_caps() -> void:
	if not map.get("room", {}).get("dungeon_walls", false):
		return
	if map.get("room", {}).get("black_caps", false):
		return
	# (the general black wall caps cover these corners whole)
	var top := float(map.get("room", {}).get("wall_height", H)) + 0.01
	var inset := 0.31
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			if code(x, y) != MapGen.IWALL or wallish(x, y + 1):
				continue
			var open_l := not wallish(x - 1, y)
			var open_r := not wallish(x + 1, y)
			if open_l == open_r:
				continue
			var out := 1 if open_l else -1
			for t in [Vector2i(0, 0), Vector2i(0, -1), Vector2i(out, 0), Vector2i(out, -1)]:
				var x0 := float(x + t.x)
				var x1 := x0 + 1.0
				var z0 := float(y + t.y)
				var z1 := z0 + 1.0
				if t == Vector2i.ZERO:
					# (on the room's sides only as far as the wall's face)
					z1 -= inset
					if open_l:
						x0 += inset
					else:
						x1 -= inset
				var c := [Vector3(x0, top, z0), Vector3(x1, top, z0), Vector3(x1, top, z1), Vector3(x0, top, z1)]
				for k in [0, 2, 1, 0, 3, 2]:
					st.add_vertex(c[k])
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#0d0a10")
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## A room of dungeon walls ("dungeon_walls": Dale's bedroom under the well): the KayKit Dungeon Pack's cut-stone wall
## piece for tile (x, y) between heights y0 and y1, by which sides it joins more wall on (n, e, s, w): a run, a corner,
## a T, a crossing or an end (tools/import/import_kaykit.gd DUNGEON_WALLS). The pack's pieces are 4 units to a tile and stand
## about its centre; the corner joins west and south, the T west, east and south, the end runs east.
func _dungeon_wall(x: int, y: int, y0: float, y1: float, n: bool, e: bool, s: bool, wv: bool) -> void:
	var count := int(n) + int(e) + int(s) + int(wv)
	var mesh: Mesh = preload("res://assets/interiors/kaykit_dungeon_wall.res")
	var turn := 0.0
	if count == 4:
		mesh = preload("res://assets/interiors/kaykit_dungeon_cross.res")
	elif count == 3:
		mesh = preload("res://assets/interiors/kaykit_dungeon_tee.res")
		turn = 0.0 if not n else (90.0 if not wv else (180.0 if not s else 270.0))
	elif count == 2 and n == s:
		turn = 0.0 if e else 90.0
	elif count == 2:
		mesh = preload("res://assets/interiors/kaykit_dungeon_corner.res")
		turn = 0.0 if wv and s else (90.0 if s and e else (180.0 if e and n else 270.0))
	elif count == 1:
		mesh = preload("res://assets/interiors/kaykit_dungeon_end.res")
		turn = 0.0 if e else (90.0 if n else (180.0 if wv else 270.0))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(turn)).scaled(Vector3(0.25, (y1 - y0) / 4.0, 0.25)), Vector3(x + 0.5, y0, y + 0.5))
	_row(y)
	(rows[y] as Node3D).add_child(mi)


## The wall in tile (x, y) between heights y0 and y1: a bar along each line of wall through it, each face finished
## like the room it faces, with a skirting board along the bottom and a dark cut along the top (`cut_drop` below it,
## where something else caps the wall, such as a window's sill, so the two never share a plane and flicker).
func _bars(x: int, y: int, y0: float, y1: float, horiz: bool, vert: bool, e: bool, wv: bool, n: bool, s: bool, cut_drop := 0.0) -> void:
	var yc := y1 - cut_drop
	var m := _row(y)
	var cx := x + 0.5
	var cz := y + 0.5
	var cut := surface("cut", Color("#3a302a"))
	if horiz:
		var xa := float(x) if wv else cx - T / 2.0
		var xb := float(x + 1) if e else cx + T / 2.0
		for side in [-1, 1]:
			var zf: float = cz + side * T / 2.0
			var nrm := Vector3(0, 0, float(side))
			var dir := Vector2i(0, int(side))
			for half in [[xa, cx, Vector2i(-1, 0)], [cx, xb, Vector2i(1, 0)]]:
				var za := zone_side(x, y, dir, half[2])
				_face(m, za, [Vector3(half[0], y0, zf), Vector3(half[1], y0, zf), Vector3(half[1], y1, zf), Vector3(half[0], y1, zf)], nrm, Vector3.RIGHT)
				if y0 < 0.01:
					_skirting(m, Vector3(half[0], y0, zf), Vector3(half[1], y0, zf), nrm)
		if not vert:
			if not wv:
				_face(m, zone_side(x, y, Vector2i(-1, 0), Vector2i(0, -1)), [Vector3(xa, y0, cz - T / 2.0), Vector3(xa, y0, cz + T / 2.0),
					Vector3(xa, y1, cz + T / 2.0), Vector3(xa, y1, cz - T / 2.0)], Vector3.LEFT, Vector3.BACK)
			if not e:
				_face(m, zone_side(x, y, Vector2i(1, 0), Vector2i(0, -1)), [Vector3(xb, y0, cz - T / 2.0), Vector3(xb, y0, cz + T / 2.0),
					Vector3(xb, y1, cz + T / 2.0), Vector3(xb, y1, cz - T / 2.0)], Vector3.RIGHT, Vector3.BACK)
		m.quad("cut", cut, [Vector3(xa, yc, cz - T / 2.0), Vector3(xb, yc, cz - T / 2.0), Vector3(xb, yc, cz + T / 2.0), Vector3(xa, yc, cz + T / 2.0)],
			Vector3.UP, Vector3.RIGHT, Vector3.BACK)
	if vert:
		var za0 := float(y) if n else cz - T / 2.0
		var zb0 := float(y + 1) if s else cz + T / 2.0
		for side in [-1, 1]:
			var xf: float = cx + side * T / 2.0
			var nrm := Vector3(float(side), 0, 0)
			var dir := Vector2i(int(side), 0)
			for half in [[za0, cz, Vector2i(0, -1)], [cz, zb0, Vector2i(0, 1)]]:
				var zz := zone_side(x, y, dir, half[2])
				_face(m, zz, [Vector3(xf, y0, half[0]), Vector3(xf, y0, half[1]), Vector3(xf, y1, half[1]), Vector3(xf, y1, half[0])], nrm, Vector3.BACK)
				if y0 < 0.01:
					_skirting(m, Vector3(xf, y0, half[0]), Vector3(xf, y0, half[1]), nrm)
		if not horiz:
			if not n:
				_face(m, zone_side(x, y, Vector2i(0, -1), Vector2i(-1, 0)), [Vector3(cx - T / 2.0, y0, za0), Vector3(cx + T / 2.0, y0, za0),
					Vector3(cx + T / 2.0, y1, za0), Vector3(cx - T / 2.0, y1, za0)], Vector3.FORWARD, Vector3.RIGHT)
			if not s:
				_face(m, zone_side(x, y, Vector2i(0, 1), Vector2i(-1, 0)), [Vector3(cx - T / 2.0, y0, zb0), Vector3(cx + T / 2.0, y0, zb0),
					Vector3(cx + T / 2.0, y1, zb0), Vector3(cx - T / 2.0, y1, zb0)], Vector3.BACK, Vector3.RIGHT)
		m.quad("cut", cut, [Vector3(cx - T / 2.0, yc, za0), Vector3(cx + T / 2.0, yc, za0), Vector3(cx + T / 2.0, yc, zb0), Vector3(cx - T / 2.0, yc, zb0)],
			Vector3.UP, Vector3.RIGHT, Vector3.BACK)


## A stretch of diagonal wall between floor points p0 and p1 (x, z), from y0 to y1, T thick: a face each side, the
## first finished like `z_a` (the side the tile's first half lies on, see _diag_sides), the second like `z_b`, with
## skirting, and the dark cut along the top. Each end runs on a little, into the wall it meets.
func _slant(row: int, p0: Vector2, p1: Vector2, y0: float, y1: float, z_a: String, z_b: String, c: int) -> void:
	var m := _row(row)
	var dir := (p1 - p0).normalized()
	var a := p0 - dir * T * 0.5
	var b := p1 + dir * T * 0.5
	# the normal towards the first half: up-left for "/", up-right for "\\"
	var n2 := Vector2(-1, -1).normalized() if c == MapGen.IDIAG_A else Vector2(1, -1).normalized()
	if z_a == "":
		z_a = z_b
	if z_b == "":
		z_b = z_a
	if z_a == "":
		z_a = default_zone
		z_b = default_zone
	for side in [[n2, z_a], [-n2, z_b]]:
		var nn: Vector2 = side[0]
		var off := nn * T * 0.5
		var pa := Vector3(a.x + off.x, y0, a.y + off.y)
		var pb := Vector3(b.x + off.x, y0, b.y + off.y)
		var nrm := Vector3(nn.x, 0, nn.y)
		var along := (pb - pa).normalized()
		_face(m, side[1], [pa, pb, pb + Vector3(0, y1 - y0, 0), pa + Vector3(0, y1 - y0, 0)], nrm, along)
		if y0 < 0.01:
			_skirting(m, pa, pb, nrm)
	var cut := surface("cut", Color("#3a302a"))
	var o := Vector2(-dir.y, dir.x) * T * 0.5
	m.quad("cut", cut, [Vector3(a.x + o.x, y1, a.y + o.y), Vector3(b.x + o.x, y1, b.y + o.y), Vector3(b.x - o.x, y1, b.y - o.y),
		Vector3(a.x - o.x, y1, a.y - o.y)], Vector3.UP, Vector3.RIGHT, Vector3.BACK)


func _face(m: Mesher, z: String, p: Array, nrm: Vector3, along: Vector3) -> void:
	# a little darker low down, as if the light came from the ceiling
	m.quad("wall_" + z, wall_mat(z), p, nrm, along, Vector3.DOWN, 0.92)


func _skirting(m: Mesher, a: Vector3, b: Vector3, nrm: Vector3) -> void:
	if ancient:
		_plinth(m, a, b, nrm)
		return
	var off := nrm * 0.015
	var mat := surface("skirting", trim)
	var along := (b - a).normalized()
	m.quad("skirting", mat, [a + off, b + off, b + off + Vector3(0, 0.11, 0), a + off + Vector3(0, 0.11, 0)], nrm, along, Vector3.DOWN)


## An ancient wall's foot and head along a face from a to b: a plinth of darker stone, stepped out from the wall,
## and a cornice under the top with a thin glowing inlay of the temple's colour.
func _plinth(m: Mesher, a: Vector3, b: Vector3, nrm: Vector3) -> void:
	var foot := surface("plinth", stone.darkened(0.22))
	var head := surface("cornice", stone.lightened(0.06))
	var along := (b - a).normalized()
	# (a wall reaching down below the floor keeps its cornice under the top)
	var drop := -a.y
	for band in [[0.0, 0.34, 0.07, foot], [0.38, 0.42, 0.035, foot], [H - 0.42 + drop, H - 0.3 + drop, 0.06, head], [H - 0.3 + drop, H - 0.22 + drop, 0.09, head]]:
		var off: Vector3 = nrm * float(band[2])
		var y0: float = band[0]
		var y1: float = band[1]
		var mat: Material = band[3]
		m.quad("plinth" if mat == foot else "cornice", mat, [a + off + Vector3(0, y0, 0), b + off + Vector3(0, y0, 0), b + off + Vector3(0, y1, 0),
			a + off + Vector3(0, y1, 0)], nrm, along, Vector3.DOWN)
		m.quad("plinth" if mat == foot else "cornice", mat, [a + Vector3(0, y1, 0), b + Vector3(0, y1, 0), b + off + Vector3(0, y1, 0),
			a + off + Vector3(0, y1, 0)], Vector3.UP, along, nrm)
		m.quad("plinth" if mat == foot else "cornice", mat, [a + Vector3(0, y0, 0), b + Vector3(0, y0, 0), b + off + Vector3(0, y0, 0),
			a + off + Vector3(0, y0, 0)], Vector3.DOWN, along, nrm)
	var inlay := surface("inlay", _inlay_colour())
	inlay.emission_enabled = true
	inlay.emission = _inlay_colour()
	inlay.emission_energy_multiplier = 0.6
	var io := nrm * 0.065
	m.quad("inlay", inlay, [a + io + Vector3(0, H - 0.38 + drop, 0), b + io + Vector3(0, H - 0.38 + drop, 0), b + io + Vector3(0, H - 0.35 + drop, 0),
		a + io + Vector3(0, H - 0.35 + drop, 0)], nrm, along, Vector3.DOWN)


## The glow of a temple's inlays: its guardian's colour (the template's rug colour), brightened.
func _inlay_colour() -> Color:
	return Color(str(map.get("room", {}).get("rug", "#5ac8ff"))).lightened(0.35)


func _pilasters() -> void:
	var col := surface("pilaster", stone.lightened(0.04))
	var cap := surface("pilaster_cap", stone.darkened(0.1))
	var bronze := surface("brass", Color("#b08840"))
	var flame := surface("flame", FLAME)
	flame.emission_enabled = true
	flame.emission = FLAME
	flame.emission_energy_multiplier = 2.4
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var torches := []
	# (a back wall with waterfalls down it has its pilasters behind the levers between them)
	var lever_posts := {}
	if not map.get("fall_spots", {}).is_empty() and map.get("lattices", {}).is_empty():
		for sw in map.get("switches", []):
			lever_posts[sw["pos"]] = true
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			# (none behind a flight of stairs or over a stairwell: the stone runs up there)
			if code(x, y) in WALLISH or code(x, y) in [MapGen.IVOID, MapGen.STAIRS_UP, MapGen.STAIRS_DOWN]:
				continue
			for d in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0)]:
				var wx: int = x + d.x
				var wy: int = y + d.y
				if code(wx, wy) != MapGen.IWALL:
					continue
				if _cubbies.has(Vector2i(wx, wy)):
					continue
				var along_i := Vector2i(1, 0) if d.y != 0 else Vector2i(0, 1)
				# spaced out from the middle of the wall, so each wall's run is symmetrical
				var span := w if d.y != 0 else h
				var off2 := absi(2 * (x if d.y != 0 else y) - (span - 1))
				var stands: bool = off2 % (2 * PILASTER_EVERY) == (span - 1) % 2 * PILASTER_EVERY
				if d.y != 0 and not lever_posts.is_empty():
					stands = lever_posts.has(Vector2i(x, y))
				if not stands:
					continue
				# none beside an opening or where a round pillar stands against the wall, here or at its mirror image across
				# the room (so they go in pairs)
				if not _pilaster_fits(wx, wy, along_i) or not _pilaster_fits(w - 1 - wx, wy, along_i):
					continue
				if code(x, y) == MapGen.PILLAR or code(w - 1 - x, y) == MapGen.PILLAR:
					continue
				var m := _row(wy)
				# the wall's face (walls stand T thick in the middle of their tile), the pilaster built out from it, standing
				# on the floor on a square base, its capital under the cornice
				var face := Vector3(x + 0.5, 0, y + 0.5) + Vector3(d.x, 0, d.y) * (1.0 - T / 2.0)
				var out := -Vector3(d.x, 0, d.y)
				var wide := Vector3(along_i.x, 0, along_i.y)
				var low := _foot(x, y)
				m.box("pilaster", col, face + out * 0.12 + Vector3(0, (H - 0.3 + low) / 2.0, 0), wide * 0.42 + out.abs() * 0.24 + Vector3(0, H - 0.3 - low, 0))
				m.box("pilaster_cap", cap, face + out * 0.15 + Vector3(0, H - 0.36, 0), wide * 0.56 + out.abs() * 0.3 + Vector3(0, 0.12, 0))
				m.box("pilaster_cap", cap, face + out * 0.15 + Vector3(0, low + 0.2, 0), wide * 0.54 + out.abs() * 0.3 + Vector3(0, 0.4, 0))
				# (every other one out from the middle, the same either side)
				if off2 / PILASTER_EVERY / 2 % 2 == 1:
					continue
				# in a temple, a torch on the pilaster's face
				if temple:
					torches.append([x, y, face + out * 0.24 + Vector3(0, 1.3, 0), out])
					continue
				# elsewhere (the Beast Centers), a bronze bowl on a bracket, a flame in it
				m.box("brass", bronze, face + out * 0.34 + Vector3(0, 1.62, 0), wide * 0.08 + out.abs() * 0.22 + Vector3(0, 0.05, 0))
				m.box("brass", bronze, face + out * 0.46 + Vector3(0, 1.7, 0), wide * 0.24 + out.abs() * 0.24 + Vector3(0, 0.1, 0))
				m.box("flame", flame, face + out * 0.46 + Vector3(0, 1.84, 0), wide * 0.14 + out.abs() * 0.14 + Vector3(0, 0.2, 0))
				m.box("flame", flame, face + out * 0.46 + Vector3(0, 1.98, 0), wide * 0.07 + out.abs() * 0.07 + Vector3(0, 0.12, 0))
	var lit := {}
	var n := torches.size()
	for i in mini(n, MAX_TORCH_LIGHTS):
		lit[int(floor((i + 0.5) * n / float(mini(n, MAX_TORCH_LIGHTS))))] = true
	for i in n:
		var t: Array = torches[i]
		_attach(t[0], t[1], TempleLights.wall_torch(t[2], t[3], lit.has(i)))


## Whether wall tile (wx, wy) can carry a pilaster: plain wall, with no doorway or window either side of it along the
## wall.
func _pilaster_fits(wx: int, wy: int, along_i: Vector2i) -> bool:
	if code(wx, wy) != MapGen.IWALL:
		return false
	# (the air mages' sign has its stretch of wall to itself)
	if map.get("room", {}).has("air_emblems") and [wx, wy] in map["room"]["air_emblems"]:
		return false
	for o in [-1, 1]:
		var q: Vector2i = Vector2i(wx, wy) + along_i * o
		if code(q.x, q.y) in [MapGen.IDOOR, MapGen.LOCKED, MapGen.IWINDOW]:
			return false
	return true


## An ancient room's doorway: a stone portal, massive jambs and a lintel with the temple's glowing inlay, and the dark
## passage beyond (out to the open air it's left empty). No door: you walk straight through.
func _portal(x: int, y: int, horiz: bool) -> void:
	var m := _row(y)
	var c := Vector3(x + 0.5, Elev.surface(map, Vector2i(x, y)), y + 0.5)
	var along := Vector3.RIGHT if horiz else Vector3.BACK
	var dark := surface("portal_jamb", stone.darkened(0.12))
	var lintel := surface("portal_lintel", stone.lightened(0.05))
	for side in [-1.0, 1.0]:
		m.box("portal_jamb", dark, c + along * side * 0.47 + Vector3(0, DOOR_H / 2.0, 0), _axes(along, 0.2, DOOR_H, T + 0.24, horiz))
		m.box("portal_jamb", dark, c + along * side * 0.47 + Vector3(0, 0.15, 0), _axes(along, 0.3, 0.3, T + 0.34, horiz))
	m.box("portal_lintel", lintel, c + Vector3(0, DOOR_H + 0.14, 0), _axes(along, 1.34, 0.28, T + 0.3, horiz))
	m.box("portal_lintel", lintel, c + Vector3(0, DOOR_H + 0.34, 0), _axes(along, 1.06, 0.12, T + 0.22, horiz))
	var inlay := surface("inlay", _inlay_colour())
	inlay.emission_enabled = true
	inlay.emission = _inlay_colour()
	inlay.emission_energy_multiplier = 0.9
	m.box("inlay", inlay, c + Vector3(0, DOOR_H + 0.14, 0), _axes(along, 0.5, 0.06, T + 0.32, horiz))
	var ex: Dictionary = map.get("exits", {}).get(Vector2i(x, y), {})
	if not ex.is_empty() and not String(ex["to"]).contains("#"):
		return
	var past := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = _axes(along, 0.74, DOOR_H, 0.04, horiz)
	past.mesh = bm
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.albedo_color = Color("#14100c")
	past.material_override = pm
	past.position = c + Vector3(0, DOOR_H / 2.0, 0)
	_attach(x, y, past)


## A great stone door in an aqua-blue frame, engraved with waves round a glowing gem. It sinks into the floor to open
## (door_leaves "lift", see open_door), and locked it just stays shut.
func _stone_door(x: int, y: int, horiz: bool) -> void:
	if map.get("stone_panels", {}).has(Vector2i(x, y)):
		_stone_panel(x, y, horiz)
		return
	var m := _row(y)
	var c := Vector3(x + 0.5, Elev.surface(map, Vector2i(x, y)), y + 0.5)
	var along := Vector3.RIGHT if horiz else Vector3.BACK
	var across := Vector3.BACK if horiz else Vector3.RIGHT
	var frame := surface("stone_door_frame", Color("#4fc4d6"))
	frame.emission_enabled = true
	frame.emission = Color("#4fc4d6")
	frame.emission_energy_multiplier = 0.45
	for side in [-1.0, 1.0]:
		m.box("stone_door_frame", frame, c + along * side * 0.5 + Vector3(0, DOOR_H / 2.0, 0), _axes(along, 0.16, DOOR_H, T + 0.3, horiz))
	m.box("stone_door_frame", frame, c + Vector3(0, DOOR_H + 0.08, 0), _axes(along, 1.16, 0.18, T + 0.3, horiz))
	var past := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = _axes(along, 0.84, DOOR_H, 0.04, horiz)
	past.mesh = bm
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.albedo_color = Color("#101820")
	past.material_override = pm
	past.position = c + Vector3(0, DOOR_H / 2.0, 0)
	past.visible = false
	_attach(x, y, past)
	var leaf := Node3D.new()
	leaf.position = c
	var lm := Mesher.new()
	var slab := surface("stone_door_slab", stone.darkened(0.08))
	var cut := surface("stone_door_cut", stone.darkened(0.42))
	var pale := surface("stone_door_pale", stone.lightened(0.1))
	lm.box("stone_door_slab", slab, Vector3(0, DOOR_H / 2.0, 0), _axes(along, 0.86, DOOR_H, T + 0.1, horiz))
	# engraved on both faces
	for face_side in [-1.0, 1.0]:
		var o: Vector3 = across * face_side * (T / 2.0 + 0.055)
		for r in [0.0, 1.0]:
			var inset: float = 0.08 + r * 0.1
			for s in [-1.0, 1.0]:
				lm.box("stone_door_cut", cut, o + along * s * (0.43 - inset) + Vector3(0, DOOR_H / 2.0, 0), _axes(along, 0.03, DOOR_H - inset * 2.0, 0.012, horiz))
				lm.box("stone_door_cut", cut, o + Vector3(0, DOOR_H / 2.0 + s * (DOOR_H / 2.0 - inset), 0), _axes(along, 0.86 - inset * 2.0, 0.03, 0.012, horiz))
		# rows of little waves
		for row in 4:
			var wy: float = 0.42 + row * 0.36
			if row == 2:
				continue
			for k in 4:
				var wx: float = -0.21 + k * 0.14
				lm.box("stone_door_pale", pale, o + along * wx + Vector3(0, wy, 0), _axes(along, 0.1, 0.03, 0.014, horiz))
				lm.box("stone_door_pale", pale, o + along * (wx + 0.05) + Vector3(0, wy + 0.05, 0), _axes(along, 0.05, 0.03, 0.014, horiz))
		var gem := surface("stone_door_gem", Color("#7fe8f4"))
		gem.emission_enabled = true
		gem.emission = Color("#7fe8f4")
		gem.emission_energy_multiplier = 1.4
		lm.box("stone_door_gem", gem, o + Vector3(0, 1.14, 0), _axes(along, 0.2, 0.2, 0.03, horiz))
	var mi := MeshInstance3D.new()
	mi.mesh = lm.mesh()
	leaf.add_child(mi)
	_attach(x, y, leaf)
	door_leaves[Vector2i(x, y)] = {"node": leaf, "yaw": 0.0, "past": past, "lift": -DOOR_H - 0.1, "base": c.y}


## A sealed stone panel ("stone_panels", the user's 2026-11-24 call): no frame standing out, just a slab of the wall's
## own stone flush in the wall, carved with waves, a thin glowing blue line round its edge, the wall's cornice carried
## on over it. It sinks into the floor to open, like a stone door.
func _stone_panel(x: int, y: int, horiz: bool) -> void:
	var m := _row(y)
	var c := Vector3(x + 0.5, Elev.surface(map, Vector2i(x, y)), y + 0.5)
	var along := Vector3.RIGHT if horiz else Vector3.BACK
	var into := _into_room_side(x, y, horiz)
	var nrm := Vector3(into.x, 0, into.y)
	# the cornice along the room's face, at the same height as on the wall either side (_plinth)
	var face := Vector3(c.x, 0, c.z) + nrm * (T / 2.0)
	var head := surface("cornice", stone.lightened(0.06))
	for band in [[H - 0.42, H - 0.3, 0.06], [H - 0.3, H - 0.22, 0.09]]:
		var b0: float = band[0]
		var b1: float = band[1]
		m.box("cornice", head, face + nrm * (float(band[2]) / 2.0) + Vector3(0, (b0 + b1) / 2.0, 0), _axes(along, 1.0, b1 - b0, float(band[2]), horiz))
	var inlay := surface("inlay", _inlay_colour())
	inlay.emission_enabled = true
	inlay.emission = _inlay_colour()
	inlay.emission_energy_multiplier = 0.6
	m.box("inlay", inlay, face + nrm * 0.0325 + Vector3(0, H - 0.365, 0), _axes(along, 1.0, 0.03, 0.065, horiz))
	var past := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = _axes(along, 0.96, DOOR_H, 0.04, horiz)
	past.mesh = bm
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.albedo_color = Color("#101820")
	past.material_override = pm
	past.position = c + Vector3(0, DOOR_H / 2.0, 0)
	past.visible = false
	_attach(x, y, past)
	var leaf := Node3D.new()
	leaf.position = c
	var lm := Mesher.new()
	var slab := surface("stone_panel_slab", stone.darkened(0.04))
	var line := surface("stone_panel_line", Color("#4fc4d6"))
	line.emission_enabled = true
	line.emission = Color("#4fc4d6")
	line.emission_energy_multiplier = 0.9
	var pale := surface("stone_door_pale", stone.lightened(0.1))
	# (a hair proud of the wall either side, so its face never fights theirs)
	lm.box("stone_panel_slab", slab, Vector3(0, DOOR_H / 2.0, 0), _axes(along, 0.98, DOOR_H, T + 0.01, horiz))
	var half_w := 0.4
	var lo := 0.08
	var hi := DOOR_H - 0.1
	for face_side in [-1.0, 1.0]:
		var o: Vector3 = nrm * face_side * (T / 2.0 + 0.01)
		# the blue line round its edge
		for s in [-1.0, 1.0]:
			lm.box("stone_panel_line", line, o + along * s * half_w + Vector3(0, (lo + hi) / 2.0, 0), _axes(along, 0.035, hi - lo + 0.035, 0.012, horiz))
		for yy in [lo, hi]:
			lm.box("stone_panel_line", line, o + Vector3(0, yy, 0), _axes(along, half_w * 2.0 + 0.035, 0.035, 0.012, horiz))
		# rows of little waves carved across it
		for row in 4:
			var wy: float = 0.46 + row * 0.34
			for k in 5:
				var wx: float = -0.28 + k * 0.14
				lm.box("stone_door_pale", pale, o + along * wx + Vector3(0, wy, 0), _axes(along, 0.1, 0.03, 0.012, horiz))
				lm.box("stone_door_pale", pale, o + along * (wx + 0.05) + Vector3(0, wy + 0.05, 0), _axes(along, 0.05, 0.03, 0.012, horiz))
	var mi := MeshInstance3D.new()
	mi.mesh = lm.mesh()
	leaf.add_child(mi)
	_attach(x, y, leaf)
	door_leaves[Vector2i(x, y)] = {"node": leaf, "yaw": 0.0, "past": past, "lift": -DOOR_H - 0.1, "base": c.y}


## An iron gate across the doorway at (x, y) ("barred_doors": [door symbols]), drawn while its exit is shut (the loader
## gives an exit "locked_by" only until its flag is set). open_door(tile) sinks it into the floor, for a story that opens
## it with the room already built.
func _iron_gate(x: int, y: int, horiz: bool) -> void:
	if not map.get("exits", {}).get(Vector2i(x, y), {}).has("locked_by"):
		return
	var along := Vector3.RIGHT if horiz else Vector3.BACK
	var inside := _into_room_side(x, y, horiz)
	var iron := surface("gate_iron", Color("#565a66"))
	var band := surface("gate_band", Color("#8a6a38"))
	var lm := Mesher.new()
	var face := Vector3(inside.x, 0, inside.y) * (T / 2.0 + 0.06)
	for i in 6:
		lm.box("gate_iron", iron, face + along * (-0.34 + 0.136 * float(i)) + Vector3(0, DOOR_H / 2.0, 0),
			_axes(along, 0.055, DOOR_H, 0.055, horiz))
	for up in [0.28, DOOR_H * 0.55, DOOR_H - 0.16]:
		lm.box("gate_band", band, face + Vector3(0, up, 0), _axes(along, 0.78, 0.08, 0.075, horiz))
	var mi := MeshInstance3D.new()
	mi.mesh = lm.mesh()
	var gate := Node3D.new()
	gate.name = "IronGate_%d_%d" % [x, y]
	gate.position = Vector3(x + 0.5, Elev.surface(map, Vector2i(x, y)), y + 0.5)
	gate.add_child(mi)
	_attach(x, y, gate)
	door_leaves[Vector2i(x, y)] = {"node": gate, "yaw": 0.0, "lift": -DOOR_H - 0.1, "base": gate.position.y}


## The air mages' sign on the back walls a room lists ("air_emblems": [[x, y], ...]): the same two bronze rings and
## four studs as in the church above.
func _air_emblems() -> void:
	for at in map.get("room", {}).get("air_emblems", []):
		var x := int(at[0])
		var y := int(at[1])
		var emblem: Node3D = load("res://scripts/story/church_chapter.gd")._emblem_node()
		emblem.position = Vector3(x + 0.5, Elev.surface(map, Vector2i(x, y)) + 1.55, y + 0.5 + T / 2.0 + 0.06)
		_attach(x, y, emblem)


## A doorway: a wooden frame round the opening on both faces. An opening between parts of a room is just that; a door
## that leads out of the room (see map_loader.gd _interior) is painted blue, and a locked one red, so you can tell at a
## glance which doors open. The front door, out to the street, is glazed, with a bright window over it.
func _doorway(x: int, y: int, horiz: bool, locked: bool) -> void:
	if map.get("stone_doors", {}).has(Vector2i(x, y)):
		_stone_door(x, y, horiz)
		return
	var room: Dictionary = map.get("room", {})
	if room.has("barred_doors") and String(room["rows"][y])[x] in room["barred_doors"]:
		_portal(x, y, horiz)
		_iron_gate(x, y, horiz)
		return
	if (ancient or map.get("arch_doors", {}).has(Vector2i(x, y))) and not locked:
		_portal(x, y, horiz)
		return
	var m := _row(y)
	var cx := x + 0.5
	var cz := y + 0.5
	var fr := surface("frame", trim)
	var top := DOOR_H
	var along := Vector3.RIGHT if horiz else Vector3.BACK
	var across := Vector3.BACK if horiz else Vector3.RIGHT
	var c := Vector3(cx, Elev.surface(map, Vector2i(x, y)), cz)
	var theater: bool = room.get("theater_door") == Vector2i(x, y)
	var half := LEAF_WIDTH if theater else LEAF_WIDTH / 2.0
	for side in [-1.0, 1.0]:
		# the jambs (as deep as the wall, a little proud of it) and the head
		m.box("frame", fr, c + along * side * (half + 0.05) + Vector3.UP * top / 2.0, _axes(along, 0.09, top, T + 0.06, horiz))
	m.box("frame", fr, c + Vector3.UP * (top + 0.05), _axes(along, 2.0 * half + 0.18, 0.1, T + 0.06, horiz))
	if theater:
		ConcertHall.theater_trim(self, Vector2i(x, y), c, _into_room_side(x, y, horiz))
	if map.get("open_doors", {}).has(Vector2i(x, y)):
		# A short, closed recess gives the open hallway depth without exposing the void beyond the set.
		var inside := _into_room_side(x, y, horiz)
		var tunnel := surface("wall_plaster", Color("#75624e"))
		_recess(x, y, inside, c.y, c.y + DOOR_H, 0.41, 0.35, true, tunnel)
		return
	var ex: Dictionary = map.get("exits", {}).get(Vector2i(x, y), {})
	if not ex.is_empty() or locked:
		var front := not ex.is_empty() and not String(ex["to"]).contains("#")
		if locked:
			_door_leaf(m, c, horiz, DOOR_LOCKED, front)
		else:
			_hinged_leaf(x, y, horiz, front, theater)
		if front:
			_exit_banner(m, c + Vector3(0, top + 0.30, 0), horiz)
	# a staff door: a small brass plate on its leaf, STAFF ONLY, on a plain door's leaf as much as a locked one's
	if map.get("staff_doors", {}).has(Vector2i(x, y)):
		for side in [-1.0, 1.0]:
			var lab := Label3D.new()
			load("res://scripts/gfx/world_lettering.gd").apply(lab, "STAFF ONLY")
			lab.font_size = 14
			lab.pixel_size = 0.006
			lab.modulate = Color("#2a1a10")
			lab.outline_size = 0
			lab.position = c + Vector3(0, 1.45, 0) + across * side * 0.082
			lab.rotation.y = (0.0 if horiz else PI / 2.0) + (0.0 if side > 0.0 else PI)
			var plate := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.5, 0.14, 0.02)
			plate.mesh = pm
			plate.material_override = surface("brass", Color("#d8b050"))
			plate.position = c + Vector3(0, 1.45, 0) + across * side * 0.07
			plate.rotation.y = lab.rotation.y
			_attach(x, y, plate)
			_attach(x, y, lab)

	if mission and (ex.is_empty() or String(ex["to"]).contains("#")):
		_mission_door_arch(x, y, horiz)

## A door, closed in its doorway: a painted leaf with two raised panels and a brass knob on each face. A front door
## has a pane of glass in its upper half instead of a panel.
func _door_leaf(m: Mesher, c: Vector3, horiz: bool, col: Color, glazed: bool, paired := false) -> void:
	var along := Vector3.RIGHT if horiz else Vector3.BACK
	var across := Vector3.BACK if horiz else Vector3.RIGHT
	var leaf := surface("door_paint", col)
	var panel := surface("door_paint", col.lightened(0.16))
	var brass := surface("brass", Color("#d8b050"))
	var key := "door_" + col.to_html(false)
	var hgt := DOOR_H - 0.03
	m.box(key, leaf, c + Vector3(0, hgt / 2.0, 0), _axes(along, LEAF_WIDTH, hgt, 0.07, horiz))
	for side in [-1.0, 1.0]:
		var face: Vector3 = across * side * 0.042
		m.box(key + "_panel", panel, c + face + Vector3(0, 0.52, 0), _axes(along, 0.56, 0.64, 0.02, horiz))
		if glazed and not scaraba_textiles:
			m.box("door_glass", _glass(), c + face + Vector3(0, 1.36, 0), _axes(along, 0.5, 0.62, 0.02, horiz))
			m.box("frame", surface("frame", trim), c + across * side * 0.06 + Vector3(0, 1.36, 0), _axes(along, 0.035, 0.62, 0.018, horiz))
		else:
			m.box(key + "_panel", panel, c + face + Vector3(0, 1.36, 0), _axes(along, 0.56, 0.68, 0.02, horiz))
		var knob: Vector3 = c + across * side * 0.06 + along * 0.29 + Vector3.UP * 0.98
		if paired:
			m.box("seam", surface("door_paint", col.darkened(0.40)), c + face + along * 0.398 + Vector3.UP * hgt / 2.0,
				_axes(along, 0.024, hgt, 0.016, horiz))
			m.box("brass", brass, knob - across * side * 0.014, _axes(along, 0.095, 0.30, 0.026, horiz))
		m.box("brass", brass, knob, Vector3(0.08, 0.08, 0.08))


## A door you can go through, in the doorway at (x, y): its leaf on a hinge of its own, on the jamb away from its knob,
## so it can swing open out of the room as you go through (open_door) and shut behind you as you come in (shut_door).
## Behind it, seen once it's open: a dim room, unless it's a front door, whose doorway is left empty.
func _hinged_leaf(x: int, y: int, horiz: bool, front: bool, paired := false) -> void:
	var c := Vector3(x + 0.5, Elev.surface(map, Vector2i(x, y)), y + 0.5)
	var along := Vector3.RIGHT if horiz else Vector3.BACK
	# which side is the room? (the door swings away from it)
	var inside := _into_room_side(x, y, horiz)
	var out := -Vector3(inside.x, 0, inside.y)
	var hinge := Node3D.new()
	var half := LEAF_WIDTH if paired else LEAF_WIDTH / 2.0
	hinge.position = c - along * half + out * 0.035
	# a door that waits on the story ("locked_by": the loader gives it only while its flag is unset) is red until then
	var shut_by := String(map.get("exits", {}).get(Vector2i(x, y), {}).get("locked_by", ""))
	if front and String(map.get("room_key", "")) == "saloon":
		_batwing_leaf(x, y, c, along, out)
		return
	var lm := Mesher.new()
	_door_leaf(lm, Vector3.ZERO, horiz, DOOR_OPENS if shut_by == "" else DOOR_LOCKED, front, paired)
	var leaf := MeshInstance3D.new()
	leaf.mesh = lm.mesh()
	leaf.position = along * (LEAF_WIDTH / 2.0) - out * 0.035
	hinge.add_child(leaf)
	if shut_by != "":
		var blue := Mesher.new()
		_door_leaf(blue, Vector3.ZERO, horiz, DOOR_OPENS, front)
		shut_leaves[Vector2i(x, y)] = {"leaf": leaf, "flag": shut_by, "open_mesh": blue.mesh()}
	_attach(x, y, hinge)
	# the way it turns: its free edge round towards the outside, not quite flat against the wall beyond
	var turn := 1.0 if (Basis(Vector3.UP, PI / 2.0) * along).dot(out) > 0.0 else -1.0
	var door := {"node": hinge, "yaw": turn * deg_to_rad(85.0)}
	if paired:
		# One exit, two outward swings. Turn the same panel around to put both knobs at the seam.
		var other := Node3D.new()
		other.position = c + along * half + out * 0.035
		var mate := MeshInstance3D.new()
		mate.mesh = leaf.mesh
		mate.position = -along * (LEAF_WIDTH / 2.0) - out * 0.035
		mate.rotation.y = PI
		other.add_child(mate)
		_attach(x, y, other)
		door["other"] = other
	door_leaves[Vector2i(x, y)] = door
	if front:
		return
	var past := MeshInstance3D.new()
	var setback := T / 2.0 + 0.02
	if paired:
		# Leave the whole swing visible through the wide opening, with darkness behind and on both sides.
		var recess := BoxMesh.new()
		recess.size = Vector3(2.0 * half + 0.16, DOOR_H + 0.02, LEAF_WIDTH)
		recess.flip_faces = true
		past.mesh = recess
		setback += LEAF_WIDTH / 2.0
	else:
		var q := QuadMesh.new()
		q.size = Vector2(1.2, DOOR_H + 0.2)
		past.mesh = q
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.albedo_color = Color("#3a2e24")
	past.material_override = pm
	past.position = c + out * setback + Vector3(0, DOOR_H / 2.0, 0)
	past.rotation.y = atan2(float(inside.x), float(inside.y))
	past.visible = false
	_attach(x, y, past)
	door["past"] = past


## The saloon's street door from inside: a pair of batwing doors (batwing_doors.gd) in the doorway, the sunny street
## showing over and under them.
func _batwing_leaf(x: int, y: int, c: Vector3, along: Vector3, out: Vector3) -> void:
	var hinges := []
	for way in [1.0, -1.0]:
		var hinge := Node3D.new()
		hinge.position = c - along * way * (LEAF_WIDTH / 2.0)
		# (a leaf is built along x: turned to lie along the wall)
		var leaf := MeshInstance3D.new()
		leaf.mesh = Batwings.leaf(LEAF_WIDTH / 2.0, way)
		leaf.rotation.y = atan2(-along.z, along.x)
		hinge.add_child(leaf)
		_attach(x, y, hinge)
		hinges.append(hinge)
	var day := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(LEAF_WIDTH, DOOR_H)
	day.mesh = q
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.albedo_color = Color("#f2d59a")
	day.material_override = pm
	day.position = c + out * (T / 2.0 + 0.02) + Vector3(0, DOOR_H / 2.0, 0)
	day.rotation.y = atan2(-out.x, -out.z)
	_attach(x, y, day)
	var turn := 1.0 if (Basis(Vector3.UP, PI / 2.0) * along).dot(out) > 0.0 else -1.0
	door_leaves[Vector2i(x, y)] = {"node": hinges[0], "other": hinges[1], "yaw": turn * Batwings.OPEN, "batwing": true}


## Paints blue each red door whose flag has since been set (`is_set`: GameState.flag), with the room still loaded.
func unlock_doors(is_set: Callable) -> void:
	for t: Vector2i in shut_leaves.keys():
		var d: Dictionary = shut_leaves[t]
		if is_set.call(d["flag"]):
			(d["leaf"] as MeshInstance3D).mesh = d["open_mesh"]
			shut_leaves.erase(t)


## Swings the door at tile `t` open over `secs` (see _hinged_leaf).
func open_door(t: Vector2i, secs := 0.35) -> void:
	var d: Dictionary = door_leaves.get(t, {})
	if d.is_empty():
		return
	if d.has("past"):
		(d["past"] as Node3D).visible = true
	var hinge: Node3D = d["node"]
	if d.has("batwing"):
		Batwings.swing(hinge, d["other"], float(d["yaw"]), maxf(secs, 0.5))
		return
	if d.has("lift"):
		hinge.create_tween().tween_property(hinge, "position:y", float(d["base"]) + float(d["lift"]), maxf(secs, 0.9)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		return
	var tw := hinge.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(hinge, "rotation:y", float(d["yaw"]), secs)
	if d.has("other"):
		tw.parallel().tween_property(d["other"], "rotation:y", -float(d["yaw"]), secs)


## The door at tile `t` (the one you've just come in by) standing open, swinging shut after `wait` over `secs`.
func shut_door(t: Vector2i, wait := 0.15, secs := 0.4) -> void:
	var d: Dictionary = door_leaves.get(t, {})
	if d.is_empty():
		return
	var hinge: Node3D = d["node"]
	var past: Node3D = d.get("past")
	if past != null:
		past.visible = true
	if d.has("batwing"):
		# (you came in from the street: they were pushed into the room)
		Batwings.swing(hinge, d["other"], -float(d["yaw"]), wait + 0.15, true)
		return
	var tw := hinge.create_tween()
	if d.has("lift"):
		hinge.position.y = float(d["base"]) + float(d["lift"])
		tw.tween_interval(wait)
		tw.tween_property(hinge, "position:y", float(d["base"]), secs + 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		hinge.rotation.y = float(d["yaw"])
		tw.tween_interval(wait)
		tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_property(hinge, "rotation:y", 0.0, secs)
		if d.has("other"):
			(d["other"] as Node3D).rotation.y = -hinge.rotation.y
			tw.parallel().tween_property(d["other"], "rotation:y", 0.0, secs)
	if past != null:
		tw.tween_callback(func() -> void: past.visible = false)


## Woven geometric exit markers: several yarn palettes, stepped diamonds and a clear downward triangle.
## Mesh details share the room's batches; no texture generation or extra shadow casters.
func _exit_banner(m: Mesher, c: Vector3, horiz: bool) -> void:
	var palettes := [[Color("#804737"), Color("#d9b377"), Color("#426b70")],
		[Color("#365f69"), Color("#e2c599"), Color("#a55b3e")],
		[Color("#665475"), Color("#dbc89a"), Color("#819477")]]
	var palette: Array = palettes[absi(hash(str(map.get("building", {}).get("seed", 0)) + str(c))) % palettes.size()]
	var along := Vector3.RIGHT if horiz else Vector3.BACK
	var across := Vector3.BACK if horiz else Vector3.RIGHT
	m.box("banner_rod", surface("frame", trim), c+Vector3.UP*0.19, _axes(along, 0.92, 0.035, T+0.08, horiz))
	m.box("exit_cloth_"+str(palette[0]), surface("exit_cloth", palette[0]), c, _axes(along, 0.80, 0.34, T+0.04, horiz))
	for side in [-1.0, 1.0]:
		var face: Vector3 = c + across*side*(T/2.0+0.023)
		var ink := surface("exit_yarn", palette[1])
		for h in [-0.13, 0.13]:
			m.box("exit_yarn_"+str(palette[1]), ink, face+Vector3.UP*h, _axes(along, 0.75, 0.025, 0.005, horiz))
		for dx in [-0.29, 0.29]:
			var centre: Vector3 = face+along*dx
			m.quad("exit_diamond_"+str(palette[2]), surface("exit_diamond", palette[2]), [centre-Vector3.UP*0.095, centre+along*0.07, centre+Vector3.UP*0.095, centre-along*0.07], across*side, along, Vector3.UP)
		m.tri("exit_arrow_"+str(palette[1]), ink, [face-along*0.105+Vector3.UP*0.07, face+along*0.105+Vector3.UP*0.07, face-Vector3.UP*0.095], across*side, along, Vector3.UP)
		for dx in [-0.34, -0.23, -0.12, 0.0, 0.12, 0.23, 0.34]:
			m.box("exit_fringe_"+str(palette[1]), ink, face+along*dx-Vector3.UP*0.185, _axes(along, 0.015, 0.035, 0.005, horiz))


## Pale blue glass, softly lit by the day outside without clipping to a white panel.
func _glass() -> StandardMaterial3D:
	var g := surface("door_glass", Color("#82b8cd"))
	if not g.emission_enabled:
		g.emission_enabled = true
		g.emission = Color("#91c7db")
		g.emission_energy_multiplier = 0.12
	return g


## A box's size given its length along `along`, height, and depth across.
func _axes(along: Vector3, length: float, height: float, depth: float, horiz: bool) -> Vector3:
	return Vector3(length, height, depth) if horiz else Vector3(depth, height, length)


## A window in the wall: recessed into it, with its casing, deep sill and (in living rooms and bedrooms) curtains
## beside it (_recessed_window).
func _window(x: int, y: int, horiz: bool) -> void:
	# which side is the room?
	var inside := Vector2i(0, 1) if horiz else Vector2i(1, 0)
	if zone(x + inside.x, y + inside.y) == "":
		inside = -inside
	_recessed_window(x, y, inside)


## An open doorway onto a balcony (map_loader.gd "!"), seen from the room: no leaf, a frame round the opening and
## curtains drawn back either side. Beyond it lies the window box planned behind it (the user's 2026-11-15
## direction: the hotel's arched doorways look out into its nature); only where no box fits does it get its own tiled
## balcony, iron railing and sea under the sky, closed in at the sides and above so nothing past the room shows. You
## can't walk out: the tile stays wall.
func _balcony_door(x: int, y: int, horiz: bool) -> void:
	var m := _row(y)
	var c := Vector3(x + 0.5, Elev.surface(map, Vector2i(x, y)), y + 0.5)
	var inside := Vector2i(0, 1) if horiz else Vector2i(1, 0)
	if zone(x + inside.x, y + inside.y) == "":
		inside = -inside
	var z := zone(x + inside.x, y + inside.y)
	var into := Vector3(inside.x, 0, inside.y)
	var along := Vector3.RIGHT if horiz else Vector3.BACK
	var yaw := atan2(float(inside.x), float(inside.y))
	var fr := surface("frame", trim)
	for side in [-1.0, 1.0]:
		m.box("frame", fr, c + along * side * 0.46 + Vector3(0, BALCONY_H / 2.0, 0), _axes(along, 0.09, BALCONY_H, T + 0.06, horiz))
	m.box("frame", fr, c + Vector3(0, BALCONY_H + 0.05, 0), _axes(along, 1.0, 0.1, T + 0.06, horiz))
	var iron := surface("iron", Color("#2d2622"))
	if _box_of.has(Vector2i(x, y)):
		_juliet_balcony(m, x, y, z, c, -into, along, horiz, iron)
	else:
		m.box("frame", fr, c + Vector3(0, 0.02, 0), _axes(along, 0.86, 0.04, T + 0.02, horiz))
		_balcony_beyond(x, y, horiz, c, into, along, yaw, z, iron)
	# wide curtains hanging straight either side of the opening from an iron rod with knob ends, on the room side, in
	# a colour that stands out from the wall (never the wall's own: the user's 2026-11-16 rule)
	var drape := surface("drape_" + _curtain_colour(z).to_html(false), _curtain_colour(z))
	var rod := c + into * (T / 2.0 + 0.1)
	var rod_y := BALCONY_H + 0.2
	m.box("iron", iron, rod + Vector3(0, rod_y, 0), _axes(along, 1.62, 0.06, 0.06, horiz))
	for side in [-1.0, 1.0]:
		m.box("iron", iron, rod + along * side * 0.83 + Vector3(0, rod_y, 0), Vector3.ONE * 0.11)
		# (inner edge just over the door frame, outer edge 0.28 past it)
		var at: Vector3 = rod + along * side * 0.64
		m.box("drape", drape, at + Vector3(0, (rod_y - 0.03) / 2.0, 0), _axes(along, 0.28, rod_y - 0.03, 0.06, horiz))
	if mission:
		_mission_balcony_arch(x, y, horiz, into, z)


func _juliet_balcony(m: Mesher, x: int, y: int, z: String, c: Vector3, out: Vector3, along: Vector3, horiz: bool, iron: Material) -> void:
	var stone := surface("balcony_stone", Color("#ebe1cf"))
	var face := c + out * (T / 2.0)
	var mid := face + out * (JULIET_DEEP / 2.0)
	var step := Vector2i(int(along.x), int(along.z))
	var balconies: Dictionary = map.get("balcony_doors", {})
	# (a doorway two tiles along has a balcony that meets this one; one tile along would overlap it, so each stops
	# at the middle between them)
	var lo := -0.5 if balconies.has(Vector2i(x, y) - step) else -JULIET_W / 2.0
	var hi := 0.5 if balconies.has(Vector2i(x, y) + step) else JULIET_W / 2.0
	var joined := {-1: lo > -JULIET_W / 2.0 or balconies.has(Vector2i(x, y) - step * 2),
		1: hi < JULIET_W / 2.0 or balconies.has(Vector2i(x, y) + step * 2)}
	var centre := (lo + hi) / 2.0
	var width := hi - lo
	m.box("balcony_stone", stone, mid + along * centre + Vector3(0, -0.09, 0), _axes(along, width, 0.16, JULIET_DEEP, horiz))
	for side in [-1.0, 1.0]:
		m.box("balcony_stone", stone, face + out * 0.17 + along * side * 0.5 + Vector3(0, -0.3, 0), _axes(along, 0.14, 0.26, 0.34, horiz))
	# the room's floor, from the wall's room face through the doorway to the balcony's edge (the floor's own texture,
	# mapped in world space like the room's, so it runs on unbroken)
	var inner := c - out * (T / 2.0)
	var a0 := inner + along * -0.5
	var a1 := inner + along * 0.5
	var b0 := face + along * lo
	var b1 := face + along * hi
	var lift := Vector3(0, 0.001, 0)
	var fm := floor_mat(z)
	floor_mesher.quad("floor_" + z, fm, [a0 + lift, a1 + lift, a1 + out * T + lift, a0 + out * T + lift], Vector3.UP, Vector3.RIGHT, Vector3.BACK)
	floor_mesher.quad("floor_" + z, fm, [b0 + lift, b1 + lift, b1 + out * JULIET_DEEP + lift, b0 + out * JULIET_DEEP + lift],
		Vector3.UP, Vector3.RIGHT, Vector3.BACK)
	# the railing, all wrought iron: a top rail and a bottom rail along the front, bars every 0.11
	var rail_h := 0.9
	var edge := face + out * (JULIET_DEEP - 0.04)
	m.box("iron", iron, edge + along * centre + Vector3(0, rail_h - 0.025, 0), _axes(along, width, 0.05, 0.06, horiz))
	m.box("iron", iron, edge + along * centre + Vector3(0, 0.1, 0), _axes(along, width, 0.035, 0.035, horiz))
	var bars := int(round(width / 0.11))
	for i in bars:
		var u := lo + (float(i) + 0.5) * width / float(bars)
		m.box("iron", iron, edge + along * u + Vector3(0, rail_h / 2.0, 0), _axes(along, 0.025, rail_h - 0.05, 0.025, horiz))
	for side in [-1, 1]:
		if joined[side]:
			continue
		var end := (hi if side > 0 else lo) - float(side) * 0.03
		m.box("iron", iron, edge + along * end + Vector3(0, rail_h / 2.0, 0), _axes(along, 0.05, rail_h, 0.05, horiz))
		var run: Vector3 = face + out * (JULIET_DEEP / 2.0) + along * end
		m.box("iron", iron, run + Vector3(0, rail_h - 0.025, 0), _axes(along, 0.06, 0.05, JULIET_DEEP, horiz))
		m.box("iron", iron, run + Vector3(0, 0.1, 0), _axes(along, 0.035, 0.035, JULIET_DEEP, horiz))
		for k in 3:
			m.box("iron", iron, face + out * (0.12 + 0.11 * float(k)) + along * end + Vector3(0, rail_h / 2.0, 0),
				_axes(along, 0.025, rail_h - 0.05, 0.025, horiz))


## Curtains in a colour that stands out from the room's wall: maroon against a light wall (the user's 2026-11-16
## choice), a warm cream against a dark one (never the wall's own colour, the user's 2026-11-16 rule).
func _curtain_colour(_z: String) -> Color:
	var wall := Color(str(map.get("room", {}).get("wall", "#fbf1e2")))
	return Color("#6e1f2b") if wall.get_luminance() > 0.5 else Color("#f3ead8")


## A balcony of its own beyond an open doorway that has no window box behind it.
func _balcony_beyond(x: int, y: int, horiz: bool, c: Vector3, into: Vector3, along: Vector3, yaw: float, z: String, iron: Material) -> void:
	var m := _row(y)
	# the balcony: its floor, its side walls and a ceiling, all in the room's wall finish but the tiles
	var out := -into
	var deep := 0.8
	var mid := c + out * (T / 2.0 + deep / 2.0)
	m.box("balcony_tile", surface("balcony_tile", Color("#d49a72")), mid + Vector3(0, 0.03, 0), _axes(along, 1.0, 0.06, deep, horiz))
	var wall := wall_mat(z)
	# (kept low, just over the doorway's head, so none of it shows above the back wall from the camera)
	var roof := BALCONY_H + 0.1
	for side in [-1.0, 1.0]:
		m.box("balcony_wall_" + z, wall, mid + along * side * 0.5 + Vector3(0, roof / 2.0, 0), _axes(along, 0.06, roof, deep, horiz))
	m.box("balcony_wall_" + z, wall, mid + Vector3(0, roof - 0.05, 0), _axes(along, 1.06, 0.1, deep, horiz))
	# an iron railing along its edge
	var rail := c + out * (T / 2.0 + deep - 0.12)
	m.box("iron", iron, rail + Vector3(0, 0.92, 0), _axes(along, 0.94, 0.05, 0.05, horiz))
	m.box("iron", iron, rail + Vector3(0, 0.12, 0), _axes(along, 0.94, 0.035, 0.035, horiz))
	for i in 9:
		m.box("iron", iron, rail + along * (-0.42 + 0.105 * float(i)) + Vector3(0, 0.5, 0), _axes(along, 0.025, 0.86, 0.025, horiz))
	# the sea and the sky beyond, glowing like a window's
	for part in [[0.0, 0.8, Color("#4fb3dc"), Color("#3a9cc8")], [0.8, BALCONY_H + 0.05, Color("#d4ecff"), Color("#bcdcff")]]:
		var view := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.94, float(part[1]) - float(part[0]))
		view.mesh = q
		var vm := StandardMaterial3D.new()
		vm.albedo_color = part[2]
		vm.emission_enabled = true
		vm.emission = part[3]
		vm.emission_energy_multiplier = 0.9
		view.material_override = vm
		view.position = c + out * (T / 2.0 + deep - 0.02) + Vector3(0, (float(part[0]) + float(part[1])) / 2.0, 0)
		view.rotation.y = yaw
		_attach(x, y, view)


## A box `length` long along `along` (x or z), `height` high and `depth` deep across it.
func _along_box(m: Mesher, key: String, mat: Material, c: Vector3, along: Vector3, length: float, height: float, depth: float) -> void:
	m.box(key, mat, c, Vector3(length, height, depth) if absf(along.x) > 0.5 else Vector3(depth, height, length))


## A flat band round a half circle on a wall face, from radius r0 to r1 round `c` (r0 0: a filled half disc).
func _arch_band(m: Mesher, key: String, mat: Material, c: Vector3, along: Vector3, nrm: Vector3, r0: float, r1: float) -> void:
	for i in 12:
		var a0 := PI * float(i) / 12.0
		var a1 := PI * float(i + 1) / 12.0
		var d0 := along * cos(a0) + Vector3.UP * sin(a0)
		var d1 := along * cos(a1) + Vector3.UP * sin(a1)
		if r0 <= 0.0:
			m.tri(key, mat, [c, c + d0 * r1, c + d1 * r1], nrm, along, Vector3.UP)
		else:
			m.quad(key, mat, [c + d0 * r0, c + d1 * r0, c + d1 * r1, c + d0 * r1], nrm, along, Vector3.UP)


## A round arch over a doorway on both faces of its wall: a dark carved band with a painted-tile tympanum inside it.
func _mission_door_arch(x: int, y: int, horiz: bool) -> void:
	var m := _row(y)
	var along := Vector3.RIGHT if horiz else Vector3.BACK
	var across := Vector3.BACK if horiz else Vector3.RIGHT
	var wood := surface("mission_wood", MISSION_WOOD)
	for side in [-1.0, 1.0]:
		var c: Vector3 = Vector3(x + 0.5, DOOR_H + 0.1, y + 0.5) + across * side * (T / 2.0 + 0.012)
		_arch_band(m, "azulejo", azulejo_material(), c, along, across * side, 0.0, 0.42)
		_arch_band(m, "mission_wood", wood, c + across * side * 0.006, along, across * side, 0.42, 0.52)


## The round head of a balcony's open doorway, on the room side: the wall filling the corners over the arch, and a
## dark carved band round it.
func _mission_balcony_arch(x: int, y: int, horiz: bool, into: Vector3, z: String) -> void:
	var m := _row(y)
	var along := Vector3.RIGHT if horiz else Vector3.BACK
	var r := 0.46
	var c := Vector3(x + 0.5, Elev.surface(map, Vector2i(x, y)) + BALCONY_H - r, y + 0.5) + into * (T / 2.0 + 0.04)
	var wall := wall_mat(z)
	for i in 12:
		var a0 := PI * float(i) / 12.0
		var a1 := PI * float(i + 1) / 12.0
		var p0 := c + (along * cos(a0) + Vector3.UP * sin(a0)) * r
		var p1 := c + (along * cos(a1) + Vector3.UP * sin(a1)) * r
		m.quad("arch_fill_" + z, wall, [p0, p1, Vector3(p1.x, c.y + r, p1.z), Vector3(p0.x, c.y + r, p0.z)], into, along, Vector3.UP)
	_arch_band(m, "mission_wood", surface("mission_wood", MISSION_WOOD), c + into * 0.006, along, into, r - 0.02, r + 0.06)


func _parlour_decor() -> void:
	var fl := T / 2.0 + 0.5
	# swags along the top of the back wall and both side walls, in turn plum, indigo, mustard and sage
	# (a side wall's swags stop short of its first doorway, clear of the sign over the door: the user's 2026-11-16 direction)
	var ends := []
	for wx in [0, w - 1]:
		var end := h - 1.0
		for y in range(1, h - 1):
			if not code(wx, y) in [MapGen.IWALL, MapGen.IWINDOW]:
				end = float(y) - 0.15
				break
		ends.append(end)
	var runs := [[Vector3(fl, 0, fl), Vector3(w - fl, 0, fl), Vector2i(0, 1)],
		[Vector3(fl, 0, fl), Vector3(fl, 0, ends[0]), Vector2i(1, 0)],
		[Vector3(w - fl, 0, fl), Vector3(w - fl, 0, ends[1]), Vector2i(-1, 0)]]
	var i := 0
	for run in runs:
		var a: Vector3 = run[0]
		var b: Vector3 = run[1]
		var inside: Vector2i = run[2]
		var n := maxi(1, int(round(a.distance_to(b) / 1.9)))
		var seg := a.distance_to(b) / n
		for k in n:
			var mid := a.lerp(b, (k + 0.5) / n) + Vector3(inside.x, 0, inside.y) * 0.03
			var mi := MeshInstance3D.new()
			mi.mesh = _swag_mesh(seg + 0.06, 0.2, 0.32)
			mi.material_override = HomeDecor.atlas_material(scheme, {"fabric": "#" + (PARLOUR_CLOTHS[i % PARLOUR_CLOTHS.size()] as Color).to_html(false)})
			mi.position = mid + Vector3.UP * (H - 0.04)
			mi.rotation.y = atan2(float(inside.x), float(inside.y))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var wt := Vector2i(int(floor(mid.x - inside.x * 0.5)), int(floor(mid.z - inside.y * 0.5)))
			if wallish(wt.x, wt.y):
				_attach(wt.x, wt.y, mi)
			else:
				parent.add_child(mi)
			i += 1
	# tapestries: behind the seer between the windows, either end of the back wall and the middle of each side wall
	var mid_x := w / 2
	_drape("tapestry", mid_x, 0, Vector2i(0, 1), 1.62, 0.0, PARLOUR_CLOTHS[1], 0.92)
	_drape("tapestry", 1, 0, Vector2i(0, 1), 1.58, 0.33, PARLOUR_CLOTHS[0], 1.0)
	_drape("tapestry", w - 2, 0, Vector2i(0, 1), 1.58, -0.33, PARLOUR_CLOTHS[3], 1.0)
	for side in [[0, Vector2i(1, 0)], [w - 1, Vector2i(-1, 0)]]:
		var wx: int = side[0]
		var into: Vector2i = side[1]
		var wy := 2
		_drape("tapestry", wx, wy + 1, into, 1.55, 0.0, PARLOUR_CLOTHS[2] if wx == 0 else PARLOUR_CLOTHS[0], 1.1)
		_candle_sconce(wx, wy, into)
	# framed prints in purple and green (the user's 2026-11-16 direction) in brass-coloured frames, on the side walls
	var ids := HomeDecor.pick_prints(pick_seed, 3, [HomeDecor.ROCKET])
	var spots := [[0, 1, Vector2i(1, 0)], [w - 1, 1, Vector2i(-1, 0)], [0, 4, Vector2i(1, 0)]]
	for j in mini(ids.size(), spots.size()):
		var sx: int = spots[j][0]
		var sy: int = spots[j][1]
		var into: Vector2i = spots[j][2]
		# (above the corner cupboards' candles, which mark these walls as used)
		if code(sx, sy) != MapGen.IWALL:
			continue
		var pm := HomeDecor.framed_print(0.56, 0.74, ids[j], scheme, PARLOUR_PRINTS[j % PARLOUR_PRINTS.size()], false, {"wood": "#c9a050"})
		var yaw := atan2(float(into.x), float(into.y))
		pm.position = Vector3(sx + 0.5, 1.5, sy + 0.5) + Vector3(into.x, 0, into.y) * (T / 2.0 + 0.004)
		pm.rotation.y = yaw
		pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wall_used[Vector2i(sx, sy)] = true
		_attach(sx, sy, pm)
	# candles on the cupboards
	for at: Vector3 in _candle_spots:
		_candles(at, 3)
	# a pair of little candles on the floor beside each basket (unlit by a light of their own: the omni budget)
	var fur: Dictionary = map.get("furniture", {})
	for t: Vector2i in fur:
		if fur[t] == "basket":
			for k in 2:
				parent.add_child(candle(Vector3(t.x + 0.8 - k * 0.1, 0, t.y + 0.2 + k * 0.12), [0.16, 0.1][k], [0.045, 0.038][k]))
	# the poufs in the parlour's cloths, in reading order (the template's "pouf_cloths": indices into PARLOUR_CLOTHS)
	var poufs := []
	for c in parent.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null and (c as MeshInstance3D).mesh.resource_path.ends_with("/pouf.res"):
			poufs.append(c)
	poufs.sort_custom(func(a, b): return Vector2(a.position.z, a.position.x) < Vector2(b.position.z, b.position.x))
	var order: Array = map.get("room", {}).get("pouf_cloths", [0, 1, 2, 3])
	for pi in poufs.size():
		(poufs[pi] as MeshInstance3D).set_surface_override_material(0, HomeDecor.atlas_material(scheme,
			{"fabric": "#" + (PARLOUR_CLOTHS[int(order[pi % order.size()]) % PARLOUR_CLOTHS.size()] as Color).to_html(false)}))


## A decor-kit cloth piece (a tapestry) on wall tile (x, y), dyed `colour`.
func _drape(name: String, x: int, y: int, inside: Vector2i, up: float, side: float, colour: Color, sc := 1.0) -> void:
	if not wallish(x, y):
		return
	var mi := HomeDecor.make(name, scheme, "", "", {"fabric": "#" + colour.to_html(false), "wood": "#5a3a26"})
	if mi == null:
		return
	var yaw := atan2(float(inside.x), float(inside.y))
	mi.position = Vector3(x + 0.5, up, y + 0.5) + Vector3(inside.x, 0, inside.y) * (T / 2.0 + 0.004) \
		+ Basis(Vector3.UP, yaw) * Vector3(side, 0, 0)
	mi.rotation.y = yaw
	mi.scale = Vector3.ONE * sc
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wall_used[Vector2i(x, y)] = true
	_attach(x, y, mi)


## A little cluster of `n` church candles standing at `at`, their glow lighting the room (_lights).
func _candles(at: Vector3, n: int) -> void:
	for k in n:
		var a := TAU * k / n + 0.4
		var off := Vector3(cos(a), 0, sin(a)) * (0.09 if n > 1 else 0.0)
		parent.add_child(candle(at + off, [0.24, 0.16, 0.11, 0.2][k % 4], [0.05, 0.042, 0.038, 0.045][k % 4]))
	_candle_glow.append(at + Vector3.UP * 0.4)


## An iron candle sconce on wall tile (x, y), facing `inside`.
func _candle_sconce(x: int, y: int, inside: Vector2i) -> void:
	var m := _row(y)
	var iron := surface("iron", MISSION_IRON)
	var nrm := Vector3(inside.x, 0, inside.y)
	var along := Vector3(absi(inside.y), 0, absi(inside.x))
	var s := Vector3(x + 0.5, 1.45, y + 0.5) + nrm * (T / 2.0 + 0.012)
	_along_box(m, "iron", iron, s, along, 0.1, 0.26, 0.03)
	m.box("iron", iron, s + nrm * 0.07 - Vector3.UP * 0.08, Vector3.ONE * 0.04)
	m.box("iron", iron, s + nrm * 0.13 - Vector3.UP * 0.1, Vector3(0.14, 0.03, 0.14))
	var c := candle(s + nrm * 0.13 - Vector3.UP * 0.085, 0.2, 0.045)
	_attach(x, y, c)
	_wall_used[Vector2i(x, y)] = true
	_candle_glow.append(s + nrm * 0.35 + Vector3.UP * 0.3)


## A Spanish mission's walls: a dado of glazed azulejo tiles round the room under a dark wooden rail, a carved crown
## along the top, and wrought-iron candle sconces along the side walls.
func _mission_decor() -> void:
	var tiles := azulejo_material()
	var wood := surface("mission_wood", MISSION_WOOD)
	var iron := surface("iron", MISSION_IRON)
	var balconies: Dictionary = map.get("balcony_doors", {})
	for y in h - 1:
		var m := _row(y)
		for x in w:
			if not code(x, y) in [MapGen.IWALL, MapGen.IWINDOW]:
				continue
			# Full-height glazing has only its own frames; room dado and cornice stop at its edges.
			if code(x, y) == MapGen.IWINDOW and map.get("room", {}).get("full_height_windows", false):
				continue
			# (a wall standing on a raised floor, like the hotel lobby's balcony wall, would put the dado and crown,
			# measured from the ground floor, across its foot and its doorways' thresholds)
			if Elev.surface(map, Vector2i(x, y)) > DADO_TOP:
				continue
			# over a balcony's open doorway only the crown carries on
			var open := balconies.has(Vector2i(x, y))
			for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
				if zone(x + d.x, y + d.y) == "":
					continue
				var nrm := Vector3(d.x, 0, d.y)
				var along := Vector3(absi(d.y), 0, absi(d.x))
				var lo := -0.5
				var hi := 0.5
				# carried on round an inside corner to the wall it meets
				for end in [-1, 1]:
					var q: Vector2i = Vector2i(x, y) + Vector2i(int(along.x), int(along.z)) * end
					if code(q.x, q.y) == MapGen.IWALL and zone(q.x + d.x, q.y + d.y) == "":
						if end < 0:
							lo -= 0.5 - T / 2.0 - 0.012
						else:
							hi += 0.5 - T / 2.0 - 0.012
				var base := Vector3(x + 0.5, 0, y + 0.5) + nrm * (T / 2.0 + 0.012)
				var a := base + along * lo
				var b := base + along * hi
				var mid := base + along * (lo + hi) / 2.0
				if not open:
					m.quad("azulejo", tiles, [a + Vector3.UP * 0.1, b + Vector3.UP * 0.1, b + Vector3.UP * DADO_TOP, a + Vector3.UP * DADO_TOP], nrm, along, Vector3.UP)
					_along_box(m, "mission_wood", wood, mid + Vector3.UP * DADO_TOP, along, hi - lo, 0.06, 0.05)
				_along_box(m, "mission_wood", wood, mid + Vector3.UP * (H - 0.07), along, hi - lo, 0.12, 0.07)
				_along_box(m, "mission_wood", wood, mid + Vector3.UP * (H - 0.2), along, hi - lo, 0.03, 0.04)
				# a sconce on every third tile of a side wall
				if d.x != 0 and code(x, y) == MapGen.IWALL and y % 3 == 1:
					var s := base + Vector3.UP * 1.75
					_along_box(m, "iron", iron, s, along, 0.1, 0.26, 0.03)
					m.box("iron", iron, s + nrm * 0.1 + Vector3.UP * 0.02, Vector3(0.12, 0.03, 0.12))
					m.box("iron", iron, s + nrm * 0.06 - Vector3.UP * 0.06, Vector3.ONE * 0.04)
					m.box("mission_flame", flame_material(), s + nrm * 0.1 + Vector3.UP * 0.1, Vector3(0.05, 0.13, 0.05))


## An adobe house's finish: a band of darker earth plaster along the foot of the walls under a slim wooden rail. (The
## vigas' log ends show only outside, adobe_town.gd.)
func _adobe_decor() -> void:
	var earth := (load("res://scripts/gfx/house_builder.gd")).wall_material("adobe", ADOBE_EARTH) as Material
	var wood := surface("mission_wood", ADOBE_WOOD)
	var balconies: Dictionary = map.get("balcony_doors", {})
	for y in h - 1:
		var m := _row(y)
		for x in w:
			var tile := Vector2i(x, y)
			if not code(x, y) in [MapGen.IWALL, MapGen.IWINDOW] or balconies.has(tile) or _blackw.has(tile) or _falsew.has(tile):
				continue
			for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
				if zone(x + d.x, y + d.y) == "":
					continue
				var nrm := Vector3(d.x, 0, d.y)
				var along := Vector3(absi(d.y), 0, absi(d.x))
				var base := Vector3(x + 0.5, 0, y + 0.5) + nrm * (T / 2.0 + 0.012)
				var a := base - along * 0.5
				var b := base + along * 0.5
				m.quad("adobe_earth", earth, [a + Vector3.UP * 0.1, b + Vector3.UP * 0.1, b + Vector3.UP * 0.62, a + Vector3.UP * 0.62], nrm, along, Vector3.UP)
				_along_box(m, "mission_wood", wood, base + Vector3.UP * 0.64, along, 1.0, 0.05, 0.04)


## Dress the back and side walls with dyed, woven hangings where they clear the furniture and windows.
func _scaraba_wall_textiles() -> void:
	var furn: Dictionary = map.get("furniture", {})
	var reserved := {}
	var count := 0
	for inside in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)]:
		var along := Vector2i(inside.y, inside.x)
		for y in h - 1:
			for x in w:
				var p := Vector2i(x, y)
				if code(x, y) != MapGen.IWALL or _by_window.has(p) or _wall_used.has(p) or _cubbies.has(p) or reserved.has(p):
					continue
				var front: Vector2i = p + inside
				var z := zone(front.x, front.y)
				if z.is_empty() or z == "bathroom":
					continue
				if code(front.x, front.y) in [MapGen.SHELF, MapGen.BOOKSHELF, MapGen.BOARD, MapGen.TERMINAL, MapGen.HEALER,
						MapGen.FIREPLACE, MapGen.COUNTER, MapGen.STAIRS_UP, MapGen.STAIRS_DOWN]:
					continue
				if not furn.get(front, "") in ["", "sofa", "armchair", "dresser", "basket", "pouf", "bed", "chair", "table", "coffee_table"]:
					continue
				var base := Elev.surface(map, p)
				var colour: Color = SCARABA_CLOTHS[posmod(pick_seed + count, SCARABA_CLOTHS.size())]
				_drape("tapestry", x, y, inside, base + SCARABA_HANGING_Y, 0.0, colour, _scaraba_hanging_scale(inside))
				for offset in [-1, 0, 1]:
					reserved[p + along * offset] = true
				count += 1
				if count >= clampi((w + h) / 4, 2, 7):
					return


## A mission lobby's reception desk in place of a shop's counters: panelled dark wood under a marble top, the
## counter's red phone, a brass bell and the guest book, and a board of room keys on the wall behind the clerk.
func _reception_desk() -> void:
	var wood := surface("mission_wood", MISSION_WOOD)
	var panel := surface("mission_panel", MISSION_WOOD.lightened(0.12))
	var marble := surface("marble_top", Color("#efe8dc"))
	var brass := surface("brass", Color("#d8b050"))
	var phone_at: Vector2i = map.get("counter_phone", Vector2i(-1, -1))
	var tiles := []
	for y in h:
		for x in w:
			if code(x, y) == MapGen.COUNTER:
				tiles.append(Vector2i(x, y))
	if tiles.is_empty():
		return
	var bell_done := false
	for q in tiles:
		var m := _row(q.y)
		var c := Vector3(q.x + 0.5, 0, q.y + 0.5)
		var face := Vector2i(0, 1)
		for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)]:
			if MapGen.walkable(code(q.x + d.x, q.y + d.y)):
				face = d
				break
		# A straight reception run keeps every piece aligned, even beside a staff gate.
		var fixed_face: Array = map.get("room", {}).get("counter_facing", [])
		if fixed_face.size() == 2:
			face = Vector2i(int(fixed_face[0]), int(fixed_face[1]))
		var out := Vector3(face.x, 0, face.y)
		var along := Vector3(absi(face.y), 0, absi(face.x))
		_along_box(m, "mission_wood", wood, c + Vector3.UP * (DESK_TOP - 0.03) / 2.0, along, 1.0, DESK_TOP - 0.03, 0.8)
		_along_box(m, "mission_panel", panel, c + out * 0.41 + Vector3.UP * 0.5, along, 0.7, 0.55, 0.02)
		_along_box(m, "mission_wood", wood, c + out * 0.42 + Vector3.UP * 0.06, along, 1.0, 0.12, 0.04)
		_along_box(m, "marble_top", marble, c + Vector3.UP * (DESK_TOP - 0.025), along, 1.0, 0.05, 0.9)
		if q == phone_at:
			_counter_phone(c, atan2(float(face.x), float(face.y)), DESK_TOP)
		elif not bell_done and q.x >= w / 2 - 2 and not _before_staff(q):
			bell_done = true
			var bell := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.07
			sm.height = 0.07
			sm.is_hemisphere = true
			bell.mesh = sm
			bell.material_override = brass
			bell.position = c + out * 0.15 + Vector3.UP * DESK_TOP
			parent.add_child(bell)
			# the guest book, open
			for s in [-1.0, 1.0]:
				_along_box(m, "page", surface("page", Color("#f6f0e0")), c + along * (0.35 + s * 0.09) + Vector3.UP * (DESK_TOP + 0.015), along, 0.17, 0.02, 0.24)
	# In Scaraba's arena the usual board position is a window in the ring. Hang it behind the lobby clerk.
	var board_x := 14 if scaraba_textiles and map.get("room_key", "") == "arena" else 3
	var board := Vector3(board_x + 0.5, 1.55, 0.5 + T / 2.0 + 0.03)
	if scaraba_textiles:
		for dx in [-1, 0, 1]:
			_wall_used[Vector2i(board_x + dx, 0)] = true
	_row(0).box("mission_wood", wood, board, Vector3(1.4, 0.7, 0.05))
	for i in 5:
		for j in 2:
			_row(0).box("brass", brass, board + Vector3(-0.5 + 0.25 * i, 0.15 - 0.3 * j, 0.04), Vector3(0.05, 0.1, 0.02))


## Whether a counter tile is straight in front of (beside) someone standing at it: nothing is set down there.
func _before_staff(q: Vector2i) -> bool:
	for n in map.get("npcs", []):
		if Vector2(n["pos"]).distance_to(Vector2(q)) < 1.01:
			return true
	return false


## An ancient room's counters (the Beast Center's temple): blocks of its dressed stone on a darker plinth, under a
## pale capstone with a thin glowing inlay of the temple's colour along the front, and the counter's red phone.
func _stone_counters() -> void:
	var body := surface("pilaster", stone.lightened(0.04))
	var foot := surface("plinth", stone.darkened(0.22))
	var cap := surface("cornice", stone.lightened(0.1))
	var inlay := surface("inlay", _inlay_colour())
	inlay.emission_enabled = true
	inlay.emission = _inlay_colour()
	inlay.emission_energy_multiplier = 0.8
	var phone_at: Vector2i = map.get("counter_phone", Vector2i(-1, -1))
	for y in h:
		for x in w:
			if code(x, y) != MapGen.COUNTER:
				continue
			var m := _row(y)
			var c := Vector3(x + 0.5, 0, y + 0.5)
			var face := Vector2i(0, 1)
			for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)]:
				if MapGen.walkable(code(x + d.x, y + d.y)):
					face = d
					break
			var out := Vector3(face.x, 0, face.y)
			var along := Vector3(absi(face.y), 0, absi(face.x))
			_along_box(m, "plinth", foot, c + out * 0.02 + Vector3.UP * 0.08, along, 1.0, 0.16, 0.86)
			_along_box(m, "pilaster", body, c + Vector3.UP * 0.5, along, 1.0, 0.7, 0.78)
			_along_box(m, "cornice", cap, c + Vector3.UP * (DESK_TOP - 0.04), along, 1.0, 0.08, 0.9)
			_along_box(m, "inlay", inlay, c + out * 0.395 + Vector3.UP * 0.66, along, 1.0, 0.04, 0.01)
			if Vector2i(x, y) == phone_at:
				_counter_phone(c, atan2(float(face.x), float(face.y)), DESK_TOP)
