extends CharacterBody2D

signal died(enemy: Node2D)
enum State { PATROL, INVESTIGATE, ATTACK, SEARCH, DOWNED, DEAD }

const Ink := preload("res://scripts/entities/character_ink.gd")
var enemy_type := "bouncer"
var weapon_id := "mic_stand"
var patrol_points: Array[Vector2] = []
var state := State.PATROL
var sleeping := false
var boss := false
var armor := false
var max_health := 1
var panicked := false
var _stats: Dictionary = {}
var _hp := 1
var _ammo := -1
var _rearm: Area2D
var _seek_left := 0.0
var _slide_left := 0.0
var _drag_marks := 0
var _patrol_idx := 0
var _base_angle := 0.0
var _look_t := 0.0
var duty := ""
var _pause := 0.0
var _called := false
var _watch_time := 0.0
var _watch_angle := 0.0
var _scan_time := 0.0
var _scan_angle := 0.0
var _yield_time := 0.0
var _yield_cooldown := 0.0
var _sidestep := 0.0
var _retreat_cooldown := 0.0
var _side := 1.0
var _slot := Vector2.INF
var _slot_time := 0.0
var _target_pos := Vector2.ZERO
var _state_timer := 0.0
var _reaction_timer := 0.0
var _attack_cooldown := 0.0
var _downed_timer := 0.0
var _hit_flash := 0.0
var _ai_boot_delay := 0.10
var _alert_icon := ""
var _alert_timer := 0.0
var _swing_visual_timer := 0.0
var _stagger := 0.0
var _step := 0.0
var _recoil := 0.0
var _warn := 0.0
var _locked := Vector2.ZERO
var _move_pending := false
var _turn_to_vel := true
var _memory := {}
var _severed := false
var _world: Node
var _player: Node2D
var _nav_agent: NavigationAgent2D

func setup(p_type: String,p_weapon: String,p_patrol: Array,world_ref: Node,player_ref: Node2D) -> void:
	enemy_type = p_type
	weapon_id = p_weapon if p_weapon in LevelData.WEAPONS else "fists"
	_ammo = LevelData.WEAPONS[weapon_id]["ammo"]
	patrol_points.clear()
	for pt in p_patrol:
		patrol_points.append(pt)
	_world = world_ref
	_player = player_ref
	_stats = LevelData.ENEMY_TYPES.get(enemy_type,LevelData.ENEMY_TYPES.bouncer)
	if _nav_agent:
		_nav_agent.max_speed = maxf(295.0,_stats.speed)
	_hp = _stats.hp
	max_health = _hp
	if patrol_points.is_empty():
		patrol_points.append(global_position)
	_target_pos = patrol_points[0]
	if patrol_points.size()>1:
		rotation = global_position.angle_to_point(patrol_points[1])
	queue_redraw()

func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1 | 4 | 8 | 32 | 64
	motion_mode = MOTION_MODE_FLOATING
	z_index = 4
	var col := CollisionShape2D.new()
	col.shape = CircleShape2D.new()
	col.shape.radius = 15.0
	add_child(col)
	_nav_agent = NavigationAgent2D.new()
	_nav_agent.path_desired_distance = 4.5
	_nav_agent.target_desired_distance = 14.0
	_nav_agent.path_max_distance = 42
	_nav_agent.avoidance_enabled = true
	_nav_agent.radius = 15.0
	_nav_agent.max_speed = 295.0
	_nav_agent.neighbor_distance = 98.0
	_nav_agent.time_horizon_agents = 0.32
	_nav_agent.max_neighbors = 6
	_nav_agent.avoidance_priority = 0.36+0.046*float(get_index()%8)
	add_child(_nav_agent)
	_nav_agent.velocity_computed.connect(_on_safe_velocity)
	if _stats.is_empty():
		setup(enemy_type,weapon_id,[global_position],_world,_player)

func promote(health: int) -> void:
	boss = true
	_hp = health
	max_health = health
	_nav_agent.avoidance_priority = 0.95
	queue_redraw()

