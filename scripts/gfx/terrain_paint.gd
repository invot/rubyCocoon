extends RefCounted
## R2's painted ground page (docs/visual_overhaul/map-rework.md, stage R2 step 5).
##
## The terrain repaint (build/look_pass/<town>/rework/r2/grid.py) joins the 8x8 chunks' ComfyUI repaints into one
## top-down image of the whole map and saves it beside a JSON sidecar:
##
##   assets/polish/<town>/paint/<town>_ground.png   the joined page, a top-down planar projection
##   assets/polish/<town>/paint/<town>_ground.json  {"rect": [x, z, w, h]} in tiles
##
## `terrain.gdshader` reads it as `paint_map` over `paint_rect` (world XZ, in tiles) and mixes it over the generated
## ground colour. A town without a page is drawn exactly as before, and `--no-paint` turns it off for a before/after
## capture. The page is read as a plain image (no editor import step), like polish_store.gd's baked units; the file is
## read once per run and shared by every ground chunk of the map.

const DIR := "res://assets/polish/%s/paint/%s_ground"

static var enabled := not ("--no-paint" in OS.get_cmdline_user_args())
static var _pages := {}


## {texture, rect} for `map_id`, or {} when the town has no painted page or T7's switch is off.
static func page(map_id: String) -> Dictionary:
	if not enabled or map_id == "":
		return {}
	if _pages.has(map_id):
		return _pages[map_id]
	var found := {}
	var base := DIR % [map_id, map_id]
	var side := base + ".json"
	if FileAccess.file_exists(base + ".png") and FileAccess.file_exists(side):
		var info = JSON.parse_string(FileAccess.get_file_as_string(side))
		if info is Dictionary and info.has("rect"):
			var img := Image.load_from_file(ProjectSettings.globalize_path(base + ".png"))
			if img != null:
				img.generate_mipmaps()
				found = {"texture": ImageTexture.create_from_image(img), "rect": info["rect"]}
				var r: Array = info["rect"]
				print("terrain paint: %s %s (%dx%d) over %s tiles" % [map_id, base + ".png", img.get_width(),
					img.get_height(), str(r)])
	if found.is_empty() and FileAccess.file_exists(side):
		push_warning("terrain paint: %s has a sidecar but no readable page" % map_id)
	_pages[map_id] = found
	return found
