extends Node2D

const PLAYER_SCENE := preload("res://scenes/entities/player.tscn")
const ENEMY_SCENE := preload("res://scenes/entities/enemy.tscn")
const WEAPON_SCENE := preload("res://scenes/entities/weapon_pickup.tscn")
const DOOR_SCENE := preload("res://scenes/entities/door.tscn")
const CLUE_SCENE := preload("res://scenes/entities/clue_note.tscn")
const Glass := preload("res://scripts/entities/glass_wall.gd")
const BreakablePanel := preload("res://scripts/entities/shortcut_wall.gd")
const ClueNote := preload("res://scripts/entities/clue_note.gd")
const Decals := preload("res://scripts/world/decal_layer.gd")
const Decor := preload("res://scripts/world/venue_art.gd")
const PaintCache := preload("res://scripts/world/paint_cache.gd")
const Campaign := preload("res://scripts/pink_step/campaign.gd")
const Run := preload("res://scripts/pink_step/run.gd")
const Ink := preload("res://scripts/entities/character_ink.gd")
const COMEDOWN_TIME := 0.60
const MEMORY_TIME := 2.4
const RIPPLE_TIME := 0.42

@onready var _hud: CanvasLayer = $HUD
@onready var _map: Node2D = $Field/Pixels/Map
@onready var _grade: ShaderMaterial = $Field.material
var run: Run
var _level_data: Dictionary
var _bounds: Vector2
var _palette: Dictionary
var _exit_rect: Rect2
var _exit_active := false
var surrender := false
var _dawn := 0.0
var _transitioning := false
var _nav_region: NavigationRegion2D
var _static_nav := NavigationMeshSourceGeometryData2D.new()
var _passages_dirty := false
var _floor_layer: Decor
var _decal_layer: Decals
var _fx_layer: Node2D
var _player: CharacterBody2D
var _enemies: Array[CharacterBody2D] = []
const CIVILIAN := preload("res://scenes/entities/civilian.tscn")
var _civilians: Array[CharacterBody2D] = []
var _doors: Array[Node2D] = []
var _gates: Array[Node2D] = []
var has_stash_code := false
var _stash: ClueNote
var _shortcuts: Array[BreakablePanel] = []
var _total_enemies := 0
var _alive_enemies := 0
var _total_clues := 0
var _found_clues := 0
var _combo := 0
var _max_combo := 0
var _score := 0
var _clear_time := 0.0
var _hitstop := 0.0
var _beat := 0.0
var _tracers: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _parts: Array[Dictionary] = []
var _shells: Array[Dictionary] = []
const SHELL_TIME := 0.46
var _notices: Array[Dictionary] = []
var _wet := 0
var _side := 1
var _rng := RandomNumberGenerator.new()
var _final_open := false
var _boss: CharacterBody2D
var _alarm := -1.0
var _studio_delay := 0.0
var _phase := 0
var _pulse := 0.0
var _pulse_start := 1.0
var _danger := Vector2.ZERO
var _echo := false
var _last_victim: CharacterBody2D
var _hit_confirm := 0.0
var _explosion := 0.0
var _pending_rush := 0.0
var _grade_active := true
var _comedown_left := 0.0
var _exit_cold := 0.0
var _memory_position := Vector2.ZERO
var _memory_delay := 0.35
var _memory_left := 0.0
var _memory_ripple := 0.0
var _memory_index := 0

