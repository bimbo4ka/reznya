extends Control

const SCALE_2D_TO_3D := 0.025
const PIXEL_SHRINK := 3
const WALL_HEIGHT := 2.8

const PLAYER_ISO_SCENE := preload("res://scenes/entities/player_iso.tscn")
const ENEMY_ISO_SCENE := preload("res://scenes/entities/enemy_iso.tscn")
const WEAPON_ISO_SCENE := preload("res://scenes/entities/weapon_pickup_iso.tscn")
const DOOR_ISO_SCENE := preload("res://scenes/entities/door_iso.tscn")
const CLUE_ISO_SCENE := preload("res://scenes/entities/clue_note_iso.tscn")
const GLASS_ISO_SCENE := preload("res://scenes/entities/glass_wall_iso.tscn")

@onready var _hud: CanvasLayer = $HUD

var _svc: SubViewportContainer
var _sv: SubViewport
var _world_3d: Node3D
var _nav_region: NavigationRegion3D
var _camera_rig: Node3D
var _camera: Camera3D
var _player: CharacterBody3D

var _level_data: Dictionary = {}
var _bounds_3d: Vector2 = Vector2(30.0, 20.0)
var _palette: Dictionary = {}
var _exit_rect_3d: Rect2 = Rect2()
var _exit_mesh: MeshInstance3D
var _exit_mat: StandardMaterial3D
var _exit_active: bool = false

var _occluders: Dictionary = {} # body instance_id -> { "mat": StandardMaterial3D, "alpha": float, "occluding": bool }
var _tracers: Array[Dictionary] = []
var _flashes: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _decals: Array[Node3D] = []
var _strobe_rect: ColorRect
var _strobe_time: float = 0.0

var _total_enemies: int = 0
var _alive_enemies: int = 0
var _total_clues: int = 0
var _found_clues: int = 0
var _combo: int = 0
var _combo_timer: float = 0.0
var _hitstop_token: int = 0
var _transitioning: bool = false

func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	_level_data = GameState.get_current_level_data()
	var b2d: Vector2 = _level_data.get("bounds", Vector2(1200, 800))
	_bounds_3d = b2d * SCALE_2D_TO_3D
	_palette = _level_data.get("palette", {})
	var er: Rect2 = _level_data.get("exit_rect", Rect2(44, 580, 110, 160))
	_exit_rect_3d = Rect2(er.position * SCALE_2D_TO_3D, er.size * SCALE_2D_TO_3D)

	_hud.restart_requested.connect(_restart_level)
	_hud.menu_requested.connect(func(): GameState.go_to_main_menu())

	_setup_pixel_viewport()
	_setup_environment()
	_build_camera_rig()
	_build_level()

	AudioSynth.play_music(_level_data.get("music", ""))
	_hud.set_level_info(_level_data.get("code", "01") + " [3D ИЗО]", _level_data.get("name", ""))
	_hud.set_enemies_remaining(_alive_enemies, _total_enemies)
	_hud.set_clues_count(_found_clues, _total_clues)
	_hud.show_curator_toast(_level_data.get("curator_intro", ""))

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func _setup_pixel_viewport() -> void:
	_svc = SubViewportContainer.new()
	_svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_svc.stretch = true
	_svc.stretch_shrink = PIXEL_SHRINK
	_svc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_svc.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_svc)
	move_child(_svc, 0)

	_sv = SubViewport.new()
	_sv.handle_input_locally = true
	_sv.msaa_3d = Viewport.MSAA_DISABLED
	_svc.add_child(_sv)

	_world_3d = Node3D.new()
	_sv.add_child(_world_3d)

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0B0814")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("C4B5FD")
	env.ambient_light_energy = 0.65

	var we := WorldEnvironment.new()
	we.environment = env
	_world_3d.add_child(we)

	var dir_light := DirectionalLight3D.new()
	dir_light.rotation_degrees = Vector3(-52.0, 38.0, 0.0)
	dir_light.light_color = Color("FFF1D6")
	dir_light.light_energy = 1.05
	dir_light.shadow_enabled = true
	_world_3d.add_child(dir_light)

	if _level_data.get("strobe", false):
		_strobe_rect = ColorRect.new()
		_strobe_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_strobe_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_strobe_rect.color = Color(0.88, 0.13, 0.54, 0.0)
		add_child(_strobe_rect)
		move_child(_strobe_rect, 1)

