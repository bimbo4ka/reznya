extends Node3D

var vertical: bool = true
var length: float = 2.0
var trim_color: Color = Color("F4A6C1")
var _world: Node = null

var _pivot: Node3D
var _body: StaticBody3D
var _body_col: CollisionShape3D
var _sensor: Area3D
var _base_yaw: float = 0.0
var _target_yaw: float = 0.0
var _is_open: bool = false
var _swing_timer: float = 0.0
var _cooldown: float = 0.0

func setup(p_vertical: bool, p_length: float, p_color: Color, world_ref: Node) -> void:
	vertical = p_vertical
	length = p_length
	trim_color = p_color
	_world = world_ref
	# In 2D: vertical=true meant leaf along +Y (which maps to +Z in 3D), vertical=false meant leaf along +X.
	# Pivot local +X is the leaf axis; yaw = -PI/2 rotates +X to +Z!
	_base_yaw = -PI * 0.5 if vertical else 0.0
	_target_yaw = _base_yaw
	if _pivot:
		_pivot.rotation.y = _base_yaw

func _ready() -> void:
	add_to_group("doors")
	_base_yaw = -PI * 0.5 if vertical else 0.0
	_target_yaw = _base_yaw

	_pivot = Node3D.new()
	_pivot.rotation.y = _base_yaw
	add_child(_pivot)

	var leaf := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(length, 2.5, 0.24)
	leaf.mesh = bmesh
	leaf.position = Vector3(length * 0.5, 1.25, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("B45309").lerp(trim_color, 0.4)
	mat.roughness = 0.55
	leaf.material_override = mat
	_pivot.add_child(leaf)

	_body = StaticBody3D.new()
	_body.collision_layer = 8 # Doors
	_body.collision_mask = 0
	_body.set_meta("door_root", self)
	_pivot.add_child(_body)

	var bshape := BoxShape3D.new()
	bshape.size = Vector3(length, 2.5, 0.24)
	_body_col = CollisionShape3D.new()
	_body_col.shape = bshape
	_body_col.position = Vector3(length * 0.5, 1.25, 0.0)
	_body.add_child(_body_col)

	_sensor = Area3D.new()
	_sensor.collision_layer = 8
	_sensor.collision_mask = 2 | 4
	_pivot.add_child(_sensor)

	var sshape := BoxShape3D.new()
	sshape.size = Vector3(length + 0.2, 2.0, 0.95)
	var scol := CollisionShape3D.new()
	scol.shape = sshape
	scol.position = Vector3(length * 0.5, 1.0, 0.0)
	_sensor.add_child(scol)
	_sensor.body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown -= delta
	if _swing_timer > 0.0:
		_swing_timer -= delta
		if _swing_timer <= 0.0:
			_body_col.disabled = false
	_pivot.rotation.y = lerp_angle(_pivot.rotation.y, _target_yaw, minf(1.0, delta * 18.0))

func _on_body_entered(body: Node3D) -> void:
	if _cooldown > 0.0:
		return
	var leaf_vec := Vector3(cos(_base_yaw), 0.0, -sin(_base_yaw))
	var center := global_position + leaf_vec * (length * 0.5)
	var push_dir := (center - body.global_position)
	push_dir.y = 0.0
	if push_dir.length_squared() < 0.001:
		push_dir = Vector3.RIGHT
	push_dir = push_dir.normalized()

	if body.is_in_group("player"):
		kick_open(push_dir, true)
	elif body.is_in_group("enemies") and not _is_open:
		_open_in_direction(push_dir, false)

func kick_open(push_dir: Vector3, loud: bool = true) -> void:
	if _cooldown > 0.0 and _is_open:
		return
	_open_in_direction(push_dir, loud)

func _open_in_direction(push_dir: Vector3, loud: bool) -> void:
	var leaf_vec := Vector3(cos(_base_yaw), 0.0, -sin(_base_yaw))
	var flat_push := Vector3(push_dir.x, 0.0, push_dir.z).normalized()
	var cross_y := leaf_vec.cross(flat_push).y
	var swing_sign := 1.0 if cross_y >= 0.0 else -1.0

	if _is_open:
		_target_yaw = _base_yaw
		_is_open = false
	else:
		_target_yaw = _base_yaw + swing_sign * deg_to_rad(95.0)
		_is_open = true

	_cooldown = 0.25
	_swing_timer = 0.22
	_body_col.disabled = true

	if loud:
		AudioSynth.play_sfx("door_kick", 0.1, -2.0)
		var door_center := global_position + leaf_vec * (length * 0.5)
		if _world and _world.has_method("emit_noise"):
			_world.emit_noise(door_center, 6.0)
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(enemy) and enemy.has_method("apply_knockdown"):
				if enemy.global_position.distance_to(door_center) < length * 0.9:
					enemy.apply_knockdown(flat_push, 2.8)
