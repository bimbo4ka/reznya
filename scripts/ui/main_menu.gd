extends "res://scripts/ui/neon_ui.gd"

const Run := preload("res://scripts/pink_step/run.gd")
const Campaign := preload("res://scripts/pink_step/campaign.gd")
const ApartmentRoom := preload("res://scripts/ui/apartment_room.gd")

var page := "menu"
var chapter_from := "menu"
var message := ""
var message_time := 0.0
var leaving := false
var diary := 1
var _journal_finds := -1
var _journal_cleared := -1
var run: Run
var destination := 1
var intro_delay := 2
var _apartment_pos := Vector2(644,396)
var _apartment_zone := ""
var _apartment_message := ""
var _apartment_message_time := 0.0
@onready var _layer: SubViewportContainer = $ApartmentLayer
@onready var _room: ApartmentRoom = $ApartmentLayer/Pixels/Room
@onready var _grade: ShaderMaterial = $ApartmentLayer.material
var _mono := false
var _blockers: Array[Rect2] = []
const ZONES := {
	"closet":Vector2(402,414),"phone":Vector2(845,270),"journal":Vector2(570,229),
	"play":Vector2(644,518),"pills":Vector2(750,246),"flush":Vector2(910,449)
}
var _in_sister_room := false
var _apartment_facing := Vector2.DOWN
var _apartment_motion := Vector2.ZERO
var _phone_was_near := false
var _withdrawal := false
var _relief := 0.0
var _personal := false

func _ready() -> void:
	super._ready()
	run = GameState.run
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	diary = GameState.journal_page
	destination = run.chapter
	var interlude := GameState.menu_page=="interlude"
	if not interlude and run.completed(destination) and run.next_stop():
		destination = run.next_stop()
	_open("home" if interlude else GameState.menu_page)
	GameState.menu_page = "menu"
	AudioSynth.shock(0)

func _exit_tree() -> void:
	AudioSynth.set_withdrawal(false)

func _process(delta: float) -> void:
	# Start once the title is on screen, after first-frame imports.
	if intro_delay>0 and not leaving:
		intro_delay -= 1
		if intro_delay==0:
			AudioSynth.play_music("apartment" if page=="home" else "lobby")
			AudioSynth.set_muffled(_in_sister_room)
	time += delta
	if message_time>0:
		message_time = maxf(0,message_time-delta)
		if message_time==0:
			queue_redraw()
	if _apartment_message_time>0:
		_apartment_message_time = maxf(0.0,_apartment_message_time-delta)
		if _apartment_message_time==0:
			queue_redraw()
	if _mono!=run.mono:
		_mono = run.mono
		_grade.set_shader_parameter("mono",_mono)
		queue_redraw()
	if page!="home":
		if page=="journal" and (_journal_finds!=run.finds or _journal_cleared!=run.cleared):
			queue_redraw()
		if page in ["menu","chapters"] and int(time*30)!=int((time-delta)*30):
			queue_redraw()
		return
	_move_apartment(delta)
	if _withdrawal and GameState.prefs.shake>0:
		var tremor := Vector2(sin(time*25.0),sin(time*19.0))*GameState.prefs.shake*0.009
		_grade.set_shader_parameter("tremor",tremor)
	if _relief>0:
		_relief = maxf(0.0,_relief-delta)
		_grade.set_shader_parameter("relief",smoothstep(0.0,0.42,_relief))
	_room.advance(delta,_apartment_pos,_apartment_facing,_apartment_motion,_apartment_zone)

