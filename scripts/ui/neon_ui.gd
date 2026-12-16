extends Control

# Shared drawing and input for the album, scorecards and pause screens.
const FACE := preload("res://assets/pink_step/russoone.ttf")
const PIXEL := preload("res://assets/pink_step/pixelifysans.ttf")
const NIGHT := Color("09080C")
const PAPER := Color("EAE6DF")
const BLOOD := Color("C81D25")
const STROKE := Color("2A2632")
const STEEL := Color("3B3545")
const ASH := Color("ADA9AE")
const DARK := Color("121116")
const INK := Color("100D20")
const PANEL := Color("21172F")
const BORDER := Color("493553")
const MILK := Color("FFF4EE")
const PINK := Color("F4A6C1")
const HOT := Color("FE3F78")
const MINT := Color("7CE8D5")
const GOLD := Color("FFD274")
const MUTED := Color("BAA9C8")
const DIM := Color("0F0A1DE3")
const BASE := Vector2(1280,720)
var buttons := {}
var hover := ""
var cursor := 0
var keyboard := true
var time := 0.0
var grid := false
var noir := false

func _ready() -> void:
	if anchor_left==anchor_right and anchor_top==anchor_bottom:
		size = BASE
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func changed(index:=0) -> void:
	buttons.clear()
	cursor = index
	hover = ""
	keyboard = true
	grid = false
	queue_redraw()

func _hit(pos: Vector2) -> String:
	for key in buttons:
		if buttons[key].has_point(pos):
			return key
	return ""

static func code(event: InputEvent) -> Key:
	if event is InputEventKey and event.pressed and not event.echo:
		return event.physical_keycode if event.physical_keycode else event.keycode
	if event is InputEventJoypadButton and event.pressed:
		return {JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_START:KEY_ESCAPE,JOY_BUTTON_X:KEY_TAB}.get(event.button_index,KEY_NONE)
	return KEY_NONE

func command(event: InputEvent) -> String:
	if event is InputEventMouseMotion:
		if event.relative.length_squared()>0:
			keyboard = false
			hover = _hit(event.position)
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		return _hit(event.position)
	var k := code(event)
	if buttons.is_empty():
		return ""
	if k in [KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT]:
		keyboard = true
		if grid and k in [KEY_UP,KEY_DOWN]:
			if cursor==6:
				cursor = 5 if k==KEY_UP else 0
			else:
				var next := cursor+(-3 if k==KEY_UP else 3)
				cursor = next if next>=0 and next<6 else 6
		else:
			cursor = posmod(cursor+(1 if k in [KEY_DOWN,KEY_RIGHT] else -1),buttons.size())
		AudioSynth.play_sfx("ui_blip",0,-5)
	if k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		return buttons.keys()[clampi(cursor,0,buttons.size()-1)]
	return ""

func zone(id: String,r: Rect2) -> bool:
	var active := (keyboard and cursor==buttons.size()) or (not keyboard and hover==id)
	buttons[id] = r
	return active

# Only the main menu and its indexes use the ink palette. Game overlays
# retain the original colour-coded cues and controller behaviour.
static func _ink_color(col: Color) -> Color:
	match col:
		INK: return NIGHT
		PANEL: return Color("19181E")
		BORDER: return STEEL
		MILK,MINT: return PAPER
		MUTED: return ASH
		HOT: return BLOOD
		GOLD: return Color("CDC4B9")
		PINK: return Color("D4C9CA")
	return col

func text(s: String,x: float,y: float,n: int,col:=MILK,align: int=-1,font: Font=FACE,max_w:=0.0) -> void:
	if s.is_empty():
		return
	var w := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x
	while max_w>0 and w>max_w and n>10:
		n -= 1
		w = font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x
	if align!=-1:
		x -= w*(0.5 if align==0 else 1.0)
	draw_string(font,Vector2(roundf(x),roundf(y)),s,HORIZONTAL_ALIGNMENT_LEFT,-1,n,_ink_color(col) if noir else col)

