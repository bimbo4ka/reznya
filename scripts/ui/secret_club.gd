extends "res://scripts/ui/neon_ui.gd"

const Hall := preload("res://scripts/ui/secret_club_art.gd")
const Ink := preload("res://scripts/entities/character_ink.gd")
const Story := preload("res://scripts/data/story.gd")
const Run := preload("res://scripts/pink_step/run.gd")
const MAYA_PORTRAIT := preload("res://assets/story/maya.png")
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
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Keep the cached scenery in its own canvas, independent of the moving camera.
	var cache: SubViewport = $Field/Pixels/HallCache
	cache.world_2d = World2D.new()
	$Field/Pixels/Floor.texture = cache.get_texture()
	_rin.rotation = -0.5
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
	line += 1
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
	elif (line>=0 or near_table) and (event.is_action_pressed("interact") or key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] or click):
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
		var cell := STORY.get_size()/Vector2(3,2)
		_air.draw_texture_rect_region(STORY,Rect2(-10,-12,20,20),Rect2(cell*Vector2(0.16,0.01),cell*0.68))
		_air.draw_rect(Rect2(-9,10,7,2),HOT)
	else:
		# Handwritten 37. Thick stepped strokes survive the half-size viewport.
		_air.draw_polyline(PackedVector2Array([Vector2(-9,-7),Vector2(-2,-7),Vector2(-2,-2),Vector2(-7,-2),Vector2(-2,-2),Vector2(-2,4),Vector2(-9,4)]),INK,2.4)
		_air.draw_polyline(PackedVector2Array([Vector2(1,-7),Vector2(9,-7),Vector2(4,5)]),INK,2.5)
		_air.draw_line(Vector2(3,-1),Vector2(9,-1),INK,2)
		_air.draw_line(Vector2(-9,9),Vector2(8,7),Color("C13851"),2)
	_air.draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	buttons.clear()
	slab(24,18,291,38,Color("100D20ED"),8)
	slab(24,18,4,38,HOT,8)
	text("ЛУНА",48,44,21,MILK)
	text("ПОСЛЕ ЗАКРЫТИЯ",132,43,15,PINK)
	slab(319,18,76,38,Color("261A32ED"),8)
	text("01:21",361,44,20,MINT,0,PIXEL)
	zone("skip",Rect2(1058,12,198,48))
	slab(1066,18,182,38,Color("100D20ED"),8)
	text("[B]" if _pad else "[ESC]",1086,43,15,PINK)
	text("ПРОПУСТИТЬ",1233,43,15,MILK,1)
	if line>=0:
		_dialogue()
	else:
		_prompt()
	var opacity := smoothstep(0.0,FADE,_fade_out) if leaving else 1.0-smoothstep(0.0,FADE,time)
	if opacity>0:
		bar(0,0,1280,720,Color(INK,opacity))

func _prompt() -> void:
	if near_table:
		var action := "A" if _pad else GameState.prefs.label("interact")
		zone("talk",Rect2(466,649,348,57))
		slab(476,658,324,44,HOT)
		slab(480,654,324,44,MINT)
		text("["+action+"]  Поговорить",646,684,23,INK,0,FACE,292)
	else:
		var prefs := GameState.prefs
		var keys: String = prefs.label("move_up")+prefs.label("move_left")+prefs.label("move_down")+prefs.label("move_right")
		slab(382,654,506,46,Color("100D20F0"))
		text("СТИК" if _pad else keys+" / ←↑↓→",414,684,17,MINT,-1,FACE,142)
		bar(564,666,2,22,BORDER)
		text("Подойди к столику в дальней ложе",585,683,16,MILK,-1,FACE,265)

func _dialogue() -> void:
	var speaker: String = LINES[line][0]
	var maya := speaker=="МАЙЯ"
	var accent := MINT if maya else PINK
	var last := line==LINES.size()-1
	slab(46,473,1160,210,Color("070418AF"),32)
	slab(50,466,1160,210,Color("110E20FA"),32)
	slab(51,466,5,210,accent,32)
	var frame := Rect2(95,488,166,166)
	draw_rect(frame.grow(3),BORDER)
	if maya:
		draw_texture_rect(MAYA_PORTRAIT,frame,false)
	else:
		draw_texture_rect_region(COVER,frame,Rect2(350,104,660,660))
	bar(95,652,45,3,accent)
	text(speaker,291,510,25,accent)
	for i in LINES.size():
		slab(968+i*22,498,17,5,accent if i<=line else BORDER,2)
	text("%02d / %02d"%[line+1,LINES.size()],1178,508,17,MUTED,1,PIXEL)
	para(LINES[line][1],291,548,880,21,MILK,1.31)
	bar(291,621,887,1,BORDER)
	if last and not GameState.replay:
		zone("home",Rect2(285,625,275,45))
		text(("[X]" if _pad else "[TAB]")+"   В КВАРТИРУ",291,653,16,PINK)
	elif not _pad:
		text("ПРОБЕЛ   /   ЛКМ",291,653,15,MUTED)
	var next := "ДАЛЬШЕ"
	if last:
		next = "К ТЕТРАДИ" if GameState.replay else "04  /  AURELIA"
	zone("next",Rect2(850,625,338,45))
	text(("[A]  " if _pad else "[ENTER]  ")+next,1154,654,17,accent,1)
	draw_polyline(PackedVector2Array([Vector2(1168,641),Vector2(1176,648),Vector2(1168,655)]),accent,3)