func _build_camera_rig() -> void:
	# Task 1: Isometric camera rig at ~ -35.26° pitch, 45° yaw
	_camera_rig = Node3D.new()
	_world_3d.add_child(_camera_rig)

	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 15.2
	_camera.near = 0.1
	_camera.far = 140.0
	_camera_rig.add_child(_camera)
	_camera.look_at_from_position(Vector3(16.0, 12.6, 16.0), Vector3.ZERO, Vector3.UP)

func _build_level() -> void:
	_nav_region = NavigationRegion3D.new()
	_world_3d.add_child(_nav_region)

	_create_floor()

	for r in _level_data.get("walls", []):
		_create_wall_segments(r)

	for p in _level_data.get("props", []):
		_create_prop(p)

	var trim_col: Color = _palette.get("wall_trim", Color("F4A6C1"))
	for gw in _level_data.get("glass_walls", []):
		var glass := GLASS_ISO_SCENE.instantiate()
		_world_3d.add_child(glass)
		glass.setup(gw.position * SCALE_2D_TO_3D, gw.size * SCALE_2D_TO_3D, trim_col, self)

	_create_exit_pad()

	# Bake 3D navigation mesh on next frame after entering tree
	_bake_nav_deferred()

	# Doors
	for d in _level_data.get("doors", []):
		var door := DOOR_ISO_SCENE.instantiate()
		var p2: Vector2 = d["pos"]
		door.position = Vector3(p2.x * SCALE_2D_TO_3D, 0.0, p2.y * SCALE_2D_TO_3D)
		_world_3d.add_child(door)
		door.setup(bool(d.get("vertical", true)), float(d.get("length", 80.0)) * SCALE_2D_TO_3D, trim_col, self)

	# Weapons
	for w in _level_data.get("weapons", []):
		var wp2: Vector2 = w["pos"]
		spawn_weapon_pickup(w["id"], Vector3(wp2.x * SCALE_2D_TO_3D, 0.0, wp2.y * SCALE_2D_TO_3D))

	# Clues
	var clues: Array = _level_data.get("clues", [])
	_total_clues = clues.size()
	for c in clues:
		var clue := CLUE_ISO_SCENE.instantiate()
		var cp2: Vector2 = c["pos"]
		clue.position = Vector3(cp2.x * SCALE_2D_TO_3D, 0.0, cp2.y * SCALE_2D_TO_3D)
		_world_3d.add_child(clue)
		clue.setup(c)
		if clue.collected:
			_found_clues += 1

	# Player
	_player = PLAYER_ISO_SCENE.instantiate()
	var ps2: Vector2 = _level_data.get("player_spawn", Vector2(120, 640))
	_player.position = Vector3(ps2.x * SCALE_2D_TO_3D, 0.0, ps2.y * SCALE_2D_TO_3D)
	_world_3d.add_child(_player)
	_player.setup(_camera, self)
	_player.weapon_changed.connect(func(wid, am): _hud.set_weapon(wid, am))
	_player.hp_changed.connect(func(hp_val, max_hp): _hud.set_hp(hp_val, max_hp))
	_player.damaged.connect(func(): _hud.flash_damage())
	_player.prompt_changed.connect(func(txt): _hud.set_prompt(txt))
	_player.clue_inspected.connect(_on_clue_inspected)
	_player.player_died.connect(func(): _hud.show_death())
	_hud.set_hp(_player.hp, _player.MAX_HP)
	_camera_rig.position = _player.position

	# Enemies
	var enemies: Array = _level_data.get("enemies", [])
	_total_enemies = enemies.size()
	_alive_enemies = _total_enemies
	for e in enemies:
		var enemy := ENEMY_ISO_SCENE.instantiate()
		var ep2: Vector2 = e["pos"]
		enemy.position = Vector3(ep2.x * SCALE_2D_TO_3D, 0.0, ep2.y * SCALE_2D_TO_3D)
		_world_3d.add_child(enemy)
		enemy.setup(e["type"], e.get("weapon", "mic_stand"), e.get("patrol", [e["pos"]]), self, _player)
		enemy.died.connect(_on_enemy_died)

