extends CharacterBody2D

signal weapon_changed(weapon_id: String, ammo: int)
signal clue_inspected(clue_data: Dictionary)
signal prompt_changed(prompt_text: String)
signal hp_changed(hp: int, max_hp: int)
signal damaged
signal player_died

const Ink := preload("res://scripts/entities/character_ink.gd")
const ClueNote := preload("res://scripts/entities/clue_note.gd")
const MAX_HP := 1
const CAMERA_ZOOM := 1.10
const MOVE_SPEED := 350.0
const SOLID := 1 | 8 | 32 | 64
const AIM_FOE := Color("FF3153")
const AIM_GLASS := Color("FFD056")
const AIM_FREE := Color("92EFDE")

var weapon_id := "fists"
var ammo := -1
var is_dead := false
var hp: int:
	get:
		return 0 if is_dead else MAX_HP
var _world: Node
var _camera: Camera2D
var _zoom_pulse := 0.0
var _finishing: CharacterBody2D
var _finish_time := 0.0
var _strikes := 0
var _guard_time := 0.0
var _col: CollisionShape2D
var _pending_clue: Node2D
const DASH_SPEED := 760.0
const DASH_EXTENSION := 0.32
const BODY_MASK := 1|4|8|32|64
var _dash_cd := 0.0
var _dash_left := 0.0
var _dash_dir := Vector2.ZERO
var _last_clear := Vector2.ZERO
var _dash_query := PhysicsShapeQueryParameters2D.new()
var _swing_dir := -1
var _blade_hit := false
var _lunge_cd := 0.0
var _attack_cooldown := 0.0
var _empty_click_delay := 0.0
var _swing_visual := 0.0
var _swing_range := 48.0
var _shake_strength := 0.0
var _hit_flash := 0.0
var _kick := Vector2.ZERO
var _recoil := 0.0
var _step := 0.0
var _foot := 0.0
var _hint := ""
var _hint_time := 0.0
var _laser_end := Vector2.ZERO
var _laser_color := AIM_FREE
var pointer := Vector2(640,360)
var _stick := Vector2.RIGHT
var _pad_aim := false
var _pressed := false
var _interacting := false
var _aim_offset := Vector2.ZERO
var _fx_rng := RandomNumberGenerator.new()

func setup(world_ref: Node) -> void:
	_world = world_ref

func _ready() -> void:
	_clip.shader = CLIP_SHADER
	material = _clip
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group("player")
	collision_layer = 2
	collision_mask = BODY_MASK
	motion_mode = MOTION_MODE_FLOATING
	z_index = 5
	_col = CollisionShape2D.new()
	_col.shape = CircleShape2D.new()
	_col.shape.radius = 12.0
	add_child(_col)
	_camera = Camera2D.new()
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 14.0
	_camera.zoom = Vector2.ONE*CAMERA_ZOOM
	_camera.ignore_rotation = true
	add_child(_camera)
	_camera.reset_smoothing()
	rotation = -PI/2
	_fx_rng.seed = 619
	release_required()
	weapon_changed.emit(weapon_id,ammo)
	hp_changed.emit(hp,MAX_HP)

func release_required() -> void:
	_pressed = Input.is_action_pressed("attack")
	_interacting = Input.is_action_pressed("interact")

# The root viewport receives pointer coordinates in the same 1280 × 720 units
# as the HUD. SubViewport pixels and desktop coordinates can differ from both.
func observe_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		pointer = event.position.clamp(Vector2.ZERO,Vector2(1280,720))
		if event is InputEventMouseButton or event.relative.length_squared()>0.25:
			_pad_aim = false
	elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y]:
		var v := Vector2(Input.get_joy_axis(event.device,JOY_AXIS_RIGHT_X),Input.get_joy_axis(event.device,JOY_AXIS_RIGHT_Y))
		v[0 if event.axis==JOY_AXIS_RIGHT_X else 1] = event.axis_value
		if v.length()>0.27:
			_stick = v.normalized()
			_pad_aim = true

func _aim() -> Vector2:
	return _stick*530.0 if _pad_aim else get_canvas_transform().affine_inverse()*pointer-global_position

