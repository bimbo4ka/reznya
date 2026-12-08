extends CharacterBody3D

signal weapon_changed(weapon_id: String, ammo: int)
signal clue_inspected(clue_data: Dictionary)
signal prompt_changed(prompt_text: String)
signal hp_changed(hp: int, max_hp: int)
signal damaged
signal player_died

const SCALE_2D_TO_3D := 0.025
const MOVE_SPEED := 7.625
const WEAPON_HEIGHT := 1.05
const MAX_HP := 4
const INVULN_DURATION := 0.45

var weapon_id: String = "fists"
var ammo: int = -1
var hp: int = MAX_HP
var is_dead: bool = false

var _camera: Camera3D = null
var _world: Node = null
var _visual_root: Node3D
var _body_mat: StandardMaterial3D
var _gun_mesh: MeshInstance3D
var _gun_mat: StandardMaterial3D
var _muzzle: Marker3D
var _laser_mesh: MeshInstance3D
var _reticle: MeshInstance3D
var _ret_mat: StandardMaterial3D
var _swing_mesh: MeshInstance3D
var _invuln_ring: MeshInstance3D

var _attack_cooldown: float = 0.0
var _swing_visual: float = 0.0
var _invuln_timer: float = 0.0
var _hit_flash: float = 0.0
var _shake_strength: float = 0.0
var _current_aim_point: Vector3 = Vector3.ZERO

func setup(camera_ref: Camera3D, world_ref: Node) -> void:
	_camera = camera_ref
	_world = world_ref

func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 4 | 8 | 32

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.75
	col.shape = cap
	col.position = Vector3(0.0, 0.875, 0.0)
	add_child(col)

	_visual_root = Node3D.new()
	add_child(_visual_root)

	# Capsule body
	var body_mesh := MeshInstance3D.new()
	var mesh_cap := CapsuleMesh.new()
	mesh_cap.radius = 0.35
	mesh_cap.height = 1.65
	body_mesh.mesh = mesh_cap
	body_mesh.position = Vector3(0.0, 0.875, 0.0)
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = Color("F43F5E")
	_body_mat.roughness = 0.45
	body_mesh.material_override = _body_mat
	_visual_root.add_child(body_mesh)

	# Neon visor for facing clarity
	var visor := MeshInstance3D.new()
	var visor_box := BoxMesh.new()
	visor_box.size = Vector3(0.44, 0.20, 0.22)
	visor.mesh = visor_box
	visor.position = Vector3(0.0, 1.40, -0.25)
	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = Color("7CE8D5")
	visor_mat.emission_enabled = true
	visor_mat.emission = Color("7CE8D5")
	visor_mat.emission_energy_multiplier = 1.5
	visor.material_override = visor_mat
	_visual_root.add_child(visor)

	# Weapon mesh at WEAPON_HEIGHT
	_gun_mesh = MeshInstance3D.new()
	var gun_box := BoxMesh.new()
	gun_box.size = Vector3(0.12, 0.14, 0.65)
	_gun_mesh.mesh = gun_box
	_gun_mesh.position = Vector3(0.35, WEAPON_HEIGHT, -0.32)
	_gun_mat = StandardMaterial3D.new()
	_gun_mat.albedo_color = Color("E2E8F0")
	_gun_mat.metallic = 0.6
	_gun_mat.roughness = 0.35
	_gun_mesh.material_override = _gun_mat
	_visual_root.add_child(_gun_mesh)

	_muzzle = Marker3D.new()
	_muzzle.position = Vector3(0.35, WEAPON_HEIGHT, -0.68)
	_visual_root.add_child(_muzzle)

	# Melee swing arc flash
	_swing_mesh = MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Vector3(1.4, 0.06, 0.45)
	_swing_mesh.mesh = sbox
	_swing_mesh.position = Vector3(0.0, WEAPON_HEIGHT, -0.95)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.49, 0.91, 0.84, 0.8)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_swing_mesh.material_override = smat
	_swing_mesh.visible = false
	_visual_root.add_child(_swing_mesh)

	# Invulnerability ring
	_invuln_ring = MeshInstance3D.new()
	var itor := TorusMesh.new()
	itor.inner_radius = 0.45
	itor.outer_radius = 0.54
	_invuln_ring.mesh = itor
	_invuln_ring.position = Vector3(0.0, 0.08, 0.0)
	var imat := StandardMaterial3D.new()
	imat.albedo_color = Color("FDE047")
	imat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_invuln_ring.material_override = imat
	_invuln_ring.visible = false
	add_child(_invuln_ring)

	# Laser sight in weapon plane
	_laser_mesh = MeshInstance3D.new()
	var laser_box := BoxMesh.new()
	laser_box.size = Vector3(0.03, 0.03, 1.0)
	_laser_mesh.mesh = laser_box
	var laser_mat := StandardMaterial3D.new()
	laser_mat.albedo_color = Color(0.49, 0.91, 0.84, 0.65)
	laser_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	laser_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_laser_mesh.material_override = laser_mat
	add_child(_laser_mesh)
	_laser_mesh.top_level = true

	# Reticle ring in weapon plane (y = WEAPON_HEIGHT)
	_reticle = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.22
	torus.outer_radius = 0.30
	_reticle.mesh = torus
	_ret_mat = StandardMaterial3D.new()
	_ret_mat.albedo_color = Color(0.96, 0.65, 0.76, 0.90)
	_ret_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ret_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_reticle.material_override = _ret_mat
	add_child(_reticle)
	_reticle.top_level = true

	_refresh_weapon_mesh()
	weapon_changed.emit(weapon_id, ammo)
	hp_changed.emit(hp, MAX_HP)