func _open(id: String) -> void:
	if id=="chapters":
		chapter_from = page
	if id=="journal" and page=="home":
		diary = run.chapter
	if id=="home" and run.chapter!=destination:
		run.choose(destination)
	if id=="messages":
		_personal = true
	page = id
	_sync_sister_room()
	_sync_withdrawal()
	_layer.visible = page=="home"
	if page=="home":
		if _blockers.is_empty():
			for rect in ApartmentRoom.EXTERIOR_COLLISIONS + ApartmentRoom.PARTITION_COLLISIONS + ApartmentRoom.FURNITURE_COLLISIONS:
				_blockers.append(rect.grow(13))
		_sync_bedside()
		AudioSynth.play_music("apartment")
	else:
		($ApartmentLayer/Pixels as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
		if page=="menu" and intro_delay==0:
			AudioSynth.play_music("lobby")
	message_time = 0
	changed(run.chapter-1 if page=="chapters" else 0)
	grid = page=="chapters"
	if page=="settings":
		GameState.prefs.hint = ""

func _sync_withdrawal() -> void:
	_withdrawal = page=="home" and destination>=3 and not run.pills_taken and not run.pills_flushed
	AudioSynth.set_withdrawal(_withdrawal)
	_grade.set_shader_parameter("tremor",Vector2.ZERO)
	_grade.set_shader_parameter("relief",0.0)
	_relief = 0.0

func _sync_bedside() -> void:
	_room.enter(destination,run.look,run.fail_streak,run.lost_wager,run.pills_taken or run.pills_flushed)
	_update_zone()

func _available(id: String) -> bool:
	if id in ["pills","flush"]:
		return not run.pills_taken and not run.pills_flushed and (id=="pills" or destination==Campaign.COUNT)
	return true

func _decide(flush: bool) -> void:
	if page!="home" or not run.choose_pills(flush):
		return
	_sync_withdrawal()
	_sync_bedside()
	if flush:
		AudioSynth.play_sfx("splash",0.035,-5)
		_apartment_message = "Вода унесла капсулы. Впервые за ночь тихо."
	else:
		AudioSynth.play_sfx("gasp",0.03,-7)
		if GameState.prefs.lights:
			_relief = 0.42
		_apartment_message = "Звон стих. Я снова слышу дождь." if destination>=3 else "Я запила таблетку остывшим чаем."
	_apartment_message_time = 3.2
	changed()

func _sync_sister_room() -> void:
	var inside := page=="home" and _apartment_pos.x<488 and _apartment_pos.y<364
	if inside!=_in_sister_room:
		_in_sister_room = inside
		AudioSynth.set_muffled(inside)
		queue_redraw()

func _say(s: String) -> void:
	message = s
	message_time = 2.3

func _input(event: InputEvent) -> void:
	if leaving:
		return
	if page=="settings" and capturing(event):
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	var key := code(event)
	var action := ""
	if page=="home" and (event.is_action_pressed("interact") or key in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]):
		action = _interact_apartment()
	elif key==KEY_ESCAPE:
		match page:
			"menu": return
			"closet","phone","journal": action = "room"
			"awards","messages": action = "phone"
			"chapters": action = "return_chapters"
			"bonus": action = "back_diary"
			_: action = "menu"
	elif key==KEY_TAB and page in ["menu","home","chapters"]:
		action = "return_chapters" if page=="chapters" else "chapters"
	elif key>=KEY_1 and key<=KEY_6 and page=="chapters":
		action = "level_%d"%(key-KEY_1+1)
	elif key>=KEY_1 and key<=KEY_4 and page=="home":
		action = ["closet","phone","journal","play"][key-KEY_1]
	elif page=="home" and key in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
		# Walking must not move an invisible menu cursor onto a one-shot choice.
		return
	elif page=="journal" and key in [KEY_LEFT,KEY_RIGHT]:
		action = "prev_page" if key==KEY_LEFT else "next_page"
	elif page=="messages" and key in [KEY_LEFT,KEY_RIGHT,KEY_TAB]:
		action = "curator" if _personal else "personal"
	else:
		var previous_hover := hover
		var previous_cursor := cursor
		var previous_keyboard := keyboard
		action = command(event)
		if previous_hover!=hover or previous_cursor!=cursor or previous_keyboard!=keyboard:
			queue_redraw()
	if not action:
		return
	get_viewport().set_input_as_handled()
	if action not in ["pills","flush"]:
		AudioSynth.play_sfx("ui_blip",0.08,-4)
	_action(action)

func _start(number: int) -> void:
	leaving = true
	GameState.start_level(number-1,true)

