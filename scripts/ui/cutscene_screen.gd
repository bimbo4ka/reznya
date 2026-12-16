extends "res://scripts/ui/neon_ui.gd"

const Campaign := preload("res://scripts/pink_step/campaign.gd")
const Backdrop := preload("res://scripts/ui/noir_backdrop.gd")
const Dialogue := preload("res://scripts/ui/dialogue_text.gd")
var _backdrop := Backdrop.new()
var dialogue := Dialogue.new()
var _pad := false
var _speaker := ""
var _actor := ""
var story := {}
var frames := []
var index := 0
var leaving := false
var elapsed := 0.0

func _ready() -> void:
	super._ready()
	add_child(_backdrop)
	add_child(dialogue)
	dialogue.position = Vector2(98,516)
	dialogue.size = Vector2(1084,106)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var ending := GameState.run.last_ending if GameState.replay else GameState.run.ending_choice()
	story = LevelData.get_cutscenes(ending)[GameState.current_cutscene_id]
	frames = story.frames
	AudioSynth.shock(0)
	_show_page()

func _show_page(previous:=false) -> void:
	elapsed = 0
	changed()
	var frame: Array = frames[index]
	_speaker = frame[1].replace("    /    ","  ·  ")
	_actor = "rin"
	if _speaker.begins_with("СООБЩЕНИЕ") or _speaker.begins_with("КУРАТОР"):
		_actor = "signal"
	elif _speaker.begins_with("НЕИЗВЕСТНЫЙ"):
		_actor = "unknown"
	elif _speaker.begins_with("СЕСТРА") or frame[0]=="tape":
		_actor = "sister"
		if frame[0]=="tape":
			_speaker = "СЕСТРА  ·  ЗАПИСЬ PRISM"
	elif _speaker.begins_with("ПОЛИЦИЯ"):
		_actor = "police"
	elif not _speaker.begins_with("РИН"):
		_speaker = "РИН  ·  "+_speaker
	_backdrop.compose(frame[0],_actor)
	dialogue.say(frame[3],previous)
	AudioSynth.stop_music()
	var sound: String = frames[index][4]
	if sound=="siren":
		AudioSynth.scene_cue()
		AudioSynth.play_music("sirens")
	else:
		AudioSynth.scene_cue(sound)

func _process(delta: float) -> void:
	time += delta
	elapsed += delta

func _input(event: InputEvent) -> void:
	if leaving:
		return
	var screen := get_viewport()
	var key := code(event)
	if event is InputEventJoypadButton or event is InputEventKey or event is InputEventMouseButton:
		_pad = event is InputEventJoypadButton
		queue_redraw()
	if key==KEY_TAB and _can_go_home():
		_finish(true)
	elif key==KEY_ESCAPE:
		_finish()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		match _hit(event.position):
			"skip": _finish()
			"apartment": _finish(true)
			"previous": _previous()
			_: _next()
	elif key in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER,KEY_RIGHT] or event.is_action_pressed("interact"):
		_next()
	elif key==KEY_LEFT and index>0:
		_previous()
	else:
		if event is InputEventMouseMotion:
			var last_hover := hover
			command(event)
			if hover!=last_hover or _pad:
				_pad = false
				queue_redraw()
		return
	screen.set_input_as_handled()

func _next() -> void:
	if index+1>=frames.size():
		_finish()
		return
	index += 1
	_show_page()

func _previous() -> void:
	if index>0:
		index -= 1
		_show_page(true)

func _can_go_home() -> bool:
	return not GameState.replay and story.next_action=="level" and index==frames.size()-1

func _finish(via_home:=false) -> void:
	leaving = true
	AudioSynth.scene_cue()
	AudioSynth.stop_music()
	if GameState.replay:
		GameState.replay = false
		GameState.go_to_main_menu("journal")
	elif story.next_action=="club":
		GameState.play_secret_club()
	elif via_home and _can_go_home():
		GameState.visit_apartment(story.next_level)
	elif story.next_action=="level":
		GameState.start_level(story.next_level)
	else:
		GameState.go_to_main_menu("home")

func _draw() -> void:
	buttons.clear()
	var last := index==frames.size()-1
	var title := "Далее"
	if last:
		if GameState.replay:
			title = "К тетради"
		elif story.next_action=="club":
			title = "Встреча в клубе"
		elif story.next_action=="level":
			title = Campaign.title(story.next_level+1)
		else:
			title = "В квартиру"
	# Only the dialogue layer is in full-resolution type. The name tag and the
	# two-pixel rule stay fixed even while the portrait is sliding in.
	text(frames[index][2].to_upper(),70,58,18,PAPER)
	progress_line(951,56,259,index+1,frames.size())
	ink_box(Rect2(70,495,1140,190),_speaker)
	bar(98,625,1084,1,STROKE)
	if _can_go_home():
		zone("apartment",Rect2(88,631,247,47))
		text(("[X]" if _pad else "[Tab]")+"   В квартиру",98,661,16,PAPER if hover=="apartment" else ASH)
	elif index>0:
		zone("previous",Rect2(88,631,160,47))
		text("[←]   Назад",98,661,15,PAPER if hover=="previous" else ASH)
	zone("continue",Rect2(514,631,464,47))
	zone("skip",Rect2(990,631,202,47))
	text(("[A]" if _pad else "[Enter / Пробел]")+"   "+title,948,661,16,PAPER,1,FACE,420)
	draw_polyline(PackedVector2Array([Vector2(961,649),Vector2(968,655),Vector2(961,661)]),PAPER if hover=="continue" else BLOOD,3)
	bar(990,641,1,27,STEEL)
	text(("[B]" if _pad else "[Esc]")+"   Пропустить",1181,661,16,PAPER if hover=="skip" else ASH,1)
