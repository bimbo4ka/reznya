extends Node

var current_level_index: int = 0
var current_cutscene_id: String = "CS_01"
var discovered_clues: Dictionary = {} # clue_id -> Dictionary
var unlocked_level: int = 2 # All 3 prototype levels accessible in level select; progression advances naturally too
var use_isometric: bool = true

const SCENE_MAIN_MENU := "res://scenes/ui/main_menu.tscn"
const SCENE_WORLD := "res://scenes/world/world.tscn"
const SCENE_WORLD_ISO := "res://scenes/world/world_iso.tscn"
const SCENE_CUTSCENE := "res://scenes/ui/cutscene_screen.tscn"

func start_new_campaign() -> void:
	discovered_clues.clear()
	current_level_index = 0
	play_cutscene("CS_01")

func start_level(index: int) -> void:
	var levels := LevelData.get_levels()
	current_level_index = clampi(index, 0, levels.size() - 1)
	if current_level_index > unlocked_level:
		unlocked_level = current_level_index
	get_tree().change_scene_to_file(SCENE_WORLD_ISO if use_isometric else SCENE_WORLD)

func play_cutscene(cutscene_id: String) -> void:
	current_cutscene_id = cutscene_id
	AudioSynth.stop_music()
	get_tree().change_scene_to_file(SCENE_CUTSCENE)

func go_to_main_menu() -> void:
	AudioSynth.stop_music()
	get_tree().change_scene_to_file(SCENE_MAIN_MENU)

func start_iso_prototype() -> void:
	AudioSynth.stop_music()
	get_tree().change_scene_to_file(SCENE_WORLD_ISO)

func record_clue(clue_data: Dictionary) -> void:
	var id: String = clue_data.get("id", "")
	if id != "":
		discovered_clues[id] = clue_data

func get_current_level_data() -> Dictionary:
	var levels := LevelData.get_levels()
	return levels[clampi(current_level_index, 0, levels.size() - 1)]