func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	AudioSynth.shock(0)
	_rng.seed = 9307
	if GameState.run.entered or GameState.run.settled or GameState.run.chapter!=GameState.current_level_index+1:
		GameState.prepare_run(GameState.current_level_index)
	run = GameState.run
	_level_data = GameState.get_current_level_data()
	_bounds = _level_data.bounds
	_palette = _level_data.palette
	_exit_rect = _level_data.exit_rect
	_hud.restart_requested.connect(_restart_level)
	_hud.menu_requested.connect(_go_to_menu)
	_hud.scorecard_continued.connect(_on_scorecard_continued)
	_hud.pause_toggled.connect(_on_pause)
	_build_level()
	# The audio autoload keeps an already playing track and its playhead on P.
	AudioSynth.play_music(_level_data.music)
	AudioSynth.set_muffled(true)
	_hud.setup(self)
	_hud.set_level_info(_level_data.code,_level_data.name)
	_hud.set_enemies_remaining(_alive_enemies,_total_enemies)
	_hud.set_clues_count(_found_clues,_total_clues)
	_hud.set_hp(_player.hp,_player.max_hp)
	_hud.set_weapon(_player.weapon_id,_player.ammo)
	_hud.set_score(0)
	_hud.show_curator_toast(_level_data.curator_intro,3.8)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	AudioSynth.shock(0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_pause(open: bool) -> void:
	if not open:
		_player.apply_health_setting()
		_player.release_required()
	if not _exit_active:
		AudioSynth.set_muffled(open or not run.entered)

func _build_level() -> void:
	_floor_layer = Decor.new()
	_floor_layer.init(_level_data)
	PaintCache.new().mount(_map,_floor_layer,_bounds,Vector2(950,525),-4)
	_floor_layer.live.z_index = -3
	_map.add_child(_floor_layer.live)
	_decal_layer = Decals.new()
	_decal_layer.field = _map
	PaintCache.new().mount(_map,_decal_layer,_bounds,Vector2(50,50),-1,true)
	_nav_region = NavigationRegion2D.new()
	_map.add_child(_nav_region)
	for r in _level_data.walls:
		_obstacle(r,1)
	for prop in _level_data.props:
		_create_prop(prop)
	# Cache permanent solids. Closed doors can be pushed, swung leaves need a detour.
	var nav_poly := NavigationPolygon.new()
	nav_poly.agent_radius = 18.0
	nav_poly.source_geometry_mode = NavigationPolygon.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nav_poly.parsed_geometry_type = NavigationPolygon.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_poly.parsed_collision_mask = 1 | 64
	nav_poly.add_outline(PackedVector2Array([Vector2.ZERO,Vector2(_bounds.x,0),_bounds,Vector2(0,_bounds.y)]))
	NavigationServer2D.parse_source_geometry_data(nav_poly,_static_nav,_nav_region)
	_nav_region.navigation_polygon = nav_poly
	for rect in _level_data.get("shortcuts",[]):
		var panel := BreakablePanel.new()
		panel.setup(rect,self)
		_map.add_child(panel)
		_shortcuts.append(panel)
	_update_passages()
	for rect in _level_data.glass_walls:
		var pane := Glass.new()
		pane.setup(rect,self)
		pane.z_index = 2
		_map.add_child(pane)
	for i in _level_data.doors.size():
		var d: Dictionary = _level_data.doors[i]
		var door := DOOR_SCENE.instantiate()
		door.position = d.pos
		door.z_index = 2
		door.locked = i in _level_data.gates
		door.setup(d.vertical,d.length,_palette.wall_trim,self)
		_map.add_child(door)
		_doors.append(door)
		door.passage_changed.connect(_schedule_passage_update)
		if door.locked:
			_gates.append(door)
	for w in _level_data.weapons:
		spawn_weapon_pickup(w.id,w.pos)
	for p in _level_data.get("terminals",[]):
		spawn_weapon_pickup("terminal",p)
	if run.mix==2:
		for p in _level_data.tapes:
			spawn_weapon_pickup("tape",p)
	if run.mix==3:
		for p in _level_data.panels:
			spawn_weapon_pickup("console",p)
	_total_clues = _level_data.clues.size()
	for c in _level_data.clues:
		var note := CLUE_SCENE.instantiate()
		note.position = c.pos
		note.z_index = 2
		_map.add_child(note)
		note.setup(c,self)
		if note.is_stash:
			_stash = note
	_player = PLAYER_SCENE.instantiate()
	_player.position = _level_data.player_spawn
	_player.setup(self)
	_map.add_child(_player)
	_player.weapon_changed.connect(_hud.set_weapon)
	_player.hp_changed.connect(_hud.set_hp)
	_player.damaged.connect(_hud.flash_damage)
	_player.prompt_changed.connect(_hud.set_prompt)
	_player.clue_inspected.connect(_on_clue_inspected)
	_player.player_died.connect(run.record_failure,CONNECT_ONE_SHOT)
	_player.player_died.connect(_hud.show_death)
	_spawn_cast()
	_fx_layer = Node2D.new()
	_fx_layer.z_index = 6
	_map.add_child(_fx_layer)
	_fx_layer.draw.connect(_draw_fx)

func _schedule_passage_update() -> void:
	if not _passages_dirty:
		_passages_dirty = true
		_update_passages.call_deferred()

func _update_passages() -> void:
	_passages_dirty = false
	if not is_inside_tree():
		return
	var geometry := NavigationMeshSourceGeometryData2D.new()
	geometry.merge(_static_nav)
	for panel in _shortcuts:
		if not panel.broken:
			var r := panel.bounds
			geometry.add_obstruction_outline(PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]))
	for door in _doors:
		if door._is_open:
			geometry.add_obstruction_outline(door.open_leaf_outline())
	var polygon := _nav_region.navigation_polygon
	NavigationServer2D.bake_from_source_geometry_data(polygon,geometry)
	_nav_region.navigation_polygon = polygon

func _spawn_cast() -> void:
	var cast: Array = _level_data.enemies.duplicate(true)
	_total_enemies = cast.size()
	_alive_enemies = _total_enemies
	var outer := _total_enemies-int(_level_data.last_group)
	var extra: Array[int] = []
	if run.mix==3:
		for offset in [1,2,0]:
			for i in range(offset,outer,3):
				if extra.size()<4 and not cast[i].get("armor",false):
					extra.append(i)
	if run.mix!=0:
		# Swap only outside the final group, keeping all positions in free space.
		for i in range(2,outer-1,2):
			if randi()%2:
				for key in ["type","weapon"]:
					var tmp = cast[i][key]
					cast[i][key] = cast[i+1][key]
					cast[i+1][key] = tmp
	for i in cast.size():
		var d: Dictionary = cast[i]
		var e := ENEMY_SCENE.instantiate()
		e.position = d.pos
		_map.add_child(e)
		e.setup(d.type,d.weapon,d.patrol,self,_player)
		e._base_angle = d.get("facing",e.rotation)
		e.rotation = e._base_angle
		e.sleeping = i>=outer
		if run.chapter==1 and i>0:
			e.sleeping = true
			e.hide()
			e.collision_layer = 0
		e.armor = d.get("armor",false) or i in extra
		if i==cast.size()-1:
			e.promote(_level_data.boss_hp)
			_boss = e
		elif run.chapter==6 and i in [_total_enemies-3,_total_enemies-2]:
			e.hide()
			e.collision_layer = 0
			e._nav_agent.avoidance_enabled = false
		e.died.connect(_on_enemy_died)
		_enemies.append(e)
	for guest in _level_data.civilians:
		var person := CIVILIAN.instantiate()
		person.position = guest.pos
		_map.add_child(person)
		person.setup(self,guest.refuge,_civilians.size())
		_civilians.append(person)

