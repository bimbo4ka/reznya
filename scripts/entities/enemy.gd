extends CharacterBody2D

signal died(enemy: Node2D)

enum State { PATROL, INVESTIGATE, ATTACK, SEARCH, DOWNED, DEAD }

var enemy_type: String = "bouncer"
var weapon_id: String = "mic_stand"
var patrol_points: Array[Vector2] = []
var state: State = State.PATROL

var _stats: Dictionary = {}
var _hp: int = 1
var _patrol_idx: int = 0
var _target_pos: Vector2 = Vector2.ZERO
var _state_timer: float = 0.0
var _reaction_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _downed_timer: float = 0.0
var _hit_flash: float = 0.0
var _ai_boot_delay: float = 0.12
var _alert_icon: String = ""
var _alert_timer: float = 0.0
var _swing_visual_timer: float = 0.0

var _world: Node = null
var _player: Node2D = null
var _nav_agent: NavigationAgent2D

func setup(p_type: String, p_weapon: String, p_patrol: Array, world_ref: Node, player_ref: Node2D) -> void:
	enemy_type = p_type
	weapon_id = p_weapon
	patrol_points.clear()
	for pt in p_patrol:
		patrol_points.append(pt)
	_world = world_ref
	_player = player_ref
	_stats = LevelData.ENEMY_TYPES.get(enemy_type, LevelData.ENEMY_TYPES["bouncer"])
	_hp = _stats.get("hp", 1)
	if patrol_points.is_empty():
		patrol_points.append(global_position)
	_target_pos = patrol_points[0]

func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4 # Layer 3: Enemies
	collision_mask = 1 | 4 | 8 # Walls, other enemies, doors
	z_index = 4

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 15.0
	col.shape = shape
	add_child(col)

	_nav_agent = NavigationAgent2D.new()
	_nav_agent.path_desired_distance = 14.0
	_nav_agent.target_desired_distance = 18.0
	_nav_agent.path_max_distance = 40.0
	add_child(_nav_agent)

	if _stats.is_empty():
		_stats = LevelData.ENEMY_TYPES.get(enemy_type, LevelData.ENEMY_TYPES["bouncer"])
		_hp = _stats.get("hp", 1)
	if patrol_points.is_empty():
		patrol_points.append(global_position)

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return

	if _hit_flash > 0.0:
		_hit_flash -= delta
	if _alert_timer > 0.0:
		_alert_timer -= delta
	if _swing_visual_timer > 0.0:
		_swing_visual_timer -= delta
	if _attack_cooldown > 0.0:
		_attack_cooldown -= delta

	if _ai_boot_delay > 0.0:
		_ai_boot_delay -= delta
		queue_redraw()
		return

	if state == State.DOWNED:
		_downed_timer -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 800.0 * delta)
		move_and_slide()
		if _downed_timer <= 0.0:
			state = State.SEARCH
			_state_timer = 3.0
			_alert_icon = "?"
			_alert_timer = 1.0
		queue_redraw()
		return

	# Check player visibility
	var sees_player := _can_see_player()
	if sees_player and is_instance_valid(_player) and not _player.is_dead:
		if state != State.ATTACK:
			state = State.ATTACK
			_reaction_timer = _stats.get("reaction_time", 0.28)
			_alert_icon = "!"
			_alert_timer = 0.9
			AudioSynth.play_sfx("alert", 0.06, -6.0)
		_target_pos = _player.global_position
	elif state == State.ATTACK:
		# Lost sight -> search last known position
		state = State.SEARCH
		_state_timer = 4.0
		_alert_icon = "?"
		_alert_timer = 1.0
		_nav_agent.target_position = _target_pos

	# Also check nearby fallen allies while patrolling
	if state == State.PATROL:
		_check_for_bodies()

	match state:
		State.PATROL:
			_process_patrol(delta)
		State.INVESTIGATE:
			_process_investigate(delta)
		State.ATTACK:
			_process_attack(delta)
		State.SEARCH:
			_process_search(delta)

	queue_redraw()

