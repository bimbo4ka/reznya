extends SceneTree

# Physics probes exercise the production scenes. Extra obstructions/panes are
# built outside the map for repeatable tests with no nearby random patrol.
const DATA := preload("res://scripts/data/level_data.gd")
const Lane := Vector2(2400,1200)
var world
var hero
var state
var audio
var checks := 0
var failures := 0

func _initialize() -> void:
	begin.call_deferred()

func check(ok: bool,what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ",what)

func frame(n:=1) -> void:
	for i in n:
		await process_frame

func key(k: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = k
		event.physical_keycode = k
		event.pressed = down
		root.push_input(event,true)

func point(pos: Vector2) -> void:
	var mouse := InputEventMouseMotion.new()
	mouse.position = pos
	mouse.global_position = pos
	mouse.relative = Vector2(2,1)
	root.push_input(mouse,true)

func reset(level:=0) -> void:
	state.start_level(level)
	await scene_changed
	await frame(6)
	world = current_scene
	hero = world._player
	for enemy in world._enemies:
		enemy.set_physics_process(false)
		enemy._move_pending = false

func add_glass(at: Vector2) -> StaticBody2D:
	var pane: StaticBody2D = load("res://scripts/entities/glass_wall.gd").new()
	pane.setup(Rect2(at-Vector2(5,66),Vector2(10,132)),world)
	world._map.add_child(pane)
	return pane

func begin() -> void:
	state = root.get_node("GameState")
	audio = root.get_node("AudioSynth")
	state.use_profile("")
	state.prefs.source = ""
	state.prefs.restore_keys()
	await reset()
	await camera_and_restart()
	await combat_impacts()
	await door_physics()
	await door_triggers()
	await doorway_detour()
	await perception()
	await projectile_dodge()
	await panes_and_props()
	await reactive_furniture()
	await interactions()
	await last_round()
	await blade_and_dash()
	await crowd_and_posts()
	await return_to_posts()
	await squad_behavior()
	await tactical_roles()
	await hidden_passages()
	await stair_access()
	await evidence_lock()
	await delivery_effects()
	await audio_drain()
	print("PASS " if failures==0 else "FAIL ",checks," checks, R restart, shift, acceleration, projectiles, wound, doors, perception, ammo, props, glass, finishers, clue safety")
	quit(int(failures!=0))

func tactical_roles() -> void:
	await reset()
	var shooter = world._enemies[1]
	var hunter = world._enemies[4]
	var guard = world._enemies[2]
	for unit in [shooter,hunter,guard]:
		world._reserve(unit)
	var entrance: Vector2 = world._doors[0].get_frame_center()
	guard.position = entrance+Vector2(40,0)
	shooter.position = entrance+Vector2(262,0)
	shooter.investigate(entrance)
	check(shooter._guard.distance_to(entrance)>=200 and shooter._guard.distance_to(entrance)<=270,"gunner covers entrance")
	# The two south entrances are connected through the sound booth.
	entrance = Vector2(1302,922)
	guard.position = entrance+Vector2.UP*40
	hunter.position = entrance+Vector2(-180,-90)
	hunter.investigate(entrance)
	check(hunter._via.is_finite() and hunter._via!=entrance,"hunter bypasses occupied entrance")
	await reset(1)
	var dog = world._enemies[10]
	var heavy = world._enemies[14]
	world._reserve(dog)
	world._reserve(heavy)
	var dir := Vector2.RIGHT
	check(dog.enemy_type=="dog" and dog._nav_agent.max_speed>=315,"dog sprint")
	check(not dog.take_hit(0,dir,false,"fists") and dog._hp==1 and dog.state!=dog.State.DOWNED,"dog resists fists")
	var door = world._doors[0]
	var before: float = door._target_angle
	door._on_body_entered(dog)
	check(door._target_angle==before,"dog cannot trigger door")
	check(dog.take_hit(1,dir,false,"pistol"),"dog falls to one bullet")
	for source in ["door","pistol","fists"]:
		heavy._warn = 0.3
		heavy.apply_knockdown(dir,3.2,source)
		check(heavy._warn==0 and heavy._stagger==0.35 and heavy.state!=heavy.State.DOWNED,"heavy resists "+source)
	check(not heavy.take_hit(2,dir,false,"katana") and heavy._hp==1,"heavy resists first blade hit")
	check(heavy.take_hit(1,dir,false,"pistol"),"heavy dies to second hit")
	await reset(1)
	heavy = world._enemies[14]
	world._reserve(heavy)
	heavy.apply_knockdown(dir,3.2,"bottle")
	check(heavy.state==heavy.State.DOWNED,"heavy falls to thrown bottle")

func camera_and_restart() -> void:
	check(world.get_node("Field/Pixels").disable_3d and hero.get_world_2d()==world._nav_region.get_world_2d(),"same physics in pixels")
	check(not state.run.entered and hero.hp==1 and hero.collision_mask==109,"safe corridor with one heart")
	check(get_nodes_in_group("glass").size()==world._level_data.glass_walls.size(),"spawn level panes")
	check(get_nodes_in_group("pickups").size()==world._level_data.weapons.size(),"pickup group")
	check(get_nodes_in_group("doors").size()==world._level_data.doors.size(),"doors group")
	check(world._nav_region.navigation_polygon.parsed_collision_mask==65,"navigation solids")
	for e in world._enemies:
		check(e.collision_mask==109 and e._nav_agent.avoidance_enabled and e._nav_agent.radius==15.0,"actor collision and avoidance")
	check(audio._music_player.playing and audio._current_track=="side_a","music starts")
	var old: int = world.get_instance_id()
	var track = audio._music_player.get_stream_playback()
	check(hero._camera.zoom.is_equal_approx(Vector2.ONE*1.10),"wide camera")
	check(not InputMap.has_action("strong") and not InputMap.has_action("rush"),"no old actions")
	check(state.prefs.bound.restart==KEY_R,"restart binding")
	point(Vector2(1200,360))
	var normal: Vector2 = hero._get_look_ahead_offset()
	check(is_equal_approx(normal.length(),115.6),"normal camera cap")
	var held := InputEventKey.new()
	held.physical_keycode = KEY_SHIFT
	held.keycode = KEY_SHIFT
	held.pressed = true
	held.shift_pressed = true
	Input.parse_input_event(held)
	Input.flush_buffered_events()
	check(Input.is_action_pressed("look_ahead"),"Shift binding")
	check(is_equal_approx(hero._get_look_ahead_offset().length(),hero._aim().limit_length(680).length()*0.58),"Shift formula")
	await frame(32)
	check(hero._camera.offset.x>320 and hero.get_global_transform_with_canvas().origin.x>50,"camera scrolls to cursor")
	var release := held.duplicate()
	release.pressed = false
	release.shift_pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	point(Vector2(640,360))
	await frame(36)
	check(hero._camera.offset.length()<7,"release camera")
	Input.action_press("move_right")
	await frame(2)
	check(hero.velocity.x>0 and hero.velocity.x<hero.MOVE_SPEED,"ramp")
	await frame(9)
	check(is_equal_approx(hero.velocity.x,hero.MOVE_SPEED),"cruise")
	Input.action_release("move_right")
	await frame(2)
	await frame(3)
	check(hero.velocity==Vector2.ZERO,"stop in four physics steps")
	hero.take_damage(1,Vector2.RIGHT)
	hero.take_damage(1,Vector2.RIGHT)
	check(hero.is_dead and hero.hp==0 and world._hud._health==0 and world.run.fail_streak==1,"single lethal hit, one defeat")
	key(KEY_R)
	await frame(9)
	check(current_scene.get_instance_id()!=old and current_scene._player.hp==1 and not paused,"R restarts")
	check(audio._music_player.get_stream_playback()==track and audio._music_player.playing,"same music playback")
	current_scene._player.take_damage(5,Vector2.LEFT)
	await frame(3)
	check(current_scene._hud._mode=="dead","defeat")
	key(KEY_R)
	await frame(6)
	check(current_scene._player.hp==1 and audio._music_player.get_stream_playback()==track,"R after defeat")

func combat_impacts() -> void:
	await reset()
	world.begin_combat()
	hero.set_physics_process(false)
	hero.position = Lane
	var foe = world._enemies[0]
	foe.position = Lane+Vector2.RIGHT*62
	foe.weapon_id = "pistol"
	foe._ammo = 8
	hero._perform_melee_hit(DATA.WEAPONS.fists,Vector2.RIGHT)
	check(hero.velocity.x>=200 and hero.position.x>Lane.x,"short melee step")
	check(hero._lunge_cd>=0.45,"lunge recovery")
	foe.apply_knockdown(Vector2.RIGHT)
	foe._ai_boot_delay = 0
	await frame(2)
	var gun = get_nodes_in_group("pickups").back()
	check(foe.weapon_id=="fists" and gun.weapon_id=="pistol" and gun.ammo==4,"knockdown disarms")
	foe._downed_timer = 0
	foe._physics_process(0.016)
	foe._physics_process(0.016)
	check(foe.weapon_id=="pistol" and foe._ammo==4 and gun.is_queued_for_deletion(),"recover nearby gun")
	for id in ["smg","shotgun"]:
		world.drop_weapon_from_enemy(id,Lane,20)
		check(get_nodes_in_group("pickups").back().ammo==(8 if id=="smg" else 2),"limited "+id)
	world._obstacle(Rect2(Lane+Vector2(128,-50),Vector2(12,100)),1)
	await frame(2)
	foe.take_hit(8,Vector2.RIGHT,false,"shotgun")
	check(foe.velocity.x==400,"shotgun impulse")
	for i in 22:
		foe._physics_process(1.0/60)
	check(foe.position.x>Lane.x+86 and foe.position.x<Lane.x+128 and foe.velocity.is_zero_approx() and foe._drag_marks>0,"slide and wall stop")

	var off_axis = world._enemies[1]
	world._reserve(off_axis)
	off_axis.position = Lane+Vector2(70,23)
	world.spawn_thrown_weapon("bottle",Lane,Vector2.RIGHT)
	await frame(9)
	check(off_axis.state==off_axis.State.DOWNED,"thrown disk catches off-axis guard")

func entry_door():
	for door in world._doors:
		if world._level_data.safe.has_point(door.get_frame_center()+Vector2.DOWN*40):
			return door
	return null

func door_physics() -> void:
	await reset()
	var art = world._floor_layer
	check(not art.wall_caps.visible and art.street.roofs.position==Vector2.ZERO,"fixed overhead studio")
	check(art.wall_tops.z_index>hero.z_index and art.wall_caps.z_index>hero.z_index,"flat and raised walls cover Rin")
	hero.position = entry_door().get_frame_center()+Vector2(-66,44)
	var hit = hero.move_and_collide(Vector2.UP*50)
	check(hit!=null and absf(hero.position.y-entry_door().position.y-24)<1,"Pink Step left entrance wall")
	var d = entry_door()
	var c: Vector2 = d.get_center_global()
	check(d.z_index>hero.z_index,"closed leaf covers Rin")
	check(c.is_equal_approx(d.position+Vector2(40,0)),"true middle")
	var e = world._enemies[0]
	e.position = c+Vector2.UP*51
	var outside = world._enemies[1]
	world._reserve(outside)
	outside.position = c+Vector2.UP*88
	hero.position = c+Vector2.DOWN*58
	await frame(3)
	Input.action_press("move_up")
	await frame(25)
	Input.action_release("move_up")
	check(d.z_index<hero.z_index,"opened leaf clears Rin")
	check(d._is_open and state.run.entered and e.state==e.State.DOWNED and e.velocity.y<0,"approach opens and knocks down")
	check(outside.state!=outside.State.DOWNED,"no knockdown outside radius")
	hero.position = c+Vector2.DOWN*90
	hero.velocity = Vector2.ZERO
	await frame(21)
	var opened: Vector2 = d.get_center_global()
	check(not c.is_equal_approx(opened) and is_equal_approx(d.position.distance_to(opened),40.0),"center rotates")
	d._on_body_entered(hero)
	check(d._is_open,"walking past leaves open")
	e.collision_layer = 0
	outside.collision_layer = 0
	for direction in [1,-1]:
		hero.position = c+Vector2.DOWN*direction*50
		hero.velocity = Vector2.ZERO
		var action := "move_up" if direction==1 else "move_down"
		Input.action_press(action)
		await frame(23)
		Input.action_release(action)
		# Passage test only. Interact now starts a timed execution.
		check(d._is_open and d._body_col.disabled and (hero.position.y-c.y)*direction<-28,"free passage both ways")
	var locked = world._gates[0]
	locked.kick_open(Vector2.UP)
	check(locked.locked and not locked._is_open,"boss gate")
	world._alive_enemies = world._level_data.last_group
	world._check_access()
	await frame(2)
	check(not locked.locked and locked._is_open and locked._body_col.disabled,"clearance automatically opens gates")
	var boss = world._boss
	check(boss._hp==2,"first boss has two hearts")
	hero.position = Lane
	boss.position = Lane+Vector2.RIGHT*42
	boss.armor = false
	hero._perform_melee_hit(DATA.WEAPONS.fists,Vector2.RIGHT)
	check(boss._hp==1 and boss._sidestep>0,"boss loses health and repositions even when Rin is unarmed")
	hero._perform_melee_hit(DATA.WEAPONS.fists,Vector2.RIGHT)
	check(boss.state==boss.State.DEAD,"no invulnerable phase")

func door_triggers() -> void:
	await reset()
	var entry = entry_door()
	var center: Vector2 = entry.get_frame_center()
	var data := DATA.WEAPONS.pistol.duplicate()
	data.spread_deg = 0
	world.fire_gun(center+Vector2.DOWN*60,Vector2.UP,data,true)
	check(not entry._is_open,"door stays shut before impact")
	await frame(9)
	check(entry._is_open and entry._body.collision_layer==0 and entry._body_col.disabled,"bullet opens door on impact")
	await reset()
	entry = entry_door()
	hero.position = center+Vector2.DOWN*54
	hero.weapon_id = "katana"
	hero._perform_melee_hit(DATA.WEAPONS.katana,Vector2.UP)
	check(entry._is_open,"melee opens door")
	await reset()
	entry = entry_door()
	var guard = world._enemies[0]
	guard.position = center+Vector2.DOWN*23
	await frame(4)
	check(entry._is_open and entry._body_col.disabled,"awake guard opens door on approach")

func doorway_detour() -> void:
	await reset()
	var guard = world._enemies[0]
	for other in world._enemies:
		if other!=guard:
			other.collision_layer = 0
			other._nav_agent.avoidance_enabled = false
	var door = world._doors[0]
	door.kick_open(Vector2.RIGHT,false)
	await frame(24)
	# Approach the hinge from behind the open leaf, then take the reverse path.
	var c: Vector2 = door.get_frame_center()
	for target in [c+Vector2(-56,-25),c+Vector2(123,-95)]:
		guard.position = c+Vector2(123,-95) if target.x<door.position.x else c+Vector2(-56,-25)
		guard.velocity = Vector2.ZERO
		guard._nav_agent.target_position = target
		for i in 150:
			await physics_frame
			guard._move_along_nav(180,1.0/60)
			if guard.position.distance_to(target)<17:
				break
		check(guard.position.distance_to(target)<17,"guard rounds open door toward "+str(target))

func perception() -> void:
	await reset()
	hero.set_physics_process(false)
	var e = world._enemies[0]
	hero.position = Lane+Vector2.LEFT*28
	e.position = Lane
	e.rotation = 0
	hero._camera.reset_smoothing()
	hero._camera.force_update_scroll()
	await frame(2)
	check(not e._can_see_player(),"28px behind")
	hero.position = Lane+Vector2.LEFT*21
	check(e._can_see_player(),"21px close")
	hero.position = Lane+Vector2.RIGHT*100
	check(e._can_see_player(),"front visible")
	var wall = world._obstacle(Rect2(Lane+Vector2(50,-100),Vector2(14,200)),1)
	await frame(2)
	e.state = e.State.PATROL
	e.hear_noise(Lane+Vector2.RIGHT*139,300)
	check(e.state==e.State.PATROL,"concrete attenuates beyond 135")
	e.hear_noise(Lane+Vector2.RIGHT*134,300)
	check(e.state==e.State.INVESTIGATE,"concrete within 135")
	wall.queue_free()
	await frame(2)
	e.state = e.State.PATROL
	e.hear_noise(Lane+Vector2.RIGHT*242,300)
	check(e.state==e.State.INVESTIGATE,"unobstructed noise")
	var closed = entry_door()
	e.position = closed.get_center_global()+Vector2.UP*53
	await frame(2)
	e.state = e.State.PATROL
	e.hear_noise(e.position+Vector2.DOWN*110,217)
	check(e.state==e.State.PATROL,"closed door attenuates")
	var foe = world._enemies[6]
	world._reserve(foe)
	var data: Dictionary = DATA.WEAPONS.pistol
	check(foe._ammo==data.ammo and foe.weapon_id=="pistol","actual magazine")
	foe.position = Lane+Vector2(0,350)
	foe.rotation = -PI/2
	check(not foe._on_screen(),"guard beyond lower edge")
	foe._fire_gun(data,Vector2.RIGHT)
	check(not foe._can_see_player() and foe._ammo==data.ammo,"no shots from outside the screen")
	foe.position = Lane+Vector2(0,100)
	foe._fire_gun(data,Vector2.RIGHT)
	check(foe._ammo==data.ammo-1,"shot spends ammo")
	foe.take_hit(4,Vector2.LEFT)
	var item = get_nodes_in_group("pickups").back()
	check(item.weapon_id=="pistol" and item.ammo==4,"drop remaining rounds")
	foe = world._enemies[10]
	world._reserve(foe)
	foe.position = Lane+Vector2(0,150)
	for i in data.ammo:
		foe._fire_gun(data,Vector2.RIGHT)
	check(foe.weapon_id=="fists" and foe._ammo==0,"out of ammo")

func projectile_dodge() -> void:
	await reset()
	world.begin_combat()
	hero.position = Lane+Vector2.RIGHT*220
	hero.set_physics_process(false)
	var hp: int = hero.hp
	var data := DATA.WEAPONS.pistol.duplicate()
	data.spread_deg = 0
	world.fire_gun(Lane,Vector2.RIGHT,data,false)
	await frame(4)
	check(hero.hp==hp and world._bullets.size()==1 and world._bullets[0].speed==1400.0,"enemy shot takes time to arrive")
	hero.position.y += 52
	await frame(15)
	check(hero.hp==hp,"moving off the path dodges an enemy shot")
	hero.position.y -= 52
	world.fire_gun(Lane,Vector2.RIGHT,data,false)
	await frame(19)
	check(hero.hp==hp-1,"remaining on the path costs a heart")

func panes_and_props() -> void:
	await reset()
	world.begin_combat()
	hero.set_physics_process(false)
	hero.position = Lane
	hero.rotation = 0
	hero.weapon_id = "pistol"
	var a = add_glass(Lane+Vector2(60,0))
	var b = add_glass(Lane+Vector2(148,0))
	var table = world._obstacle(Rect2(Lane+Vector2(87,-32),Vector2(33,64)),64)
	var foe = world._enemies[0]
	foe.position = Lane+Vector2(220,0)
	await frame(3)
	hero._update_laser()
	check(hero._laser_color==hero.AIM_GLASS and hero._laser_end.x<60,"laser on glass")
	var data := DATA.WEAPONS.pistol.duplicate()
	data.spread_deg = 0
	world.fire_gun(Lane,Vector2.RIGHT,data,true)
	check(world._bullets[0].speed==1600 and not a.broken and not b.broken and foe.state!=foe.State.DEAD,"no instant shot")
	await frame(4)
	check(not is_instance_valid(a) and is_instance_valid(b) and world._bullets.size()==1,"only the first pane has broken")
	await frame(11)
	check(not is_instance_valid(b) and foe.state==foe.State.DEAD,"shoot through both panes over table")
	check(not world._sparks.is_empty(),"impact sparks")
	check(not foe._severed and world._decal_layer._blood_pools.size()>0 and world._parts.is_empty(),"light impact blood")
	check(world.run.kills==1 and world.run.score()==100,"kill scored once")
	await frame(7)
	var next = world._enemies[1]
	next.position = Lane+Vector2(190,0)
	await frame(2)
	hero._update_laser()
	check(hero._laser_color==hero.AIM_FOE and hero._laser_end.x>130,"red laser ignores furniture")
	check(hero.test_move(hero.global_transform,Vector2.RIGHT*96),"table blocks motion")
	table.queue_free()
	var cover = world._obstacle(Rect2(Lane+Vector2(55,-80),Vector2(12,160)),1)
	await frame(3)
	world.fire_gun(Lane,Vector2.RIGHT,data,true)
	await frame(7)
	check(next.state!=next.State.DEAD and world._bullets.is_empty(),"solid wall stops shots")
	cover.queue_free()
	var pane = add_glass(Lane+Vector2(43,0))
	await frame(2)
	hero.weapon_id = "mic_stand"
	hero._perform_melee_hit(DATA.WEAPONS.mic_stand,Vector2.RIGHT)
	check(pane.broken and world._decal_layer._glass_shards.size()>20,"melee glass and splinters before decal cache flush")
	await frame(5)
	next.position = Lane+Vector2(58,0)
	hero._perform_melee_hit(DATA.WEAPONS.mic_stand,Vector2.RIGHT)
	check(world.run.combo==2 and world.run.kills==2,"melee joins combo")
	var third = world._enemies[2]
	third.position = Lane+Vector2(54,0)
	await frame(4)
	hero.weapon_id = "katana"
	hero._perform_melee_hit(DATA.WEAPONS.katana,Vector2.RIGHT)
	check(third._severed and world._parts.size()>0 and world.run.kills==3,"katana impact")
	check(world._hud._mode=="play" and not paused and world.run.offers.is_empty(),"no perk mid-combat")
	await frame(6)
	pane = add_glass(Lane+Vector2(26,0))
	var obj = world.spawn_weapon_pickup("bottle",Lane)
	await frame(2)
	obj.launch(Vector2.RIGHT,900,true)
	await frame(4)
	check(not is_instance_valid(pane) and obj.is_thrown and obj.position.x>Lane.x+26 and obj.throw_velocity.length()<540,"throw continues slower through glass")
	var guard = world._enemies[3]
	guard.position = Lane+Vector2(0,330)
	var obstacle = add_glass(guard.position+Vector2.RIGHT*21)
	guard.state = guard.State.SEARCH
	await frame(3)
	guard._move_pending = true
	guard._on_safe_velocity(Vector2.RIGHT*218)
	check(obstacle.broken,"pursuing enemy breaks pane on slide")

func right_click() -> void:
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_RIGHT
		click.position = root.get_final_transform()*hero.pointer
		click.global_position = click.position
		click.pressed = down
		Input.parse_input_event(click)
		Input.flush_buffered_events()
		await frame(2)

func reactive_furniture() -> void:
	await reset()
	var desk: Vector2 = world._level_data.props.filter(func(p): return p.label=="РЕСЕПШН")[0].rect.get_center()
	var mirror: Vector2 = world._level_data.props.filter(func(p): return p.label=="ЗЕРКАЛО")[0].rect.get_center()
	world._react_to_round(desk-Vector2(15,0),desk)
	check(world._pages.size()==3,"paper rises above reception")
	world._react_to_round(desk,desk+Vector2(9,0))
	check(world._pages.size()==3,"single burst per crossing")
	world._react_to_round(mirror-Vector2(6,0),mirror)
	check(not world._sparks.is_empty(),"mirror sparks")
	await frame(54)
	check(world._pages.is_empty(),"pages settle onto decals")

func interactions() -> void:
	await reset()
	world.begin_combat()
	hero.set_physics_process(false)
	var note = get_nodes_in_group("clues")[0]
	var foe = world._enemies[0]
	hero.position = note.position
	foe.position = hero.position+Vector2.LEFT*370
	foe.state = foe.State.ATTACK
	await frame(2)
	hero._perform_interact()
	check(not paused and not note.collected and not hero._hint.is_empty(),"no reading during nearby attack")
	foe.position = hero.position+Vector2.LEFT*390
	hero.weapon_id = "pistol"
	hero.ammo = 2
	world.spawn_weapon_pickup("shotgun",hero.position,2)
	hero._perform_interact()
	check(hero.weapon_id=="shotgun" and not note.collected,"gun before clue")
	hero._perform_interact()
	check(paused and note.collected and world._hud._mode=="clue" and world.run.clues==1,"read at safe distance")
	key(KEY_E)
	await frame(4)
	check(not paused and not hero._find_nearest_clue(58),"close note")
	hero.position = Lane
	hero.weapon_id = "fists"
	hero.ammo = -1
	var item = world.spawn_weapon_pickup("pistol",Lane+Vector2.RIGHT*77,3)
	world.spawn_weapon_pickup("smg",Lane,0)
	hero._update_highlights()
	check(item.highlighted and hero.weapon_id=="fists","loaded gun highlighted without automatic pickup")
	hero.velocity = Vector2.RIGHT*300
	hero._attack_cooldown = 0.4
	hero._perform_interact()
	check(hero.weapon_id=="pistol" and hero.ammo==3 and hero.velocity.x==300 and hero._attack_cooldown==0.4,"running E pickup")
	world.spawn_weapon_pickup("shotgun",Lane,2)
	hero._perform_interact()
	check(hero.weapon_id=="shotgun" and hero._find_nearest_pickup(78).ammo==3,"swap preserves ammunition")
	hero.velocity = Vector2.ZERO
	foe.position = Lane+Vector2.RIGHT*51
	foe.apply_knockdown(Vector2.RIGHT)
	# The finish line is clear, but the destination overlaps the corner.
	var table = world._obstacle(Rect2(Lane+Vector2(28,5),Vector2(10,17)),64)
	await frame(2)
	hero._perform_interact()
	hero.take_damage(1,Vector2.RIGHT)
	check(not hero.is_dead and hero._strikes==1 and foe.state==foe.State.DOWNED,"first strike protected")
	hero._physics_process(0.075)
	check(hero._strikes==2 and foe.state==foe.State.DOWNED,"second strike")
	hero._physics_process(0.075)
	hero._physics_process(0.08)
	check(hero._finish_time==0 and hero._guard_time==0,"release controls and protection")
	check(foe.state==foe.State.DEAD and hero.position==Lane and hero.hp==1 and foe._severed,"finish without teleport into corner or healing")
	table.queue_free()
	var second = world._enemies[1]
	world._reserve(second)
	second.position = Lane+Vector2.RIGHT*53
	second.apply_knockdown(Vector2.RIGHT)
	world._obstacle(Rect2(Lane+Vector2(24,-14),Vector2(6,35)),1)
	await frame(3)
	hero._perform_interact()
	check(second.state==second.State.DOWNED and hero.position==Lane,"no finish through wall")

func last_round() -> void:
	await reset()
	world.begin_combat()
	hero.weapon_id = "pistol"
	hero.ammo = 1
	hero.rotation = PI
	hero._perform_attack(DATA.WEAPONS.pistol)
	check(hero.ammo==0 and world._hud._rounds==0 and world._hud._equipment=="pistol","last round updates HUD")
	check(world._shells.size()==1 and hero._empty_click_delay>0,"one casing and delayed click")
	await frame(21)
	check(hero._empty_click_delay<=0,"empty cue consumed")
	hero._perform_attack(DATA.WEAPONS.pistol)
	check(hero.weapon_id=="fists" and world._shells.size()==1 and get_nodes_in_group("pickups").any(func(w): return w.is_thrown and w.ammo==0),"empty press throws gun")
	await frame(20)
	check(world._shells.is_empty(),"casing settled")

func blade_and_dash() -> void:
	await reset()
	hero.weapon_id = "pistol"
	hero.ammo = 3
	hero._perform_attack(DATA.WEAPONS.pistol)
	await right_click()
	check(hero._swing_visual==0 and hero.ammo==2,"shot blocks RMB")
	await frame(18)
	await right_click()
	var direction: int = hero._swing_dir
	check(hero._attack_cooldown>0 and hero._swing_visual>0,"RMB swing starts shared recovery")
	Input.action_press("attack")
	await right_click()
	Input.action_release("attack")
	check(hero.ammo==2 and hero._swing_dir==direction,"LMB plus RMB cannot cancel swing")
	await frame(19)
	await right_click()
	check(hero._swing_dir==-direction,"next swing reverses")
	await reset()
	world.begin_combat()
	hero.set_physics_process(false)
	hero.position = Lane
	hero.rotation = 0
	var guard = world._enemies[0]
	guard.enemy_type = "heavy"
	guard._hp = 2
	guard.position = Lane+Vector2.RIGHT*63
	hero._slash()
	var landed: Vector2 = hero.position
	hero._slash()
	check(guard._hp==1 and hero._lunge_cd>=0.45,"one hit per swing")
	hero._attack_cooldown = 0
	hero._lunge_cd = 0.1
	hero._slash()
	check(guard.state==guard.State.DEAD and hero.position==landed,"second swing cannot chain lunges")
	await reset()
	hero.position = Lane
	world._obstacle(Rect2(Lane+Vector2(45,-25),Vector2(95,50)),64)
	var pane = add_glass(Lane+Vector2(32,0))
	await frame(2)
	Input.action_press("move_right")
	Input.action_press("dash")
	await frame(2)
	Input.action_release("dash")
	Input.action_release("move_right")
	await frame(17)
	check(not is_instance_valid(pane) and hero.position.x-hero._col.shape.radius>=Lane.x+140 and hero.collision_mask==109 and hero._dash_cd>0,"dash breaks glass and clears table")

	await frame(40)
	hero.position = Lane+Vector2.DOWN*150
	var start: Vector2 = hero.position
	world._obstacle(Rect2(start+Vector2(45,-25),Vector2(95,50)),64)
	world._obstacle(Rect2(start+Vector2(145,-25),Vector2(15,50)),1)
	await frame(2)
	Input.action_press("move_right")
	Input.action_press("dash")
	await frame(2)
	Input.action_release("dash")
	Input.action_release("move_right")
	await frame(18)
	check(hero.position.x<start.x+32 and hero.collision_mask==109,"wall behind table returns to safe edge")

func crowd_and_posts() -> void:
	await reset()
	var guard = world._enemies[0]
	var guest = world._civilians[0]
	check(world._civilians.size()==3 and not guest.is_in_group("enemies") and guest.collision_mask==105,"separate crowd")
	for e in world._enemies:
		check(e.patrol_points.size()==1,"Pink Step fixed post")
	world.emit_noise(guest.position,600)
	check(guest.state==guest.State.IDLE,"quiet before entry")
	world.begin_combat()
	for e in world._enemies.slice(1):
		check(e.sleeping and not e.visible and e.collision_layer==0,"reserve hidden before alarm")
	hero.position = world._enemies[1].position
	guard._die(Vector2.RIGHT)
	world.emit_noise(guard.position,1000)
	var responders := []
	var nearest_post := INF
	for e in world._enemies.slice(1,world._total_enemies-world._level_data.last_group):
		check(e.visible and e.collision_layer==4 and not e.sleeping,"wave awake")
		if e.state==guard.State.INVESTIGATE:
			responders.append(e)
		else:
			check(e._watch_time>0,"hold entrance")
			nearest_post = minf(nearest_post,e.position.distance_to(guard.position))
		check(e.position.distance_to(hero.position)>=240,"no wave spawn beside Rin")
	check(responders.size()==2,"only two responders")
	if responders.size()==2:
		check(responders[0]._ai_boot_delay!=responders[1]._ai_boot_delay,"staggered response")
		for unit in responders:
			check(unit.position.distance_to(guard.position)<=nearest_post,"nearest guards respond")
	check(guest.state==guest.State.PANIC,"alarm reaches guests")
	check(world._boss.sleeping and world._boss.state==guard.State.PATROL,"locked office stays idle")
	await frame(110)
	for person in world._civilians:
		check(person.state==person.State.COWER and person.position.distance_to(person.refuge)<13,"guest reached shelter")
	var total = world._alive_enemies
	world.run.combo = 3
	world.run.remaining = 2
	world.run.points = 500
	guest.position = Lane+Vector2.RIGHT*60
	await frame(2)
	var data := DATA.WEAPONS.pistol.duplicate()
	data.spread_deg = 0
	world.fire_gun(Lane,Vector2.RIGHT,data,true)
	await frame(9)
	check(guest.state==guest.State.DEAD and world._bullets.back().pos.x>Lane.x+100,"civilian does not stop flight")
	check(world.run.points==500 and world.run.combo==0 and world._alive_enemies==total and not hero.is_dead,"civilian ends combo without changing targets")
	for e in world._enemies.slice(1,world._total_enemies-world._level_data.last_group):
		e._die(Vector2.RIGHT)
	check(world._final_open and not world._boss.sleeping and world._boss.visible and world._boss.collision_layer==4,"manager appears after wave")

func return_to_posts() -> void:
	for chapter in [0,1]:
		await reset(chapter)
		hero.set_physics_process(false)
		hero.position = Vector2(-500,-500)
		world.begin_combat()
		for unit in world._enemies:
			unit.set_physics_process(true)
		if chapter==0:
			world._enemies[0]._die(Vector2.RIGHT)
		else:
			world.emit_noise(Vector2(525,394),580)
		var responders := []
		for unit in world._enemies:
			if unit.state==unit.State.INVESTIGATE:
				for other in responders:
					check(unit._slot.distance_to(other._slot)>=56,"separate search positions")
				responders.append(unit)
		check(responders.size()==(2 if chapter==0 else 3),"local investigation")
		await frame(136)
		for unit in responders:
			check(unit.position.distance_to(unit.patrol_points[0])>18,"left post to search")
		await frame(740)
		for unit in responders:
			check(unit.state==unit.State.PATROL and unit.position.distance_to(unit.patrol_points[0])<=18,"returned to post")

func squad_behavior() -> void:
	await reset()
	world.begin_combat()
	hero.set_physics_process(false)
	for i in 7:
		var unit = world._enemies[i]
		world._reserve(unit)
		unit.position = Lane+Vector2.RIGHT*(310-40*i)
	world.emit_noise(Lane,400)
	var goals := {}
	for i in 7:
		var unit = world._enemies[i]
		if i>=4:
			check(unit.state==unit.State.INVESTIGATE,"nearest three investigate")
			goals[unit._nav_agent.target_position] = true
		else:
			check(unit.state==unit.State.PATROL and (unit._watch_time>0)==(i>0),"next three watch")
	check(goals.size()==3,"distinct investigation goals")
	var shooter = world._enemies[6]
	hero.position = Lane+Vector2.RIGHT*280
	shooter.state = shooter.State.ATTACK
	shooter._locked = Vector2.RIGHT
	shooter._warn = 0.01
	var ammo = shooter._ammo
	shooter._process_attack(0.02)
	check(shooter._warn==0 and shooter._ammo==ammo and shooter._sidestep>0,"ally interrupts aimed shot")
	for i in range(1,6):
		world._enemies[i].state = shooter.State.DOWNED
	check(not shooter._ally_ahead(Vector2.RIGHT,210),"ignore downed and distant allies")
	hero.position = shooter.position+Vector2.RIGHT*84
	shooter._sidestep = 0
	shooter._attack_cooldown = 0
	shooter._process_attack(0.02)
	check(shooter._sidestep>0 and shooter._nav_agent.target_position.x<shooter.position.x,"retreat before close shot")
	var scout = world._enemies[0]
	scout.investigate(scout.position)
	var base = scout.rotation
	var sweep := 0.0
	for tick in 181:
		scout._process_search(1.0/60)
		sweep = maxf(sweep,absf(angle_difference(base,scout.rotation)))
	check(sweep>0.94 and sweep<=0.96,"bounded search")
	check(scout.state==scout.State.PATROL,"search ends")
	var doorway: Vector2 = entry_door().get_frame_center()
	scout.position = doorway+Vector2.UP*58
	shooter.position = doorway+Vector2.UP*24
	var beyond := doorway+Vector2.DOWN*90
	scout.investigate(beyond)
	shooter.investigate(beyond)
	scout._move_along_nav(140,1.0/60)
	shooter._move_along_nav(140,1.0/60)
	check(scout._yield_time==0.25 and shooter._yield_time==0,"trailing guard yields at doorway")

func hidden_passages() -> void:
	await reset(2)
	var panel = world._shortcuts[0]
	var center: Vector2 = panel.position
	var guard = world._enemies[0]
	guard.position = center+Vector2.DOWN*62
	hero.position = center+Vector2.UP*55
	world.begin_combat()
	await frame(3)
	hero._update_highlights()
	check(panel.collision_layer==1 and not guard._has_line_of_sight_to(hero.position),"closed panel blocks sight")
	check("Хрупкая стена" in world._hud._prompt,"panel prompt")
	var pickup = world.spawn_weapon_pickup("bottle",hero.position)
	hero._update_highlights()
	check(pickup.highlighted and "Хрупкая стена" not in world._hud._prompt,"pickup before panel")
	pickup.queue_free()
	hero._perform_melee_hit(DATA.WEAPONS.fists,Vector2.DOWN)
	world.fire_gun(center+Vector2.UP*140,Vector2.DOWN,DATA.WEAPONS.shotgun,true)
	await frame(12)
	check(not panel.broken,"light attack and distant shot leave boards intact")
	hero.weapon_id = "mic_stand"
	hero._pad_aim = true
	hero._stick = Vector2.DOWN
	Input.action_press("attack")
	await frame(2)
	Input.action_release("attack")
	check(panel.broken and guard._has_line_of_sight_to(hero.position),"immediate melee opens line of sight")
	check(hero.weapon_id=="mic_stand" and "Хрупкая стена" not in world._hud._prompt,"melee keeps loadout and clears prompt")
	var door = world._doors[0]
	door.kick_open(Vector2.RIGHT,false)
	await frame(24)
	var map: RID = world._nav_region.get_navigation_map()
	check(NavigationServer2D.map_get_closest_point(map,center).distance_to(center)<1,"open door does not restore panel")
	await reset(2)
	panel = world._shortcuts[0]
	check(not panel.broken and panel.collision_layer==1,"new attempt restores boards")
	world.spawn_thrown_weapon("pistol",center+Vector2.UP*65,Vector2.DOWN)
	await frame(8)
	check(panel.broken,"any thrown weapon breaches")

func stair_access() -> void:
	for level in range(2,6):
		await reset(level)
		world.begin_combat()
		hero.set_physics_process(false)
		var lower: Vector2 = world.stairs[0]
		var upper: Vector2 = world.stairs[1]
		hero.position = lower
		hero._perform_interact()
		check(hero.position==lower and world.downstairs_left>0,"stairs start locked")
		var post = world._enemies[world.downstairs_left]
		world.dispatch_noise(lower+Vector2.RIGHT*180,5000)
		check(post._watch_time==0 and post.state==post.State.PATROL,"distant noise isolated")
		world.dispatch_noise(lower,500)
		check(post._watch_time>0 and world._boss.sleeping,"landing hears noise without waking target")
		for enemy in world._enemies:
			if world.same_floor(enemy.position):
				enemy._die(Vector2.RIGHT)
		check(world.downstairs_left==0 and not world._final_open and not world._exit_active,"first floor clear")
		check(world._hitstop>=0.089,"last guard stop")
		await frame(10)
		check(not audio._music_player.playing,"silence after stop")
		hero.weapon_id = "pistol"
		hero.ammo = 3
		world._stash.unlock(true)
		world._stash.collect()
		world.run.clues = 1
		hero._perform_interact()
		check(hero.position==upper and world.floor_index==1,"upstairs")
		hero._perform_interact()
		check(hero.position==lower and world.floor_index==0,"return downstairs")
		hero._perform_interact()
		var snap: Dictionary = state.floor_checkpoint
		var track = audio._music_player.get_stream_playback()
		var normal: float = audio._music_player.volume_db
		audio.duck_music()
		check(is_equal_approx(audio._music_player.volume_db,normal-4.5),"duck instantly")
		await frame(12)
		check(is_equal_approx(audio._music_player.volume_db,normal),"music recovers")
		hero.ammo = 0
		world.run.points += 123
		world.run.elapsed += 4
		hero.take_damage(1,Vector2.LEFT)
		check(world._hud._mode=="dead","death upstairs")
		key(KEY_R)
		await scene_changed
		world = current_scene
		hero = world._player
		check(world.floor_index==1 and hero.position==upper and world.downstairs_left==0 and world._floor_layer.stairs_open,"R on upper landing")
		check(hero.weapon_id=="pistol" and hero.ammo==3 and hero.hp==1 and world._hud._rounds==3,"restore magazine and HUD")
		check(world.run.points==snap.points and world.run.elapsed==snap.elapsed and world.run.wounds==snap.wounds and world.run.kills==snap.kills,"restore first-floor run")
		check(world._stash.collected and world._found_clues==1 and world.run.finds==snap.finds,"keep clue")
		check(world._enemies.size()+snap.kills==world._total_enemies and audio._music_player.get_stream_playback()==track,"no respawns below or music restart")
		await frame(3)
		world._hud.set_pause_visible(true)
		world._hud._action("restart")
		await scene_changed
		check(current_scene.floor_index==1 and current_scene._player.position==upper and current_scene._player.ammo==3,"pause retries same landing")

func evidence_lock() -> void:
	await reset(2)
	world.begin_combat()
	hero.set_physics_process(false)
	var stash = world._stash
	hero.position = stash.position-Vector2.RIGHT*48
	hero.rotation = 0
	hero.weapon_id = "shotgun"
	hero._update_laser()
	hero._update_highlights()
	check(hero._laser_color==hero.AIM_GLASS and hero._laser_end.x<40,"aim stops on lock")
	check("Тайник заперт" in world._hud._prompt,"locked hint")
	hero._perform_interact()
	check(not paused and not stash.unlocked and stash.collect().is_empty() and world.run.clues==0,"E cannot bypass lock")
	var listener = world._enemies[0]
	listener.position = stash.position+Vector2.UP*74
	listener.state = listener.State.PATROL
	world._boss._die(Vector2.RIGHT)
	hero._update_highlights()
	check(world.has_stash_code and "код от тайника" in world._hud._toast and "Открыть тайник кодом" in world._hud._prompt,"boss grants code")
	hero._perform_interact()
	check(paused and stash.collected and stash.unlocked and world.run.clues==1 and world._hud._clue_open,"one interaction unlocks and reads")
	check(listener.state==listener.State.PATROL and stash.collect().is_empty(),"silent code and no duplicate page")
	world._hud.close_clue_modal()
	await reset(2)
	world.begin_combat()
	hero.set_physics_process(false)
	stash = world._stash
	hero.position = stash.position-Vector2.RIGHT*48
	listener = world._enemies[0]
	listener.position = stash.position+Vector2.UP*74
	check(not world.has_stash_code and not stash.unlocked,"attempt starts locked")
	hero._perform_melee_hit(DATA.WEAPONS.fists,Vector2.RIGHT)
	check(not stash.unlocked,"weak hit leaves lock intact")
	hero.weapon_id = "bottle"
	hero._perform_melee_hit(DATA.WEAPONS.bottle,Vector2.RIGHT)
	check(stash.unlocked and not stash.collected and not world._sparks.is_empty() and listener.state==listener.State.INVESTIGATE,"forced lock makes noise but does not collect")
	listener.state = listener.State.ATTACK
	hero._perform_interact()
	check(not paused and not stash.collected,"no reading in combat after forced entry")
	listener.state = listener.State.PATROL
	hero._perform_interact()
	check(paused and stash.collected and world.run.clues==1,"forced stash readable once safe")
	world._hud.close_clue_modal()

	await reset(2)
	stash = world._stash
	world.spawn_thrown_weapon("pistol",stash.position-Vector2.RIGHT*54,Vector2.RIGHT)
	await frame(7)
	check(stash.unlocked and not stash.collected,"a thrown weapon opens the lock without taking the page")
	check(world.run.terminals==0 and world.run.consoles==0,"optional tasks untouched")
	for unit in world._enemies.slice(0,world._total_enemies-world._level_data.last_group):
		unit._die(Vector2.RIGHT)
	check(world._final_open and world._gates.all(func(g): return g._is_open),"final room needs no terminal")
	var terminal = get_nodes_in_group("pickups").filter(func(item): return item.weapon_id=="terminal").front()
	hero.position = terminal.position
	await frame(3)
	check(world.run.terminals==1 and hero.weapon_id=="fists","walk over an optional terminal without changing gear")

func memory_view(pos: Vector2) -> void:
	hero.position = pos
	hero._camera.offset = Vector2.ZERO
	hero._camera.reset_smoothing()
	hero._camera.force_update_scroll()
	hero._pad_aim = false
	hero.pointer = hero.get_global_transform_with_canvas().origin
	world._memory_delay = 0.0

func delivery_effects() -> void:
	var lights: bool = state.prefs.lights
	state.prefs.lights = true
	await reset(2)
	hero.set_physics_process(false)
	memory_view(Vector2(722,525))
	world.begin_combat()
	await frame(35)
	check(world._memory_left==0 and world._memory_ripple==0,"skipping the dose prevents apparitions")
	await reset(2)
	hero.set_physics_process(false)
	world.run.choose_pills()
	memory_view(Vector2(722,525))
	var guards := get_nodes_in_group("enemies").size()
	var guests := get_nodes_in_group("civilians").size()
	var children: int = world._map.get_child_count()
	world.begin_combat()
	await frame(7)
	var memory: Vector2 = world._memory_position
	check(world._memory_left>0 and memory==world._level_data.memories[0],"apparition in the visible corner")
	check(get_nodes_in_group("enemies").size()==guards and get_nodes_in_group("civilians").size()==guests and children==world._map.get_child_count() and world._fx_layer.get_child_count()==0,"no agent, collider or group for the memory")
	point(hero.get_canvas_transform()*memory)
	await frame(3)
	check(world._memory_ripple>0 and world._memory_left==0,"mouse dissolves memory")
	await frame(28)
	check(world._memory_ripple==0,"ripple ends")
	memory_view(Vector2(722,525))
	await frame(4)
	hero._pad_aim = true
	hero._stick = hero.position.direction_to(world._memory_position)
	await frame(2)
	check(world._memory_ripple>0,"gamepad dissolves memory")
	await frame(30)
	memory_view(Vector2(722,525))
	await frame(4)
	hero.position = world._memory_position+Vector2.LEFT*156
	await frame(2)
	check(world._memory_ripple>0,"approach dissolves memory")
	await frame(28)
	memory_view(Vector2(722,525))
	await frame(4)
	var guard = world._enemies[0]
	guard.position = world._memory_position
	await frame(2)
	check(world._memory_left==0 and world._memory_ripple==0,"a real character takes priority over an apparition")
	await reset(3)
	world.run.choose_pills()
	world.begin_combat()
	hero.set_physics_process(false)
	memory_view(Vector2(1536,1072))
	await frame(5)
	check(world._memory_left>0,"memory before clear")
	for enemy in world._enemies:
		enemy._die(Vector2.RIGHT)
	await frame(3)
	await frame(40)
	await frame(10)
	check(world._exit_active and audio._current_track=="" and world._cold_grade()>0.4,"cold walk back to the exit")
	check(world._memory_left==0 and world._memory_ripple==0 and world._grade.get_shader_parameter("comedown")>0.4,"clear removes all apparitions")
	await reset(5)
	hero.set_physics_process(false)
	check(world.run.choose_pills(true),"finale choice available")
	memory_view(Vector2(932,1140))
	world.begin_combat()
	await frame(25)
	check(world._memory_left==0 and world._cold_grade()>0.4,"no memory on clear path")
	key(KEY_F2)
	await frame(2)
	check(world._grade.get_shader_parameter("mono") and world._grade.get_shader_parameter("comedown")>0.4,"F2 with clear path")
	key(KEY_F2)
	state.prefs.lights = lights

func audio_drain() -> void:
	audio.stop_music()
	audio.scene_cue()
	for s in audio.get_children():
		if s.has_method("stop"):
			s.stop()
	paused = true
	for i in 32:
		OS.delay_msec(6)
		await process_frame
