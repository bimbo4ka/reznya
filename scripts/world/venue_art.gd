extends Node2D
# Everything except animated lights is recorded into the canvas once at load.
const FONT := preload("res://assets/pink_step/russoone.ttf")
const PIXEL := preload("res://assets/pink_step/pixelifysans.ttf")
const Fixtures := preload("res://scripts/world/fixtures.gd")
const INK := Color("100D1E")
const MINT := Color("7CE8D5")
const ROSE := Color("EE86AB")
const CREAM := Color("FFECDB")
var data: Dictionary
var accent: Color
var edge: Color
var chapter: int
var rng := RandomNumberGenerator.new()
var stairs_open := false
var wall_caps := Node2D.new()
var hero_at := Vector2.ZERO
var cam_center := Vector2.INF
var live := Node2D.new()
var light_time := 0.0
var cleared := false
var pulsate := true
var shadows := true
var view := Rect2()
const CAP := Color("0A0812")
const TRIM := Color("786981")
const FACE := Color("1D1729")
const COLD := Color("4CE8D8")
const HOT := Color("D91E5B")

var fountain := Vector2.ZERO

func init(level: Dictionary) -> void:
	data = level
	chapter = data.index+1
	accent = level.palette.wall_trim
	edge = level.palette.neon
	if chapter==2:
		edge = Color("7962AE")
	if chapter==6:
		edge = Color("AFCEE5")

func _ready() -> void:
	shadows = GameState.prefs.shadows
	live.draw.connect(_lights)
	wall_caps.draw.connect(_caps)
	queue_redraw()

func animate(t: float,done: bool,lights: bool,center: Vector2,hero: Vector2) -> void:
	var moved := center.distance_squared_to(cam_center)>4
	hero_at = hero
	if wall_caps.visible!=GameState.prefs.depth_walls:
		live.queue_redraw()
	if moved or wall_caps.visible!=GameState.prefs.depth_walls:
		cam_center = center
		if chapter>=3:
			city.position = ((center-data.bounds*0.5)*(0.20 if chapter==6 else 0.13)).round()
		else:
			roofs.position = ((data.bounds*0.5-center)*0.042).limit_length(13).round() if GameState.prefs.depth_walls else Vector2.ZERO
		wall_caps.visible = GameState.prefs.depth_walls
		if wall_caps.visible:
			wall_caps.queue_redraw()
	var changed := cleared!=done or pulsate!=lights or view.get_center().distance_squared_to(center)>3600.0
	if shadows!=GameState.prefs.shadows:
		shadows = not shadows
		get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE
		queue_redraw()
	cleared = done
	pulsate = lights
	if int(t*24)!=int(light_time*24) or changed:
		view = Rect2(center-Vector2(660,404),Vector2(1320,808))
		live.queue_redraw()
		traffic.queue_redraw()
	light_time = t

func _draw() -> void:
	rng.seed = 7307+chapter*43
	var lower: Vector2 = data.get("lower_bounds",data.bounds)
	if chapter in [1,4,5,6]:
		var entry: Rect2 = data.safe
		draw_rect(Rect2(0,0,lower.x,entry.position.y),data.palette.floor_a)
	else:
		draw_rect(Rect2(Vector2.ZERO,lower),data.palette.floor_a)
	if data.has("upstairs"):
		draw_rect(data.upstairs,data.palette.floor_b)
	for room in data.rooms:
		_room(room)
	_brand()
	_foyer()
	for room in data.rooms:
		var bounds: Rect2 = room[0]
		draw_rect(bounds,Color("06071823"))
		for i in 6:
			if minf(bounds.size.x,bounds.size.y)>i*12:
				draw_rect(bounds.grow(-3-i*6),Color(INK,0.12-i*0.017),false,6)
		var upper_window: bool = data.has("upstairs") and absf(bounds.position.y-data.upstairs.position.y)<35
		if (bounds.position.y<45 or upper_window) and bounds.size.x>155:
			_window(bounds)
		if bounds.size.x>250 and bounds.size.y>220 and room[1]!="ЗИМНИЙ САД":
			if bounds.size.x>410 or bounds.get_center().x>lower.x*0.5:
				_spill(bounds,1,HOT)
			if bounds.size.x>410 or bounds.get_center().x<=lower.x*0.5:
				_spill(bounds,-1,COLD)
	for d in data.doors:
		var center: Vector2 = d.pos+(Vector2.DOWN if d.vertical else Vector2.RIGHT)*d.length*0.5
		var normal := Vector2.RIGHT if d.vertical else Vector2.DOWN
		var across := normal.orthogonal()
		for sign_dir in [-1,1]:
			var far: Vector2 = center+normal*sign_dir*104+across*25
			draw_colored_polygon(PackedVector2Array([center-across*28,center+across*28,far+across*54,far-across*54]),Color(COLD if sign_dir>0 else HOT,0.13 if chapter in [2,4] else 0.06))
		_pool(self,center,74,Color(accent,0.15))
		var size := Vector2(44,d.length) if d.vertical else Vector2(d.length,44)
		draw_rect(Rect2(center-size*0.5,size),Color(INK,0.38))
		for side in [-1,1]:
			var at: Vector2 = center+(Vector2.RIGHT if d.vertical else Vector2.DOWN)*side*18
			var v: Vector2 = (Vector2.DOWN if d.vertical else Vector2.RIGHT)*d.length*0.42
			draw_line(at-v,at+v,Color(edge,0.48),2)
	for r in data.walls:
		_shadow(r)
	for prop in data.props:
		if prop.get("solid",true):
			_shadow(prop.rect)
	_exit()
	for r in data.walls:
		if r not in data.courts:
			_wall(r)
	for prop in data.props:
		if prop.label in ["СТОЛ","РЕСЕПШН","БАНКЕТ","БАР"]:
			_pool(self,prop.rect.get_center(),138,Color("FFB96056"))
		Fixtures.paint(self,prop,rng,accent,edge)
		if prop.label=="ФОНТАН":
			fountain = prop.rect.get_center()
			_pool(self,fountain,124,Color("4DFFDA55"))
	_scatter()
	for at: Vector2 in data.get("stairs",[]):
		_stairwell(at)
	for court in data.courts:
		_light_well(court)