func _process_patrol(delta: float) -> void:
	if patrol_points.size() <= 1:
		velocity = Vector2.ZERO
		rotation = wrapf(rotation + delta * 0.45, -PI, PI)
		return
	var wp := patrol_points[_patrol_idx]
	if global_position.distance_to(wp) < 20.0:
		_patrol_idx = (_patrol_idx + 1) % patrol_points.size()
		wp = patrol_points[_patrol_idx]
		_nav_agent.target_position = wp
	elif _nav_agent.target_position.distance_to(wp) > 8.0:
		_nav_agent.target_position = wp

	_move_along_nav(_stats.get("patrol_speed", 85.0), delta)

func _process_investigate(delta: float) -> void:
	_state_timer -= delta
	if global_position.distance_to(_target_pos) > 26.0 and not _nav_agent.is_navigation_finished():
		_move_along_nav(_stats.get("speed", 160.0) * 0.78, delta)
	else:
		velocity = Vector2.ZERO
		rotation += delta * 2.2
	if _state_timer <= 0.0:
		state = State.PATROL

func _process_search(delta: float) -> void:
	_state_timer -= delta
	if global_position.distance_to(_target_pos) > 24.0 and not _nav_agent.is_navigation_finished():
		_move_along_nav(_stats.get("speed", 160.0) * 0.9, delta)
	else:
		velocity = Vector2.ZERO
		rotation += delta * 2.8
	if _state_timer <= 0.0:
		state = State.PATROL

func _process_attack(delta: float) -> void:
	if not is_instance_valid(_player) or _player.is_dead:
		state = State.PATROL
		return

	var to_player := _player.global_position - global_position
	var dist := to_player.length()
	var desired_angle := to_player.angle()
	rotation = lerp_angle(rotation, desired_angle, minf(1.0, delta * 14.0))

	if _reaction_timer > 0.0:
		_reaction_timer -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
		move_and_slide()
		return

	var w_data: Dictionary = LevelData.WEAPONS.get(weapon_id, LevelData.WEAPONS["mic_stand"])
	var is_gun: bool = str(w_data.get("type", "melee")) == "gun"

	if is_gun:
		var ideal_dist := 230.0
		if dist > ideal_dist:
			_nav_agent.target_position = _player.global_position
			_move_along_nav(_stats.get("speed", 160.0) * 0.75, delta, false)
		else:
			velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
			move_and_slide()
		if _attack_cooldown <= 0.0:
			_fire_gun(w_data, to_player.normalized())
	else:
		if dist > w_data.get("range", 52.0) * 0.85:
			_nav_agent.target_position = _player.global_position
			_move_along_nav(_stats.get("speed", 180.0), delta, false)
		else:
			velocity = Vector2.ZERO
			if _attack_cooldown <= 0.0:
				_swing_melee(w_data)

func _move_along_nav(spd: float, delta: float, turn_to_vel: bool = true) -> void:
	if _nav_agent.is_navigation_finished():
		velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
		move_and_slide()
		return
	var next_pt := _nav_agent.get_next_path_position()
	var dir := (next_pt - global_position).normalized()
	if dir.length_squared() > 0.01:
		velocity = dir * spd
		if turn_to_vel:
			rotation = lerp_angle(rotation, dir.angle(), minf(1.0, delta * 10.0))
	else:
		velocity = Vector2.ZERO
	move_and_slide()

func _fire_gun(w_data: Dictionary, dir: Vector2) -> void:
	_attack_cooldown = w_data.get("cooldown", 0.35) * 1.45 # Slightly fairer cadence than player
	if _world and _world.has_method("fire_gun_ray"):
		var muzzle := global_position + dir * 20.0
		_world.fire_gun_ray(muzzle, dir, w_data, false)
	if _world and _world.has_method("emit_noise"):
		_world.emit_noise(global_position, w_data.get("noise", 600.0))