func _action(id: String) -> void:
	queue_redraw()
	if page=="settings" and id not in ["menu","done"]:
		option_click(id)
		return
	if id.begins_with("level_"):
		destination = int(id.trim_prefix("level_"))
		if chapter_from=="home":
			if destination!=run.chapter:
				_apartment_message_time = 0
			run.choose(destination)
			_open("home")
		else:
			_start(destination)
		return
	if id.begins_with("wear_"):
		var look := id.trim_prefix("wear_")
		if run.wear(look):
			AudioSynth.play_sfx("pickup")
			_say("Образ выбран")
		else:
			_say("Не хватает $%d"%(Run.LOOKS[look][3]-run.wallet))
		return
	if id.begins_with("job_"):
		run.contract(int(id.trim_prefix("job_")))
		return
	match id:
		"quit":
			leaving = true
			GameState.close_game()
		"story":
			leaving = true
			GameState.start_new_campaign()
		"play": _start(destination)
		"pills","flush": _decide(id=="flush")
		"personal","curator":
			_personal = id=="personal"
			changed(0 if _personal else 1)
		"done": _open("menu")
		"return_chapters": _open(chapter_from)
		"room": _open("home")
		"wager": run.toggle_bet()
		"mix": run.selected_mix(run.mix+1)
		"listen": AudioSynth.scene_cue("memory")
		"prev_page","next_page":
			diary = posmod(diary-1+(-1 if id=="prev_page" else 1),Campaign.COUNT)+1
			changed()
		"back_diary": _open("journal")
		"replay_club":
			if diary==3 and run.completed(3):
				leaving = true
				GameState.journal_page = diary
				GameState.play_secret_club(true)
		"replay_film":
			leaving = true
			GameState.journal_page = diary
			GameState.play_cutscene("CS_01_B" if diary==1 else "CS_%02d"%diary,true)
		"bonus":
			if run.full_archive():
				AudioSynth.scene_cue("memory")
				_open("bonus")
		_: _open(id)

func _draw() -> void:
	buttons.clear()
	if page!="home": bar(0,0,1280,720,INK)
	match page:
		"chapters": _chapters()
		"help": _help()
		"home": _flat()
		"settings": options()
		"closet": _closet()
		"phone": _jobs()
		"messages": _messages()
		"awards": _awards()
		"journal": _journal()
		"bonus": _bonus()
		_: _menu()
	if run.save_failed:
		slab(374,679,550,36,HOT)
		text("Ошибка сохранения. Запись прогресса недоступна.",651,704,17,MILK,0)

func _menu() -> void:
	illustration("cover",Rect2(560,0,720,720))
	slab(-105,-6,620,734,INK,96)
	slab(507,-6,5,734,HOT,96)
	slab(516,-6,2,734,PINK,96)
	# Small equalizer, transport and tape counter use the same accents as the stages.
	for i in 14:
		var height := 9+floorf((sin(i*0.83+time*4)+1)*8)
		bar(73+i*6,55-height*0.5,3,height,MINT if i<10 else HOT)
	text("NEON & BLOOD",174,63,22,MINT,-1,PIXEL)
	draw_set_transform(Vector2(64,168),-0.045)
	text("VELVET",-4,6,99,Color("823258"))
	text("VELVET",0,0,99,MILK)
	text("CROWN",-3,95,103,Color("681F48"))
	text("CROWN",2,88,103,HOT)
	star(436,12,17,GOLD)
	draw_set_transform(Vector2.ZERO)
	var start := run.cleared==0 and destination==1
	var subtitle := Campaign.title(destination)
	if start:
		button("story","НАЧАТЬ ИСТОРИЮ",72,307,397,56,true,PINK,22)
	else:
		button("play",("ЕЩЁ РАЗ    " if run.completed(destination) else "ИГРАТЬ    ")+subtitle,72,307,397,56,true,PINK,19)
	button("chapters","ГЛАВЫ      /      TAB",72,375,396,46,false,MINT,19)
	button("home","КВАРТИРА",72,431,396,46,false,MINT,19)
	if not start:
		button("story","ИСТОРИЯ С НАЧАЛА",72,487,396,42,false,PINK,17)
	var shift := 51 if not start else 0
	button("help","КАК ИГРАТЬ",72,487+shift,187,42,false,PINK,16)
	button("settings","НАСТРОЙКИ",272,487+shift,196,42,false,PINK,16)
	button("quit","ВЫЙТИ",72,539+shift,396,42,false,PINK,16)
	text("F2     "+("МОНО" if run.mono else "НЕОН")+"       /       F11     ВЕСЬ ЭКРАН",77,679,16,MUTED)
	slab(875,623,419,63,Color("110D21EF"))
	text("$%d"%run.wallet,909,662,24,GOLD)
	text("АРХИВ     %02d / 12"%run.pages(),1232,662,19,MILK,1)
	if run.next_perk:
		slab(931,577,369,38,Color("110D21EF"))
		text("НА СТАРТЕ     "+Run.PERKS[run.next_perk][0],1232,603,16,MINT,1)