func _light_well(r: Rect2) -> void:
	draw_rect(r,INK)
	draw_rect(r.grow(-3),Color("342F42"))
	draw_rect(r.grow(-6),Color("0A0913"))
	draw_rect(r.grow(-10),Color(accent,0.52),false,2)
	draw_rect(r.grow(-13),Color("161421"))
	var p := r.get_center()
	var radius := minf(26,minf(r.size.x,r.size.y)*0.27)
	draw_circle(p,radius,Color("080914"))
	draw_arc(p,radius-2,0,TAU,24,Color("3C3949"),2)
	for j in 6:
		var v := Vector2.from_angle(j*TAU/6)
		draw_line(p+v*4,p+v*radius*0.76+v.orthogonal()*4,Color("322D40"),5)
	draw_circle(p,5,Color("484055"))
	for y in range(int(r.position.y)+21,int(r.end.y)-16,13):
		draw_line(Vector2(r.position.x+7,y),Vector2(r.position.x+11,y),Color("BEB6BA"),2)

func _shadow(r: Rect2) -> void:
	draw_rect(Rect2(r.position+Vector2(4,8),r.size),Color("050409AD"))
	if not shadows:
		return
	draw_rect(Rect2(r.position+Vector2(10,16),r.size),Color("09061199"))
	draw_rect(r.grow(6),Color("0D08173F"))
	draw_rect(r.grow(3),Color("06040C90"))

func _pool(canvas: CanvasItem,at: Vector2,r: float,light: Color) -> void:
	for i in range(1,11):
		canvas.draw_circle(at,r*(0.036+i*0.096),Color(light,light.a*0.115))

func _window(r: Rect2) -> void:
	var center := Vector2(r.get_center().x,r.position.y+4)
	var strength := 0.36 if chapter in [2,4] else 0.225
	var pane := minf(80 if chapter==6 else 38,r.size.x/9)
	for i in range(-1,2):
		var tint := COLD if i<0 else HOT
		var p := center+Vector2((i-0.5)*pane,0)
		var beam := Vector2(-0.46 if i<0 else 0.38,1)*minf(270,r.size.y*0.85)
		draw_line(p,p+Vector2(pane-4,0),tint,5)
		for j in 14:
			var start := p+beam*j/14.0
			var end := start+beam/14.0
			var w := Vector2(pane-4,0)
			draw_colored_polygon(PackedVector2Array([start,start+w,end+w,end]),Color(tint,strength*(1.0-j/14.0)))
		_pool(self,p+beam*0.24,109,Color(tint,strength*0.65))

func _caps() -> void:
	var visible_area := Rect2(cam_center-Vector2(660,404),Vector2(1320,808)).grow(180)
	for r: Rect2 in data.walls:
		if not visible_area.intersects(r) or r in data.courts:
			continue
		var offset := ((r.get_center()-cam_center)*0.042).limit_length(13)
		var cap := Rect2(r.position+offset,r.size)
		for axis: Vector2 in [Vector2.RIGHT,Vector2.DOWN]:
			var normal: Vector2 = axis.orthogonal()
			var projection := normal.dot(offset)
			if absf(projection)<0.6:
				continue
			var middle := r.get_center()-normal*r.size*signf(projection)*0.5
			var a := middle-axis*r.size*0.5
			var b := middle+axis*r.size*0.5
			wall_caps.draw_colored_polygon(PackedVector2Array([a,b,b+offset,a+offset]),FACE if axis==Vector2.RIGHT else Color("16121F"))
			wall_caps.draw_line(a,b,TRIM,1.5)
		_top(wall_caps,cap)
	_nameplate(wall_caps)

func _top(canvas: CanvasItem,r: Rect2) -> void:
	canvas.draw_rect(r,CAP)
	canvas.draw_rect(r.grow(-0.75),TRIM,false,1.5)

func _wall(r: Rect2) -> void:
	var foot := Vector2(r.position.x,r.end.y)
	draw_rect(Rect2(foot,Vector2(r.size.x,10)),FACE)
	draw_line(foot+Vector2(0,8),foot+Vector2(r.size.x,8),TRIM,1.5)
	draw_rect(Rect2(foot+Vector2(1,10),Vector2(r.size.x,4)),Color("07050D94"))
	_top(self,r)

