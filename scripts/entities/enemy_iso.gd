extends CharacterBody3D

signal died(enemy: Node3D)

enum State { PATROL, INVESTIGATE, ATTACK, SEARCH, DOWNED, DEAD }

const SCALE_2D_TO_3D := 0.025
const WEAPON_HEIGHT := 1.05

var enemy_type: String = "bouncer"
var weapon_id: String = "mic_stand"
var patrol_points: Array[Vector3] = []
var state: State = State.PATROL

var _stats: Dictionary = {}
var _hp: int = 1
var _patrol_idx: int = 0
var _target_pos: Vector3 = Vector3.ZERO
var _state_timer: float = 0.0
var _reaction_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _downed_timer: float = 0.0
var _hit_flash: float = 0.0
var _ai_boot_delay: float = 0.18
var _alert_icon: String = ""
var _alert_timer: float = 0.0

var _world: Node = null
var _player: Node3D = null
var _nav_agent: NavigationAgent3D

var _visual_root: Node3D
var _body_mesh: MeshInstance3D
var _body_mat: StandardMaterial3D
var _visor_mat: StandardMaterial3D
var _shoulders: MeshInstance3D
var _gun_mesh: MeshInstance3D
var _gun_mat: StandardMaterial3D
var _armor_ring: MeshInstance3D
var _downed_ring: MeshInstance3D
var _alert_badge: MeshInstance3D
var _alert_mat: StandardMaterial3D
var _telegraph_laser: MeshInstance3D
var _swing_mesh: MeshInstance3D
var _melee_windup: float = 0.0
var _swing_visual: float = 0.0

func setup(p_type: String, p_weapon: String, p_patrol: Array, world_ref: Node, player_ref: Node3D) -> void:
	enemy_type = p_type
	weapon_id = p_weapon
	patrol_points.clear()
	for pt in p_patrol:
		if pt is Vector3:
			patrol_points.append(pt)
		elif pt is Vector2:
			patrol_points.append(Vector3(pt.x * SCALE_2D_TO_3D, 0.0, pt.y * SCALE_2D_TO_3D))
	_world = world_ref
	_player = player_ref
	_stats = LevelData.ENEMY_TYPES.get(enemy_type, LevelData.ENEMY_TYPES["bouncer"])
	_hp = int(_stats.get("hp", 1))
	if patrol_points.is_empty():
		patrol_points.append(global_position)
	_target_pos = patrol_points[0]
	_apply_visual_style()