func _physics_process(delta: float) -> void:
	if state==State.DEAD:
		_slide_body(delta)
		return
	if sleeping or not _world or not GameState.run.entered or not is_instance_valid(_player) or _player.is_dead:
		return
	_move_pending = false
	_slot_time = maxf(0,_slot_time-delta)
	_yield_time = maxf(0,_yield_time-delta)
	_retreat_cooldown = maxf(0,_retreat_cooldown-delta)
	_yield_cooldown = maxf(0,_yield_cooldown-delta)
	_hit_flash = maxf(0,_hit_flash-delta)
	_alert_timer = maxf(0,_alert_timer-delta)
	_swing_visual_timer = maxf(0,_swing_visual_timer-delta)
	_attack_cooldown = maxf(0,_attack_cooldown-delta)
	_stagger = maxf(0,_stagger-delta)
	_recoil = maxf(0,_recoil-delta*8)
	_step += velocity.length()*0.057*delta
	# Keep simulation active outside the camera, including long warning lines.
	var offset: Vector2 = global_position-_player._camera.get_screen_center_position()
	if _warn>0 or (absf(offset.x)<630 and absf(offset.y)<375):
		queue_redraw()
	if _ai_boot_delay>0:
		_ai_boot_delay -= delta
		return
	if state==State.DOWNED or _stagger>0:
		velocity = velocity.move_toward(Vector2.ZERO,900.0*delta)
		move_and_slide()
		if state==State.DOWNED:
			_downed_timer -= delta
			if _downed_timer<=0:
				remove_from_group("fallen_guards")
				state = State.SEARCH
				_scan_time = 0
				_state_timer = 3.0
				_alert("?",0.8)
				_nav_agent.target_position = _target_pos
				_find_gun()
		return
	if _seek_left>0 and _recover_gun(delta):
		return
	if _can_see_player():
		if enemy_type=="sponsor" and not panicked and _isolated():
			panic()
		if state!=State.ATTACK:
			state = State.ATTACK
			_slot = Vector2.INF
			_slot_time = 0
			_watch_time = 0
			_sidestep = 0
			if not _called:
				_called = true
				_alert_allies()
			_reaction_timer = float(_stats.reaction_time)
			_alert("!",0.71)
			AudioSynth.play_sfx("bark" if enemy_type=="dog" else "alert",0.06,-8.0)
		_target_pos = _player.global_position
	elif state==State.ATTACK:
		state = State.SEARCH
		_scan_time = 0
		_state_timer = 4.0
		_warn = 0.0
		_alert("?",0.78)
		_nav_agent.target_position = _target_pos
		_plan_entry()
	if state==State.PATROL and _watch_time<=0:
		_check_for_bodies()
	match state:
		State.PATROL: _process_patrol(delta)
		State.INVESTIGATE,State.SEARCH: _process_search(delta)
		State.ATTACK: _process_attack(delta)
	if not _move_pending:
		_nav_agent.velocity = Vector2.ZERO

func _alert(icon: String,seconds: float) -> void:
	_alert_icon = icon
	_alert_timer = seconds

func _alert_allies() -> void:
	_world.warn_crowd(global_position,340.0)
	if GameState.run.chapter==1:
		_world.dispatch_noise(global_position,340.0)

func can_watch_noise(pos: Vector2,radius: float) -> bool:
	if not _has_line_of_sight_to(pos):
		radius *= 0.45
		if GameState.run.chapter==5:
			radius *= 0.38
	return position.distance_squared_to(pos)<=radius*radius

func watch(pos: Vector2,duration: float) -> void:
	_watch_angle = position.angle_to_point(pos)
	_watch_time = duration
	_alert("?",0.65)

func _process_patrol(delta: float) -> void:
	_look_t += delta
	if patrol_points.size()==1 and position.distance_to(patrol_points[0])>18:
		_watch_time = 0
		_target_pos = patrol_points[0]
		if _nav_agent.target_position!=_target_pos or _nav_agent.is_navigation_finished():
			_nav_agent.target_position = _target_pos
		_move_along_nav(_stats.patrol_speed,delta)
		return
	if _watch_time>0:
		_watch_time -= delta
		velocity = Vector2.ZERO
		rotation = lerp_angle(rotation,_watch_angle,1-exp(-delta*6))
		return
	if patrol_points.size()<=1:
		velocity = Vector2.ZERO
		var glance := sin(_look_t)*0.45
		if duty!="":
			glance = sin(_look_t*1.3)*0.09 + maxf(0,sin(_look_t*0.84)-0.74)*3.3
		rotation = lerp_angle(rotation,_base_angle+glance,1-exp(-delta*6))
		return
	if _pause>0:
		_pause -= delta
		velocity = Vector2.ZERO
		rotation = lerp_angle(rotation,_base_angle+sin(_look_t*2.1)*0.72,1-exp(-delta*4))
		return
	var wp := patrol_points[_patrol_idx]
	if global_position.distance_to(wp)<19.0:
		_patrol_idx = (_patrol_idx+1)%patrol_points.size()
		_base_angle = rotation
		_pause = 0.85+fmod(_look_t+get_index()*0.43,2.1)
		velocity = Vector2.ZERO
		return
	_target(wp)
	_move_along_nav(_stats.patrol_speed,delta)

