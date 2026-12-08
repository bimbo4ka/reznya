extends Node2D

const PLAYER_SCENE := preload("res://scenes/entities/player.tscn")
const ENEMY_SCENE := preload("res://scenes/entities/enemy.tscn")
const WEAPON_SCENE := preload("res://scenes/entities/weapon_pickup.tscn")
const DOOR_SCENE := preload("res://scenes/entities/door.tscn")
const CLUE_SCENE := preload("res://scenes/entities/clue_note.tscn")
const DECAL_SCRIPT := preload("res://scripts/world/decal_layer.gd")

@onready var _hud: CanvasLayer = $HUD

var _level_data: Dictionary = {}
var _bounds: Vector2 = Vector2(1200, 800)
var _palette: Dictionary = {}
var _exit_rect: Rect2 = Rect2()
var _exit_active: bool = false

var _nav_region: NavigationRegion2D
var _floor_layer: Node2D
var _decal_layer: Node2D
var _fx_layer: Node2D
var _strobe_rect: ColorRect

var _player: Node2D
var _total_enemies: int = 0
var _alive_enemies: int = 0
var _total_clues: int = 0
var _found_clues: int = 0

var _combo: int = 0
var _combo_timer: float = 0.0
var _hitstop_token: int = 0
var _strobe_time: float = 0.0
var _tracers: Array[Dictionary] = []
var _transitioning: bool = false

func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	_level_data = GameState.get_current_level_data()
	_bounds = _level_data.get("bounds", Vector2(1200, 800))
	_palette = _level_data.get("palette", {})
	_exit_rect = _level_data.get("exit_rect", Rect2(40, 580, 100, 140))

	_hud.restart_requested.connect(_restart_level)
	_hud.menu_requested.connect(func(): GameState.go_to_main_menu())

	_build_level()
	AudioSynth.play_music(_level_data.get("music", ""))
	_hud.set_level_info(_level_data.get("code", "01"), _level_data.get("name", ""))
	_hud.set_enemies_remaining(_alive_enemies, _total_enemies)
	_hud.set_clues_count(_found_clues, _total_clues)
	_hud.show_curator_toast(_level_data.get("curator_intro", ""))

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func _build_level() -> void:
	# Floor canvas
	_floor_layer = Node2D.new()
	_floor_layer.z_index = -2
	add_child(_floor_layer)
	_floor_layer.draw.connect(_draw_floor)
	_floor_layer.queue_redraw()

	# Decals (blood + casings)
	_decal_layer = DECAL_SCRIPT.new()
	_decal_layer.z_index = 0
	add_child(_decal_layer)

	# NavigationRegion2D containing wall StaticBody2D children
	_nav_region = NavigationRegion2D.new()
	add_child(_nav_region)

	var walls: Array = _level_data.get("walls", [])
	for r in walls:
		_create_wall(r)

	var nav_poly := NavigationPolygon.new()
	nav_poly.agent_radius = 16.0
	nav_poly.source_geometry_mode = NavigationPolygon.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nav_poly.parsed_geometry_type = NavigationPolygon.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_poly.parsed_collision_mask = 1
	nav_poly.add_outline(PackedVector2Array([
		Vector2(24, 24),
		Vector2(_bounds.x - 24, 24),
		Vector2(_bounds.x - 24, _bounds.y - 24),
		Vector2(24, _bounds.y - 24)
	]))
	_nav_region.navigation_polygon = nav_poly
	_nav_region.bake_navigation_polygon(false)

	# Props
	for p in _level_data.get("props", []):
		_create_prop(p)

	# Doors
	var trim_col: Color = _palette.get("wall_trim", Color("F4A6C1"))
	for d in _level_data.get("doors", []):
		var door := DOOR_SCENE.instantiate()
		door.global_position = d["pos"]
		door.z_index = 2
		door.add_to_group("doors")
		add_child(door)
		door.setup(d.get("vertical", true), d.get("length", 80.0), trim_col, self)

	# Weapons
	for w in _level_data.get("weapons", []):
		spawn_weapon_pickup(w["id"], w["pos"])

	# Clues
	var clues: Array = _level_data.get("clues", [])
	_total_clues = clues.size()
	for c in clues:
		var clue := CLUE_SCENE.instantiate()
		clue.global_position = c["pos"]
		clue.z_index = 2
		add_child(clue)
		clue.setup(c)
		if clue.collected:
			_found_clues += 1

	# Player
	_player = PLAYER_SCENE.instantiate()
	_player.global_position = _level_data.get("player_spawn", Vector2(120, 640))
	add_child(_player)
	_player.setup(self)
	_player.weapon_changed.connect(func(wid, am): _hud.set_weapon(wid, am))
	_player.hp_changed.connect(func(hp_val, max_hp): _hud.set_hp(hp_val, max_hp))
	_player.damaged.connect(func(): _hud.flash_damage())
	_player.prompt_changed.connect(func(txt): _hud.set_prompt(txt))
	_player.clue_inspected.connect(_on_clue_inspected)
	_player.player_died.connect(func(): _hud.show_death())
	_hud.set_hp(_player.hp, _player.MAX_HP)

	# Enemies
	var enemies: Array = _level_data.get("enemies", [])
	_total_enemies = enemies.size()
	_alive_enemies = _total_enemies
	for e in enemies:
		var enemy := ENEMY_SCENE.instantiate()
		enemy.global_position = e["pos"]
		add_child(enemy)
		enemy.setup(e["type"], e.get("weapon", "mic_stand"), e.get("patrol", [e["pos"]]), self, _player)
		enemy.died.connect(_on_enemy_died)

	# FX layer (tracers & flashes)
	_fx_layer = Node2D.new()
	_fx_layer.z_index = 6
	add_child(_fx_layer)
	_fx_layer.draw.connect(_draw_fx)

	# Strobe overlay for club Afterglow
	if _level_data.get("strobe", false):
		var strobe_canvas := CanvasLayer.new()
		strobe_canvas.layer = 1
		add_child(strobe_canvas)
		_strobe_rect = ColorRect.new()
		_strobe_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_strobe_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_strobe_rect.color = Color(0.88, 0.13, 0.54, 0.0)
		strobe_canvas.add_child(_strobe_rect)