func _obstacle(r: Rect2,layer: int) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = r.get_center()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	var col := CollisionShape2D.new()
	col.shape = shape
	body.add_child(col)
	_nav_region.add_child(body)
	return body

func _create_prop(prop: Dictionary) -> void:
	var body := _obstacle(prop.rect,64)
	body.add_to_group("props")
	body.set_meta("furniture",prop.label)

func space() -> PhysicsDirectSpaceState2D:
	return _map.get_world_2d().direct_space_state

func _ray(a: Vector2,b: Vector2,mask: int) -> Dictionary:
	if a.is_equal_approx(b):
		return {}
	var q := PhysicsRayQueryParameters2D.create(a,b,mask)
	q.hit_from_inside = true
	return space().intersect_ray(q)

func _physics_process(delta: float) -> void:
	_studio_delay = maxf(0,_studio_delay-delta)
	if _parts:
		_update_parts(delta)
	if _shells:
		for i in range(_shells.size()-1,-1,-1):
			var shell := _shells[i]
			shell.age += delta
			if shell.age >= SHELL_TIME:
				_decal_layer.land_casing(shell)
				_shells.remove_at(i)
		_fx_layer.queue_redraw()
	if _transitioning or _player.is_dead:
		_forget_memory()
		return
	if _last_victim:
		register_combo_kill()
	if not run.entered and not _level_data.safe.has_point(_player.global_position):
		begin_combat()
	_comedown_left = maxf(0.0,_comedown_left-delta)
	if run.entered and not _exit_active:
		var was_rushing := run.rush>0.0
		run.tick(delta)
		if was_rushing and run.rush<=0.0:
			_comedown_left = COMEDOWN_TIME
		if run.pills_taken and run.chapter>=3:
			_update_memory(delta)
		if run.combo!=_combo:
			_combo = run.combo
			_hud.set_combo(_combo)
		if not run.pills_flushed and Input.is_action_just_pressed("rush"):
			_pending_rush = 0.20
		if _pending_rush>0:
			_pending_rush -= delta
			if run.activate():
				_pending_rush = 0
				_comedown_left = 0.0
				AudioSynth.play_sfx("clue")
		_update_finale(delta)
		AudioSynth.ambience(_in_hall(_player.global_position),run.rush>0,_player.hp==1,delta)
	if _exit_active:
		_exit_cold = minf(1.0,_exit_cold+delta*1.6)
		_forget_memory()
		if _exit_rect.has_point(_player.global_position):
			_show_results()

func _cold_grade() -> float:
	var base := 0.48 if run.pills_flushed else 0.0
	var after := smoothstep(0.0,1.0,_exit_cold)*(0.72 if run.pills_flushed else 0.46)
	return maxf(maxf(base,after),0.94*smoothstep(0.0,COMEDOWN_TIME,_comedown_left))

func _forget_memory() -> void:
	if _memory_left>0 or _memory_ripple>0:
		_memory_left = 0.0
		_memory_ripple = 0.0
		_fx_layer.queue_redraw()

func _memory_obscures_actor(point: Vector2) -> bool:
	# Don't cover a real person, even if they walk into the corner mid-effect.
	for unit in _enemies:
		if unit.visible and unit.collision_layer!=0 and unit.position.distance_squared_to(point)<42.0*42.0:
			return true
	for guest in _civilians:
		if guest.collision_layer!=0 and guest.position.distance_squared_to(point)<42.0*42.0:
			return true
	return false

func _update_memory(delta: float) -> void:
	if _memory_ripple>0:
		_memory_ripple = maxf(0.0,_memory_ripple-delta)
		_fx_layer.queue_redraw()
		return
	if _memory_left>0:
		if _memory_obscures_actor(_memory_position) or not Rect2(0,0,1280,720).has_point(_map.get_global_transform_with_canvas()*_memory_position):
			_forget_memory()
			return
		_memory_left = maxf(0.0,_memory_left-delta)
		if _player.position.distance_squared_to(_memory_position)<160.0*160.0 or _player.looking_at_memory(_memory_position):
			_memory_left = 0.0
			_memory_ripple = RIPPLE_TIME
			AudioSynth.play_sfx("gasp",0.03,-12)
		_fx_layer.queue_redraw()
		return
	_memory_delay -= delta
	if _memory_delay>0:
		return
	# Only scan the two authored corners a few times per second. No spawn,
	# physics body, navigation query, targeting or changes to the cast.
	_memory_delay = 0.20
	var points: Array = _level_data.memories
	var screen := _map.get_global_transform_with_canvas()
	for i in points.size():
		var n := (_memory_index+i)%points.size()
		var point: Vector2 = points[n]
		if not Rect2(54,88,1172,542).has_point(screen*point):
			continue
		if _player.position.distance_squared_to(point)<176.0*176.0 or _player.looking_at_memory(point) or _memory_obscures_actor(point):
			continue
		_memory_index = (n+1)%points.size()
		_memory_position = point
		_memory_left = MEMORY_TIME
		_memory_delay = 6.4-(run.chapter-3)*0.65
		AudioSynth.play_sfx("memory",0.015,-16)
		_fx_layer.queue_redraw()
		break