func _room(room: Array) -> void:
	var r: Rect2 = room[0]
	if room[1]=="ЗИМНИЙ САД":
		_conservatory(r)
		return
	if room[1]=="":
		_service_lane(r)
		return
	var pattern: int = room[2]
	var base: Color = data.palette.floor_a
	if room.size()>=4:
		base = base.lerp(room[3],0.10)
	if pattern==2:
		base = Color("2D1F24") if chapter in [1,4] else data.palette.floor_b
	if pattern==3:
		base = base.lerp(accent,0.065)
	draw_rect(r,base)
	if pattern==2:
		for j in range(0,int(r.size.y),16):
			var start := -rng.randi_range(0,90)
			var y := r.position.y+j
			while start<r.size.x:
				var w := rng.randi_range(77,149)
				var tile := Rect2(r.position.x+start,y,w-1.55,14.5).intersection(r)
				var col := base.lightened(rng.randf_range(-0.038,0.058))
				if tile.has_area():
					draw_rect(tile,col)
					draw_line(tile.position,Vector2(tile.end.x,tile.position.y),Color("130D1E62"),1.8)
				start += w
	else:
		var width := 35 if pattern==4 else 56 if pattern==5 else 43
		for y in range(0,int(r.size.y),width):
			for x in range(0,int(r.size.x),width):
				var tile := Rect2(r.position.x+x,r.position.y+y,width,width).intersection(r)
				var shift := (x/width+y/width)%2
				var col := base.lightened(rng.randf_range(-0.029,0.014)+shift*0.031)
				if pattern==4:
					col = base.lerp(accent if rng.randf()>.54 else edge,rng.randf_range(0.01,0.13))
				draw_rect(tile,col)
				draw_rect(tile,Color("110C204D"),false,1.9)
				if pattern==3 and shift==0:
					var mid := tile.get_center()
					draw_arc(mid,6,0,TAU,4,Color(accent,0.14),1.7)
	if chapter in [5,6]:
		for j in range(30,int(r.size.y),113):
			var prev := r.position+Vector2(0,j)
			for x in range(26,int(r.size.x),26):
				var p := r.position+Vector2(x,j+sin(x*0.03+j)*15+sin(x+j)*9)
				if r.has_point(p):
					draw_line(prev,p,Color("CDA86740") if chapter==6 else Color("8593A92A"),1.8)
					prev = p
	if room[1] in ["КАБИНЕТ","ДИРЕКТОР","VIP-ЗАЛ","ЛОЖА","МАЛЫЙ САЛОН","СОВЕТ","ВЛАДЕЛЕЦ","САЛОН","БАНКЕТ"]:
		var rug := Rect2(r.get_center()-r.size*0.31,r.size*0.62)
		draw_rect(rug.grow(1),Color("461628"))
		draw_rect(rug,Color("6E142D"))
		draw_rect(rug.grow(-8),Color("83203E"))
		draw_rect(rug.grow(-11),Color("B45A5F"),false,1.6)
		draw_rect(rug.grow(-16),Color("57142A"),false,1)
		for x in range(26,int(rug.size.x)-22,24):
			for y in range(26,int(rug.size.y)-22,24):
				var knot := rug.position+Vector2(x,y)
				draw_arc(knot,6,0,TAU,4,Color("5A102B9A"),2)
				draw_circle(knot,1.7,Color("DD826F88"))
	if pattern in [2,3,4]:
		draw_rect(r.grow(-19),Color(accent,0.32),false,2.2)
		draw_rect(r.grow(-25),Color(accent,0.18),false,1.8)
	for x in range(32,int(r.size.x),185):
		var at := r.position+Vector2(x,16)
		_pool(self,at,161,Color(accent if pattern!=0 else edge,0.14))
	for i in int(r.get_area()/958):
		var at := r.position+Vector2(rng.randf()*r.size.x,rng.randf()*r.size.y)
		var dir := Vector2.from_angle(rng.randf()*TAU)
		draw_line(at,at+dir*rng.randf_range(1.8,9.0),Color("0A031338") if i%2 else Color("FFDAD913"),1.8)
	for i in int(r.get_area()/11293):
		var at := r.position+Vector2(rng.randf()*r.size.x,rng.randf()*r.size.y)
		var dir := Vector2.from_angle(rng.randf()*TAU)
		draw_line(at,at+dir*rng.randf_range(4.5,22.0),Color("14122240"),4.0)
		draw_line(at+dir.orthogonal()*11,at+dir.orthogonal()*11+dir*10,Color("1412222F"),3.5)
	# Feathered shadows along the edge of each room.
	for k in 6:
		draw_rect(r.grow(-3.0-k*6.0),Color("0905120F"),false,7)
	if pattern!=0 and room[1] not in ["ПАРКЕТ","ГАЛЕРЕЯ","ТАНЦПОЛ","БАНКЕТ","ВОКАЛ","КАБИНЕТ"]:
		var at := r.get_center()+Vector2(65 if room[1]=="РАСТЯЖКА" else 0,r.size.y*0.31)
		if room[1]=="РАЗДЕВАЛКА":
			at = r.position+Vector2(134,111)
		_name(room[1],at,14,Color(CREAM,0.32))