func _create_wall(r: Rect2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = r.position + r.size * 0.5
	_nav_region.add_child(body)

	var shape := RectangleShape2D.new()
	shape.size = r.size
	var col := CollisionShape2D.new()
	col.shape = shape
	body.add_child(col)

	var poly := Polygon2D.new()
	var hw := r.size.x * 0.5
	var hh := r.size.y * 0.5
	poly.polygon = PackedVector2Array([
		Vector2(-hw, -hh), Vector2(hw, -hh),
		Vector2(hw, hh), Vector2(-hw, hh)
	])
	poly.color = _palette.get("wall", Color("222233"))
	poly.z_index = 3
	body.add_child(poly)

	var border := Line2D.new()
	border.points = PackedVector2Array([
		Vector2(-hw, -hh), Vector2(hw, -hh),
		Vector2(hw, hh), Vector2(-hw, hh), Vector2(-hw, -hh)
	])
	border.width = 2.0
	border.default_color = _palette.get("wall_trim", Color("F4A6C1"))
	border.z_index = 3
	body.add_child(border)

func _create_prop(p: Dictionary) -> void:
	var r: Rect2 = p["rect"]
	var col: Color = p.get("color", Color("475569"))
	var poly := Polygon2D.new()
	poly.polygon = PackedVector2Array([
		r.position,
		r.position + Vector2(r.size.x, 0),
		r.position + r.size,
		r.position + Vector2(0, r.size.y)
	])
	poly.color = Color(col.r, col.g, col.b, 0.55)
	poly.z_index = 0
	add_child(poly)

	var lbl := Label.new()
	lbl.text = p.get("label", "")
	lbl.position = r.position + Vector2(8, 6)
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	add_child(lbl)

func _draw_floor() -> void:
	var fa: Color = _palette.get("floor_a", Color("222222"))
	var fb: Color = _palette.get("floor_b", Color("282828"))
	var neon: Color = _palette.get("neon", Color("7CE8D5"))
	_floor_layer.draw_rect(Rect2(Vector2.ZERO, _bounds), fa)

	var tile := 48.0
	var cols := int(ceil(_bounds.x / tile))
	var rows := int(ceil(_bounds.y / tile))
	for y in range(rows):
		for x in range(cols):
			if (x + y) % 2 == 0:
				_floor_layer.draw_rect(Rect2(x * tile, y * tile, tile, tile), fb)

	# Exit zone marker
	var exit_col := Color("7CE8D5", 0.32) if _exit_active else Color(neon.r, neon.g, neon.b, 0.08)
	_floor_layer.draw_rect(_exit_rect, exit_col)
	_floor_layer.draw_rect(_exit_rect, Color("7CE8D5") if _exit_active else Color(1, 1, 1, 0.25), false, 3.0)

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

	# Fade tracers
	if not _tracers.is_empty():
		for i in range(_tracers.size() - 1, -1, -1):
			_tracers[i]["life"] -= delta
			if _tracers[i]["life"] <= 0.0:
				_tracers.remove_at(i)
		_fx_layer.queue_redraw()

	# Check exit zone
	if _exit_active and not _transitioning and is_instance_valid(_player) and not _player.is_dead:
		_floor_layer.queue_redraw()
		if _exit_rect.has_point(_player.global_position):
			_transitioning = true
			var next_cs: String = _level_data.get("next_cutscene", "CS_04")
			GameState.play_cutscene(next_cs)

func _draw_fx() -> void:
	for t in _tracers:
		var alpha := clampf(t["life"] / t["max_life"], 0.0, 1.0)
		var col: Color = t["color"]
		_fx_layer.draw_line(t["from"], t["to"], Color(col.r, col.g, col.b, alpha), t["width"], true)
		_fx_layer.draw_circle(t["from"], 6.0 * alpha, Color(1.0, 0.95, 0.7, alpha))

func fire_gun_ray(muzzle: Vector2, dir: Vector2, w_data: Dictionary, from_player: bool) -> void:
	var sfx: String = w_data.get("sfx", "pistol")
	AudioSynth.play_sfx(sfx)

	var pellets: int = w_data.get("pellets", 1)
	var spread: float = deg_to_rad(float(w_data.get("spread_deg", 3.0)))
	var max_range: float = w_data.get("range", 800.0)
	var dmg: int = w_data.get("damage", 1)
	var space := get_world_2d().direct_space_state
	var target_mask := 1 | 8 | (4 if from_player else 2)

	# Eject shell casing
	if _decal_layer:
		_decal_layer.add_shell_casing(muzzle, dir.rotated(PI * 0.5))

	for i in range(pellets):
		var p_dir := dir.rotated(randf_range(-spread, spread)).normalized()
		var end_pos := muzzle + p_dir * max_range
		var query := PhysicsRayQueryParameters2D.create(muzzle, end_pos, target_mask)
		query.collide_with_bodies = true
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			end_pos = hit["position"]
			var collider: Object = hit["collider"]
			if collider.has_method("take_hit") and from_player:
				var killed: bool = collider.take_hit(dmg, p_dir, false, "gun")
				spawn_blood(end_pos, p_dir, 8, 10.0)
				if killed:
					register_combo_kill()
					trigger_hitstop(0.032, 4.5)
			elif collider.has_method("take_damage") and not from_player:
				collider.take_damage(1, p_dir)
			elif collider.has_method("die") and not from_player:
				collider.die(p_dir)
			elif collider.has_meta("door_root"):
				var door_root = collider.get_meta("door_root")
				if door_root and door_root.has_method("kick_open"):
					door_root.kick_open(p_dir, from_player)

		_tracers.append({
			"from": muzzle,
			"to": end_pos,
			"color": Color("FDE047") if from_player else Color("FB7185"),
			"width": 3.0 if pellets > 1 else 2.2,
			"life": 0.08,
			"max_life": 0.08
		})
	_fx_layer.queue_redraw()

func emit_noise(pos: Vector2, radius: float) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.has_method("hear_noise"):
			e.hear_noise(pos, radius)

func spawn_blood(pos: Vector2, dir: Vector2, amount: int = 12, pool_r: float = 14.0) -> void:
	if _decal_layer:
		_decal_layer.add_blood_splatter(pos, dir, amount, pool_r)

func spawn_weapon_pickup(weapon_id: String, pos: Vector2, ammo: int = -99) -> void:
	var wp := WEAPON_SCENE.instantiate()
	wp.global_position = pos
	wp.z_index = 2
	wp.add_to_group("pickups")
	add_child(wp)
	wp.setup(weapon_id, ammo, self)

func spawn_thrown_weapon(weapon_id: String, pos: Vector2, dir: Vector2, ammo: int = -99) -> void:
	var wp := WEAPON_SCENE.instantiate()
	wp.global_position = pos
	wp.z_index = 3
	wp.add_to_group("pickups")
	add_child(wp)
	wp.setup(weapon_id, ammo, self)
	wp.launch(dir, 900.0, true)

func drop_weapon_from_enemy(weapon_id: String, pos: Vector2) -> void:
	var w_data: Dictionary = LevelData.WEAPONS.get(weapon_id, {})
	var ammo: int = w_data.get("ammo", -1)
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

func _on_enemy_died(_enemy: Node2D) -> void:
	_alive_enemies = maxi(0, _alive_enemies - 1)
	_hud.set_enemies_remaining(_alive_enemies, _total_enemies)
	if _alive_enemies == 0 and not _exit_active:
		_exit_active = true
		AudioSynth.stop_music() # Signature GDD moment: abrupt silence after clearing!
		AudioSynth.play_sfx("stage_clear")
		_floor_layer.queue_redraw()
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