func para(s: String,x: float,y: float,w: float,n: int,col:=MILK,leading:=1.38) -> float:
	for paragraph in s.split("\n"):
		var line := ""
		for word in paragraph.split(" "):
			if FACE.get_string_size(line+" "+word,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x>w and not line.is_empty():
				text(line,x,y,n,col)
				y += n*leading
				line = ""
			line = word if line=="" else line+" "+word
		text(line,x,y,n,col)
		y += n*leading
	return y

func bar(x: float,y: float,w: float,h: float,c: Color) -> void:
	draw_rect(Rect2(x,y,w,h),_ink_color(c) if noir else c)

func slab(x: float,y: float,w: float,h: float,c: Color,cut:=11.0) -> void:
	if noir:
		bar(x,y,w,h,c)
		return
	draw_colored_polygon(PackedVector2Array([Vector2(x+cut,y),Vector2(x+w+cut,y),Vector2(x+w,y+h),Vector2(x,y+h)]),c)

func star(x: float,y: float,r: float,color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(Vector2(x,y)+Vector2.UP.rotated(i*PI/5.0)*r*(1 if i%2==0 else 0.45))
	draw_colored_polygon(pts,color)

func button(id: String,caption: String,x: float,y: float,w: float,h: float,primary:=false,accent:=MINT,n:=18) -> void:
	if noir:
		ink_button(id,caption,Rect2(x,y,w,h),n,"",primary)
		return
	var on := zone(id,Rect2(x,y,w,h))
	if on:
		slab(x-4,y+5,w,h,HOT,8)
	var back := MILK if on else accent if primary else PANEL
	slab(x,y,w,h,back,8)
	if not primary and not on:
		slab(x,y,4,h,accent,8)
	var shade := INK if on or primary else MILK
	text(caption,x+23,y+h*0.5+n*0.35,n,shade,-1,FACE,w-55)
	if on:
		draw_polyline(PackedVector2Array([Vector2(x+w-20,y+h*0.5-6),Vector2(x+w-14,y+h*0.5),Vector2(x+w-20,y+h*0.5+6)]),INK,3)

func panel(x: float,y: float,w: float,h: float,tint:=PINK) -> void:
	if noir:
		bar(x,y,w,h,DARK)
		draw_rect(Rect2(x,y,w,h),STROKE,false,1)
		bar(x,y,62,3,BLOOD)
		return
	bar(0,0,1280,720,DIM)
	bar(x-8,y+10,w,h,Color("1E0B25"))
	bar(x,y,w,h,INK)
	bar(x,y,w,4,tint)
	bar(x,y,64,4,MINT)
	for i in 10:
		slab(x+w-15-i*13,y,6,13,tint,4)

func heart(x: int,y: int,live: bool,unit:=4) -> void:
	var color := HOT if live else BORDER
	bar(x+unit,y,2*unit,unit,color)
	bar(x+4*unit,y,2*unit,unit,color)
	bar(x,y+unit,7*unit,2*unit,color)
	for i in range(1,4):
		bar(x+i*unit,y+(i+2)*unit,(7-2*i)*unit,unit,color)
	if live:
		bar(x+unit,y+unit,roundi(unit*1.5),unit,MILK)

static func clock(seconds: float,exact:=false) -> String:
	var s := "%02d:%02d"%[int(seconds)/60,int(seconds)%60]
	if exact:
		s += ".%02d"%(int(seconds*100)%100)
	return s

func ink_button(id: String,caption: String,r: Rect2,n: int,hint:="",primary:=false) -> void:
	var active := zone(id,r)
	var x := r.position.x
	var y := r.get_center().y
	draw_rect(r,BLOOD if active else Color("22161B") if primary else Color("0F0E14E8"))
	draw_rect(r,BLOOD if active else Color("753036") if primary else STROKE,false,1)
	var left := 21 if active else 18
	text(caption,x+left,y+n*0.36,n,Color.WHITE if active else PAPER,-1,FACE,r.size.x-left-(82 if hint else 42))
	if hint:
		text(hint,r.end.x-17,y+5,14,Color.WHITE if active else ASH,1)
	elif active:
		draw_polyline(PackedVector2Array([Vector2(r.end.x-24,y-5),Vector2(r.end.x-18,y),Vector2(r.end.x-24,y+5)]),PAPER,2)

func ink_box(r: Rect2,speaker: String) -> void:
	draw_rect(r,Color("0D0C11FC"))
	draw_rect(r,STEEL,false,1)
	bar(r.position.x,r.position.y,r.size.x,2,BLOOD)
	var w := FACE.get_string_size(speaker,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+46
	bar(r.position.x,r.position.y-37,w,37,Color("17151B"))
	bar(r.position.x,r.position.y-37,4,37,BLOOD)
	text(speaker,r.position.x+22,r.position.y-12,17,PAPER)

func progress_line(x: float,y: float,w: float,number: int,count: int) -> void:
	bar(x,y-7,w-90,2,STEEL)
	bar(x,y-7,(w-90)*number/count,2,BLOOD)
	text("%02d / %02d"%[number,count],x+w,y,16,PAPER,1,PIXEL)


func options(resume_hp: int = -1) -> void:
	var cfg := GameState.prefs
	panel(95,30,1090,660)
	text("НАСТРОЙКИ",145,101,42)
	text("ОБЩИЕ",148,152,20,MINT)
	text("УПРАВЛЕНИЕ",642,152,20,PINK)
	var entries := [["music","Музыка",str(cfg.music)+"%"],["effects","Звуки",str(cfg.effects)+"%"],
		["shake","Тряска",str(cfg.shake)+"%"],["lights","Пульсация света","Вкл" if cfg.lights else "Выкл"],
		["shadows","Тени","Вкл" if cfg.shadows else "Выкл"],["fullscreen","Полный экран","Вкл" if cfg.fullscreen else "Выкл"],
		["palette","Цвет","Моно" if GameState.run.mono else "Неон"]]
	for i in entries.size():
		var e: Array = entries[i]
		button(e[0],e[1]+"    /    "+e[2],143,178+i*49,396,39,false,MINT,17)
	slab(143,521,396,39,PANEL,8)
	slab(143,521,4,39,HOT,8)
	heart(164,531,true,3)
	text("Жизни Рин",196,547,17)
	var hearts_focused := false
	for i in cfg.HEART_OPTIONS.size():
		var count: int = cfg.HEART_OPTIONS[i]
		var x := 310+i*59
		var selected: bool = count==cfg.hearts
		var focus := zone("hearts_"+str(count),Rect2(x,521,55,39))
		hearts_focused = hearts_focused or focus
		slab(x,521,52,39,HOT if selected else BORDER if focus else INK,8)
		if focus:
			slab(x,557,52,3,MINT,1)
		text(str(count),x+30,548,21,INK if selected and not noir else MILK,0)
	var j := 0
	for id in cfg.KEYS:
		var active: bool = cfg.capture==id
		var key := "Нажми клавишу" if active else cfg.label(id)
		button("key_"+id,cfg.KEYS[id][0]+"    /    "+key,638,178+j*35,476,30,active,PINK,15)
		j += 1
	var hint := cfg.hint if cfg.hint else "Нажми на параметр, чтобы изменить.    Esc    /    Назад"
	if not cfg.hint:
		if resume_hp>=0:
			hint = "После паузы у Рин будет %d из %d сердец. При перезапуске главы запас восстановится."%[resume_hp,cfg.hearts]
		elif hearts_focused:
			hint = "Выбери, сколько сердец будет у Рин в начале каждой главы."
	text(hint,148,585,16,MUTED)
	button("done","ГОТОВО",142,610,395,48,true)
	button("restore","ВЕРНУТЬ КЛАВИШИ",638,610,475,47,false,PINK)

func option_click(id: String) -> void:
	var cfg := GameState.prefs
	if id=="restore":
		cfg.restore_keys()
	elif id.begins_with("hearts_"):
		cfg.set_hearts(id.trim_prefix("hearts_").to_int())
	elif id.begins_with("key_"):
		cfg.capture = id.trim_prefix("key_")
		cfg.hint = ""
	elif id=="palette":
		GameState.run.toggle_palette()
	else:
		cfg.change(id)
		cfg.apply(get_window(),id=="fullscreen")

func capturing(event: InputEvent) -> bool:
	if not GameState.prefs.capture:
		return false
	if event is InputEventKey or event is InputEventJoypadButton:
		var k := code(event)
		if k!=KEY_NONE:
			GameState.prefs.rebind(k)
	return true