func looking_at_memory(at: Vector2) -> bool:
	var offset := at-global_position
	var aim := _aim()
	if not _pad_aim:
		return aim.distance_squared_to(offset)<=28.0*28.0
	var direction := aim.normalized()
	return direction.dot(offset)>0 and absf(direction.cross(offset))<maxf(28.0,offset.length()*0.10)

func _get_look_ahead_offset() -> Vector2:
	if is_dead:
		return Vector2.ZERO
	var diff := _aim()
	if Input.is_action_pressed("look_ahead") or (GameState.prefs.bound.look_ahead==KEY_SHIFT and Input.is_key_pressed(KEY_SHIFT)):
		return diff.limit_length(680.0)*0.58
	return diff.limit_length(340.0)*0.34

func kill_impact(axis: Vector2) -> void:
	var gain := GameState.prefs.shake/100.0
	_kick = axis*10*gain
	_zoom_pulse = 0.03*gain

func _dash_step(delta: float) -> void:
	var remaining := minf(delta,_dash_left+DASH_EXTENSION)*DASH_SPEED
	var space := get_world_2d().direct_space_state
	while remaining>0.001:
		var step := minf(6,remaining)
		remaining -= step
		_dash_left -= step/DASH_SPEED
		_dash_query.transform = Transform2D(0,global_position+_dash_dir*step)
		var hits := space.intersect_shape(_dash_query)
		var blocked := false
		for hit in hits:
			var body = hit.collider
			if body.collision_layer&1 or (body.collision_layer&8 and (not body.has_meta("door_root") or body.get_meta("door_root").locked)):
				blocked = true
				break
		if blocked:
			_dash_left = -1
			break
		var clear := true
		for hit in hits:
			var body = hit.collider
			if body.has_method("shatter"):
				if not body.broken:
					body.shatter(_dash_dir)
			elif body.has_meta("door_root"):
				var door = body.get_meta("door_root")
				if not door._is_open:
					door.kick_open(_dash_dir)
				clear = false
			else:
				clear = false
		global_position = _dash_query.transform.origin
		if clear:
			_last_clear = global_position
			if _dash_left<=0:
				break
	if _dash_left<=-DASH_EXTENSION+0.00001 or (_dash_left<=0 and global_position==_last_clear):
		global_position = _last_clear
		_dash_left = 0
		collision_mask = BODY_MASK
		velocity = Vector2.ZERO
	queue_redraw()

