extends "res://scripts/battle/battle_effects.gd"



func setup(c: Dictionary) -> void:
	cfg = c
	_name_rng.randomize()
	wild = c.get("wild", true)
	foes = c["foes"]
	trainer = c.get("trainer", {})
	guardian_tk = String(c.get("guardian", ""))
	if guardian_tk != "" and not foes.is_empty():
		guardian_b = foes[0]
	lesson_id = String(c.get("lesson", trainer.get("lesson", "")))
	lesson = LESSONS.get(lesson_id, {})
	tutorial = not lesson.is_empty()
	var map_id: String = c.get("map", "route1")
	biome = WorldDB.biome_of(map_id)
	indoor = "#" in map_id
	guests = []
	for def in c.get("guests", []):
		var g = BattleGuest.new()
		g.setup(def)
		guests.append(g)
	air_shield = bool(c.get("air_shield", not guests.is_empty() or map_id.begins_with("valkoog") or map_id == "temple_air"))


func _ready() -> void:
	scenery_visibility = SceneryVisibility.new(self)
	_build_stage()
	_build_hud()
	camera_director = BattleCamera.new(self)
	camera_director.play("opening")
	_battle_music()
	_run.call_deferred()


func _battle_music() -> void:
	Sfx.music("boss" if is_boss() else "battle")


func _exit_tree() -> void:
	Codex.unpin()


## Bosses: temple guardians, arena leaders, the CEO, the bandit boss and the Legion's commanders.
func is_boss() -> bool:
	return guardian_tk != "" or (not wild and (trainer.get("boss", false) or trainer.get("guardian", false)))
