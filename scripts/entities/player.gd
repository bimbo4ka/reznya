extends CharacterBody2D

signal weapon_changed(weapon_id: String, ammo: int)
signal clue_inspected(clue_data: Dictionary)
signal prompt_changed(prompt_text: String)
signal hp_changed(hp: int, max_hp: int)
signal damaged
signal player_died

const MOVE_SPEED := 305.0
const MAX_HP := 5
const INVULN_DURATION := 0.70

var weapon_id: String = "fists"
var ammo: int = -1
var hp: int = MAX_HP
var is_dead: bool = false

var _attack_cooldown: float = 0.0
var _swing_visual: float = 0.0
var _swing_range: float = 48.0
var _shake_strength: float = 0.0
var _invuln_timer: float = 0.0
var _hit_flash: float = 0.0
var _world: Node = null
var _camera: Camera2D

func setup(world_ref: Node) -> void:
	_world = world_ref

func _ready() -> void:
	add_to_group("player")
	collision_layer = 2 # Layer 2: Player
	collision_mask = 1 | 4 | 8 # Walls, enemies, doors
	z_index = 5

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 14.0
	col.shape = shape
	add_child(col)

	_camera = Camera2D.new()
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 14.0
	_camera.zoom = Vector2(1.12, 1.12)
	add_child(_camera)

	weapon_changed.emit(weapon_id, ammo)
	hp_changed.emit(hp, MAX_HP)

func _physics_process(delta: float) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
	if _shake_strength > 0.0:
		_shake_strength = maxf(0.0, _shake_strength - delta * 28.0)
		_camera.offset = _get_look_ahead_offset() + Vector2(
			randf_range(-_shake_strength, _shake_strength),
			randf_range(-_shake_strength, _shake_strength)
		)
	else:
		_camera.offset = _camera.offset.lerp(_get_look_ahead_offset(), minf(1.0, delta * 12.0))

	if is_dead:
		velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
		move_and_slide()
		queue_redraw()
		return

	if _attack_cooldown > 0.0:
		_attack_cooldown -= delta
	if _swing_visual > 0.0:
		_swing_visual -= delta

	# Movement
	var input_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_vec.length_squared() > 0.01:
		velocity = input_vec.normalized() * MOVE_SPEED
	else:
		velocity = Vector2.ZERO
	move_and_slide()

	# Face mouse cursor
	var mouse_pos := get_global_mouse_position()
	var aim_dir := (mouse_pos - global_position)
	if aim_dir.length_squared() > 4.0:
		rotation = aim_dir.angle()

	# Update contextual interaction prompts & highlights
	_update_highlights()

	# Combat inputs
	var w_data: Dictionary = LevelData.WEAPONS.get(weapon_id, LevelData.WEAPONS["fists"])
	var is_auto := weapon_id == "smg"
	var attack_pressed := Input.is_action_pressed("attack") if is_auto else Input.is_action_just_pressed("attack")
	if attack_pressed and _attack_cooldown <= 0.0:
		_perform_attack(w_data)

	if Input.is_action_just_pressed("throw_weapon"):
		if weapon_id != "fists":
			_throw_current_weapon()
		else:
			_try_pickup_weapon()

	if Input.is_action_just_pressed("interact"):
		_perform_interact()

	queue_redraw()

func _get_look_ahead_offset() -> Vector2:
	if is_dead:
		return Vector2.ZERO
	var diff := get_global_mouse_position() - global_position
	var clamped := diff.limit_length(360.0) * 0.34
	return clamped

func add_shake(amount: float) -> void:
	_shake_strength = maxf(_shake_strength, amount)

func _perform_attack(w_data: Dictionary) -> void:
	var dir := Vector2.from_angle(rotation)
	if w_data.get("type", "melee") == "gun":
		if ammo <= 0:
			_attack_cooldown = 0.2
			AudioSynth.play_sfx("empty")
			prompt_changed.emit("ПУСТОЙ МАГАЗИН — [ПКМ] БРОСИТЬ")
			return
		ammo -= 1
		_attack_cooldown = w_data.get("cooldown", 0.25)
		weapon_changed.emit(weapon_id, ammo)
		add_shake(4.5 if weapon_id != "shotgun" else 9.0)
		if _world and _world.has_method("fire_gun_ray"):
			var muzzle := global_position + dir * 20.0
			_world.fire_gun_ray(muzzle, dir, w_data, true)
		if _world and _world.has_method("emit_noise"):
			_world.emit_noise(global_position, w_data.get("noise", 650.0))
	else:
		_attack_cooldown = w_data.get("cooldown", 0.28)
		_swing_range = w_data.get("range", 52.0)
		_swing_visual = 0.14
		AudioSynth.play_sfx("melee_swing")
		_perform_melee_hit(w_data, dir)
		if _world and _world.has_method("emit_noise"):
			_world.emit_noise(global_position, w_data.get("noise", 180.0))