func _physics_process(delta: float) -> void:
	_dash_cd = maxf(0,_dash_cd-delta)
	_guard_time = maxf(0,_guard_time-delta)
	if _zoom_pulse>0:
		_zoom_pulse = maxf(0,_zoom_pulse-delta*0.28)
		_camera.zoom = Vector2.ONE*(CAMERA_ZOOM+_zoom_pulse)
	_hit_flash = maxf(0,_hit_flash-delta)
	_shake_strength = maxf(0,_shake_strength-delta*38.0)
	_lunge_cd = maxf(0,_lunge_cd-delta)
	_attack_cooldown = maxf(0,_attack_cooldown-delta)
	if _empty_click_delay > 0:
		_empty_click_delay -= delta
		if _empty_click_delay <= 0 and weapon_id == "pistol" and ammo == 0:
			AudioSynth.play_sfx("empty",0.0,3.0)
	_swing_visual = maxf(0,_swing_visual-delta)
	_recoil = maxf(0,_recoil-delta*9.6)
	_hint_time -= delta
	_aim_offset = _aim_offset.lerp(_get_look_ahead_offset(),1-exp(-delta*11))
	# Keep the heroine clear of the HUD when looking straight up or down.
	var scroll := _aim_offset
	scroll.y = clampf(scroll.y,-172,175)
	_camera.offset = scroll+_kick
	_kick = _kick.move_toward(Vector2.ZERO,delta*104)
	if _shake_strength>0:
		_camera.offset += Vector2.from_angle(_fx_rng.randf()*TAU)*_shake_strength*GameState.prefs.shake/100.0
	if is_dead:
		velocity = velocity.move_toward(Vector2.ZERO,900.0*delta)
		move_and_slide()
		queue_redraw()
		return
	var run := GameState.run
	if _finish_time>0:
		_finish_step(delta)
		queue_redraw()
		return
	var input_vec := Input.get_vector("move_left","move_right","move_up","move_down")
	if Input.is_action_just_pressed("dash") and _dash_cd<=0:
		_dash_cd = 0.8
		_dash_left = 0.16
		_dash_dir = input_vec.normalized() if not input_vec.is_zero_approx() else _aim().normalized()
		if _dash_dir.is_zero_approx():
			_dash_dir = Vector2.from_angle(rotation)
		_last_clear = global_position
		_dash_query.shape = _col.shape
		_dash_query.collision_mask = collision_mask
		collision_mask = 1
		velocity = _dash_dir*DASH_SPEED
		AudioSynth.play_sfx("melee_swing")
	if collision_mask==1:
		_laser_end = Vector2.ZERO
		if Input.is_action_just_pressed("throw_weapon") and not _world.surrender:
			rotation = _aim().angle()
			_slash()
		_dash_step(delta)
		return
	var speed := MOVE_SPEED*(0.92 if run.look=="biker" else 1.0)
	var accel := (5600.0 if input_vec.is_zero_approx() else 5200.0)*(1.35 if run.look=="sport" else 1.0)
	velocity = velocity.move_toward(input_vec*speed,accel*delta)
	var before := velocity
	move_and_slide()
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var body := hit.get_collider()
		if body and body.has_meta("door_root"):
			var door = body.get_meta("door_root")
			if not door._is_open and not door.locked:
				door.kick_open(before.normalized())
	var diff := _aim()
	if diff.length_squared()>4:
		rotation = diff.angle()
	_step += delta*velocity.length()*0.049
	_foot -= delta
	if _foot<=0.0 and velocity.length()>111:
		_world.footstep(self)
		_foot = 0.23
	if not Input.is_action_pressed("attack"):
		_pressed = false
	if not Input.is_action_pressed("interact"):
		_interacting = false
	if Input.is_action_pressed("interact") and not _interacting:
		_interacting = true
		_perform_interact()
	if _attack_cooldown<=0 and _finish_time<=0 and not _world.surrender and not get_tree().paused:
		var data: Dictionary = LevelData.WEAPONS[weapon_id]
		if Input.is_action_just_pressed("throw_weapon"):
			_slash()
		elif Input.is_action_pressed("attack") and not _pressed:
			if data.type=="gun":
				_perform_attack(data)
				_pressed = weapon_id!="smg" or ammo<=0
			elif weapon_id=="bottle":
				_pressed = true
				_throw_current_weapon()
			elif data.type!="gun":
				_pressed = true
				_slash()
	_update_laser()
	_update_highlights()
	queue_redraw()

func _ray(a: Vector2,b: Vector2,mask: int) -> Dictionary:
	if a.is_equal_approx(b):
		return {}
	var q := PhysicsRayQueryParameters2D.create(a,b,mask)
	q.collide_with_areas = (mask & ClueNote.LOCK_LAYER)!=0
	q.hit_from_inside = true
	return get_world_2d().direct_space_state.intersect_ray(q)

func aim_mask() -> int:
	var mask := 1 | 4 | 8 | 32
	if weapon_id=="shotgun" and _world._stash and not _world._stash.unlocked:
		mask |= ClueNote.LOCK_LAYER
	return mask

func _update_laser() -> void:
	_laser_end = Vector2.ZERO
	var data: Dictionary = LevelData.WEAPONS[weapon_id]
	if data.type!="gun" or _swing_visual>0:
		return
	var end := global_position+Vector2.from_angle(rotation)*float(data.range)
	var hit := _ray(global_position,end,aim_mask())
	_laser_end = to_local(hit.get("position",end))
	_laser_color = AIM_FREE
	if hit:
		var body: Node = hit.collider
		if body.is_in_group("enemies"):
			_laser_color = AIM_FOE
		elif body.has_method("shatter") or body==_world._stash or (body.is_in_group("shortcuts") and body.accepts_shot(weapon_id,_laser_end.length())):
			_laser_color = AIM_GLASS

func add_shake(amount: float) -> void:
	_shake_strength = maxf(_shake_strength,amount)

func _slash() -> void:
	if _attack_cooldown>0:
		return
	var blade: Dictionary = LevelData.WEAPONS.katana
	_attack_cooldown = blade.cooldown
	_swing_dir *= -1
	_blade_hit = false
	_swing_range = blade.range
	_swing_visual = 0.14
	AudioSynth.play_sfx("katana")
	_perform_melee_hit(blade,Vector2.from_angle(rotation))
	_world.emit_noise(global_position,blade.noise)