func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1 | 4 | 8 | 32

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.75
	col.shape = cap
	col.position = Vector3(0.0, 0.875, 0.0)
	add_child(col)

	_nav_agent = NavigationAgent3D.new()
	_nav_agent.path_desired_distance = 0.45
	_nav_agent.target_desired_distance = 0.55
	_nav_agent.path_max_distance = 1.5
	add_child(_nav_agent)

	_visual_root = Node3D.new()
	add_child(_visual_root)

	_body_mesh = MeshInstance3D.new()
	var bcap := CapsuleMesh.new()
	bcap.radius = 0.35
	bcap.height = 1.65
	_body_mesh.mesh = bcap
	_body_mesh.position = Vector3(0.0, 0.875, 0.0)
	_body_mat = StandardMaterial3D.new()
	_body_mat.roughness = 0.5
	_body_mesh.material_override = _body_mat
	_visual_root.add_child(_body_mesh)

	_shoulders = MeshInstance3D.new()
	var shbox := BoxMesh.new()
	shbox.size = Vector3(0.92, 0.24, 0.40)
	_shoulders.mesh = shbox
	_shoulders.position = Vector3(0.0, 1.18, 0.0)
	_shoulders.material_override = _body_mat
	_visual_root.add_child(_shoulders)

	var visor := MeshInstance3D.new()
	var vbox := BoxMesh.new()
	vbox.size = Vector3(0.46, 0.20, 0.24)
	visor.mesh = vbox
	visor.position = Vector3(0.0, 1.40, -0.24)
	_visor_mat = StandardMaterial3D.new()
	_visor_mat.albedo_color = Color("F8FAFC")
	_visor_mat.emission_enabled = true
	_visor_mat.emission_energy_multiplier = 0.8
	visor.material_override = _visor_mat
	_visual_root.add_child(visor)

	_gun_mesh = MeshInstance3D.new()
	var gbox := BoxMesh.new()
	gbox.size = Vector3(0.14, 0.16, 0.65)
	_gun_mesh.mesh = gbox
	_gun_mesh.position = Vector3(0.36, WEAPON_HEIGHT, -0.34)
	_gun_mat = StandardMaterial3D.new()
	_gun_mat.albedo_color = Color("94A3B8")
	_gun_mat.metallic = 0.5
	_gun_mat.roughness = 0.35
	_gun_mesh.material_override = _gun_mat
	_visual_root.add_child(_gun_mesh)

	_swing_mesh = MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Vector3(1.35, 0.06, 0.45)
	_swing_mesh.mesh = sbox
	_swing_mesh.position = Vector3(0.0, WEAPON_HEIGHT, -0.92)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.94, 0.27, 0.27, 0.85)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_swing_mesh.material_override = smat
	_swing_mesh.visible = false
	_visual_root.add_child(_swing_mesh)

	_armor_ring = MeshInstance3D.new()
	var ator := TorusMesh.new()
	ator.inner_radius = 0.36
	ator.outer_radius = 0.44
	_armor_ring.mesh = ator
	_armor_ring.position = Vector3(0.0, 1.05, 0.0)
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color("F59E0B")
	amat.emission_enabled = true
	amat.emission = Color("F59E0B")
	amat.emission_energy_multiplier = 0.9
	_armor_ring.material_override = amat
	_visual_root.add_child(_armor_ring)

	_downed_ring = MeshInstance3D.new()
	var dtor := TorusMesh.new()
	dtor.inner_radius = 0.45
	dtor.outer_radius = 0.55
	_downed_ring.mesh = dtor
	_downed_ring.position = Vector3(0.0, 0.05, 0.0)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color("FBBF24")
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_downed_ring.material_override = dmat
	_downed_ring.visible = false
	add_child(_downed_ring)

	_alert_badge = MeshInstance3D.new()
	var asph := SphereMesh.new()
	asph.radius = 0.16
	asph.height = 0.32
	_alert_badge.mesh = asph
	_alert_badge.position = Vector3(0.0, 2.05, 0.0)
	_alert_mat = StandardMaterial3D.new()
	_alert_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_alert_badge.material_override = _alert_mat
	_alert_badge.visible = false
	add_child(_alert_badge)

	_telegraph_laser = MeshInstance3D.new()
	var lbox := BoxMesh.new()
	lbox.size = Vector3(0.03, 0.03, 5.5)
	_telegraph_laser.mesh = lbox
	_telegraph_laser.position = Vector3(0.35, WEAPON_HEIGHT, -3.1)
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.94, 0.27, 0.27, 0.72)
	lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_telegraph_laser.material_override = lmat
	_telegraph_laser.visible = false
	_visual_root.add_child(_telegraph_laser)

	if _stats.is_empty():
		_stats = LevelData.ENEMY_TYPES.get(enemy_type, LevelData.ENEMY_TYPES["bouncer"])
		_hp = int(_stats.get("hp", 1))
	if patrol_points.is_empty():
		patrol_points.append(global_position)
	_apply_visual_style()

