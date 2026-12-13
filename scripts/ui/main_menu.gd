extends "res://scripts/ui/neon_ui.gd"

const Run := preload("res://scripts/pink_step/run.gd")
const Campaign := preload("res://scripts/pink_step/campaign.gd")

var page := "menu"
var chapter_from := "menu"
var message := ""
var message_time := 0.0
var leaving := false
var diary := 1
var run: Run
var destination := 1
var intro_delay := 2

func _ready() -> void:
	super._ready()
	run = GameState.run
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	diary = GameState.journal_page
	destination = run.chapter
	if run.completed(destination) and run.next_stop():
		destination = run.next_stop()
	_open(GameState.menu_page)
	GameState.menu_page = "menu"
	AudioSynth.shock(0)

func _process(delta: float) -> void:
	# Start once the title is on screen, after first-frame imports.
	if intro_delay>0 and not leaving:
		intro_delay -= 1
		if intro_delay==0:
			AudioSynth.play_music("lobby")
			AudioSynth.set_muffled(false)
	time += delta
	message_time = maxf(0,message_time-delta)
	queue_redraw()

func _open(id: String) -> void:
	if id=="chapters":
		chapter_from = page
	if id=="journal" and page=="home":
		diary = run.chapter
	if id=="home" and page=="menu" and run.chapter!=destination:
		run.choose(destination)
	page = id
	message_time = 0
	changed(run.chapter-1 if page=="chapters" else 0)
	grid = page=="chapters"
	if page=="settings":
		GameState.prefs.hint = ""

func _say(s: String) -> void:
	message = s
	message_time = 2.3

func _input(event: InputEvent) -> void:
	if leaving:
		return
	if page=="settings" and capturing(event):
		get_viewport().set_input_as_handled()
		return
	var key := code(event)
	var action := ""
	if key==KEY_ESCAPE:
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
	elif page=="journal" and key in [KEY_LEFT,KEY_RIGHT]:
		action = "prev_page" if key==KEY_LEFT else "next_page"
	else:
		action = command(event)
	if not action:
		return
	get_viewport().set_input_as_handled()
	AudioSynth.play_sfx("ui_blip",0.08,-4)
	_action(action)

func _start(number: int) -> void:
	leaving = true
	GameState.start_level(number-1)

func _action(id: String) -> void:
	if page=="settings" and id not in ["menu","done"]:
		option_click(id)
		return
	if id.begins_with("level_"):
		destination = int(id.trim_prefix("level_"))
		if chapter_from=="home":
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
	bar(0,0,1280,720,INK)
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
	_apartment_room()
	slab(641,-8,702,736,INK,76)
	slab(630,-8,6,736,MINT,76)
	text("00    /    ДО ВЫЕЗДА",756,74,20,MINT,-1,PIXEL)
	text("$%d"%run.wallet,1210,76,27,GOLD,1)
	text("КВАРТИРА",752,138,51)
	text(Campaign.title(destination),754,196,24,PINK)
	para(Campaign.BRIEF[destination-1],755,230,457,17,MUTED)
	button("play","4     ВЫЙТИ НА ДЕЛО",749,306,448,52,true,MINT,20)
	button("chapters","TAB     СМЕНИТЬ ГЛАВУ",749,371,448,44,false,PINK,17)
	button("closet","1     ГАРДЕРОБ",749,427,448,44,false,PINK,17)
	button("phone","2     ТЕЛЕФОН И КОНТРАКТЫ",749,483,448,44,false,PINK,17)
	button("journal","3     ТЕТРАДЬ СЕСТРЫ     %02d / 12"%run.pages(),749,539,448,44,false,PINK,17)
	button("menu","В МЕНЮ",749,616,448,44,false,MINT,17)
	slab(-20,524,632,150,DIM,17)
	text(Run.LOOKS[run.look][0],49,562,21,MILK)
	text("ПАРИ   $300" if run.wager_armed else "",557,562,18,GOLD,1)
	text(Run.JOBS[run.job][0]+"     /     "+Run.MIXES[run.mix][0],49,603,18,PINK)
	var perk := "ВЫБОР ПЕРКА ПОСЛЕ ПОБЕДЫ"
	if run.next_perk:
		perk = "ПЕРК    "+Run.PERKS[run.next_perk][0]+("    /    +4 К КУРАЖУ" if run.matched(run.next_perk) else "")
	text(perk,49,642,16,MINT)

