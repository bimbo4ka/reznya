extends Node2D

const Campaign := preload("res://scripts/pink_step/campaign.gd")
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
const Run := preload("res://scripts/pink_step/run.gd")
const Ink := preload("res://scripts/entities/character_ink.gd")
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
var floor_index := 0
var stairs: Array = []
var downstairs_left := 0
var _total_clues := 0
var _found_clues := 0
var _combo := 0
var _max_combo := 0
var _score := 0
var _clear_time := 0.0
var _stop_after_hit := false
var _hitstop := 0.0
var _light_time := 0.0
var _bullets: Array[Dictionary] = []
var _pages: Array[Dictionary] = []
var _reactive: Array[Dictionary] = []
var _flashes: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _parts: Array[Dictionary] = []
var _shells: Array[Dictionary] = []
const SHELL_TIME := 0.46
var _wet := 0
var _side := 1
var _rng := RandomNumberGenerator.new()
var _final_open := false
var _boss: CharacterBody2D
var _studio_delay := 0.0
var _last_victim: CharacterBody2D
var _hit_confirm := 0.0
var _explosion := 0.0
var _grade_active := true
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
	floor_index = GameState.current_floor_index
	if (floor_index==0 and GameState.run.entered) or GameState.run.settled or GameState.run.chapter!=GameState.current_level_index+1:
		GameState.prepare_run(GameState.current_level_index)
	run = GameState.run
	_level_data = GameState.get_current_level_data()
	_bounds = _level_data.bounds
	stairs = _level_data.get("stairs",[])
	_palette = _level_data.palette
	_exit_rect = _level_data.exit_rect
	_hud.restart_requested.connect(_restart_level)
	_hud.menu_requested.connect(_go_to_menu)
	_hud.scorecard_continued.connect(_on_scorecard_continued)
	_hud.pause_toggled.connect(_on_pause)
	_build_level()
	AudioSynth.play_music(_level_data.music)
	AudioSynth.set_muffled(not run.entered)
	_hud.setup(self)
	_hud.set_level_info(_level_data.code,_level_data.name)
	_combo = run.combo
	_max_combo = run.peak
	_hud.set_combo(_combo)
	_hud.set_enemies_remaining(_alive_enemies,_total_enemies)
	_hud.set_clues_count(_found_clues,_total_clues)
	_hud.set_hp(_player.hp,_player.MAX_HP)
	_hud.set_weapon(_player.weapon_id,_player.ammo)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	AudioSynth.shock(0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_pause(open: bool) -> void:
	if not open:
		_player.release_required()
	if not _exit_active:
		AudioSynth.set_muffled(open or not run.entered)

func _build_level() -> void:
	_floor_layer = Decor.new()
	_floor_layer.init(_level_data)
	PaintCache.new().mount(_map,_floor_layer,_bounds,Vector2(950,525),-4)
	_floor_layer.live.z_index = -3
	_map.add_child(_floor_layer.live)
	_floor_layer.wall_caps.z_index = -2
	_map.add_child(_floor_layer.wall_caps)
	_decal_layer = Decals.new()
	_decal_layer.field = _map
	PaintCache.new().mount(_map,_decal_layer,_bounds,Vector2(50,50),-1,true)
	_nav_region = NavigationRegion2D.new()
	_map.add_child(_nav_region)
	for r in _level_data.walls:
		_obstacle(r,1)
	for prop in _level_data.props:
		if prop.get("solid",true):
			_create_prop(prop)
		if prop.label in ["СТОЛ","АРХИВ","РЕСЕПШН","ПУЛЬТ","СЕРВЕР","ЗЕРКАЛО","ГРИМЁРКА"]:
			_reactive.append({"rect":prop.rect,"paper":prop.label in ["СТОЛ","АРХИВ","РЕСЕПШН"],"ready":0.0})
	# Doors open on approach and never become obstacles again.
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
		if door.locked:
			_gates.append(door)
	var checkpoint := GameState.floor_checkpoint
	if floor_index==1:
		_floor_layer.stairs_open = true
		for item in checkpoint.items:
			spawn_weapon_pickup(item.id,item.pos,item.ammo)
		_found_clues = run.clues
	else:
		for w in _level_data.weapons:
			spawn_weapon_pickup(w.id,w.pos,{"pistol":4,"shotgun":2,"smg":8}.get(w.id,-99))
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
		if floor_index==1 and c.id in checkpoint.pages:
			note.collected = true
			note.unlocked = true
			note.collision_layer = 16
		if note.is_stash:
			_stash = note
			if floor_index==1 and checkpoint.stash_open:
				note.unlocked = true
				note.collision_layer = 16
	_player = PLAYER_SCENE.instantiate()
	_player.position = stairs[1] if floor_index==1 else _level_data.player_spawn
	if floor_index==1:
		_player.weapon_id = checkpoint.weapon_id
		_player.ammo = checkpoint.ammo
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
				if extra.size()<4 and cast[i].type not in ["dog","heavy"] and not cast[i].get("armor",false):
					extra.append(i)
	if run.mix!=0:
		# Swap only outside the final group, keeping all positions in free space.
		for i in range(2,outer-1,2):
			if cast[i].type in ["dog","heavy"] or cast[i+1].type in ["dog","heavy"]:
				continue
			if randi()%2:
				for key in ["type","weapon"]:
					var tmp = cast[i][key]
					cast[i][key] = cast[i+1][key]
					cast[i+1][key] = tmp
	for i in cast.size():
		var d: Dictionary = cast[i]
		if floor_index==1 and not same_floor(d.pos):
			_alive_enemies -= 1
			continue
		var e := ENEMY_SCENE.instantiate()
		e.position = d.pos
		if stairs and not _level_data.upstairs.has_point(d.pos):
			downstairs_left += 1
		_map.add_child(e)
		e.setup(d.type,d.weapon,d.patrol,self,_player)
		e._base_angle = d.get("facing",e.rotation)
		e.duty = d.get("duty","")
		e._look_t = fmod(i*2.4,TAU)
		e.rotation = e._base_angle
		e.sleeping = i>=outer
		if run.chapter==1 and i>0:
			e.sleeping = true
			e.hide()
			e.collision_layer = 0
		e.armor = d.type not in ["dog","heavy"] and (d.get("armor",false) or i in extra)
		if i==cast.size()-1:
			e.promote(_level_data.boss_hp)
			_boss = e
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
				AudioSynth.play_sfx("casing",0.15,-15)
				_shells.remove_at(i)
		_fx_layer.queue_redraw()
	if _transitioning or _player.is_dead:
		_forget_memory()
		return
	if _bullets:
		_update_bullets(delta)
		if _player.is_dead:
			return
	if _last_victim:
		register_combo_kill()
	if not run.entered and not _level_data.safe.has_point(_player.global_position):
		begin_combat()
	if run.entered and not _exit_active:
		run.tick(delta)
		if run.pills_taken and run.chapter>=3:
			_update_memory(delta)
		if run.combo!=_combo:
			_combo = run.combo
			_hud.set_combo(_combo)
		AudioSynth.ambience(_in_hall(_player.global_position),false,delta)
	if _exit_active:
		_exit_cold = minf(1.0,_exit_cold+delta*1.6)
		_forget_memory()
		if _exit_rect.has_point(_player.global_position):
			_show_results()

func _cold_grade() -> float:
	var base := 0.48 if run.pills_flushed else 0.0
	var after := smoothstep(0.0,1.0,_exit_cold)*(0.72 if run.pills_flushed else 0.46)
	return maxf(base,after)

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
			if _stop_after_hit:
				_stop_after_hit = false
				AudioSynth.stop_music()
	if surrender:
		_dawn += delta
		if _dawn>1.1 and AudioSynth._current_track!="sirens" and not GameState.closing:
			AudioSynth.play_music("sirens")
			AudioSynth.set_muffled(true)
		var wave := (0.37+0.28*sin(_dawn*5.3)) if GameState.prefs.lights else 0.18
		if _grade_active:
			_grade.set_shader_parameter("emergency",smoothstep(0.4,2.3,_dawn)*wave)
	_light_time += delta
	_explosion = maxf(0,_explosion-delta*9.0)
	_hit_confirm = maxf(0,_hit_confirm-delta*7.7)
	if _grade_active:
		_grade.set_shader_parameter("mono",run.mono)
		_grade.set_shader_parameter("blackout",run.mix==1 and not _exit_active)
		_grade.set_shader_parameter("comedown",cold)
		_grade.set_shader_parameter("origin",_player.get_global_transform_with_canvas().origin/Vector2(1280,720))
		_grade.set_shader_parameter("impact",_explosion if GameState.prefs.lights else 0)
	_floor_layer.animate(_light_time,_exit_active,GameState.prefs.lights,_player._camera.get_screen_center_position(),_player.position)
	if _pages or _flashes or _sparks:
		_fx_layer.queue_redraw()
	for i in range(_pages.size()-1,-1,-1):
		var sheet := _pages[i]
		sheet.u += delta*1.45
		if sheet.u>=1:
			_decal_layer.land_page(sheet.end,sheet.spin)
			_pages.remove_at(i)
	for list in [_flashes,_sparks]:
		for i in range(list.size()-1,-1,-1):
			var fx: Dictionary = list[i]
			fx.life -= delta
			if fx.life<=0:
				list.remove_at(i)
			elif fx.has("velocity"):
				fx.pos += fx.velocity*delta
				fx.velocity *= exp(-7.0*delta)
	if _parts:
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
	_combo = 0
	_hud.set_combo(0)
	_hud.show_curator_toast("Пострадал мирный житель · Комбо прервано",1.8)

func emit_noise(pos: Vector2,radius: float) -> void:
	if not run.entered:
		return
	warn_crowd(pos,maxf(radius,280))
	if run.chapter==1:
		radius *= 1.45
	dispatch_noise(pos,radius)

func _nearer(a: Node2D,b: Node2D,source: Vector2) -> bool:
	return a.position.distance_squared_to(source)<b.position.distance_squared_to(source)

func same_floor(pos: Vector2) -> bool:
	return stairs.is_empty() or _level_data.upstairs.has_point(pos)==(floor_index==1)

func near_stairs() -> bool:
	return stairs and _player.position.distance_to(stairs[floor_index])<=53.0

func _save_landing() -> void:
	if _last_victim:
		register_combo_kill()
	var checkpoint := run.snapshot_floor()
	checkpoint.weapon_id = _player.weapon_id
	checkpoint.ammo = _player.ammo
	checkpoint.journal = GameState.discovered_clues.duplicate(true)
	checkpoint.pages = []
	checkpoint.stash_open = _stash!=null and _stash.unlocked
	for note in get_tree().get_nodes_in_group("clues"):
		if note.collected:
			checkpoint.pages.append(note.clue_data.id)
	checkpoint.items = []
	for item in get_tree().get_nodes_in_group("pickups"):
		if not item.is_queued_for_deletion():
			checkpoint.items.append({"id":item.weapon_id,"pos":item.position,"ammo":item.ammo})
	GameState.floor_checkpoint = checkpoint
	GameState.current_floor_index = 1

func use_stairs() -> void:
	if downstairs_left or not near_stairs():
		return
	if floor_index==0 and GameState.floor_checkpoint.is_empty():
		_save_landing()
		_stop_after_hit = false
		AudioSynth.play_music(_level_data.music)
	floor_index = 1-floor_index
	_forget_memory()
	_player.position = stairs[floor_index]
	_player.velocity = Vector2.ZERO
	_player._aim_offset = Vector2.ZERO
	_player._camera.offset = Vector2.ZERO
	_player._camera.reset_smoothing()
	_player._camera.force_update_scroll()
	_hud.show_curator_toast("Этаж %d   /   %s"%[floor_index+1,_level_data.name],1.2)
	AudioSynth.play_sfx("tile")

func dispatch_noise(pos: Vector2,radius: float) -> void:
	# The triggering hit and its sound can arrive in the same physics tick.
	if _studio_delay>0:
		return
	var candidates := []
	var above: bool = stairs and _level_data.upstairs.has_point(pos)
	var relay: bool = stairs and not above and pos.distance_to(stairs[0])<=minf(140,radius)
	for e in _enemies:
		if stairs and _level_data.upstairs.has_point(e.position)!=above:
			if relay and not e.sleeping and e.state==e.State.PATROL and e.position.distance_to(stairs[1])<320:
				e.watch(stairs[1],3.5)
			continue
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

# Pick the noisy threshold, not a random door in an adjacent room.
func alert_door(at: Vector2):
	var best := 118.0
	var result
	for door in _doors:
		var center: Vector2 = door.get_frame_center()
		var d := at.distance_to(center)
		if d<best and not door.locked and _ray(at,center,1).is_empty():
			result = door
			best = d
	return result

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
	var cap: int = {"shotgun":2,"pistol":4,"smg":8}.get(id,-1)
	if cap>0:
		ammo = cap if ammo==-99 else clampi(ammo,0,cap)
	spawn_weapon_pickup(id,pos,ammo)

func footstep(actor: Node2D) -> void:
	_side *= -1
	var v: Vector2 = actor.velocity.normalized()
	var pos: Vector2 = actor.global_position+v.orthogonal()*_side*7
	var wet := _decal_layer.mark(pos,v.angle(),_wet)
	_wet = 6 if wet else maxi(0,_wet-1)
	var step := "wood" if run.chapter in [1,4] and _in_hall(pos) else "tile"
	AudioSynth.play_sfx("splash" if _wet>0 else step,0.14,-13 if run.entered else -8)

func fire_gun(muzzle: Vector2,dir: Vector2,w_data: Dictionary,from_player: bool) -> void:
	AudioSynth.play_sfx(w_data.sfx,0.05,-0.6 if from_player else -4.0)
	var pellets: int = w_data.get("pellets",1)
	var spread := deg_to_rad(float(w_data.get("spread_deg",3)))
	var max_range: float = w_data.range
	var target_mask := (1|4|8|32|128) if from_player else (1|8|32|2)
	if from_player and w_data.id=="shotgun":
		target_mask |= ClueNote.LOCK_LAYER
	_shells.append(_decal_layer.launch_casing(muzzle,dir))
	_explosion = maxf(_explosion,1.0 if pellets>1 else 0.58 if from_player else 0.25)
	for i in pellets:
		var p_dir := dir.rotated(randf_range(-spread,spread)).normalized()
		var excluded: Array[RID] = []
		_bullets.append({
			"pos":muzzle,"dir":p_dir,"remaining":max_range,"distance":0.0,
			"speed":1600.0 if from_player else 1400.0,
			"hero":from_player,"weapon":w_data,"mask":target_mask,"excluded":excluded,
			"pierce":from_player and "duet" in run.perks
		})
	_flashes.append({"from":muzzle+dir*27,"dir":dir,"hero":from_player,"life":0.083})
	_fx_layer.queue_redraw()

func _update_bullets(delta: float) -> void:
	for i in range(_bullets.size()-1,-1,-1):
		if not _advance_bullet(_bullets[i],delta):
			_bullets.remove_at(i)
	_fx_layer.queue_redraw()

# Furniture does not stop bullets. Only sample the unobstructed part of the ray.
func _react_to_round(start: Vector2,end: Vector2) -> void:
	for prop in _reactive:
		if prop.ready>_light_time:
			continue
		var r: Rect2 = prop.rect
		# Separating axes of the segment and the rectangle.
		var normal := (end-start).orthogonal()
		if not Rect2(start,end-start).abs().intersects(r,true) or absf(normal.dot(r.get_center()-start))>normal.abs().dot(r.size)*0.5:
			continue
		var p := Geometry2D.get_closest_point_to_segment(r.get_center(),start,end).clamp(r.position,r.end)
		prop.ready = _light_time+0.38
		if not prop.paper:
			spark(p,end.direction_to(start),9,Color("ADEAFF"))
		elif _pages.size()<24:
			for i in 3:
				var dir := start.direction_to(end).rotated((i-1)*0.82)
				var target := p+dir*(r.size.length()*0.55+32+i*9)
				target = _ray(p,target,1|8|32).get("position",target)
				_pages.append({"start":p,"end":target,"spin":dir.angle()+2.1*i,"u":0.0})

func _advance_bullet(shot: Dictionary,delta: float) -> bool:
	# Sweep only this physics step. Keep exclusions across ticks for thick glass
	# and the second target of a piercing shot.
	var start: Vector2 = shot.pos
	var dir: Vector2 = shot.dir
	var step := minf(shot.remaining,shot.speed*delta)
	var next := start+dir*step
	var query := PhysicsRayQueryParameters2D.create(start,next,shot.mask,shot.excluded)
	query.collide_with_areas = (shot.mask & ClueNote.LOCK_LAYER)!=0
	query.hit_from_inside = true
	while true:
		var hit := space().intersect_ray(query)
		_react_to_round(start,hit.get("position",next))
		if hit.is_empty():
			break
		var body: Object = hit.collider
		if body.is_in_group("civilians"):
			body.struck(dir)
		elif body.has_method("shatter"):
			body.shatter(dir)
		elif body==_stash:
			_stash.unlock(true)
			return false
		elif body is BreakablePanel and shot.hero and body.accepts_shot(shot.weapon.id,shot.distance+start.distance_to(hit.position)):
			body.breach(dir)
			return false
		elif shot.hero and body.has_method("take_hit"):
			if body.take_hit(shot.weapon.damage,dir,false,shot.weapon.id):
				register_combo_kill("gun")
				trigger_hitstop(0.032,4.5)
			if not shot.pierce or body.boss:
				return false
			shot.pierce = false
		elif not shot.hero and body.has_method("take_damage"):
			body.take_damage(1,dir)
			return false
		else:
			spark(hit.position,hit.normal if hit.normal!=Vector2.ZERO else -dir,5)
			if body.has_meta("door_root"):
				body.get_meta("door_root").kick_open(dir,shot.hero)
			return false
		shot.excluded.append(hit.rid)
		query.exclude = shot.excluded
	shot.pos = next
	shot.remaining -= step
	shot.distance += step
	return shot.remaining>0.0

func breach_near_door(center: Vector2,dir: Vector2,reach: float) -> void:
	for panel in _shortcuts:
		if panel.broken:
			continue
		var point := center.clamp(panel.bounds.position,panel.bounds.end)
		if center.distance_to(point)<=reach and _ray(center,point+center.direction_to(point)*2,1|32|64).get("collider")==panel:
			panel.breach(dir)
	if _stash and not _stash.unlocked and center.distance_to(_stash.position)<=reach and _ray(center,_stash.position,1|32|64).is_empty():
		_stash.unlock(true)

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
	for sheet in _pages:
		var u: float = sheet.u
		Decals.page(c,sheet.start.lerp(sheet.end,u),sheet.spin*u,42*sin(PI*u))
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
	for shot in _bullets:
		var head: Vector2 = shot.pos
		var tail: Vector2 = head-shot.dir*minf(shot.distance,72.0)
		var hue := Color("FFE49B") if shot.hero else Color("FF3E60")
		c.draw_line(tail,head,Color(hue,0.28),8)
		c.draw_line(tail,head,hue,3)
		c.draw_circle(head,3.0,Color("FFFFE0"))
	for t in _flashes:
		var a := clampf(t.life/0.083,0.0,1.0)
		var tint := Color("FF911D") if t.hero else Color("FF5A16")
		if a>0.02 and not t.dir.is_zero_approx():
			if GameState.prefs.lights and a>0.42:
				for ring in 7:
					c.draw_circle(t.from,(154-ring*19)*a,Color(tint,0.083*a))
			c.draw_circle(t.from,30*a,Color(tint,0.17*a))
			c.draw_circle(t.from,11*a,Color(tint,0.77*a))
			var v: Vector2 = t.dir*10*a
			var pt: Vector2 = t.from
			var n := v.orthogonal()
			c.draw_colored_polygon(PackedVector2Array([pt-v,pt-n*1.6,pt+v,pt+v*3.9,pt+v+n*0.6,pt+n*1.7]),Color(tint,a))
			c.draw_colored_polygon(PackedVector2Array([pt-v.orthogonal(),pt+v*2.7,pt+v.orthogonal(),pt-v*0.75]),Color("FFFFEC",a))
	for fragment in _sparks:
		var p: Vector2 = fragment.pos
		if GameState.prefs.lights and fragment.life>0.21:
			c.draw_circle(p,19,Color(fragment.tint,0.09))
		c.draw_line(p,p-fragment.velocity*0.035,Color(fragment.tint,minf(1,fragment.life*7)),2.6)
	for part in _parts:
		c.draw_circle(part.pos,7,Color("140D2494"))
		Decals.draw_piece(c,part,absf(sin(part.age*10))*maxf(0,23-42*part.age))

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
	if _final_open:
		guard.watch(_player.position,3.0)

func _check_access() -> void:
	if _final_open or _alive_enemies>int(_level_data.last_group):
		return
	_final_open = true
	for gate in _gates:
		gate.unlock()
	for e in _enemies:
		if e.sleeping:
			_reserve(e)
	_hud.show_curator_toast(Campaign.OPENING[run.chapter-1],2.4)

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
	AudioSynth.play_sfx("memory" if item.weapon_id=="tape" else "sms",0,-3)

func register_combo_kill(style: String="gun") -> void:
	if not _last_victim or run.settled:
		return
	var victim := _last_victim
	_last_victim = null
	run.register_kill(style,victim.boss)
	if run.combo>=2 and "encore" in run.perks and LevelData.WEAPONS[_player.weapon_id].type=="gun":
		_player.ammo = mini(_player.ammo+1,LevelData.WEAPONS[_player.weapon_id].ammo)
		_hud.set_weapon(_player.weapon_id,_player.ammo)
	_hit_confirm = 1.0
	_combo = run.combo
	_max_combo = maxi(_max_combo,_combo)
	_hud.set_combo(_combo)
	if _exit_active:
		run.clear_stage()

func on_wound() -> void:
	run.wounded()
	_combo = 0
	_hud.set_combo(0)

func _floor_clear_impact() -> void:
	_stop_after_hit = true
	trigger_hitstop(0.09,8)

func _on_enemy_died(enemy: Node2D) -> void:
	AudioSynth.duck_music()
	_player.kill_impact(enemy.velocity.normalized())
	if not run.entered:
		begin_combat()
	if _last_victim:
		register_combo_kill()
	_last_victim = enemy
	if stairs and not _level_data.upstairs.has_point(enemy.position):
		downstairs_left -= 1
		if downstairs_left==0:
			_floor_clear_impact()
			_floor_layer.stairs_open = true
			_hud.show_curator_toast("Первый этаж зачищен. Лестница открыта.",2.6)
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
		run.papers = true
	_check_access()
	if not _alive_enemies and not _exit_active:
		_exit_active = true
		_forget_memory()
		_clear_time = run.elapsed
		_floor_clear_impact()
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
	if _hud._mode=="score":
		GameState.start_level(GameState.current_level_index)
	else:
		GameState.restart_current_floor()
