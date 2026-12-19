extends SceneTree

var state
var audio
var profile := "user://vc_ui_%s_%s.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
var fails := 0
var checks := 0
var graphics := false

func _initialize() -> void:
	start.call_deferred()

func _finalize() -> void:
	for file in [profile,profile+".settings"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))

func check(result: bool,what: String) -> void:
	checks += 1
	if not result:
		print("FAIL ",what)
		fails += 1

func wait_frames(n:=4) -> void:
	for i in n:
		await process_frame

func shot(id: String) -> void:
	if not graphics:
		return
	if current_scene.name in ["CutsceneScreen","SecretClub"] and current_scene.dialogue.text!="":
		# Capture the full line without slowing down the rapid-input tests.
		current_scene.dialogue._process(4.0)
		await wait_frames(2)
		var line: Label = current_scene.dialogue
		check(line.get_visible_line_count()==line.get_line_count() and line.get_line_count()<=3,"dialogue fits "+id)
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("res://.godot/ui-"+id+".png")
	check(root.get_texture().get_image().save_png(path)==OK,"screenshot "+id)

func press(key: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = down
		root.push_input(event,true)
	await wait_frames()

func pad(button: JoyButton) -> void:
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		root.push_input(event,true)
	await wait_frames()

func click(id: String,screen=current_scene) -> void:
	check(id in screen.buttons,"control "+id)
	if id not in screen.buttons:
		return
	var at: Vector2 = screen.buttons[id].get_center()
	for down in [true,false]:
		var ev := InputEventMouseButton.new()
		ev.position = at
		ev.global_position = ev.position
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		root.push_input(ev,true)
	await wait_frames()

func is_page(id: String) -> void:
	check(current_scene.get("page")==id,"expected "+id+" actual "+str(current_scene.get("page")))
	await shot(id)

func walk_to(p: Vector2) -> void:
	var menu = current_scene
	var diff: Vector2 = p-menu._apartment_pos
	var axis := ("move_left" if diff.x<0 else "move_right") if absf(diff.x)>0.1 else ("move_up" if diff.y<0 else "move_down")
	Input.action_press(axis)
	menu._move_apartment(diff.length()/250.0)
	Input.action_release(axis)
	check(menu._apartment_pos.distance_to(p)<0.1,"walk to "+str(p))

func apartment_walk() -> void:
	var menu = current_scene
	var pixels = menu._room.get_viewport()
	check(pixels.size==Vector2i(1280,720) and menu._layer.stretch_shrink==1,"native apartment resolution")
	check(pixels.get_camera_2d().get_screen_center_position()==Vector2(640,360) and pixels.get_camera_2d().zoom==Vector2.ONE,"fixed overhead apartment")
	check(menu._room.BACKGROUND.get_size()==Vector2(2046,1129),"approved apartment artwork")
	check(menu._room._rin.scale.is_equal_approx(Vector2.ONE*1.58),"apartment Rin scale")
	check(menu._room._rin.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST,"Rin nearest filter")
	check(not menu._apartment_blocked(Vector2(620,212)) and not menu._apartment_blocked(Vector2(620,511)),"clear space at both ends of sofa")
	check(menu._apartment_blocked(Vector2(620,250)) and menu._apartment_blocked(Vector2(620,470)),"solid three-seat sofa")
	check(menu._apartment_blocked(Vector2(1020,246)) and not menu._apartment_blocked(Vector2(1020,288)),"clear space at foot of bed")
	check(menu._apartment_blocked(Vector2(458,154)) and not menu._apartment_blocked(Vector2(516,120)),"fridge edge and desk aisle")
	check(menu._apartment_blocked(Vector2(868,620)) and not menu._apartment_blocked(Vector2(914,540)),"bathtub edge and sink aisle")
	check(menu._apartment_pos==Vector2(726,412),"free spawn beside sofa")
	var origin: Vector2 = menu._apartment_pos
	Input.action_press("move_up",0.75)
	menu._move_apartment(0.08)
	Input.action_release("move_up")
	var distance := origin.distance_to(menu._apartment_pos)
	check(is_equal_approx(distance,20.0),"original apartment walking speed")
	var room = menu._room
	room.advance(1.0/60,menu._apartment_pos,Vector2.UP,Vector2.UP,"")
	check(is_equal_approx(room._rin.rotation,Vector2.UP.angle()),"original immediate turn")
	check(is_equal_approx(room._rin.position.y,menu._apartment_pos.round().y+sin(room._step)),"original stride")
	walk_to(origin)
	for id in menu.ZONES:
		if menu._available(id):
			check(menu._hit(menu._zone_rect(id).get_center())==id,"click "+id)
	for p in [Vector2(726,241),Vector2(936,241)]:
		walk_to(p)
	check(audio._muted_room and menu._interact_apartment()=="","quiet room without action")
	await wait_frames()
	await shot("sister")
	await press(KEY_E)
	await is_page("home")
	walk_to(Vector2(726,241))
	check(not audio._muted_room,"restore apartment ambience")
	walk_to(Vector2(726,506))
	walk_to(Vector2(698,506))
	walk_to(Vector2(698,510))
	check(menu._apartment_zone=="closet","wardrobe approach")
	for edge in [Vector2(628,610),Vector2(756,610)]:
		check(menu._apartment_blocked(edge) and menu._hit(edge)=="closet","wardrobe doors")
	await press(KEY_E)
	await is_page("closet")
	await press(KEY_ESCAPE)
	walk_to(Vector2(698,198))
	walk_to(Vector2(688,198))
	check(menu._apartment_zone=="phone","phone approach")
	await click("phone")
	await is_page("phone")
	await press(KEY_ESCAPE)
	for p in [Vector2(701,198),Vector2(701,511),Vector2(540,511),Vector2(540,198)]:
		walk_to(p)
	check(menu._apartment_zone=="journal","desk approach")
	await click("journal")
	await is_page("journal")
	await press(KEY_ESCAPE)
	for p in [Vector2(540,475),Vector2(394,475),Vector2(394,253),Vector2(540,253),Vector2(540,518),Vector2(570,518)]:
		walk_to(p)
	check(menu._apartment_blocked(Vector2(572,600)) and menu._hit(Vector2(572,600))=="" and menu._apartment_zone=="","solid decorative cabinet")
	walk_to(Vector2(439,518))
	walk_to(Vector2(439,594))
	check(menu._apartment_zone=="play" and menu._hit(Vector2(439,620))=="play","exit approach")
	walk_to(Vector2(439,511))
	walk_to(Vector2(726,511))
	walk_to(Vector2(726,412))

func failure_traces() -> void:
	# Exercise the real death signal and reload the temporary test profile.
	for attempt in range(1,4):
		if attempt>1:
			state.start_level(0)
			await scene_changed
		var game = current_scene
		game.begin_combat()
		game._player.die(Vector2.LEFT)
		game._player.die(Vector2.LEFT)
		check(game.run.fail_streak==attempt,"one failure per death")
		state.go_to_main_menu("home")
		await wait_frames(8)
		var menu = current_scene
		check(menu.run.fail_streak==attempt and menu._room.injured,"visible bandage after reload")
		check(menu._room.restless==(attempt>=2),"clutter from second loss")
		check((menu._home_prompt()=="Опять не выдержала. Руки дрожат, но отступать некуда.")==(attempt==3),"thought from third loss")
		await shot("loss-"+str(attempt))
	var home = current_scene
	home.run.lost_wager = true
	home._open("home")
	check("Ставка" in home._home_prompt(),"wager thought has priority")
	home._apartment_zone = "phone"
	check("Телефон" in home._home_prompt(),"action overrides thought")
	home._apartment_zone = ""
	home.run.fail_streak = 0
	home.run.lost_wager = false
	home._open("home")
	await wait_frames()
	check(not home._room.injured and not home._room.restless,"clear cached traces without changing chapter")

func health_settings() -> void:
	var temp := profile+".settings"
	var cfg := ConfigFile.new()
	cfg.set_value("view","music",40)
	cfg.set_value("keys","restart",KEY_P)
	check(cfg.save(temp)==OK,"temporary legacy settings")
	var loaded = state.Prefs.new()
	loaded.open(temp)
	check(loaded.depth_walls,"wall depth defaults on")
	loaded.change("depth_walls")
	check(loaded.music==40 and not ("hearts" in loaded),"legacy settings without capacity")
	check(loaded.bound.restart==KEY_R,"migrate the old restart default to R")
	loaded.capture = "restart"
	loaded.rebind(KEY_P)
	loaded.close()
	loaded = state.Prefs.new()
	loaded.open(temp)
	check(not loaded.depth_walls,"wall depth persists")
	check(loaded.bound.restart==KEY_P,"preserve a new explicit rebind")
	loaded.capture = "restart"
	loaded.rebind(KEY_R)
	check(loaded.bound.restart==KEY_R,"rebind restart to R")
	loaded.close()
	cfg.set_value("game","hearts",99)
	cfg.save(temp)
	loaded = state.Prefs.new()
	loaded.open(temp)
	check(not ("hearts" in loaded),"legacy capacity ignored")
	loaded.close()

func pause_hearts() -> void:
	var hud = current_scene._hud
	var player = current_scene._player
	check(player.hp==1 and hud._capacity==1 and hud._health==1,"one life")
	await shot("one-heart")
	await press(KEY_ESCAPE)
	check(paused and hud._mode=="pause","pause")
	await shot("pause")
	await click("options",hud._pause_overlay)
	check(paused and hud._mode=="settings","settings on pause")
	var depth: bool = state.prefs.depth_walls
	await click("depth_walls",hud._pause_overlay)
	check(state.prefs.depth_walls!=depth,"wall depth toggle in pause")
	await click("depth_walls",hud._pause_overlay)
	await pad(JOY_BUTTON_B)
	await press(KEY_ESCAPE)
	check(not paused and player.hp==1 and hud._health==1 and hud._capacity==1,"one life after resume")

func delivery_choices() -> void:
	# Continue a story into the apartment, even when chapter 6 has been cleared.
	state.play_cutscene("CS_05")
	await scene_changed
	await wait_frames()
	await press(KEY_ENTER)
	await press(KEY_ENTER)
	check("apartment" in current_scene.buttons,"offer a detour without changing the default action")
	await shot("before-choice")
	await press(KEY_TAB)
	await is_page("home")
	var menu = current_scene
	check(state.run.chapter==6 and menu._withdrawal and audio._withdrawal.playing,"ringing before the last chapter")
	check("pills" in menu.buttons and "flush" in menu.buttons,"both choices available")
	for i in 4:
		await press(KEY_RIGHT)
	await press(KEY_ENTER)
	check(menu.page=="home" and not state.run.pills_taken,"walking and enter cannot consume a distant dose")
	await press(KEY_2)
	await click("messages")
	check(menu._personal and "отменил визит" in menu._personal_messages()[-1][1],"clinic warning")
	check(not audio._withdrawal.playing,"quiet while reading messages")
	await shot("warning")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	check(not menu._personal,"curator thread")
	await shot("thread")
	await pad(JOY_BUTTON_B)
	await press(KEY_ESCAPE)
	for p in [Vector2(726,460),Vector2(844,460),Vector2(844,516),Vector2(914,516)]:
		walk_to(p)
	check(menu._interact_apartment()=="flush" and "Смыть" in menu._home_prompt(),"sink interaction")
	await wait_frames()
	await shot("sink")
	await pad(JOY_BUTTON_A)
	check(state.run.pills_flushed and not state.run.pills_taken and not audio._withdrawal.playing,"controller flushes and silences loop")
	check(not menu._apartment_zone and "flush" not in menu.buttons and "pills" not in menu.buttons,"no second choice")
	check(menu._room.bottle_empty,"cached empty bottle")
	await shot("flushed")
	await press(KEY_4)
	check(current_scene.name=="World" and state.run.pills_flushed and not state.run.entered,"carry sink choice through the corridor")
	current_scene.begin_combat()
	await wait_frames(8)
	check(state.run.pills_flushed and current_scene._cold_grade()>0,"clear path")
	await shot("clear")
	state.run.finish()
	state.play_cutscene("CS_06")
	await scene_changed
	await wait_frames()
	await press(KEY_ENTER)
	check("смыла" in current_scene.frames[1][3],"clear ending")
	await shot("clear-ending")
	await press(KEY_ESCAPE)
	await wait_frames()
	check(not state.run.pills_flushed and not state.run.pills_taken,"ending clears attempt")
	state.play_cutscene("CS_06",true)
	await scene_changed
	await wait_frames()
	check("смыла" in current_scene.frames[1][3] and "apartment" not in current_scene.buttons,"replay keeps the archived choice")
	await press(KEY_ESCAPE)
	await press(KEY_ESCAPE)
	menu = current_scene
	for p in [Vector2(726,511),Vector2(383,511),Vector2(383,194)]:
		walk_to(p)
	check(menu._apartment_zone=="pills" and "последнюю дозу" in menu._home_prompt(),"last dose at the bedside")
	await wait_frames()
	await shot("bedside")
	await press(KEY_E)
	check(state.run.pills_taken and not state.run.pills_flushed and not menu._withdrawal and not audio._withdrawal.playing,"dose silences the apartment")
	check(menu._grade.get_shader_parameter("tremor")==Vector2.ZERO,"tremor cleared")
	await shot("relief")
	await press(KEY_E)
	await press(KEY_1)
	await press(KEY_ESCAPE)
	check(state.run.pills_taken and "flush" not in menu.buttons,"keep choice across panels")
	await press(KEY_4)
	check(not state.run.entered and state.run.pills_taken,"no benefit in safe zone")
	current_scene.begin_combat()
	check(state.run.entered and state.run.pills_taken and state.run.points==0,"dose never grants points")
	await wait_frames()
	await shot("dose")
	await press(KEY_R)
	check(not state.run.pills_taken and not state.run.pills_flushed,"restart is a fresh attempt")
	state.visit_apartment(5)
	await scene_changed
	await wait_frames()
	await click("pills")
	await click("play")
	check(state.run.pills_taken and not state.run.pills_flushed,"mouse chooses and departs")
	state.run.finish()
	state.play_cutscene("CS_06")
	await scene_changed
	await wait_frames()
	await press(KEY_ENTER)
	check("последнюю капсулу" in current_scene.frames[1][3],"last dose ending")
	await shot("dose-ending")
	await press(KEY_ESCAPE)
	await wait_frames()
	await press(KEY_TAB)
	await press(KEY_2)
	menu = current_scene
	check("flush" not in menu.buttons and not menu._withdrawal and "ЛИЗА" in menu._personal_messages()[0][0],"early delivery and classmate")
	await shot("early")
	await press(KEY_TAB)
	await press(KEY_3)
	check(menu._withdrawal and audio._withdrawal.playing,"withdrawal starts at chapter 3")
	await shot("late")
	await click("pills")
	await press(KEY_TAB)
	await press(KEY_4)
	check(not state.run.pills_taken and not state.run.pills_flushed and menu._withdrawal,"chapter change discards pending dose")
	await press(KEY_4)
	check(current_scene.name=="World" and not audio._withdrawal.playing and not state.run.pills_taken,"immediate departure without a dose")
	state.visit_apartment(5)
	await scene_changed
	await wait_frames()
	menu = current_scene
	state.prefs.capture = "interact"
	state.prefs.rebind(KEY_Z)
	for p in [Vector2(726,511),Vector2(383,511),Vector2(383,194)]:
		walk_to(p)
	check("[Z]" in menu._home_prompt(),"bedside prompt follows the selected key")
	await press(KEY_E)
	check(not state.run.pills_taken,"old action key no longer consumes a dose")
	await press(KEY_Z)
	check(state.run.pills_taken,"rebound action key at the bedside")
	state.prefs.restore_keys()
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	check(space.is_action("dash") and not space.is_action("interact"),"Space only dashes in combat")
	space.physical_keycode = KEY_E
	check(space.is_action("interact") and not space.is_action("dash"),"E only interacts")
	await press(KEY_ESCAPE)
	await click("play")
	check(current_scene.name=="World" and state.run.pills_taken,"menu preserves a pending choice for the same chapter")

func club_step(action: String,distance: float) -> void:
	Input.action_press(action)
	current_scene._walk(distance/current_scene.WALK)
	Input.action_release(action)

func club_stick(value: float) -> void:
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_X
	motion.axis_value = value
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	await wait_frames()

func club_replay() -> void:
	await shot("club-journal")
	var before := [state.current_level_index,state.run.finds,state.run.cleared,state.run.wallet,state.run.next_perk,state.run.wager_armed]
	await click("replay_club")
	check(state.replay and current_scene.name=="SecretClub","replay the meeting separately")
	if current_scene.name!="SecretClub":
		return
	var club = current_scene
	var rin = club.get_node("Field/Pixels/Rin")
	check(club.pixels.size==Vector2i(640,360) and club.pixels.size_2d_override==Vector2i(1280,720),"Luna pixel scale")
	check(audio._current_track=="closed_club" and audio._muted_room,"quiet room, no dance beat")
	await wait_frames(22)
	await shot("club-wide")
	await press(KEY_E)
	check(club.line==-1 and not club.near_table and "talk" not in club.buttons,"cannot speak from service entrance")
	club_step("move_right",76)
	club_step("move_up",400)
	check(rin.position.y>=217 and rin.position.y<225,"bar blocks long steps")
	club_step("move_down",68)
	club_step("move_right",494)
	club_step("move_up",140)
	await wait_frames()
	check(club.near_table and "talk" in club.buttons and rin.position.y>=253,"can reach but not cross the table")
	await shot("club-near")
	var place: Vector2 = rin.position
	await press(KEY_E)
	Input.action_press("move_down")
	await wait_frames(41)
	Input.action_release("move_down")
	check(club.line==0 and club.LINES.size()==6 and rin.position==place,"dialogue locks walking")
	check(club._focus==1 and club._camera.zoom.x>2,"frame Maya and the table")
	await shot("club-talk")
	await press(KEY_F2)
	check(state.run.mono and club._grade.get_shader_parameter("mono"),"Luna F2 grade")
	await shot("club-mono")
	await press(KEY_F2)
	await press(KEY_SPACE)
	check(club.line==1 and club._ember>0.6,"cigarette reacts to next line")
	await shot("club-kitchen")
	await click("next")
	check(club.line==2,"mouse next line")
	await shot("club-velvet")
	await pad(JOY_BUTTON_A)
	check(club.line==3 and club._pad,"gamepad advances and changes prompts")
	await shot("club-rin")
	await press(KEY_ENTER)
	await shot("club-warning")
	await press(KEY_ENTER)
	await wait_frames(30)
	check(club.line==5 and club._flip==1 and "home" not in club.buttons,"photo clue, no campaign action in replay")
	await shot("club-photo")
	await press(KEY_LEFT)
	check(club.line==4 and club._flip==0 and club.dialogue.visible_characters==club.dialogue.text.length(),"previous line restores photo and full text")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	check(club.line==5,"directional pad can return to last line")
	await click("next")
	await wait_frames(24)
	check(current_scene.get("page")=="journal" and current_scene.diary==3 and not state.replay,"conversation returns to page 03")
	check(before==[state.current_level_index,state.run.finds,state.run.cleared,state.run.wallet,state.run.next_perk,state.run.wager_armed],"club replay preserves campaign")
	check(audio._current_track=="lobby" and not audio._muted_room,"lobby audio restored")
	await click("replay_club")
	var origin: Vector2 = current_scene._rin.position
	await club_stick(0.75)
	await club_stick(0)
	check(current_scene._pad and current_scene._rin.position.x>origin.x,"left stick moves Rin")
	check(not Input.is_action_pressed("move_right"),"stick release stops movement")
	await pad(JOY_BUTTON_B)
	await wait_frames(24)
	check(current_scene.get("page")=="journal" and current_scene.diary==3 and not state.replay,"skip a replay while walking")

func club_campaign() -> void:
	state.play_cutscene("CS_03")
	await wait_frames()
	await press(KEY_ENTER)
	check(current_scene.story.next_action=="club" and not current_scene._can_go_home(),"Starlight leads to Luna before apartment")
	if graphics:
		await wait_frames(14)
		await shot("club-invitation")
	await press(KEY_ENTER)
	check(current_scene.name=="SecretClub" and not state.replay,"meeting before Aurelia")
	if current_scene.name!="SecretClub":
		return
	club_step("move_right",78)
	club_step("move_up",256)
	club_step("move_right",412)
	await wait_frames()
	state.prefs.capture = "interact"
	state.prefs.rebind(KEY_Z)
	await press(KEY_E)
	check(current_scene.line==-1,"old interact key cannot start the meeting")
	await press(KEY_Z)
	check(current_scene.line==0,"rebound interact key starts meeting")
	state.prefs.restore_keys()
	await press(KEY_ESCAPE)
	await wait_frames(24)
	check(current_scene.name=="World" and state.current_level_index==3,"skip while talking continues to Aurelia")
	state.play_secret_club()
	await wait_frames()
	club_step("move_right",78)
	club_step("move_up",256)
	club_step("move_right",412)
	await wait_frames()
	await click("talk")
	check(current_scene.line==0,"start meeting by mouse from west")
	await wait_frames(40)
	await shot("club-west")
	for i in 5:
		await press(KEY_ENTER)
	await wait_frames(27)
	check("home" in current_scene.buttons,"apartment option on last line")
	await shot("club-next")
	await press(KEY_ENTER)
	await wait_frames(24)
	check(current_scene.name=="World" and state.current_level_index==3 and state.run.chapter==4,"continue to Aurelia after last line")
	# All missions start with their own muffled theme in the entry corridor.
	check(audio._current_track==current_scene._level_data.music and audio._muted_room,"Aurelia entrance theme replaces club ambience")

func start() -> void:
	state = root.get_node("GameState")
	audio = root.get_node("AudioSynth")
	state.use_profile(profile)
	state.prefs.source = ""
	state.prefs.restore_keys()
	graphics = DisplayServer.get_name()!="headless"
	state.go_to_main_menu()
	await wait_frames(8)
	await is_page("menu")
	check(current_scene.buttons.keys()==["story","chapters","home","help","settings","quit"],"new game menu order")
	check(current_scene._backdrop.visible and current_scene._backdrop._portrait.visible,"Rin on the title screen")
	check(state.Run.LOOKS.daily[1]=="1E1C24" and state.Run.LOOKS.daily[2]=="C81D25","Rin charcoal coat and red accent")
	check(audio._current_track=="lobby" and audio._music_player.stream.loop,"looping theme")
	await press(KEY_TAB)
	await is_page("chapters")
	await press(KEY_DOWN)
	check(current_scene.cursor==3,"cassette grid")
	await press(KEY_ESCAPE)
	await click("help")
	await is_page("help")
	await press(KEY_ESCAPE)
	await click("settings")
	await is_page("settings")
	await health_settings()
	await click("key_look_ahead")
	check(state.prefs.bound.restart==KEY_R,"restart defaults to R")
	await press(KEY_R)
	check(state.prefs.capture=="look_ahead","refuse duplicate")
	await press(KEY_Z)
	check(state.prefs.bound.look_ahead==KEY_Z,"new binding")
	await click("restore")
	check(state.prefs.bound.look_ahead==KEY_SHIFT and state.prefs.bound.restart==KEY_R,"restore keys")
	await click("palette")
	check(state.run.mono,"mono button")
	await press(KEY_F2)
	check(not state.run.mono,"F2")
	check(not state._fps.visible,"no debug overlay on startup")
	await press(KEY_F3)
	check(state._fps.visible,"F3 shows FPS")
	await press(KEY_F3)
	check(not state._fps.visible,"F3 hides FPS")
	await press(KEY_ESCAPE)
	await press(KEY_ENTER)
	check(state.current_cutscene_id=="CS_01" and current_scene.name=="CutsceneScreen","story entry")
	await wait_frames(16)
	var words: Label = current_scene.dialogue
	check(words.visible_characters>0 and words.visible_characters<words.text.length(),"typewriter reveals the prologue over time")
	check(current_scene._actor=="sister","soundcheck silhouette")
	await press(KEY_ENTER)
	check(current_scene.index==1,"advance")
	check(current_scene._actor=="rin" and words.visible_characters<words.text.length(),"Enter advances mid-line to Rin")
	await click("previous")
	check(current_scene.index==0,"mouse returns to previous line")
	await pad(JOY_BUTTON_A)
	check(current_scene.index==1 and current_scene._pad,"gamepad advances to Rin")
	await click("continue")
	check(current_scene.index==2,"mouse advances mid-line")
	await press(KEY_SPACE)
	check(current_scene.index==3 and current_scene._actor=="signal","space advances mid-line to 04")
	await press(KEY_LEFT)
	await press(KEY_LEFT)
	await press(KEY_LEFT)
	check(current_scene.index==0,"previous page")
	check(words.visible_characters==words.text.length(),"back makes previous message immediately readable")
	await shot("intro")
	await press(KEY_ENTER)
	await press(KEY_ENTER)
	check(current_scene.frames[current_scene.index][0]=="room","Rin at home before the message")
	await wait_frames(19)
	await shot("intro-room")
	await press(KEY_ENTER)
	check(current_scene.frames[current_scene.index][0]=="phone","the curator's message follows the delivery")
	await shot("intro-04")
	await press(KEY_ESCAPE)
	check(current_scene.name=="World" and state.current_level_index==0,"skip intro to game")
	await pause_hearts()
	await failure_traces()
	await is_page("home")
	await apartment_walk()
	await press(KEY_1)
	await is_page("closet")
	await click("wear_sport")
	check(state.run.look=="daily","can't overdraw")
	state.run.wallet = 6200
	await click("wear_sport")
	check(state.run.look=="sport" and state.run.wallet==4950,"purchase once")
	await click("wear_sport")
	check(state.run.wallet==4950,"wear owned")
	await click("room")
	await press(KEY_2)
	await is_page("phone")
	await click("job_2")
	await click("wager")
	await click("mix")
	check(state.run.mix==1 and state.run.job==2 and state.run.wager_armed,"contract, wager and mix")
	await click("messages")
	await is_page("messages")
	await press(KEY_ESCAPE)
	await click("awards")
	await is_page("awards")
	await press(KEY_ESCAPE)
	await press(KEY_ESCAPE)
	await press(KEY_3)
	await is_page("journal")
	await press(KEY_LEFT)
	check(current_scene.diary==6 and "replay_film" not in current_scene.buttons,"journal wraps, hides spoilers")
	for i in 3:
		await press(KEY_LEFT)
	check(current_scene.diary==3 and "replay_club" not in current_scene.buttons,"club locked before clearing Starlight")
	for i in 3:
		await press(KEY_RIGHT)
	state.run.finds = 4095
	state.run.cleared = 63
	state.run.found(0)
	await wait_frames(2)
	await shot("full")
	await click("bonus")
	await is_page("bonus")
	await press(KEY_ESCAPE)
	for n in range(1,7):
		await press(KEY_RIGHT)
		await shot("journal-%d"%n)
		await click("replay_film")
		check(state.replay and current_scene.name=="CutsceneScreen","replay chapter "+str(n))
		var size: int = current_scene.frames.size()
		for i in size:
			check(current_scene.dialogue.text==current_scene.frames[i][3],"correct dialogue "+str(n)+"."+str(i))
			if n==3 and i==1:
				check(current_scene._actor=="unknown","invitation keeps the sender anonymous")
			if n==6:
				check(current_scene._actor==("police" if i==2 else "rin"),"finale speaker "+str(i))
			if graphics:
				await wait_frames(22)
				await shot("scene-%d-%d"%[n,i])
			if n==6 and i==2:
				check(audio._current_track=="sirens","siren cue")
			await press(KEY_ENTER)
		check(current_scene.get("page")=="journal" and current_scene.diary==n and audio._current_track=="lobby","return to diary")
		if n==3:
			await club_replay()
	await press(KEY_ESCAPE)
	await press(KEY_TAB)
	await press(KEY_5)
	check(current_scene.page=="home" and state.run.chapter==5,"load cassette in apartment")
	await shot("home2")
	await press(KEY_4)
	check(state.current_level_index==4 and current_scene.name=="World","leave apartment")
	check(state.run.look=="sport" and state.run.job==2 and state.run.mix==1 and state.run.wager_armed,"persistent choices")
	state.go_to_main_menu()
	await wait_frames(8)
	await shot("resume")
	await press(KEY_TAB)
	await press(KEY_6)
	check(state.current_level_index==5 and current_scene.name=="World","direct start chapter 6")
	await delivery_choices()
	await club_campaign()
	audio.stop_music()
	audio.scene_cue()
	for s in audio.get_children():
		if s.has_method("stop"):
			s.stop()
	for i in 32:
		OS.delay_msec(6)
		await process_frame
	print("PASS " if fails==0 else "FAIL ",checks," checks, title to game, settings, apartment, archive, finale replays")
	quit(int(fails>0))
