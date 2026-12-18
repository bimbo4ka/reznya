extends "res://scripts/ui/neon_ui.gd"

const Hall := preload("res://scripts/ui/secret_club_art.gd")
const Ink := preload("res://scripts/entities/character_ink.gd")
const Story := preload("res://scripts/data/story.gd")
const Run := preload("res://scripts/pink_step/run.gd")
const MAYA_PORTRAIT := preload("res://assets/story/maya.png")
const RIN_PORTRAIT := preload("res://assets/story/rin.png")
const PORTRAIT_SHADER := preload("res://assets/story/ink_portrait.gdshader")
const Dialogue := preload("res://scripts/ui/dialogue_text.gd")
var dialogue := Dialogue.new()
var _face := TextureRect.new()
const LINES := Story.CLUB_DIALOGUE
const WIDE := Vector2(500,282)
const ZOOM := 1.28
const WALK := 248.0
const FADE := 0.32
const TALK_ZONE := 94.0

@onready var pixels: SubViewport = $Field/Pixels
@onready var _grade: ShaderMaterial = $Field.material
@onready var _camera: Camera2D = $Field/Pixels/Camera
@onready var _rin: Node2D = $Field/Pixels/Rin
@onready var _air: Node2D = $Field/Pixels/Air

var line := -1
var near_table := false
var leaving := false
var _via_home := false
var _fade_out := 0.0
var _focus := 0.0
var _step := 0.0
var _stride := 0.0
var _footfall := 0.0
var _ember := 0.0
var _next_breath := 1.8
var _smoke_tick := -1
var _flip := 0.0
var _mono := false
var _pad := false

func _ready() -> void:
	super._ready()
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.position = Vector2(93,497)
	_face.size = Vector2(159,159)
	var shade := ShaderMaterial.new()
	shade.shader = PORTRAIT_SHADER
	_face.material = shade
	add_child(_face)
	add_child(dialogue)
	dialogue.position = Vector2(279,506)
	dialogue.size = Vector2(903,113)
	dialogue.add_theme_font_size_override("font_size",19)
	dialogue.add_theme_constant_override("line_spacing",3)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Keep the cached scenery in its own canvas, independent of the moving camera.
	var cache: SubViewport = $Field/Pixels/HallCache
	cache.world_2d = World2D.new()
	$Field/Pixels/Floor.texture = cache.get_texture()
	_rin.rotation = -0.5
	_rin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_rin.draw.connect(_draw_rin)
	_air.draw.connect(_draw_air)
	_rin.queue_redraw()
	_air.queue_redraw()
	_sync_palette()
	AudioSynth.shock(0)
	AudioSynth.play_music("closed_club")
	AudioSynth.set_muffled(true)

func _sync_palette() -> void:
	_mono = GameState.run.mono
	_grade.set_shader_parameter("mono",_mono)
	_air.queue_redraw()
	pixels.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func _process(delta: float) -> void:
	time += delta
	if _mono!=GameState.run.mono:
		_sync_palette()
	if leaving:
		_fade_out += delta
		var alpha := 1.0-smoothstep(0.0,FADE,_fade_out)
		dialogue.modulate.a = alpha
		_face.modulate.a = alpha
		queue_redraw()
		if _fade_out>=FADE:
			set_process(false)
			_depart()
			return
	elif line<0:
		_walk(delta)
	elif _focus<1.0:
		_focus = minf(1.0,_focus+delta/0.61)
		_frame_table()
	if time<=FADE+delta:
		queue_redraw()
	_ember = maxf(0.0,_ember-delta)
	_next_breath -= delta
	if _next_breath<=0:
		_breathe()
	if line==LINES.size()-1:
		_flip = minf(1.0,_flip+delta*2.35)
	var tick := int(time*24)
	if tick!=_smoke_tick:
		_smoke_tick = tick
		if tick%6==0:
			_rin.queue_redraw()
		_air.queue_redraw()
		pixels.render_target_update_mode = SubViewport.UPDATE_ONCE

func _walk(delta: float) -> void:
	var direction := Input.get_vector("move_left","move_right","move_up","move_down")
	var old := _rin.position
	var travel := direction*WALK*delta
	# Separate axes let Rin slide along the bar. No tunneling on slow frames.
	if not travel.is_zero_approx():
		var count := maxi(1,ceili(travel.length()/7.0))
		var step := travel/count
		for i in count:
			if step.x!=0.0 and not Hall.blocked(_rin.position+Vector2(step.x,0)):
				_rin.position.x += step.x
			if step.y!=0.0 and not Hall.blocked(_rin.position+Vector2(0,step.y)):
				_rin.position.y += step.y
	var distance := old.distance_to(_rin.position)
	if distance<0.01 and _stride==0:
		return
	_stride = direction.length() if distance>0.01 else 0.0
	if _stride>0:
		_rin.rotation = direction.angle()
		_step += distance*0.054
		_footfall -= distance
		if _footfall<=0:
			_footfall = 66
			AudioSynth.play_sfx("wood",0.15,-21)
	_rin.queue_redraw()
	pixels.render_target_update_mode = SubViewport.UPDATE_ONCE
	var close := _rin.position.distance_squared_to(Hall.TABLE)<=TALK_ZONE*TALK_ZONE
	if close!=near_table:
		near_table = close
		changed()