func begin_combat() -> void:
	if run.entered or _transitioning:
		return
	run.enter()
	AudioSynth.set_muffled(false)
	_hud.show_curator_toast("",0)

func _in_hall(pos: Vector2) -> bool:
	for room in _level_data.rooms:
		if room[0].has_point(pos):
			return room[1] in ["ТАНЦПОЛ","БАНКЕТ","ПАРКЕТ","ГАЛЕРЕЯ","МАСТЕРИНГ","ПАНОРАМА"]
	return false

func on_beat() -> bool:
	return run.chapter==2 and absf(_beat-roundf(_beat))<0.20

func _process(delta: float) -> void:
	var cold := _cold_grade()
	var needs_grade := GameState.prefs.lights or GameState.prefs.shadows or run.mono or run.mix==1 or cold>0
	if needs_grade!=_grade_active:
		_grade_active = needs_grade
		$Field.material = _grade if _grade_active else null
	if _hitstop>0.0:
		_hitstop = maxf(0,_hitstop-delta/Engine.time_scale)
		if _hitstop==0.0:
			Engine.time_scale = 1.0
	if surrender:
		_dawn += delta
		if _dawn>1.1 and AudioSynth._current_track!="sirens" and not GameState.closing:
			AudioSynth.play_music("sirens")
			AudioSynth.set_muffled(true)
		var wave := (0.37+0.28*sin(_dawn*5.3)) if GameState.prefs.lights else 0.18
		if _grade_active:
			_grade.set_shader_parameter("emergency",smoothstep(0.4,2.3,_dawn)*wave)
	if not _exit_active:
		_beat += delta*Campaign.BPM[run.chapter-1]/60.0
		if run.chapter==2:
			_beat = AudioSynth.sync_beats(_beat,Campaign.BPM[1])
	_explosion = maxf(0,_explosion-delta*9.0)
	_hit_confirm = maxf(0,_hit_confirm-delta*7.7)
	if _grade_active:
		_grade.set_shader_parameter("mono",run.mono)
		_grade.set_shader_parameter("blackout",run.mix==1 and not _exit_active)
		_grade.set_shader_parameter("shock",_player.shock_amount())
		_grade.set_shader_parameter("rush",smoothstep(0,0.4,run.rush) if not _exit_active and not run.pills_flushed else 0.0)
		_grade.set_shader_parameter("comedown",cold)
		_grade.set_shader_parameter("origin",_player.get_global_transform_with_canvas().origin/Vector2(1280,720))
		_grade.set_shader_parameter("impact",_explosion if GameState.prefs.lights else 0)
	_floor_layer.animate(_beat,_exit_active,GameState.prefs.lights,_player._camera.get_screen_center_position())
	for list in [_tracers,_sparks,_notices]:
		for i in range(list.size()-1,-1,-1):
			var fx: Dictionary = list[i]
			fx.life -= delta
			if fx.life<=0:
				list.remove_at(i)
			elif fx.has("velocity"):
				fx.pos += fx.velocity*delta
				fx.velocity *= exp(-7.0*delta)
	if not _tracers.is_empty() or not _sparks.is_empty() or not _parts.is_empty() or not _notices.is_empty() or _pulse>0.0:
		_fx_layer.queue_redraw()

func trigger_hitstop(duration: float,shake:=0.0) -> void:
	if shake>0 and is_instance_valid(_player):
		_player.add_shake(shake)
	_hitstop = maxf(_hitstop,duration)
	Engine.time_scale = 0.06

func warn_crowd(pos: Vector2,radius: float) -> void:
	if run.entered:
		for guest in _civilians:
			if guest.position.distance_squared_to(pos)<=radius*radius:
				guest.panic(pos)

func civilian_lost() -> void:
	run.combo = 0
	run.remaining = 0
	run.points -= 250
	_combo = 0
	_score = run.score() if _exit_active else run.points
	_hud.set_score(_score)
	_hud.set_combo(0)
	_hud.show_curator_toast("НЕ ТРОГАЙ ГРАЖДАНСКИХ  −250",1.8)

func emit_noise(pos: Vector2,radius: float) -> void:
	if not run.entered:
		return
	warn_crowd(pos,maxf(radius,280))
	if run.chapter==1:
		radius *= 1.45
	if run.chapter==2 and _in_hall(pos):
		radius *= 0.28 if on_beat() else 0.57
	dispatch_noise(pos,radius)

func _nearer(a: Node2D,b: Node2D,source: Vector2) -> bool:
	return a.position.distance_squared_to(source)<b.position.distance_squared_to(source)

func dispatch_noise(pos: Vector2,radius: float) -> void:
	# The triggering hit and its sound can arrive in the same physics tick.
	if _studio_delay>0:
		return
	var candidates := []
	for e in _enemies:
		if not e.sleeping and e.state in [e.State.PATROL,e.State.SEARCH,e.State.INVESTIGATE] and e.position.distance_squared_to(pos)<=radius*radius:
			candidates.append(e)
	candidates.sort_custom(_nearer.bind(pos))
	var sent := 0
	var watching := 0
	for e in candidates:
		if sent<3:
			# Test hearing against the sound itself, then offset only the destination.
			e.hear_noise(pos,radius)
			if e.state==e.State.INVESTIGATE and e._target_pos==pos:
				var offset := Vector2.from_angle(sent*TAU/3)*31
				if _ray(pos,pos+offset,1|8|32|64).is_empty():
					e._target_pos = pos+offset
					e._target(e._target_pos)
				sent += 1
		elif e.state==e.State.PATROL and e.can_watch_noise(pos,radius):
			e.watch(pos,2.8)
			watching += 1
			if watching==3:
				break

