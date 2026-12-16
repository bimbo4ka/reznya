extends CharacterBody2D

signal weapon_changed(weapon_id: String, ammo: int)
signal clue_inspected(clue_data: Dictionary)
signal prompt_changed(prompt_text: String)
signal hp_changed(hp: int, max_hp: int)
signal damaged
signal player_died

const Ink := preload("res://scripts/entities/character_ink.gd")
const ClueNote := preload("res://scripts/entities/clue_note.gd")
const INVULN_DURATION := 0.28
const MOVE_SPEED := 282.0
const SOLID := 1 | 8 | 32 | 64
const SHOCK := 0.5
const AIM_FOE := Color("FF3153")
const AIM_GLASS := Color("FFD056")
const AIM_FREE := Color("92EFDE")

var weapon_id := "fists"
var ammo := -1
var is_dead := false
# Keep the damage separate from the selected capacity. Lowering it on pause
# cannot kill Rin, and cycling it back up cannot erase earlier hits.
@onready var max_hp: int = GameState.prefs.hearts
var _lost_hearts := 0
var hp: int:
	get:
		return health_at_capacity(max_hp)
var _world: Node
var _camera: Camera2D
var _col: CollisionShape2D
var _attack_cooldown := 0.0
var _empty_click_delay := 0.0
var _swing_visual := 0.0
var _swing_range := 48.0
var _shake_strength := 0.0
var _invuln_timer := 0.0
var _hit_flash := 0.0
var _windup := 0.0
var _kick := Vector2.ZERO
var _shock := 0.0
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
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 4 | 8 | 32 | 64
	motion_mode = MOTION_MODE_FLOATING
	z_index = 5
	_col = CollisionShape2D.new()
	_col.shape = CircleShape2D.new()
	_col.shape.radius = 14.0
	add_child(_col)
	_camera = Camera2D.new()
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 14.0
	_camera.zoom = Vector2(1.28,1.28)
	_camera.ignore_rotation = true
	add_child(_camera)
	_camera.reset_smoothing()
	rotation = -PI/2
	_fx_rng.seed = 619
	release_required()
	weapon_changed.emit(weapon_id,ammo)
	hp_changed.emit(hp,max_hp)

func health_at_capacity(capacity: int) -> int:
	return 0 if is_dead else maxi(1,capacity-_lost_hearts)

func apply_health_setting() -> void:
	if not is_dead and max_hp!=GameState.prefs.hearts:
		max_hp = GameState.prefs.hearts
		hp_changed.emit(hp,max_hp)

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

func _physics_process(delta: float) -> void:
	_invuln_timer = maxf(0,_invuln_timer-delta)
	_hit_flash = maxf(0,_hit_flash-delta)
	_shock = maxf(0,_shock-delta)
	_shake_strength = maxf(0,_shake_strength-delta*38.0)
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
	AudioSynth.shock(shock_amount())
	if is_dead:
		velocity = velocity.move_toward(Vector2.ZERO,900.0*delta)
		move_and_slide()
		queue_redraw()
		return
	var run := GameState.run
	var input_vec := Input.get_vector("move_left","move_right","move_up","move_down")
	var speed := MOVE_SPEED*(0.92 if run.look=="biker" else 1.0)
	var accel := (2130.0 if input_vec.length_squared()>0.01 else 2450.0)*(1.35 if run.look=="sport" else 1.0)
	if _shock>0:
		speed *= 1.0-0.63*sqrt(shock_amount())
		accel *= 0.66
	if _windup>0:
		speed *= 0.62
	velocity = velocity.move_toward(input_vec*speed,accel*delta)
	var before := velocity
	move_and_slide()
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var body := hit.get_collider()
		if body and body.has_meta("door_root"):
			var door = body.get_meta("door_root")
			if not door._is_open and not door.locked:
				door.kick_open(before.normalized(),true,true)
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
	var data: Dictionary = LevelData.WEAPONS[weapon_id]
	if _windup>0:
		_windup = maxf(0,_windup-delta)
		if _windup==0:
			# A contextual strike with a gun equipped must not fire it or spend ammo.
			_perform_attack(LevelData.WEAPONS.fists if data.type=="gun" else data,true)
	else:
		if Input.is_action_just_pressed("strong") and _attack_cooldown<=0.0 and (data.type=="melee" or _near_panel() or _locked_stash()):
			_windup = 0.105 if run.look=="biker" else 0.15
		elif Input.is_action_pressed("attack") and not _pressed and _attack_cooldown<=0.0:
			_pressed = weapon_id!="smg"
			_perform_attack(data)
		elif Input.is_action_just_pressed("throw_weapon"):
			if weapon_id=="fists":
				_try_pickup_weapon()
			else:
				_throw_current_weapon()
		elif Input.is_action_pressed("interact") and not _interacting:
			_interacting = true
			_perform_interact()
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
	if _world._stash and not _world._stash.unlocked:
		mask |= ClueNote.LOCK_LAYER
	return mask