func _bake_nav_deferred() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_radius = 0.5
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	_nav_region.navigation_mesh = nm
	_nav_region.bake_navigation_mesh(false)

func _create_floor() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(_bounds_3d.x * 0.5, -0.25, _bounds_3d.y * 0.5)
	_nav_region.add_child(body)

	var col := CollisionShape3D.new()
	var bshape := BoxShape3D.new()
	bshape.size = Vector3(_bounds_3d.x, 0.5, _bounds_3d.y)
	col.shape = bshape
	body.add_child(col)

	var mi := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(_bounds_3d.x, 0.5, _bounds_3d.y)
	mi.mesh = bmesh

	# Generate crisp checkerboard texture for floor
	var cols := maxi(2, int(round(_bounds_3d.x / 1.2)))
	var rows := maxi(2, int(round(_bounds_3d.y / 1.2)))
	var img := Image.create(cols, rows, false, Image.FORMAT_RGB8)
	var fa: Color = _palette.get("floor_a", Color("161224"))
	var fb: Color = _palette.get("floor_b", Color("1E1A2E"))
	for y in range(rows):
		for x in range(cols):
			img.set_pixel(x, y, fb if (x + y) % 2 == 0 else fa)
	var tex := ImageTexture.create_from_image(img)

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = Vector3(1.0, 1.0, 1.0)
	mat.roughness = 0.85
	mi.material_override = mat
	body.add_child(mi)

func _create_wall_segments(r2d: Rect2) -> void:
	var pos := r2d.position * SCALE_2D_TO_3D
	var sz := r2d.size * SCALE_2D_TO_3D
	var max_seg := 4.2

	# Split long walls into ~4m segments so only the occluding segment turns transparent
	if sz.x >= sz.y and sz.x > max_seg:
		var count := int(ceil(sz.x / max_seg))
		var seg_w := sz.x / float(count)
		for i in range(count):
			_spawn_wall_box(Vector2(pos.x + seg_w * i, pos.y), Vector2(seg_w, sz.y))
	elif sz.y > sz.x and sz.y > max_seg:
		var count := int(ceil(sz.y / max_seg))
		var seg_h := sz.y / float(count)
		for i in range(count):
			_spawn_wall_box(Vector2(pos.x, pos.y + seg_h * i), Vector2(sz.x, seg_h))
	else:
		_spawn_wall_box(pos, sz)

func _spawn_wall_box(pos_xz: Vector2, sz_xz: Vector2) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(pos_xz.x + sz_xz.x * 0.5, WALL_HEIGHT * 0.5, pos_xz.y + sz_xz.y * 0.5)
	_nav_region.add_child(body)

	var col := CollisionShape3D.new()
	var bshape := BoxShape3D.new()
	bshape.size = Vector3(sz_xz.x, WALL_HEIGHT, sz_xz.y)
	col.shape = bshape
	body.add_child(col)

	var mi := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(sz_xz.x, WALL_HEIGHT, sz_xz.y)
	mi.mesh = bmesh

	var wall_col: Color = _palette.get("wall", Color("2C2342"))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = wall_col
	mat.roughness = 0.72
	mi.material_override = mat
	body.add_child(mi)

	# Neon top trim strip
	var trim := MeshInstance3D.new()
	var tmesh := BoxMesh.new()
	tmesh.size = Vector3(sz_xz.x + 0.02, 0.08, sz_xz.y + 0.02)
	trim.mesh = tmesh
	trim.position = Vector3(0.0, WALL_HEIGHT * 0.5 + 0.04, 0.0)
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = _palette.get("wall_trim", Color("F4A6C1"))
	tmat.emission_enabled = true
	tmat.emission = tmat.albedo_color
	tmat.emission_energy_multiplier = 0.65
	trim.material_override = tmat
	body.add_child(trim)

	_occluders[body.get_instance_id()] = {
		"mat": mat,
		"trim_mat": tmat,
		"alpha": 1.0,
		"occluding": false
	}

