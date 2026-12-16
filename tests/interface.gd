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
	check(menu._room.get_viewport().size==Vector2i(1280,720),"native apartment viewport")
	for p in [Vector2(546,396),Vector2(546,254),Vector2(388,254)]:
		walk_to(p)
	check(audio._muted_room and menu._interact_apartment()=="","quiet room without action")
	await wait_frames()
	await shot("sister")
	await press(KEY_E)
	await is_page("home")
	walk_to(Vector2(546,254))
	check(not audio._muted_room,"restore apartment ambience")
	walk_to(Vector2(546,420))
	walk_to(Vector2(400,420))
	check(menu._apartment_zone=="closet","wardrobe approach")
	await press(KEY_E)
	await is_page("closet")
	await press(KEY_ESCAPE)
	walk_to(Vector2(546,420))
	walk_to(Vector2(546,246))
	walk_to(Vector2(574,246))
	check(menu._apartment_zone=="journal","desk approach")
	await click("journal")
	await is_page("journal")
	await press(KEY_ESCAPE)
	walk_to(Vector2(840,246))
	check(menu._apartment_zone=="phone","phone approach")
	await click("phone")
	await is_page("phone")
	await press(KEY_ESCAPE)
	walk_to(Vector2(718,246))
	walk_to(Vector2(718,440))
	walk_to(Vector2(792,440))
	walk_to(Vector2(792,445))
	walk_to(Vector2(842,445))
	walk_to(Vector2(692,445))
	walk_to(Vector2(692,466))
	walk_to(Vector2(556,466))
	check(menu._apartment_blocked(Vector2(556,525)) and menu._hit(Vector2(556,525))=="" and menu._apartment_zone=="","solid decorative cabinet")
	walk_to(Vector2(644,466))
	walk_to(Vector2(644,520))
	check(menu._apartment_zone=="play" and menu._hit(Vector2(644,556))=="play","exit approach")
	walk_to(Vector2(644,396))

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
		check(menu.run.fail_streak==attempt and menu._room.injured and menu._room._background_node.injured,"visible bandage after reload")
		check(menu._room.restless==(attempt>=2) and menu._room._background_node.restless==(attempt>=2),"clutter from second loss")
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
	check(not home._room.injured and not home._room.restless and not home._room._background_node.injured and not home._room._background_node.restless,"clear cached traces without changing chapter")

func health_settings() -> void:
	var temp := profile+".settings"
	var cfg := ConfigFile.new()
	cfg.set_value("view","music",40)
	check(cfg.save(temp)==OK,"temporary legacy settings")
	var loaded = state.Prefs.new()
	loaded.open(temp)
	check(loaded.hearts==6 and loaded.music==40,"legacy settings default to six hearts")
	loaded.close()
	cfg.set_value("game","hearts",99)
	cfg.save(temp)
	loaded = state.Prefs.new()
	loaded.open(temp)
	check(loaded.hearts==6,"invalid heart count falls back to six")
	loaded.close()
	state.prefs.source = temp
	await click("hearts_8")
	check(state.prefs.hearts==8,"mouse selects eight hearts")
	loaded = state.Prefs.new()
	loaded.open(temp)
	check(loaded.hearts==8 and loaded.music==state.prefs.music,"heart count survives a settings reload")
	loaded.close()
	state.prefs.source = ""

