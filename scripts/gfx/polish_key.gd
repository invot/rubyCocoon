extends RefCounted
## Shared keys for the painted-town pipeline (docs/visual_overhaul/look-pass.md): the unit grid and the freshness
## fingerprint both the bake tools and the runtime use, so a baked unit is only drawn while its map and builders match.

const MapLoader = preload("res://scripts/world/map_loader.gd")
const CHUNK := 8
## The story state a town's units are captured in (look_pass.gd sets these too), so a player's later progress
## does not make an otherwise unchanged town's bake read as stale.
const FLAGS := ["intro_done", "tutorial_done", "ritual_done", "opening_seen", "called_dad", "got_egg", "has_starter"]
## The scripts a unit's look comes from. A change to any of them makes every stored unit stale. (world.gd and
## map_loader.gd are integration/data plumbing, not builders: the captured map JSON already carries the layout, and
## including them would invalidate every bake on a T7 or T8 edit.)
const SOURCES := [
	"res://scripts/world/terrain_mesh.gd", "res://scripts/world/elevation.gd",
	"res://scripts/world/shoreline.gd", "res://scripts/gfx/cove_buildings.gd",
	"res://scripts/gfx/voxel_buildings.gd", "res://scripts/gfx/house_builder.gd",
	"res://scripts/gfx/fence_models.gd", "res://scripts/gfx/voxel_props.gd",
]


static func fingerprint(map_id: String, map: Dictionary) -> String:
	var text := map_id + "\n" + JSON.stringify(map, "", true, true)
	for path in SOURCES:
		text += FileAccess.get_file_as_string(path)
	return text.md5_text()


## The fingerprint of `map_id` as the capture sees it: the fixed tutorial-complete story state, not the player's.
static func fingerprint_for(map_id: String) -> String:
	var flags := {}
	for f: String in FLAGS:
		flags[f] = true
	return fingerprint(map_id, MapLoader.load_map(map_id, flags))


static func unit_key(kind: String, rect: Array) -> String:
	if kind == "chunk":
		return "chunk_%d_%d" % [int(rect[0]) / CHUNK, int(rect[1]) / CHUNK]
	if kind == "building":
		return "building_%d" % int(rect[4])
	return "room"


static func dir_for(town: String) -> String:
	return "res://assets/polish/%s/" % town


static func map_dir(town: String, map_id: String) -> String:
	return dir_for(town) + "units/" + map_id.replace("#", "_").replace("@", "_f") + "/"


static func mesh_path(town: String, map_id: String, unit_key: String) -> String:
	return map_dir(town, map_id) + unit_key + ".res"


static func texture_path(town: String, map_id: String, unit_key: String) -> String:
	return map_dir(town, map_id) + unit_key + ".png"