func _create_prop(p: Dictionary) -> void:
	var r2d: Rect2 = p["rect"]
	var pos := r2d.position * SCALE_2D_TO_3D
	var sz := r2d.size * SCALE_2D_TO_3D
	var prop_h := 0.72 # Below WEAPON_HEIGHT (1.05) so bullets fly over low tables/desks

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(pos.x + sz.x * 0.5, prop_h * 0.5, pos.y + sz.y * 0.5)
	_nav_region.add_child(body)

	var col := CollisionShape3D.new()
	var bshape := BoxShape3D.new()
	bshape.size = Vector3(sz.x, prop_h, sz.y)
	col.shape = bshape
	body.add_child(col)

	var mi := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(sz.x, prop_h, sz.y)
	mi.mesh = bmesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = p.get("color", Color("475569"))
	mat.roughness = 0.6
	mi.material_override = mat
	body.add_child(mi)

func _create_exit_pad() -> void:
	_exit_mesh = MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(_exit_rect_3d.size.x, 0.04, _exit_rect_3d.size.y)
	_exit_mesh.mesh = bmesh
	_exit_mesh.position = Vector3(
		_exit_rect_3d.position.x + _exit_rect_3d.size.x * 0.5,
		0.02,
		_exit_rect_3d.position.y + _exit_rect_3d.size.y * 0.5
	)
	_exit_mat = StandardMaterial3D.new()
	_exit_mat.albedo_color = Color(0.49, 0.91, 0.84, 0.16)
	_exit_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_exit_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_exit_mesh.material_override = _exit_mat
	_world_3d.add_child(_exit_mesh)

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("restart"):
		_restart_level()
		return

	if _combo_timer > 0.0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo = 0
			_hud.set_combo(0)

	if _strobe_rect and not _exit_active:
		_strobe_time += delta * 6.5
		var pulse := maxf(0.0, sin(_strobe_time)) * 0.10
		_strobe_rect.color = Color(0.88, 0.13, 0.54, pulse) if int(_strobe_time) % 2 == 0 else Color(0.22, 0.74, 0.97, pulse * 0.8)
	elif _strobe_rect and _exit_active:
		_strobe_rect.color = Color(0, 0, 0, 0)

	if is_instance_valid(_player):
		var target_pos: Vector3 = _player.global_position + (_player.get_current_aim_offset() as Vector3) + (_player.get_camera_shake_offset() as Vector3)
		_camera_rig.global_position = _camera_rig.global_position.lerp(target_pos, minf(1.0, delta * 10.0))

	_update_wall_occlusion(delta)
	_update_tracers(delta)
	_update_flashes(delta)
	_update_sparks(delta)

	if _exit_active and not _transitioning and is_instance_valid(_player) and not _player.is_dead:
		var pulse_a := 0.35 + 0.20 * sin(Time.get_ticks_msec() * 0.008)
		_exit_mat.albedo_color = Color(0.49, 0.91, 0.84, pulse_a)
		var p_xz := Vector2(_player.global_position.x, _player.global_position.z)
		if _exit_rect_3d.has_point(p_xz):
			_transitioning = true
			var next_cs: String = _level_data.get("next_cutscene", "CS_04")
			GameState.play_cutscene(next_cs)

func _update_wall_occlusion(delta: float) -> void:
	# Task 4: Fade any wall between camera and Player OR any alive/downed Enemy
	for k in _occluders.keys():
		_occluders[k]["occluding"] = false

	if _camera:
		var space := _world_3d.get_world_3d().direct_space_state
		var cam_pos := _camera.global_position
		var sample_points: Array[Vector3] = []

		if is_instance_valid(_player) and not _player.is_dead:
			var pb := _player.global_position
			sample_points.append(pb + Vector3(0.0, 0.9, 0.0))
			sample_points.append(pb + Vector3(0.0, 1.5, 0.0))
			sample_points.append(pb + Vector3(-0.45, 0.85, 0.0))
			sample_points.append(pb + Vector3(0.45, 0.85, 0.0))
			sample_points.append(pb + Vector3(0.0, 0.85, -0.45))
			sample_points.append(pb + Vector3(0.0, 0.85, 0.45))

		for enemy in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(enemy) and enemy.state != enemy.State.DEAD:
				var eb: Vector3 = enemy.global_position
				sample_points.append(eb + Vector3(0.0, 0.9, 0.0))
				sample_points.append(eb + Vector3(0.0, 1.45, 0.0))

		for pt in sample_points:
			var excluded: Array[RID] = []
			for _step in range(4):
				var q := PhysicsRayQueryParameters3D.create(cam_pos, pt, 1, excluded)
				var hit := space.intersect_ray(q)
				if hit.is_empty():
					break
				var col: Object = hit["collider"]
				var cid := col.get_instance_id()
				if _occluders.has(cid):
					_occluders[cid]["occluding"] = true
				excluded.append(hit["rid"])

	for k in _occluders.keys():
		var entry: Dictionary = _occluders[k]
		var target_a: float = 0.20 if bool(entry["occluding"]) else 1.0
		var a: float = lerpf(float(entry["alpha"]), target_a, minf(1.0, delta * 12.0))
		entry["alpha"] = a

		var mat: StandardMaterial3D = entry["mat"]
		var c := mat.albedo_color
		c.a = a
		mat.albedo_color = c
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if a < 0.98 else BaseMaterial3D.TRANSPARENCY_DISABLED

		var tmat: StandardMaterial3D = entry["trim_mat"]
		var tc := tmat.albedo_color
		tc.a = a
		tmat.albedo_color = tc
		tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if a < 0.98 else BaseMaterial3D.TRANSPARENCY_DISABLED

