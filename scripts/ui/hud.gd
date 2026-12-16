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
var _score_label := Label.new()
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
var _equipment := "fists"
var _rounds := -1
var _combo := 0
var _prompt := ""
var _toast := ""
var _toast_time := 0.0
var _damage := 0.0
var _card := {}
var _clue := {}
var _waiting := false
var _notice := 0.0
var _tiny := 0.0
var _boss_panel_low := false
var _radar_walls: Array[Rect2] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ui.name = "Readout"
	add_child(ui)
	ui.draw.connect(_draw_status)
	_score_label.name = "Score"
	_score_label.position = Vector2(1116,22)
	_score_label.size = Vector2(107,37)
	_score_label.add_theme_font_override("font",UI.PIXEL)
	_score_label.add_theme_font_size_override("font_size",27)
	_score_label.add_theme_color_override("font_color",Mint)
	_score_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_score_label)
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
	_radar_walls.clear()
	for wall in _world._level_data.walls:
		var corner := _radar(wall.position)
		_radar_walls.append(Rect2(corner,_radar(wall.end)-corner))

func _process(delta: float) -> void:
	if not _world:
		return
	if _mode=="play":
		_toast_time -= delta
		_damage = maxf(0,_damage-delta*4.2)
		_tiny += delta
		ui.queue_redraw()
	else:
		_notice += delta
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
	_notice = 0
	_clue_open = next=="clue"
	ui.visible = next=="play"
	_score_label.visible = ui.visible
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
	_equipment = weapon_id
	_rounds = ammo

func set_score(value: int) -> void:
	_score_label.text = "%06d"%value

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

# Keep the target visible at the top of the room. Use a wider release
# margin so camera shake cannot flip the panel between edges each frame.
func _boss_near_top() -> bool:
	if _world._alarm<0:
		return false
	var target: Vector2 = _world._boss.get_global_transform_with_canvas().origin
	var area := Rect2(275,-38,730,247)
	if _boss_panel_low:
		area = area.grow(48)
	return area.has_point(target)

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
	ui.text("%02d"%_rounds,268,83,22,tint,1,UI.PIXEL)