func _perform_melee_hit(w_data: Dictionary, dir: Vector2) -> void:
	var hit_range: float = w_data.get("range", 52.0)
	var half_arc: float = deg_to_rad(float(w_data.get("arc_deg", 90.0)) * 0.5)
	var dmg: int = w_data.get("damage", 1)
	var lethal_sharp := weapon_id == "mirror_shard"
	var hit_any := false

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or enemy.state == enemy.State.DEAD:
			continue
		var to_e: Vector2 = enemy.global_position - global_position
		var dist := to_e.length()
		if dist <= hit_range + 16.0:
			var ang := absf(angle_difference(dir.angle(), to_e.angle()))
			if dist < 24.0 or ang <= half_arc:
				# Check wall obstruction
				var space := get_world_2d().direct_space_state
				var q := PhysicsRayQueryParameters2D.create(global_position, enemy.global_position, 1)
				if space.intersect_ray(q).is_empty():
					var killed: bool = enemy.take_hit(dmg, to_e.normalized(), lethal_sharp, "melee")
					hit_any = true
					if killed and _world and _world.has_method("register_combo_kill"):
						_world.register_combo_kill()

	# Also kick doors in front of swing
	for door in get_tree().get_nodes_in_group("doors"):
		if is_instance_valid(door) and door.global_position.distance_to(global_position + dir * 28.0) < 62.0:
			if door.has_method("kick_open"):
				door.kick_open(dir, true)

	if hit_any:
		AudioSynth.play_sfx("melee_hit")
		add_shake(5.5)
		if _world and _world.has_method("trigger_hitstop"):
			_world.trigger_hitstop(0.038, 5.5)

func _perform_interact() -> void:
	# 1. Execute downed enemy
	var downed := _find_nearest_downed(58.0)
	if downed:
		var dir := (downed.global_position - global_position).normalized()
		global_position = downed.global_position - dir * 18.0
		rotation = dir.angle()
		downed.execute(dir)
		add_shake(8.5)
		heal(1)
		if _world and _world.has_method("register_combo_kill"):
			_world.register_combo_kill()
		return

	# 2. Inspect clue
	var clue := _find_nearest_clue(58.0)
	if clue:
		var data: Dictionary = clue.collect()
		clue_inspected.emit(data)
		return

	# 3. Pick up / swap weapon
	_try_pickup_weapon()

func _try_pickup_weapon() -> void:
	var wp := _find_nearest_pickup(54.0)
	if not wp:
		return
	var new_id: String = wp.weapon_id
	var new_ammo: int = wp.ammo
	var drop_pos := wp.global_position
	wp.queue_free()

	if weapon_id != "fists" and _world and _world.has_method("spawn_weapon_pickup"):
		_world.spawn_weapon_pickup(weapon_id, drop_pos, ammo)

	weapon_id = new_id
	ammo = new_ammo
	AudioSynth.play_sfx("pickup")
	weapon_changed.emit(weapon_id, ammo)

func _throw_current_weapon() -> void:
	if weapon_id == "fists":
		return
	var dir := Vector2.from_angle(rotation)
	if _world and _world.has_method("spawn_thrown_weapon"):
		_world.spawn_thrown_weapon(weapon_id, global_position + dir * 22.0, dir, ammo)
	AudioSynth.play_sfx("throw")
	weapon_id = "fists"
	ammo = -1
	weapon_changed.emit(weapon_id, ammo)

func _update_highlights() -> void:
	var best_prompt := ""
	var downed := _find_nearest_downed(58.0)
	if downed:
		best_prompt = "[E / ПРОБЕЛ] ДОБИТЬ"

	var near_clue := _find_nearest_clue(58.0)
	for c in get_tree().get_nodes_in_group("clues"):
		if is_instance_valid(c):
			c.highlighted = (c == near_clue)
	if near_clue and best_prompt == "":
		best_prompt = "[E / ПРОБЕЛ] ОСМОТРЕТЬ УЛИКУ"

	var near_wp := _find_nearest_pickup(54.0)
	for w in get_tree().get_nodes_in_group("pickups"):
		if is_instance_valid(w):
			w.highlighted = (w == near_wp)
	if near_wp and best_prompt == "":
		best_prompt = "[E] ВЗЯТЬ: " + near_wp.get_display_label()

	prompt_changed.emit(best_prompt)