func _flat() -> void:
	text("КВАРТИРА РИН   //   ДО ГЛАВЫ %02d"%destination,22,42,16,MINT,-1,PIXEL)
	if _apartment_message_time>0:
		slab(320,16,600,38,Color("100D20E8")); text(_apartment_message,620,41,14,PINK,0,FACE,560)
	for id in ZONES:
		if _available(id):
			buttons[id] = _zone_rect(id)
	# HUD stays outside the centered apartment viewport.
	slab(1082,18,184,144,Color("100D20F2")); bar(1082,18,184,2,MINT)
	text("$%d"%run.wallet,1098,46,18,GOLD)
	text("ОБРАЗ · "+Run.LOOKS[run.look][0],1098,71,11,MINT,-1,FACE,152)
	text("ЗАКАЗ · "+Run.JOBS[run.job][0],1098,94,11,PINK,-1,FACE,152)
	text("ПАРИ · "+("$300 → $600" if run.wager_armed else "ВЫКЛ"),1098,117,11,GOLD,-1,FACE,152)
	text(Campaign.title(destination),1098,146,11,MILK,-1,FACE,152)
	slab(20,645,804,44,Color("100D20E8"))
	text(_home_prompt(),38,674,13,MINT if _in_sister_room else GOLD if _apartment_zone!="" else MUTED,-1,FACE,765)
	button("chapters","ГЛАВЫ  [TAB]",1082,624,184,34,false,PINK,12)
	button("menu","МЕНЮ  [ESC]",1082,670,184,34,false,MINT,12)

func _home_prompt() -> String:
	if _in_sister_room:
		return "Комната сестры. Здесь всё как в тот день, когда она ушла на последнюю репетицию."
	if _apartment_zone!="":
		return "["+GameState.prefs.label("interact")+"] "+_zone_label(_apartment_zone)+_zone_detail(_apartment_zone)
	if run.lost_wager:
		return "Ставка сгорела. [04] не любит промахов. Придётся отыграться."
	if run.fail_streak>=3:
		return "Опять не выдержала. Руки дрожат, но отступать некуда."
	var basics := "WASD / СТИК — ХОДИТЬ     ·     1–4 — БЫСТРЫЙ ВЫБОР"
	if run.pills_flushed:
		return basics+"     ·     Ясная голова. Кураж недоступен."
	if run.pills_taken:
		return basics+"     ·     В начале боя +3 к куражу"
	return basics+("     ·     Капсулы у кровати или раковина в ванной" if destination==6 else "     ·     Лекарство у кровати")

func _move_apartment(delta: float) -> void:
	var motion := Input.get_vector("move_left","move_right","move_up","move_down")
	_apartment_motion = Vector2.ZERO
	if motion.length_squared()<=0.01:
		return
	_apartment_facing = motion
	var start := _apartment_pos
	var travel := motion.normalized()*250.0*delta
	# Split long frames so the player cannot cross a wall in a single step.
	var steps := maxi(1,ceili(travel.length()/12.0))
	var step := travel/steps
	for i in steps:
		if step.x!=0 and not _apartment_blocked(_apartment_pos+Vector2(step.x,0)):
			_apartment_pos.x += step.x
		if step.y!=0 and not _apartment_blocked(_apartment_pos+Vector2(0,step.y)):
			_apartment_pos.y += step.y
	if start==_apartment_pos:
		return
	_apartment_motion = motion
	_sync_sister_room()
	_update_zone()

func _update_zone() -> void:
	var previous := _apartment_zone
	_apartment_zone = ""
	for id in ZONES:
		var radius := 37.0 if id in ["pills","flush"] else 46.0
		if _apartment_pos.distance_squared_to(ZONES[id]) < radius*radius and _available(id):
			_apartment_zone = id
			break
	if previous!=_apartment_zone:
		queue_redraw()
	if _apartment_zone=="phone" and not _phone_was_near:
		AudioSynth.play_sfx("sms",0.04,-9)
	_phone_was_near = _apartment_zone=="phone"

