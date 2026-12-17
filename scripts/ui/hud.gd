extends CanvasLayer

signal restart_requested
signal menu_requested
signal pause_toggled(is_paused: bool)
signal scorecard_continued

const UI := preload("res://scripts/ui/neon_ui.gd")
const Campaign := preload("res://scripts/pink_step/campaign.gd")
const Run := preload("res://scripts/pink_step/run.gd")
const Ink := UI.INK
const Milk := UI.MILK
const Hot := UI.HOT
const Mint := UI.MINT
const Gold := UI.GOLD
const Pink := UI.PINK
const Muted := UI.MUTED
const Border := UI.BORDER
const Dark := Color("100D20EE")

var ui := UI.new()
var _scorecard_overlay := UI.new()
var _pause_overlay := UI.new()
var _death_overlay := UI.new()
var _clue_modal := UI.new()
var _clue_open := false
var _world
var _mode := "play"
var _level := ""
var _health := 0
var _capacity := 0
var _alive := 0
var _total := 0
var _found := 0
var _pages := 0
var _equipment := "katana"
var _rounds := -1
var _combo := 0
var _prompt := ""
var _toast := ""
var _toast_time := 0.0
var _damage := 0.0
var _card := {}
var _clue := {}
var _waiting := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ui.name = "Readout"
	add_child(ui)
	ui.draw.connect(_draw_status)
	for overlay in [_scorecard_overlay,_pause_overlay,_death_overlay,_clue_modal]:
		add_child(overlay)
		overlay.hide()
	_scorecard_overlay.name = "Scorecard"
	_scorecard_overlay.draw.connect(_draw_card)
	_pause_overlay.draw.connect(_draw_pause)
	_death_overlay.draw.connect(_draw_death)
	_clue_modal.draw.connect(_draw_clue)

func setup(world: Node) -> void:
	_world = world

func _process(delta: float) -> void:
	if not _world:
		return
	if _mode=="play":
		_toast_time -= delta
		_damage = maxf(0,_damage-delta*4.2)
		ui.queue_redraw()
	else:
		_top().queue_redraw()

func _top() -> UI:
	match _mode:
		"pause","settings": return _pause_overlay
		"dead": return _death_overlay
		"clue": return _clue_modal
		"score": return _scorecard_overlay
	return ui

func _change(next: String) -> void:
	_mode = next
	_clue_open = next=="clue"
	ui.visible = next=="play"
	_pause_overlay.visible = next in ["pause","settings"]
	_scorecard_overlay.visible = next=="score"
	_clue_modal.visible = _clue_open
	_death_overlay.visible = next=="dead"
	_top().changed()
	get_tree().paused = next in ["pause","settings","score","clue"]
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if next=="play" else Input.MOUSE_MODE_VISIBLE
	if next!="dead" and next!="score":
		pause_toggled.emit(next!="play")

func _input(event: InputEvent) -> void:
	if not _world or _waiting:
		return
	_world._player.observe_input(event)
	if _mode=="settings" and _pause_overlay.capturing(event):
		get_viewport().set_input_as_handled()
		return
	var k := UI.code(event)
	if event.is_action_pressed("restart") and _mode!="settings":
		_action("restart")
		return
	if _mode=="play":
		if event.is_action_pressed("pause") or event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_START:
			get_viewport().set_input_as_handled()
			set_pause_visible(true)
		return
	if k==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		match _mode:
			"pause","clue": _change("play")
			"settings": _change("pause")
			"dead","score": _action("menu")
		return
	if _mode=="clue" and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close_clue_modal()
		return
	if _mode=="score":
		if k in [KEY_1,KEY_2,KEY_3]:
			_action("perk_"+str(k-KEY_1))
			return
		if k==KEY_TAB:
			_action("reroll")
			return
	if _mode=="dead" and k in [KEY_ENTER,KEY_SPACE]:
		_action("restart")
		return
	var command := _top().command(event)
	if command:
		_action(command)

func _action(id: String) -> void:
	get_viewport().set_input_as_handled()
	if _mode=="settings":
		if id=="done":
			_change("pause")
		else:
			_pause_overlay.option_click(id)
		return
	if id.begins_with("perk_"):
		if _mode=="score" and GameState.run.offers:
			GameState.run.pick(id.trim_prefix("perk_").to_int())
			_scorecard_overlay.changed()
			AudioSynth.play_sfx("pickup")
		return
	match id:
		"restart","menu","continue","home":
			_waiting = true
			get_tree().paused = false
			match id:
				"restart": restart_requested.emit()
				"menu": menu_requested.emit()
				"continue": scorecard_continued.emit()
				"home": GameState.go_to_main_menu("home")
		"resume": _change("play")
		"options": _change("settings")
		"reroll":
			if _mode=="score" and GameState.run.reroll():
				_scorecard_overlay.changed()
				AudioSynth.play_sfx("clue")
		"palette": GameState.run.toggle_palette()

