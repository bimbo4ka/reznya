extends Node2D

# The transparent target retains old marks. Submit only new dirt on dirty frames.
# Keep the last pools for footprints and query the playable world's real walls.
var field: Node2D
var _fresh: Array[Dictionary] = []
var _blood_pools: Array[Dictionary] = []
var _splatters: Array[Dictionary] = []
var _casings: Array[Dictionary] = []
var _glass_shards: Array[Dictionary] = []
var _remains: Array[Dictionary] = []
var _pages: Array[Dictionary] = []
var _prints: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 4040+GameState.run.chapter

func _stamp() -> void:
	get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func clear_all() -> void:
	get_viewport().render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	for list in [_fresh,_blood_pools,_splatters,_casings,_glass_shards,_remains,_prints,_pages]:
		list.clear()
	_stamp()

func _floor_limit(at: Vector2,to: Vector2) -> Vector2:
	if at.is_equal_approx(to):
		return at
	var query := PhysicsRayQueryParameters2D.create(at,to,1|8|32|64)
	var hit := field.get_world_2d().direct_space_state.intersect_ray(query)
	return hit.get("position",to)

func add_blood_splatter(pos: Vector2,dir: Vector2,amount: int=18,pool_radius: float=16.0) -> void:
	if _blood_pools.size()>=148:
		_blood_pools.pop_front()
	var at := pos+Vector2(_rng.randf_range(-4,4),_rng.randf_range(-4,4))
	var r := pool_radius*_rng.randf_range(0.94,1.18)
	var islands := PackedVector3Array()
	for i in 12:
		var v := Vector2.from_angle(i*TAU/12)*_rng.randf_range(0.38,0.81)*r
		islands.append(Vector3(v.x,v.y,r*_rng.randf_range(0.29,0.68)))
	_blood_pools.append({"pos":at,"radius":r,"fringe":islands})
	_fresh.append(_blood_pools.back())
	var base := dir.angle() if dir.length_squared()>0.001 else _rng.randf()*TAU
	for i in amount:
		if _splatters.size()>=1350:
			_splatters.pop_front()
		var angle := base+_rng.randf_range(-0.79,0.79)
		if i%5==0:
			angle = _rng.randf()*TAU
		var dist := _rng.randf_range(30,115) if amount>=29 else _rng.randf_range(4,14 if amount<=3 else 57+amount*1.04)
		var streak := amount>=29 and i%6==1
		if streak:
			angle = base+_rng.randf_range(-0.49,0.49)
			dist = 860.0 if i==1 else _rng.randf_range(128,420)
		var axis := Vector2.from_angle(angle)
		var end := _floor_limit(pos,pos+axis*dist)
		var wide := _rng.randf_range(2.0,7.6)
		var length := minf(pos.distance_to(end),_rng.randf_range(54,128) if streak else _rng.randf_range(2,18))
		var color: Color = [Color("AF071D"),Color("D9112B"),Color("8E0A20"),Color("E11D48")][_rng.randi()%4]
		_splatters.append({"pos":end,"r":wide,"stretch":axis*length,"color":Color("D9112B") if streak else color})
	_stamp()

func add_glass_shards(center: Vector2,rect_size: Vector2,dir: Vector2,wood:=false) -> void:
	var axis := Vector2.RIGHT if rect_size.x>rect_size.y else Vector2.DOWN
	var extent := maxf(rect_size.x,rect_size.y)
	var count := clampi(ceili(extent*0.47),25,93)
	for i in count:
		if _glass_shards.size()>=950:
			_glass_shards.pop_front()
		var start := center+axis*extent*_rng.randf_range(-0.49,0.49)
		var v := dir.rotated(_rng.randf_range(-1.3,1.3))*_rng.randf_range(-28,86)
		var spot := _floor_limit(start,start+v)
		var tip := Vector2.from_angle(_rng.randf()*TAU)*_rng.randf_range(3,13)
		if not wood and i%3==0:
			tip *= 1.85
		var color := Color("46DDCDAD") if i%3 else Color("EDFFFFEF")
		if wood:
			color = Color("AC785E") if i%3 else Color("644453")
		_glass_shards.append({"pos":spot,"tip":tip,"color":color,"edge":Color("E2B789A0") if wood else Color("B7FFF9E6")})
	_stamp()

func launch_casing(pos: Vector2,dir: Vector2) -> Dictionary:
	var start := _floor_limit(pos,pos+dir*16)
	var end := start-dir.orthogonal().rotated(_rng.randf_range(-0.41,0.41))*_rng.randf_range(32,59)
	return {"start":start,"end_pos":_floor_limit(start,end),"rot":_rng.randf()*TAU,"age":0.0}