func _apartment_blocked(p: Vector2) -> bool:
	if p.x<322 or p.x>938 or p.y<128 or p.y>532: return true
	for obstacle in _blockers:
		if obstacle.has_point(p): return true
	return false

func _interact_apartment() -> String:
	if _apartment_zone=="": return ""
	if _apartment_zone=="phone":
		AudioSynth.play_sfx("sms")
		_apartment_message="КУРАТОР [04]: Новое предложение. Контракт или пари $300 → $600."
		_apartment_message_time=4.0
	return _apartment_zone

func _zone_label(id: String) -> String:
	if id=="pills":
		return "Выпить последнюю дозу" if destination==6 else "Принять лекарство"
	if id=="flush":
		return "Смыть таблетки в раковину"
	return {"closet":"Гардероб — сменить образ","phone":"Телефон — контракты и пари","journal":"Тетрадь — изучить улики","play":"Выйти на дело"}.get(id,"")

func _zone_detail(id: String) -> String:
	if id=="journal": return "   (%d/12)"%run.pages()
	if id=="flush": return "   ·   Без куража"
	if id=="pills": return "   ·   +3 к куражу в начале боя"
	return ""

func _zone_rect(id: String) -> Rect2:
	return ApartmentRoom.OBJECTS.get(id,Rect2())

func _help() -> void:
	var cfg := GameState.prefs
	text("КАК ИГРАТЬ",81,91,47)
	text("NEON & BLOOD     /     01–06",1192,85,23,PINK,1,PIXEL)
	var bindings := [
		["Ход",cfg.label("move_up")+cfg.label("move_left")+cfg.label("move_down")+cfg.label("move_right")+"   /   Стрелки"],
		["Прицел", "Мышь"],["Огонь или удар", cfg.label("attack")],
		["Бросить предмет",cfg.label("throw_weapon")],["Сильный удар",cfg.label("strong")],
		["Взять, добить, открыть",cfg.label("interact")+"   /   Пробел"],
		["Кураж",cfg.label("rush")],["Дальний обзор",cfg.label("look_ahead")],
		["Заново",cfg.label("restart")],["Пауза","Esc"]]
	for i in bindings.size():
		var y := 156+44*i
		text(bindings[i][0],84,y,20,MUTED)
		text(bindings[i][1],570,y,20,MILK,1,FACE,234)
		bar(84,y+13,487,1,BORDER)
	var actions := [
		["01    СЛУЖЕБНЫЙ ВХОД","Разгонись, чтобы открыть дверь и сбить охрану. Сильным ударом можно проломить треснувшие доски."],
		["02    КОПИ АДРЕНАЛИН","Чередуй приёмы в серии. Когда шкала заполнится, включи кураж и получай вдвое больше очков за цели."],
		["03    СЛЕДИ ЗА КАРТОЙ","Розовым отмечена охрана, жёлтым — улики. Код от сейфа у босса. Шумный взлом привлечёт охрану. Выход отмечен мятным."],
		["04    ЕЩЁ ДУБЛЬ","Только после победы можно выбрать перк. Открой телефон в квартире для контрактов и пари."]]
	for i in actions.size():
		var y := 156+i*116
		text(actions[i][0],651,y,21,MINT)
		para(actions[i][1],651,y+32,536,17)
	var extra := "Shift — дальний обзор" if cfg.bound.look_ahead==KEY_SHIFT else cfg.label("look_ahead")+" — дальний обзор"
	text(extra+"      /      F2 — палитра      /      F11 — весь экран",86,659,17,MUTED)
	button("menu","НАЗАД",909,617,267,52,true)

func _bonus() -> void:
	illustration("singer",Rect2(0,0,720,720))
	slab(648,-6,688,736,INK,65)
	text("АРХИВ    /    12 ИЗ 12",759,126,20,MINT)
	text("Поле на обороте",757,200,39,MILK)
	para("Все листы на месте. На обороте последнего — слова, выведенные её почерком.",758,262,437,21,MUTED)
	para("«Если однажды у нас появится своя студия, пусть у неё будут большие окна. И первый урок бесплатный. Совсем бесплатный, слышишь?»",758,405,437,22,PINK)
	button("back_diary","К ТЕТРАДИ",755,616,434,48,true)

