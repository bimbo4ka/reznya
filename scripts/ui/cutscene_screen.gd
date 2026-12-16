extends "res://scripts/ui/neon_ui.gd"

const Campaign := preload("res://scripts/pink_step/campaign.gd")
var story := {}
var frames := []
var index := 0
var leaving := false
var elapsed := 0.0

func _ready() -> void:
	super._ready()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var ending := GameState.run.last_ending if GameState.replay else GameState.run.ending_choice()
	story = LevelData.get_cutscenes(ending)[GameState.current_cutscene_id]
	frames = story.frames
	AudioSynth.shock(0)
	_show_page()

func _show_page() -> void:
	elapsed = 0
	changed()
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
	queue_redraw()

func _input(event: InputEvent) -> void:
	if leaving:
		return
	var screen := get_viewport()
	var key := code(event)
	if key==KEY_TAB and _can_go_home():
		_finish(true)
	elif key==KEY_ESCAPE:
		_finish()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		match _hit(event.position):
			"skip": _finish()
			"apartment": _finish(true)
			_: _next()
	elif key in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER,KEY_RIGHT] or event.is_action_pressed("interact"):
		_next()
	elif key==KEY_LEFT and index>0:
		index -= 1
		_show_page()
	else:
		if event is InputEventMouseMotion:
			command(event)
		return
	screen.set_input_as_handled()

func _next() -> void:
	if index+1>=frames.size():
		_finish()
		return
	index += 1
	_show_page()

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
	var frame: Array = frames[index]
	var art: String = frame[0]
	var accent := MINT if art in ["tape","log","dawn","singer"] else PINK
	var title := "ДАЛЬШЕ"
	if index==frames.size()-1:
		if GameState.replay:
			title = "К ТЕТРАДИ"
		elif story.next_action=="club":
			title = "ВСТРЕЧА В КЛУБЕ"
		elif story.next_action=="level":
			title = Campaign.title(story.next_level+1)
		else:
			title = "КОНЕЦ    /    В КВАРТИРУ"
	var phase := smoothstep(0.0,0.23,elapsed)
	bar(0,0,1280,720,INK)
	illustration(art,Rect2(0,0,720,720),Color.WHITE.lerp(INK,0.48*(1.0-phase)))
	if art=="police" and GameState.prefs.lights:
		var wave := sin(elapsed*5)
		bar(0,0,720,720,Color(1,0.12,0.32,wave*0.15) if wave>0 else Color(0.15,0.46,1,-wave*0.18))
	slab(654,-4,648,728,INK,72)
	slab(648,-4,6,728,accent,72)
	slab(638,-4,3,728,HOT,72)
	for i in frames.size():
		slab(774+i*44,85,34,5,accent if i<=index else BORDER,3)
	text("%02d  /  %02d"%[index+1,frames.size()],1213,93,20,MUTED,1,PIXEL)
	draw_set_transform(Vector2(roundf(12*(1.0-phase)),0))
	text(frame[1],774,211,19,accent,-1,FACE,430)
	text(frame[2],771,277,43,MILK,-1,FACE,436)
	para(frame[3],774,344,434,22,MILK,1.42)
	draw_set_transform(Vector2.ZERO)
	if _can_go_home():
		button("continue",title,768,542,231,55,true,accent,17)
		button("apartment","В КВАРТИРУ  [TAB]",1011,542,194,55,false,MINT,15)
	else:
		button("continue",title,768,542,437,55,true,accent,20)
	text("Enter    /    Дальше",774,654,15,MUTED)
	var focus := zone("skip",Rect2(1001,618,211,54))
	text("Esc    /    Пропустить",1204,654,15,accent if focus else MUTED,1)