func _service_lane(r: Rect2) -> void:
	var vertical := r.size.y>r.size.x
	var axis := Vector2.DOWN if vertical else Vector2.RIGHT
	var across := Vector2.RIGHT if vertical else Vector2.DOWN
	var length := r.size.dot(axis)
	var width := r.size.dot(across)
	draw_rect(r,Color("1514279C"))
	for side in [-1,1]:
		var p: Vector2 = r.get_center()+across*side*(width/2-9)-axis*length/2
		draw_line(p,p+axis*length,Color(accent,0.38),2)
		for d in range(10,int(length)-13,36):
			var start := p+axis*d
			draw_line(start,start+axis*11-across*side*6,Color(edge,0.59),3)

func _conservatory(r: Rect2) -> void:
	var center := r.get_center()
	draw_rect(r,Color("122930"))
	for x in 12:
		for y in 12:
			var at := r.position+Vector2(x,y)*36
			var col := Color("234140") if (x+y)%2 else Color("30514B")
			draw_rect(Rect2(at+Vector2.ONE,Vector2(34,34)),col)
			draw_circle(at,3,Color("AE975C"))
	for radius in [83,89,145,151]:
		draw_arc(center,radius,0,TAU,80,Color("CEB36B9F"),2.5)
	for i in 32:
		var radial := Vector2.from_angle(i*TAU/32)
		var p := center+radial*117
		var leaf := radial.orthogonal()*6
		draw_colored_polygon(PackedVector2Array([p-radial*18,p+leaf,p+radial*18,p-leaf]),Color("98DDB449"))
	for x in range(15,370,66):
		var start := r.position+Vector2(x,14)
		var ray := Vector2(63,390)
		draw_colored_polygon(PackedVector2Array([start,start+Vector2(41,0),start+Vector2(41,0)+ray,start+ray]),Color("99FFD815"))
		draw_line(start,start+ray,Color("14203159"),5)
	for i in 78:
		var at := r.position+Vector2(rng.randf_range(30,402),rng.randf_range(25,407))
		draw_line(at,at+Vector2.from_angle(i)*6,Color("ED977AAB") if i%4==0 else Color("94B862A1"),3)
	_pool(self,center,219,Color("2AEBBA35"))
	_name("ЗИМНИЙ САД",center+Vector2(0,177),14,Color("E6D599AD"))

func _name(s: String,p: Vector2,n: int,col: Color,font:=FONT) -> void:
	draw_string(font,p-Vector2(230,-n*0.34),s,HORIZONTAL_ALIGNMENT_CENTER,460,n,col)

func _brand() -> void:
	match chapter:
		1:
			for x in [887,938,989]:
				draw_rect(Rect2(x+3,465,32,63),Color("180E207F"))
				draw_rect(Rect2(x,462,32,63),Color("435969") if x==938 else Color("754255"))
				draw_rect(Rect2(x+3,465,26,57),Color(CREAM,0.22),false,2)
				draw_line(Vector2(x,466),Vector2(x+32,466),Color(MINT,0.55),4)
			var center := Vector2(602,264)
			draw_set_transform(center,-0.102)
			for d in [98,104]:
				draw_arc(Vector2.ZERO,d,0.32,PI-0.32,48,Color(ROSE,0.39),2.4)
				draw_arc(Vector2.ZERO,d,PI+0.32,TAU-0.32,48,Color(ROSE,0.39),2.4)
			_name("PINK",Vector2(-24,-24),57,Color("E6A3B980"))
			_name("STEP",Vector2(24,24),55,Color("8FFAE57E"))
			_star(Vector2(68,-32),13,Color("FFD0D79E"))
			draw_set_transform(Vector2.ZERO)
			for y in [132,226,320,414]:
				for x in [416,532,650,763]:
					if x in [532,650] and y in [226,320]:
						continue
					draw_line(Vector2(x-8,y),Vector2(x+8,y),Color(MINT,0.41),2.1)
					draw_line(Vector2(x,y-8),Vector2(x,y+8),Color(MINT,0.41),2.1)
			_name("D A N C E    S T U D I O",Vector2(586,80),16,Color(MINT,0.64),PIXEL)
		2:
			_name("AFTERGLOW",Vector2(610,68),36,Color("F953B3B0"))
			_name("G U E S T    L I S T",Vector2(data.bounds.x-148,286),20,Color("F391C4A6"),PIXEL)
			for x in [488]:
				for r in [66,74,80]:
					draw_arc(Vector2(x,411),r,0,TAU,40,Color("F160C754"),2)
		3:
			_name("STARLIGHT",Vector2(699,365),30,Color("BAEAF48A"))
			_name("A R T I S T    M A N A G E M E N T",Vector2(707,397),13,Color("BBDDE472"),PIXEL)
			_star(Vector2(579,363),19,Color("90CAE1A3"))
			for x in range(580,818,62):
				draw_line(Vector2(x,550),Vector2(x+31,550),Color("83ACCE91"),4)
		4,5,6:
			for room in data.rooms:
				var r: Rect2 = room[0]
				var center := r.get_center()
				if room[1]=="БАНКЕТ":
					for rad in [185,197,212]:
						draw_arc(center,rad,0,TAU,48,Color(accent,0.34),3)
					for i in 24:
						_star(center+Vector2.from_angle(i*PI/12)*197,7,Color(accent,0.72))
					_name("AURELIA",center,42,Color(accent,0.83))
				elif room[1]=="ВОКАЛ":
					_name("PRISM",center-Vector2(0,25),54,Color(edge,0.85))
					for i in 41:
						var h := 11.0+19*absf(sin(i*0.52))+11*absf(sin(i*1.41))
						draw_line(center+Vector2(7*i-140,32-h/2),center+Vector2(7*i-140,32+h/2),Color(accent,0.64),4)
				elif room[1]=="КАБИНЕТ":
					center.y += 42
					for rad in [113,126]:
						draw_arc(center,rad,0,TAU,48,Color(accent,0.54),2.4)
					var line := PackedVector2Array()
					for v in [Vector2(-56,-31),Vector2(-30,-10),Vector2(0,-49),Vector2(30,-10),Vector2(56,-31),Vector2(42,19),Vector2(-42,19),Vector2(-56,-31)]:
						line.append(center+v)
					draw_polyline(line,Color(accent,0.66),6)
					_name("VELVET CROWN",center+Vector2(0,47),19,Color(accent,0.70))
					for d in data.enemies.slice(-3,-1):
						var at: Vector2 = d.pos.lerp(d.patrol.back(),0.5)
						draw_rect(Rect2(at-Vector2(73,27),Vector2(146,54)),Color("151622"))
						draw_rect(Rect2(at-Vector2(71,25),Vector2(142,50)),Color("877152"),false,2)
						_name("SERVICE",at,14,Color("977D56"),PIXEL)

