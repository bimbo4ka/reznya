extends Node

const Run := preload("res://scripts/pink_step/run.gd")
const Prefs := preload("res://scripts/pink_step/preferences.gd")
const Campaign := preload("res://scripts/pink_step/campaign.gd")
const SCENE_MAIN_MENU := "res://scenes/ui/main_menu.tscn"
const SCENE_WORLD := "res://scenes/world/world.tscn"
const SCENE_CUTSCENE := "res://scenes/ui/cutscene_screen.tscn"
const SCENE_SECRET_CLUB := "res://scenes/ui/secret_club.tscn"

var current_floor_index := 0
var floor_checkpoint := {}
var current_level_index := 0
var current_cutscene_id := "CS_01"
var discovered_clues: Dictionary = {}
var unlocked_level := Campaign.COUNT-1
var prefs := Prefs.new()
var run: Run
var menu_page := "menu"
var replay := false
var journal_page := 1
var closing := false
var profile := Run.PROFILE
var _fps := Label.new()
var _fps_enabled := false
var _fps_time := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	prefs.open()
	prefs.apply(get_window(),prefs.fullscreen)
	use_profile(profile)
	var overlay := CanvasLayer.new()
	overlay.layer = 20
	add_child(overlay)
	_fps.position = Vector2(940,690)
	_fps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps.add_theme_font_override("font",preload("res://assets/pink_step/russoone.ttf"))
	_fps.add_theme_font_size_override("font_size",15)
	_fps.add_theme_color_override("font_color",Color("A8A4AA"))
	_fps.add_theme_color_override("font_outline_color",Color("09080C"))
	_fps.add_theme_constant_override("outline_size",5)
	_fps.visible = _fps_enabled
	overlay.add_child(_fps)
	_refresh_fps()

func _refresh_fps() -> void:
	# The engine reports 1 before the first full sampling interval.
	_fps.text = "%d FPS" % Engine.get_frames_per_second() if Time.get_ticks_msec()>=1000 else ""

func _process(delta: float) -> void:
	if not _fps_enabled:
		return
	_fps_time += delta
	if _fps_time>=0.5:
		_fps_time = 0.0
		_refresh_fps()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		close_game()

func close_game() -> void:
	if closing:
		return
	closing = true
	get_viewport().set_input_as_handled()
	get_tree().paused = true
	Engine.time_scale = 1.0
	AudioSynth.stop_music()
	AudioSynth.scene_cue()
	# Let the mixer finish the last block before unloading Vorbis streams.
	await get_tree().create_timer(0.15,true,false,true).timeout
	get_tree().quit()

func _exit_tree() -> void:
	prefs.close()

func use_profile(path: String) -> void:
	clear_floor()
	profile = path
	run = Run.new(profile)
	current_level_index = run.chapter-1
	discovered_clues.clear()
	for n in Campaign.COUNT:
		var notes := Campaign.notes(n+1)
		for i in notes.size():
			if run.has_page(n+1,i):
				discovered_clues[notes[i].id] = notes[i]

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and prefs.capture.is_empty():
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if key==KEY_F11:
			prefs.change("fullscreen")
			prefs.apply(get_window(),true)
		elif key==KEY_F2:
			run.toggle_palette()
		elif key==KEY_F3:
			_fps_enabled = not _fps_enabled
			_fps.visible = _fps_enabled
			_refresh_fps()
		else:
			return
		get_viewport().set_input_as_handled()

func start_new_campaign() -> void:
	# Experience the story from the beginning without wiping the album.
	current_level_index = 0
	play_cutscene("CS_01")

func clear_floor() -> void:
	current_floor_index = 0
	floor_checkpoint.clear()

func restart_current_floor() -> void:
	if current_floor_index==0:
		prepare_run(current_level_index)
	else:
		run.restore_floor(floor_checkpoint)
		discovered_clues = floor_checkpoint.journal.duplicate(true)
	get_tree().paused = false
	get_tree().change_scene_to_file(SCENE_WORLD)

func prepare_run(index: int) -> void:
	clear_floor()
	var armed := run.wager_armed
	var queued := run.next_perk
	var monochrome := run.mono
	current_level_index = clampi(index,0,LevelData.get_levels().size()-1)
	run = Run.new(profile)
	run.choose(current_level_index+1)
	run.next_perk = queued
	run.wager_armed = armed
	run.mono = monochrome

func start_level(index: int,carry_choice:=false) -> void:
	var previous := run
	prepare_run(index)
	if carry_choice and previous.chapter==run.chapter and not previous.entered and not previous.settled and (previous.pills_taken or previous.pills_flushed):
		run.choose_pills(previous.pills_flushed)
	get_tree().paused = false
	get_tree().change_scene_to_file(SCENE_WORLD)

func visit_apartment(index: int) -> void:
	prepare_run(index)
	go_to_main_menu("interlude")

func play_cutscene(cutscene_id: String,from_journal:=false) -> void:
	get_tree().paused = false
	replay = from_journal
	current_cutscene_id = cutscene_id
	AudioSynth.stop_music()
	get_tree().change_scene_to_file(SCENE_CUTSCENE)

func play_secret_club(from_journal:=false) -> void:
	get_tree().paused = false
	replay = from_journal
	AudioSynth.scene_cue()
	AudioSynth.stop_music()
	get_tree().change_scene_to_file(SCENE_SECRET_CLUB)

func go_to_main_menu(page: String="menu") -> void:
	get_tree().paused = false
	clear_floor()
	menu_page = page
	AudioSynth.stop_music()
	if run.entered or run.settled:
		prepare_run(current_level_index)
	get_tree().change_scene_to_file(SCENE_MAIN_MENU)

func record_clue(clue_data: Dictionary) -> void:
	var id: String = clue_data.get("id","")
	if id.is_empty():
		return
	discovered_clues[id] = clue_data
	var notes := Campaign.notes(current_level_index+1)
	for i in notes.size():
		if notes[i].id==id:
			run.found(i)
			break

func get_current_level_data() -> Dictionary:
	var levels := LevelData.get_levels()
	return levels[clampi(current_level_index,0,levels.size()-1)]