func _find_nearest_downed(max_dist: float) -> Node2D:
	var best: Node2D = null
	var best_d := max_dist
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.state == e.State.DOWNED:
			var d := global_position.distance_to(e.global_position)
			if d < best_d:
				best_d = d
				best = e
	return best

func _find_nearest_clue(max_dist: float) -> Node2D:
	var best: Node2D = null
	var best_d := max_dist
	for c in get_tree().get_nodes_in_group("clues"):
		if is_instance_valid(c):
			var d := global_position.distance_to(c.global_position)
			if d < best_d:
				best_d = d
				best = c
	return best

func _find_nearest_pickup(max_dist: float) -> Node2D:
	var best: Node2D = null
	var best_d := max_dist
	for w in get_tree().get_nodes_in_group("pickups"):
		if is_instance_valid(w) and not w.is_thrown:
			var d := global_position.distance_to(w.global_position)
			if d < best_d:
				best_d = d
				best = w
	return best

func heal(amount: int) -> void:
	if is_dead or amount <= 0 or hp >= MAX_HP:
		return
	hp = mini(MAX_HP, hp + amount)
	hp_changed.emit(hp, MAX_HP)

func take_damage(amount: int, hit_dir: Vector2) -> void:
	if is_dead or _invuln_timer > 0.0:
		return
	hp = maxi(0, hp - maxi(1, amount))
	hp_changed.emit(hp, MAX_HP)
	if hp <= 0:
		die(hit_dir)
		return

	_invuln_timer = INVULN_DURATION
	_hit_flash = 0.16
	velocity = hit_dir.normalized() * 190.0
	AudioSynth.play_sfx("melee_hit", 0.12, 1.0)
	add_shake(7.5)
	if _world and _world.has_method("spawn_blood"):
		_world.spawn_blood(global_position, hit_dir, 9, 10.0)
	damaged.emit()
	queue_redraw()

func die(hit_dir: Vector2) -> void:
	if is_dead:
		return
	hp = 0
	hp_changed.emit(0, MAX_HP)
	is_dead = true
	collision_layer = 0
	collision_mask = 1
	velocity = hit_dir.normalized() * 180.0
	AudioSynth.play_sfx("player_death")
	add_shake(12.0)
	if _world and _world.has_method("spawn_blood"):
		_world.spawn_blood(global_position, hit_dir, 20, 20.0)
	player_died.emit()
	queue_redraw()

func _draw() -> void:
	if is_dead:
		draw_circle(Vector2.ZERO, 13.0, Color("7F1D1D"))
		draw_circle(Vector2(6, -3), 7.5, Color("F4A6C1"))
		return

	# Swing arc feedback
	if _swing_visual > 0.0:
		draw_arc(Vector2.ZERO, _swing_range * 0.85, -0.75, 0.75, 14, Color("7CE8D5", 0.85), 5.0)

	# Invulnerability ring feedback after taking damage
	var invuln_blink := _invuln_timer > 0.0 and int(_invuln_timer * 18.0) % 2 == 0
	if _invuln_timer > 0.0:
		draw_arc(Vector2.ZERO, 17.5, 0.0, TAU, 24, Color("FDE047", 0.7), 2.0)

	# Protagonist silhouette (girl in jacket with dark hair + pink/cyan neon trim)
	var jacket_col := Color("FEE2E2") if _hit_flash > 0.0 else (Color("FB7185", 0.55) if invuln_blink else Color("F43F5E"))
	draw_circle(Vector2(0, -10), 6.5, Color("1E1B2E"))
	draw_circle(Vector2(0, 10), 6.5, Color("1E1B2E"))
	draw_circle(Vector2.ZERO, 12.0, jacket_col)
	draw_arc(Vector2.ZERO, 12.0, 0.0, TAU, 24, Color("F8FAFC"), 1.6)

	# Equipped weapon in hand
	var w_data: Dictionary = LevelData.WEAPONS.get(weapon_id, LevelData.WEAPONS["fists"])
	var w_col: Color = w_data.get("color", Color.WHITE)
	if weapon_id != "fists":
		var len := 22.0 if weapon_id == "shotgun" else 16.0
		draw_line(Vector2(8, 5), Vector2(8.0 + len, 5), w_col, 3.5, true)

	# Head & hair
	draw_circle(Vector2(2, 0), 7.5, Color("FDE68A"))
	draw_circle(Vector2(-1, 0), 7.5, Color("0F172A"))
	draw_circle(Vector2(5, 0), 3.2, Color("7CE8D5"))