var _fell_at := -10000
var _via := Vector2.INF
var _guard := Vector2.INF
var _planned := Vector2.INF

func _fresh_body() -> bool:
	return state==State.DEAD and Time.get_ticks_msec()-_fell_at<6000

func _avoids(path: PackedVector2Array,door: Vector2) -> bool:
	for i in range(1,path.size()):
		if Geometry2D.get_closest_point_to_segment(door,path[i-1],path[i]).distance_to(door)<56:
			return false
	return path.size()>1

# Reserve a destination, not just the space under the actor's feet.
func _occupied(p: Vector2) -> bool:
	for ally in _world._enemies:
		if ally==self or ally.sleeping or ally.state in [State.DEAD,State.DOWNED]:
			continue
		if ally.position.distance_squared_to(p)<56*56:
			return true
		if ally.state in [State.INVESTIGATE,State.SEARCH,State.ATTACK] and ally._slot.distance_squared_to(p)<56*56:
			return true
	return false

func _spread(center: Vector2, gun: bool) -> Vector2:
	if not gun and not _occupied(center):
		return center
	var map := _nav_agent.get_navigation_map()
	if NavigationServer2D.map_get_iteration_id(map)==0:
		return center
	var axis := center.direction_to(position)
	if axis.is_zero_approx():
		axis = Vector2.RIGHT
	var side := 1 if get_index()%2 else -1
	for angle in [0,55,-55,100,-100,145,-145,180]:
		var ray := axis.rotated(deg_to_rad(angle*side))
		for distance in ([240,212,275] if gun else [96,80,110]):
			var p := center+ray*float(distance)
			if _occupied(p) or NavigationServer2D.map_get_closest_point(map,p).distance_to(p)>3:
				continue
			if _world._ray(p,center,1|8|64).is_empty():
				return p
	return position if _occupied(center) else center

func _plan_entry() -> void:
	_slot = Vector2.INF
	var door = _world.alert_door(_target_pos)
	_guard = Vector2.INF
	_via = Vector2.INF
	_planned = Vector2.INF
	if not door:
		var gun := weapon_id in ["pistol","smg","shotgun"]
		_slot = _spread(_target_pos,gun)
		if gun and _slot!=_target_pos:
			_guard = _slot
			_planned = _target_pos
		_nav_agent.target_position = _slot
		return
	_planned = door.get_frame_center()
	var map := _nav_agent.get_navigation_map()
	if NavigationServer2D.map_get_iteration_id(map)==0:
		return
	if weapon_id in ["pistol","smg","shotgun"]:
		_guard = global_position
		var axis := _planned.direction_to(global_position)
		if axis==Vector2.ZERO:
			axis = Vector2.RIGHT
		for angle in [0.0,0.32,-0.32,0.64,-0.64,1.0,-1.0]:
			var ray := axis.rotated(angle)
			for distance in [232,212,265]:
				var p := _planned+ray*float(distance)
				if NavigationServer2D.map_get_closest_point(map,p).distance_to(p)>5:
					continue
				if not _occupied(p) and _clear_contact(p) and _world._ray(p,_planned+ray*24,1|8|64).is_empty():
					_guard = p
					_slot = p
					_nav_agent.target_position = p
					return
		return
	_slot = _spread(_target_pos,false)
	_nav_agent.target_position = _slot
	if enemy_type!="hunter":
		return
	for ally in _world._enemies:
		if ally==self or ally.sleeping or ally.position.distance_to(_planned)>98:
			continue
		if ally.state==State.DEAD and not ally._fresh_body():
			continue
		var best := 1250.0
		for other in _world._doors:
			var p: Vector2 = other.get_frame_center()
			if other.locked or other==door or p.distance_to(_planned)>620:
				continue
			var first := NavigationServer2D.map_get_path(map,position,p,true)
			if not _avoids(first,_planned):
				continue
			var destination := _target_pos
			if destination.distance_to(_planned)<60:
				var normal := Vector2.RIGHT if door.vertical else Vector2.DOWN
				destination = _planned+normal*(72 if (position-_planned).dot(normal)<0 else -72)
			var last := NavigationServer2D.map_get_path(map,p,destination,true)
			if not _avoids(last,_planned):
				continue
			var length := 0.0
			for path in [first,last]:
				for i in range(1,path.size()):
					length += path[i].distance_to(path[i-1])
			if length<best:
				best = length
				_via = p
		break