func _closet() -> void:
	panel(104,38,1072,646)
	text("ГАРДЕРОБ",148,113,44,MILK)
	text("$%d"%run.wallet,1126,110,27,MINT,1)
	text("Образ остаётся навсегда. Подходящий перк даёт 4 деления куража на старте.",150,149,17,MUTED)
	for i in Run.LOOKS.size():
		var id: String = Run.LOOKS.keys()[i]
		var row: Array = Run.LOOKS[id]
		var pos := Vector2(150+(i%2)*501,180+(i/2)*132)
		var active := (keyboard and cursor==i) or (not keyboard and hover=="wear_"+id)
		buttons["wear_"+id] = Rect2(pos,Vector2(480,115))
		bar(pos.x,pos.y,480,115,Color("392641") if active else PANEL)
		bar(pos.x,pos.y,480,4,MINT if active else BORDER)
		slab(pos.x+17,pos.y+18,26,77,Color(row[1]),8)
		slab(pos.x+15,pos.y+55,30,12,Color(row[2]),4)
		text(row[0],pos.x+70,pos.y+38,20,MILK)
		var status := "НАДЕТО" if run.look==id else "ВЫБРАТЬ" if id in run.owned else "КУПИТЬ   $%d"%row[3]
		text(status,pos.x+459,pos.y+38,15,MINT if id in run.owned else GOLD,1)
		para(row[4],pos.x+70,pos.y+59,390,15,MUTED)
		text("%s   /   %s"%[Run.PERKS[Run.DUOS[id][0]][0],Run.PERKS[Run.DUOS[id][1]][0]],pos.x+70,pos.y+105,13,MINT)
	button("room","В КВАРТИРУ",148,599,273,47,true)
	if message_time>0:
		text(message,1101,633,20,HOT,1)

func _jobs() -> void:
	panel(61,29,1158,661)
	text("ТЕЛЕФОН",111,103,42,MILK)
	text(Campaign.title(run.chapter),365,97,19,PINK)
	text("$%d"%run.wallet,1154,103,32,MINT,1)
	text("КОНТРАКТЫ",112,162,22,MINT)
	text("Выбор сразу сохранится",641,160,16,MUTED,1)
	for i in Run.JOBS.size():
		var y := 194+i*91
		var job: Array = Run.JOBS[i]
		var subtitle := "    "+"I".repeat(1+run.job_level(i)) if i else ""
		button("job_"+str(i),job[0].to_upper()+subtitle,112,y,368,42,i==run.job,MINT,17)
		text("+$%d"%run.job_fee(i) if i>0 else "—",641,y+28,19,GOLD,1)
		para(run.job_text(i),114,y+68,552,16,MUTED)
	bar(688,142,2,428,BORDER)
	text("РЕЖИМ ВЫЛАЗКИ",735,162,22,MINT)
	var mix: Array = Run.MIXES[run.mix]
	button("mix",mix[0].to_upper()+("    +$%d"%mix[2] if mix[2] else ""),735,194,406,48,false,PINK,18)
	para(mix[1],735,273,404,17)
	text("Нажми, чтобы сменить режим",735,339,15,MUTED)
	text("ПАРИ    /    ОДИН ЗАХОД",735,402,21,MINT)
	button("wager","ОТМЕНИТЬ ПАРИ" if run.wager_armed else "ПОСТАВИТЬ   $300" if run.wallet>=300 else "НУЖНО   $300",735,423,406,44,run.wager_armed,GOLD,17)
	para("$300 спишутся у двери в холл. За ранг A, A+ или S вернётся $600. При поражении или рестарте ставка сгорает.",735,499,406,16,MUTED)
	button("messages","СООБЩЕНИЯ",111,603,317,47,false,MINT,17)
	button("awards","НАГРАДЫ",463,603,292,47,false,MINT,17)
	button("room","В КВАРТИРУ",791,603,351,47,true,MINT,17)

func _personal_messages() -> Array:
	var lines := []
	if destination<=2:
		lines.append(["ЛИЗА    /    16:42","Рин, тебя уже неделю нет на парах, декан спрашивал. Отпишись, пожалуйста."])
	lines.append(["ПСИХИАТР    /    17:30","Выписал мягкое успокоительное, курьер привезёт вечером. Постарайся поспать."])
	lines.append(["ДОСТАВКА    /    21:57","Пакет оставлен у двери. Отправитель: [СКРЫТО]."])
	if destination>=3:
		lines.append(["ПСИХИАТР    /    00:31","Рин, кто-то переоформил твой рецепт и отменил визит! Перезвони мне, эти капсулы нельзя пить!"])
	return lines

