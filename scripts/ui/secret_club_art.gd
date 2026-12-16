extends Node2D
# Static scenery goes into HallCache once. All coordinates also drive walking.
const Fixtures := preload("res://scripts/world/fixtures.gd")
const Ink := preload("res://scripts/entities/character_ink.gd")
const FLOOR := Rect2(62,76,876,412)
const BAR := Rect2(64,156,264,46)
const DJ := Rect2(404,436,200,50)
const TABLE := Vector2(774,192)
const MAYA := Vector2(854,192)
const EMBER := Vector2(796,162)
const PHOTO := Vector2(756,200)
const BLINDS := Rect2(378,56,260,20)
const TABLES := [Vector2(169,287),Vector2(168,389),Vector2(818,405)]
const POTS := [Vector2(93,243),Vector2(908,251),Vector2(908,328),Vector2(716,101)]
const SEATS := [Rect2(72,277,40,167),Rect2(754,82,168,38),Rect2(890,112,38,108),Rect2(878,360,46,117)]
const SPEAKERS := [Rect2(352,438,44,46),Rect2(612,438,44,46),Rect2(332,80,40,58),Rect2(642,80,36,58)]
const SCREENS := [Rect2(682,76,14,106),Rect2(837,278,101,14)]
const OBSTACLES := [BAR,Rect2(62,76,266,92),DJ,Rect2(816,158,65,68),Rect2(248,478,80,10)] + SEATS + SPEAKERS + SCREENS
const WALL := Color("100D1C")
const BRASS := Color("BC8268")
const ROSE := Color("FF3E78")
const AQUA := Color("72D5DD")
const IVORY := Color("FFE8CF")
const SHADOW := Color("0705149A")
const FLOOR_MARK := Color("AD789B")
var _rng := RandomNumberGenerator.new()

static func blocked(at: Vector2) -> bool:
	const BODY := 15.0
	if not FLOOR.grow(-BODY).has_point(at):
		return true
	for rect: Rect2 in OBSTACLES:
		if rect.grow(BODY).has_point(at):
			return true
	for point: Vector2 in POTS:
		if at.distance_squared_to(point)<30*30:
			return true
	for point: Vector2 in TABLES:
		if at.distance_squared_to(point)<56*56:
			return true
	return at.distance_squared_to(TABLE)<61*61

func _draw() -> void:
	_rng.seed = 6046
	_street()
	_floorboards()
	_dance_floor()
	_rug()
	_debris()
	_walls()
	_bar()
	_booths()
	_console()
	_booth_table()
	_maya()
	_lighting()

func _box(r: Rect2,body: Color,top: Color) -> void:
	if GameState.prefs.shadows:
		draw_rect(Rect2(r.position+Vector2(4,6),r.size).grow(2),SHADOW)
		draw_rect(r.grow(4),Color("0905153C"))
	draw_rect(r,WALL)
	draw_rect(r.grow(-2),body)
	var face := r.grow(-3)
	face.size.y -= 3
	draw_rect(face,top)
	draw_line(face.position,Vector2(face.end.x,face.position.y),top.lightened(0.17),1.6)
	draw_line(Vector2(face.position.x,face.end.y),face.end,body.darkened(0.18),1.7)

func _pool(p: Vector2,r: float,c: Color) -> void:
	for i in range(1,19):
		draw_circle(p,r*i/18.0,Color(c,c.a*0.095*(1.0-i*0.038)))

func _star(at: Vector2,r: float,color: Color) -> void:
	var shape := PackedVector2Array()
	for i in 8:
		shape.append(at+Vector2.UP.rotated(i*PI/4)*r*(1.0 if i%2==0 else 0.24))
	draw_colored_polygon(shape,color)

