extends Node3D
## The Dustwell Well's bridge kit, also used for the longer span on Mesa Trail.
const POSTS := preload("res://assets/props/rope_bridge_posts.res")
const DECK := preload("res://assets/props/rope_bridge_deck.res")
const ROPES := preload("res://assets/props/rope_bridge_ropes.res")
const ROPE_COLOR := Color("#c9ab78")

enum State { MENDED, MISSING_PLANKS, SNAPPED, LOWERED_EAST, LOWERED_WEST }

var wood := StandardMaterial3D.new()
var rope := StandardMaterial3D.new()


func _init(span: float, state: State) -> void:
	wood.albedo_color = Color("#8a5c38")
	wood.roughness = 0.9
	rope.albedo_color = ROPE_COLOR
	rope.roughness = 1.0
	var ends := [Transform3D.IDENTITY, Transform3D(Basis(Vector3.UP, PI), Vector3(span, 0, 0))]
	for end: Transform3D in ends:
		_piece(POSTS, end)
	if state in [State.MENDED, State.MISSING_PLANKS]:
		var run := Transform3D(Basis.from_scale(Vector3(span, 1, 1)), Vector3.ZERO)
		_piece(ROPES, run)
		if state == State.MENDED:
			var sections := maxi(1, roundi(span / 3.0))
			var length := span / sections
			for section in sections:
				_piece(DECK, Transform3D(Basis.from_scale(Vector3(length, 1, 1)), Vector3(section * length, 0, 0)))
		return
	var hanging := ends if state == State.SNAPPED else [ends[0 if state == State.LOWERED_WEST else 1]]
	var length := minf(span * 0.5, 2.6) if state == State.SNAPPED else span
	var drop := Basis(Vector3.BACK, -1.42) * Basis.from_scale(Vector3(length, 0.25, 1))
	for end: Transform3D in hanging:
		var run := end * Transform3D(drop, Vector3(0.06, 0, 0))
		_piece(ROPES, run)
		_piece(DECK, run)


func _piece(mesh: ArrayMesh, xf: Transform3D) -> void:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.transform = xf
	piece.set_surface_override_material(0, rope if mesh == ROPES else wood)
	if mesh == POSTS:
		piece.set_surface_override_material(1, rope)
	add_child(piece)