func _process_search(delta: float) -> void:
	_state_timer -= delta
	if _state_timer>0 and _guard.is_finite():
		rotation = lerp_angle(rotation,position.angle_to_point(_planned),1-exp(-delta*10))
		velocity = Vector2.ZERO
		if position.distance_to(_guard)>16:
			_target(_guard)
			_move_along_nav(_stats.speed,delta,false)
		return
	if _via.is_finite():
		if position.distance_to(_via)>22 and _state_timer>0:
			_target(_via)
			_move_along_nav(_stats.speed,delta)
			return
		_via = Vector2.INF
		_target(_slot if _slot.is_finite() else _target_pos)
	var destination := _slot if _slot.is_finite() else _target_pos
	if _scan_time==0 and _state_timer>0 and global_position.distance_to(destination)>16.0 and not _nav_agent.is_navigation_finished():
		_move_along_nav(_stats.speed*(0.94 if state==State.SEARCH else 0.74),delta)
		return
	velocity = Vector2.ZERO
	if _scan_time==0:
		_scan_angle = rotation
	_scan_time += delta
	rotation = _scan_angle+sin(_scan_time*TAU/3.0)*0.95
	if _scan_time>=3.0:
		_guard = Vector2.INF
		_slot = Vector2.INF
		_watch_time = 0
		state = State.PATROL

func _target(p: Vector2) -> void:
	if _nav_agent.target_position.distance_squared_to(p)>14*14:
		_nav_agent.target_position = p

func _ally_ahead(axis: Vector2,distance: float) -> bool:
	for ally in _world._enemies:
		if ally==self or ally.sleeping or ally.state in [State.DEAD,State.DOWNED]:
			continue
		var offset: Vector2 = ally.position-position
		var along := offset.dot(axis)
		if along>0 and along<distance and absf(offset.cross(axis))<17:
			return true
	return false

func _step_aside(dir: Vector2,back: bool,delta: float) -> void:
	if _sidestep<=0:
		_side = 1 if get_index()%2 else -1
		_sidestep = 0.26
	_sidestep -= delta
	for attempt in 2:
		var goal := position+dir.orthogonal()*_side*60-dir*(72 if back else 0)
		if _clear_contact(goal):
			_target(goal)
			_move_along_nav(167,delta,false)
			return
		_side *= -1
	velocity = Vector2.ZERO

func _process_attack(delta: float) -> void:
	var diff := _player.global_position-global_position
	var dist := diff.length()
	var data: Dictionary = LevelData.WEAPONS[weapon_id]
	var gun: bool = data.type=="gun"
	if _warn>0:
		var prior := _warn
		_warn = maxf(0,_warn-delta)
		if _warn>0.17:
			_locked = diff.normalized()
		rotation = _locked.angle()
		velocity = Vector2.ZERO
		if gun and _ally_ahead(_locked,dist):
			_warn = 0
			_step_aside(diff.normalized(),false,delta)
			return
		if gun and prior>0.18 and _warn<=0.18 and _on_screen():
			var pan := clampf((global_position.x-_player.position.x)/385.0,-1,1)
			AudioSynth.spatial("cock",pan,-3 if weapon_id=="shotgun" else -6)
		if _warn==0:
			if gun:
				_fire_gun(data,_locked)
			else:
				_swing_melee(data)
		return
	rotation = lerp_angle(rotation,diff.angle(),1-exp(-delta*15.0))
	if _reaction_timer>0:
		_reaction_timer -= delta
		velocity = velocity.move_toward(Vector2.ZERO,950.0*delta)
		return
	var axis := diff.normalized()
	if enemy_type=="dog":
		if dist<=35 and _clear_contact(_player.global_position):
			velocity = Vector2.ZERO
			_player.take_damage(1,axis)
		else:
			_target(_player.global_position)
			_move_along_nav(_stats.speed,delta,false)
		return
	var retreat := gun and dist<115 and _retreat_cooldown<=0
	if retreat:
		_retreat_cooldown = 0.95
	if (boss and _sidestep>0) or (gun and (retreat or _sidestep>0 or _ally_ahead(axis,dist) or (dist<190 and _attack_cooldown>0))):
		_step_aside(axis,dist<190,delta)
		return
	var blocked := not gun and not _clear_contact(_player.global_position)
	var preferred := 210.0+get_index()%4*20 if gun else float(data.range)*0.85
	if gun and _guard.is_finite() and _planned.distance_to(_player.position)<118:
		preferred = 380
	if (dist>preferred or blocked) and not (panicked and _state_timer>0):
		var goal := _player.global_position
		if gun or dist>90:
			if _slot_time<=0 or not _slot.is_finite():
				_slot = _spread(goal,gun)
				_slot_time = 0.24
			goal = _slot
		else:
			_slot = Vector2.INF
		if not gun and goal==_player.global_position and dist>90 and dist<320:
			var wide := enemy_type=="hunter" and (blocked or _ally_ahead(axis,dist))
			var flank := axis.orthogonal()*(1 if get_index()%2 else -1)*(78 if wide else 34)
			if not _occupied(goal+flank) and _clear_contact(goal+flank):
				goal += flank
		_target(goal)
		var speed := float(_stats.speed)*(0.76 if gun else 1.0)
		if weapon_id=="fists":
			speed = maxf(speed,289)
		_move_along_nav(speed,delta,false)
	elif panicked and _state_timer>0:
		_state_timer -= delta
		_target(global_position-diff.normalized()*122)
		_move_along_nav(142.0,delta,false)
		return
	else:
		velocity = Vector2.ZERO
	if _attack_cooldown<=0 and not blocked and dist<=float(data.range)+(0.0 if gun else 5.0):
		_locked = diff.normalized()
		_warn = (0.19 if weapon_id=="smg" else 0.26) if gun else 0.155
		rotation = diff.angle()