func _street() -> void:
	draw_rect(Rect2(-100,-100,1200,764),Color("0C0D1D"))
	for y in range(-10,565,16):
		for x in range(-20,1010,58):
			if FLOOR.has_point(Vector2(x,y)):
				continue
			draw_rect(Rect2(x+29*((y+10)/16%2),y,56,14),Color("1B1A2E").darkened(_rng.randf_range(0.0,0.38)))
	for i in 135:
		var x := _rng.randf_range(22,978)
		var y := _rng.randf_range(7,53)
		var tint := ROSE if x>338 and x<678 else AQUA
		draw_line(Vector2(x,y),Vector2(x+_rng.randf_range(2,27),y),Color(tint,_rng.randf_range(0.02,0.2)),1.6)
	for s in [-1,1]:
		var x: int = 500+s*479
		draw_line(Vector2(x,3),Vector2(x,562),Color("383046"),8)
		draw_line(Vector2(x,3),Vector2(x,562),Color("111327"),4)
		for y in [119,218,341,438]:
			draw_rect(Rect2(x-8,y,16,6),Color("484153"))
			draw_circle(Vector2(x+4,y+2),1.6,WALL)
	for y in [30,532]:
		draw_line(Vector2(50,y),Vector2(953,y),Color("030512"),4)
		draw_line(Vector2(50,y+3),Vector2(953,y+3),Color("503042"),1.6)
	for i in range(6):
		draw_rect(Rect2(163+i*7,512,4,36),Color("304054"))
	_pool(Vector2(205,506),101,Color(AQUA,0.19))

func _floorboards() -> void:
	draw_rect(FLOOR,WALL)
	for row in 24:
		var start := _rng.randi_range(-70,4)
		while start<940:
			var width := _rng.randi_range(62,124)
			var r := Rect2(start,76+18*row,width-1.6,16.7).intersection(FLOOR)
			start += width
			if not r.has_area():
				continue
			var wood := Color("292035").lerp(Color("392537"),_rng.randf()).lerp(Color("151628"),0.26)
			draw_rect(r,wood)
			if r.size.x>40:
				var p := r.position+Vector2(7,_rng.randf_range(3,12))
				draw_line(p,p+Vector2(r.size.x*0.36,0),Color("CB8D9A0F"),1.6)
	for i in 8:
		draw_rect(FLOOR.grow(-3-i*4),Color("08061412"),false,5)
	draw_rect(Rect2(154,448,100,40),Color("121522"))
	draw_rect(Rect2(158,452,92,34),Color("2E3344"))
	for i in 14:
		draw_line(Vector2(165+i*6,456),Vector2(165+i*6,483),Color("1F2532"),2)

func _dance_floor() -> void:
	var r := Rect2(322,158,364,266)
	draw_rect(r.grow(9),Color("100F20"))
	draw_rect(r.grow(6),Color("704054"),false,2)
	draw_rect(r.grow(2),Color("37253F"),false,2)
	for y in 7:
		for x in 10:
			var tile := Rect2(322+x*36.4,158+y*38,35.1,36.6)
			var tint := Color("251C35") if (x+y)%2 else Color("26233B")
			tint = tint.lerp(Color("442948"),_rng.randf_range(0.0,0.36))
			draw_rect(tile,tint)
			draw_line(tile.position+Vector2(2,2),tile.position+Vector2(32,2),Color("DAABE20C"),1.5)
	var mid := r.get_center()
	for radius in [102,108]:
		for turn in [0.0,PI]:
			draw_arc(mid,radius,turn+0.18,turn+PI-0.18,72,Color(FLOOR_MARK,0.37),2.0)
	for i in 36:
		var unit := Vector2.from_angle(i*TAU/36.0)
		var size := 9 if i%3==0 else 3
		draw_line(mid+unit*92,mid+unit*(92-size),Color(FLOOR_MARK,0.39),2.0)
	# Inlaid moon and glints, deliberately dark with the power off.
	var moon := mid+Vector2(-3,-17)
	var crescent := PackedVector2Array()
	for i in 37:
		crescent.append(moon+Vector2.from_angle(i*1.5*PI/36)*44)
	for i in range(1,28):
		crescent.append(moon+Vector2(16,-16)+Vector2.from_angle(lerpf(4.193,0.519,i/28.0))*32.25)
	draw_colored_polygon(crescent,Color(FLOOR_MARK,0.54))
	_star(moon+Vector2(16,-11),19,Color("E2A97D96"))
	_star(moon+Vector2(43,-31),7,Color("E2A97D78"))
	for side in [-1,1]:
		var p := mid+Vector2(139*side,0)
		draw_line(p,p-Vector2(20*side,0),Color(FLOOR_MARK,0.55),2.0)
		_star(p,9,Color("E2A97D94"))
	draw_string(Ink.FONT,mid+Vector2(-105,61),"L U N A",HORIZONTAL_ALIGNMENT_CENTER,210,26,Color("DAA6A784"))