func _frame_table() -> void:
	# Leave the lower third free for text, even when approaching from below.
	var t := smoothstep(0.0,1.0,_focus)
	var end_zoom := 2.75-0.44*smoothstep(230,286,_rin.position.y)
	var z := lerpf(ZOOM,end_zoom,t)
	var height := maxf(227.0,_rin.position.y+26-92/end_zoom)
	var center := Vector2(768,height)
	_camera.zoom = Vector2.ONE*z
	var half_frame := BASE*0.5/z
	_camera.position = WIDE.lerp(center,t).clamp(half_frame,WIDE*2-half_frame)
	_camera.force_update_scroll()
	pixels.render_target_update_mode = SubViewport.UPDATE_ONCE

func _breathe() -> void:
	_ember = 0.82
	_next_breath = 3.8+0.65*sin(time*1.41)
	_air.queue_redraw()

func _advance() -> void:
	if line<0 and not near_table:
		return
	if line==LINES.size()-1:
		_finish()
		return
	_show_line(line+1)

func _show_line(number: int) -> void:
	var previous := number<line
	line = number
	if previous:
		_flip = 0.0
	var maya: bool = LINES[line][0]=="МАЙЯ"
	_face.texture = MAYA_PORTRAIT if maya else RIN_PORTRAIT
	_face.material.set_shader_parameter("framing",3 if maya else 2)
	dialogue.say(LINES[line][1],previous)
	_stride = 0.0
	_rin.rotation = _rin.position.angle_to_point(Hall.MAYA)
	_rin.queue_redraw()
	_breathe()
	if line==LINES.size()-1:
		AudioSynth.play_sfx("tile",0.03,-15)
	changed()

func _finish(home:=false) -> void:
	if leaving:
		return
	leaving = true
	dialogue.set_process(false)
	_via_home = home
	# Don't flash the hall at full brightness when Esc interrupts the fade in.
	_fade_out = maxf(0,FADE-time)
	AudioSynth.fade_music_out(FADE-_fade_out)
	_stride = 0.0
	_rin.queue_redraw()
	queue_redraw()

func _depart() -> void:
	AudioSynth.stop_music()
	AudioSynth.set_muffled(false)
	if GameState.replay:
		GameState.replay = false
		GameState.go_to_main_menu("journal")
		return
	var next: int = Story.get_cutscenes().CS_03.next_level
	if _via_home:
		GameState.visit_apartment(next)
	else:
		GameState.start_level(next)

func _input(event: InputEvent) -> void:
	if leaving:
		return
	var key := code(event)
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT
	var hit := _hit(event.position) if click else ""
	var pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
	if pad!=_pad and (key!=KEY_NONE or click or (event is InputEventJoypadMotion and absf(event.axis_value)>0.25)):
		_pad = pad
		queue_redraw()
	if key==KEY_ESCAPE or hit=="skip":
		_finish()
	elif not GameState.replay and line==LINES.size()-1 and (key==KEY_TAB or hit=="home"):
		_finish(true)
	elif line>0 and (key==KEY_LEFT or hit=="previous"):
		_show_line(line-1)
	elif (line>=0 and key==KEY_RIGHT) or ((line>=0 or near_table) and (event.is_action_pressed("interact") or key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] or click)):
		_advance()
	else:
		return
	get_viewport().set_input_as_handled()

func _draw_rin() -> void:
	var look: Array = Run.LOOKS[GameState.run.look]
	Ink.person(_rin,"hero",Color(look[1]),Color(look[2]),"fists",_step,_stride,0,0,0,0)

func _draw_air() -> void:
	_photo()
	if near_table and line<0:
		var glow := Color(MINT,0.6+0.28*sin(time*3.6) if GameState.prefs.lights else 0.75)
		_air.draw_arc(Hall.TABLE,48,PI*0.52,PI*1.37,36,glow,2)
	var heat := smoothstep(0.0,0.72,_ember) if GameState.prefs.lights else 0.3
	var tip := Hall.EMBER
	for i in [3,2,1]:
		_air.draw_circle(tip,i*(3.2+heat*2.7),Color(1.0,0.14,0.03,0.08+heat*0.085))
	_air.draw_circle(tip,3.0+heat*0.9,Color("FF2C14"))
	_air.draw_rect(Rect2(tip-Vector2.ONE*1.4,Vector2.ONE*2.8),Color("FF5522").lerp(Color("FFF5AC"),heat))
	# A narrow ribbon of pixels breaks into drifting wisps over the ashtray.
	for i in 30:
		var age := fposmod(time*0.29+i/30.0,1.0)
		var wave := sin(time*2.0-age*11.0)*(1.5+age*7)
		var point := tip+Vector2(wave-19*age*age,-5-76*age)
		var haze := Color("D8E9FC",pow(1.0-age,1.16)*0.45)
		_air.draw_rect(Rect2(point.round(),Vector2(2.4+age*4.2,3.6)),haze)
		if i%10==0 and age>0.22:
			_air.draw_arc(point,age*8,0.6+age,5.9+age,10,haze,1.8)