func _star(pos: Vector2,r: float,color: Color) -> void:
	var points := PackedVector2Array()
	for k in 10:
		points.append(pos+Vector2.UP.rotated(k*PI/5)*r*(1 if k%2==0 else 0.44))
	draw_colored_polygon(points,color)

func _exit() -> void:
	var area: Rect2 = data.exit_rect
	var at := area.get_center()
	draw_rect(area,Color("71DACD0E"))
	draw_rect(area,Color("71DACD57"),false,2)
	for side in [-1,1]:
		for i in 4:
			draw_line(Vector2(area.position.x+12+i*10,at.y+side*9),Vector2(area.position.x+6+i*10,at.y),Color("78E0CB57"),2.3)
	var sign_pos := Vector2(16,at.y) if chapter in [2,3] else Vector2(area.position.x-9,at.y)
	draw_set_transform(sign_pos,-PI/2)
	draw_rect(Rect2(-48,-14,96,28),Color("1A3843"))
	draw_rect(Rect2(-46,-12,92,24),Color(MINT,0.67),false,2)
	_name("EXIT",Vector2.ZERO,19,MINT,PIXEL)
	draw_set_transform(Vector2.ZERO)
	var safe: Rect2 = data.safe
	if chapter in [2,3]:
		_name("%02d  /  STAFF ONLY"%chapter,Vector2(179,776 if chapter==2 else 507),14,Color(accent,0.71),PIXEL)
	else:
		_name("%02d  /  STAFF ONLY"%chapter,safe.get_center()+Vector2(0,43),14,Color(accent,0.63),PIXEL)

func _scatter() -> void:
	for room in data.rooms:
		if room[1] in ["","ЗИМНИЙ САД"]:
			continue
		if chapter==1 and room[1] in ["ТАМБУР","РЕСЕПШН","ПАРКЕТ","ОЖИДАНИЕ","КАБИНЕТ","РАСТЯЖКА"]:
			continue
		var r: Rect2 = room[0]
		for n in 3:
			var center := r.position+Vector2(rng.randf_range(47,r.size.x-47),rng.randf_range(48,r.size.y-48))
			if n==0:
				for j in 7:
					var at := center+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(1,29)
					draw_circle(at,rng.randf_range(3,13),Color("13091858"))
				draw_set_transform(center+Vector2(14,-8),rng.randf()*TAU)
				draw_rect(Rect2(-8,-5,16,10),Color("97516C"))
				draw_rect(Rect2(-8,-5,4,10),Color("B5B1BC"))
				draw_set_transform(Vector2.ZERO)
			else:
				for j in rng.randi_range(1,4 if chapter in [1,3] else 2):
					var pt := center+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(1,33)
					draw_set_transform(pt,rng.randf()*PI)
					draw_rect(Rect2(-7,-8,17,20),Color("13091865"))
					draw_rect(Rect2(-8,-11,16,20),Color("A78698") if j%2 else Color("968C9C"))
					for k in 3:
						draw_rect(Rect2(-5,-7+4*k,10 if k else 6,2),Color("66576E"))
					draw_set_transform(Vector2.ZERO)
		if chapter in [2,4]:
			for n in 55:
				var at := r.position+Vector2(rng.randf()*r.size.x,rng.randf()*r.size.y)
				draw_line(at,at+Vector2.from_angle(rng.randf()*TAU)*4,Color(accent if n%3 else edge,0.52),2)

# The city is a retained canvas below the transparent floor sheet. Only
# traffic and rain redraw at the light tick. Roof details move as one layer.
var city := Node2D.new()
var traffic := Node2D.new()
var roofs := Node2D.new()
var roof_plans: Array[Rect2] = []
const BLOCK := Vector2(206,152)
const WALK := 70.0
const ROAD := 116.0