func _rug() -> void:
	var r := Rect2(702,88,219,179)
	draw_rect(r,Color("241126"))
	draw_rect(r.grow(-3),Color("472037"))
	for margin in [7,11,17]:
		draw_rect(r.grow(-margin),Color(BRASS,0.49 if margin==7 else 0.22),false,1.8)
	for y in 6:
		for x in 8:
			var p := r.position+Vector2(27+x*23,28+y*24)
			draw_arc(p,7.0,0,TAU,4,Color("C573813A"),1.5)

func _debris() -> void:
	var colors := [Color("E1C5FF"),Color("FF507B"),Color("FFCD76"),Color("7AE8DB")]
	for i in 124:
		var at := Vector2(_rng.randf_range(115,896),_rng.randf_range(212,440))
		if i<68:
			at = [Vector2(353,392),Vector2(625,218),Vector2(493,395),Vector2(260,244)][i%4]+Vector2(_rng.randfn(0,40),_rng.randfn(0,21))
		var v := Vector2.from_angle(_rng.randf()*TAU)
		draw_line(at,at+v*_rng.randf_range(1.7,5.6),Color(colors[i%4],_rng.randf_range(0.12,0.64)),1.6)
	for p in [Vector2(270,352),Vector2(350,379),Vector2(693,338),Vector2(289,233)]:
		draw_set_transform(p,_rng.randf_range(-1,1))
		draw_rect(Rect2(-5,-6,16,19),Color("110C1C93"))
		draw_rect(Rect2(-7,-8,14,18),Color("9A8999"))
		draw_rect(Rect2(-5,-6,10,5),Color("783959"))
		draw_line(Vector2(-4,3),Vector2(3,3),Color("49334C"),1.8)
	draw_set_transform(Vector2.ZERO)
	for p in [Vector2(206,231),Vector2(663,397),Vector2(766,370)]:
		draw_arc(p,11,0.3,4.9,17,Color("100B1A91"),2)
		draw_line(p,p+Vector2(10,-6),Color("B375664E"),3)

func _trim(r: Rect2) -> void:
	draw_rect(r,WALL)
	draw_rect(r.grow(-2),Color("72415B"))
	draw_rect(r.grow(-4),Color("302339"))
	draw_rect(r.grow(-6),Color("141225"))
	var along := Vector2.RIGHT if r.size.x>r.size.y else Vector2.DOWN
	var length := maxf(r.size.x,r.size.y)
	var x := r.get_center()-along*length/2.0
	for k in range(4,int(length),73):
		var p := x+along*k
		draw_line(p-along.orthogonal()*7,p+along.orthogonal()*7,Color("574256"),2.6)
		draw_circle(p+along.orthogonal()*4,1.3,BRASS)

