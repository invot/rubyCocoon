extends RefCounted
## Dustwell Jail, an old western lock-up (InteriorMaps "jail", "jail": true; dressed by room_builder.gd in place of the
## usual wall decor): the two cells' iron bars ("cell_bars", "cell_door", "cell_door_open" fixtures), their barred
## windows, camp cots and slop bucket, the wood stove, and on the walls the rifle rack, the wanted posters and the key ring.

const MapGen = preload("res://scripts/world/map_gen.gd")
const ConcertHall = preload("res://scripts/gfx/concert_hall.gd")
# (the font itself, not ui_kit.gd: that needs the autoloads, which the --script checks lack)
const FONT := preload("res://ui/QuattrocentoSans-Regular.ttf")
const BAR_H := 1.95
const IRON := Color("#33343c")
const BRASS := Color("#b08a3e")
const WOOD := Color("#5e3b22")
const PAPER := Color("#ead9ac")
const INK := Color("#3a2a1c")
const CELL := ["cell_bars", "cell_door", "cell_door_open"]


static func dress(rb) -> void:
	for f in rb.map["room"].get("fixtures", []):
		var at := Vector2i(int(f[0]), int(f[1]))
		match String(f[2]):
			"cell_bars":
				_bars(rb, at)
			"cell_door":
				_door(rb, at, false)
			"cell_door_open":
				_door(rb, at, true)
			"cell_bucket":
				_bucket(rb, at)
			"cell_cot":
				_cot(rb, at)
			"wood_stove":
				_stove(rb, at)
	_planks(rb)
	var d: Dictionary = rb.map["room"]["jail_walls"]
	for t in d.get("windows", []):
		_window(rb, Vector2i(int(t[0]), int(t[1])))
	for t in d.get("posters", []):
		_poster(rb, Vector2i(int(t[0]), int(t[1])), Vector2i(int(t[2]), int(t[3])))
	_rifle_rack(rb, Vector2i(int(d["rifles"][0]), int(d["rifles"][1])))
	_key_ring(rb, Vector2i(int(d["keys"][0]), int(d["keys"][1])), Vector2i(int(d["keys"][2]), int(d["keys"][3])))


static func _centre(at: Vector2i) -> Vector3:
	return Vector3(at.x + 0.5, 0, at.y + 0.5)


static func _add(rb, at: Vector2i, m, origin: Vector3) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m.mesh()
	mi.position = origin
	rb._attach(at.x, at.y, mi)
	return mi


static func _box(m, rb, colour: Color, c: Vector3, s: Vector3) -> void:
	var key := colour.to_html()
	m.box(key, rb.surface("jail_" + key, colour), c, s)


## A run of bars from `from` to `to` (tile-local, on the floor): uprights and three flat rails.
static func _run(m, rb, from: Vector3, to: Vector3) -> void:
	var along := to - from
	var count := maxi(1, roundi(along.length() / 0.17))
	for i in count + 1:
		_box(m, rb, IRON, from + along * (float(i) / count) + Vector3(0, BAR_H / 2.0, 0), Vector3(0.05, BAR_H, 0.05))
	var size := Vector3(absf(along.x) + 0.05, 0.07, absf(along.z) + 0.05)
	for up in [0.08, 1.05, BAR_H]:
		_box(m, rb, IRON, (from + to) / 2.0 + Vector3(0, up, 0), size)


## Bars from the tile's middle to each neighbouring bar, door or wall.
static func _bars(rb, at: Vector2i) -> void:
	var m = rb.Mesher.new()
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var q := at + d
		if String(rb.map["furniture"].get(q, "")) in CELL or rb.code(q.x, q.y) == MapGen.IWALL:
			_run(m, rb, Vector3.ZERO, Vector3(d.x, 0, d.y) * 0.5)
	_add(rb, at, m, _centre(at))