func _update_laser() -> void:
	_laser_end = Vector2.ZERO
	var data: Dictionary = LevelData.WEAPONS[weapon_id]
	if data.type!="gun":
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

func shock_amount() -> float:
	return clampf(_shock/SHOCK,0.0,1.0)

func add_shake(amount: float) -> void:
	_shake_strength = maxf(_shake_strength,amount)

func _perform_attack(data: Dictionary,strong:=false) -> void:
	var dir := Vector2.from_angle(rotation)
	var run := GameState.run
	_attack_cooldown = float(data.cooldown)*(0.75 if "tempo" in run.perks else 1.0)
	if run.look=="black" and hp==1:
		_attack_cooldown /= 1.4
	if data.type=="gun":
		if ammo<=0:
			_attack_cooldown = 0.21
			_empty_click_delay = 0.0
			AudioSynth.play_sfx("empty",0.04,3.0)
			hint("Пусто   /   "+GameState.prefs.label("throw_weapon")+"   Бросить")
			return
		ammo -= 1
		if weapon_id == "pistol" and ammo == 0:
			_empty_click_delay = 0.16
		weapon_changed.emit(weapon_id,ammo)
		var heavy := weapon_id=="shotgun"
		_recoil = 1.0
		add_shake(7.2 if heavy else 3.9)
		_kick = -dir*(9.5 if heavy else 5.0)*GameState.prefs.shake/100.0
		_world.fire_gun_ray(global_position,dir,data,true)
	else:
		_swing_range = float(data.range)+(12.0 if strong else 0.0)
		_swing_visual = 0.155
		if strong:
			_attack_cooldown += 0.105
		AudioSynth.play_sfx("katana" if weapon_id=="katana" else "melee_swing")
		_perform_melee_hit(data,dir,strong)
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

func _perform_melee_hit(data: Dictionary,dir: Vector2,strong:=false) -> void:
	var reach := float(data.range)+(12.0 if strong else 0.0)
	var half := deg_to_rad(float(data.arc_deg)*0.5)
	var dmg := int(data.damage)+(1 if strong else 0)
	var contact := false
	if strong:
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
		if not door.locked and _in_arc(center,dir,reach+22,half) and _ray(global_position,center,1|32|64).is_empty():
			door.kick_open(dir,true,true)
			contact = true
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe.state==foe.State.DEAD or foe.sleeping:
			continue
		if _in_arc(foe.global_position,dir,reach+15,half) and _ray(global_position,foe.global_position,SOLID).is_empty():
			var impact := global_position.direction_to(foe.global_position)
			var killed: bool = foe.take_hit(dmg,impact,weapon_id=="mirror_shard","strong" if strong else "melee")
			contact = true
			if killed:
				if strong:
					_world.register_combo_kill("strong")
				else:
					_world.register_combo_kill("melee")
	if contact:
		AudioSynth.play_sfx("melee_hit")
		_world.trigger_hitstop(0.052 if strong else 0.036,6.2 if strong else 4.8)
	elif GameState.run.look=="sport":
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