func _walls() -> void:
	for r in [Rect2(42,56,916,20),Rect2(42,76,20,412),Rect2(938,76,20,412),Rect2(42,488,118,20),Rect2(248,488,710,20)]:
		_trim(r)
	for r in SCREENS:
		_trim(r)
	for x in [682,938]:
		draw_rect(Rect2(x+2,91,9,47),Color("D77D7C"))
		draw_rect(Rect2(x+4,94,5,39),Color("FFBB8C"))
	for i in 3:
		draw_rect(Rect2(160,488+6*i,88,5),[Color("426272"),Color("141A24"),Color("3C455D")][i])
	draw_line(Vector2(162,489),Vector2(246,489),AQUA,2)
	draw_rect(Rect2(248,478,80,10),Color("0A0B1C"))
	draw_rect(Rect2(250,480,76,5),Color("546580"))
	draw_rect(Rect2(314,475,4,12),BRASS)
	# Service door is swung in. The street entrance is shut and chained.
	_box(Rect2(933,365,31,86),Color("141020"),Color("312337"))
	for y in range(375,449,7):
		draw_line(Vector2(935,y),Vector2(962,y),Color("543145"),2)
	draw_line(Vector2(930,405),Vector2(965,412),Color("AB855A"),4)
	draw_arc(Vector2(948,403),5,PI,TAU,12,IVORY,2)
	draw_rect(Rect2(941,403,14,12),Color("C4825C"))
	draw_rect(Rect2(947,406,3,6),WALL)

func _bar() -> void:
	# Two shuttered bottle bays behind an unlit brass-edged counter.
	_box(Rect2(65,78,259,43),Color("24182A"),Color("141B2D"))
	for i in 18:
		var p := Vector2(76+i*14,94+_rng.randi_range(-3,4))
		var glass := Color("25535C") if i%4==0 else Color("503347") if i%3==0 else Color("49363C")
		draw_rect(Rect2(p-Vector2(2,8),Vector2(4,8)),glass)
		draw_rect(Rect2(p-Vector2(4,2),Vector2(9,17)),glass)
		draw_rect(Rect2(p+Vector2(-2,3),Vector2(5,6)),Color("AB998E"))
	for y in range(79,116,6):
		draw_rect(Rect2(68,y,251,3),Color("080919D7"))
		draw_rect(Rect2(68,y+3,251,1.7),Color("54617A66"))
	for x in [66,193,318]:
		draw_rect(Rect2(x,77,5,43),Color("47384D"))
	draw_rect(Rect2(69,122,254,33),Color("100F20"))
	for x in range(74,308,9):
		draw_rect(Rect2(x,126,6,25),Color("202031"))
	for r in [Rect2(63,118,38,81),Rect2(282,118,43,81),BAR]:
		_box(r,Color("292030"),Color("573342"))
	draw_rect(Rect2(69,191,254,2),BRASS)
	draw_rect(Rect2(68,160,256,2),Color("9B5560"))
	for x in [120,246]:
		draw_rect(Rect2(x,166,35,16),Color("2D2432"))
		for i in 7:
			draw_rect(Rect2(x+4+i*4,168,2,11),Color("453746"))
	_box(Rect2(77,161,39,26),Color("201729"),Color("494055"))
	draw_rect(Rect2(80,164,33,8),Color("0C0D1D"))
	for i in 6:
		draw_rect(Rect2(82+i*5,175,3,3),Color("98848B"))
	for p in [Vector2(158,171),Vector2(172,175),Vector2(181,170),Vector2(295,172)]:
		draw_circle(p,7,WALL)
		draw_circle(p,5.7,Color("4D6977"))
		draw_circle(p,4.3,Color("273040"))
		draw_arc(p,5,3.8,5.8,9,Color("A8BEBC"),1.8)
	for x in [209,225]:
		draw_circle(Vector2(x,177),8,Color("291E2E"))
		draw_circle(Vector2(x,174),6,Color("9A695B"))
		draw_line(Vector2(x,174),Vector2(x-3,163),Color("CF9D7B"),3)