func _studio_response(source: Vector2) -> void:
	var wave := _enemies.slice(1,_total_enemies-int(_level_data.last_group))
	for unit in wave:
		_reserve(unit)
	wave.sort_custom(_nearer.bind(source))
	_studio_delay = 0.85
	for i in wave.size():
		var unit = wave[i]
		if i<2:
			unit.investigate(source+Vector2(0,-29 if i==0 else 29))
			unit._ai_boot_delay = 0.32 if i==0 else 0.76
		else:
			var room: Rect2 = _level_data.rooms[3][0]
			var door = _doors[3] if room.has_point(unit.position) else _doors[0 if unit.position.y<400 else 1]
			unit.watch(door.get_frame_center(),4.0)

func spawn_blood(pos: Vector2,dir: Vector2,amount:=18,pool_r:=16.0) -> void:
	_decal_layer.add_blood_splatter(pos,dir,amount,pool_r)

func glass_broken(center: Vector2,rect_size: Vector2,hit_dir: Vector2) -> void:
	_decal_layer.add_glass_shards(center,rect_size,hit_dir)
	emit_noise(center,300.0)
	var axis := Vector2.RIGHT if rect_size.x>rect_size.y else Vector2.DOWN
	for i in range(-2,3):
		spark(center+axis*maxf(rect_size.x,rect_size.y)*i*0.18,hit_dir,6,Color("9BEEFF"))
	trigger_hitstop(0.021,2.8)

func spawn_weapon_pickup(id: String,pos: Vector2,ammo: int=-99) -> Node2D:
	var item := WEAPON_SCENE.instantiate()
	item.global_position = pos
	item.z_index = 2
	_map.add_child(item)
	item.setup(id,ammo,self)
	return item

func spawn_thrown_weapon(id: String,pos: Vector2,dir: Vector2,ammo: int=-99) -> void:
	var item := spawn_weapon_pickup(id,pos,ammo)
	item.launch(dir,900.0,true)

func drop_weapon_from_enemy(id: String,pos: Vector2,ammo: int=-99) -> void:
	spawn_weapon_pickup(id,pos,ammo)

func footstep(actor: Node2D) -> void:
	_side *= -1
	var v: Vector2 = actor.velocity.normalized()
	var pos: Vector2 = actor.global_position+v.orthogonal()*_side*7
	var wet := _decal_layer.mark(pos,v.angle(),_wet)
	_wet = 6 if wet else maxi(0,_wet-1)
	var step := "wood" if run.chapter in [1,4] and _in_hall(pos) else "tile"
	AudioSynth.play_sfx("splash" if _wet>0 else step,0.14,-13 if run.entered else -8)

func fire_gun_ray(muzzle: Vector2,dir: Vector2,w_data: Dictionary,from_player: bool) -> void:
	AudioSynth.play_sfx(w_data.sfx,0.05,-0.6 if from_player else -4.0)
	var pellets: int = w_data.get("pellets",1)
	var spread := deg_to_rad(float(w_data.get("spread_deg",3)))
	var max_range: float = w_data.range
	var target_mask: int = (_player.aim_mask() | 128) if from_player else (1 | 8 | 32 | 2)
	_shells.append(_decal_layer.launch_casing(muzzle,dir))
	_explosion = maxf(_explosion,1.0 if pellets>1 else 0.58 if from_player else 0.25)
	for i in pellets:
		var p_dir := dir.rotated(randf_range(-spread,spread)).normalized()
		var end_pos := muzzle+p_dir*max_range
		var excluded: Array[RID] = []
		var pierce := from_player and "duet" in run.perks
		# Always start at the actor's centre, even with a wall at point blank.
		# The visible flash is pushed forward, the collision query is not.
		while true:
			var q := PhysicsRayQueryParameters2D.create(muzzle,end_pos,target_mask,excluded)
			q.collide_with_areas = (target_mask & ClueNote.LOCK_LAYER)!=0
			q.hit_from_inside = true
			var hit := space().intersect_ray(q)
			if hit.is_empty():
				break
			var collider: Object = hit.collider
			if collider.is_in_group("civilians"):
				excluded.append(hit.rid)
				collider.struck(p_dir)
				continue
			if collider.has_method("shatter"):
				excluded.append(hit["rid"])
				collider.shatter(p_dir)
				continue
			if collider==_stash:
				_stash.unlock(true)
			elif from_player and collider is BreakablePanel and collider.accepts_shot(w_data.id,muzzle.distance_to(hit.position)):
				collider.breach(p_dir)
			elif from_player and collider.has_method("take_hit"):
				var killed: bool = collider.take_hit(w_data.damage,p_dir,false,"gun")
				if killed:
					register_combo_kill("gun")
					trigger_hitstop(0.032,4.5)
				if pierce and not collider.boss:
					excluded.append(hit.rid)
					pierce = false
					continue
			elif not from_player and collider.has_method("take_damage"):
				collider.take_damage(1,p_dir)
			else:
				spark(hit.position,hit.normal if hit.normal!=Vector2.ZERO else -p_dir,5 if pellets>1 else 9)
				if collider.has_meta("door_root"):
					collider.get_meta("door_root").kick_open(p_dir,from_player,true)
			end_pos = hit.position
			break
		var flash := muzzle+p_dir*minf(34,muzzle.distance_to(end_pos))
		_tracers.append({"from":flash,"to":end_pos,"dir":p_dir,"hero":from_player,"life":0.083,"size":1.4 if pellets>1 else 2.2,"flare":i==0})
	_fx_layer.queue_redraw()

