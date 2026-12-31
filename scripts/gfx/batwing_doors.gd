extends RefCounted
## Saloon batwing doors: two short louvred leaves, each on a hinge of its own, that push open either way and flap
## shut behind whoever went through (the Oasis Saloon's street front, frontier_builder.gd, and its inside door,
## room_builder_walls.gd).

const VBld = preload("res://scripts/gfx/voxel_buildings.gd")
const WOOD := Color("#eab064")
const FRAME := Color("#c27c42")
const BRASS := Color("#f0c850")
## the leaves' foot and top (at the free edge; they sweep RISE higher at the hinge) above the floor
const FOOT := 0.46
const TOP := 1.34
const RISE := 0.24
const OPEN := deg_to_rad(82.0)


## One leaf, `width` wide, from its hinge at the origin towards `way` (1 = +x, -1 = -x).
static func leaf(width: float, way: float) -> ArrayMesh:
	var k := VBld.Kit.new()
	k.soft = true
	var w := width - 0.012
	var top := func(u: float) -> float: return TOP + RISE * (1.0 - u) * (1.0 - u)
	# the stiles, the bottom and middle rails
	for u in [0.07, 0.93]:
		var h: float = top.call(u) - FOOT
		k.box("planks", Vector3(way * w * u, FOOT + h / 2.0, 0), Vector3(w * 0.14, h, 0.06), FRAME)
	for y in [FOOT + 0.05, TOP - 0.1]:
		k.box("planks", Vector3(way * w / 2.0, y, 0), Vector3(w * 0.8, 0.09, 0.052), FRAME)
	# louvres between the rails, with gaps between them
	for i in 7:
		var y := FOOT + 0.14 + i * 0.098
		k.box("planks", Vector3(way * w / 2.0, y, 0), Vector3(w * 0.74, 0.068, 0.03), WOOD.lightened(0.14 if i % 2 == 0 else 0.04))
	# the swooping crest, in short uprights under a curved rail
	var seg := 8
	for i in seg:
		var u0 := float(i) / seg
		var u1 := float(i + 1) / seg
		var mid: float = (u0 + u1) / 2.0
		var h: float = top.call(mid) - (TOP - 0.06)
		k.box("planks", Vector3(way * w * mid, TOP - 0.06 + h / 2.0, 0), Vector3(w / seg + 0.002, h, 0.036), WOOD)
		k.box("planks", Vector3(way * w * mid, float(top.call(mid)), 0), Vector3(w / seg + 0.006, 0.05, 0.065), FRAME)
	# brass hinges, and a push plate on both faces
	for y in [FOOT + 0.14, TOP - 0.08]:
		k.box("color", Vector3(way * 0.025, y, 0), Vector3(0.05, 0.1, 0.08), BRASS)
	for side in [-1.0, 1.0]:
		k.box("color", Vector3(way * w * 0.8, TOP - 0.1, side * 0.034), Vector3(0.07, 0.11, 0.012), BRASS)
	return k.mesh()


## A pair across an opening `width` wide, centred on the returned node: [node, left hinge, right hinge]. Facing +z, a
## positive turn of the left one (and a negative one of the right) swings them away towards -z.
static func pair(width: float) -> Array:
	var node := Node3D.new()
	node.name = "Batwings"
	var hinges := []
	for way in [1.0, -1.0]:
		var hinge := Node3D.new()
		hinge.name = "Left" if way > 0.0 else "Right"
		hinge.position.x = -way * width / 2.0
		var mi := MeshInstance3D.new()
		mi.mesh = leaf(width / 2.0, way)
		hinge.add_child(mi)
		node.add_child(hinge)
		hinges.append(hinge)
	return [node, hinges[0], hinges[1]]


## Pushes the leaves open to `yaw` (the left hinge's turn; the right's is its mirror), holds them for `hold`, then
## lets them flap to and fro until they're shut. `from_open` starts them already open (someone just came through).
static func swing(left: Node3D, right: Node3D, yaw: float, hold: float, from_open := false) -> void:
	if left.has_meta("swing") and (left.get_meta("swing") as Tween).is_valid():
		(left.get_meta("swing") as Tween).kill()
	left.rotation.y = yaw if from_open else 0.0
	right.rotation.y = -left.rotation.y
	var tw := left.create_tween()
	left.set_meta("swing", tw)
	var turn := func(to: float, secs: float, ease: Tween.EaseType) -> void:
		tw.tween_property(left, "rotation:y", to, secs).set_trans(Tween.TRANS_SINE).set_ease(ease)
		tw.parallel().tween_property(right, "rotation:y", -to, secs).set_trans(Tween.TRANS_SINE).set_ease(ease)
	if not from_open:
		turn.call(yaw, 0.2, Tween.EASE_OUT)
	tw.tween_interval(maxf(hold, 0.01))
	# each swing back through the doorway shorter and quicker than the last
	for step in [[-0.45, 0.34], [0.25, 0.28], [-0.12, 0.22], [0.05, 0.18], [0.0, 0.14]]:
		turn.call(yaw * float(step[0]), float(step[1]), Tween.EASE_IN_OUT)