func _physics_process(delta: float) -> void:
	if _shake_strength > 0.0:
		_shake_strength = maxf(0.0, _shake_strength - delta * 2.5)
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if _swing_visual > 0.0:
		_swing_visual = maxf(0.0, _swing_visual - delta)
	_swing_mesh.visible = (_swing_visual > 0.0)

	# Visual feedback for hit flash & i-frames
	_invuln_ring.visible = (_invuln_timer > 0.0 and not is_dead)
	if not is_dead and _body_mat:
		if _hit_flash > 0.0:
			_body_mat.albedo_color = Color("FEE2E2")
		elif _invuln_timer > 0.0 and int(_invuln_timer * 18.0) % 2 == 0:
			_body_mat.albedo_color = Color("FB7185")
		else:
			_body_mat.albedo_color = Color("F43F5E")

	if is_dead:
		velocity = velocity.move_toward(Vector3.ZERO, 22.0 * delta)
		move_and_slide()
		_laser_mesh.visible = false
		_reticle.visible = false
		return

	# Task 2: Isometric camera-relative WASD movement
	var input_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var move_dir := Vector3.ZERO
	if _camera:
		var cam_basis := _camera.global_transform.basis
		var cam_right := Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
		var cam_forward := Vector3(cam_basis.z.x, 0.0, cam_basis.z.z).normalized()
		move_dir = cam_right * input_vec.x + cam_forward * input_vec.y
	else:
		move_dir = Vector3(input_vec.x, 0.0, input_vec.y)

	if move_dir.length_squared() > 0.001:
		move_dir = move_dir.normalized()
		velocity.x = move_dir.x * MOVE_SPEED
		velocity.z = move_dir.z * MOVE_SPEED
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	velocity.y = 0.0
	move_and_slide()

	# Task 3: Aim strictly in the horizontal plane at WEAPON_HEIGHT
	_update_weapon_plane_aim(delta)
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

