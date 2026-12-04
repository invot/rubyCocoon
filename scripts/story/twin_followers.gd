extends Node3D
## Tam and Saffi walking behind the hero (scaraba_town.gd on_enter, once met_twins is set): two small people who step
## onto the tiles the hero has just left, a tile apart. They never block and can't be talked to; they're scenery that
## proves the twins came along. They can also join where they are standing (`start`: the beds they leave), so they walk
## into place behind the hero instead of shrinking away on the spot (the beavers fill in behind the same way).
##
## Walking into a building, the hero arrives on the mat a step inside its door, so the floor "behind" them is the
## doorway itself: a pair stands in it together, just inside the room (the leaf swings out, and the camera sees them in
## the door you came in by), then falls into line as the hero walks on. Where there is floor behind them, each takes a
## tile of their own, so they never stand inside each other or on the hero's tile; at a doorstep whose back is a wall
## they take the street beside the hero rather than a spot across the map.
const VPer = preload("res://scripts/gfx/voxel_person.gd")
const MapGen = preload("res://scripts/world/map_gen.gd")
const STEP := 0.32
const SCALE := 0.72
## how far inside the room a pair stands when the only floor behind the hero is the doorway they came in by
const DOOR_STEP := 0.3
## how far apart the two of them stand in that doorway (it is one tile wide)
const PAIR_GAP := 0.44

var world
var kids: Array[Node3D] = []
## the hero's recent tiles, newest first
var trail: Array[Vector2i] = []
var phases: Array[float] = []
## where each follower waits while the hero's trail is too short to hold their place in line (the first step in a room)
var spots: Array[Vector3] = []
## how big each follower is drawn (the twins are small; the beavers are not)
var size := SCALE


func setup(w, looks: Array, at_size := SCALE, start: Array = []) -> void:
	world = w
	size = at_size
	trail = [world.player_pos]
	spots = _places_behind(looks.size())
	for i in looks.size():
		var k: Node3D = VPer.build(looks[i])
		k.scale = Vector3.ONE * size
		add_child(k)
		# (joining mid-room: each one starts on the tile they were standing on, then walks to their place in line)
		k.position = world.tile_pos(start[i]) if i < start.size() else spots[i]
		VPer.face(k, world.facing)
		kids.append(k)
		phases.append(0.0)


## Where each follower stands as the place comes in: a pair in the doorway they came in by (just inside the room),
## otherwise on the hero's own footprints behind them and, where that is a wall or a way out, on the nearest free
## floor (behind first, then beside).
func _places_behind(n: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var used := {world.player_pos: true}
	var back: Vector2i = -world.facing
	# (coming in by a door, the mat is a step inside it and the door itself is the only floor behind: a pair stands
	# in it together, just inside the room — its leaf swings out, and the camera sees them at the door you came in by)
	var way_in: Vector2i = world.player_pos + back
	if n <= 2 and world.interior and _is_doorway(way_in) and world._walkable(way_in):
		var inside: Vector3 = world.tile_pos(way_in) + Vector3(world.facing.x, 0, world.facing.y) * DOOR_STEP
		var across := Vector3(-world.facing.y, 0, world.facing.x)
		for i in n:
			out.append(inside + across * ((float(i) - (n - 1) / 2.0) * PAIR_GAP))
		return out
	for i in n:
		var t: Vector2i = world.player_pos + back * (i + 1)
		if not _standable(t, used):
			t = _nearest_standable(world.player_pos, used)
		if t == world.player_pos:
			# (no free floor anywhere near: a step beside the hero, never inside them)
			out.append(world.tile_pos(t) + Vector3(-world.facing.y, 0, world.facing.x) * PAIR_GAP * (i + 0.5))
		else:
			out.append(world.tile_pos(t))
		used[t] = true
	return out


## A doorway the hero walked in by: a way out of the map drawn as a doormat or a door (not a stair tile).
func _is_doorway(t: Vector2i) -> bool:
	if not (world.map.get("exits", {}) as Dictionary).has(t):
		return false
	var m: Dictionary = world.map
	return MapGen.get_t(m, t.x, t.y) in [MapGen.MAT, MapGen.IDOOR, MapGen.DOOR]


## Floor a follower can take: walkable, nobody else's, and not a way out of the room (a door's leaf swings through
## its doorway, and a stair tile is the step the hero came in on).
func _standable(t: Vector2i, used: Dictionary) -> bool:
	return not used.has(t) and world._walkable(t) and not (world.map.get("exits", {}) as Dictionary).has(t)


## The free floor nearest `from`: a step behind the hero first, then a step beside them, then behind at two, and in
## their way only as a last resort. Near beats far, so a follower never crosses the room for a spot further back.
func _nearest_standable(from: Vector2i, used: Dictionary) -> Vector2i:
	var best := from
	var best_score := INF
	var facing: Vector2i = world.facing
	var back := Vector2(-facing)
	for r in range(1, 9):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var t := from + Vector2i(dx, dy)
				if not _standable(t, used):
					continue
				var off := Vector2(dx, dy)
				# (near first; at the same distance behind beats beside, which beats ahead)
				var score := off.length() * 3.0 - off.dot(back)
				if score < best_score:
					best_score = score
					best = t
	return best


## Where follower `i` is headed now: the hero's footprint that far back, or their place in the room while the hero has
## not left enough of them yet (they never share the hero's own tile).
func place_of(i: int) -> Vector3:
	if i + 1 < trail.size():
		return world.tile_pos(trail[i + 1])
	if i < spots.size():
		return spots[i]
	return world.tile_pos(trail.back())


func _process(delta: float) -> void:
	if not is_instance_valid(world) or delta <= 0.0:
		return
	var at: Vector2i = world.player_pos
	if trail.is_empty() or trail[0] != at:
		trail.push_front(at)
		if trail.size() > 6:
			trail.resize(6)
	for i in kids.size():
		var k := kids[i]
		var place := place_of(i)
		var d := Vector3(place.x - k.position.x, 0, place.z - k.position.z)
		var remaining := d.length()
		var traveled := minf(remaining, delta / STEP * maxf(1.0, remaining))
		if remaining > 0.0:
			VPer.face_yaw(k, atan2(d.x, d.z), true)
			if traveled < remaining:
				k.position += d * (traveled / remaining)
				k.position.y = place.y
			else:
				k.position = place
		# The rig takes local units. Smaller legs need a faster cadence to cover the same ground.
		var stride := traveled / size
		var speed := stride / delta
		phases[i] = fposmod(phases[i] + VPer.phase_for(stride, speed), TAU)
		VPer.animate(k, phases[i], speed)