func _booths() -> void:
	for r in SEATS:
		if GameState.prefs.shadows:
			draw_rect(Rect2(r.position+Vector2(4,6),r.size).grow(2),SHADOW)
		Fixtures.paint(self,{"rect":r,"label":"VIP-ДИВАН","color":Color("4D2240")},_rng,ROSE,AQUA)
		draw_rect(r,Color("150C2B65"))
	for p in TABLES:
		draw_circle(p+Vector2(5,7),43,SHADOW)
		draw_circle(p,41,WALL)
		draw_circle(p,38,Color("9C604E"))
		draw_circle(p,36,Color("513346"))
		draw_arc(p,31,0,TAU,32,Color("80505A"),1.7)
		var tilt := -0.75 if p==TABLES[1] else 0.54 if p==TABLES[2] else 0.0
		_chair(p+Vector2(-13,-6).rotated(tilt),tilt-0.18)
		_chair(p+Vector2(12,6).rotated(tilt),tilt+0.35+PI)
	for p in POTS:
		draw_circle(p+Vector2(5,6),20,SHADOW)
		draw_circle(p,16,Color("734354"))
		draw_circle(p,13,WALL)
		for i in 12:
			var v := Vector2.from_angle(i*2.4)*_rng.randf_range(13,26)
			var n := v.orthogonal()*0.22
			draw_colored_polygon(PackedVector2Array([p,p+v*0.52+n,p+v,p+v*0.5-n]),Color("235059") if i%2 else Color("337068"))
			draw_line(p+v*0.2,p+v*0.91,Color("75ADB074"),1.65)

func _chair(p: Vector2,angle: float) -> void:
	draw_set_transform(p,angle)
	_box(Rect2(-12,-14,24,28),Color("331D2A"),Color("965265"))
	draw_rect(Rect2(-8,-10,16,18),Color("432336"))
	for x in [-8,8]:
		draw_line(Vector2(x,5),Vector2(x,21),Color("945847"),3)
	draw_rect(Rect2(-13,15,26,6),Color("522C3A"))
	draw_line(Vector2(-11,16),Vector2(11,16),Color("CB7D64"),1.8)
	for s in [-1,1]:
		for t in [-1,1]:
			var a := Vector2(s*8,t*9)
			var b := a+Vector2(s*5-3,t*4-7)
			draw_line(a,b,Color("160E22"),6)
			draw_line(a,b,Color("BF7A61"),3)
			draw_rect(Rect2(b-Vector2(2,2),Vector2(4,4)),Color("E0AB79"))
	draw_set_transform(Vector2.ZERO)

func _console() -> void:
	for r in SPEAKERS:
		Fixtures.paint(self,{"rect":r,"label":"КОЛОНКИ","color":Color("30223A")},_rng,Color("85526F"),AQUA)
	_box(DJ,Color("241B2D"),Color("3E3040"))
	for x in [452,556]:
		var p := Vector2(x,456)
		draw_circle(p,19,WALL)
		draw_arc(p,15,0,TAU,20,Color("62536C"),2)
		draw_circle(p,6,Color("7D4A64"))
		draw_circle(p,1.8,IVORY)
		draw_line(p+Vector2(19,-13),p+Vector2(11,6),Color("9C8FA3"),2)
		draw_rect(Rect2(x-29,441,5,7),Color("976170"))
	Fixtures.paint(self,{"rect":Rect2(479,439,50,37),"label":"ПУЛЬТ"},_rng,ROSE,AQUA)
	draw_rect(DJ,Color("0D10264B"))

func _booth_table() -> void:
	var p := TABLE
	if GameState.prefs.shadows:
		draw_circle(p+Vector2(4,8),48,SHADOW)
		draw_circle(p+Vector2(4,6),51,Color("08061355"))
	draw_circle(p,46,WALL)
	draw_circle(p,44,Color("B77357"))
	draw_circle(p,42,Color("502739"))
	draw_circle(p+Vector2.UP*2,39,Color("6F3C48"))
	draw_arc(p,38,3.55,5.75,24,Color("CA8871"),2)
	draw_arc(p,31,0.12,2.64,28,Color("925361"),1.7)
	# Faceted ashtray, crumpled filter, glass of melting ice, abandoned coaster.
	var tray := p+Vector2(14,-16)
	draw_circle(tray+Vector2(3,3),13,SHADOW)
	draw_circle(tray,12,Color("CAB4AE"))
	draw_circle(tray,9,Color("483747"))
	for i in 5:
		var v := Vector2.from_angle(1.2566*i)
		draw_line(tray+v*9,tray+v*12,Color("765769"),4)
		draw_circle(tray+v*5,1.3,Color("978894"))
	draw_line(tray-Vector2(3,3),tray+Vector2(3,1),IVORY,2.0)
	draw_line(tray,tray+Vector2(4,2),Color("D07B45"),2.0)
	var glass := p+Vector2(16,16)
	draw_circle(glass+Vector2(3,5),11,SHADOW)
	draw_circle(glass,10,Color("ACC6CC"))
	draw_circle(glass,8,Color("6A5362"))
	draw_circle(glass+Vector2(0,1),6.5,Color("B7582F"))
	draw_arc(glass,9,3.2,5.4,8,Color("FFF2D4"),2.0)
	draw_rect(Rect2(glass+Vector2(-5,-4),Vector2(5,5)),Color("FFCCA5"))
	draw_rect(Rect2(glass+Vector2(1,1),Vector2(4,4)),Color("FFDCB5"))
	draw_arc(p+Vector2(-16,-16),9,0.4,5.1,14,Color("C783747A"),1.8)
	draw_line(p-Vector2(28,16),p-Vector2(7,22),Color("331E2D95"),1.8)

