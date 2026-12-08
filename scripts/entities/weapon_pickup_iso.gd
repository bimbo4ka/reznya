extends Area3D

var weapon_id: String = "pistol"
var ammo: int = -1
var is_thrown: bool = false
var throw_velocity: Vector3 = Vector3.ZERO
var thrown_by_player: bool = true
var highlighted: bool = false

var _pulse: float = 0.0
var _world: Node = null
var _mesh: MeshInstance3D
var _ring: MeshInstance3D
var _mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D

func setup(p_weapon_id: String, p_ammo: int = -99, world_ref: Node = null) -> void:
	weapon_id = p_weapon_id
	_world = world_ref
	var data: Dictionary = LevelData.WEAPONS.get(weapon_id, LevelData.WEAPONS["pistol"])
	if p_ammo != -99:
		ammo = p_ammo
	else:
		ammo = int(data.get("ammo", -1))
	_apply_weapon_visual()

func launch(dir: Vector3, speed: float = 22.0, by_player: bool = true) -> void:
	is_thrown = true
	thrown_by_player = by_player
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	throw_velocity = flat * speed
	monitoring = false

func _ready() -> void:
	add_to_group("pickups")
	collision_layer = 16
	collision_mask = 0

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.55
	col.shape = sph
	col.position = Vector3(0.0, 0.35, 0.0)
	add_child(col)

	_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.18, 0.14, 0.55)
	_mesh.mesh = box
	_mesh.position = Vector3(0.0, 0.22, 0.0)
	_mat = StandardMaterial3D.new()
	_mat.roughness = 0.35
	_mesh.material_override = _mat
	add_child(_mesh)

	_ring = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.34
	tor.outer_radius = 0.42
	_ring.mesh = tor
	_ring.position = Vector3(0.0, 0.04, 0.0)
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring.material_override = _ring_mat
	add_child(_ring)

	_apply_weapon_visual()

func _apply_weapon_visual() -> void:
	if not _mesh or not _mat:
		return
	var data: Dictionary = LevelData.WEAPONS.get(weapon_id, LevelData.WEAPONS["pistol"])
	var col: Color = data.get("color", Color.WHITE)
	_mat.albedo_color = col
	_mat.emission_enabled = true
	_mat.emission = col
	_mat.emission_energy_multiplier = 0.35

	var sz := Vector3(0.16, 0.14, 0.52)
	match weapon_id:
		"shotgun":
			sz = Vector3(0.18, 0.16, 0.85)
		"smg":
			sz = Vector3(0.18, 0.18, 0.62)
		"mic_stand":
			sz = Vector3(0.12, 0.12, 0.95)
		"mirror_shard":
			sz = Vector3(0.22, 0.06, 0.45)
	var b := _mesh.mesh as BoxMesh
	if b:
		b.size = sz

func _physics_process(delta: float) -> void:
	_pulse += delta * 4.5
	if not is_thrown:
		_mesh.rotation.y += delta * 1.4
		_mesh.position.y = 0.22 + sin(_pulse) * 0.05
		if _ring_mat:
			_ring_mat.albedo_color = Color("7CE8D5", 0.95) if highlighted else Color(_mat.albedo_color.r, _mat.albedo_color.g, _mat.albedo_color.b, 0.25 + 0.12 * sin(_pulse))
		return

	_mesh.rotation.y += delta * 18.0
	var space := get_world_3d().direct_space_state
	var from_pos := global_position
	var to_pos := from_pos + throw_velocity * delta
	var mask := 1 | 8 | 32 | (4 if thrown_by_player else 2)
	var q := PhysicsRayQueryParameters3D.create(from_pos, to_pos, mask)
	q.collide_with_bodies = true
	q.collide_with_areas = true
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		var col: Object = hit["collider"]
		var flat_dir := throw_velocity.normalized()
		global_position = hit["position"] - flat_dir * 0.25
		if col.has_method("shatter"):
			col.shatter(flat_dir)
		elif col.has_meta("door_root"):
			var door_root = col.get_meta("door_root")
			if door_root and door_root.has_method("kick_open"):
				door_root.kick_open(flat_dir, true)
		elif col.has_method("apply_knockdown") and thrown_by_player:
			if weapon_id == "mirror_shard":
				col.take_hit(2, flat_dir, true, "thrown")
			else:
				col.apply_knockdown(flat_dir, 3.2)
			AudioSynth.play_sfx("melee_hit")
			if _world and _world.has_method("emit_noise"):
				_world.emit_noise(global_position, 5.5)
		else:
			AudioSynth.play_sfx("door_kick", 0.15, -4.0)
			if _world and _world.has_method("emit_noise"):
				_world.emit_noise(global_position, 4.5)
		_stop_throw()
		return

	global_position = to_pos
	throw_velocity = throw_velocity.move_toward(Vector3.ZERO, 36.0 * delta)
	if throw_velocity.length() < 2.5:
		_stop_throw()

func _stop_throw() -> void:
	is_thrown = false
	throw_velocity = Vector3.ZERO
	global_position.y = 0.0
	monitoring = true

func get_display_label() -> String:
	var data: Dictionary = LevelData.WEAPONS.get(weapon_id, {})
	var base: String = data.get("name", weapon_id)
	if str(data.get("type", "melee")) == "gun":
		return "%s (%d)" % [base, ammo]
	return base