func _swing_melee(w_data: Dictionary) -> void:
	_attack_cooldown = w_data.get("cooldown", 0.35) * 1.4
	_swing_visual_timer = 0.14
	AudioSynth.play_sfx("melee_swing", 0.1, -3.0)
	if is_instance_valid(_player) and not _player.is_dead:
		var dist := global_position.distance_to(_player.global_position)
		if dist <= w_data.get("range", 56.0) + 12.0:
			if _has_line_of_sight_to(_player.global_position):
				var hit_dir := (_player.global_position - global_position).normalized()
				if _player.has_method("take_damage"):
					_player.take_damage(1, hit_dir)
				else:
					_player.die(hit_dir)

func _can_see_player() -> bool:
	if not is_instance_valid(_player) or _player.is_dead:
		return false
	var to_player := _player.global_position - global_position
	var dist := to_player.length()
	var sight_range: float = _stats.get("sight_range", 440.0)
	if dist > sight_range:
		return false
	# Close proximity awareness even outside narrow cone
	if dist > 48.0:
		var half_fov: float = deg_to_rad(float(_stats.get("sight_fov", 120.0)) * 0.5)
		var angle_diff := absf(angle_difference(rotation, to_player.angle()))
		if angle_diff > half_fov:
			return false
	return _has_line_of_sight_to(_player.global_position)

func _has_line_of_sight_to(pos: Vector2) -> bool:
	var space := get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(global_position, pos, 1 | 8) # Walls + closed doors
	var hit := space.intersect_ray(query)
	return hit.is_empty()

func _check_for_bodies() -> void:
	for other in get_tree().get_nodes_in_group("enemies"):
		if other == self or not is_instance_valid(other):
			continue
		if other.state == State.DEAD or other.state == State.DOWNED:
			var dist := global_position.distance_to(other.global_position)
			if dist < 240.0 and _has_line_of_sight_to(other.global_position):
				hear_noise(other.global_position, 300.0)
				return

func hear_noise(noise_pos: Vector2, radius: float) -> void:
	if state == State.DEAD or state == State.DOWNED or state == State.ATTACK:
		return
	if global_position.distance_to(noise_pos) <= radius:
		state = State.INVESTIGATE
		_target_pos = noise_pos
		_state_timer = 4.0
		_alert_icon = "?"
		_alert_timer = 0.8
		if _nav_agent:
			_nav_agent.target_position = noise_pos

func apply_knockdown(dir: Vector2, duration: float = 3.2) -> void:
	if state == State.DEAD:
		return
	state = State.DOWNED
	_downed_timer = duration
	velocity = dir.normalized() * 240.0
	_alert_icon = "!"
	_alert_timer = 0.5
	if _world and _world.has_method("spawn_blood"):
		_world.spawn_blood(global_position, dir, 6, 10.0)
	queue_redraw()

func take_hit(damage: int, dir: Vector2, lethal_melee: bool = false, source: String = "gun") -> bool:
	if state == State.DEAD:
		return false

	if state == State.DOWNED:
		_die(dir)
		return true

	if damage <= 0:
		apply_knockdown(dir, 3.4)
		return false

	_hp -= damage
	_hit_flash = 0.12
	if _hp <= 0:
		_die(dir)
		return true
	else:
		# Armored heavy took partial hit: stagger & immediately turn toward attacker!
		AudioSynth.play_sfx("door_kick", 0.15, -2.0)
		velocity = dir.normalized() * 140.0
		rotation = (-dir).angle()
		if state != State.ATTACK:
			state = State.INVESTIGATE
			_target_pos = global_position - dir.normalized() * 220.0
			_state_timer = 4.0
			_alert_icon = "!"
			_alert_timer = 0.8
		if lethal_melee:
			apply_knockdown(dir, 2.2)
		return false

