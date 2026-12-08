extends Node2D

var vertical: bool = true
var length: float = 80.0
var trim_color: Color = Color("F4A6C1")
var _world: Node = null

var _pivot: Node2D
var _body: StaticBody2D
var _body_col: CollisionShape2D
var _sensor: Area2D
var _target_angle: float = 0.0
var _base_angle: float = 0.0
var _is_open: bool = false
var _swing_timer: float = 0.0
var _cooldown: float = 0.0

func setup(p_vertical: bool, p_length: float, p_color: Color, world_ref: Node) -> void:
	vertical = p_vertical
	length = p_length
	trim_color = p_color
	_world = world_ref
	_base_angle = PI * 0.5 if vertical else 0.0
	if _pivot:
		_pivot.rotation = _base_angle
		_target_angle = _base_angle
	queue_redraw()

func _ready() -> void:
	_base_angle = PI * 0.5 if vertical else 0.0
	_target_angle = _base_angle

	_pivot = Node2D.new()
	_pivot.rotation = _base_angle
	add_child(_pivot)

	# Visual leaf
	var visual := Node2D.new()
	visual.name = "LeafVisual"
	_pivot.add_child(visual)
	var poly := Polygon2D.new()
	poly.polygon = PackedVector2Array([
		Vector2(0, -6),
		Vector2(length, -6),
		Vector2(length, 6),
		Vector2(0, 6)
	])
	poly.color = Color("B45309").lerp(trim_color, 0.35)
	_pivot.add_child(poly)

	var stripe := Polygon2D.new()
	stripe.polygon = PackedVector2Array([
		Vector2(4, -2),
		Vector2(length - 4, -2),
		Vector2(length - 4, 2),
		Vector2(4, 2)
	])
	stripe.color = trim_color
	_pivot.add_child(stripe)

	# Door physical collider (Layer 4 = bit 8)
	_body = StaticBody2D.new()
	_body.collision_layer = 8
	_body.collision_mask = 0
	_body.set_meta("door_root", self)
	_pivot.add_child(_body)

	var rect_shape := RectangleShape2D.new()
	rect_shape.size = Vector2(length, 12.0)
	_body_col = CollisionShape2D.new()
	_body_col.shape = rect_shape
	_body_col.position = Vector2(length * 0.5, 0.0)
	_body.add_child(_body_col)

	# Sensor Area2D along the door so approaching player/enemies push it open
	_sensor = Area2D.new()
	_sensor.collision_layer = 8
	_sensor.collision_mask = 2 | 4 # Player + Enemies
	_pivot.add_child(_sensor)

	var sensor_shape := RectangleShape2D.new()
	sensor_shape.size = Vector2(length + 8.0, 34.0)
	var sensor_col := CollisionShape2D.new()
	sensor_col.shape = sensor_shape
	sensor_col.position = Vector2(length * 0.5, 0.0)
	_sensor.add_child(sensor_col)
	_sensor.body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown -= delta
	if _swing_timer > 0.0:
		_swing_timer -= delta
		if _swing_timer <= 0.0:
			_body_col.disabled = false
	_pivot.rotation = lerp_angle(_pivot.rotation, _target_angle, minf(1.0, delta * 18.0))

func _on_body_entered(body: Node2D) -> void:
	if _cooldown > 0.0:
		return
	var push_dir := (body.global_position - global_position).normalized()
	if body.is_in_group("player"):
		kick_open((_pivot.global_position + Vector2.from_angle(_base_angle) * (length * 0.5) - body.global_position).normalized(), true)
	elif body.is_in_group("enemies") and not _is_open:
		# Enemies calmly open doors when passing through
		var dir := (_pivot.global_position + Vector2.from_angle(_base_angle) * (length * 0.5) - body.global_position).normalized()
		if dir.length_squared() < 0.01:
			dir = push_dir
		_open_in_direction(dir, false)

func kick_open(push_dir: Vector2, is_player_kick: bool = true) -> void:
	if _cooldown > 0.0 and _is_open:
		return
	_open_in_direction(push_dir, is_player_kick)

func _open_in_direction(push_dir: Vector2, loud: bool) -> void:
	var leaf_vec := Vector2.from_angle(_base_angle)
	var cross := leaf_vec.cross(push_dir)
	var swing_sign := 1.0 if cross >= 0.0 else -1.0
	if _is_open:
		# Toggle closed or swing further
		_target_angle = _base_angle
		_is_open = false
	else:
		_target_angle = _base_angle + swing_sign * deg_to_rad(95.0)
		_is_open = true

	_cooldown = 0.25
	_swing_timer = 0.22
	_body_col.disabled = true

	if loud:
		AudioSynth.play_sfx("door_kick", 0.1, -2.0)
		if _world and _world.has_method("emit_noise"):
			_world.emit_noise(global_position + leaf_vec * (length * 0.5), 240.0)
		# Knock down any enemy standing right behind the swinging door
		var door_center := global_position + leaf_vec * (length * 0.5)
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(enemy) and enemy.has_method("apply_knockdown"):
				if enemy.global_position.distance_to(door_center) < length * 0.9:
					enemy.apply_knockdown(push_dir, 2.8)