func _apply_visual_style() -> void:
	if not _body_mat:
		return
	var body_col: Color = _stats.get("body_color", Color("334155"))
	var acc_col: Color = _stats.get("accent_color", Color("F4A6C1"))
	_body_mat.albedo_color = body_col
	if _visor_mat:
		_visor_mat.albedo_color = acc_col
		_visor_mat.emission = acc_col
	if _body_mesh:
		var bcap := _body_mesh.mesh as CapsuleMesh
		if bcap:
			bcap.radius = 0.43 if enemy_type == "heavy" else (0.31 if enemy_type == "hunter" else 0.35)
	if _shoulders:
		_shoulders.visible = (enemy_type == "heavy" or enemy_type == "bouncer")
		_shoulders.scale = Vector3(1.18, 1.15, 1.15) if enemy_type == "heavy" else Vector3(0.95, 0.9, 0.9)
	if _gun_mesh and _gun_mat:
		var w_data: Dictionary = LevelData.WEAPONS.get(weapon_id, {})
		var w_col: Color = w_data.get("color", acc_col)
		_gun_mat.albedo_color = w_col
		var gb := _gun_mesh.mesh as BoxMesh
		if gb:
			match weapon_id:
				"shotgun":
					gb.size = Vector3(0.16, 0.16, 0.95)
				"smg":
					gb.size = Vector3(0.14, 0.18, 0.68)
				"mic_stand":
					gb.size = Vector3(0.10, 0.10, 1.05)
				"mirror_shard":
					gb.size = Vector3(0.18, 0.06, 0.48)
				_:
					gb.size = Vector3(0.12, 0.14, 0.56)
	if _armor_ring:
		_armor_ring.visible = (enemy_type == "heavy" and _hp > 1 and state != State.DEAD)

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return

	if _hit_flash > 0.0:
		_hit_flash -= delta
		if _hit_flash <= 0.0 and _body_mat:
			_body_mat.albedo_color = _stats.get("body_color", Color("334155"))
	if _alert_timer > 0.0:
		_alert_timer -= delta
		if _alert_timer <= 0.0:
			_alert_badge.visible = false
	if _attack_cooldown > 0.0:
		_attack_cooldown -= delta
	if _swing_visual > 0.0:
		_swing_visual -= delta
	if _swing_mesh:
		_swing_mesh.visible = (_swing_visual > 0.0 and state != State.DEAD)

	# Visual lean for hunter sprint or melee windup
	if state != State.DEAD and state != State.DOWNED:
		if _melee_windup > 0.0:
			_visual_root.rotation.x = deg_to_rad(14.0)
		elif state == State.ATTACK and enemy_type == "hunter":
			_visual_root.rotation.x = deg_to_rad(-10.0)
		else:
			_visual_root.rotation.x = 0.0

	if _ai_boot_delay > 0.0:
		_ai_boot_delay -= delta
		return

	if state == State.DOWNED:
		_downed_timer -= delta
		velocity = velocity.move_toward(Vector3.ZERO, 20.0 * delta)
		move_and_slide()
		if _downed_timer <= 0.0:
			state = State.SEARCH
			_state_timer = 3.0
			_visual_root.rotation.z = 0.0
			_visual_root.position.y = 0.0
			_downed_ring.visible = false
			_show_alert("?", 1.0)
		return

	var sees_player := _can_see_player()
	if sees_player and is_instance_valid(_player) and not _player.is_dead:
		if state != State.ATTACK:
			state = State.ATTACK
			_reaction_timer = float(_stats.get("reaction_time", 0.34))
			_show_alert("!", 0.9)
			AudioSynth.play_sfx("alert", 0.06, -6.0)
		_target_pos = _player.global_position
	elif state == State.ATTACK:
		state = State.SEARCH
		_state_timer = 4.0
		_telegraph_laser.visible = false
		_show_alert("?", 1.0)
		_nav_agent.target_position = _target_pos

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

	_telegraph_laser.visible = (state == State.ATTACK and _reaction_timer > 0.0)

func _show_alert(icon: String, dur: float) -> void:
	_alert_icon = icon
	_alert_timer = dur
	_alert_badge.visible = true
	_alert_mat.albedo_color = Color("EF4444") if icon == "!" else Color("FBBF24")

func _face_dir(dir: Vector3, delta: float, rate: float = 12.0) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 0.0005:
		return
	var target_yaw := atan2(-flat.x, -flat.z)
	_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_yaw, minf(1.0, delta * rate))

func _process_patrol(delta: float) -> void:
	if patrol_points.size() <= 1:
		velocity = Vector3.ZERO
		_visual_root.rotation.y = wrapf(_visual_root.rotation.y + delta * 0.45, -PI, PI)
		return
	var wp := patrol_points[_patrol_idx]
	if global_position.distance_to(wp) < 0.6:
		_patrol_idx = (_patrol_idx + 1) % patrol_points.size()
		wp = patrol_points[_patrol_idx]
		_nav_agent.target_position = wp
	elif _nav_agent.target_position.distance_to(wp) > 0.25:
		_nav_agent.target_position = wp

	_move_along_nav(float(_stats.get("patrol_speed", 85.0)) * SCALE_2D_TO_3D, delta)

func _process_investigate(delta: float) -> void:
	_state_timer -= delta
	if global_position.distance_to(_target_pos) > 0.7 and not _nav_agent.is_navigation_finished():
		_move_along_nav(float(_stats.get("speed", 160.0)) * SCALE_2D_TO_3D * 0.78, delta)
	else:
		velocity = Vector3.ZERO
		_visual_root.rotation.y += delta * 2.2
	if _state_timer <= 0.0:
		state = State.PATROL

func _process_search(delta: float) -> void:
	_state_timer -= delta
	if global_position.distance_to(_target_pos) > 0.65 and not _nav_agent.is_navigation_finished():
		_move_along_nav(float(_stats.get("speed", 160.0)) * SCALE_2D_TO_3D * 0.9, delta)
	else:
		velocity = Vector3.ZERO
		_visual_root.rotation.y += delta * 2.8
	if _state_timer <= 0.0:
		state = State.PATROL