func land_casing(shell: Dictionary) -> void:
	if _casings.size()>=260:
		_casings.pop_front()
	_casings.append({"pos":shell.end_pos,"rot":shell.rot})
	_stamp()

func mark(at: Vector2,angle: float,step: int) -> bool:
	var wet := false
	for puddle in _blood_pools:
		if at.distance_squared_to(puddle.pos)<puddle.radius*puddle.radius:
			wet = true
			break
	if step>0 or wet:
		if _prints.size()>=155:
			_prints.pop_front()
		_prints.append({"pos":at,"rot":angle,"strength":1.0 if wet else step*0.16})
		_stamp()
	return wet

func settle(piece: Dictionary) -> void:
	if _remains.size()>=70:
		_remains.pop_front()
	_remains.append(piece)
	_stamp()

static func draw_piece(c: CanvasItem,part: Dictionary,height:=0.0) -> void:
	var p: Vector2 = part.pos-Vector2(0,height)
	var v := Vector2.from_angle(part.angle)
	var tint: Color = part.color
	var length := 13 if part.leg else 9
	c.draw_line(p-v*length,p+v*length,Color("180D20"),12)
	c.draw_line(p-v*length,p+v*length,tint,8.0)
	c.draw_circle(p-v*length,5,Color("D21022"))
	c.draw_circle(p+v*length,5,Color("363541") if part.leg else Color("DD886E"))

func land_page(at: Vector2,angle: float) -> void:
	_pages.append({"at":at,"angle":angle})
	_stamp()

static func page(c: CanvasItem,at: Vector2,angle: float,height: float) -> void:
	c.draw_set_transform(at,angle)
	c.draw_rect(Rect2(-5,-6,12,16),Color("06051180"))
	c.draw_set_transform(at-Vector2(0,height),angle)
	c.draw_rect(Rect2(-6,-8,12,16),Color("EDE9D9") if height>0 else Color("A19AA1"))
	for i in 3:
		c.draw_line(Vector2(-4,-4+3*i),Vector2(3,-4+3*i),Color("554962"),1.5)
	c.draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	for sheet in _pages:
		page(self,sheet.at,sheet.angle,0)
	for shard in _glass_shards:
		var v: Vector2 = shard.tip
		var p: Vector2 = shard.pos
		draw_colored_polygon(PackedVector2Array([p,p+v,p+v.orthogonal()*0.39]),shard.color)
		draw_line(p,p+v,shard.edge,1.6)
	for pool in _fresh:
		draw_circle(pool.pos,pool.radius,Color("76091B"))
		for side in pool.fringe:
			draw_circle(pool.pos+Vector2(side.x,side.y),side.z,Color("9C071A"))
		draw_circle(pool.pos,pool.radius*0.79,Color("D9112B"))
		draw_circle(pool.pos-Vector2.ONE*4.0,pool.radius*0.54,Color("B10E26"))
	for trail in _prints:
		var a: Vector2 = trail.pos
		var dir := Vector2.from_angle(trail.rot)
		draw_line(a-dir*4,a+dir*4,Color("C8071B",trail.strength),6)
		draw_circle(a-dir*8,3,Color("980820",trail.strength))
	for drop in _splatters:
		var p: Vector2 = drop.pos
		var offset: Vector2 = drop.stretch
		if offset.length_squared()>24*24:
			var side := offset.orthogonal().normalized()
			var spread: Vector2 = side*drop.r*0.46
			draw_colored_polygon(PackedVector2Array([p-offset,p+spread,p-spread]),drop.color)
			for j in 7:
				var speck: Vector2 = p-offset*(0.14*j)+side*sin(j*4.3+p.x)*drop.r*1.6
				draw_circle(speck,1.1+fmod(absf(speck.x),1.8),drop.color)
		else:
			draw_line(p-offset,p,drop.color,drop.r*0.55)
		draw_circle(p,drop.r*0.5,drop.color)
	for part in _remains:
		draw_piece(self,part)
	for c in _casings:
		var p: Vector2 = c.pos
		var d := Vector2.from_angle(c.rot)*3.5
		draw_line(p-d,p+d,Color("412435"),4.4)
		draw_line(p-d,p+d,Color("FFC437"),2.8)
		draw_circle(p+d,1.47,Color("FFF8CD"))

	for list in [_fresh,_splatters,_casings,_glass_shards,_remains,_prints,_pages]:
		list.clear()
