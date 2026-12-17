extends SceneTree
# End-to-end run. Only the input map, cursor and UI events drive the character.
# No writes to the world, actors, scores, progression or physics parameters.
const DATA := preload("res://scripts/data/level_data.gd")
const ACTIONS := ["move_left","move_right","move_up","move_down","attack","throw_weapon","interact","look_ahead"]
const STEP := 8
const INVALID := Vector2(-1000,-1000)
var args := OS.get_cmdline_user_args()
var ending := "flushed" if "flush" in args else "taken" if "pills" in args else ""
var profile := "user://vc_route_%s_%s.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
var state
var audio
var game
var hero
var chapter := 1
var single := false
var film := false
var debug := false
var mix := 0
var scene := 0
var age := 0
var now := 0
var last_count := -1
var last_health := 0
var last_proof := 0
var pickup_target := Vector2.INF
var pickup_tries := 0
var attempts := 0
var repeat_choice := false
var won := 0
var club_visits := 0
var deaths := 0
var failed := ""
var ended := false
var proof_time := -1.0
var goal := INVALID
var path := PackedVector2Array()
var flow := AStarGrid2D.new()
var doors := ""
var blocked := {}
var next_path := 0
var deviation := 1.0
var hold := 0
var rng_seed := 4520
var saved_perk := ""
var choose := -1

func _initialize() -> void:
	start.call_deferred()

func _finalize() -> void:
	if FileAccess.file_exists(profile):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))

func start() -> void:
	state = root.get_node("GameState")
	audio = root.get_node("AudioSynth")
	state.use_profile(profile)
	state.prefs.source = ""
	state.prefs.restore_keys()
	for a in args:
		if a.is_valid_int():
			chapter = clampi(a.to_int(),1,6)
			single = true
		if a.begins_with("mix="):
			mix = a.trim_prefix("mix=").to_int()
		if a.begins_with("seed="):
			rng_seed = a.trim_prefix("seed=").to_int()
	film = "film" in args
	debug = "verbose" in args
	seed(rng_seed)
	state.go_to_main_menu()
	await scene_changed
	await frames(88 if film else 5)
	if "mono" in args:
		tap(KEY_F2)
	if mix:
		tap(KEY_DOWN)
		tap(KEY_DOWN)
		tap(KEY_ENTER)
		await frames(4)
		tap(KEY_2)
		await frames(4)
		for i in mix:
			tap(KEY_DOWN)
			tap(KEY_DOWN)
			tap(KEY_DOWN)
			tap(KEY_DOWN)
			tap(KEY_ENTER)
			for j in 4:
				tap(KEY_UP)
			await frames(3)
		tap(KEY_ESCAPE)
		await frames(3)
		tap(KEY_ESCAPE)
		await frames(3)
		if state.run.mix!=mix:
			failed = "mix selection"
	if single:
		tap(KEY_TAB)
		await frames(28 if film else 3)
		tap(KEY_1+chapter-1)
	else:
		tap(KEY_ENTER)
	while not failed and not ended:
		await process_frame
		now += 1
		if now>72000:
			failed = "campaign timeout"
			break
		if not current_scene:
			continue
		if scene!=current_scene.get_instance_id():
			scene = current_scene.get_instance_id()
			age = 0
			stop_controls()
			if current_scene.name=="World":
				born()
		age += 1
		match current_scene.name:
			"CutsceneScreen":
				if won==6 and age==1:
					var line: String = current_scene.frames[1][3]
					if ("смыла" in line)!=(ending=="flushed") or ("последнюю капсулу" in line)!=(ending=="taken"):
						failed = "wrong final line"
				if current_scene.elapsed>(3.35 if film else 0.067):
					tap(KEY_TAB if ending and current_scene._can_go_home() else KEY_ENTER)
			"SecretClub": meet_maya()
			"MainMenu":
				if repeat_choice and current_scene.page=="menu":
					if age==5:
						click_choice("home")
						age = 0
				elif current_scene.page=="home" and won==6 and state.run.full_archive():
					if age>(86 if film else 5):
						if state.run.last_ending!=ending:
							failed = "wrong ending in archive"
						ended = true
				elif current_scene.page=="home" and ending and age<=12:
					if age==5 and (ending=="taken" or chapter==6):
						click_choice("pills" if ending=="taken" else "flush")
					elif age==12:
						tap(KEY_4)
				elif age>150:
					failed = "unexpected menu"
			"World": update()
	stop_controls()
	if failed:
		print("FAIL route ",failed," after ",now," frames")
	elif won!=(1 if single else 6):
		failed = "incomplete"
		print("FAIL incomplete")
	elif not single and club_visits!=1:
		failed = "expected one club visit after Starlight"
		print("FAIL ",failed)
	else:
		print("PASS ",won," chapters, ",deaths," restarts, mode ",mix,", ",state.run.pages()," pages and ",now," frames using inputs")
	paused = true
	audio.stop_music()
	audio.scene_cue()
	for node in audio.get_children():
		if node.has_method("stop"):
			node.stop()
	for i in 32:
		OS.delay_msec(6)
		await process_frame
	quit(int(failed!=""))