func _perform_attack(data: Dictionary) -> void:
	if _attack_cooldown>0:
		return
	if data.id=="katana":
		_slash()
		return
	var dir := Vector2.from_angle(rotation)
	var run := GameState.run
	_attack_cooldown = float(data.cooldown)*(0.75 if "tempo" in run.perks else 1.0)
	if run.look=="black" and data.type=="melee":
		_attack_cooldown /= 1.15
	if data.type=="gun":
		if ammo<=0:
			_attack_cooldown = 0.21
			_empty_click_delay = 0.0
			AudioSynth.play_sfx("empty",0.04,3.0)
			_throw_current_weapon()
			return
		ammo -= 1
		if weapon_id == "pistol" and ammo == 0:
			_empty_click_delay = 0.16
		weapon_changed.emit(weapon_id,ammo)
		var heavy := weapon_id=="shotgun"
		_recoil = 1.0
		add_shake(7.2 if heavy else 3.9)
		_kick = -dir*(9.5 if heavy else 5.0)*GameState.prefs.shake/100.0
		_world.fire_gun(global_position,dir,data,true)
	else:
		_swing_range = float(data.range)
		_swing_visual = 0.14
		if run.look=="biker":
			_attack_cooldown *= 0.7
		AudioSynth.play_sfx("katana" if weapon_id=="katana" else "melee_swing")
		_perform_melee_hit(data,dir)
	_world.emit_noise(global_position,data.noise)

func _in_arc(p: Vector2,dir: Vector2,reach: float,half: float) -> bool:
	var v := p-global_position
	return v.length()<=reach and (v.length()<22 or absf(v.angle_to(dir))<=half)

func _locked_stash(reach:=58.0) -> Node2D:
	var stash = _world._stash
	if stash and not stash.unlocked and position.distance_to(stash.position)<=reach and _ray(position,stash.position,SOLID).is_empty():
		return stash
	return null

func _near_panel(reach:=60.0) -> Node2D:
	for panel in _world._shortcuts:
		if panel.broken:
			continue
		var p: Vector2 = position.clamp(panel.bounds.position,panel.bounds.end)
		if position.distance_to(p)<=reach and _ray(position,p+position.direction_to(p)*2,SOLID).get("collider")==panel:
			return panel
	return null

func _perform_melee_hit(data: Dictionary,dir: Vector2) -> void:
	var thrust := Vector2.ZERO
	var nearest_dist := 85.01
	for target in _world._enemies:
		if target.sleeping or target.state==target.State.DEAD or (data.id=="fists" and target.enemy_type=="dog"):
			continue
		var gap := global_position.distance_to(target.global_position)
		if gap>=24 and gap<nearest_dist and _in_arc(target.global_position,dir,85,deg_to_rad(28)) and _ray(global_position,target.global_position,SOLID).is_empty():
			thrust = global_position.direction_to(target.global_position)
			nearest_dist = gap
	if not thrust.is_zero_approx() and collision_mask!=1 and _lunge_cd<=0:
		_lunge_cd = 0.45
		velocity += thrust*200
		move_and_collide(thrust*minf(6,nearest_dist-24))
	var reach := float(data.range)
	var half := deg_to_rad(float(data.arc_deg)*0.5)
	var dmg := int(data.damage)
	var contact := false
	if data.id!="fists":
		var panel := _near_panel(reach)
		if panel and _in_arc(position.clamp(panel.bounds.position,panel.bounds.end),dir,reach,half):
			panel.breach(dir)
			contact = true
		var stash := _locked_stash(reach)
		if stash and _in_arc(stash.position,dir,reach,half):
			stash.unlock(true)
			contact = true
	for guest in _world._civilians:
		if guest.collision_layer and _in_arc(guest.global_position,dir,reach+10,half) and _ray(global_position,guest.global_position,SOLID).is_empty():
			guest.struck(dir)
			contact = true
	# A long pane is hittable near either end. Compare its closest point.
	for pane in get_tree().get_nodes_in_group("glass"):
		if pane.broken:
			continue
		var target: Vector2 = pane.global_position
		var radius: Vector2 = pane.rect_size*0.5
		var nearest := (global_position+dir*reach*0.56).clamp(target-radius,target+radius)
		if _in_arc(nearest,dir,reach,half) and _ray(global_position,nearest,1|8|64).is_empty():
			pane.shatter(dir)
			contact = true
	for door in get_tree().get_nodes_in_group("doors"):
		var center: Vector2 = door.get_center_global()
		if not door._is_open and not door.locked and _in_arc(center,dir,reach+22,half) and _ray(global_position,center,1|32|64).is_empty():
			door.kick_open(dir)
			contact = true
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe.state==foe.State.DEAD or foe.sleeping or (data.id=="fists" and foe.enemy_type=="dog"):
			continue
		if _in_arc(foe.global_position,dir,reach+15,half) and _ray(global_position,foe.global_position,SOLID).is_empty():
			var impact := global_position.direction_to(foe.global_position)
			_blade_hit = data.id=="katana"
			var killed: bool = foe.take_hit(dmg,impact,data.id=="mirror_shard",data.id)
			contact = true
			if killed:
				_world.register_combo_kill("melee")
	if contact:
		AudioSynth.play_sfx("melee_hit")
		_world.trigger_hitstop(0.036,4.8)
	elif GameState.run.look=="sport" and data.id!="katana":
		_attack_cooldown += 0.11