func _wheel(center: Vector2,side: int) -> void:
	# A slight camber exposes an elliptical rim and the spokes from above.
	draw_set_transform(center,0.0,Vector2(1.0,0.36))
	draw_circle(Vector2.ZERO,26,WALL)
	draw_circle(Vector2.ZERO,21,Color("263449"))
	for i in 12:
		var tip := Vector2.from_angle(TAU*i/12.0)*21
		draw_line(Vector2.ZERO,tip,Color("94A5BA"),1.5)
	draw_arc(Vector2.ZERO,23,0,TAU,40,Color("8AA3AF"),3.2)
	draw_arc(Vector2.ZERO,20,0,TAU,40,Color("C2E4DA"),2.2)
	draw_arc(Vector2.ZERO,23,PI+0.12,TAU-0.18,20,Color("ECF3DB") if side<0 else Color("DB91A0"),3.5)
	draw_set_transform(Vector2.ZERO)
	draw_circle(center,3.4,WALL)
	draw_circle(center,2,Color("D7DBCF"))

func _maya() -> void:
	var p := MAYA
	var coat := Color("227276")
	var trim := Color("62CBD0")
	var skin := Color("EC957A")
	if GameState.prefs.shadows:
		draw_circle(p+Vector2(3,5),35,Color("080514A6"))
	for side in [-1,1]:
		var a := p+Vector2(0,side*27)
		_wheel(a,side)
		Ink.segment(self,p+Vector2(10,side*16),p+Vector2(23,side*19),Color("435464"),4)
		Ink.segment(self,p+Vector2(18,side*16),p+Vector2(-27,side*15),Color("768898"),4)
		draw_circle(p+Vector2(-27,side*16),4,WALL)
		draw_circle(p+Vector2(-27,side*16),2,Color("9AC5BF"))
	draw_rect(Rect2(p-Vector2(24,18),Vector2(43,36)),WALL)
	draw_rect(Rect2(p+Vector2(12,-18),Vector2(6,36)),Color("675069"))
	draw_line(p+Vector2(16,-17),p+Vector2(16,17),Color("A57982"),2)
	# Feet under a woven blanket, tucked between the armrests.
	for side in [-1,1]:
		draw_rect(Rect2(p+Vector2(-35,side*7-5),Vector2(12,10)),Color("17162C"))
		draw_line(p+Vector2(-31,side*7-2),p+Vector2(-27,side*7-2),Color("A9898C"),2)
	draw_rect(Rect2(p-Vector2(29,14),Vector2(27,28)),Color("A74C57"))
	for y in [-10,2,10]:
		draw_line(p+Vector2(-27,y),p+Vector2(-5,y),Color("D38B76"),3)
	for x in [-23,-14]:
		draw_line(p+Vector2(x,-14),p+Vector2(x,14),Color("632F4B"),3)
		draw_line(p+Vector2(x+2,-14),p+Vector2(x+2,14),Color("F9B587"),1.8)
	for i in 6:
		draw_rect(Rect2(p+Vector2(-31,-13+i*5),Vector2(4,2)),Color("FED1A6"))
	draw_rect(Rect2(p-Vector2(10,15),Vector2(20,30)),coat)
	for side in [-1,1]:
		var shoulder := p+Vector2(1,13*side)
		var elbow := p+Vector2(-15,18*side)
		var wrist := p+(Vector2(-36,-20) if side<0 else Vector2(-21,6))
		Ink.segment(self,shoulder,elbow,coat,10)
		Ink.segment(self,elbow,wrist,coat.darkened(0.23),8)
		draw_line(shoulder+Vector2(0,side*3),elbow+Vector2(0,side*3),trim,2)
		draw_circle(wrist,4.6,skin)
	# Hand reaches to the edge of the tabletop.
	draw_line(p+Vector2(-36,-20),p+Vector2(-45,-20),skin,5)
	draw_line(p+Vector2(-41,-20),p+Vector2(-46,-17),Color("FFBE98"),2)
	draw_line(p+Vector2(-44,-21),EMBER,Color("3C1D31"),4)
	draw_line(p+Vector2(-44,-21),EMBER,Color("FFF5CE"),2.4)
	draw_line(p+Vector2(-43,-20),p+Vector2(-47,-23),Color("DD855B"),2.5)
	draw_line(p+Vector2(-43,-22),p+Vector2(-45,-24),skin,2)
	# Silver bob, side part, crescent earring.
	draw_circle(p,14,WALL)
	draw_circle(p+Vector2(-3,0),10.5,skin)
	draw_circle(p+Vector2(2,0),12.5,Color("87768C"))
	draw_circle(p+Vector2(1,-2),11.2,Color("CBBACA"))
	for side in [-1,1]:
		draw_line(p+Vector2(6,8*side),p+Vector2(-10,10*side),Color("94859D"),5.8)
		draw_line(p+Vector2(7,6*side),p+Vector2(-9,8*side),Color("DDCAD0"),2.6)
	draw_arc(p,11,3.6,5.97,10,Color("FFF7DF"),2.6)
	draw_line(p-Vector2(8,3),p+Vector2(3,-1),Color("9C899F"),2)
	draw_circle(p+Vector2(-6,11),2.3,Color("FFBD63"))