func frames(count: int) -> void:
	for i in count:
		await process_frame

func tap(k: Key) -> void:
	for down in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = down
		root.push_input(ev,true)

func click_choice(id: String) -> void:
	if id not in current_scene.buttons:
		failed = "missing apartment action "+id
		return
	var at: Vector2 = current_scene.buttons[id].get_center()
	for down in [true,false]:
		var ev := InputEventMouseButton.new()
		ev.position = at
		ev.global_position = at
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		root.push_input(ev,true)

func stop_controls() -> void:
	for id in ACTIONS:
		if Input.is_action_pressed(id):
			Input.action_release(id)

func meet_maya() -> void:
	stop_controls()
	if age==1:
		club_visits += 1
	if won!=3 or chapter!=4 or age>2000:
		failed = "wrong chapter or stuck at Luna"
		return
	if current_scene.leaving:
		return
	# Check both the shortcut and the full conversation using player inputs.
	if not ending and not film:
		if age==5:
			tap(KEY_ESCAPE)
	elif current_scene.line>=0:
		if age%(203 if film else 11)==0:
			tap(KEY_TAB if ending and current_scene.line==5 else KEY_ENTER)
	elif current_scene.near_table:
		tap(KEY_E)
	else:
		var at: Vector2 = current_scene.get_node("Field/Pixels/Rin").position
		if at.x<281 or (at.y<=311 and at.x<746):
			Input.action_press("move_right")
		else:
			Input.action_press("move_up")

func born() -> void:
	game = current_scene
	hero = game._player
	last_count = -1
	last_health = 1
	proof_time = -1
	doors = ""
	path.clear()
	blocked.clear()
	goal = INVALID
	next_path = 0
	hold = 0
	choose = -1
	deviation = 1 if attempts%2==0 else -1
	last_proof = 0
	pickup_target = Vector2.INF
	pickup_tries = 0
	if state.run.chapter!=chapter or game.run.mix!=mix or hero.hp!=1 or game._hud._health!=hero.hp or state.run.entered!=(game.floor_index==1):
		failed = "unexpected start %d, mode %d"%[state.run.chapter,game.run.mix]
	if game.floor_index==1:
		var snap: Dictionary = state.floor_checkpoint
		if hero.position!=game.stairs[1] or hero.weapon_id!=snap.weapon_id or hero.ammo!=snap.ammo or state.run.kills!=snap.kills or game.downstairs_left!=0:
			failed = "bad landing restore"
		return
	if state.run.next_perk!=saved_perk:
		failed = "missing reward before next run"
	var expected := ending if (not attempts or repeat_choice) and not single and (ending=="taken" or chapter==6) else ""
	repeat_choice = false
	if state.run.ending_choice()!=expected:
		failed = "wrong apartment choice on chapter %d"%chapter
	if debug:
		print("ENTRY ",chapter," attempt ",attempts+1," perk ",saved_perk)