func mount_city(map: Node2D) -> void:
	city.z_index = -7
	city.draw.connect(_rooftops)
	map.add_child(city)
	city.add_child(roofs)
	roofs.draw.connect(_roof_details)
	city.add_child(traffic)
	traffic.draw.connect(_traffic)
	var extent: Vector2 = data.bounds
	if chapter>=3:
		for y in range(-5,ceili(extent.y/BLOCK.y)+5):
			for x in range(-5,ceili(extent.x/BLOCK.x)+5):
				var gap := posmod(13*x+7*y,4)*9
				roof_plans.append(Rect2(Vector2(x,y)*BLOCK+Vector2(12,9),Vector2(164-gap,109-posmod(x+3*y,3)*10)))
	else:
		var outer := Rect2(Vector2.ZERO,extent).grow(WALK+ROAD+32)
		for side in [-1,1]:
			for x in range(-890,int(extent.x)+900,316):
				var y := outer.position.y-395 if side<0 else outer.end.y
				roof_plans.append(Rect2(x,y,292,395))
			for y in range(int(outer.position.y),int(outer.end.y)-50,280):
				var x := outer.position.x-570 if side<0 else outer.end.x
				roof_plans.append(Rect2(x,y,570,minf(252,outer.end.y-y-14)))

func _rooftops() -> void:
	var field := Rect2(Vector2.ZERO,data.bounds).grow(1200)
	city.draw_rect(field,Color("101729") if chapter>=3 else Color("171928"))
	if chapter>=3:
		for r in roof_plans:
			city.draw_rect(Rect2(r.position-Vector2(8,6),BLOCK-Vector2(24,28)),Color("192237"))
			city.draw_rect(Rect2(r.position+Vector2(11,10),r.size),Color("0B1122"))
		return
	var house := Rect2(Vector2.ZERO,data.bounds)
	var curb := house.grow(WALK)
	city.draw_rect(curb,Color("282A39"))
	city.draw_rect(curb,Color("656376"),false,5)
	city.draw_rect(curb.grow(6),Color("090D19"),false,5)
	city.draw_rect(curb.grow(ROAD),Color("404052"),false,4)
	var wet := RandomNumberGenerator.new()
	wet.seed = chapter+39
	for side in [-1,1]:
		for vertical in [true,false]:
			var axis := Vector2.DOWN if vertical else Vector2.RIGHT
			var normal := (Vector2.RIGHT if vertical else Vector2.DOWN)*float(side)
			var origin := curb.get_center()+normal*curb.size/2
			var half := axis.dot(curb.size)*0.5
			for i in range(-int(half)+28,int(half)-26,64):
				var p := origin+axis*i
				city.draw_line(p,p-normal*68,Color("13162288"),2)
				city.draw_line(p+normal*58,p+normal*58+axis*30,Color("CDBA9766"),3)
				var puddle := p+normal*wet.randf_range(-48,96)
				for k in 6:
					var a := puddle+normal*wet.randf_range(-9,9)+axis*wet.randf_range(-12,10)
					city.draw_line(a,a+axis*wet.randf_range(4,32),Color("95BEE913"),2)
			for i in range(-int(half)+103,int(half)-50,319):
				var drain := origin+axis*i+normal*12
				for j in 7:
					var slat := drain+axis*(j*4-12)
					city.draw_line(slat,slat+normal*10,Color("070B16"),3)
				var lid := drain+normal*71+axis*42
				city.draw_circle(lid,13,Color("0B101D"))
				city.draw_circle(lid,10,Color("35394A"),false,2)
			for i in [-0.62,0.55]:
				var lamp := origin+axis*half*float(i)-normal*12
				var tint := Color("FFC690") if side>0 else Color("86C6EF")
				_pool(city,lamp,111,Color(tint,0.22))
				_pool(city,lamp,44,Color(tint,0.34))
				city.draw_circle(lamp,8,INK)
				city.draw_line(lamp,lamp+normal*22,INK,5)
				var tip := lamp+normal*22
				city.draw_line(tip-axis*7,tip+axis*7,tint,6)
				city.draw_line(tip-axis*5,tip+axis*5,CREAM,2)
	for r in roof_plans:
		city.draw_rect(Rect2(r.position+r.get_center().direction_to(house.get_center())*64,r.size),Color("03061085"))

func _roof_details() -> void:
	var high := chapter>=3
	for r in roof_plans:
		roofs.draw_rect(r,Color("151E32") if high else Color("121420"))
		roofs.draw_rect(r.grow(-5),Color("222E44") if high else Color("343444"),false,3 if high else 6)
		var center := r.get_center()
		if not high:
			center = center.clamp(Vector2(-275,-274),data.bounds+Vector2(275,274))
			center = center.clamp(r.position+Vector2(42,40),r.end-Vector2(42,40))
		var variant := posmod(roundi(r.position.x/27)+roundi(r.position.y/41),5)
		if variant in [0,2,4]:
			var box := Vector2(32,16) if high else Vector2(80,44)
			var vent := Rect2(center-box/2,box)
			roofs.draw_rect(vent,Color("0D1423"))
			roofs.draw_rect(vent,Color("282F40"),false,2)
			if variant==2:
				roofs.draw_line(center,Vector2(center.x,r.position.y+7),Color("25293B"),4)
			for k in range(1,7):
				var at := vent.position+Vector2(box.x*k/7,3)
				roofs.draw_line(at,at+Vector2(0,box.y-6),Color("262B3D"),3)
			continue
		var radius := 8 if high else 21
		for i in [-1,1]:
			var hub := center+Vector2(i*radius*1.35,0)
			roofs.draw_rect(Rect2(hub-Vector2.ONE*(radius+3),Vector2.ONE*(radius+3)*2),Color("252C40"))
			roofs.draw_circle(hub,radius,Color("090F1E"))
			for j in 5:
				var spoke := Vector2.from_angle(j*TAU/5)*radius
				roofs.draw_line(hub,hub+spoke*0.8,Color("35394B"),radius*0.35)
			roofs.draw_circle(hub,radius*0.22,INK)
	if high:
		roofs.draw_rect(Rect2(Vector2.ZERO,data.bounds).grow(1100),Color("101D3680"))