func _draw_status() -> void:
	if not _world or _mode!="play":
		return
	var r := GameState.run
	var player: CharacterBody2D = _world._player
	var mint := Milk if r.mono else Mint
	var pink := Milk if r.mono else Pink
	ui.slab(20,18,260,80,Dark)
	ui.slab(20,97,176,4,Hot,2)
	# Fit every preset before the chapter counter, including eight hearts.
	var unit := 4 if _capacity<=4 else 3 if _capacity==6 else 2
	var spacing := 38 if _capacity<=4 else 26 if _capacity==6 else 20
	for i in _capacity:
		ui.heart(44+i*spacing,43-3*unit,_health>i,unit)
	ui.text("%02d / %02d"%[_total-_alive,_total],264,50,16,Milk,1)
	if _world.surrender:
		ui.text("ОРУЖИЕ НА ПОЛУ",36,83,16,mint)
	else:
		_draw_equipment(r.mono)
	if player._attack_cooldown>0:
		ui.bar(40,97,153*clampf(player._attack_cooldown/float(LevelData.WEAPONS[_equipment].cooldown),0,1),4,Gold)
	ui.slab(982,18,262,80,Dark)
	ui.slab(1132,98,113,4,mint,2)
	ui.text("$%d"%r.wallet,1006,48,18,Gold,-1,UI.FACE,84)
	ui.bar(1097,32,2,20,Border)
	ui.star(1116,42,9,mint)
	_score_label.add_theme_color_override("font_color",mint)
	ui.text("УЛИКИ    %d/%d"%[_found,_pages],1004,82,16,Milk)
	ui.text(UI.clock(r.elapsed),1220,83,21,Milk,1,UI.PIXEL)
	if r.needed:
		ui.slab(941,112,293,35,Ink)
		ui.text("×2   $%d     Ещё %d без ран"%[r.stake*2,r.needed],1212,136,16,Gold,1)
	if _combo>1 and not _world._exit_active:
		var y := 204 if r.needed else 161
		ui.draw_set_transform(Vector2(1204,y),-0.07)
		ui.text("×%d"%_combo,3,5,60,Ink,1)
		ui.text("×%d"%_combo,0,0,60,Hot if _combo>=5 else pink,1)
		ui.bar(-150,11,157,9,Ink)
		ui.bar(-147,13,151*r.remaining/r.window(),5,mint)
		ui.draw_set_transform(Vector2.ZERO)
	var perk: String = r.next_perk if not r.entered else r.perks[0] if r.perks else ""
	if perk:
		ui.slab(21,114,146,27,Ink,6)
		ui.text(Run.PERKS[perk][0],37,133,15,pink)
	_boss_panel_low = _boss_near_top()
	var show_toast := _toast_time>0 and not _toast.is_empty()
	if show_toast:
		var toast_y := 581 if _boss_panel_low else 20
		ui.slab(312,toast_y,644,41,Dark)
		ui.text(_toast,640,toast_y+27,16,pink,0,UI.FACE,605)
	if _world._alarm>=0:
		var boss = _world._boss
		if _boss_panel_low:
			ui.draw_set_transform(Vector2(-118,566))
		ui.slab(425,69,411,57,Ink)
		ui.text("ЗАЩИТА" if boss._shield>0 else Campaign.TARGETS[r.chapter-1].to_upper(),450,93,17,Gold if boss._shield>0 else Milk)
		var width := 218.0/int(boss.max_health)
		for i in boss.max_health:
			ui.slab(590+i*width,82,width-5,10,(Gold if boss._shield>0 else Hot) if i<boss._hp else Border,3)
		ui.text("СТИРАНИЕ КОПИИ    %.1f с"%_world._alarm if _world._alarm>0 else "КОПИЯ СТЁРТА",640,116,15,pink,0)
		if _boss_panel_low:
			ui.draw_set_transform(Vector2.ZERO)
	if _world._pulse>0:
		var hint := ["ВЫЙДИ ИЗ КРУГА","УЙДИ С ЛИНИИ","ДВИГАЙСЯ ПО ДИАГОНАЛИ","ОСТАНЬСЯ В ЦЕНТРЕ","УЙДИ ОТ ДВУХ ИМПУЛЬСОВ","ВЫЙДИ ИЗ КРУГА"]
		var origin := Vector2(730,649) if _boss_panel_low else Vector2(476,136)
		ui.slab(origin.x,origin.y,315,29,Ink)
		ui.text(hint[r.chapter-1],origin.x+164,origin.y+20,14,Gold,0)
	if r.entered and not _world._exit_active and r.pills_flushed:
		ui.slab(20,560,248,60,Dark)
		ui.text("ЯСНАЯ ГОЛОВА",41,585,16,mint)
		ui.text("Кураж недоступен",41,606,14,Muted)
	elif r.entered and not _world._exit_active:
		ui.slab(20,560,248,60,Dark)
		var title := "АДРЕНАЛИН" if not r.kills else "СМЕНЫ  %d   /   +$%d"%[r.moves,r.banked]
		if r.rush>0:
			title = "КУРАЖ   ×2     %.1f"%r.rush
		elif r.charge==8:
			title = GameState.prefs.label("rush")+"    КУРАЖ   ×2"
		ui.text(title,41,585,16,mint if r.charge==8 or r.rush>0 else pink)
		for i in 8:
			var active := r.rush*(8.0/(6.0 if "loop" in r.perks else 4.0))>i or r.charge>i
			ui.slab(38+i*26,597,20,10,mint if active else Border,3)
	if r.chapter==2 and not _world._exit_active:
		var lane := int(floor(_world._beat+0.2))%4
		if _boss_panel_low:
			ui.draw_set_transform(Vector2(-484,-142))
		ui.slab(504,650,258,40,Dark)
		for i in 4:
			ui.slab(522+i*19,664,13,11,mint if lane==i and _world.on_beat() else Border,3)
		ui.text("В ТАКТ   +60   ×%d"%r.beat_kills,610,676,15,mint if _world.on_beat() else Muted)
		if _boss_panel_low:
			ui.draw_set_transform(Vector2.ZERO)
	ui.slab(20,630,249,62,Dark)
	ui.text(_level,41,654,15,pink)
	ui.text(_objective(),39,680,16,Milk,-1,UI.FACE,215)
	_map_readout()
	if not r.entered:
		ui.slab(297,631 if r.chapter!=2 else 596,689,55,Dark)
		var key := GameState.prefs
		ui.text("%s%s%s%s   Ход     %s   Обзор     %s   Удар     %s   Пауза"%[key.label("move_up"),key.label("move_left"),key.label("move_down"),key.label("move_right"),key.label("look_ahead"),key.label("strong"),"ESC"],645,664 if r.chapter!=2 else 629,16,Milk,0,UI.FACE,652)
	var prompt := _prompt
	if _world._final_open and _equipment=="fists" and _world._boss._hp>0 and player.position.distance_to(_world._boss.position)<137.0:
		prompt = GameState.prefs.label("strong")+"    Сильный удар по боссу"
	if prompt:
		var y := 536 if not r.entered and r.chapter==2 else 571 if not r.entered else 599
		if _boss_panel_low:
			y = 280 if show_toast else 581
		var w := clampf(UI.FACE.get_string_size(prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+60.0,182,568)
		ui.slab(640-w/2,y,w,40,Dark)
		ui.slab(640-w/2,y,8,40,mint)
		ui.text(prompt,646,y+26,18,mint,0,UI.FACE,w-26)
	var p: Vector2 = player.pointer
	if player._pad_aim:
		p = player.get_global_transform_with_canvas().origin+player._stick*248
	var hit: float = _world._hit_confirm
	for i in 4:
		var v := Vector2.RIGHT.rotated(PI/2*i+(PI/4 if hit>0.1 else 0.0))
		ui.draw_line(p+v*4,p+v*14,Ink,5)
		ui.draw_line(p+v*5,p+v*13,Hot if hit>0.1 else Milk,2)
	ui.draw_circle(p,1.9,Hot)

func _objective() -> String:
	var r := GameState.run
	if _world._exit_active:
		return "Вернись к выходу"
	if not r.entered:
		return "Войди в здание"
	if _world._final_open:
		return "Цель   /   "+Campaign.TARGETS[r.chapter-1] if _world._boss._hp>0 else "Охрана    %d"%_alive
	if r.chapter in [3,5] and r.terminals<2:
		return ("Дело" if r.chapter==3 else "Дорожки")+"   %d из 2"%r.terminals
	if r.mix==3 and r.consoles<2:
		return "Пульты    %d из 2"%r.consoles
	return "Охрана    %d / %d"%[r.kills,_total-int(_world._level_data.last_group)]

func _radar(p: Vector2) -> Vector2:
	var bounds: Vector2 = _world._bounds
	return Vector2(1160,629)+(p-bounds*0.5)*minf(166/bounds.x,115/bounds.y)

func _map_readout() -> void:
	var r := GameState.run
	ui.bar(1065,561,188,134,Dark)
	ui.bar(1065,561,48,3,Mint)
	for wall in _radar_walls:
		ui.draw_rect(wall,Color("73647C"))
	for panel in _world._shortcuts:
		if not panel.broken:
			var start := _radar(panel.bounds.position)
			ui.draw_rect(Rect2(start,_radar(panel.bounds.end)-start),Color("73647C"))
	for door in _world._gates:
		ui.draw_circle(_radar(door.get_frame_center()),3.7,Hot if door.locked else Mint)
	for guard in _world._enemies:
		if guard.sleeping or guard.state==guard.State.DEAD:
			continue
		if r.mix==1 and guard.position.distance_to(_world._player.position)>205:
			continue
		ui.draw_circle(_radar(guard.position),4.0 if guard.boss else 2.7,Gold if guard.boss else Hot)
	for obj in get_tree().get_nodes_in_group("pickups"):
		if obj.weapon_id in ["tape","console","terminal"]:
			var at := _radar(obj.position)
			var c := Mint if obj.weapon_id=="terminal" else Pink if obj.weapon_id=="tape" else Gold
			ui.draw_arc(at,4.5,0,TAU,6,c,2.2)
	for clue in get_tree().get_nodes_in_group("clues"):
		if not clue.collected:
			ui.draw_rect(Rect2(_radar(clue.position)-Vector2(2,3),Vector2(4,6)),Gold)
	if _world._exit_active:
		ui.draw_arc(_radar(_world._exit_rect.get_center()),6.5+sin(_tiny*6),0,TAU,13,Mint,2.1)
	var here := _radar(_world._player.position)
	ui.draw_circle(here,5,Ink)
	ui.draw_circle(here,3.5,Mint)
	if r.job:
		var status: String = ["","РАНЫ    %d"%r.wounds,"СМЕНЫ   %d / %d"%[r.moves,5+r.job_level(2)],"КОПИЯ   "+("ЕСТЬ" if r.papers else "НЕ НАЙДЕНА")][r.job]
		if _world._exit_active and r.job_complete():
			status = "КОНТРАКТ    +$%d"%r.job_fee(r.job)
		ui.slab(1033,518,211,33,Ink,7)
		ui.text(status,1228,540,14,Mint if r.job_complete() else Pink,1)
	if r.mix or r.wager_live or r.wager_armed:
		ui.slab(1026,478,216,33,Ink,7)
		var item := "ПУЛЬТЫ  %d/2"%r.consoles if r.mix==3 else "ДЕМО   %d/3"%r.tapes if r.mix==2 else "ЗАТМЕНИЕ" if r.mix==1 else ""
		ui.text(item+("    A   +$600" if r.wager_live else "    A   −$300" if r.wager_armed else ""),1226,500,14,Gold,1)

func _draw_pause() -> void:
	var c := _pause_overlay
	c.buttons.clear()
	if _mode=="settings":
		c.options(_world._player.health_at_capacity(GameState.prefs.hearts))
		return
	c.panel(372,122,536,472,Mint)
	c.text("ПАУЗА",640,215,53,Milk,0)
	c.text(_level,640,252,18,Pink,0)
	c.button("resume","ПРОДОЛЖИТЬ",432,287,408,52,true)
	c.button("restart",GameState.prefs.label("restart")+"   /   ЗАНОВО",432,353,408,48)
	c.button("options","НАСТРОЙКИ",432,415,408,48)
	c.button("menu","В МЕНЮ",432,477,408,48)
	c.text("F2    /    Палитра       F11    /    Полный экран",640,568,15,Muted,0)

func _draw_death() -> void:
	var c := _death_overlay
	c.buttons.clear()
	c.panel(272,167,736,381,Hot)
	c.text("ЕЩЁ ОДИН ДУБЛЬ",640,275,49,Hot,0)
	c.text("%s     /     %02d ИЗ %02d     /     ×%d"%[_level,_total-_alive,_total,_world._max_combo],640,330,19,Milk,0)
	c.button("restart",GameState.prefs.label("restart")+"    НАЧАТЬ ЗАНОВО",339,381,345,55,true)
	c.button("menu","В МЕНЮ",716,381,209,55)
	c.text("В кошельке    $%d"%GameState.run.wallet,640,493,19,Gold,0)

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
	c.text("Без ран или со сменой приёма    /    A+  1    S  3",919,342,14,Muted,0)
	var rows := [
		["Время боя   /   макс. комбо",UI.clock(_card.time,true)+"    ×%d"%_card.peak],
		["Ранения   /   улики","%d   /   %d из %d"%[r.wounds,_card.clues,_card.total]],
		["Смены   /   кураж   /   контракт","%d   /   %d   /   $%d"%[r.moves,r.shows,r.paid_job]],
		["Заработано   /   кошелёк","$%d   /   $%d"%[r.earned,r.wallet]]]
	for i in rows.size():
		c.text(rows[i][0],151,187+i*40,18,Muted)
		c.text(rows[i][1],663,187+i*40,19,Mint if i==3 else Milk,1)
		c.bar(152,199+i*40,511,1,Border)
	var receipt := "Копия спасена" if r.papers else "Копия стёрта"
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
		elif r.matched(id):
			c.heart(x+256,450,true)
		c.para(info[1],x+17,505,279,16,Milk)