func _photo() -> void:
	var turn := smoothstep(0.0,1.0,_flip)
	var pos := Hall.PHOTO+Vector2(-4*turn,4*turn-6*sin(PI*turn))
	_air.draw_set_transform(pos,-0.23+0.31*turn,Vector2(maxf(0.06,absf(cos(PI*turn))),1))
	_air.draw_rect(Rect2(-10,-11,24,28),Hall.SHADOW)
	_air.draw_rect(Rect2(-12,-14,24,28),Color("F8DEB6"))
	if turn<0.5:
		_air.draw_rect(Rect2(-10,-12,20,20),Color("928B8B"))
		_air.draw_circle(Vector2(0,-5),6,NIGHT)
		_air.draw_circle(Vector2(2,-4),4,PAPER)
		_air.draw_rect(Rect2(-5,-9,9,4),NIGHT)
		_air.draw_circle(Vector2(-6,0),3,NIGHT)
		_air.draw_rect(Rect2(-5,0,10,8),NIGHT)
		_air.draw_line(Vector2(-5,-3),Vector2(-7,1),BLOOD,2)
		_air.draw_rect(Rect2(-9,10,7,2),BLOOD)
	else:
		# Handwritten 37. Thick stepped strokes survive the half-size viewport.
		_air.draw_polyline(PackedVector2Array([Vector2(-9,-7),Vector2(-2,-7),Vector2(-2,-2),Vector2(-7,-2),Vector2(-2,-2),Vector2(-2,4),Vector2(-9,4)]),INK,2.4)
		_air.draw_polyline(PackedVector2Array([Vector2(1,-7),Vector2(9,-7),Vector2(4,5)]),INK,2.5)
		_air.draw_line(Vector2(3,-1),Vector2(9,-1),INK,2)
		_air.draw_line(Vector2(-9,9),Vector2(8,7),Color("C13851"),2)
	_air.draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	buttons.clear()
	bar(24,18,372,38,Color("09080CEF"))
	bar(24,18,3,38,BLOOD)
	text("ЛУНА",44,44,21,PAPER)
	text("ПОСЛЕ ЗАКРЫТИЯ",132,43,15,ASH)
	text("01:21",378,44,20,PAPER,1,PIXEL)
	zone("skip",Rect2(1058,12,198,48))
	bar(1066,18,182,38,Color("09080CEF"))
	text("[B]" if _pad else "[ESC]",1086,43,15,ASH)
	text("ПРОПУСТИТЬ",1233,43,15,PAPER,1)
	if line>=0:
		_dialogue()
	else:
		_prompt()
	var opacity := smoothstep(0.0,FADE,_fade_out) if leaving else 1.0-smoothstep(0.0,FADE,time)
	if opacity>0:
		bar(0,0,1280,720,Color(NIGHT,opacity))

func _prompt() -> void:
	if near_table:
		var action := "A" if _pad else GameState.prefs.label("interact")
		zone("talk",Rect2(466,649,348,57))
		bar(478,654,324,44,BLOOD)
		text("["+action+"]  Поговорить",640,684,22,Color.WHITE,0,FACE,292)
	else:
		var prefs := GameState.prefs
		var keys: String = prefs.label("move_up")+prefs.label("move_left")+prefs.label("move_down")+prefs.label("move_right")
		bar(382,654,516,46,Color("09080CF0"))
		text("СТИК" if _pad else keys+" / ←↑↓→",414,684,17,ASH,-1,FACE,142)
		bar(564,666,2,22,BLOOD)
		text("Подойди к столику в дальней ложе",585,683,16,PAPER,-1,FACE,292)

func _dialogue() -> void:
	var last := line==LINES.size()-1
	ink_box(Rect2(70,477,1140,206),LINES[line][0])
	progress_line(725,46,255,line+1,LINES.size())
	draw_rect(Rect2(92,496,161,161),STEEL,false,1)
	bar(279,625,903,1,STROKE)
	if last and not GameState.replay:
		zone("home",Rect2(269,630,278,45))
		text(("[X]" if _pad else "[Tab]")+"   В квартиру",279,660,16,PAPER)
	elif line>0:
		zone("previous",Rect2(269,630,160,45))
		text("[←]   Назад",279,660,15,ASH)
	var next := "Далее"
	if last:
		next = "К тетради" if GameState.replay else "04  /  AURELIA"
	zone("next",Rect2(757,626,427,49))
	text(("[A]" if _pad else "[Enter / Пробел]")+"   "+next,1154,660,16,PAPER,1)
	draw_polyline(PackedVector2Array([Vector2(1168,648),Vector2(1176,655),Vector2(1168,662)]),BLOOD,3)