func _process_attack(delta: float) -> void:
	if not is_instance_valid(_player) or _player.is_dead:
		state = State.PATROL
		return

	var to_player := _player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	_face_dir(to_player, delta, 16.0)

	if _reaction_timer > 0.0:
		_reaction_timer -= delta
		velocity = velocity.move_toward(Vector3.ZERO, 24.0 * delta)
		move_and_slide()
		return

	var w_data: Dictionary = LevelData.WEAPONS.get(weapon_id, LevelData.WEAPONS["mic_stand"])
	var is_gun: bool = str(w_data.get("type", "melee")) == "gun"

	if is_gun:
		var ideal_dist := 5.8
		if dist > ideal_dist:
			_nav_agent.target_position = _player.global_position
			_move_along_nav(float(_stats.get("speed", 160.0)) * SCALE_2D_TO_3D * 0.75, delta, false)
		else:
			velocity = velocity.move_toward(Vector3.ZERO, 24.0 * delta)
			move_and_slide()
		if _attack_cooldown <= 0.0:
			_fire_gun(w_data, to_player.normalized())
	else:
		var melee_range := float(w_data.get("range", 52.0)) * SCALE_2D_TO_3D
		if _melee_windup > 0.0:
			_melee_windup -= delta
			velocity = Vector3.ZERO
			if _melee_windup <= 0.0:
				_swing_melee(w_data)
		elif dist > melee_range * 0.9:
			_nav_agent.target_position = _player.global_position
			_move_along_nav(float(_stats.get("speed", 180.0)) * SCALE_2D_TO_3D, delta, false)
		else:
			velocity = Vector3.ZERO
			if _attack_cooldown <= 0.0:
				_melee_windup = 0.16
				_show_alert("!", 0.35)

func _move_along_nav(spd: float, delta: float, turn_to_vel: bool = true) -> void:
	if _nav_agent.is_navigation_finished():
		velocity = velocity.move_toward(Vector3.ZERO, 24.0 * delta)
		move_and_slide()
		return
	var next_pt := _nav_agent.get_next_path_position()
	var dir := next_pt - global_position
	dir.y = 0.0
	if dir.length_squared() > 0.001:
		dir = dir.normalized()
		velocity.x = dir.x * spd
		velocity.z = dir.z * spd
		if turn_to_vel:
			_face_dir(dir, delta, 10.0)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	velocity.y = 0.0
	move_and_slide()

func _fire_gun(w_data: Dictionary, dir: Vector3) -> void:
	_attack_cooldown = float(w_data.get("cooldown", 0.35)) * 1.45
	if _world and _world.has_method("fire_gun_ray"):
		var muzzle := global_position + Vector3(0.0, WEAPON_HEIGHT, 0.0) + dir * 0.55
		_world.fire_gun_ray(muzzle, dir, w_data, false)
	if _world and _world.has_method("emit_noise"):
		_world.emit_noise(global_position, float(w_data.get("noise", 600.0)) * SCALE_2D_TO_3D)

func _swing_melee(w_data: Dictionary) -> void:
	_attack_cooldown = float(w_data.get("cooldown", 0.35)) * 1.4
	_swing_visual = 0.14
	AudioSynth.play_sfx("melee_swing", 0.1, -3.0)
	if is_instance_valid(_player) and not _player.is_dead:
		var melee_range := float(w_data.get("range", 56.0)) * SCALE_2D_TO_3D + 0.40
		var dist := global_position.distance_to(_player.global_position)
		if dist <= melee_range and _has_line_of_sight_to(_player.global_position):
			var hit_dir := (_player.global_position - global_position)
			hit_dir.y = 0.0
			hit_dir = hit_dir.normalized()
			var dmg := 2 if weapon_id == "mirror_shard" else 1
			if _player.has_method("take_damage"):
				_player.take_damage(dmg, hit_dir)
			elif _player.has_method("die"):
				_player.die(hit_dir)

func _can_see_player() -> bool:
	if not is_instance_valid(_player) or _player.is_dead:
		return false
	var to_p := _player.global_position - global_position
	to_p.y = 0.0
	var dist := to_p.length()
	var sight_range := float(_stats.get("sight_range", 440.0)) * SCALE_2D_TO_3D
	if dist > sight_range:
		return false
	if dist > 1.25:
		var half_fov := deg_to_rad(float(_stats.get("sight_fov", 120.0)) * 0.5)
		var forward := -_visual_root.global_transform.basis.z
		forward.y = 0.0
		if forward.length_squared() > 0.001:
			var ang := forward.normalized().angle_to(to_p.normalized())
			if ang > half_fov:
				return false
	return _has_line_of_sight_to(_player.global_position)

