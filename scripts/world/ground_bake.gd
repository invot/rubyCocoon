extends RefCounted
## Bakes everything about the overworld ground that depends only on its tiles, once per map: the grass's colour patches,
## and for each tile with a border in it (turf against bare ground, one bare ground against another, a cut corner) where
## the turf lies and how high each bare layer stands. The GPU draws both (ground_bake.gdshader, in 2D viewports rendered
## once), in every renderer; terrain.gdshader then only reads them, which keeps it fast and small enough for phones.
## Here the tiles are sorted: which have one layer all over, and which need a block of the atlas.

const SHADER := "res://scripts/gfx/ground_bake.gdshader"
## Texels per tile of the grass's patches (broad, so few), and on a map too big for that.
const PATCH_TEXELS := 8
## Texels per tile of the atlas; fewer if the blocks would not fit MAX_SIDE.
const BLEND_TEXELS := 24
const MAX_SIDE := 2048
## VT.GROUND_LAYERS: grass and dark grass; path, plaza, sand and paving (ground_bake.gdshader _soil); and the layers a
## wandering border reaches into from beside them (path, sand, rock).
const GRASS_BITS := (1 << 0) | (1 << 9)
const SOIL_BITS := (1 << 1) | (1 << 2) | (1 << 3) | (1 << 7)
const WANDER_BITS := (1 << 1) | (1 << 3) | (1 << 4)
## The noise lattice (ground_noise.gdshaderinc): its lowest cell, its fewest cells each way, the finest noise drawn from
## it (cells per tile: ground_bake.gdshader and the cliffs) and the largest offset added to a spot. It reaches over the
## whole map: where it wraps the noise is another stretch of it, and borders and banks would come out differently.
const LATTICE_FROM := -128
const LATTICE_LEAST := 512
const NOISE_FINEST := 6.0
const NOISE_SPARE := 48

## The last map baked: how long the CPU's part took and how big it came out (for the benchmarks).
static var last := {}
static var _lattice: ImageTexture


