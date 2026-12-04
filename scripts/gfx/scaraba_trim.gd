extends RefCounted
## Scaraba's sun-dried clay and repeating painted plaster relief.

const CLAY := "scaraba_adobe"
const FILIGREE := "scaraba_filigree"
const REPEAT := 0.78
const VT = preload("res://scripts/gfx/voxel_textures.gd")
static var _finishes := {}


## A framed strip on an outward-facing wall, centered on a rosette between the ends.
static func frieze(kit, a: Vector3, b: Vector3, outward: Vector3, height := 0.32) -> void:
	var key := "%s:%s" % [FILIGREE, height]
	if not _finishes.has(key):
		var mat := VT.kit_material(FILIGREE).duplicate() as StandardMaterial3D
		mat.uv1_scale = Vector3(1.0 / REPEAT, 1.0 / height, 1.0)
		_finishes[key] = mat
	kit.material_overrides[key] = _finishes[key]
	var up := Vector3.UP * height
	var across := (b - a).normalized()
	if outward.cross(across).y < 0.0:
		across = -across
	var origin := (a + b) * 0.5 - across * REPEAT * 0.5
	kit.poly(key, [a, b, b + up, a + up], outward, Color.WHITE, across, origin)


## Set the pattern continuously around a polygonal parapet or cornice.
static func ring(kit, points: Array, centre: Vector2, y: float, height := 0.32) -> void:
	for i in points.size():
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % points.size()]
		var tangent := (b - a).normalized()
		var normal := Vector2(-tangent.y, tangent.x)
		if normal.dot((a + b) * 0.5 - centre) < 0.0:
			normal = -normal
		var off := Vector3(normal.x, 0, normal.y) * 0.018
		frieze(kit, Vector3(a.x, y, a.y) + off, Vector3(b.x, y, b.y) + off, off.normalized(), height)