func fire_gun_ray(muzzle: Vector3, dir: Vector3, w_data: Dictionary, from_player: bool) -> void:
	var sfx: String = w_data.get("sfx", "pistol")
	AudioSynth.play_sfx(sfx)

	var pellets: int = int(w_data.get("pellets", 1))
	var spread := deg_to_rad(float(w_data.get("spread_deg", 3.0)))
	var max_range := float(w_data.get("range", 800.0)) * SCALE_2D_TO_3D
	var dmg: int = int(w_data.get("damage", 1))
	var space := _world_3d.get_world_3d().direct_space_state
	var target_mask := 1 | 8 | 32 | (4 if from_player else 2)

	# Keep shots strictly horizontal on weapon plane
	var base_dir := Vector3(dir.x, 0.0, dir.z).normalized()
	_spawn_casing(muzzle, base_dir.rotated(Vector3.UP, PI * 0.5))
	_spawn_muzzle_flash(muzzle, Color("FDE047") if from_player else Color("FB7185"))

	for i in range(pellets):
		var p_dir := base_dir.rotated(Vector3.UP, randf_range(-spread, spread)).normalized()
		var end_pos := muzzle + p_dir * max_range
		var excluded: Array[RID] = []
		for _pierce in range(3):
			var q := PhysicsRayQueryParameters3D.create(muzzle, end_pos, target_mask, excluded)
			q.collide_with_bodies = true
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				break
			var collider: Object = hit["collider"]
			if collider.has_method("shatter"):
				collider.shatter(p_dir)
				excluded.append(hit["rid"])
				continue
			end_pos = hit["position"]
			if collider.has_method("take_hit") and from_player:
				var killed: bool = collider.take_hit(dmg, p_dir, false, "gun")
				spawn_blood(end_pos, p_dir, 6, 0.35)
				spawn_hit_sparks(end_pos, -p_dir, Color("EF4444"), 6)
				if killed:
					register_combo_kill()
					trigger_hitstop(0.032, 0.18)
			elif collider.has_method("take_damage") and not from_player:
				var e_dmg := 2 if str(w_data.get("id", "")) == "shotgun" else 1
				collider.take_damage(e_dmg, p_dir)
			elif collider.has_method("die") and not from_player:
				collider.die(p_dir)
			elif collider.has_meta("door_root"):
				var door_root = collider.get_meta("door_root")
				if door_root and door_root.has_method("kick_open"):
					door_root.kick_open(p_dir, from_player)
				spawn_hit_sparks(end_pos, -p_dir, Color("FDE047"), 4)
			else:
				spawn_hit_sparks(end_pos, -p_dir, Color("FDE047"), 4)
			break

		_spawn_tracer(muzzle, end_pos, Color("FDE047") if from_player else Color("FB7185"), 0.09 if pellets > 1 else 0.06)

func _spawn_tracer(from_pos: Vector3, to_pos: Vector3, col: Color, width: float) -> void:
	var dist := from_pos.distance_to(to_pos)
	if dist < 0.05:
		return
	var tracer := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width, width, dist)
	tracer.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tracer.material_override = mat
	_world_3d.add_child(tracer)
	tracer.global_position = from_pos.lerp(to_pos, 0.5)
	tracer.look_at(to_pos, Vector3.UP)
	_tracers.append({"node": tracer, "mat": mat, "life": 0.08, "max": 0.08})