func _move_along_nav(spd: float,delta: float,turn_to_vel: bool=true) -> void:
	if _yield_time>0:
		velocity = Vector2.ZERO
		return
	var dir := Vector2.ZERO
	if not _nav_agent.is_navigation_finished():
		dir = global_position.direction_to(_nav_agent.get_next_path_position())
	elif state==State.ATTACK:
		dir = global_position.direction_to(_target_pos)
	if _yield_cooldown<=0:
		for door in _world._doors:
			if position.distance_squared_to(door.get_frame_center())>64*64:
				continue
			for other in _world._enemies:
				if other==self or other.sleeping or other.state in [State.DEAD,State.DOWNED]:
					continue
				var offset: Vector2 = other.position-position
				if offset.length_squared()<42*42 and offset.dot(dir)>0 and position.distance_to(_target_pos)>other.position.distance_to(other._target_pos)+2:
					_yield_time = 0.25
					_yield_cooldown = 0.68
					velocity = Vector2.ZERO
					return
			break
	_move_pending = true
	_turn_to_vel = turn_to_vel
	var desired := dir*spd if dir!=Vector2.ZERO else velocity.move_toward(Vector2.ZERO,delta*1050)
	_nav_agent.velocity = desired

# NavigationAgent2D delivers the actual avoidance velocity after all agents
# submit their preferred direction. Do not move the body twice in one tick.
func _on_safe_velocity(safe: Vector2) -> void:
	if not _move_pending or sleeping or state in [State.DEAD,State.DOWNED] or not is_inside_tree() or get_tree().paused:
		return
	_move_pending = false
	velocity = safe
	if _turn_to_vel and velocity.length_squared()>1.0:
		rotation = lerp_angle(rotation,velocity.angle(),0.19)
	move_and_slide()
	for i in get_slide_collision_count():
		var col := get_slide_collision(i).get_collider()
		if not col:
			continue
		if col.has_method("shatter"):
			if state in [State.ATTACK,State.SEARCH]:
				col.shatter(safe.normalized())
			elif state==State.PATROL:
				_patrol_idx = (_patrol_idx+1)%patrol_points.size()
		elif enemy_type!="dog" and col.has_meta("door_root"):
			var door = col.get_meta("door_root")
			if not door._is_open:
				door.kick_open(safe.normalized(),false)

func _fire_gun(data: Dictionary,dir: Vector2) -> void:
	if not _on_screen():
		return
	if _ammo<=0:
		weapon_id = "fists"
		return
	_ammo -= 1
	_recoil = 1
	_attack_cooldown = float(data.cooldown)*1.46
	_world.fire_gun(global_position,dir,data,false)
	_world.emit_noise(global_position,data.noise)
	if _ammo==0:
		weapon_id = "fists"
		_attack_cooldown = 0.18
	queue_redraw()