func _has_line_of_sight_to(pos: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var p1 := global_position + Vector3(0.0, WEAPON_HEIGHT, 0.0)
	var p2 := Vector3(pos.x, WEAPON_HEIGHT, pos.z)
	var q := PhysicsRayQueryParameters3D.create(p1, p2, 1 | 8)
	return space.intersect_ray(q).is_empty()

func _check_for_bodies() -> void:
	for other in get_tree().get_nodes_in_group("enemies"):
		if other == self or not is_instance_valid(other):
			continue
		if other.state == State.DEAD or other.state == State.DOWNED:
			if global_position.distance_to(other.global_position) < 6.0 and _has_line_of_sight_to(other.global_position):
				hear_noise(other.global_position, 7.5)
				return

func hear_noise(noise_pos: Vector3, radius: float) -> void:
	if state == State.DEAD or state == State.DOWNED or state == State.ATTACK:
		return
	if global_position.distance_to(noise_pos) <= radius:
		state = State.INVESTIGATE
		_target_pos = Vector3(noise_pos.x, 0.0, noise_pos.z)
		_state_timer = 4.0
		_show_alert("?", 0.8)
		if _nav_agent:
			_nav_agent.target_position = _target_pos

func apply_knockdown(dir: Vector3, duration: float = 3.2) -> void:
	if state == State.DEAD:
		return
	state = State.DOWNED
	_downed_timer = duration
	_telegraph_laser.visible = false
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	velocity = flat * 6.0
	_visual_root.rotation.z = deg_to_rad(82.0)
	_visual_root.position.y = 0.35
	_downed_ring.visible = true
	_show_alert("!", 0.5)
	if _world and _world.has_method("spawn_blood"):
		_world.spawn_blood(global_position, flat, 6, 0.35)

func take_hit(damage: int, dir: Vector3, lethal_melee: bool = false, _source: String = "gun") -> bool:
	if state == State.DEAD:
		return false
	if state == State.DOWNED:
		_die(dir)
		return true
	if damage <= 0:
		apply_knockdown(dir, 3.4)
		return false

	_hp -= damage
	_hit_flash = 0.14
	if _body_mat:
		_body_mat.albedo_color = Color.WHITE
	if _armor_ring:
		_armor_ring.visible = (enemy_type == "heavy" and _hp > 1)

	if _hp <= 0:
		_die(dir)
		return true

	AudioSynth.play_sfx("door_kick", 0.15, -2.0)
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	velocity = flat * 3.5
	_face_dir(-flat, 1.0, 60.0)
	if state != State.ATTACK:
		state = State.INVESTIGATE
		_target_pos = global_position - flat * 5.0
		_state_timer = 4.0
		_show_alert("!", 0.8)
	if lethal_melee:
		apply_knockdown(flat, 2.2)
	return false

func execute(dir: Vector3) -> void:
	if state == State.DEAD:
		return
	AudioSynth.play_sfx("execute")
	if _world and _world.has_method("trigger_hitstop"):
		_world.trigger_hitstop(0.055, 0.25)
	_die(dir, 14, 0.55)

func _die(dir: Vector3, _blood_count: int = 10, pool_r: float = 0.45) -> void:
	state = State.DEAD
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	_telegraph_laser.visible = false
	_downed_ring.visible = false
	_alert_badge.visible = false
	if _armor_ring:
		_armor_ring.visible = false

	_visual_root.rotation.x = deg_to_rad(86.0)
	_visual_root.rotation.z = 0.0
	_visual_root.position.y = 0.25
	if _body_mat:
		var base_col: Color = _stats.get("body_color", Color("334155"))
		_body_mat.albedo_color = base_col.darkened(0.45)

	if _world and _world.has_method("spawn_blood"):
		_world.spawn_blood(global_position, dir, 10, pool_r)
	if _world and _world.has_method("drop_weapon_from_enemy") and weapon_id != "" and weapon_id != "fists":
		var flat := Vector3(dir.x, 0.0, dir.z).normalized()
		_world.drop_weapon_from_enemy(weapon_id, global_position + flat * 0.4)

	died.emit(self)
