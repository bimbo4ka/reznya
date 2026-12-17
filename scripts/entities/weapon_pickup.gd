extends Area2D

const ClueNote := preload("res://scripts/entities/clue_note.gd")
var weapon_id: String = "pistol"
var ammo: int = -1
var is_thrown: bool = false
var throw_velocity: Vector2 = Vector2.ZERO
var thrown_by_player: bool = true
var highlighted: bool = false

var _sweep := PhysicsShapeQueryParameters2D.new()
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
	add_to_group("pickups")
	collision_layer = 16 # Layer 5: Pickups
	collision_mask = 0
	var shape := CircleShape2D.new()
	shape.radius = 20.0
	var disk := CircleShape2D.new()
	disk.radius = 17.0
	_sweep.shape = disk
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)
	if ammo == -1 and LevelData.WEAPONS.has(weapon_id):
		ammo = LevelData.WEAPONS[weapon_id].get("ammo", -1)

func _physics_process(delta: float) -> void:
	_pulse += delta*4.5
	queue_redraw()
	if weapon_id in ["tape","console","terminal"]:
		var hero = _world._player
		if not hero.is_dead and position.distance_squared_to(hero.position)<=36*36 and _world._ray(position,hero.position,1|8|32|64).is_empty():
			_world.use_objective(self)
		return
	if not is_thrown:
		return
	rotation += delta*18
	var space := get_world_2d().direct_space_state
	var mask := 1 | 8 | 32 | 64 | ((4|ClueNote.LOCK_LAYER) if thrown_by_player else 2)
	var dir := throw_velocity.normalized()
	var left := throw_velocity.length()*delta
	var excluded: Array[RID] = []
	# Consume only the unspent part of this tick on the far side of a pane.
	while left>0.01:
		var to := global_position+dir*left
		_sweep.transform = Transform2D(0,global_position)
		_sweep.collision_mask = mask
		_sweep.collide_with_areas = thrown_by_player
		_sweep.exclude = excluded
		_sweep.motion = Vector2.ZERO
		var hits := space.intersect_shape(_sweep,1)
		var travel := 0.0
		if hits.is_empty():
			_sweep.motion = dir*left
			var fraction := space.cast_motion(_sweep)
			if fraction[0]>=1:
				global_position = to
				break
			travel = left*fraction[0]
			_sweep.motion = Vector2.ZERO
			_sweep.transform = Transform2D(0,global_position+dir*(left*fraction[1]+0.01))
			hits = space.intersect_shape(_sweep,1)
			if hits.is_empty():
				_stop_throw()
				return
		var hit := hits[0]
		global_position += dir*travel
		var collider: Object = hit.collider
		if collider.has_method("shatter"):
			excluded.append(hit.rid)
			left = maxf(0,left-travel)*0.6
			collider.shatter(dir)
			throw_velocity *= 0.6
			continue
		if thrown_by_player and collider==_world._stash:
			collider.unlock(true)
		elif thrown_by_player and collider.has_method("breach"):
			collider.breach(dir)
			_stop_throw()
			return
		elif collider.has_meta("door_root"):
			collider.get_meta("door_root").kick_open(dir,thrown_by_player)
		elif collider.has_method("apply_knockdown") and thrown_by_player:
			if collider.enemy_type=="dog" or weapon_id=="mirror_shard" or ("vinyl" in GameState.run.perks and collider.enemy_type=="bouncer" and not collider.boss):
				if collider.take_hit(2,dir,true,"thrown"):
					_world.register_combo_kill("throw")
			else:
				collider.apply_knockdown(dir,3.2,weapon_id)
			AudioSynth.play_sfx("melee_hit")
			_world.trigger_hitstop(0.036,3.2)
		elif collider.has_method("take_damage") and not thrown_by_player:
			collider.take_damage(1,dir)
		else:
			AudioSynth.play_sfx("door_kick",0.15,-4)
			_world.spark(global_position,-dir,5)
		if _world:
			_world.emit_noise(global_position,215)
		_stop_throw()
		return
	throw_velocity = throw_velocity.move_toward(Vector2.ZERO,1470.0*delta)
	if throw_velocity.length()<90:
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
		return "Взять   /   %s   %d" % [base, ammo]
	return "Взять   /   "+base

func _draw() -> void:
	var data: Dictionary = LevelData.WEAPONS.get(weapon_id, LevelData.WEAPONS["pistol"])
	var col: Color = data.get("color", Color.WHITE)
	if weapon_id in ["tape","console","terminal"]:
		var flag := Color("4CEEDA") if weapon_id=="terminal" else Color("F977AF") if weapon_id=="tape" else Color("FED264")
		draw_circle(Vector2.ZERO,21.0,Color(flag,0.35 if highlighted else 0.15))
		draw_arc(Vector2.ZERO,22+2*sin(_pulse),0,TAU,6,flag,3.0)
		draw_rect(Rect2(-15,-10,30,21),Color("110E1E"))
		draw_rect(Rect2(-13,-8,26,16),flag)
		draw_rect(Rect2(-11,-5,22,10),Color("2E2848"))
		if weapon_id=="tape":
			for side in [-1,1]:
				draw_circle(Vector2(side*6,0),3,flag)
		else:
			for x in [-8,-2,4]:
				draw_rect(Rect2(x,-3,4,6),flag)
		return
	var glow_alpha := 0.28 + 0.16 * sin(_pulse)
	if highlighted:
		draw_circle(Vector2.ZERO, 20.0, Color(1.0, 1.0, 1.0, 0.25))
		draw_arc(Vector2.ZERO, 22.0+sin(_pulse), 0.0, TAU, 32, Color("7CFFE5"), 3.0)
	else:
		draw_circle(Vector2.ZERO, 14.0, Color(col.r, col.g, col.b, glow_alpha * 0.6))

	match weapon_id:
		"katana":
			draw_set_transform(Vector2(-12,6),-0.42,Vector2.ONE*0.6)
			preload("res://scripts/entities/character_ink.gd").katana(self)
			draw_set_transform(Vector2.ZERO)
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