func _spill(r: Rect2,side: int,tint: Color) -> void:
	var at := Vector2(r.get_center().x+side*(r.size.x/2-6),r.get_center().y-20)
	var width := minf(0.7*r.size.x,218)
	var slope := Vector2(-side,0.42)*width
	_pool(self,at,width*0.69,Color(tint,0.41))
	for i in range(-2,3):
		var start := at+Vector2(0,i*15)
		for j in 10:
			var a := start+slope*j/10.0
			var b := a+slope/10.0
			var h := Vector2(0,11)
			draw_colored_polygon(PackedVector2Array([a,a+h,b+h,b]),Color(tint,(1-j/10.0)*0.32))
	draw_line(at-Vector2(0,31),at+Vector2(0,40),Color("080914"),10)
	draw_line(at-Vector2(0,29),at+Vector2(0,38),tint,5)
	draw_line(at-Vector2(0,29),at+Vector2(0,38),Color(Color.WHITE,0.68),1.6)

func _foyer() -> void:
	var r: Rect2 = data.safe
	for x in range(0,int(r.size.x),32):
		for y in range(0,int(r.size.y),32):
			var tile := Rect2(r.position+Vector2(x,y),Vector2(31,31)).intersection(r)
			if tile.has_area():
				draw_rect(tile,Color("20202A") if (x+y)%64 else Color("282531"))
	var mat := Rect2(r.get_center()-Vector2(54,41),Vector2(108,82))
	draw_rect(mat.grow(3),Color("100912"))
	draw_rect(mat,Color("6E142D"))
	draw_rect(mat.grow(-6),Color("C07264"),false,2)
	for i in 7:
		draw_line(mat.position+Vector2(14+i*13,12),mat.position+Vector2(14+i*13,70),Color("471027"),3)
	_spill(r,-1,COLD)
	_spill(r,1,HOT)

func _nameplate(canvas: Node2D) -> void:
	if chapter in [2,3]:
		return
	var r: Rect2 = data.safe
	var pos := Vector2(r.get_center().x,r.end.y+(12 if chapter==1 else 6))
	if wall_caps.visible and cam_center.is_finite():
		pos += ((pos-cam_center)*0.042).limit_length(13)
	var brand: String = ["PINK STEP","AFTERGLOW","STARLIGHT","AURELIA","PRISM","VELVET CROWN"][chapter-1]
	var width := 108.0 if chapter==1 else 138.0
	canvas.draw_rect(Rect2(pos-Vector2(width/2,9),Vector2(width,18)),Color("381129"))
	canvas.draw_line(pos-Vector2(width/2,-8),pos+Vector2(width/2,8),HOT,2)
	canvas.draw_string(FONT,pos+Vector2(-width/2,5),brand,HORIZONTAL_ALIGNMENT_CENTER,width,14,Color("FFB1BA"))

func _stairwell(at: Vector2) -> void:
	draw_rect(Rect2(at-Vector2(41,42),Vector2(82,84)),INK)
	for i in 9:
		var step := at+Vector2(-32,-36+i*8)
		var depth := i if at==data.stairs[1] else 8-i
		draw_rect(Rect2(step,Vector2(64,6)),Color("222030").lerp(Color("787081"),depth/9.0))
		draw_line(step,step+Vector2(64,0),Color("B9B2B981"),1.5)
	for side in [-1,1]:
		var rail := at+Vector2(37*side,0)
		draw_line(rail-Vector2(0,39),rail+Vector2(0,39),Color("8A8499"),4)
		for y in [-37,37]:
			draw_circle(rail+Vector2(0,y),4,CREAM)

func _traffic() -> void:
	if chapter>=3:
		var local_view := Rect2(view.position-city.position,view.size)
		for y in range(floori(local_view.position.y/BLOCK.y),ceili(local_view.end.y/BLOCK.y)+1):
			for side in [-1,1]:
				var x := fposmod(y*313+light_time*side*53+side*167,704)
				for k in range(floori(local_view.position.x/704),ceili(local_view.end.x/704)):
					var p := Vector2(k*704+x,y*BLOCK.y-11+side*4)
					traffic.draw_line(p,p+Vector2(side*4,0),Color("AAC7DB99"),2)
					traffic.draw_circle(p-Vector2(side*5,0),1.6,Color("E568788C"))
		return
	for side in [-1,1]:
		for vertical in [true,false]:
			var axis := Vector2.DOWN if vertical else Vector2.RIGHT
			var normal := (Vector2.RIGHT if vertical else Vector2.DOWN)*float(side)
			var span := axis.dot(data.bounds)+1800
			var dir := axis*float(side if vertical else -side)
			var center: Vector2 = data.bounds/2
			var car := center+normal*(normal.abs().dot(center)+WALK+ROAD*0.68)
			car += dir*(fposmod(light_time*246+side*531+(1700 if vertical else 335),span)-span/2)
			if not view.grow(140).has_point(car):
				continue
			traffic.draw_set_transform(car,dir.angle())
			traffic.draw_rect(Rect2(-37,-17,76,38),Color("050813"))
			traffic.draw_rect(Rect2(-36,-17,72,34),Color("455066") if side>0 else Color("603344"))
			traffic.draw_rect(Rect2(-25,-15,47,30),Color("101829"))
			traffic.draw_rect(Rect2(-16,-13,26,26),Color("34384A"))
			for j in [-1,1]:
				var lamp := Vector2(35,j*11)
				traffic.draw_colored_polygon(PackedVector2Array([lamp,lamp+Vector2(85,-19),lamp+Vector2(85,19)]),Color("FFEDBE18"))
				traffic.draw_circle(lamp,3,CREAM)
				traffic.draw_circle(Vector2(-35,j*11),3,Color("FA4862"))
			traffic.draw_set_transform(Vector2.ZERO)