func update() -> void:
	if age<(52 if film else 8):
		return
	if age>11500:
		failed = "stage %d stuck"%chapter
		return
	if game._hud._mode!="play":
		stop_controls()
		hold += 1
		match game._hud._mode:
			"clue":
				if hold>(110 if film else 4):
					tap(KEY_E)
					hold = 0
			"dead":
				if hold>(69 if film else 8):
					print("FALL ",chapter," at ",hero.position.round()," killed ",state.run.kills," t=",snappedf(state.run.elapsed,0.1))
					attempts += 1
					deaths += 1
					saved_perk = ""
					if attempts>7:
						failed = "attempt limit"
					elif chapter==6 and ending and state.current_floor_index==0:
						# A fresh ground-floor attempt loses the dose. Repeat the
						# choice via the apartment to exercise the requested ending.
						repeat_choice = true
						tap(KEY_ESCAPE)
					else:
						tap(KEY_R)
			"score": results()
			_: failed = "interruption "+game._hud._mode
		return
	if paused or state.run.offers.size()>0:
		failed = "modal during combat"
		return
	hold = 0
	if game._exit_active:
		if proof_time<0:
			proof_time = state.run.elapsed
			if chapter==6 and (not game.surrender or hero.weapon_id!="fists"):
				failed = "finale not disarmed"
		if game._clear_time!=proof_time or state.run.elapsed!=proof_time:
			failed = "timer changed after clear"
			return
	if Engine.time_scale<0.7:
		return
	stop_controls()
	if last_count!=game._alive_enemies or last_health!=hero.hp:
		if debug:
			print("t",age," ",hero.position.round()," ",hero.weapon_id," ",hero.ammo," hp",hero.hp," killed ",state.run.kills," / ",game._total_enemies," boss ",game._boss._hp)
		last_count = game._alive_enemies
		last_health = hero.hp
		last_proof = age
	if age-last_proof>1800:
		failed = "stuck in %02d at %s to %s via %s, kills %d"%[chapter,hero.position.round(),goal.round(),path.slice(0,3),state.run.kills]
		return
	refresh_map()
	drive()

func results() -> void:
	var r = state.run
	if hold==1:
		var card: Dictionary = game._hud._card
		if r.fail_streak or r.lost_wager or (chapter>1 and not game.has_stash_code):
			failed = "missing code or failure state after victory"
		if not paused or not r.settled or r.kills!=game._total_enemies or r.clues!=2 or not game._exit_active or card.time!=proof_time or card.peak!=game._max_combo or card.score!=r.score() or card.rank!=r.rank_letter() or not game._hud._scorecard_overlay.visible or r.offers.size()!=3:
			failed = "scorecard mismatch "+str(card)
		if mix and r.paid_mix<=0:
			failed = "incomplete mode"
		print("Cleared ",chapter,"  ",r.rank_letter(),"  ",r.score()," pts   ×",r.peak,"  ",snappedf(r.elapsed,0.01),"s   2/2   ",r.wounds," wounds, ",r.kills," targets  $",r.wallet)
	if hold==(96 if film else 5):
		choose = 0
		for perk in ["encore","tempo","duet","echo"]:
			if perk in r.offers:
				choose = r.offers.find(perk)
				break
		saved_perk = r.offers[choose]
		tap(KEY_1+choose)
	if hold==(166 if film else 10):
		if not paused or r.next_perk!=saved_perk or r.offers:
			failed = "post-win perk"
			return
		won += 1
		attempts = 0
		if single:
			ended = true
			return
		chapter += 1
		tap(KEY_ENTER)

func mark(bounds: Rect2) -> void:
	var r := bounds.grow(16.0)
	var start := Vector2i((r.position/STEP).ceil())
	var end := Vector2i((r.end/STEP).floor())
	flow.fill_solid_region(Rect2i(start,end-start+Vector2i.ONE))