func _perform_interact() -> void:
	var downed := _find_nearest_downed(58)
	if downed:
		var dir := global_position.direction_to(downed.global_position)
		_place_for_finish(downed,dir)
		rotation = dir.angle()
		_swing_visual = 0.155
		_swing_range = 42.0
		var edge := _ray(downed.global_position,downed.global_position+dir*42,1|64)
		downed.execute(dir)
		if "velvet" in GameState.run.perks:
			_shock = 0.0
		var style := "finish"
		if edge:
			style = "desk" if edge.collider.collision_layer==64 else "wall"
		_world.register_combo_kill(style)
		return
	var clue := _find_nearest_clue(58)
	if clue and (_can_read() or not _find_nearest_pickup(54)):
		if not clue.unlocked:
			if not _world.has_stash_code:
				return
			clue.unlock()
		if not _can_read():
			hint("Рядом противник. Осмотри улику после схватки.",1.35)
			return
		clue_inspected.emit(clue.collect())
		return
	if _try_pickup_weapon():
		return
	var door := _nearest_door()
	if door:
		door.toggle(global_position.direction_to(door.get_frame_center()))

func _try_pickup_weapon() -> bool:
	var wp := _find_nearest_pickup(54)
	if not wp:
		return false
	if wp.weapon_id in ["tape","console","terminal"]:
		_world.use_objective(wp)
		return true
	if weapon_id!="fists":
		_world.spawn_weapon_pickup(weapon_id,wp.global_position,ammo)
	weapon_id = wp.weapon_id
	ammo = wp.ammo
	wp.queue_free()
	AudioSynth.play_sfx("pickup")
	weapon_changed.emit(weapon_id,ammo)
	_attack_cooldown = minf(_attack_cooldown,0.105)
	_hint_time = 0
	return true

func lay_down() -> void:
	_windup = 0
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
	var pickup := _find_nearest_pickup(54)
	if pickup and clue and not _can_read():
		clue = null
	for c in get_tree().get_nodes_in_group("clues"):
		c.highlighted = c==clue and downed==null
	for wp in get_tree().get_nodes_in_group("pickups"):
		wp.highlighted = wp==pickup and downed==null and clue==null
	var key := GameState.prefs.label("interact")+"    "
	if _hint_time>0:
		prompt_changed.emit(_hint)
	elif downed:
		prompt_changed.emit(key+"Добить")
	elif clue:
		if not clue.unlocked:
			if _world.has_stash_code:
				prompt_changed.emit("[%s] Открыть тайник кодом"%("A" if _pad_aim else GameState.prefs.label("interact")))
			else:
				var force := "LB" if _pad_aim else GameState.prefs.label("strong")
				prompt_changed.emit("Тайник заперт · Код у цели · Взлом [%s] или выстрел"%force)
		else:
			prompt_changed.emit(key+"Осмотреть улику" if _can_read() else "Рядом противник. Здесь опасно читать.")
	elif pickup:
		prompt_changed.emit(key+pickup.get_display_label())
	elif _near_panel():
		prompt_changed.emit("[%s] Пробить обход"%("LB" if _pad_aim else GameState.prefs.label("strong")))
	else:
		var door := _nearest_door()
		prompt_changed.emit(key+("Закрыть дверь" if door._is_open else "Открыть дверь") if door else "")

func _nearest_door() -> Node2D:
	for door in get_tree().get_nodes_in_group("doors"):
		if door.locked or door._cooldown>0:
			continue
		var center: Vector2 = door.get_frame_center()
		if global_position.distance_squared_to(center)<62.0*62.0 and _ray(global_position,center,1|32|64).is_empty():
			return door
	return null

func _find_nearest_downed(max_dist: float) -> Node2D:
	return _nearest("enemies",max_dist)
func _find_nearest_clue(max_dist: float) -> Node2D:
	return _nearest("clues",max_dist)
func _find_nearest_pickup(max_dist: float) -> Node2D:
	return _nearest("pickups",max_dist)

