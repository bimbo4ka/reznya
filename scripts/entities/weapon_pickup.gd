extends Area2D

var weapon_id: String = "pistol"
var ammo: int = -1
var is_thrown: bool = false
var throw_velocity: Vector2 = Vector2.ZERO
var thrown_by_player: bool = true
var highlighted: bool = false

var _pulse: float = 0.0
var _world: Node = null

func setup(p_weapon_id: String, p_ammo: int = -99, world_ref: Node = null) -> void:
	weapon_id = p_weapon_id
	_world = world_ref
	var data: Dictionary = LevelData.WEAPONS.get(weapon_id, LevelData.WEAPONS["pistol"])
	if p_ammo != -99:
		ammo = p_ammo
	else:
		ammo = data.get("ammo", -1)
	queue_redraw()

func launch(dir: Vector2, speed: float = 880.0, by_player: bool = true) -> void:
	is_thrown = true
	thrown_by_player = by_player
	throw_velocity = dir.normalized() * speed
	monitoring = false

func _ready() -> void:
	collision_layer = 16 # Layer 5: Pickups
	collision_mask = 0
	var shape := CircleShape2D.new()
	shape.radius = 20.0
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)
	if ammo == -1 and LevelData.WEAPONS.has(weapon_id):
		ammo = LevelData.WEAPONS[weapon_id].get("ammo", -1)

func _physics_process(delta: float) -> void:
	_pulse += delta * 4.5
	if not is_thrown:
		queue_redraw()
		return

	rotation += delta * 18.0
	var space := get_world_2d().direct_space_state
	var from_pos := global_position
	var to_pos := from_pos + throw_velocity * delta

	# Raycast against walls (1), enemies (4) or player (2), doors (8)
	var mask := 1 | 8 | (4 if thrown_by_player else 2)
	var query := PhysicsRayQueryParameters2D.create(from_pos, to_pos, mask)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		var collider: Object = hit["collider"]
		global_position = hit["position"] - throw_velocity.normalized() * 6.0
		if collider.has_method("kick_open"):
			collider.kick_open(throw_velocity.normalized())
			throw_velocity *= 0.45
			_stop_throw()
			return
		elif collider.has_method("apply_knockdown") and thrown_by_player:
			if weapon_id == "mirror_shard":
				collider.take_hit(2, throw_velocity.normalized(), true, "thrown")
			else:
				collider.apply_knockdown(throw_velocity.normalized(), 3.2)
			AudioSynth.play_sfx("melee_hit")
			if _world and _world.has_method("emit_noise"):
				_world.emit_noise(global_position, 220.0)
			_stop_throw()
			return
		else:
			AudioSynth.play_sfx("door_kick", 0.15, -4.0)
			if _world and _world.has_method("emit_noise"):
				_world.emit_noise(global_position, 180.0)
			_stop_throw()
			return

	global_position = to_pos
	throw_velocity = throw_velocity.move_toward(Vector2.ZERO, 1500.0 * delta)
	if throw_velocity.length() < 90.0:
		_stop_throw()

func _stop_throw() -> void:
	is_thrown = false
	throw_velocity = Vector2.ZERO
	monitoring = true
	queue_redraw()

func get_display_label() -> String:
	var data: Dictionary = LevelData.WEAPONS.get(weapon_id, {})
	var base: String = data.get("name", weapon_id)
	if data.get("type", "melee") == "gun":
		return "%s (%d)" % [base, ammo]
	return base

func _draw() -> void:
	var data: Dictionary = LevelData.WEAPONS.get(weapon_id, LevelData.WEAPONS["pistol"])
	var col: Color = data.get("color", Color.WHITE)
	var glow_alpha := 0.28 + 0.16 * sin(_pulse)
	if highlighted:
		draw_circle(Vector2.ZERO, 20.0, Color(1.0, 1.0, 1.0, 0.25))
		draw_arc(Vector2.ZERO, 20.0, 0.0, TAU, 24, Color("7CE8D5"), 2.0)
	else:
		draw_circle(Vector2.ZERO, 14.0, Color(col.r, col.g, col.b, glow_alpha * 0.6))

	match weapon_id:
		"mic_stand":
			draw_line(Vector2(-14, 0), Vector2(12, 0), col, 3.5, true)
			draw_circle(Vector2(13, 0), 3.5, Color("F4A6C1"))
		"mirror_shard":
			var pts := PackedVector2Array([Vector2(-10, -4), Vector2(13, 0), Vector2(-6, 6)])
			draw_colored_polygon(pts, col)
		"bottle":
			draw_rect(Rect2(-10, -4, 13, 8), col)
			draw_rect(Rect2(3, -2, 7, 4), Color("F4A6C1"))
		"pistol":
			draw_rect(Rect2(-8, -3, 16, 5), col)
			draw_rect(Rect2(-8, 1, 5, 7), Color("475569"))
		"shotgun":
			draw_rect(Rect2(-15, -3, 28, 5), Color("78350F"))
			draw_rect(Rect2(-4, -3, 18, 4), col)
		"smg":
			draw_rect(Rect2(-11, -3, 22, 6), col)
			draw_rect(Rect2(-2, 3, 4, 8), Color("1E293B"))