func _curator_messages() -> Array:
	var lines := [
		["04     22:04","Вход в Pink Step с торца. Забери бумаги у менеджера. Не задерживайся."],
		["ВЫ    22:06","Зачем тебе её бумаги?"],
	]
	if run.chapter>1:
		lines = [["04   /   "+Campaign.title(run.chapter),Campaign.BRIEF[run.chapter-1]],["ВЫ","Откуда ты всё это знаешь?" if run.chapter<=3 else "Покажи мне, что ещё ты скрываешь."]]
		if run.completed(run.chapter):
			lines.append(["04    /    ПОСЛЕ ВЫЛАЗКИ",Campaign.BRIEF[run.chapter] if run.chapter<Campaign.COUNT else "Сообщение не доставлено. Абонент недоступен."])
	elif run.completed(1):
		lines.append(["04    23:17","Удали копию. В Afterglow тебя уже ждут. У входа патруль." if run.recording else "В Afterglow тебя уже ждут. Охрана патрулирует зал."])
	if run.saved_demo:
		lines.append(["ЧЕРНОВИК СЕСТРЫ","Три дубля на разных кассетах. Спрятала их отдельно. Если пропаду, собери песню."])
	return lines

func _messages() -> void:
	panel(125,40,1030,636)
	text("СООБЩЕНИЯ",177,116,36,MILK)
	button("personal","ЛИЧНЫЕ",524,78,180,48,_personal,MINT,17)
	button("curator","КУРАТОР [04]",722,78,222,48,not _personal,PINK,17)
	text("←   /   →",1097,109,18,MUTED,1)
	var lines := _personal_messages() if _personal else _curator_messages()
	for i in lines.size():
		var y := 155+i*(134 if _personal else 103)
		var reply := not _personal and i==1
		var warning := _personal and destination>=3 and i==2
		var x := 310 if reply else 178
		var w := 914 if _personal else 778
		var h := 116 if _personal else 92
		var tint := HOT if warning else MINT if reply or _personal else PINK
		if _personal and "ДОСТАВКА" in lines[i][0]:
			tint = GOLD
		slab(x,y,w,h,Color("3B1A32") if warning else Color("352644") if reply else PANEL,8)
		slab(x,y,4,h,tint,8)
		text(lines[i][0],x+29,y+29,15,tint)
		para(lines[i][1],x+29,y+(63 if _personal else 54),w-57,19 if _personal else 17)
	button("phone","К ТЕЛЕФОНУ",177,589,296,46,true,MINT,17)
	if run.recording or run.saved_demo:
		button("listen","ПОСЛУШАТЬ МОТИВ",681,589,411,46,false,MINT,17)

func _awards() -> void:
	panel(132,60,1016,591)
	text("КОЛЛЕКЦИЯ",180,138,42,MILK)
	for i in Run.AWARDS.size():
		var x := 181+471*(i%2)
		var y := 189+118*(i/2)
		var won: bool = run.trophies&(1<<i) != 0
		bar(x,y,442,100,PANEL)
		star(x+37,y+39,21,GOLD if won else BORDER)
		text(Run.AWARDS[i][0] if won else "???",x+75,y+37,20,MINT if won else MUTED)
		para(Run.AWARDS[i][1],x+75,y+67,351,15,MUTED)
	button("phone","К ТЕЛЕФОНУ",181,568,291,45,true,MINT,18)

