extends Node
## Apply one rendering preset to new and existing scenes, including portraits and cinematic stages.
## Remember authored flags on each node so Max never enables shadows/effects on deliberately unlit scenery.
## Registration is deferred until builders finish assigning their properties. No per-frame tree traversal.

const SurfaceFinish = preload("res://scripts/gfx/surface_finish.gd")
const GROUP := &"render_quality_nodes"
const BASELINE := &"render_quality_baseline"
const MSAA := {"min": Viewport.MSAA_DISABLED, "mid": Viewport.MSAA_2X, "max": Viewport.MSAA_4X}
## How many pixels a simpler level of a far mesh may be off by before the engine stops using it.
const LOD := {"min": 4.0, "mid": 2.0, "max": 1.0}
## A phone screen hides the difference: Max takes half the samples, and Mid and Max draw far meshes coarser.
const PHONE_MSAA := {"min": Viewport.MSAA_DISABLED, "mid": Viewport.MSAA_2X, "max": Viewport.MSAA_2X}
const PHONE_LOD := {"min": 4.0, "mid": 4.0, "max": 2.0}
var _quality := ""
## Measurement only (--scene=vo-perf --shadow_sweep, runbook step 008): false turns every light's shadows off
## without touching the other preset effects. Ordinary play never changes it.
var diag_shadows := true
## Diagnostic only: -1 preserves the preset. Never persisted to player preferences.
var diag_msaa := -1
## Diagnostic only: false isolates glow without changing the chosen preset.
var diag_glow := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_node_added)
	Prefs.changed.connect(_refresh)
	_refresh()


func _node_added(node: Node) -> void:
	if node is SubViewport or node is WorldEnvironment or node is Light3D or node is Camera3D:
		_register.call_deferred(node)
	elif node is GeometryInstance3D:
		# now, for what it already has, and again once builders have assigned the rest of its meshes and materials
		SurfaceFinish.node(node)
		_finish.call_deferred(node)


## Every 3D object is drawn textured (surface_finish.gd).
func _finish(node) -> void:
	# A freed deferred argument cannot be converted to a typed GeometryInstance3D before the guard runs.
	if is_instance_valid(node):
		SurfaceFinish.node(node)


func _register(node) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	if not node.has_meta(BASELINE):
		var base := {}
		if node is WorldEnvironment:
			var env: Environment = node.environment
			if env == null:
				return
			if not env.has_meta(BASELINE):
				env.set_meta(BASELINE, {"glow": env.glow_enabled, "ssao": env.ssao_enabled, "ssil": env.ssil_enabled, "ssr": env.ssr_enabled})
			base = env.get_meta(BASELINE)
		elif node is Light3D:
			base = {"shadow": node.shadow_enabled}
		elif node is Camera3D:
			if not node.attributes is CameraAttributesPractical:
				return
			base = {"dof_far": node.attributes.dof_blur_far_enabled, "dof_near": node.attributes.dof_blur_near_enabled}
		node.set_meta(BASELINE, base)
	node.add_to_group(GROUP)
	_apply_node(node)


func _refresh() -> void:
	if _quality == Prefs.look_tier():
		return
	_quality = Prefs.look_tier()
	for node in get_tree().get_nodes_in_group(GROUP):
		_apply_node(node)


func set_diag_shadows(on: bool) -> void:
	diag_shadows = on
	for node in get_tree().get_nodes_in_group(GROUP):
		if node is Light3D:
			_apply_node(node)


func set_diag_msaa(value: int) -> void:
	assert(value >= -1 and value <= Viewport.MSAA_8X)
	diag_msaa = value
	for node in get_tree().get_nodes_in_group(GROUP):
		if node is SubViewport:
			_apply_node(node)


func set_diag_glow(on: bool) -> void:
	diag_glow = on
	for node in get_tree().get_nodes_in_group(GROUP):
		if node is WorldEnvironment:
			_apply_node(node)


func _apply_node(node: Node) -> void:
	var base: Dictionary = node.get_meta(BASELINE)
	if node is SubViewport:
		var phone := Prefs.is_mobile()
		node.msaa_3d = diag_msaa if diag_msaa >= 0 else (PHONE_MSAA if phone else MSAA)[_quality]
		node.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		node.mesh_lod_threshold = (PHONE_LOD if phone else LOD)[_quality]
	elif node is Light3D:
		node.shadow_enabled = base["shadow"] and _quality != "min" and diag_shadows
	elif node is Camera3D and node.attributes is CameraAttributesPractical:
		var enabled := _quality == "max" and RenderingServer.get_current_rendering_method() != "gl_compatibility"
		node.attributes.dof_blur_far_enabled = base["dof_far"] and enabled
		node.attributes.dof_blur_near_enabled = base["dof_near"] and enabled
	elif node is WorldEnvironment and node.environment != null:
		var env: Environment = node.environment
		env.glow_enabled = base["glow"] and _quality != "min" and diag_glow
		var method := RenderingServer.get_current_rendering_method()
		var maximum := _quality == "max"
		# Godot 4.7 also supports SSAO on Compatibility; SSIL and SSR still require Forward+.
		env.ssao_enabled = base["ssao"] and maximum and method != "mobile"
		env.ssil_enabled = base["ssil"] and maximum and method == "forward_plus"
		env.ssr_enabled = base["ssr"] and maximum and method == "forward_plus"