func _swing_melee(data: Dictionary) -> void:
	_world.warn_crowd(global_position,240.0)
	_attack_cooldown = float(data.cooldown)*1.42
	_swing_visual_timer = 0.15
	AudioSynth.play_sfx("melee_swing",0.10,-3)
	if not is_instance_valid(_player) or _player.is_dead:
		return
	var dir := _player.global_position-global_position
	if dir.length()<=float(data.range)+12.0 and _clear_contact(_player.global_position) and absf(_locked.angle_to(dir))<1.15:
		_player.take_damage(1,dir.normalized())

func _on_screen() -> bool:
	# The canvas uses the 1280×720 virtual resolution, including camera look-ahead.
	return Rect2(18,18,1244,684).has_point(get_global_transform_with_canvas().origin)

func _can_see_player() -> bool:
	if sleeping or not is_instance_valid(_player) or _player.is_dead or not _on_screen():
		return false
	var to_player := _player.global_position-global_position
	var dist := to_player.length()
	if dist>float(_stats.sight_range):
		return false
	if dist>22.0:
		var half_fov := deg_to_rad(float(_stats.sight_fov)*0.5)
		if absf(angle_difference(rotation,to_player.angle()))>half_fov:
			return false
	return _has_line_of_sight_to(_player.global_position)

func _has_line_of_sight_to(p: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position,p,1|8)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()

func _clear_contact(p: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position,p,1|8|32|64)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()

func _check_for_bodies() -> void:
	if not get_tree().has_group("fallen_guards"):
		return
	for other in get_tree().get_nodes_in_group("fallen_guards"):
		if other==self or other.get_instance_id() in _memory:
			continue
		if global_position.distance_squared_to(other.global_position)<240*240 and _has_line_of_sight_to(other.global_position):
			_memory[other.get_instance_id()] = true
			if other._fresh_body() and _world.alert_door(other.global_position):
				investigate(other.global_position)
			else:
				watch(other.global_position,2.5)
			return

func hear_noise(noise_pos: Vector2,radius: float) -> void:
	if sleeping or state in [State.DEAD,State.DOWNED,State.ATTACK]:
		return
	var distance := global_position.distance_to(noise_pos)
	if distance>radius:
		return
	if not _has_line_of_sight_to(noise_pos):
		radius *= 0.45
		if GameState.run.chapter==5:
			radius *= 0.38
	if distance<=radius:
		investigate(noise_pos)

func investigate(noise_pos: Vector2) -> void:
	_scan_time = 0
	_watch_time = 0
	state = State.INVESTIGATE
	_target_pos = noise_pos
	_state_timer = 4.0
	_alert("?",0.8)
	_nav_agent.target_position = noise_pos
	_plan_entry()

func _isolated() -> bool:
	for guard in get_tree().get_nodes_in_group("enemies"):
		if guard!=self and not guard.sleeping and guard.state!=State.DEAD and guard.enemy_type!="sponsor" and guard.global_position.distance_squared_to(global_position)<230*230:
			return false
	return true

func panic() -> void:
	if sleeping or panicked or state in [State.DEAD,State.DOWNED]:
		return
	panicked = true
	_state_timer = 1.73
	_warn = 0
	_alert("!",0.81)
	_reaction_timer = 0.44

func _find_gun() -> void:
	var best := 230.0
	for gun in get_tree().get_nodes_in_group("pickups"):
		if gun.is_queued_for_deletion() or gun.is_thrown or gun.ammo<=0 or gun.weapon_id not in ["pistol","shotgun","smg"]:
			continue
		var distance := position.distance_to(gun.position)
		if distance<=best and _world._ray(position,gun.position,1|8|32|64).is_empty():
			best = distance
			_rearm = gun
			_seek_left = 1.8

func _recover_gun(delta: float) -> bool:
	_seek_left -= delta
	if not is_instance_valid(_rearm) or _rearm.is_queued_for_deletion() or _rearm.is_thrown or _rearm.ammo<=0 or not _world._ray(position,_rearm.position,1|8|32|64).is_empty():
		_seek_left = 0
		return false
	if position.distance_to(_rearm.position)>30:
		_target(_rearm.position)
		_move_along_nav(_stats.patrol_speed*1.6,delta)
		return true
	weapon_id = _rearm.weapon_id
	_ammo = _rearm.ammo
	_rearm.queue_free()
	_seek_left = 0
	_attack_cooldown = 0.28
	return true