func spark(at: Vector2,dir: Vector2,count: int,tint:=Color("FFD598")) -> void:
	for i in count:
		if _sparks.size()>=256:
			_sparks.pop_front()
		var motion := dir.rotated(_rng.randf_range(-1.13,1.13))*_rng.randf_range(96,423)
		_sparks.append({"pos":at,"velocity":motion,"life":_rng.randf_range(0.08,0.30),"tint":tint})

func scatter_parts(pos: Vector2,dir: Vector2,tint: Color) -> void:
	for k in 2:
		var v := dir.rotated(_rng.randf_range(0.33,1.49)*(1 if k else -1))*_rng.randf_range(184,306)
		_parts.append({"pos":pos,"velocity":v,"angle":dir.angle(),"spin":_rng.randf_range(-12,13),"age":0.0,"leg":k==1,"color":tint if k==0 else Color("40344B")})

func _update_parts(delta: float) -> void:
	for i in range(_parts.size()-1,-1,-1):
		var part: Dictionary = _parts[i]
		var prev: Vector2 = part.pos
		var next: Vector2 = prev+part.velocity*delta
		var hit := _ray(prev,next,1|8|32|64)
		if hit:
			part.pos = hit.position+hit.normal*2
			part.velocity = (part.velocity as Vector2).bounce(hit.normal)*0.41 if hit.normal!=Vector2.ZERO else Vector2.ZERO
		else:
			part.pos = next
		part.velocity *= exp(-delta*3.0)
		part.angle += delta*part.spin
		var t := int(part.age*11)
		part.age += delta
		if int(part.age*11)!=t and part.age<0.43:
			spawn_blood(part.pos,part.velocity.normalized(),3,3)
		if part.age>0.54:
			_decal_layer.settle(part)
			spawn_blood(part.pos,Vector2.ZERO,5,8)
			_parts.remove_at(i)

func _draw_fx() -> void:
	var c := _fx_layer
	if _memory_left>0:
		var fade := minf(1.0,minf(MEMORY_TIME-_memory_left,_memory_left)*3.8)
		Ink.sister_memory(c,_memory_position,_memory_position.angle_to_point(_player.position),fade,_memory_left)
	elif _memory_ripple>0:
		Ink.memory_ripple(c,_memory_position,1.0-_memory_ripple/RIPPLE_TIME)
	for shell in _shells:
		var u: float = shell.age/SHELL_TIME
		var floor_pos: Vector2 = shell.start.lerp(shell.end_pos,u*(2.0-u))
		var height := 16*sin(PI*u/0.68) if u<0.68 else 4*sin(PI*(u-0.68)/0.32)
		var pos := floor_pos+Vector2.UP*height
		var axis := Vector2.from_angle(shell.rot+TAU*2*u)*4
		c.draw_line(floor_pos-axis,floor_pos+axis,Color("100B1A88"),3)
		c.draw_line(pos-axis,pos+axis,Color("572535"),5)
		c.draw_line(pos-axis,pos+axis,Color("FFB542"),3)
		c.draw_circle(pos+axis,1.8,Color("FFF4BC"))
	for t in _tracers:
		var a := clampf(t.life/0.083,0.0,1.0)
		var tint := Color("FFE3A5") if t.hero else Color("FF627B")
		c.draw_line(t.from,t.to,Color(tint,a*0.22),t.size*3)
		c.draw_line(t.from,t.to,Color(tint,a),t.size)
		if t.flare and a>0.02 and not t.dir.is_zero_approx():
			c.draw_circle(t.from,30*a,Color(tint,0.17*a))
			c.draw_circle(t.from,11*a,Color(tint,0.77*a))
			var v: Vector2 = t.dir*10*a
			var pt: Vector2 = t.from
			c.draw_colored_polygon(PackedVector2Array([pt-v.orthogonal(),pt+v*2.7,pt+v.orthogonal(),pt-v*0.75]),Color("FFFFDF",a))
	for fragment in _sparks:
		var p: Vector2 = fragment.pos
		c.draw_line(p,p-fragment.velocity*0.035,Color(fragment.tint,minf(1,fragment.life*7)),2.6)
	for part in _parts:
		c.draw_circle(part.pos,7,Color("140D2494"))
		Decals.draw_piece(c,part,absf(sin(part.age*10))*maxf(0,23-42*part.age))
	if _pulse>0:
		_draw_alert(c)
	for fx in _notices:
		var alpha := minf(1,fx.life*3.1)
		var at: Vector2 = fx.pos
		c.draw_string(Decor.FONT,at+Vector2(-70,3),fx.text,HORIZONTAL_ALIGNMENT_CENTER,140,16,Color("0D0918",alpha))
		c.draw_string(Decor.FONT,at-Vector2(70,0),fx.text,HORIZONTAL_ALIGNMENT_CENTER,140,16,Color("FFECA8",alpha))