func _can_read() -> bool:
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe.state==foe.State.ATTACK and not foe.sleeping and global_position.distance_squared_to(foe.global_position)<380.0*380.0:
			return false
	return true

func _place_for_finish(foe: Node2D,dir: Vector2) -> void:
	var target := foe.global_position-dir*18.0
	if not _ray(foe.global_position,target,1|8|32|64).is_empty():
		return
	# The centre can be unobstructed while the player's circle overlaps a corner.
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _col.shape
	query.transform = Transform2D(0,target)
	query.collision_mask = SOLID|4
	query.exclude = [foe.get_rid()]
	var space := get_world_2d().direct_space_state
	if not space.intersect_shape(query,1).is_empty():
		return
	query.transform = global_transform
	query.motion = target-global_position
	var fraction := space.cast_motion(query)
	if fraction.is_empty() or fraction[0]>=0.999:
		global_position = target

func _finish_step(delta: float) -> void:
	_finish_time = maxf(0,_finish_time-delta)
	if _strikes>=3:
		return
	if not is_instance_valid(_finishing) or _finishing.state!=_finishing.State.DOWNED:
		_finish_time = 0
		return
	if _finish_time>0.22-_strikes*0.07:
		return
	_strikes += 1
	var dir := Vector2.from_angle(rotation)
	_guard_time = 0.05
	_swing_visual = 0.14
	_swing_range = 42.0
	_kick = dir*7*GameState.prefs.shake/100.0
	_world.spawn_blood(_finishing.position,dir,6,6)
	if _strikes==3:
		_finishing.execute(dir)
		_world.register_combo_kill("finish")
	else:
		AudioSynth.play_sfx("melee_hit",0.12,-2)

func _perform_interact() -> void:
	if _finish_time>0:
		return
	var downed := _find_nearest_downed(58)
	if downed:
		var dir := global_position.direction_to(downed.global_position)
		_place_for_finish(downed,dir)
		rotation = dir.angle()
		_finishing = downed
		downed._downed_timer = maxf(downed._downed_timer,0.3)
		downed.velocity = Vector2.ZERO
		velocity = Vector2.ZERO
		_finish_time = 0.22
		_strikes = 0
		_finish_step(0)
		return
	if _world.near_stairs() and not _world.downstairs_left:
		_world.use_stairs()
		return
	var clue := _find_nearest_clue(58)
	# A swap drops the old gun at the same spot. Let the next E inspect the clue.
	if (not clue or not is_instance_valid(_pending_clue) or clue!=_pending_clue) and _try_pickup_weapon():
		_pending_clue = clue
		return
	if clue:
		if not clue.unlocked:
			if not _world.has_stash_code:
				return
			clue.unlock()
		if not _can_read():
			hint("Рядом противник. Осмотри улику после схватки.",1.35)
			return
		clue_inspected.emit(clue.collect())