func apply_knockdown(dir: Vector2,duration: float=3.2,source: String="door") -> void:
	if sleeping or state==State.DEAD:
		return
	if enemy_type=="dog":
		return
	if enemy_type=="heavy" and source not in ["shotgun","mic_stand","bottle"]:
		_warn = 0
		_move_pending = false
		_stagger = 0.35
		velocity = Vector2.ZERO
		return
	armor = false
	_move_pending = false
	_warn = 0
	_alert("!",0.48)
	if boss:
		_stagger = minf(0.46,duration)
		velocity = dir.normalized()*132
		return
	_seek_left = 0
	if weapon_id!="fists":
		var drop := position+dir.normalized()*26
		if not _world._ray(position,drop,1|8|32|64).is_empty():
			drop = position
		_world.drop_weapon_from_enemy.call_deferred(weapon_id,drop,_ammo)
		weapon_id = "fists"
		_ammo = 0
	state = State.DOWNED
	if not is_in_group("fallen_guards"):
		add_to_group("fallen_guards")
	_downed_timer = duration
	velocity = dir.normalized()*247
	_nav_agent.velocity = Vector2.ZERO
	if _world:
		_world.spawn_blood(global_position,dir,7,7.5)
	queue_redraw()

func take_hit(damage: int,dir: Vector2,lethal_melee: bool=false,source: String="gun") -> bool:
	if state==State.DEAD or sleeping:
		return false
	_move_pending = false
	_warn = 0
	if enemy_type in ["heavy","dog"] and (damage<=0 or source=="fists"):
		apply_knockdown(dir,0.35,"fists")
		return false
	if enemy_type=="heavy" and source!="shotgun":
		damage = mini(1,damage)
	if armor and state!=State.DOWNED:
		armor = false
		_world.spark(global_position,-dir,11)
		AudioSynth.play_sfx("crack")
		damage = maxi(0,damage-1)
		if damage==0:
			_stagger = 0.21
			velocity = dir*142
			_hit_flash = 0.13
			return false
	# Bosses cannot be finished on the ground, so fists must deal damage directly.
	if damage<=0 and state!=State.DOWNED and not boss:
		apply_knockdown(dir,3.1)
		return false
	_hp -= maxi(1,damage)
	_hit_flash = 0.11
	if _hp<=0 or state==State.DOWNED:
		var strong := source in ["shotgun","katana","thrown","finish"] or (damage>=2 and source not in ["smg","pistol","mirror_shard","mic_stand"])
		_die(dir,strong or damage>=2 or boss,400.0 if strong else 140.0 if source=="smg" else 225.0)
		return true
	_stagger = 0.13
	velocity = dir.normalized()*138
	rotation = (-dir).angle()
	_world.spawn_blood(global_position,dir,16,8)
	AudioSynth.play_sfx("melee_hit",0.16,-3)
	if boss:
		_side = -1 if _side>0 else 1
		_sidestep = 0.32
		_target(_player.global_position+dir.orthogonal()*_side*72)
	elif lethal_melee and enemy_type!="heavy":
		apply_knockdown(dir,2.2)
	else:
		hear_noise(global_position-dir.normalized()*112,340)
	return false

func execute(dir: Vector2) -> void:
	if state!=State.DOWNED:
		return
	AudioSynth.play_sfx("execute")
	_world.trigger_hitstop(0.03,6.0)
	_die(dir,true,380.0)

func _slide_body(delta: float) -> void:
	if _slide_left<=0:
		return
	var dt := minf(delta,_slide_left)
	var axis := velocity.normalized()
	var hit := move_and_collide(velocity*dt)
	velocity *= 1.0-dt/_slide_left
	_slide_left -= dt
	if hit:
		if hit.get_collider().collision_layer & (1|64):
			_world.spawn_blood(hit.get_position(),-axis,10,12)
			AudioSynth.play_sfx("thump",0.08,-8)
		_slide_left = 0
	elif _drag_marks<3 and _slide_left<=0.26-_drag_marks*0.085:
		_world.spawn_blood(position,axis,2,7-_drag_marks)
		_drag_marks += 1
	if _slide_left<=0:
		velocity = Vector2.ZERO
		collision_mask = 0