func _update_tracers(delta: float) -> void:
	for i in range(_tracers.size() - 1, -1, -1):
		var tr: Dictionary = _tracers[i]
		tr["life"] -= delta
		if tr["life"] <= 0.0:
			var n: Node = tr["node"]
			if is_instance_valid(n):
				n.queue_free()
			_tracers.remove_at(i)
		else:
			var mat: StandardMaterial3D = tr["mat"]
			var c := mat.albedo_color
			c.a = clampf(float(tr["life"]) / float(tr["max"]), 0.0, 1.0)
			mat.albedo_color = c

func _spawn_muzzle_flash(pos: Vector3, col: Color) -> void:
	var flash := Node3D.new()
	flash.position = pos
	_world_3d.add_child(flash)

	var orb := MeshInstance3D.new()
	var smesh := SphereMesh.new()
	smesh.radius = 0.22
	smesh.height = 0.44
	orb.mesh = smesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.96, 0.78, 0.95)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	orb.material_override = mat
	flash.add_child(orb)

	var light := OmniLight3D.new()
	light.light_color = col
	light.light_energy = 3.2
	light.omni_range = 4.5
	flash.add_child(light)

	_flashes.append({"node": flash, "light": light, "life": 0.055, "max": 0.055})

func _update_flashes(delta: float) -> void:
	for i in range(_flashes.size() - 1, -1, -1):
		var f: Dictionary = _flashes[i]
		f["life"] -= delta
		if f["life"] <= 0.0:
			var n: Node = f["node"]
			if is_instance_valid(n):
				n.queue_free()
			_flashes.remove_at(i)
		else:
			var l: OmniLight3D = f["light"]
			if is_instance_valid(l):
				l.light_energy = 3.2 * (float(f["life"]) / float(f["max"]))

func spawn_hit_sparks(pos: Vector3, base_dir: Vector3, col: Color, count: int = 6) -> void:
	var dir := Vector3(base_dir.x, 0.0, base_dir.z)
	if dir.length_squared() < 0.001:
		dir = Vector3.FORWARD
	dir = dir.normalized()
	for i in range(count):
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.08, 0.08, 0.08)
		m.mesh = b
		m.position = pos
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.material_override = mat
		_world_3d.add_child(m)
		var v := dir.rotated(Vector3.UP, randf_range(-1.1, 1.1)) * randf_range(2.5, 7.0)
		v.y = randf_range(1.2, 4.0)
		_sparks.append({"node": m, "vel": v, "life": 0.24})

func _update_sparks(delta: float) -> void:
	for i in range(_sparks.size() - 1, -1, -1):
		var sp: Dictionary = _sparks[i]
		sp["life"] -= delta
		var n: Node3D = sp["node"]
		if sp["life"] <= 0.0 or not is_instance_valid(n):
			if is_instance_valid(n):
				n.queue_free()
			_sparks.remove_at(i)
		else:
			var v: Vector3 = sp["vel"]
			v.y -= 14.0 * delta
			sp["vel"] = v
			n.position += v * delta
			if n.position.y < 0.04:
				n.position.y = 0.04
				v.y = absf(v.y) * 0.35
				sp["vel"] = v

func spawn_glass_shards(center: Vector3, sz_xz: Vector2) -> void:
	for i in range(10):
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(randf_range(0.08, 0.20), 0.02, randf_range(0.08, 0.20))
		m.mesh = b
		m.position = Vector3(
			center.x + randf_range(-sz_xz.x * 0.5 - 0.5, sz_xz.x * 0.5 + 0.5),
			0.02,
			center.z + randf_range(-sz_xz.y * 0.5 - 0.5, sz_xz.y * 0.5 + 0.5)
		)
		m.rotation.y = randf() * TAU
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("7CE8D5")
		mat.emission_enabled = true
		mat.emission = Color("7CE8D5")
		mat.emission_energy_multiplier = 0.4
		m.material_override = mat
		_world_3d.add_child(m)
		_track_decal(m)

