extends Node2D

var vertical := true
var length := 80.0
var trim_color := Color("F4A6C1")
var locked := false
var _world: Node
var _pivot: Node2D
var _body: StaticBody2D
var _body_col: CollisionShape2D
var _sensor: Area2D
var _sensor_col: CollisionShape2D
var _target_angle := 0.0
var _base_angle := 0.0
var _is_open := false
var _swing_timer := 0.0

func setup(p_vertical: bool, p_length: float, p_color: Color, world_ref: Node) -> void:
	vertical = p_vertical
	length = p_length
	trim_color = p_color
	_world = world_ref
	if is_node_ready():
		_fit_leaf()

func _ready() -> void:
	add_to_group("doors")
	_pivot = Node2D.new()
	add_child(_pivot)
	_pivot.draw.connect(_draw_leaf)
	_body = StaticBody2D.new()
	_body.collision_layer = 8
	_body.collision_mask = 0
	_body.set_meta("door_root", self)
	_pivot.add_child(_body)
	_body_col = CollisionShape2D.new()
	_body_col.shape = RectangleShape2D.new()
	_body.add_child(_body_col)
	_sensor = Area2D.new()
	_sensor.collision_layer = 0
	_sensor.collision_mask = 2 | 4
	_pivot.add_child(_sensor)
	_sensor_col = CollisionShape2D.new()
	_sensor_col.shape = RectangleShape2D.new()
	_sensor.add_child(_sensor_col)
	_sensor.body_entered.connect(_on_body_entered)
	_fit_leaf()

func _fit_leaf() -> void:
	_base_angle = PI*0.5 if vertical else 0.0
	_target_angle = _base_angle
	_pivot.rotation = _base_angle
	_body_col.shape.size = Vector2(length,12)
	_sensor_col.shape.size = Vector2(length+3,32)
	_body_col.position = Vector2(length*0.5,0)
	_sensor_col.position = _body_col.position
	_pivot.queue_redraw()

func get_center_global() -> Vector2:
	return _pivot.to_global(Vector2(length*0.5,0))

func get_frame_center() -> Vector2:
	return to_global(Vector2.from_angle(_base_angle)*length*0.5)

func _physics_process(delta: float) -> void:
	if _swing_timer<=0.0:
		return
	_swing_timer = maxf(0.0,_swing_timer-delta)
	_pivot.rotation = lerp_angle(_pivot.rotation,_target_angle,1.0-exp(-delta*25.0))
	if _swing_timer==0.0:
		_pivot.rotation = _target_angle
		set_physics_process(false)

func _on_body_entered(body: Node2D) -> void:
	if _is_open or locked:
		return
	var dir := body.global_position.direction_to(get_center_global())
	if body.is_in_group("player"):
		kick_open(dir,true)
	elif body.is_in_group("enemies") and body.enemy_type!="dog" and not body.sleeping and body.state not in [body.State.DEAD,body.State.DOWNED]:
		kick_open(dir,false)

func unlock() -> void:
	if not locked:
		return
	locked = false
	_pivot.queue_redraw()
	AudioSynth.play_sfx("empty",0.0,1.0)
	kick_open(Vector2.RIGHT if vertical else Vector2.DOWN,false)

func kick_open(push_dir: Vector2, is_player_kick: bool=true) -> void:
	if locked or _is_open:
		return
	var center := get_center_global()
	var leaf := Vector2.from_angle(_base_angle)
	var swing := 1.0 if leaf.cross(push_dir)>=0 else -1.0
	_is_open = true
	z_index = 2 # The open leaf no longer blocks the player.
	_target_angle = _base_angle+swing*PI*0.5
	_swing_timer = 0.18
	_body.set_deferred("collision_layer",0)
	_body_col.set_deferred("disabled",true)
	_sensor.set_deferred("monitoring",false)
	AudioSynth.play_sfx("door_kick",0.09,-2.0 if is_player_kick else -12.0)
	if not is_player_kick:
		return
	if _world:
		if _world.has_method("begin_combat"):
			_world.begin_combat()
		_world.emit_noise(center,240.0)
		_world.trigger_hitstop(0.025,4.0)
		_world.breach_near_door.call_deferred(center,push_dir,length*0.95)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy.has_method("apply_knockdown") or enemy.global_position.distance_to(center)>length*0.95:
			continue
		# A solid wall around the corner still blocks the impact.
		var query := PhysicsRayQueryParameters2D.create(center,enemy.global_position,1|32|64)
		if get_world_2d().direct_space_state.intersect_ray(query).is_empty():
			enemy.apply_knockdown(push_dir.normalized(),2.8)

func _draw_leaf() -> void:
	var tint := Color("FF365B") if locked else trim_color
	_pivot.draw_rect(Rect2(-2,-8,length+4,20),Color("0C071C"))
	_pivot.draw_rect(Rect2(0,-6,length,12),tint.darkened(0.60))
	_pivot.draw_rect(Rect2(2,-5,length-4,3),tint)
	_pivot.draw_rect(Rect2(2,3,length-4,2),tint.darkened(0.35))
	_pivot.draw_rect(Rect2(0,-7,8,15),Color("756679"))
	_pivot.draw_rect(Rect2(length-11,-6,5,12),Color("FFE7AF"))
	if locked:
		for x in range(17,int(length)-17,11):
			_pivot.draw_line(Vector2(x,-4),Vector2(x+5,4),tint,4.0)