## The value noise's lattice, out to the world spot `reach` (x, z): each cell's whole-number hash, to the nearest 255th.
## Kept for the run and only ever made again bigger.
static func lattice(reach := Vector2.ZERO) -> ImageTexture:
	var size := Vector2i(maxi(LATTICE_LEAST, ceili(reach.x * NOISE_FINEST) + NOISE_SPARE - LATTICE_FROM),
			maxi(LATTICE_LEAST, ceili(reach.y * NOISE_FINEST) + NOISE_SPARE - LATTICE_FROM))
	if _lattice != null:
		var had := Vector2i(_lattice.get_size())
		if had.x >= size.x and had.y >= size.y:
			return _lattice
		size = size.max(had)
	var column := PackedInt64Array()
	column.resize(size.x)
	for x in size.x:
		column[x] = ((x + LATTICE_FROM) * 1597334673) & 0xffffffff
	var rows: Array[PackedByteArray] = []
	rows.resize(size.y)
	# (on the worker threads: the biggest map's lattice is a few million cells)
	var group := WorkerThreadPool.add_group_task(func(y: int) -> void: rows[y] = _noise_row(y, column), size.y, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(group)
	var data := PackedByteArray()
	for row in rows:
		data.append_array(row)
	_lattice = ImageTexture.create_from_image(Image.create_from_data(size.x, size.y, false, Image.FORMAT_L8, data))
	return _lattice


static func _noise_row(y: int, column: PackedInt64Array) -> PackedByteArray:
	var row := ((y + LATTICE_FROM) * 3812015801) & 0xffffffff
	var out := PackedByteArray()
	out.resize(column.size())
	for x in column.size():
		out[x] = (((((column[x] ^ row) * 1597334673) & 0xffffffff) + 8421504) / 16843009)
	return out


## Gives mat (the ground's material, its tile maps already set) the baked textures; the viewports that draw them hang
## under `parent`. kinds: the kind map; dark: how much darker grass each tile has.
static func bake(parent: Node3D, mat: ShaderMaterial, kinds: Image, dark: Texture2D) -> void:
	var started := Time.get_ticks_usec()
	var w := kinds.get_width()
	var h := kinds.get_height()
	var origin: Vector2 = mat.get_shader_parameter("map_origin")
	var noise := lattice(origin + Vector2(w, h))
	var noise_ms := (Time.get_ticks_usec() - started) / 1000.0
	var data := kinds.get_data()
	var own := PackedInt32Array()
	own.resize(w * h)
	for i in w * h:
		own[i] = (1 << data[i * 4]) | (1 << data[i * 4 + 1])
	var near := _layers_round(own, w, h)
	# two texels per tile (ground_surface.gdshaderinc ground_index)
	var index := PackedByteArray()
	index.resize(w * h * 8)
	var blended := PackedInt32Array()
	for i in w * h:
		index[i * 8] = data[i * 4]
		if own[i] & ~GRASS_BITS == 0:
			continue
		var soils := near[i] & SOIL_BITS
		var blends := soils & (soils - 1) != 0 and own[i] & SOIL_BITS != 0
		# (nothing wanders into the bare grounds: they only blend with one another)
		var wanders := own[i] & ~SOIL_BITS != 0 and near[i] & WANDER_BITS & ~own[i] != 0
		# (a diagonal or a cut corner; bare grounds blending; a wandering border in reach; or turf right beside it)
		if data[i * 4 + 2] == 0 and not blends and not wanders and not _by_grass(own, i, w, h):
			continue
		index[i * 8 + 1] = 2 if blends else 1
		blended.append(i)
	var texels := BLEND_TEXELS
	var across := maxi(1, ceili(sqrt(float(blended.size()))))
	while across * (texels + 2) > MAX_SIDE and texels > 8:
		texels -= 4
	var down := maxi(1, ceili(float(blended.size()) / across))
	var shader: Shader = load(SHADER)
	if not blended.is_empty():
		# one block per tile, a texel wider all round than the tile so the filtering has its neighbours
		var block := texels + 2
		var corners := PackedVector2Array()
		var spots := PackedVector2Array()
		var colors := PackedColorArray()
		for slot in blended.size():
			var i := blended[slot]
			index[i * 8 + 2] = slot % across
			index[i * 8 + 3] = slot / across
			var blends := index[i * 8 + 1] == 2
			var kept := _bare_layers(own[i], near[i], blends)
			for k in 3:
				index[i * 8 + 4 + k] = kept[k]
			var at := Vector2(slot % across, slot / across) * block
			var from := origin + Vector2(i % w, i / w) - Vector2.ONE / texels
			_quad(corners, spots, Rect2(at, Vector2(block, block)), Rect2(from, Vector2(block, block) / texels))
			for k in 6:
				colors.append(Color8(kept[0], kept[1], kept[2], 255 if blends else 0))
		var size := Vector2i(across, down) * block
		var atlas_mat := _material(shader, mat, dark, noise)
		atlas_mat.set_shader_parameter("atlas", true)
		atlas_mat.set_shader_parameter("texel", 1.0 / texels)
		mat.set_shader_parameter("ground_atlas", _draw(parent, size, corners, spots, colors, atlas_mat))
		mat.set_shader_parameter("ground_atlas_texel", Vector2.ONE / Vector2(size))
	mat.set_shader_parameter("ground_texels", float(texels))
	mat.set_shader_parameter("ground_index", ImageTexture.create_from_image(Image.create_from_data(w * 2, h, false, Image.FORMAT_RGBA8, index)))
	mat.set_shader_parameter("noise_lattice", noise)
	var patch := PATCH_TEXELS
	while maxi(w, h) * patch > MAX_SIDE and patch > 1:
		patch /= 2
	var corners := PackedVector2Array()
	var spots := PackedVector2Array()
	_quad(corners, spots, Rect2(Vector2.ZERO, Vector2(w, h) * patch), Rect2(origin, Vector2(w, h)))
	mat.set_shader_parameter("ground_patch", _draw(parent, Vector2i(w, h) * patch, corners, spots, PackedColorArray(), _material(shader, mat, dark, noise)))
	last = {"cpu_ms": (Time.get_ticks_usec() - started) / 1000.0, "noise_ms": noise_ms, "noise": Vector2i(noise.get_size()), "tiles": w * h, "blended": blended.size(),
		"texels": texels, "atlas": Vector2i(across, down) * (texels + 2), "patch": Vector2i(w, h) * patch}


## For each tile, which layers lie on it or on the eight round it (a bit each).
static func _layers_round(own: PackedInt32Array, w: int, h: int) -> PackedInt32Array:
	var row := own.duplicate()
	for y in h:
		var at := y * w
		for x in w - 1:
			row[at + x] |= own[at + x + 1]
			row[at + x + 1] |= own[at + x]
	var near := row.duplicate()
	for i in w * (h - 1):
		near[i] |= row[i + w]
		near[i + w] |= row[i]
	return near


## Whether grass lies on one of the four tiles beside tile i.
static func _by_grass(own: PackedInt32Array, i: int, w: int, h: int) -> bool:
	var x := i % w
	var bits := 0
	if x > 0:
		bits |= own[i - 1]
	if x < w - 1:
		bits |= own[i + 1]
	if i >= w:
		bits |= own[i - w]
	if i < w * (h - 1):
		bits |= own[i + w]
	return bits & GRASS_BITS != 0


## The three bare layers a tile's block can show: its own first, then those that reach it from round it.
static func _bare_layers(own: int, near: int, blends: bool) -> Array[int]:
	var kept: Array[int] = []
	for bits in [own & ~GRASS_BITS, near & (SOIL_BITS if blends else WANDER_BITS), near & (WANDER_BITS | SOIL_BITS)]:
		for l in 16:
			if bits & (1 << l) != 0 and not l in kept:
				kept.append(l)
	while kept.size() < 3:
		kept.append(kept[0])
	kept.resize(3)
	return kept


static func _material(shader: Shader, ground: ShaderMaterial, dark: Texture2D, noise: Texture2D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	for name in ["kind_map", "level_map", "has_levels", "map_origin", "map_size"]:
		mat.set_shader_parameter(name, ground.get_shader_parameter(name))
	mat.set_shader_parameter("dark_map", dark)
	mat.set_shader_parameter("noise_lattice", noise)
	return mat


## A rectangle of pixels (`to`) showing the map's `from` (two triangles, as corners and their UVs).
static func _quad(corners: PackedVector2Array, spots: PackedVector2Array, to: Rect2, from: Rect2) -> void:
	for k: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		corners.append(to.position + to.size * k)
		spots.append(from.position + from.size * k)


static func _draw(parent: Node3D, size: Vector2i, corners: PackedVector2Array, spots: PackedVector2Array, colors: PackedColorArray, mat: ShaderMaterial) -> ViewportTexture:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	arrays[Mesh.ARRAY_TEX_UV] = spots
	if not colors.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.transparent_bg = true
	view.gui_disable_input = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var draw := MeshInstance2D.new()
	draw.mesh = mesh
	draw.material = mat
	view.add_child(draw)
	# (the world keeps a map's scenery and hangs it back up later: draw it again then)
	view.tree_entered.connect(view.set_update_mode.bind(SubViewport.UPDATE_ONCE))
	parent.add_child(view)
	return view.get_texture()