func _update_weapon_plane_aim(delta: float) -> void:
	if not _camera:
		return
	var mouse_pos := _camera.get_viewport().get_mouse_position()
	var ray_origin := _camera.project_ray_origin(mouse_pos)
	var ray_dir := _camera.project_ray_normal(mouse_pos)

	var weapon_plane := Plane(Vector3.UP, global_position.y + WEAPON_HEIGHT)
	var hit = weapon_plane.intersects_ray(ray_origin, ray_dir)
	if hit == null:
		return

	_current_aim_point = hit
	var look_xz := Vector3(_current_aim_point.x - global_position.x, 0.0, _current_aim_point.z - global_position.z)
	if look_xz.length_squared() > 0.005:
		var target_yaw := atan2(-look_xz.x, -look_xz.z)
		_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_yaw, minf(1.0, delta * 26.0))

	var muzzle_pos := _muzzle.global_position
	var shoot_dir := Vector3(_current_aim_point.x - muzzle_pos.x, 0.0, _current_aim_point.z - muzzle_pos.z)
	if shoot_dir.length_squared() < 0.005:
		shoot_dir = -_visual_root.global_transform.basis.z
		shoot_dir.y = 0.0
	shoot_dir = shoot_dir.normalized()

	var end_pos := muzzle_pos + shoot_dir * 18.0
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(muzzle_pos, end_pos, 1 | 4 | 8 | 32)
	var ray_hit := space.intersect_ray(q)
	var ret_col := Color(0.96, 0.65, 0.76, 0.90)
	if not ray_hit.is_empty():
		end_pos = ray_hit["position"]
		var col: Object = ray_hit["collider"]
		if col.is_in_group("enemies"):
			ret_col = Color(0.94, 0.27, 0.27, 0.95)
		elif col.has_method("shatter"):
			ret_col = Color(0.98, 0.75, 0.14, 0.95)
	if _ret_mat:
		_ret_mat.albedo_color = ret_col

	var beam_len := muzzle_pos.distance_to(end_pos)
	_laser_mesh.visible = beam_len > 0.08
	if _laser_mesh.visible:
		_laser_mesh.scale = Vector3(1.0, 1.0, beam_len)
		_laser_mesh.global_position = muzzle_pos.lerp(end_pos, 0.5)
		_laser_mesh.look_at(end_pos, Vector3.UP)

	_reticle.visible = true
	_reticle.global_position = _current_aim_point

func _perform_attack(w_data: Dictionary) -> void:
	var dir := _get_aim_dir()
	if str(w_data.get("type", "melee")) == "gun":
		if ammo <= 0:
			_attack_cooldown = 0.2
			AudioSynth.play_sfx("empty")
			prompt_changed.emit("ПУСТОЙ МАГАЗИН — [ПКМ] БРОСИТЬ")
			return
		ammo -= 1
		_attack_cooldown = float(w_data.get("cooldown", 0.25))
		weapon_changed.emit(weapon_id, ammo)
		add_shake(0.18 if weapon_id != "shotgun" else 0.35)
		if _world and _world.has_method("fire_gun_ray"):
			var muzzle := global_position + Vector3(0.0, WEAPON_HEIGHT, 0.0) + dir * 0.55
			_world.fire_gun_ray(muzzle, dir, w_data, true)
		if _world and _world.has_method("emit_noise"):
			_world.emit_noise(global_position, float(w_data.get("noise", 650.0)) * SCALE_2D_TO_3D)
	else:
		_attack_cooldown = float(w_data.get("cooldown", 0.28))
		_swing_visual = 0.14
		AudioSynth.play_sfx("melee_swing")
		_perform_melee_hit(w_data, dir)
		if _world and _world.has_method("emit_noise"):
			_world.emit_noise(global_position, float(w_data.get("noise", 180.0)) * SCALE_2D_TO_3D)