func _draw_alert(c: Node2D) -> void:
	var h := Color("F82F66")
	var u := Color("FFD178")
	var amount := _pulse/_pulse_start
	var outer := Color("EF163B36")
	if run.chapter in [2,3]:
		for i in (2 if run.chapter==3 else 1):
			var horizontal := _phase==1 if run.chapter==2 else i==0
			var half := Vector2(184,41) if horizontal else Vector2(41,184)
			c.draw_rect(Rect2(_danger-half,half*2),outer)
			c.draw_rect(Rect2(_danger-half,half*2),h,false,3)
			half[1 if horizontal else 0] *= amount
			c.draw_rect(Rect2(_danger-half,half*2),u,false,2)
	elif run.chapter==4:
		c.draw_arc(_danger,84,0,TAU,48,outer,88)
		c.draw_arc(_danger,40,0,TAU,32,u,3)
		c.draw_arc(_danger,128,0,TAU,56,h,3)
		c.draw_arc(_danger,40.0+88.0*amount,0,TAU,48,u,2)
	else:
		c.draw_circle(_danger,82,outer)
		c.draw_arc(_danger,82,0,TAU,48,h,3)
		c.draw_arc(_danger,82*amount,0,TAU,48,u,2)

func start_finale() -> void:
	if _alarm>=0 or _boss.state==_boss.State.DEAD:
		return
	_alarm = [12.0,14.0,16.0,15.0,18.0,20.0][run.chapter-1]
	AudioSynth.play_sfx("alert")
	_hud.show_curator_toast(Campaign.TARGETS[run.chapter-1]+" стирает копию. Останови его.",1.85)

func boss_waypoint(pos: Vector2) -> Vector2:
	var goals: Array = _level_data.goals
	var hero := _player.global_position
	var dest: Vector2 = goals[0] if hero.distance_to(goals[0])>hero.distance_to(goals[1]) else goals[1]
	return dest if pos.distance_to(dest)>24 else pos

func _reserve(guard: CharacterBody2D) -> void:
	if not guard.sleeping:
		return
	# Rin can slip past reception and trigger the alarm from the studio.
	if run.chapter==1 and not _final_open and guard.position.distance_to(_player.position)<240:
		for post: Vector2 in _level_data.reserve_posts:
			if post.distance_to(_player.position)>=240 and not _enemies.any(func(e): return e.position.distance_to(post)<36):
				guard.position = post
				guard.patrol_points[0] = post
				break
	elif guard.patrol_points.size()>1 and guard.global_position.distance_to(_player.global_position)<54.0:
		guard.position = guard.patrol_points[1]
	guard.sleeping = false
	guard.show()
	guard.collision_layer = 4
	guard._nav_agent.avoidance_enabled = true
	if run.chapter==1:
		if _final_open:
			guard.watch(_player.position,3.0)
		return
	guard._stagger = 0.53
	guard.hear_noise(_player.global_position,2400.0)
	spark(guard.global_position,Vector2.UP,9)
	AudioSynth.play_sfx("door_kick")

func boss_hit(actor: CharacterBody2D) -> void:
	start_finale()
	if _phase>=2 or actor._hp>ceili(actor.max_health*(2-_phase)/3.0):
		return
	_phase += 1
	actor._shield = 1.22
	actor._attack_cooldown = 0.26
	actor._warn = 0
	_pulse_start = 1.09
	_danger = _player.global_position
	AudioSynth.play_sfx("alert")
	match run.chapter:
		3:
			_pulse_start = 1.33
			if _alive_enemies>1:
				actor._shield = 1.82
		4:
			for e in _enemies:
				if e.enemy_type=="sponsor":
					e.panic()
		5: _echo = true
		6:
			_reserve(_enemies[_total_enemies-4+_phase])
			_hud.show_curator_toast("Личная охрана   /   "+("Левый лифт" if _phase==1 else "Правый лифт"),1.35)
	_pulse = _pulse_start

func danger_hit(v: Vector2) -> bool:
	if not _ray(_danger,_player.global_position,1|8).is_empty():
		return false
	var horizontal := absf(v.x)<184 and absf(v.y)<41
	var vertical := absf(v.y)<184 and absf(v.x)<41
	match run.chapter:
		2: return horizontal if _phase==1 else vertical
		3: return horizontal or vertical
		4: return v.length()>=40 and v.length()<128
	return v.length()<82

func _update_finale(delta: float) -> void:
	if _alarm>0:
		_alarm = maxf(0,_alarm-delta)
		if _alarm==0:
			_hud.show_curator_toast("Копия стёрта. Улики остались на месте.")
	if _pulse>0:
		_pulse = maxf(0,_pulse-delta)
		if _pulse==0:
			var offset := _player.global_position-_danger
			AudioSynth.play_sfx("thump")
			spark(_danger,Vector2.UP,21)
			if danger_hit(offset):
				_player.take_damage(1,offset.normalized())
			if _echo:
				_echo = false
				_pulse_start = 0.92
				_pulse = _pulse_start
				_danger = _player.global_position
				AudioSynth.play_sfx("alert")

func _check_access() -> void:
	if _final_open or _alive_enemies>int(_level_data.last_group):
		return
	if run.terminals<_level_data.get("terminals",[]).size():
		_hud.show_curator_toast("Восстанови обе дорожки в аппаратных" if run.chapter==5 else "Найди оба терминала с делом сестры")
		return
	if run.mix==3 and run.consoles<2:
		_hud.show_curator_toast("Включи оба пульта, отмеченных жёлтым на карте")
		return
	_final_open = true
	for gate in _gates:
		gate.unlock()
	for e in _enemies:
		if run.chapter==1 and e.sleeping:
			_reserve(e)
		elif e.visible:
			e.sleeping = false
	AudioSynth.play_sfx("door_kick",0,-3)
	_hud.show_curator_toast(["Кабинет менеджера открыт","VIP-зал открыт","Кабинет директора открыт","Патрон ждёт в приёмной","Мастеринг открыт","Кабинет владельца открыт"][run.chapter-1],2.4)

