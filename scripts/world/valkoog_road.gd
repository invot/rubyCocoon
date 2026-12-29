extends RefCounted
## Valkoog's approach (WorldDB "valkoog_road"): the air temple on a map of its own, west of Scaraba (its west gate leads
## out of the town centre). It is desert_sections.gd's "valkoog" section stood on its own: the terraced pyramid at the
## map's north end with its grand stair climbing the south face, banners and braziers (valkoog_pyramid.gd), a star cut on
## each landing, and a pale track in from the east gate across the dunes to the stair's foot. The temple is this map's
## building 0: its doors read the star and wait for the twins' gust (desert_crossing.gd valkoog_doors).
## Before the air guardian is calmed the section's "haze" variant hangs a storm-haze over the whole approach (world.gd
## draws the grit); once it is calmed the "scoured" variant's released wind has bared the gear conduit off the track
## (desert_sights.gd), the same sight the desert used to show.
const Sections = preload("res://scripts/data/maps/desert_sections.gd")
const SECTION := "valkoog"
## The foot of the stair, on the open sand below the pyramid: after_valkoog.gd's AMBUSH_AT is measured from here (the
## chapter has no road ambush); where a jump onto the map sets the hero down.
const ORIGIN := Vector2i(15, 20)
const STAIR_FOOT := Vector2i(15, 19)
## The tile below the temple's doors.
const TEMPLE_FRONT := Vector2i(16, 6)


## The map source for MapLoader: the section's own rows and heights, its signs, and the variant the flags call for.
static func source(flags: Dictionary) -> Dictionary:
	var sec: Dictionary = Sections.SECTIONS[SECTION]
	return {"rows": (sec["rows"] as Array).duplicate(), "heights": (sec["heights"] as Array).duplicate(),
		"signs": sec.get("signs", []), "sand_fill": true, "haze": bool(variant_for(flags).get("haze", false))}


## The section variant the flags call for, by desert_layout.gd's rule: the first whose flag is set (and whose "unless"
## flag is not). The haze stands until the air guardian is calmed; the scoured sand stands after.
static func variant_for(flags: Dictionary) -> Dictionary:
	for v in Sections.SECTIONS[SECTION].get("variants", []):
		var need := String(v.get("flag", ""))
		var unless := String(v.get("unless", ""))
		if unless != "" and bool(flags.get(unless, false)):
			continue
		if need != "" and not bool(flags.get(need, false)):
			continue
		return v
	return {}


## After parsing: the sights the map shows (the landings' stars, and the conduit the released wind bares), the
## pyramid's sandstone dressing, and the spawns the temple's own doorway and the stair's foot use.
static func finish_map(map: Dictionary, flags: Dictionary) -> void:
	var sec: Dictionary = Sections.SECTIONS[SECTION]
	var sights: Array = (sec.get("sights", []) as Array).duplicate()
	sights.append_array(variant_for(flags).get("sights", []))
	map["valkoog_origin"] = ORIGIN
	map["desert_sights"] = sights
	map["desert_pyramid"] = (sec["pyramid"] as Dictionary).duplicate()
	map["spawns"]["start"] = STAIR_FOOT
	map["spawns"]["temple"] = TEMPLE_FRONT