func _nearest(group: String,limit: float) -> Node2D:
	var best: Node2D
	var priority := -1
	var max_dist := limit
	for obj in get_tree().get_nodes_in_group(group):
		if obj.is_queued_for_deletion():
			continue
		if group=="enemies" and obj.state!=obj.State.DOWNED:
			continue
		if group=="clues" and obj.collected:
			continue
		if group=="pickups":
			if obj.is_thrown or (_world.surrender and obj.weapon_id not in ["tape","console","terminal"]):
				continue
		var dist := global_position.distance_to(obj.global_position)
		var weight := 0
		if group=="pickups" and obj.weapon_id in ["tape","console","terminal"]:
			weight = 1
		if weight>=priority and dist<(limit if weight>priority else max_dist) and _ray(global_position,obj.global_position,SOLID).is_empty():
			best = obj
			max_dist = dist
			priority = weight
	return best

func take_damage(amount: int, hit_dir: Vector2) -> void:
	if is_dead or _invuln_timer>0 or _world._exit_active:
		return
	var r := GameState.run
	var damage := maxi(1,amount)
	if damage>=hp and r.charge==8 and "coda" in r.perks and not r.rescue_used:
		r.rescue_used = true
		r.charge = 0
		damage = hp-1
		hint("Кода    /    Последний шанс")
	_world.on_wound()
	if damage>=hp:
		die(hit_dir)
		return
	_lost_hearts += damage
	hp_changed.emit(hp,max_hp)
	_invuln_timer = INVULN_DURATION
	_hit_flash = 0.12
	_windup = 0
	_shock = SHOCK+(0.15 if r.look=="black" else 0.0)
	velocity = velocity*0.23+hit_dir.normalized()*212.0
	_kick = hit_dir.normalized()*11.0*GameState.prefs.shake/100.0
	AudioSynth.play_sfx("shock",0.03)
	AudioSynth.play_sfx("gasp",0.05,-2)
	AudioSynth.shock(1)
	add_shake(7.5)
	_world.spawn_blood(global_position,hit_dir,16,12)
	damaged.emit()
	queue_redraw()

func die(hit_dir: Vector2) -> void:
	if is_dead:
		return
	is_dead = true
	hp_changed.emit(0,max_hp)
	collision_layer = 0
	collision_mask = SOLID
	velocity = hit_dir.normalized()*180.0
	_shock = 0
	AudioSynth.shock(0)
	AudioSynth.play_sfx("player_death")
	add_shake(12.0)
	_world.spawn_blood(global_position,hit_dir,36,24)
	player_died.emit()
	queue_redraw()

func _draw() -> void:
	var outfit: Array = GameState.Run.LOOKS[GameState.run.look]
	if is_dead:
		Ink.fallen(self,Color(outfit[1]),false,true)
		return
	if not _laser_end.is_zero_approx() and _laser_end.x>22:
		draw_line(Vector2(22,0),_laser_end,Color(_laser_color,0.52),1.7)
		draw_circle(_laser_end,5.0,Color(_laser_color,0.41))
		draw_circle(_laser_end,2.7,_laser_color)
	if _swing_visual>0.0:
		var arc := 1.0-_swing_visual/0.155
		if weapon_id=="katana" and _swing_range>42:
			var tip := 0.95-1.96*arc
			var tail := minf(1.13,tip+1.25)
			draw_arc(Vector2.ZERO,_swing_range-4,tip,tail,24,Color("FF2D884D"),12)
			draw_arc(Vector2.ZERO,_swing_range,tip,tail,24,Color("FF5492"),4)
			draw_arc(Vector2.ZERO,_swing_range+1,tip,minf(tail,tip+0.65),16,Color.WHITE,2)
		else:
			draw_arc(Vector2.ZERO,_swing_range,-1.0+arc,0.08+arc,14,Color(AIM_FREE,1-arc),5.0)
	if _invuln_timer>0.0:
		draw_arc(Vector2.ZERO,23.5,0,TAU,24,Color("FDE047",0.7),2.0)
	Ink.person(self,"hero",Color(outfit[1]),Color(outfit[2]),weapon_id,_step,velocity.length()/MOVE_SPEED,_recoil,_swing_visual,_hit_flash,_windup)