func _try_pickup_weapon() -> bool:
	var wp := _find_nearest_pickup(78)
	if not wp:
		return false
	if weapon_id!="fists":
		_world.spawn_weapon_pickup(weapon_id,wp.global_position,ammo)
	weapon_id = wp.weapon_id
	ammo = wp.ammo
	wp.queue_free()
	AudioSynth.play_sfx("pickup")
	weapon_changed.emit(weapon_id,ammo)
	_hint_time = 0
	return true

func lay_down() -> void:
	_recoil = 0
	_laser_end = Vector2.ZERO
	if weapon_id=="fists":
		return
	var side := Vector2.from_angle(rotation+PI*0.5)
	if not _ray(position,position+side*30,SOLID).is_empty():
		side = -side
	var drop := position+side*24
	var obj: Node2D = _world.spawn_weapon_pickup(weapon_id,drop if _ray(position,drop,SOLID).is_empty() else position,ammo)
	obj.rotation = rotation+0.5
	weapon_id = "fists"
	ammo = -1
	weapon_changed.emit(weapon_id,ammo)

func _throw_current_weapon() -> void:
	if weapon_id=="fists":
		return
	var dir := Vector2.from_angle(rotation)
	_world.spawn_thrown_weapon(weapon_id,global_position,dir,ammo)
	AudioSynth.play_sfx("throw")
	weapon_id = "fists"
	ammo = -1
	weapon_changed.emit(weapon_id,ammo)
	_hint_time = 0

func hint(text: String,duration:=0.82) -> void:
	_hint = text
	_hint_time = duration
	prompt_changed.emit(text)

func _update_highlights() -> void:
	var downed := _find_nearest_downed(58)
	var clue := _find_nearest_clue(58)
	if not is_instance_valid(_pending_clue) or clue!=_pending_clue:
		_pending_clue = null
	var pickup := _find_nearest_pickup(78) if not _pending_clue else null
	for c in get_tree().get_nodes_in_group("clues"):
		c.highlighted = c==clue and downed==null and not pickup
	for wp in get_tree().get_nodes_in_group("pickups"):
		wp.highlighted = wp==pickup and downed==null
	var key := "[%s]  "%("A" if _pad_aim else GameState.prefs.label("interact"))
	if _hint_time>0:
		prompt_changed.emit(_hint)
	elif downed:
		prompt_changed.emit(key+"Добить")
	elif _world.near_stairs():
		if _world.downstairs_left:
			prompt_changed.emit("Лестница закрыта · Осталось на этаже %d"%_world.downstairs_left)
		else:
			prompt_changed.emit(key+("Подняться на второй этаж" if _world.floor_index==0 else "Спуститься на первый этаж"))
	elif pickup:
		prompt_changed.emit(key+pickup.get_display_label())
	elif clue:
		if not clue.unlocked:
			if _world.has_stash_code:
				prompt_changed.emit("[%s] Открыть тайник кодом"%("A" if _pad_aim else GameState.prefs.label("interact")))
			else:
				prompt_changed.emit("Тайник заперт · Код у цели или взлом оружием")
		else:
			prompt_changed.emit(key+"Осмотреть улику" if _can_read() else "Рядом противник. Здесь опасно читать.")
	elif _near_panel():
		prompt_changed.emit("Хрупкая стена · Удар оружием, бросок или дробовик")
	else:
		prompt_changed.emit("")

func _find_nearest_downed(max_dist: float) -> Node2D:
	return _nearest("enemies",max_dist)
func _find_nearest_clue(max_dist: float) -> Node2D:
	return _nearest("clues",max_dist)
func _find_nearest_pickup(max_dist: float) -> Node2D:
	var loaded := _nearest("pickups",max_dist,true)
	if loaded or LevelData.WEAPONS[weapon_id].type=="gun":
		return loaded
	return _nearest("pickups",max_dist)

func _nearest(group: String,limit: float,loaded_only:=false) -> Node2D:
	var best: Node2D
	var max_dist := limit
	for obj in get_tree().get_nodes_in_group(group):
		if obj.is_queued_for_deletion():
			continue
		if group=="enemies" and obj.state!=obj.State.DOWNED:
			continue
		if group=="clues" and obj.collected:
			continue
		if group=="pickups":
			if (loaded_only and obj.ammo<=0) or obj.is_thrown or _world.surrender or obj.weapon_id in ["tape","console","terminal"]:
				continue
		var dist := global_position.distance_to(obj.global_position)
		if dist<=max_dist and _ray(global_position,obj.global_position,SOLID).is_empty():
			best = obj
			max_dist = dist
	return best