## A cell's door in the front run of bars: shut with its lock plate, or swung back into the cell ("all the way").
static func _door(rb, at: Vector2i, open: bool) -> void:
	var posts = rb.Mesher.new()
	for side in [-0.47, 0.47]:
		_box(posts, rb, IRON, Vector3(side, (BAR_H + 0.12) / 2.0, 0), Vector3(0.11, BAR_H + 0.12, 0.11))
	_box(posts, rb, IRON, Vector3(0, BAR_H + 0.08, 0), Vector3(1.0, 0.1, 0.1))
	_add(rb, at, posts, _centre(at))
	var leaf = rb.Mesher.new()
	_run(leaf, rb, Vector3(0.05, 0, 0), Vector3(0.83, 0, 0))
	_box(leaf, rb, BRASS, Vector3(0.72, 1.05, 0.03), Vector3(0.17, 0.22, 0.06))
	_box(leaf, rb, INK, Vector3(0.72, 1.03, 0.065), Vector3(0.035, 0.08, 0.012))
	var node := _add(rb, at, leaf, _centre(at) + Vector3(-0.44, 0, 0))
	if open:
		node.rotation.y = deg_to_rad(62.0)


## A full-length camp cot from its head tile down over the next ("cell_cot_foot"), pillow to the back wall.
static func _cot(rb, at: Vector2i) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = ConcertHall.piece("cot")
	mi.position = _centre(at) + Vector3(0, 0, 0.5)
	rb._attach(at.x, at.y, mi)


static func _bucket(rb, at: Vector2i) -> void:
	var m = rb.Mesher.new()
	_box(m, rb, WOOD, Vector3(0, 0.17, 0), Vector3(0.34, 0.34, 0.34))
	for up in [0.07, 0.3]:
		_box(m, rb, IRON, Vector3(0, up, 0), Vector3(0.37, 0.04, 0.37))
	_add(rb, at, m, _centre(at))


## A pot-bellied stove, its pipe running up past the top of the wall, with a coffee pot on top.
static func _stove(rb, at: Vector2i) -> void:
	var m = rb.Mesher.new()
	for sx in [-0.2, 0.2]:
		for sz in [-0.2, 0.2]:
			_box(m, rb, IRON, Vector3(sx, 0.08, sz), Vector3(0.08, 0.16, 0.08))
	_box(m, rb, IRON, Vector3(0, 0.22, 0), Vector3(0.56, 0.14, 0.56))
	_box(m, rb, IRON, Vector3(0, 0.55, 0), Vector3(0.66, 0.52, 0.6))
	_box(m, rb, IRON, Vector3(0, 0.86, 0), Vector3(0.56, 0.12, 0.54))
	_box(m, rb, IRON, Vector3(0.12, 1.6, -0.14), Vector3(0.16, 1.4, 0.16))
	_box(m, rb, Color("#e8762c"), Vector3(-0.06, 0.52, 0.305), Vector3(0.24, 0.18, 0.02))
	_box(m, rb, IRON, Vector3(-0.06, 0.52, 0.318), Vector3(0.03, 0.2, 0.012))
	_box(m, rb, Color("#4a6a8a"), Vector3(-0.14, 1.03, 0.08), Vector3(0.18, 0.22, 0.18))
	_add(rb, at, m, _centre(at))


## Board-and-gap seams along the back and side walls, so they read as rough plank siding.
static func _planks(rb) -> void:
	var walls := []
	for x in range(1, rb.w - 1):
		walls.append([Vector2i(x, 0), Vector2i.DOWN])
	for y in range(1, rb.h - 1):
		for side in [[0, Vector2i.RIGHT], [rb.w - 1, Vector2i.LEFT]]:
			# (not across the doorway)
			if rb.code(side[0], y) == MapGen.IWALL:
				walls.append([Vector2i(side[0], y), side[1]])
	for wall in walls:
		var m = rb.Mesher.new()
		for up in [0.42, 0.82, 1.22, 1.62]:
			_box(m, rb, Color("#8a5c38"), Vector3(0, up, -0.014), Vector3(1.0, 0.028, 0.012))
		# a board's end, staggered tile by tile
		var x := -0.25 if (wall[0].x + wall[0].y) % 2 == 0 else 0.25
		_box(m, rb, Color("#8a5c38"), Vector3(x, 0.62, -0.014), Vector3(0.028, 0.4, 0.012))
		_box(m, rb, Color("#8a5c38"), Vector3(-x, 1.42, -0.014), Vector3(0.028, 0.4, 0.012))
		_on_wall(rb, wall[0], m, wall[1], 0.0)


## The middle of wall tile `at`'s face towards `inside`.
static func _face(rb, at: Vector2i, inside: Vector2i, up: float) -> Vector3:
	return _centre(at) + Vector3(inside.x, 0, inside.y) * (rb.T / 2.0 + 0.02) + Vector3(0, up, 0)