func _street() -> void:
	var building := Rect2(Vector2.ZERO,data.get("lower_bounds",data.bounds))
	if data.has("upstairs") and data.upstairs.grow(400).has_point(cam_center):
		building = data.upstairs
	elif chapter in [1,4,5,6]:
		building.size.y = data.safe.position.y
	if building.encloses(view):
		return
	var porch: Rect2 = data.safe.grow(28)
	var shelter := building.grow(18)
	var slope := Vector2(-0.25,1)
	for i in 145:
		var p := view.position+Vector2(fposmod(i*251-light_time*105-view.position.x,1320),fposmod(i*173+light_time*420-view.position.y,808))
		if not shelter.has_point(p) and not porch.has_point(p):
			live.draw_line(p,p+slope*(7+i%12),Color("AACFE537"),1.4)

func _lights() -> void:
	_street()
	if not wall_caps.visible:
		_nameplate(live)
	_pool(live,hero_at,110,Color("FFE1BC38"))
	for prop in data.props:
		var p: Vector2 = prop.rect.get_center()
		if not view.has_point(p):
			continue
		if prop.label in ["ПУЛЬТ","СЕРВЕР"]:
			for j in 4:
				var pos := p+Vector2(j*6-9,0)
				live.draw_circle(pos,2.4,Color(MINT,0.88 if not pulsate or sin(light_time*5+j*3+p.x)>0 else 0.14))
	if chapter in [3,5]:
		for room in data.rooms:
			var r: Rect2 = room[0]
			if r.size.x<245 or not view.has_point(r.get_center()):
				continue
			var lamp := r.get_center()+Vector2(0,-r.size.y*0.22)
			var value := 0.24-0.09*pow(maxf(0,sin(light_time*7)),12) if pulsate else 0.22
			_pool(live,lamp,184,Color("B6DFFF",value))
			live.draw_line(lamp-Vector2(24,0),lamp+Vector2(24,0),Color("D5F9FF",value*2),4)
			break
	if chapter==2:
		var t := light_time if pulsate else 0.0
		_pool(live,Vector2(570,408),370,Color("AF8EC21B"))
		for j in 24:
			var dot := Vector2(586,410)+Vector2(cos(t*0.35+j)*203,sin(t*0.44+j*2)*156)
			live.draw_line(dot,dot+Vector2(8,3),Color("F5D7FF54"),3)
	for at: Vector2 in data.get("stairs",[]):
		if not view.has_point(at):
			continue
		var tint := MINT if stairs_open else Color("FF567C")
		_pool(live,at,70,Color(tint,0.18))
		if stairs_open:
			var dir := -1 if at==data.stairs[0] else 1
			for i in [-1,0,1]:
				var p := at+Vector2(0,i*16+dir*6*sin(light_time*4))
				for side in [-1,1]:
					live.draw_line(p+Vector2(side*16,-dir*6),p+Vector2(0,dir*5),tint,4)
		else:
			live.draw_line(at-Vector2(32,0),at+Vector2(32,0),tint,6)
	if fountain!=Vector2.ZERO and view.has_point(fountain):
		for i in 6:
			var at := fountain+Vector2.from_angle(i*TAU/6)*24
			var t := fmod(light_time*0.82+i*0.37,1.0) if pulsate else 0.35
			live.draw_arc(at,2+8*t,0,TAU,10,Color(MINT,1-t),2)
			live.draw_circle(at,2,CREAM)
	var kick := 0.0 if cleared or not pulsate else 0.35+0.25*sin(light_time*1.6)
	if chapter==2 and not cleared:
		for i in 4:
			var x := 382.0+i*84
			var c := edge if i%2 else accent
			var sway := (sin(light_time*0.47+i)*59) if pulsate else 0.0
			var pts := PackedVector2Array([Vector2(x-9,235),Vector2(x+9,235),Vector2(x+sway+38,587),Vector2(x+sway-38,587)])
			live.draw_colored_polygon(pts,Color(c,0.053+kick*0.055))
			_pool(live,Vector2(x+sway,535),160,Color(c,0.13+kick*0.095))
	if cleared:
		live.draw_rect(data.exit_rect,Color("7CE8D52E"))
		live.draw_rect(data.exit_rect,Color("71EED1"),false,4)
		live.draw_string(FONT,data.exit_rect.get_center()-Vector2(75,-8),"EXIT",HORIZONTAL_ALIGNMENT_CENTER,150,21,MINT)