func _die(dir: Vector2,sever:=false,impulse:=225.0) -> void:
	if state==State.DEAD:
		return
	state = State.DEAD
	_fell_at = Time.get_ticks_msec()
	if not is_in_group("fallen_guards"):
		add_to_group("fallen_guards")
	_hp = 0
	_move_pending = false
	_nav_agent.avoidance_enabled = false
	z_index = 1
	collision_layer = 0
	collision_mask = 1|8|32|64
	velocity = dir.normalized()*impulse
	_slide_left = 0.32
	_alert_icon = ""
	_severed = sever
	rotation = dir.angle()
	_world.spawn_blood(global_position,dir,56 if sever else 29,27.0 if sever else 19.0)
	if sever:
		_world.scatter_parts(global_position,dir,_stats.body_color)
		AudioSynth.play_sfx("splash",0.14,-3)
	if weapon_id!="" and weapon_id!="fists":
		_world.drop_weapon_from_enemy(weapon_id,global_position,_ammo)
	died.emit(self)
	queue_redraw()

func _draw() -> void:
	if _stats.is_empty():
		return
	if enemy_type=="dog":
		Ink.dog(self,_step,velocity.length()/_stats.speed,state==State.DEAD)
		return
	var body: Color = _stats.body_color
	var accent: Color = _stats.accent_color
	if boss:
		body = [Color("F4DCD5"),Color("ED48A3"),Color("8DC2DF"),Color("FAE1AC"),Color("478B9A"),Color("262332")][GameState.run.chapter-1]
		accent = Color("FFD17C")
	if state==State.DEAD or state==State.DOWNED:
		Ink.fallen(self,body,_severed,false,state==State.DOWNED)
		if state==State.DOWNED:
			draw_arc(Vector2.ZERO,25,-PI/2,TAU*clampf(_downed_timer/3.0,0,1)-PI/2,28,Color("FFD276"),3.0)
		return
	if _warn>0 and LevelData.WEAPONS[weapon_id].type=="gun":
		draw_line(Vector2(18,0),Vector2(minf(490,global_position.distance_to(_target_pos)),0),Color("FF2F63D8"),2.4)
	if _swing_visual_timer>0:
		draw_arc(Vector2.ZERO,41,-0.89,0.89,14,Color("F8918F"),4)
	if boss:
		draw_arc(Vector2.ZERO,27,0,TAU,8,accent,2.0)
	var busy := duty!="" and state==State.PATROL and _watch_time<=0 and _stagger<=0 and position.distance_squared_to(patrol_points[0])<=400
	Ink.person(self,"boss" if boss else enemy_type,body,accent,"fists" if busy else weapon_id,_step,velocity.length()/220,_recoil,_swing_visual_timer,_hit_flash,_warn,1,velocity)
	if busy:
		_occupation()
	if armor or (enemy_type=="heavy" and _hp>1):
		for side in [-1,1]:
			draw_rect(Rect2(-8,15*side-3,15,6),Color("FFE283"))
			draw_rect(Rect2(-2,15*side-3,3,6),Color("5C3E36"))
	if _alert_timer>0 and _alert_icon!="":
		Ink.badge(self,_alert_icon,rotation)

func _occupation() -> void:
	var lift := maxf(0,sin(_look_t*1.55))
	var hand := Vector2(9,12)
	var at := Vector2(21,8)
	match duty:
		"drink":
			at += Vector2(-10,-5)*lift
			draw_line(hand,at,Color("BA856A"),6)
			draw_circle(at,8,Color("241725"))
			draw_circle(at,6,Color("FFE1BC"))
			draw_circle(at,4,Color("A84928"))
			draw_circle(at+Vector2(-1,-2),1.6,Color.WHITE)
		"phone":
			at += Vector2(-4,-6)*lift
			draw_line(hand,at,Color("BA856A"),6)
			draw_circle(at,16,Color("68EBFF28"))
			draw_rect(Rect2(at-Vector2(7,6),Vector2(15,12)),Color("100F21"))
			draw_rect(Rect2(at-Vector2(5,4),Vector2(10,8)),Color("74E8ED"))
			draw_line(at+Vector2(1,-3),at+Vector2(1,2),Color.WHITE,2)
		"papers":
			draw_rect(Rect2(15,-11,19,24),Color("483441"))
			draw_rect(Rect2(17,-10,15,20),Color("F0D6B0"))
			for j in 4:
				draw_line(Vector2(19+j*3,-7),Vector2(19+j*3,5),Color("977476"),1.5)
			draw_line(hand,Vector2(23,lift*10-6),Color("31293C"),3)
		"mix":
			for side in [-1,1]:
				var tip := Vector2(27+sin(_look_t*4+side)*6,side*9)
				draw_line(Vector2(10,side*12),tip,Color("B48170"),6)
				draw_circle(tip,3,Color("FFD3AC"))