func set_level_info(code: String,level_name: String) -> void:
	_level = code+"   /   "+level_name.to_upper()

func set_hp(hp_val: int,max_hp: int) -> void:
	_health = hp_val
	_capacity = max_hp

func flash_damage() -> void:
	_damage = 1.0

func set_enemies_remaining(alive: int,total: int) -> void:
	_alive = alive
	_total = total

func set_clues_count(found: int,total: int) -> void:
	_found = found
	_pages = total

func set_weapon(weapon_id: String,ammo: int) -> void:
	_equipment = "katana" if weapon_id=="fists" and not GameState.run.settled else weapon_id
	_rounds = ammo

func set_combo(value: int) -> void:
	_combo = value

func set_prompt(txt: String) -> void:
	_prompt = txt

func show_curator_toast(msg: String,duration:=2.9) -> void:
	_toast = msg
	_toast_time = duration

func show_clue_modal(data: Dictionary) -> void:
	_clue = data
	_change("clue")

func close_clue_modal() -> void:
	if _clue_open:
		_change("play")

func show_death() -> void:
	_change("dead")

func set_pause_visible(vis: bool) -> void:
	_change("pause" if vis else "play")

func show_scorecard(score: int,rank: String,clear_time: float,max_combo: int,clues: int,total: int) -> void:
	_card = {"score":score,"rank":rank,"time":clear_time,"peak":max_combo,"clues":clues,"total":total}
	_change("score")

const ICONS := {
	"katana": ["               #","            ###","         ###+","    + ###++","    +##+","  ++ +","++"],
	"pistol": ["   #       #", "  ###########", "  +++++++++++", "   ###  #", "   ##+++","  ###","  ++#"],
	"shotgun": ["               #","      ###########","   ####++++++"," +++++ #","#++  ++","++"],
	"smg": ["    ###  #", "  ###########", "  ++++++++####+", "   ##  # #", "  ##+++  ##", "  ++     ##","         ++"],
	"fists": ["    ## ##"," ## ## ## ##"," ## ## ## ##"," +++++++++++","   #### +###","   #######","    +++++"],
	"mic_stand": ["            ##","           ####","         ++ ##","       ##","     ##","   ##"," ++"],
	"mirror_shard": ["              #","          ##+#","       ###++#","     #####","    ++#","  ++"," ++"],
	"bottle": ["             ++","           ###","      ######","    ##++###","  ####++#","   ####","    ##"]
}

func _draw_equipment(mono: bool) -> void:
	var accent := Muted if mono else Mint
	var glyph: Array = ICONS[_equipment]
	for row in glyph.size():
		var line: String = glyph[row]
		for x in line.length():
			if line[x] != " ":
				ui.bar(32+x*3,64+row*3,3,3,Milk if line[x]=="#" else accent)
	var gear: Dictionary = LevelData.WEAPONS[_equipment]
	var count: int = gear.ammo if gear.ammo<=8 else 1
	var width := 175 if _rounds<0 else 137-count*6
	ui.text(str(gear.name).to_upper(),90,81,16,Milk,-1,UI.FACE,width)
	if _rounds < 0:
		return
	var tint := Milk if mono else (Hot if _rounds<=2 else Gold)
	for i in count:
		var x := 227-(count-1-i)*6
		var col := tint if i<_rounds else Border
		ui.bar(x+1,65,2,3,col)
		ui.bar(x,68,4,10,col)
		ui.bar(x,79,4,2,col)
	ui.text("%02d"%_rounds,268,83,21,tint,1)