func _perform_melee_hit(w_data: Dictionary, dir: Vector3) -> void:
	var hit_range := float(w_data.get("range", 52.0)) * SCALE_2D_TO_3D + 0.4
	var half_arc := deg_to_rad(float(w_data.get("arc_deg", 90.0)) * 0.5)
	var dmg: int = int(w_data.get("damage", 1))
	var lethal_sharp := weapon_id == "mirror_shard"
	var hit_any := false
	var space := get_world_3d().direct_space_state

	for e_node in get_tree().get_nodes_in_group("enemies"):
		var enemy := e_node as Node3D
		if not is_instance_valid(enemy) or enemy.state == enemy.State.DEAD:
			continue
		var to_e: Vector3 = enemy.global_position - global_position
		to_e.y = 0.0
		var dist: float = to_e.length()
		if dist <= hit_range:
			var ang: float = dir.angle_to(to_e.normalized()) if dist > 0.05 else 0.0
			if dist < 0.65 or ang <= half_arc:
				var p1 := global_position + Vector3(0.0, WEAPON_HEIGHT, 0.0)
				var p2 := enemy.global_position + Vector3(0.0, WEAPON_HEIGHT, 0.0)
				var q := PhysicsRayQueryParameters3D.create(p1, p2, 1)
				if space.intersect_ray(q).is_empty():
					var killed: bool = enemy.take_hit(dmg, to_e.normalized(), lethal_sharp, "melee")
					hit_any = true
					if killed and _world and _world.has_method("register_combo_kill"):
						_world.register_combo_kill()

	for door in get_tree().get_nodes_in_group("doors"):
		if is_instance_valid(door) and door.global_position.distance_to(global_position + dir * 0.75) < 1.8:
			if door.has_method("kick_open"):
				door.kick_open(dir, true)

	# Also shatter glass panels in front of melee swing
	var glass_q := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0.0, WEAPON_HEIGHT, 0.0),
		global_position + Vector3(0.0, WEAPON_HEIGHT, 0.0) + dir * hit_range,
		32
	)
	var glass_hit := space.intersect_ray(glass_q)
	if not glass_hit.is_empty():
		var gcol: Object = glass_hit["collider"]
		if gcol.has_method("shatter"):
			gcol.shatter(dir)

	if hit_any:
		AudioSynth.play_sfx("melee_hit")
		add_shake(0.22)
		if _world and _world.has_method("trigger_hitstop"):
			_world.trigger_hitstop(0.038, 0.22)

func _perform_interact() -> void:
	var downed := _find_nearest_downed(1.55)
	if downed:
		var dir := downed.global_position - global_position
		dir.y = 0.0
		dir = dir.normalized() if dir.length_squared() > 0.001 else _get_aim_dir()
		global_position = downed.global_position - dir * 0.5
		_visual_root.rotation.y = atan2(-dir.x, -dir.z)
		downed.execute(dir)
		add_shake(0.32)
		heal(1)
		if _world and _world.has_method("register_combo_kill"):
			_world.register_combo_kill()
		return

	var clue := _find_nearest_clue(1.55)
	if clue:
		var data: Dictionary = clue.collect()
		clue_inspected.emit(data)
		return

	_try_pickup_weapon()

func _try_pickup_weapon() -> void:
	var wp := _find_nearest_pickup(1.5)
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
	_refresh_weapon_mesh()
	AudioSynth.play_sfx("pickup")
	weapon_changed.emit(weapon_id, ammo)

func _throw_current_weapon() -> void:
	if weapon_id == "fists":
		return
	var dir := _get_aim_dir()
	var spawn_pos := global_position + Vector3(0.0, WEAPON_HEIGHT, 0.0) + dir * 0.65
	if _world and _world.has_method("spawn_thrown_weapon"):
		_world.spawn_thrown_weapon(weapon_id, spawn_pos, dir, ammo)
	AudioSynth.play_sfx("throw")
	weapon_id = "fists"
	ammo = -1
	_refresh_weapon_mesh()
	weapon_changed.emit(weapon_id, ammo)

func _refresh_weapon_mesh() -> void:
	if not _gun_mesh or not _gun_mat:
		return
	_gun_mesh.visible = (weapon_id != "fists")
	if not _gun_mesh.visible:
		return
	var data: Dictionary = LevelData.WEAPONS.get(weapon_id, LevelData.WEAPONS["pistol"])
	_gun_mat.albedo_color = data.get("color", Color.WHITE)
	var b := _gun_mesh.mesh as BoxMesh
	if b:
		match weapon_id:
			"shotgun":
				b.size = Vector3(0.14, 0.14, 0.92)
			"smg":
				b.size = Vector3(0.14, 0.16, 0.66)
			"mic_stand":
				b.size = Vector3(0.10, 0.10, 1.05)
			"mirror_shard":
				b.size = Vector3(0.18, 0.06, 0.45)
			_:
				b.size = Vector3(0.12, 0.14, 0.56)