func take_damage(amount: int, hit_dir: Vector2) -> void:
	if is_dead or amount<=0 or _guard_time>0:
		return
	_world.on_wound()
	damaged.emit()
	die(hit_dir)

func die(hit_dir: Vector2) -> void:
	if is_dead:
		return
	is_dead = true
	hp_changed.emit(0,MAX_HP)
	collision_layer = 0
	collision_mask = SOLID
	velocity = hit_dir.normalized()*180.0
	AudioSynth.play_sfx("player_death")
	add_shake(12.0)
	_world.spawn_blood(global_position,hit_dir,36,24)
	player_died.emit()
	queue_redraw()

const CLIP_SHADER := preload("res://assets/pink_step/player_occlusion.gdshader")
var _clip := ShaderMaterial.new()
var _blockers := PackedVector4Array()

func _add_blocker(rect: Rect2) -> void:
	if _blockers.size()<32:
		_blockers.append(Vector4(rect.position.x,rect.position.y,rect.end.x,rect.end.y))

func _clip_walls() -> void:
	if not _world:
		return
	# All weapon poses and dash trails fit inside this local area.
	var area := Rect2(position-Vector2(82,82),Vector2(164,164))
	_blockers.clear()
	for wall: Rect2 in _world._level_data.walls:
		if area.intersects(wall):
			_add_blocker(wall)
	for door in _world._doors:
		if door._is_open:
			continue
		var size := Vector2(12,door.length) if door.vertical else Vector2(door.length,12)
		var leaf := Rect2(door.get_frame_center()-size*0.5,size)
		if area.intersects(leaf):
			_add_blocker(leaf)
	_clip.set_shader_parameter("origin",global_position)
	_clip.set_shader_parameter("count",_blockers.size())
	if not _blockers.is_empty():
		_blockers.resize(32)
		_clip.set_shader_parameter("blockers",_blockers)

func _draw() -> void:
	_clip_walls()
	if collision_mask==1:
		for i in range(-1,2):
			var start := Vector2(0,i*8)
			draw_line(start,start-_dash_dir.rotated(-rotation)*(58-abs(i)*17),Color("7CE8D580"),3)
	var outfit: Array = GameState.Run.LOOKS[GameState.run.look]
	if is_dead:
		Ink.fallen(self,Color(outfit[1]),false,true)
		return
	if _finish_time<=0 and not _laser_end.is_zero_approx() and _laser_end.x>22:
		draw_line(Vector2(22,0),_laser_end,Color(_laser_color,0.52),1.7)
		draw_circle(_laser_end,5.0,Color(_laser_color,0.41))
		draw_circle(_laser_end,2.7,_laser_color)
	if _swing_visual>0.0:
		var arc := 1.0-_swing_visual/0.14
		if _swing_range==LevelData.WEAPONS.katana.range:
			var tip := Ink.slash_angle(_swing_visual,_swing_dir)
			var fade := 1.0-smoothstep(0.65,1.0,arc)
			for layer in 3:
				var points := PackedVector2Array()
				var width := [19.0,11.0,4.0][layer] as float
				var tint: Color = [Color("B9DFFF66"),Color("FF2949BF") if _blade_hit else Color("CAE7FFAA"),Color.WHITE][layer]
				for j in 17:
					var f := j/16.0
					var axis := Vector2.from_angle(tip-_swing_dir*f*minf(1.95,arc*3.25+0.12))
					var rim := 74.0-8.0*f
					points.append(axis*rim)
					points.insert(0,axis*(rim-width*(1.0-f*0.98)))
				draw_colored_polygon(points,Color(tint,tint.a*fade))
		else:
			draw_arc(Vector2.ZERO,_swing_range,-1.0+arc,0.08+arc,14,Color(AIM_FREE,1-arc),5.0)
	var held := weapon_id
	if _finish_time>0:
		held = "fists"
	elif _swing_visual>0 or held=="fists":
		held = "katana"
	Ink.person(self,"hero",Color(outfit[1]),Color(outfit[2]),held,_step,velocity.length()/MOVE_SPEED,_recoil,_swing_visual,_hit_flash,0,_swing_dir,velocity)