func _draw_status() -> void:
	if not _world or _mode!="play":
		return
	var r := GameState.run
	var player: CharacterBody2D = _world._player
	var mint := Milk if r.mono else Mint
	if _damage>0:
		ui.draw_rect(Rect2(0,0,1280,720),Color(Hot,0.64*_damage),false,12)
	ui.slab(20,18,260,80,Dark)
	ui.slab(20,96,260,3,Hot,1)
	ui.heart(36,29,_health>0,4)
	if _world.surrender:
		ui.text("ОРУЖИЕ НА ПОЛУ",36,83,16,mint)
	else:
		_draw_equipment(r.mono)
	ui.slab(1000,18,260,80,Dark)
	var upstairs: bool = _world.floor_index==1
	var split: bool = not _world.stairs.is_empty()
	ui.text("ЭТАЖ %d"%(_world.floor_index+1) if split else "ОСТАЛОСЬ",1017,48,15,Muted)
	ui.text("%02d"%(_world.downstairs_left if split and not upstairs else _alive),1139,49,19,Milk,1)
	ui.text("УЛИКИ",1157,48,14,Muted)
	ui.text("%d/%d"%[_found,_pages],1247,48,16,Milk,1)
	if _world._exit_active or (split and not upstairs and not _world.downstairs_left):
		var leave: bool = _world._exit_active and not upstairs
		ui.text("К ВЫХОДУ" if leave else ("ВНИЗ" if upstairs else "НА ЭТАЖ 2"),1017,81,18,mint)
		var axis := player.position.direction_to(_world._exit_rect.get_center() if leave else _world.stairs[_world.floor_index])
		var tip := Vector2(1227,75)+axis*13
		var base := tip-axis*20
		ui.draw_line(base,tip,mint,3)
		for side in [-1,1]:
			ui.draw_line(tip,tip-axis*10+axis.orthogonal()*side*8,mint,3)
	else:
		ui.text("КОМБО",1017,82,16,mint)
		ui.text("×%02d"%_combo,1245,83,21,Milk,1)
		ui.bar(1000,96,260*r.remaining/r.window(),3,mint)
	if _toast_time>0 and _toast:
		ui.slab(325,24,630,38,Dark)
		ui.text(_toast,640,49,16,Milk,0,UI.FACE,600)
	if not _prompt and _mode=="play" and not _world.surrender:
		var keys := ["A","X","B"] if player._pad_aim else [GameState.prefs.label("interact"),GameState.prefs.label("throw_weapon"),GameState.prefs.label("dash")]
		ui.text("%s  Подбор    %s  Катана    %s  Рывок"%keys,640,692,15,Milk,0)
	if _prompt:
		var w := clampf(UI.FACE.get_string_size(_prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+60.0,182,740)
		ui.slab(640-w/2,648,w,40,Dark)
		ui.slab(640-w/2,648,6,40,mint)
		ui.text(_prompt,644,674,18,mint,0,UI.FACE,w-26)
	var p: Vector2 = player.pointer
	if player._pad_aim:
		p = player.get_global_transform_with_canvas().origin+player._stick*248
	var hit: float = _world._hit_confirm
	for i in 4:
		var v := Vector2.RIGHT.rotated(PI/2*i+(PI/4 if hit>0.1 else 0.0))
		ui.draw_line(p+v*4,p+v*14,Ink,5)
		ui.draw_line(p+v*5,p+v*13,Hot if hit>0.1 else Milk,2)
	ui.draw_circle(p,1.9,Hot)

func _draw_pause() -> void:
	var c := _pause_overlay
	c.buttons.clear()
	if _mode=="settings":
		c.options()
		return
	c.panel(372,122,536,472,Mint)
	c.text("ПАУЗА",640,215,53,Milk,0)
	c.text(_level,640,252,18,Pink,0)
	c.button("resume","ПРОДОЛЖИТЬ",432,287,408,52,true)
	c.button("restart",GameState.prefs.label("restart")+("   /   ЭТАЖ 2 ЗАНОВО" if GameState.current_floor_index else "   /   ЗАНОВО"),432,353,408,48)
	c.button("options","НАСТРОЙКИ",432,415,408,48)
	c.button("menu","В МЕНЮ",432,477,408,48)
	c.text("F2    /    Палитра       F11    /    Полный экран",640,568,15,Muted,0)

func _draw_death() -> void:
	var c := _death_overlay
	c.buttons.clear()
	c.panel(272,167,736,381,Hot)
	c.text("ЕЩЁ ОДИН ДУБЛЬ",640,275,49,Hot,0)
	c.text("%s     /     %02d ИЗ %02d     /     ×%d"%[_level,_total-_alive,_total,_world._max_combo],640,330,19,Milk,0)
	c.button("restart",("[%s] Этаж 2 заново" if GameState.current_floor_index else "[%s] Заново")%GameState.prefs.label("restart"),339,381,345,55,true)
	c.button("menu","В МЕНЮ",716,381,209,55)

func _draw_clue() -> void:
	var c := _clue_modal
	c.buttons.clear()
	c.panel(205,126,870,468,Gold)
	c.text("УЛИКА   /   "+_clue.type,257,194,18,Mint)
	c.text(_clue.title,255,267,37,Pink,-1,UI.FACE,768)
	c.para(_clue.body,258,320,758,21)
	c.button("resume",GameState.prefs.label("interact")+"   /   ЗАКРЫТЬ",251,494,334,48,true)

func _draw_card() -> void:
	var c := _scorecard_overlay
	var r := GameState.run
	c.buttons.clear()
	c.panel(105,34,1070,652,Mint)
	c.text(_level,152,87,22,Mint,-1,UI.PIXEL)
	c.text(Campaign.CLEAR[r.chapter-1].to_upper(),148,142,45,Milk,-1,UI.FACE,548)
	c.text("НОВЫЙ РЕКОРД" if r.new_record else "РАНГ",919,88,19,Gold,0)
	c.draw_set_transform(Vector2(915,244),-0.09)
	c.text(_card.rank,-8,8,175,Hot,0)
	c.text(_card.rank,0,0,175,Pink,0)
	c.draw_set_transform(Vector2.ZERO)
	c.text("%06d ОЧКОВ"%_card.score,919,290,26,Milk,0)
	c.text("B  %d   /   A  %d   /   A+  %d   /   S  %d"%[r.b_goal(),r.a_goal(),r.plus_goal(),r.s_goal()],919,320,15,Muted,0)
	c.text("Очки за цель    /    100 × комбо",919,342,14,Muted,0)
	var rows := [
		["Время боя   /   макс. комбо",UI.clock(_card.time,true)+"    ×%d"%_card.peak],
		["Ранения   /   улики","%d   /   %d из %d"%[r.wounds,_card.clues,_card.total]],
		["Контракт   /   улики и терминалы","$%d   /   $%d"%[r.paid_job,150*r.clues+100*r.terminals]],
		["Заработано   /   кошелёк","$%d   /   $%d"%[r.earned,r.wallet]]]
	for i in rows.size():
		c.text(rows[i][0],151,187+i*40,18,Muted)
		c.text(rows[i][1],663,187+i*40,19,Mint if i==3 else Milk,1)
		c.bar(152,199+i*40,511,1,Border)
	var receipt := "Запись получена" if r.papers else "Глава пройдена"
	if r.wager_live:
		receipt += "    /    "+("Пари +$600" if r.wager_return else "Пари проиграно")
	if r.paid_mix:
		receipt += "    /    Режим +$%d"%r.paid_mix
	if r.earned_badges:
		receipt += "    /    Новые награды"
	c.text(receipt,151,356,16,Gold)
	# Continue is always first and does not require buying or picking anything.
	c.button("continue","ДАЛЬШЕ    /    СЮЖЕТ",149,596,306,51,true)
	c.button("restart",GameState.prefs.label("restart")+"    ЕЩЁ РАЗ",480,596,207,51)
	c.button("home","КВАРТИРА",710,596,203,51)
	c.button("menu","В МЕНЮ",936,596,174,51)
	if not r.offers:
		var perk: Array = Run.PERKS[r.next_perk]
		c.bar(151,410,962,139,UI.PANEL)
		c.text("СЛЕДУЮЩИЙ ЗАХОД    /    "+perk[0],178,463,25,Mint)
		c.text(perk[1],178,511,19,Milk)
		c.star(1054,478,30,Pink)
		return
	c.text("ПЕРК НА СЛЕДУЮЩИЙ ЗАХОД",151,413,21)
	c.text("Можно пропустить",534,412,16,Muted)
	if r.wallet>=r.price():
		c.button("reroll","TAB    СМЕНИТЬ   −$%d"%r.price(),852,381,260,41,false,Gold,16)
	for i in r.offers.size():
		var id: String = r.offers[i]
		var info: Array = Run.PERKS[id]
		var x := 151+i*327
		var active := c.zone("perk_"+str(i),Rect2(x,435,309,130))
		var accent := Gold if id in Run.RARE else Mint if active else Pink
		c.bar(x,435,309,130,Color("392641") if active else UI.PANEL)
		c.bar(x,435,309,4,accent)
		c.text("%d    %s"%[i+1,info[0]],x+17,475,22,accent)
		if id in Run.RARE:
			c.text("РЕДКИЙ",x+292,474,13,Gold,1)
		c.para(info[1],x+17,505,279,16,Milk)