func _journal() -> void:
	_journal_finds = run.finds
	_journal_cleared = run.cleared
	panel(133,58,1014,607)
	text("ТЕТРАДЬ СЕСТРЫ",175,137,40,MILK)
	var number: int = diary
	text(Campaign.title(number),178,194,20,PINK)
	text("УЛИКИ    %02d / 12"%run.pages(),1090,146,18,MUTED,1)
	text("←     %02d   /   06     →"%number,1101,194,18,MUTED,1)
	var notes := Campaign.notes(number)
	for i in 2:
		var y := 249+i*151
		var found: bool = run.has_page(number,i)
		text(notes[i].title if found else "Запись закрыта",177,y+16,23,MINT if found else MUTED)
		para(notes[i].body if found else Campaign.HIDING[number-1][i],177,y+57,916,18)
	var club := number==3 and run.completed(3)
	button("room","В КВАРТИРУ",175,574,177 if club else 233,49,true,MINT,16)
	button("prev_page","<   НАЗАД",368 if club else 433,574,129 if club else 160,49,false,PINK,16)
	button("next_page","ДАЛЬШЕ   >",513 if club else 613,574,137 if club else 161,49,false,PINK,16)
	if run.full_archive():
		button("bonus","ПОСЛЕДНИЙ ЛИСТ",793,80,290,31,false,GOLD,14)
	if club:
		button("replay_film","СООБЩЕНИЕ",666,574,173,49,false,PINK,16)
		button("replay_club","ВСТРЕЧА В КЛУБЕ",855,574,233,49,false,MINT,16)
	elif run.completed(number):
		button("replay_film","СМОТРЕТЬ СЦЕНУ",802,574,286,49,false,PINK,16)


func _chapters() -> void:
	bar(0,0,1280,720,Color("100D20F8"))
	text("ГЛАВЫ",79,92,50)
	text("VELVET CROWN   /   SIDE A + B",1200,85,23,PINK,1,PIXEL)
	var selected := 0
	var num_done := 0
	for i in Campaign.COUNT:
		if run.completed(i+1):
			num_done += 1
		var pos := Vector2(79+382*(i%3),132+(i/3)*223)
		var id := "level_%d"%(i+1)
		var focus := (keyboard and cursor==buttons.size()) or (not keyboard and hover==id)
		buttons[id] = Rect2(pos,Vector2(355,200))
		if focus:
			selected = i+1
		draw_set_transform(pos)
		var accent := Color(Campaign.ACCENTS[i])
		if focus:
			bar(-5,6,355,198,HOT)
		bar(0,0,355,198,MILK if focus else Color("382940"))
		bar(4,4,347,190,Color("261C33") if focus else Color("171327"))
		bar(14,14,327,72,accent)
		bar(14,82,327,4,MILK)
		text("%02d"%(i+1),26,62,42,INK,-1,PIXEL)
		bar(89,24,2,49,INK)
		text(Campaign.NAMES[i].to_upper(),106,46,25,INK)
		text(Campaign.PLACES[i],106,70,16,INK)
		# Cassette reels spin only under the cursor. Evidence appears as two tabs.
		bar(66,97,223,52,Color("100E1A"))
		bar(124,108,106,30,Color("583954"))
		bar(151,108,53,30,Color("C28877"))
		for j in 2:
			var center := Vector2(95+j*165,123)
			draw_circle(center,21,accent)
			draw_circle(center,16,INK)
			for k in 6:
				var dir := Vector2.UP.rotated(k*PI/3-time*0.81 if focus else k*PI/3)
				draw_line(center+dir*7,center+dir*17,MILK,3.5)
			draw_circle(center,5,accent)
			bar(302+j*17,110,12,22,GOLD if run.has_page(i+1,j) else BORDER)
		for k in 6:
			bar(26,106+6*k,25,2,BORDER)
		bar(15,156,325,1,BORDER)
		text("ПРОЙДЕНО" if run.completed(i+1) else "СЛЕДУЮЩАЯ" if run.next_stop()==i+1 else "НОВАЯ",23,181,15,MINT if run.completed(i+1) else MUTED)
		text(("%s   %05d"%[run.ranks[i],run.records[i]]) if run.records[i] else "—",331,183,21,accent,1,PIXEL)
		draw_set_transform(Vector2.ZERO)
	var pick := selected if selected else run.chapter
	para(Campaign.BRIEF[pick-1],81,594,748,19,Color(Campaign.ACCENTS[pick-1]))
	var time_ms: int = run.best_times[pick-1]
	var time_label := ("       /       Рекорд времени   "+clock(time_ms*0.001)+".%02d"%((time_ms%1000)/10)) if time_ms else ""
	text(("1–6    Взять кассету" if chapter_from=="home" else "1–6    Начать главу")+"      /      Пройдено %d из 6"%num_done+time_label,81,672,17,MUTED)
	button("return_chapters","НАЗАД",900,606,291,52,true,MINT,18)