func use_objective(item: Node2D) -> void:
	if item.is_queued_for_deletion():
		return
	match item.weapon_id:
		"console":
			run.consoles += 1
			_hud.show_curator_toast("Свет включён   /   Пульт %d из 2"%run.consoles,1.45)
		"tape":
			run.tapes += 1
			_hud.show_curator_toast("Демо сестры   /   Кассета %d из 3"%run.tapes,1.45)
		"terminal":
			run.terminals += 1
			_hud.show_curator_toast(("Дело №14-Б" if run.chapter==3 else "Дубль 07")+"    /    %d из 2"%run.terminals,2.0)
		_: return
	item.queue_free()
	run.rhythm(2)
	AudioSynth.play_sfx("memory" if item.weapon_id=="tape" else "sms",0,-3)
	_check_access()

func register_combo_kill(style: String="gun") -> void:
	if not _last_victim or run.settled:
		return
	var victim := _last_victim
	_last_victim = null
	var pay := run.register_kill(style,victim.boss)
	var text := "+$%d"%pay
	if on_beat():
		run.beat_kills += 1
		run.rhythm()
		run.points += 60
		text += "  В ТАКТ +60"
	if run.combo>=2 and "encore" in run.perks and LevelData.WEAPONS[_player.weapon_id].type=="gun":
		_player.ammo = mini(_player.ammo+1,LevelData.WEAPONS[_player.weapon_id].ammo)
		_hud.set_weapon(_player.weapon_id,_player.ammo)
	_notices.append({"pos":victim.position+Vector2.UP*29,"velocity":Vector2.UP*188,"life":0.72,"text":text})
	_hit_confirm = 1.0
	_combo = run.combo
	_max_combo = maxi(_max_combo,_combo)
	_score = run.score() if _exit_active else run.points
	_hud.set_combo(_combo)
	_hud.set_score(_score)
	if _exit_active:
		if run.rush>0:
			_comedown_left = COMEDOWN_TIME
		run.clear_stage()

func on_wound() -> void:
	var lost := run.wounded()
	_combo = 0
	_hud.set_combo(0)
	if lost>0:
		_hud.show_curator_toast("Ставка потеряна    −$%d"%lost,1.3)

func _on_enemy_died(enemy: Node2D) -> void:
	if not run.entered:
		begin_combat()
	if _last_victim:
		register_combo_kill()
	_last_victim = enemy
	_alive_enemies = maxi(0,_alive_enemies-1)
	_hud.set_enemies_remaining(_alive_enemies,_total_enemies)
	if run.chapter==1 and enemy==_enemies[0]:
		AudioSynth.play_sfx("alert")
		_hud.show_curator_toast("Тревога! Охрана бежит из зала и гримёрки.",2.6)
		warn_crowd(enemy.position,2400.0)
		_studio_response(enemy.position)
	var found_code := enemy==_boss and _stash!=null and not _stash.unlocked
	if enemy==_boss:
		has_stash_code = _stash!=null
		_pulse = 0.0
		_echo = false
		run.papers = _alarm!=0
		_alarm = -1
		for unit in _enemies:
			if unit.sleeping:
				_reserve(unit)
	_check_access()
	if not _alive_enemies and not _exit_active:
		_exit_active = true
		_forget_memory()
		_clear_time = run.elapsed
		AudioSynth.stop_music()
		if run.chapter==6:
			surrender = true
			_player.lay_down()
			AudioSynth.play_sfx("tile",0,-4)
			_hud.show_curator_toast("Найден код от тайника. Снизу слышны шаги." if found_code else "Снизу слышны шаги. Вернись к выходу.",4.0)
		else:
			AudioSynth.play_sfx("stage_clear")
			_hud.show_curator_toast("Найден код от тайника. Проверь улики и вернись к выходу." if found_code else "Тишина. Проверь улики и вернись к выходу.",4.0)
	elif found_code:
		_hud.show_curator_toast("Найден код от тайника",2.4)

func _on_clue_inspected(data: Dictionary) -> void:
	_found_clues = 0
	for clue in get_tree().get_nodes_in_group("clues"):
		if clue.collected:
			_found_clues += 1
	run.clues = _found_clues
	_hud.set_clues_count(_found_clues,_total_clues)
	if _exit_active:
		_score = run.score()
		_hud.set_score(_score)
	_hud.show_clue_modal(data)

func _show_results() -> void:
	if _transitioning:
		return
	if _last_victim:
		register_combo_kill()
	_transitioning = true
	Engine.time_scale = 1
	_hitstop = 0
	run.finish()
	_score = run.score()
	AudioSynth.stop_music()
	AudioSynth.play_sfx("payout",0,-5)
	_hud.show_scorecard(_score,run.rank_letter(),_clear_time,_max_combo,_found_clues,_total_clues)

func _on_scorecard_continued() -> void:
	if _transitioning and run.settled:
		GameState.play_cutscene(_level_data.next_cutscene)

func _go_to_menu() -> void:
	_transitioning = true
	GameState.go_to_main_menu()

func _restart_level() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	Engine.time_scale = 1
	get_tree().paused = false
	GameState.prepare_run(GameState.current_level_index)
	get_tree().reload_current_scene()