func _update_highlights() -> void:
	var best_prompt := ""
	var downed := _find_nearest_downed(1.55)
	if downed:
		best_prompt = "[E / ПРОБЕЛ] ДОБИТЬ"

	var near_clue := _find_nearest_clue(1.55)
	for c in get_tree().get_nodes_in_group("clues"):
		if is_instance_valid(c):
			c.highlighted = (c == near_clue)
	if near_clue and best_prompt == "":
		best_prompt = "[E / ПРОБЕЛ] ОСМОТРЕТЬ УЛИКУ"

	var near_wp := _find_nearest_pickup(1.5)
	for w in get_tree().get_nodes_in_group("pickups"):
		if is_instance_valid(w):
			w.highlighted = (w == near_wp)
	if near_wp and best_prompt == "":
		best_prompt = "[E] ВЗЯТЬ: " + near_wp.get_display_label()

	prompt_changed.emit(best_prompt)

func _find_nearest_downed(max_dist: float) -> Node3D:
	var best: Node3D = null
	var best_d := max_dist
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.state == e.State.DOWNED:
			var d := global_position.distance_to(e.global_position)
			if d < best_d:
				best_d = d
				best = e
	return best

func _find_nearest_clue(max_dist: float) -> Node3D:
	var best: Node3D = null
	var best_d := max_dist
	for c in get_tree().get_nodes_in_group("clues"):
		if is_instance_valid(c):
			var d := global_position.distance_to(c.global_position)
			if d < best_d:
				best_d = d
				best = c
	return best

func _find_nearest_pickup(max_dist: float) -> Node3D:
	var best: Node3D = null
	var best_d := max_dist
	for w in get_tree().get_nodes_in_group("pickups"):
		if is_instance_valid(w) and not w.is_thrown:
			var d := global_position.distance_to(w.global_position)
			if d < best_d:
				best_d = d
				best = w
	return best

func _get_aim_dir() -> Vector3:
	var dir := Vector3(_current_aim_point.x - global_position.x, 0.0, _current_aim_point.z - global_position.z)
	if dir.length_squared() < 0.005:
		dir = -_visual_root.global_transform.basis.z
		dir.y = 0.0
	return dir.normalized()

func add_shake(amount: float) -> void:
	_shake_strength = maxf(_shake_strength, amount)

func get_camera_shake_offset() -> Vector3:
	if _shake_strength <= 0.001:
		return Vector3.ZERO
	return Vector3(
		randf_range(-_shake_strength, _shake_strength),
		0.0,
		randf_range(-_shake_strength, _shake_strength)
	)

func get_current_aim_offset() -> Vector3:
	if is_dead:
		return Vector3.ZERO
	var diff := _current_aim_point - global_position
	diff.y = 0.0
	return diff.limit_length(5.5) * 0.28

func heal(amount: int) -> void:
	if is_dead or amount <= 0 or hp >= MAX_HP:
		return
	hp = mini(MAX_HP, hp + amount)
	hp_changed.emit(hp, MAX_HP)

func take_damage(amount: int, hit_dir: Vector3) -> void:
	if is_dead or _invuln_timer > 0.0:
		return
	hp = maxi(0, hp - maxi(1, amount))
	hp_changed.emit(hp, MAX_HP)
	if hp <= 0:
		die(hit_dir)
		return

	_invuln_timer = INVULN_DURATION
	_hit_flash = 0.16
	var flat := Vector3(hit_dir.x, 0.0, hit_dir.z).normalized()
	velocity = flat * 5.0
	AudioSynth.play_sfx("melee_hit", 0.12, 1.0)
	add_shake(0.28)
	if _world and _world.has_method("spawn_blood"):
		_world.spawn_blood(global_position, flat, 8, 0.30)
	damaged.emit()

func die(hit_dir: Vector3) -> void:
	if is_dead:
		return
	hp = 0
	hp_changed.emit(0, MAX_HP)
	is_dead = true
	collision_layer = 0
	collision_mask = 1
	var flat := Vector3(hit_dir.x, 0.0, hit_dir.z).normalized()
	velocity = flat * 4.5
	_visual_root.rotation.x = deg_to_rad(86.0)
	_visual_root.position.y = 0.25
	AudioSynth.play_sfx("player_death")
	add_shake(0.45)
	if _world and _world.has_method("spawn_blood"):
		_world.spawn_blood(global_position, flat, 14, 0.55)
	player_died.emit()