func spawn_blood(pos: Vector3, dir: Vector3, amount: int = 8, pool_r: float = 0.45) -> void:
	_add_floor_disc(Vector3(pos.x, 0.025, pos.z), pool_r * randf_range(0.8, 1.2), Color("8A0303"))
	var base := Vector3(dir.x, 0.0, dir.z)
	if base.length_squared() < 0.001:
		base = Vector3.FORWARD
	base = base.normalized()
	for i in range(mini(amount, 8)):
		var d := base.rotated(Vector3.UP, randf_range(-0.6, 0.6)) * randf_range(0.2, 1.2)
		_add_floor_disc(Vector3(pos.x + d.x, 0.026, pos.z + d.z), randf_range(0.08, 0.20), Color("C81D25"))

func _spawn_casing(pos: Vector3, eject_dir: Vector3) -> void:
	var off := eject_dir.rotated(Vector3.UP, randf_range(-0.4, 0.4)) * randf_range(0.3, 0.7)
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.05, 0.03, 0.12)
	m.mesh = b
	m.position = Vector3(pos.x + off.x, 0.02, pos.z + off.z)
	m.rotation.y = randf() * TAU
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("FBBF24")
	m.material_override = mat
	_world_3d.add_child(m)
	_track_decal(m)

func _add_floor_disc(pos: Vector3, radius: float, col: Color) -> void:
	var m := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.02
	m.mesh = cyl
	m.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.4
	m.material_override = mat
	_world_3d.add_child(m)
	_track_decal(m)

func _track_decal(node: Node3D) -> void:
	_decals.append(node)
	if _decals.size() > 260:
		var old: Node3D = _decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()

func emit_noise(pos: Vector3, radius: float) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.has_method("hear_noise"):
			e.hear_noise(pos, radius)

func spawn_weapon_pickup(weapon_id: String, pos: Vector3, ammo: int = -99) -> void:
	var wp := WEAPON_ISO_SCENE.instantiate()
	wp.position = Vector3(pos.x, 0.0, pos.z)
	_world_3d.add_child(wp)
	wp.setup(weapon_id, ammo, self)

func spawn_thrown_weapon(weapon_id: String, pos: Vector3, dir: Vector3, ammo: int = -99) -> void:
	var wp := WEAPON_ISO_SCENE.instantiate()
	wp.position = pos
	_world_3d.add_child(wp)
	wp.setup(weapon_id, ammo, self)
	wp.launch(dir, 22.0, true)

func drop_weapon_from_enemy(weapon_id: String, pos: Vector3) -> void:
	var w_data: Dictionary = LevelData.WEAPONS.get(weapon_id, {})
	var ammo: int = int(w_data.get("ammo", -1))
	if ammo > 0:
		ammo = maxi(2, ammo / 2)
	spawn_weapon_pickup(weapon_id, pos, ammo)

func trigger_hitstop(duration: float, shake: float = 0.0) -> void:
	if shake > 0.0 and is_instance_valid(_player):
		_player.add_shake(shake)
	_hitstop_token += 1
	var token := _hitstop_token
	Engine.time_scale = 0.06
	await get_tree().create_timer(duration, true, false, true).timeout
	if is_inside_tree() and _hitstop_token == token:
		Engine.time_scale = 1.0

func register_combo_kill() -> void:
	_combo += 1
	_combo_timer = 2.8
	_hud.set_combo(_combo)

func _on_enemy_died(_enemy: Node3D) -> void:
	_alive_enemies = maxi(0, _alive_enemies - 1)
	_hud.set_enemies_remaining(_alive_enemies, _total_enemies)
	if _alive_enemies == 0 and not _exit_active:
		_exit_active = true
		AudioSynth.stop_music()
		AudioSynth.play_sfx("stage_clear")
		_hud.show_curator_toast("ТИШИНА ПОСЛЕ СХВАТКИ. ПРОВЕРЬТЕ УЛИКИ И ВОЗВРАЩАЙТЕСЬ К ВЫХОДУ.", 7.0)

func _on_clue_inspected(data: Dictionary) -> void:
	var count := 0
	for c in get_tree().get_nodes_in_group("clues"):
		if is_instance_valid(c) and c.collected:
			count += 1
	_found_clues = count
	_hud.set_clues_count(_found_clues, _total_clues)
	_hud.show_clue_modal(data)

func _restart_level() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()