## Turns a piece built facing +z to face `inside` on its wall.
static func _on_wall(rb, at: Vector2i, m, inside: Vector2i, up: float) -> Node3D:
	var node := _add(rb, at, m, _face(rb, at, inside, up))
	node.rotation.y = atan2(float(inside.x), float(inside.y))
	return node


## A small barred window high in a cell's back wall.
static func _window(rb, at: Vector2i) -> void:
	var m = rb.Mesher.new()
	_box(m, rb, WOOD, Vector3.ZERO, Vector3(0.72, 0.58, 0.03))
	_box(m, rb, Color("#8fc3de"), Vector3(0, 0, 0.02), Vector3(0.56, 0.42, 0.012))
	for x in [-0.14, 0.0, 0.14]:
		_box(m, rb, IRON, Vector3(x, 0, 0.05), Vector3(0.045, 0.46, 0.045))
	_box(m, rb, WOOD, Vector3(0, -0.31, 0.06), Vector3(0.8, 0.07, 0.14))
	_on_wall(rb, at, m, Vector2i.DOWN, 1.55)


static func _poster(rb, at: Vector2i, inside: Vector2i) -> void:
	var m = rb.Mesher.new()
	_box(m, rb, PAPER, Vector3.ZERO, Vector3(0.56, 0.74, 0.02))
	# a hat, a face and a kerchief
	_box(m, rb, INK, Vector3(0, 0.08, 0.016), Vector3(0.32, 0.05, 0.01))
	_box(m, rb, INK, Vector3(0, 0.14, 0.016), Vector3(0.18, 0.09, 0.01))
	_box(m, rb, Color("#c8946c"), Vector3(0, -0.01, 0.016), Vector3(0.17, 0.13, 0.01))
	_box(m, rb, Color("#a8382e"), Vector3(0, -0.12, 0.016), Vector3(0.22, 0.09, 0.01))
	_box(m, rb, INK, Vector3(0, -0.23, 0.014), Vector3(0.36, 0.03, 0.01))
	var node := _on_wall(rb, at, m, inside, 1.4)
	for line in [["WANTED", 0.27, 64], ["REWARD", -0.3, 40]]:
		var label := Label3D.new()
		label.text = line[0]
		label.font = FONT
		label.font_size = line[2]
		label.pixel_size = 0.0022
		label.outline_size = 0
		label.modulate = INK
		label.position = Vector3(0, line[1], 0.02)
		node.add_child(label)


static func _rifle_rack(rb, at: Vector2i) -> void:
	var m = rb.Mesher.new()
	_box(m, rb, Color("#c8a878"), Vector3.ZERO, Vector3(0.96, 1.0, 0.05))
	for x in [-0.28, 0.0, 0.28]:
		# stock, receiver and long barrel
		_box(m, rb, WOOD, Vector3(x - 0.03, -0.3, 0.07), Vector3(0.17, 0.3, 0.07))
		_box(m, rb, IRON, Vector3(x, -0.08, 0.075), Vector3(0.11, 0.18, 0.07))
		_box(m, rb, IRON, Vector3(x, 0.24, 0.07), Vector3(0.05, 0.48, 0.05))
	_box(m, rb, WOOD, Vector3(0, 0.3, 0.11), Vector3(0.92, 0.05, 0.05))
	_on_wall(rb, at, m, Vector2i.DOWN, 1.25)


## The cell keys on their ring, hung from a peg.
static func _key_ring(rb, at: Vector2i, inside: Vector2i) -> void:
	var m = rb.Mesher.new()
	_box(m, rb, WOOD, Vector3(0, 0.14, 0.03), Vector3(0.22, 0.08, 0.06))
	for side in [-0.09, 0.09]:
		_box(m, rb, BRASS, Vector3(side, 0, 0.07), Vector3(0.03, 0.2, 0.03))
		_box(m, rb, BRASS, Vector3(0, side, 0.07), Vector3(0.2, 0.03, 0.03))
	for x in [-0.05, 0.05]:
		_box(m, rb, BRASS, Vector3(x, -0.2, 0.07), Vector3(0.035, 0.22, 0.025))
		_box(m, rb, BRASS, Vector3(x + 0.03, -0.29, 0.07), Vector3(0.04, 0.035, 0.025))
	_on_wall(rb, at, m, inside, 1.25)