func refresh_map() -> void:
	var stamp := ""
	for panel in get_nodes_in_group("shortcuts"):
		stamp += "." if panel.broken else "#"
	for d in game._doors:
		stamp += "x" if d.locked else "-"
	if doors==stamp:
		return
	doors = stamp
	blocked.clear()
	next_path = 0
	flow.clear()
	flow.region = Rect2i(Vector2i.ZERO,Vector2i(game._bounds/STEP))
	flow.cell_size = Vector2.ONE*STEP
	flow.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	flow.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	flow.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	flow.update()
	for panel in get_nodes_in_group("shortcuts"):
		if not panel.broken:
			mark(panel.bounds)
	for r in game._level_data.walls:
		mark(r)
	for prop in game._level_data.props:
		mark(prop.rect)
	for d in game._doors:
		if d.locked:
			var v: Vector2 = d.get_center_global()-d.position
			mark(Rect2(d.position,v*2).abs().grow(6))

func cell(at: Vector2) -> Vector2i:
	var center := Vector2i((at/STEP).round())
	for rad in 12:
		var best := 1e8
		var found := center
		for x in range(center.x-rad,center.x+rad+1):
			for y in range(center.y-rad,center.y+rad+1):
				var index := Vector2i(x,y)
				if flow.is_in_boundsv(index) and not flow.is_point_solid(index):
					var dist := (Vector2(index)*STEP).distance_to(at)
					if dist<best:
						best = dist
						found = index
		if best<1e8:
			return found
	return center

func direct(a: Vector2,b: Vector2) -> bool:
	if a.distance_squared_to(b)<1:
		return true
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = hero._col.shape
	query.transform = Transform2D(0,a)
	query.motion = b-a
	query.collision_mask = 1|64
	var result: PackedFloat32Array = game.space().cast_motion(query)
	if result[0]<0.999:
		return false
	var hit: Dictionary = game._ray(a,b,8)
	if hit.is_empty():
		return true
	var d = hit.collider.get_meta("door_root")
	return not d._is_open and not d.locked

func walk_to(where: Vector2) -> Vector2:
	var here: Vector2 = hero.position
	if where==INVALID or where.distance_to(here)<7:
		return Vector2.ZERO
	if age>=next_path or goal.distance_to(where)>35 or path.is_empty():
		goal = where
		path = flow.get_point_path(cell(here),cell(where))
		next_path = age+11
		if path.is_empty():
			blocked[where] = true
			return Vector2.ZERO
		while path.size()>1 and here.distance_to(path[0])<11:
			path.remove_at(0)
		for i in range(mini(22,path.size()-1),0,-1):
			if direct(here,path[i]):
				path = path.slice(i)
				break
	while path.size()>1 and here.distance_to(path[0])<8:
		path.remove_at(0)
	var dest: Vector2 = path[0] if path else where
	if dest.distance_to(here)<6 and where.distance_to(here)>15:
		dest = where
	return here.direction_to(dest)

func aim(dir: Vector2,distance: float) -> void:
	if dir==Vector2.ZERO:
		return
	var origin: Vector2 = hero.get_global_transform_with_canvas().origin
	var last: Vector2 = hero.pointer
	var target := origin+dir*clampf(distance*hero._camera.zoom.x,100,435)
	for i in 2:
		var amount := target[i]-origin[i]
		if target[i]>Vector2(1230,666)[i] and amount>0:
			target = origin+(target-origin)*(Vector2(1230,666)[i]-origin[i])/amount
		elif target[i]<50 and amount<0:
			target = origin+(target-origin)*(50-origin[i])/amount
	var ev := InputEventMouseMotion.new()
	ev.position = target
	ev.global_position = target
	ev.relative = target-last
	root.push_input(ev,true)

func move(dir: Vector2) -> void:
	if absf(dir.x)>0.30:
		Input.action_press("move_left" if dir.x<0 else "move_right",absf(dir.x))
	if absf(dir.y)>0.30:
		Input.action_press("move_up" if dir.y<0 else "move_down",absf(dir.y))