func _lighting() -> void:
	# Split reflections from a covered window. Shafts stay on the dance floor.
	var shutter := BLINDS
	_box(shutter.grow(3),Color("703047"),Color("34102B"))
	_pool(Vector2(501,78),199,Color(ROSE,0.16))
	for i in 4:
		draw_rect(Rect2(380,58+i*5,256,2),Color("FF3442") if i==3 else Color("FF4674") if i%2 else Color("AA234B"))
	for x in [393,508,622]:
		draw_rect(Rect2(x,56,4,20),WALL)
	for i in 8:
		var start := Vector2(382+i*32,77)
		var length := 188.0+sin(i*1.35)*25.0
		var shift := Vector2(-length*0.57,length)
		for j in 9:
			var a := start+shift*(float(j)/9)
			var b := start+shift*((j+1.0)/9)
			var w := Vector2(20,0)
			draw_colored_polygon(PackedVector2Array([a,a+w,b+w,b]),Color(ROSE,0.18*(1.0-j/9.0)))
	for p in [Vector2(182,80),Vector2(80,254),Vector2(743,90),Vector2(931,222),Vector2(486,482)]:
		_pool(p,121,Color(AQUA,0.15))
	for x in [164,738]:
		draw_rect(Rect2(x-23,64,46,6),Color("38758E"))
		draw_rect(Rect2(x-19,66,38,2),Color("ABF6E1"))
	_pool(Vector2(854,156),113,Color("47B6CB44"))
	_pool(TABLE,80,Color("ED977A39"))
	_pool(Vector2(881,278),120,Color("D82B5C34"))
	draw_rect(Rect2(845,282,75,3),Color("F32A3C"))
	draw_rect(Rect2(848,283,66,2),Color("F9857C"))