func _apartment_room() -> void:
	# Top-down room map: window, bed, wardrobe, keepsake desk, phone and record player.
	bar(0,0,641,720,Color("080914"))
	bar(18,18,605,658,Color("39263A"))
	bar(18,18,605,12,Color("100E20")); bar(18,18,605,4,MINT)
	bar(18,18,12,658,Color("100E20")); bar(18,18,4,658,PINK)
	bar(611,18,12,658,Color("100E20")); bar(619,18,4,658,MINT)
	bar(18,662,180,14,Color("100E20")); bar(296,662,327,14,Color("100E20"))
	for x in range(38,605,28): bar(x,34,1,620,Color("E48A9C",0.20))
	for y in range(45,655,56):
		for x in range(39+(int(y/56)%2)*14,605,56): bar(x,y,25,1,Color("E48A9C",0.12))
	# Rainy window and distant neon towers.
	bar(76,38,327,92,Color("11152A")); bar(76,38,327,6,Color("8C6177"))
	bar(236,44,3,80,Color("756485")); bar(386,44,3,80,Color("756485"))
	for i in 23:
		var x := 88+i*13; var h := 12+(i*19)%54
		bar(x,124-h,7,h,Color("30254A"))
		if i%3==0: bar(x+2,126-h,2,3,MINT)
	for i in 18: bar(91+(i*47)%300,52+(i*31)%68,1,7,Color("83D8E7",0.48))
	text("ОКНО / ДОЖДЬ",403,61,13,Color("C7A9C7"),1,PIXEL)
	# Bed with pink blanket.
	bar(49,171,211,179,Color("171323")); bar(56,178,197,164,Color("4A344D"))
	bar(63,185,183,31,Color("E5CDD0")); bar(63,221,183,112,Color("49304C")); bar(63,221,75,112,Color("9A416C"))
	# Wardrobe: yellow coat and fox mask.
	bar(49,389,130,169,Color("171323")); bar(57,397,114,153,Color("32253D"))
	bar(82,425,65,91,Color("D99D31")); bar(88,431,53,79,Color("F0B33E")); bar(101,443,27,51,Color("33263E"))
	bar(103,445,8,4,Color("F1E5DA")); bar(120,445,8,4,Color("F1E5DA")); text("МАСКА",174,551,12,MINT,1,PIXEL)
	# Desk, laptop and Aya's framed picture.
	bar(431,171,154,119,Color("171323")); bar(440,179,136,102,Color("705443"))
	bar(460,199,78,51,Color("171323")); bar(466,205,66,39,Color("263348")); bar(471,211,56,2,MINT)
	bar(548,194,22,29,Color("35263C")); bar(551,197,16,21,Color("D58FA8")); draw_circle(Vector2(559,207),4,Color("171323"))
	text("УГОЛОК АИ",575,306,13,PINK,1,PIXEL)
	# Phone and tea table; the existing menu actions lead to these hub functions.
	bar(381,337,196,105,Color("171323")); bar(389,345,180,89,Color("765255"))
	bar(411,365,90,43,Color("171323")); bar(416,370,80,33,Color("33283C")); text("SMS",487,393,12,MINT,1,PIXEL)
	draw_circle(Vector2(535,390),10,Color("E9D1AF")); draw_circle(Vector2(535,390),6,Color("633846"))
	# Record player / kitchenette and threshold.
	bar(444,481,141,148,Color("171323")); bar(451,488,127,134,Color("47515A"))
	bar(459,498,111,49,Color("272B3D")); draw_circle(Vector2(513,522),18,Color("15121F")); draw_circle(Vector2(513,522),4,MINT)
	bar(460,561,108,5,Color("BF8793")); bar(460,580,108,5,Color("BF8793"))
	bar(198,661,98,5,MINT); text("ВЫХОД",212,651,13,MINT,1,PIXEL)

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
		["01    СЛУЖЕБНЫЙ ВХОД","За дверью начинается бой. Подбери предмет. Разгонись, чтобы выбить дверь и сбить тех, кто за ней."],
		["02    ДЕРЖИ РИТМ","Чередуй приёмы в серии. За восемь делений включай кураж. Очки за цели удвоятся."],
		["03    СЛЕДИ ЗА КАРТОЙ","Розовые точки — охрана, жёлтые — улики. После зачистки вернись к мятной отметке у входа."],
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

func _messages() -> void:
	panel(158,45,964,623)
	text("04    /    СООБЩЕНИЯ",213,119,36,MILK)
	var lines := [
		["04     22:04","Вход в Pink Step с торца. Забери бумаги у менеджера. Не задерживайся."],
		["ВЫ    22:06","Зачем тебе её бумаги?"],
	]
	if run.chapter>1:
		lines = [["04   /   "+Campaign.title(run.chapter),Campaign.BRIEF[run.chapter-1]],["ВЫ","Откуда ты всё это знаешь?" if run.chapter<=3 else "Покажи мне, что ещё ты скрываешь."]]
		if run.completed(run.chapter):
			lines.append(["04    /    ПОСЛЕ ВЫЛАЗКИ",Campaign.BRIEF[run.chapter] if run.chapter<Campaign.COUNT else "Сообщение не доставлено. Абонент недоступен."])
	elif run.completed(1):
		lines.append(["04    23:17","Удали копию. Тебе хватит адреса. Клуб Afterglow, служебный вход." if run.recording else "Следующий адрес — Afterglow. Копия уже никому не нужна."])
	if run.saved_demo:
		lines.append(["ЧЕРНОВИК СЕСТРЫ","Три дубля на разных кассетах. Спрятала их отдельно. Если пропаду, собери песню."])
	for i in lines.size():
		var y := 146+i*100
		var x := 379 if i==1 else 214
		slab(x,y,678,88,PANEL if i!=1 else Color("352644"),8)
		text(lines[i][0],x+24,y+24,14,MINT if i==1 else PINK)
		para(lines[i][1],x+24,y+49,628,17)
	button("phone","К ТЕЛЕФОНУ",213,583,296,46,true,MINT,17)
	if run.recording or run.saved_demo:
		button("listen","ПОСЛУШАТЬ МОТИВ",622,583,411,46,false,MINT,17)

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
	button("room","В КВАРТИРУ",175,574,233,49,true,MINT,16)
	button("prev_page","<   НАЗАД",433,574,160,49,false,PINK,16)
	button("next_page","ДАЛЬШЕ   >",613,574,161,49,false,PINK,16)
	if run.full_archive():
		button("bonus","ПОСЛЕДНИЙ ЛИСТ",793,80,290,31,false,GOLD,14)
	if run.completed(number):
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