func drive() -> void:
	var here: Vector2 = hero.position
	var gear: Dictionary = DATA.WEAPONS[hero.weapon_id]
	var gun: bool = gear.type=="gun" and hero.ammo>0
	var ready: bool = hero._attack_cooldown<=0.001
	var gun_item
	var goal_item
	var nearest
	var visible
	var danger
	var closest := 1e6
	var sight := 1e6
	var armed := 1e6
	var priority := 1e6
	var level_goal := INVALID
	for e in game._enemies:
		if e.state==e.State.DEAD or e.sleeping or not game.same_floor(e.position):
			continue
		var dist := here.distance_to(e.position)
		if dist<closest:
			nearest = e
			closest = dist
		if dist>(620 if gun else 260):
			continue
		if not game._ray(here,e.position,1|8 if gun else 1|8|64|32).is_empty():
			continue
		var cost: float = dist-(60 if e._warn>0 else 0)
		if e._warn>0 and e.state==e.State.ATTACK and e._warn<0.19:
			danger = e
		if e.enemy_type=="dog" and dist<235:
			cost -= 110
		if sight>cost:
			visible = e
			sight = cost
	var threat = visible if visible else nearest
	var need_weapon: bool = hero.weapon_id=="fists" and threat!=null and threat.enemy_type in ["dog","heavy"]
	for wp in get_nodes_in_group("pickups"):
		if wp.is_queued_for_deletion() or wp.is_thrown or wp.position in blocked or not game.same_floor(wp.position):
			continue
		var dist := here.distance_to(wp.position)
		if wp.weapon_id=="terminal":
			continue # Verify that every chapter can finish without detours.
		if wp.weapon_id in ["tape","console"]:
			if dist<priority:
				goal_item = wp
				priority = dist
		elif need_weapon and wp.weapon_id in ["katana","mic_stand","mirror_shard","bottle"] and dist<armed:
			gun_item = wp
			armed = dist
		elif wp.ammo>0 and wp.weapon_id in ["pistol","shotgun","smg"]:
			var score: float = dist-float(mini(wp.ammo,15))*6.0
			if score<armed:
				gun_item = wp
				armed = score
	# Don't walk to a pickup when the bot would refuse to interact with it.
	# Otherwise a nearby stationary guard can leave the bot waiting forever.
	var pickup_safe: bool = need_weapon or game._exit_active or not visible or sight>125
	if game._exit_active:
		for obj in get_nodes_in_group("clues"):
			if game.same_floor(obj.position) and not obj.collected and here.distance_to(obj.position)<priority:
				goal_item = obj
				priority = here.distance_to(obj.position)
		if goal_item:
			level_goal = goal_item.position
		else:
			level_goal = game._exit_rect.get_center()
	elif goal_item and (not nearest or priority<closest*0.62) and not visible:
		level_goal = goal_item.position
	elif gun_item and pickup_safe and (not gun or hero.ammo<=1) and (need_weapon or not visible or (armed<closest-56 and not gun)):
		level_goal = gun_item.position
	elif nearest:
		level_goal = nearest.position
	elif goal_item:
		level_goal = goal_item.position
	if game.stairs and not game.downstairs_left and ((game.floor_index==0 and not game._exit_active) or (game.floor_index==1 and game._exit_active and not goal_item)):
		level_goal = game.stairs[game.floor_index]
		if game.near_stairs():
			path.clear()
			if not hero._interacting:
				Input.action_press("interact")
			return
	# After a failed rush, try the lower entrance to the studio.
	if state.run.chapter==1 and attempts%4>=2 and here.x<350 and level_goal.x>355 and here.y>365 and not visible:
		level_goal = Vector2(410,560)
	var intended := walk_to(level_goal)
	var step := intended
	var facing := intended
	var aim_distance := 137.0
	var action := ""
	if visible:
		var pos: Vector2 = visible.position
		var dist := here.distance_to(pos)
		facing = here.direction_to(pos)
		aim_distance = dist
		if visible.state==visible.State.DOWNED and dist<52 and hero._find_nearest_downed(58):
			action = "interact"
		elif gun:
			var future: Vector2 = pos+visible.velocity*(dist/1150.0)
			if game._ray(here,future,1|8).is_empty():
				facing = here.direction_to(future)
			if ready and dist<gear.range:
				action = "attack"
			if dist<(205 if visible.enemy_type=="dog" else 134) and visible.state!=visible.State.DOWNED:
				step = -facing
			elif dist<300:
				step = Vector2.ZERO
		elif gear.type=="gun":
			action = "throw_weapon"
		elif need_weapon:
			if not gun_item:
				step = -facing
		elif ready and dist<gear.range+12:
			action = "attack"
		if not need_weapon and not gun and dist>40 and direct(here,pos) and level_goal!=gun_item_position(gun_item):
			step = facing
		if dist>435 and gun:
			Input.action_press("look_ahead")
	if danger and danger.weapon_id in ["pistol","smg","shotgun"]:
		var evade := here.direction_to(danger.position).orthogonal()*deviation
		step = evade if direct(here,here+evade*51) else -evade
	if level_goal!=INVALID and level_goal.distance_to(here)<49 and not hero._interacting:
		if (goal_item and level_goal==goal_item.position) or (gun_item and level_goal==gun_item.position):
			if pickup_safe:
				# A nearby clue can be around a corner. Keep following the
				# path until the same line-of-sight check as E succeeds.
				if goal_item and level_goal==goal_item.position and goal_item.is_in_group("clues") and not hero._find_nearest_clue(58):
					move(intended)
					return
				if goal_item and level_goal==goal_item.position and goal_item.is_in_group("pickups"):
					move(intended)
					return
				if gun_item and level_goal == gun_item.position:
					if pickup_target != level_goal:
						pickup_target = level_goal
						pickup_tries = 0
					pickup_tries += 1
					if pickup_tries > 12:
						blocked[level_goal] = true
						return
					if pickup_tries > 5 and here.distance_to(level_goal) > 4:
						move(here.direction_to(level_goal))
						return
				step = Vector2.ZERO
				if gun_item and level_goal==gun_item.position:
					action = "throw_weapon"
					if visible:
						facing = -here.direction_to(visible.position)
				else:
					action = "interact"
				next_path = 0
				last_proof = age
	if intended!=Vector2.ZERO and not visible:
		var hit: Dictionary = game._ray(here,here+intended*68,1|32|64|8)
		if hit and hit.collider.has_method("shatter") and ready:
			facing = intended
			action = "attack" if gear.type!="gun" or gun else "throw_weapon"
	if age-last_proof>200 and age%93<20:
		step = intended.rotated(1.4*deviation)
		if age%93==0:
			deviation *= -1.0
	if attempts>=2:
		var soonest := 0.24
		for shot in game._bullets:
			if shot.hero:
				continue
			var offset: Vector2 = here-shot.pos
			var ahead: float = offset.dot(shot.dir)
			var side: Vector2 = shot.dir.orthogonal()
			if ahead>0 and ahead<minf(shot.remaining,shot.speed*soonest) and absf(offset.dot(side))<20:
				soonest = ahead/shot.speed
				if offset.dot(side)<0:
					side = -side
				step = side if direct(here,here+side*35) else -side
	move(step)
	aim(facing,aim_distance)
	if action:
		Input.action_press(action)
	if debug and age%120==0:
		print("at ",age," ",here.round()," hp",hero.hp," ",hero.weapon_id," ",hero.ammo," goal ",level_goal.round()," walk ",step.snapped(Vector2.ONE*0.1)," path ",path.slice(0,2)," act ",action," left ",game._alive_enemies)

func gun_item_position(item) -> Vector2:
	return item.position if item else INVALID