func pause_hearts() -> void:
	var hud = current_scene._hud
	var player = current_scene._player
	check(player.hp==8 and hud._capacity==8 and hud._health==8,"start with the menu selection")
	await shot("eight-hearts")
	player.take_damage(2,Vector2.ZERO)
	await wait_frames(35)
	await shot("six-of-eight")
	await press(KEY_ESCAPE)
	check(paused and hud._mode=="pause","pause")
	await shot("pause")
	await click("options",hud._pause_overlay)
	check(paused and hud._mode=="settings","settings on pause")
	await click("hearts_2",hud._pause_overlay)
	check(state.prefs.hearts==2,"mouse changes lives on pause")
	for i in 8:
		await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	check(state.prefs.hearts==4,"controller selects four hearts")
	await press(KEY_RIGHT)
	await press(KEY_ENTER)
	check(state.prefs.hearts==6 and paused,"keyboard selects six hearts")
	await shot("hearts-setting")
	await pad(JOY_BUTTON_B)
	await press(KEY_ESCAPE)
	check(not paused and player.max_hp==6 and player.hp==4 and hud._health==4 and hud._capacity==6,"resume with the same damage and updated HUD")
	await shot("four-of-six")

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
	for p in [Vector2(644,440),Vector2(792,440),Vector2(792,449),Vector2(910,449)]:
		walk_to(p)
	check(menu._interact_apartment()=="flush" and "Смыть" in menu._home_prompt(),"sink interaction")
	await wait_frames()
	await shot("sink")
	await pad(JOY_BUTTON_A)
	check(state.run.pills_flushed and not state.run.pills_taken and not audio._withdrawal.playing,"controller flushes and silences loop")
	check(not menu._apartment_zone and "flush" not in menu.buttons and "pills" not in menu.buttons,"no second choice")
	check(menu._room.bottle_empty and menu._room._background_node.bottle_empty,"cached empty bottle")
	await shot("flushed")
	await press(KEY_4)
	check(current_scene.name=="World" and state.run.pills_flushed and not state.run.entered,"carry sink choice through the corridor")
	current_scene.begin_combat()
	await wait_frames(8)
	check(not state.run.activate() and current_scene._cold_grade()>0,"clear path")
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
	for p in [Vector2(718,396),Vector2(718,246),Vector2(750,246)]:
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
	check(not state.run.entered and state.run.pills_taken and state.run.charge==0,"no benefit in safe zone")
	current_scene.begin_combat()
	check(state.run.charge==3,"charge only on entry")
	await wait_frames()
	await shot("dose")
	await press(KEY_P)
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
	state.prefs.rebind(KEY_R)
	for p in [Vector2(718,396),Vector2(718,246),Vector2(750,246)]:
		walk_to(p)
	check("[R]" in menu._home_prompt(),"bedside prompt follows the selected key")
	await press(KEY_E)
	check(not state.run.pills_taken,"old action key no longer consumes a dose")
	await press(KEY_R)
	check(state.run.pills_taken,"rebound action key at the bedside")
	state.prefs.restore_keys()
	await press(KEY_ESCAPE)
	await click("play")
	check(current_scene.name=="World" and state.run.pills_taken,"menu preserves a pending choice for the same chapter")

func start() -> void:
	state = root.get_node("GameState")
	audio = root.get_node("AudioSynth")
	state.use_profile(profile)
	state.prefs.source = ""
	state.prefs.restore_keys()
	state.prefs.set_hearts(6)
	graphics = DisplayServer.get_name()!="headless"
	state.go_to_main_menu()
	await wait_frames(8)
	await is_page("menu")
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
	await press(KEY_P)
	check(state.prefs.capture=="look_ahead","refuse duplicate")
	await press(KEY_Z)
	check(state.prefs.bound.look_ahead==KEY_Z,"new binding")
	await click("restore")
	check(state.prefs.bound.look_ahead==KEY_SHIFT and state.prefs.hearts==8,"key reset leaves hearts intact")
	await click("palette")
	check(state.run.mono,"mono button")
	await press(KEY_F2)
	check(not state.run.mono,"F2")
	await press(KEY_ESCAPE)
	await press(KEY_ENTER)
	check(state.current_cutscene_id=="CS_01" and current_scene.name=="CutsceneScreen","story entry")
	await wait_frames(16)
	await shot("intro")
	await press(KEY_ENTER)
	check(current_scene.index==1,"advance")
	await press(KEY_LEFT)
	check(current_scene.index==0,"previous page")
	await press(KEY_ENTER)
	await press(KEY_ENTER)
	check(current_scene.frames[current_scene.index][0]=="room","Rin at home before the message")
	await shot("intro-room")
	await press(KEY_ENTER)
	check(current_scene.frames[current_scene.index][0]=="phone","the curator's message follows the delivery")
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
		await click("replay_film")
		check(state.replay and current_scene.name=="CutsceneScreen","replay chapter "+str(n))
		var size: int = current_scene.frames.size()
		for i in size:
			if graphics:
				await wait_frames(11)
				await shot("scene-%d-%d"%[n,i])
			if n==6 and i==2:
				check(audio._current_track=="sirens","siren cue")
			await press(KEY_ENTER)
		check(current_scene.get("page")=="journal" and current_scene.diary==n and audio._current_track=="lobby","return to diary")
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