func execute(dir: Vector2) -> void:
	if state == State.DEAD:
		return
	AudioSynth.play_sfx("execute")
	if _world and _world.has_method("trigger_hitstop"):
		_world.trigger_hitstop(0.055, 8.0)
	_die(dir, 22, 22.0)

func _die(dir: Vector2, blood_count: int = 16, pool_r: float = 17.0) -> void:
	state = State.DEAD
	z_index = 1
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO
	_alert_icon = ""

	if _world and _world.has_method("spawn_blood"):
		_world.spawn_blood(global_position, dir, blood_count, pool_r)
	if _world and _world.has_method("drop_weapon_from_enemy") and weapon_id != "" and weapon_id != "fists":
		_world.drop_weapon_from_enemy(weapon_id, global_position + dir.normalized() * 14.0)

	died.emit(self)
	queue_redraw()

func _draw() -> void:
	var body_col: Color = _stats.get("body_color", Color("334155"))
	var acc_col: Color = _stats.get("accent_color", Color("F4A6C1"))

	if state == State.DEAD:
		# Fallen body silhouette
		draw_circle(Vector2.ZERO, 13.0, Color(body_col.r * 0.6, body_col.g * 0.6, body_col.b * 0.6))
		draw_rect(Rect2(-12, -6, 24, 12), Color("7F1D1D", 0.7))
		draw_circle(Vector2(10, 0), 7.0, Color("E2E8F0", 0.7))
		return

	if state == State.DOWNED:
		draw_circle(Vector2.ZERO, 14.0, body_col.darkened(0.25))
		draw_arc(Vector2.ZERO, 17.0, 0.0, TAU, 20, Color("FBBF24"), 2.0)
		draw_circle(Vector2(-8, 0), 7.0, Color("FDE68A"))
		return

	# Subtle vision cone hint when patrolling/investigating
	if state == State.PATROL or state == State.INVESTIGATE:
		var half_fov: float = deg_to_rad(float(_stats.get("sight_fov", 120.0)) * 0.5)
		var cone_len := 130.0
		var cone_col := Color(acc_col.r, acc_col.g, acc_col.b, 0.08)
		var pts := PackedVector2Array([
			Vector2.ZERO,
			Vector2.from_angle(-half_fov) * cone_len,
			Vector2.from_angle(0.0) * cone_len,
			Vector2.from_angle(half_fov) * cone_len
		])
		draw_colored_polygon(pts, cone_col)

	# Telegraph laser when about to shoot
	if state == State.ATTACK and _reaction_timer > 0.0:
		draw_line(Vector2(14, 0), Vector2(220, 0), Color("EF4444", 0.65), 1.8)

	# Swing arc visual
	if _swing_visual_timer > 0.0:
		draw_arc(Vector2.ZERO, 40.0, -0.85, 0.85, 12, Color("F8FAFC", 0.8), 4.0)

	# Shoulders & body
	var draw_col := Color.WHITE if _hit_flash > 0.0 else body_col
	draw_circle(Vector2(0, -10), 7.0, draw_col)
	draw_circle(Vector2(0, 10), 7.0, draw_col)
	draw_circle(Vector2.ZERO, 12.5, draw_col)

	# Armor rim for Heavy
	if enemy_type == "heavy" and _hp > 1:
		draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 20, Color("F59E0B"), 2.5)

	# Weapon barrel/held item
	draw_line(Vector2(8, 5), Vector2(21, 5), acc_col, 3.5)

	# Head
	draw_circle(Vector2(3, 0), 7.5, Color("F1F5F9"))
	draw_circle(Vector2(5, 0), 4.0, acc_col)

	# Floating alert icon (! or ?)
	if _alert_timer > 0.0 and _alert_icon != "":
		var inv := -rotation
		var offset := Vector2(0, -28).rotated(inv)
		var badge_col := Color("EF4444") if _alert_icon == "!" else Color("FBBF24")
		draw_circle(offset, 8.0, badge_col)
		draw_circle(offset, 3.0, Color.WHITE)
