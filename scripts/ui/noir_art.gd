extends Node2D
# A 640x360 ink plate, painted once per dialogue beat.
const NIGHT := Color("09080C")
const CUT := Color("050508")
const WALL := Color("1F1E24")
const GREY := Color("534F57")
const WHITE := Color("EAE6DF")
const RED := Color("C81D25")
const STEEL := Color("A19B9F")
const FONT := preload("res://assets/pink_step/russoone.ttf")

var place := ""
var actor := ""
var _rng := RandomNumberGenerator.new()

func _box(x: float,y: float,w: float,h: float,col: Color) -> void:
	draw_rect(Rect2(x,y,w,h),col)

func _edge(x: float,y: float,x2: float,y2: float,col: Color,w:=1.0) -> void:
	draw_line(Vector2(x,y),Vector2(x2,y2),col,w)

# Integer paths on the pixel grid, with two-tone cuts for highlights.
func _path(coords: Array,col: Color,width:=0.0) -> void:
	var points := PackedVector2Array()
	for i in range(0,coords.size(),2):
		points.append(Vector2(coords[i],coords[i+1]))
	if width>0:
		draw_polyline(points,col,width)
	else:
		draw_colored_polygon(points,col)

func _haze(x: float,y: float,r: float,col: Color,intensity: float) -> void:
	for i in range(36,0,-1):
		var a := intensity*(1.0-i/37.0)/15.0
		draw_circle(Vector2(x,y),r*i/36.0,Color(col,a))

func _draw() -> void:
	_rng.seed = 713
	_box(0,0,640,360,NIGHT)
	match place:
		"menu","police","phone","guest":
			_alley()
		"singer","tape":
			_rehearsal()
		"mirror","hands":
			_mirror()
		_:
			_room()
	# Grain is stable between frames, including a return to the previous line.
	for i in 1850:
		_box(_rng.randi_range(0,639),_rng.randi_range(0,359),_rng.randi_range(1,3),1,
			Color(WHITE,0.055) if i%3==0 else Color(CUT,0.21))
	if place=="menu":
		for x in range(0,640,4):
			var veil := 0.96-0.66*smoothstep(92,352,x)
			_box(x,0,4,360,Color(NIGHT,veil))
	else:
		match actor:
			"sister": _singer()
			"police": _officers()
			"signal","unknown": _terminal()
		for y in range(192,360,2):
			_box(0,y,640,2,Color(NIGHT,smoothstep(192,276,y)))
		for i in 32:
			var alpha := (1.0-i/32.0)*0.63
			_box(0,2*i,640,2,Color(NIGHT,alpha))
			_box(i*3,0,3,259,Color(NIGHT,alpha))
			_box(637-i*3,0,3,259,Color(NIGHT,alpha))
		if place=="police":
			_haze(439,194,88,RED,0.45)

func _wire(a: Vector2,b: Vector2,sag: int,col: Color,w:=1.0) -> void:
	var pts := PackedVector2Array()
	for i in 35:
		var t := i/34.0
		pts.append((a.lerp(b,t)+Vector2(0,4*t*(1-t)*sag)).round())
	draw_polyline(pts,col,w)

func _skyline(start_x: int,end_x: int,base: int,glow: Color) -> void:
	for depth in 2:
		var x := start_x
		while x<end_x:
			var w := _rng.randi_range(19,53)
			var roof := base-_rng.randi_range(82,185)+depth*59
			var col := Color("37353B") if depth==0 else WALL
			_box(x,roof,w,base-roof,col)
			_box(x+4,roof-7,14,9,col)
			_box(x+9,roof-28,1,25,col)
			_box(x+6,roof-25,8,1,col)
			if _rng.randi()%4==0:
				_box(x+9,roof-30,2,2,RED)
			for yy in range(roof+5,base-5,8):
				for xx in range(x+4,x+w-5,7):
					if _rng.randf()<0.33:
						_box(xx,yy,4,3,Color(glow,_rng.randf_range(0.13,0.55)))
			x += w+_rng.randi_range(0,4)

func _alley() -> void:
	_box(0,0,640,232,Color("3F3C46"))
	_haze(356,153,248,Color("A19A9A"),0.84)
	_skyline(0,640,217,Color("ADA6A7"))
	# Perspective converges on a wet cross street.
	_box(0,210,640,150,Color("16151B"))
	_path([313,210,404,210,628,360,72,360],Color("37343A"))
	_path([0,0,203,0,203,46,279,80,279,114,311,131,311,214,0,342],Color("131217"))
	_path([640,0,524,0,524,28,443,71,443,112,407,125,407,213,640,324],Color("121116"))
	for side: int in [-1,1]:
		var inner := 359+side*61
		_box(inner-2,84,5,129,Color("19171F"))
		for i in 8:
			var x := inner+side*(i*32)
			var ex := x+side*25
			_edge(x,29,x,215+i*12,CUT,4)
			for j in 5:
				var y := 100+j*21+(j-4)*i*5
				_path([x,y,ex,y-6,ex,y+10+i*3,x,y+14+i*3],Color("28252D"))
				_edge(x+side*9,y-2,x+side*9,y+13+i*3,CUT,2)
				_edge(x,y+15+i*3,ex,y+11+i*3,GREY)
				if (i+side+j)%4==0:
					_edge(x+side*3,y+1,x+side*6,y+9+i,STEEL,4)
		# External stairs, ledges and downspouts.
		for i in 4:
			var base := 48+i*46
			var left := inner+side*38
			_edge(left,base,left+side*95,base-15,CUT,5)
			_edge(left,base-17,left+side*95,base-32,CUT,2)
			for j in 13:
				_edge(left+side*j*8,base-j*1.25,left+side*j*8,base-17-j*1.25,CUT)
			_edge(left,base,left+side*67,base+32,CUT,5)
		_edge(inner+side*26,0,inner+side*26,225,CUT,6)
		_edge(inner+side*24,0,inner+side*24,223,GREY)
	for i in 5:
		_wire(Vector2(111,13*i-42),Vector2(559,i*14-60),89+(i%3)*16,CUT,2 if i%2 else 1)
	_wire(Vector2(349,-22),Vector2(218,102),47,CUT,3)
	_box(268,50,24,110,CUT)
	_box(270,52,20,104,Color("4D171E"))
	_box(271,53,18,102,Color("20141A"))
	_haze(279,112,54,RED,0.26)
	draw_circle(Vector2(280,65),6,RED)
	draw_circle(Vector2(282,63),5,Color("221319"))
	for i in 4:
		draw_string(FONT,Vector2(272,91+i*18),"LUNA"[i],HORIZONTAL_ALIGNMENT_CENTER,16,15,RED)
	_edge(411,84,438,87,RED,2)
	_box(401,123,7,59,Color("90212A"))
	_box(402,125,2,50,Color("E63537"))
	_haze(406,149,53,RED,0.29)
	for i in 370:
		var x := _rng.randi_range(24,625)
		var y := _rng.randi_range(216,360)
		if abs(x-356)>70+(y-210)*2:
			continue
		var col := Color("BAB2B0") if i%4==0 else NIGHT
		if abs(x-406)<15 or abs(x-276)<20:
			col = RED
		_box(x,y,_rng.randi_range(1,7)+(y-216)/9,1,Color(col,_rng.randf_range(0.06,0.5)))
	# Reflected street lamps and asphalt.
	_haze(355,201,60,Color("C6B9B7"),0.36)
	_box(342,190,17,2,Color("E2DAD6"))
	_box(365,190,9,2,Color("E2DAD6"))
	_edge(318,209,59,333,Color("58545D"),2)
	_edge(401,209,637,305,Color("575259"),2)
	if place=="guest":
		_box(414,62,148,34,NIGHT)
		_box(415,63,146,1,RED)
		draw_string(FONT,Vector2(427,85),"AFTERGLOW",HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("E4D9D5"))
	if place=="police":
		for x in [309,431]:
			_path([x,211,x+1,181,x+10,176,x+25,157,x+81,157,x+98,177,x+106,181,x+109,211],CUT)
			_path([x+16,177,x+28,161,x+78,161,x+92,177],Color("434149"))
			_box(x+30,153,46,5,NIGHT)
			_box(x+32,153,22,4,RED)
			_box(x+55,153,17,4,STEEL)
			_haze(x+37,154,42,RED,0.72)
			for dx in [8,79]:
				_box(x+dx,184,21,5,WHITE)
				_haze(x+dx+10,186,25,WHITE,0.32)

func _rehearsal() -> void:
	_box(0,0,640,240,Color("141318"))
	# Acoustic wall, mirror panes and the wooden practice rail.
	for i in 12:
		var x := 16+i*54
		_box(x,52,52,152,Color("2B292F") if i%2 else Color("2E2C32"))
		_box(x+1,53,1,150,Color("49454D"))
		_path([x,99,x+52,68,x+52,78,x,114],Color(WHITE,0.041))
		_path([x,117,x+52,83,x+52,85,x,119],Color(WHITE,0.051))
		_box(x+6,195,40,1,GREY)
		_box(x+6,198,40,2,WALL)
	_box(0,146,640,7,NIGHT)
	_box(0,145,640,1,STEEL)
	_box(0,148,640,1,GREY)
	for x in range(8,640,89):
		_box(x,152,4,10,NIGHT)
		_box(x-2,159,9,3,NIGHT)
	_box(0,203,640,4,CUT)
	_box(0,207,640,153,Color("302E34"))
	for i in range(-10,11):
		_edge(320+i*28,207,320+i*82,345,Color("19181F"),2)
	for y in [210,215,223,236,255,282]:
		_box(0,y,640,1,NIGHT)
		_box(0,y+1,640,1,GREY)
	for x in [80,248,382,500]:
		_edge(x,29,x-90,0,GREY,2)
		_edge(x,31,x+100,0,GREY,2)
		_box(x-21,24,76,6,CUT)
		_box(x-18,27,64,1,STEEL if x==248 or x==382 else WALL)
	_wire(Vector2(350,0),Vector2(571,3),47,CUT,2)
	# Overlapping cones give a dusty, uneven key light.
	for i in range(16):
		_path([245,29,270,29,351-i*4,223,14+i*6,223],Color("E6DED3",0.021))
		_path([434,30,452,30,563-i*2,220,382+i*5,220],Color("A8A2AE",0.008))
	_haze(225,113,139,WHITE,0.49)
	_box(242,28,33,3,WHITE)
	_box(436,30,22,2,STEEL)
	_haze(256,30,51,WHITE,0.46)
	# Floor amp, grille, pilot and a coiled lead.
	for x in [416,510]:
		_box(x,158,78,59,CUT)
		_box(x+2,159,74,1,GREY)
		_box(x+5,162,68,7,WALL)
		for j in 7:
			draw_circle(Vector2(x+12+j*7,165),1.6,STEEL)
		_box(x+65,164,4,2,RED)
		for j in 13:
			_box(x+5,173+j*3,67,1,Color("302D36"))
		_box(x+29,185,20,5,CUT)
		_box(x+32,187,14,1,STEEL)
		_wire(Vector2(x+59,167),Vector2(x+4,226),26,CUT,2)
	_wire(Vector2(424,218),Vector2(323,224),12,CUT,2)
	_wire(Vector2(380,225),Vector2(267,224),8,CUT)
	# Spare stand, hanging headphones and a tiny red recording lamp.
	_edge(387,111,387,218,NIGHT,3)
	_edge(388,117,388,211,STEEL)
	_edge(367,221,387,206,NIGHT,3)
	_edge(405,222,387,206,NIGHT,3)
	_edge(343,94,410,124,CUT,3)
	draw_circle(Vector2(343,94),5,CUT)
	draw_arc(Vector2(396,128),10,PI,TAU,15,NIGHT,3)
	_box(385,128,5,11,NIGHT)
	_box(403,128,6,11,NIGHT)
	_wire(Vector2(406,137),Vector2(383,147),26,NIGHT)
	_box(507,69,67,20,NIGHT)
	draw_circle(Vector2(520,79),3,RED)
	draw_string(FONT,Vector2(533,84),"REC",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("BF4145"))
	_haze(518,79,34,RED,0.2)
	_box(0,0,56,219,NIGHT)
	for i in 9:
		_box(i*8,0,3,220,Color("18171C"))
	if place=="tape":
		for x in [0,553]:
			_box(x,0,87,224,Color(CUT,0.81))
		_box(0,196,640,44,Color(CUT,0.54))
		_box(335,190,224,68,CUT)
		for i in 19:
			_box(351+i*10,198,6,33,WALL)
			_box(351+i*10,202+(7*i)%23,6,3,STEEL)
			_box(352+i*10,193,3,2,RED if i%5==1 else GREY)

func _singer() -> void:
	# A backlit profile, one hand on the mic. The ribbon survives in colour.
	var shade := Color("17161C")
	var rim := Color("D3CAC3")
	# Low ponytail and the knot behind her neck.
	_path([154,89,132,88,118,101,110,124,111,151,98,174,113,161,109,175,
		126,166,135,151,143,131,160,119],NIGHT)
	_path([137,90,121,96,112,112,107,139,110,153,111,124,121,104,144,95],GREY)
	_path([148,93,136,127,132,151,123,164,130,148,135,122],shade)
	# Forehead, eyelashes, nose and singing mouth.
	_path([146,129,161,113,156,98,154,73,170,54,190,49,209,53,221,64,
		226,77,225,86,227,90,226,94,232,101,233,104,227,106,228,110,223,112,
		227,115,225,119,224,125,220,128,201,126,194,139,208,156,153,153],Color("29262C"))
	_path([219,69,224,77,223,88,225,95,232,102,226,105,227,109,221,112,
		225,116,222,125,201,125],rim,1.8)
	_path([203,103,214,106,220,104,217,102,220,99,215,95,206,95],GREY)
	_path([201,92,211,95,221,90,217,95,208,97],CUT)
	_edge(211,94,214,90,CUT)
	_edge(218,94,223,91,CUT)
	_edge(217,113,225,112,CUT,2)
	_edge(221,117,225,116,GREY)
	_path([160,111,176,107,192,119,209,127,199,129,194,145,159,137],NIGHT)
	# Loose bangs with a light rim and cutout highlights.
	_path([138,101,140,79,147,62,165,47,190,44,209,47,226,60,231,74,
		231,90,235,96,225,91,219,83,217,72,211,83,213,94,203,83,201,71,
		195,91,190,105,194,122,184,114,181,99,172,102,166,120,146,129],CUT)
	_path([139,88,142,72,152,56,167,48,189,44,208,46,221,53,230,65,231,75],rim,2)
	_path([157,59,168,51,190,49,209,54,195,53,177,57,169,63],GREY)
	_path([163,67,176,58,197,54,210,61,195,59,185,64,181,62,174,67],shade)
	_path([207,53,219,63,224,79,227,83,225,67,219,57],STEEL)
	_path([200,62,199,76,187,96,187,106,184,92],Color("38353B"))
	_path([178,75,166,89,155,108,159,88,168,80],shade)
	_edge(193,76,188,86,GREY,2)
	_edge(156,62,148,77,GREY,2)
	# Star earring.
	_path([180,103,182,108,187,108,183,112,184,117,180,114,176,117,177,112,173,108,178,108],WHITE)
	# Dress, neckline and cloth folds.
	_path([162,125,182,137,198,129,205,141,219,161,236,186,225,212,222,245,
		228,273,104,267,125,225,118,191,121,156,139,141],CUT)
	_path([161,125,180,135,197,128,202,134,182,144,159,135],shade)
	_path([124,174,130,151,159,134,147,151,139,176,133,223],shade)
	_path([137,196,164,174,151,217,158,239,135,236],Color("211F26"))
	_path([201,140,208,149,220,165,225,177],rim,2)
	_path([151,130,130,144,120,159,119,188],STEEL,2)
	# Mic and lead, behind the knuckles.
	_wire(Vector2(288,165),Vector2(346,229),33,CUT,2)
	_path([255,121,264,114,291,163,286,167],NIGHT)
	_edge(264,117,290,162,STEEL,2)
	draw_circle(Vector2(252,111),13,CUT)
	draw_circle(Vector2(251,110),11,Color("343239"))
	draw_arc(Vector2(252,111),12,3.8,6.52,18,WHITE,1.8)
	for i in range(-2,3):
		_edge(246+i*3,107-i,250+i*3,115-i,CUT)
	_edge(243,118,262,105,CUT,4)
	_edge(244,118,261,106,STEEL)
	# Forearm, palm, bent finger joints and red satin around the wrist.
	_path([158,166,180,169,192,202,210,188,239,153,249,139,252,131,
		258,124,265,121,272,124,278,132,278,137,275,141,270,142,265,147,
		253,153,236,187,223,211,201,234,184,237,164,221,147,180],NIGHT)
	_path([195,206,213,183,243,150,250,137,254,128,266,121,273,125,278,133],rim,2)
	_path([162,161,176,162,184,177,193,203,184,211,177,188],Color("302C33"))
	_path([197,225,225,199,247,161,239,180,227,207,206,229],GREY)
	for i in 3:
		_edge(264+i*3,127+i*4,273+i*2,126+i*4,GREY,1.4)
	_path([234,153,240,144,255,155,251,164],RED)
	_path([247,158,268,168,300,163,324,169,301,167,273,175,259,171],Color("AA1823"))
	_path([250,155,268,156,284,168,303,185,323,183,309,191,299,188,273,166,255,163],RED)
	_edge(240,146,252,154,Color("F67C76"),2)
	_path([140,90,119,78,116,95,135,100,124,115,141,112,146,95],Color("92212B"))
	_edge(142,93,135,109,RED,4)

func _room() -> void:
	var dawn := place=="dawn"
	var office := place in ["debts","log","window"]
	var sky := Color("C4B7AC") if dawn else Color("524F59")
	var glass := Color("413C41") if dawn else Color("222128")
	_box(0,0,640,248,WALL)
	# The narrow apartment window becomes a glass wall high above the city.
	var start := 26 if office else 338
	var end := 637 if office else 587
	_box(start,0,end-start,192,sky)
	_haze(480,136,188,Color("E1D2C6"),0.63 if dawn else 0.28)
	if dawn:
		draw_circle(Vector2(496,104),35,Color("E7DACA"))
	_skyline(start,end,198,WHITE)
	_box(end,0,640-end,240,WALL)
	for y in range(0,187,4):
		_box(start,y,end-start,2,Color(glass,0.12))
	_box(start-7,0,10,199,NIGHT)
	_box(end-4,0,8,198,CUT)
	_box(start-12,186,end-start+26,15,CUT)
	_box(start-11,186,end-start+22,1,STEEL)
	_box(start,192,end-start,2,glass)
	for x in range(end-116,start,-120):
		_box(x,0,7,187,CUT)
		_box(x+1,0,1,186,GREY)
	for i in 190:
		var x := _rng.randi_range(start,end)
		var y := _rng.randi_range(-12,163)
		var h := _rng.randi_range(1,21)
		_box(x,y,1,h,Color(WHITE,0.105))
		_box(x+1,y+h,1,2,Color(CUT,0.34))
	if not office:
		_wire(Vector2(338,71),Vector2(585,25),35,Color("1F1E26"),2)
		_wire(Vector2(338,82),Vector2(585,27),31,Color("26252B"))
		_box(553,0,5,186,NIGHT)
		_box(538,38,34,4,NIGHT)
		for y in range(0,71 if dawn else 97,9):
			_path([325,y,597,y-20,597,y-14,325,y+7],NIGHT)
			_edge(325,y+7,597,y-14,GREY)
		_edge(563,0,563,107,NIGHT)
		draw_circle(Vector2(563,107),2,NIGHT)
		_box(0,0,320,228,Color("151419"))
		for i in 24:
			var x := 9+i*12
			_box(x,88,10,_rng.randi_range(15,86),Color("38363E"))
			_box(x+1,93,7,2,GREY)
			_box(x+1,98,7,1,GREY)
		_box(0,133,312,8,NIGHT)
		_box(0,132,312,1,GREY)
		var light := Color("DCD3CA")
		# Angled desk light and its pool of reflected light on the papers.
		_edge(580,212,607,137,CUT,6)
		_edge(607,137,555,105,CUT,6)
		_edge(581,210,609,136,GREY)
		_edge(608,135,555,103,STEEL)
		draw_circle(Vector2(607,137),7,NIGHT)
		draw_circle(Vector2(607,137),3,GREY)
		_path([536,123,562,144,518,217,398,216],Color(light,0.18))
		_path([550,99,567,110,570,147,520,120],CUT)
		_edge(556,102,567,111,GREY,2)
		_edge(524,123,566,146,light,4)
		_haze(541,139,65,light,0.38)
		_box(560,208,46,9,NIGHT)
		# A photo in the corner held by one red pin.
		_path([606,57,635,64,624,105,596,96],Color("8D8684"))
		_path([608,60,633,66,625,96,601,90],WALL)
		draw_circle(Vector2(619,63),2,RED)
	_box(0,215,640,84,NIGHT)
	_box(292,214,348,2,GREY)
	for i in 17:
		_box(_rng.randi_range(302,617),_rng.randi_range(218,245),_rng.randi_range(9,65),1,WALL)
	if place!="window":
		for i in (6 if place in ["contract","debts","log"] else 2):
			var x := 377+i*19
			var y := 225+i*3
			_path([x,y,x+64,y-6,x+111,y+4,x+42,y+13],STEEL if i%2 else GREY)
			_edge(x+22,y+1,x+78,y-2,WALL)
			_edge(x+32,y+4,x+74,y+1,WALL)
	if office:
		_box(509,196,93,22,NIGHT)
		for i in 5:
			_box(505+i*3,197+i*4,84,2,Color("827B7D"))
		_box(511,199,26,12,RED)
		_box(434,194,41,20,NIGHT)
		_box(434,192,41,3,STEEL)
		_box(439,197,29,1,RED)
	else:
		# Tea cup, spoon, steam and the pharmacy parcel.
		draw_arc(Vector2(435,192),10,1.3,4.89,15,STEEL,4)
		_path([433,179,471,179,467,215,438,215],GREY)
		_path([450,179,470,179,464,214,452,214],STEEL)
		_path([453,179,469,179,466,204,461,212,460,188],Color("DED6CF"))
		_edge(433,179,471,179,WHITE,2)
		_edge(458,178,477,155,GREY,2)
		_haze(483,207,52,Color("E5DAD1"),0.22)
		if place=="room":
			_path([501,193,537,188,545,191,543,213,504,217],Color("A19A9A"))
			_path([537,188,545,191,543,213,537,215],GREY)
			_box(516,195,3,13,RED)
			_box(511,200,13,3,RED)
		else:
			_box(495,199,38,17,CUT)
			_box(498,201,32,8,STEEL)
			for x in [504,524]:
				draw_circle(Vector2(x,205),3,WALL)
		if place=="dawn":
			_path([385,218,429,225,465,220,482,228,529,231,498,232,472,231,460,223,421,228],RED)
	if place in ["contract","debts","log"]:
		for x in [366,386,404]:
			_box(x,126,17,88,NIGHT)
			_box(x+2,130,13,37,STEEL)
			_box(x+4,133,10,4,RED if x==386 else GREY)
			draw_circle(Vector2(x+8,193),4,GREY)
			draw_circle(Vector2(x+8,193),3,CUT)

func _mirror() -> void:
	_box(0,0,640,250,Color("211F25"))
	for x in range(0,640,37):
		_box(x,0,2,248,NIGHT)
	for y in range(0,249,28):
		_box(0,y,640,2,NIGHT)
	_box(168,14,409,192,CUT)
	_box(171,16,402,185,GREY)
	_box(174,19,396,179,Color("35343B"))
	_path([274,198,445,20,487,20,312,198],Color("49454D"))
	_path([332,198,502,20,508,20,341,198],Color("4D4A51"))
	_box(319,28,192,8,Color("C7C4BE"))
	_box(319,27,192,2,WHITE)
	_haze(446,27,78,WHITE,0.28)
	_path([423,22,445,89,499,100,468,133,490,190,450,157,402,190,424,136,390,118,437,111],Color("302E35"))
	var fractures := [[449,114,466,88,474,67,513,50,525,21],[449,114,481,112,537,75,568,81],
		[449,114,423,99,399,103,377,87,319,76],[449,114,443,143,396,166,387,199],
		[449,114,459,139,485,153,512,197],[449,114,467,116,513,132,533,146,569,143],
		[449,114,448,91,431,72,434,49],[465,89,489,87,492,113,481,124,469,145,443,143,410,111,423,99]]
	for crack in fractures:
		_path(crack,NIGHT,3)
		_path(crack,STEEL,1)
	for i in 57:
		var p := Vector2(449,114)+Vector2.from_angle(_rng.randf()*TAU)*_rng.randf_range(3,27)
		_box(p.x,p.y,2,1,WHITE if i%3==0 else NIGHT)
	for i in range(17):
		var x := _rng.randi_range(449,530)
		var y := _rng.randi_range(89,149)
		draw_circle(Vector2(x,y),_rng.randf_range(0.8,3),Color("82151D"))
		if i%4==0:
			_box(x,y,1,171-y,Color("82151D"))
	_box(202,204,388,14,Color("847E81"))
	_box(202,204,388,1,WHITE)
	_box(436,183,16,29,NIGHT)
	_box(440,185,4,26,GREY)
	_box(418,181,34,7,STEEL)
	_box(421,183,27,2,WHITE)
	_box(517,180,22,29,GREY)
	_box(521,174,14,6,NIGHT)
	_box(520,186,16,14,Color("968F91"))
	_box(521,191,14,2,RED)
	if place=="hands":
		_box(316,0,324,235,Color(CUT,0.52))
		# The second glance drops from the mirror to the sink.
		_path([335,183,594,174,636,218,360,234],Color("8D8788"))
		_path([383,192,552,187,584,211,409,221],Color("332F38"))
		_path([393,194,548,189,576,211,413,219],Color("645F63"))
		_box(456,190,20,10,WALL)
		_box(458,149,17,46,STEEL)
		_box(462,149,4,43,WHITE)
		_box(476,149,9,38,NIGHT)
		_box(458,146,46,11,GREY)
		_box(458,146,45,2,WHITE)
		_box(495,157,9,6,CUT)
		for i in 14:
			var drop := Vector2(500+_rng.randi_range(-28,27),_rng.randi_range(193,212))
			draw_circle(drop,_rng.randf_range(1,3),Color("7E161F"))
		_box(498,165,1,20,WHITE)
		draw_circle(Vector2(498,192),2,WHITE)

func _terminal() -> void:
	# Pixel cuts around a worn monochrome handset. The unknown sender
	# never borrows the curator's number or icon.
	var anon := actor=="unknown"
	var light := Color("D3C9C6") if anon else Color("EA2C35")
	_box(0,0,640,248,Color(CUT,0.35))
	_haze(204,123,128,light,0.25)
	draw_set_transform(Vector2(193,138),-0.108)
	_path([-67,-80,-55,-94,50,-94,65,-80,67,84,59,114,-60,114,-71,96],CUT)
	_path([-60,-84,-50,-96,50,-96,64,-82,64,100,57,110,-56,110,-64,103,-64,-77],GREY)
	_path([-57,-83,-49,-94,50,-94,62,-82,62,103,54,110,-54,110,-61,103,-62,-77],Color("111116"))
	_path([-62,-73,-59,-85,-49,-94,30,-94,44,-93],Color("85818A"),2)
	_edge(63,-77,63,97,STEEL)
	_box(-65,-49,3,29,GREY)
	_box(-65,-7,3,17,GREY)
	_box(62,-59,3,21,WALL)
	for y in range(-88,-81,2):
		_box(-17,y,34,1,Color("3D3B43"))
	_box(-52,-76,104,101,GREY)
	_box(-51,-75,102,99,CUT)
	_box(-48,-72,96,92,Color("19191D") if anon else Color("200E14"))
	_haze(0,-29,52,light,0.12)
	for i in 4:
		_box(-42+i*3,-58-i*2,2,2+i*2,light)
	_box(27,-66,13,7,light)
	_box(28,-65,11,5,CUT)
	_box(29,-64,6,3,light)
	_box(40,-64,2,3,light)
	_box(-43,-52,86,1,Color(light,0.42))
	if anon:
		_box(-22,-45,44,28,light)
		_box(-20,-43,40,24,WALL)
		_path([-22,-45,0,-28,22,-45],light,2)
		_edge(-22,-17,-6,-32,light,2)
		_edge(22,-17,6,-32,light,2)
		draw_string(FONT,Vector2(-41,9),"01:06",HORIZONTAL_ALIGNMENT_CENTER,82,19,light)
	else:
		draw_string(FONT,Vector2(-43,-4),"04",HORIZONTAL_ALIGNMENT_CENTER,86,51,light)
		_box(-9,2,18,11,light)
		_box(-8,3,16,9,Color("3D171A"))
		_path([-9,2,0,8,9,2],light,1.3)
	for y in range(-70,20,3):
		_box(-48,y,96,1,Color(CUT,0.21))
	draw_circle(Vector2(46,-85),2.3,light)
	_haze(46,-85,11,light,0.55)
	# Recessed keys.
	for i in 4:
		for j in 3:
			var x := -51+35*j
			var y := 32+17*i
			_box(x,y,30,14,CUT)
			_box(x+1,y+1,28,11,Color("2A292E"))
			_box(x+1,y+1,28,1,GREY)
			if i==0:
				_box(x+9,y+6,10,2,light if j==2 else STEEL)
			else:
				draw_string(FONT,Vector2(x,y+10),str(j+1+(i-1)*3),HORIZONTAL_ALIGNMENT_CENTER,30,10,STEEL)
	draw_set_transform(Vector2.ZERO)

func _officers() -> void:
	# Patrol silhouettes against the white headlamps.
	for i in 2:
		var s := 1.0 if i==0 else 0.62
		draw_set_transform(Vector2(158 if i==0 else 280,253),0,Vector2(s,s))
		_path([-71,13,-66,-44,-57,-82,-36,-100,-17,-108,-15,-135,6,-161,
			28,-132,25,-105,48,-94,65,-77,74,-34,86,11],CUT)
		_path([-33,-131,-34,-151,-39,-166,-48,-174,-30,-188,6,-196,39,-188,
			42,-181,32,-170,31,-153,38,-139,33,-135,35,-125,29,-112,17,-112,14,-102,
			-15,-108,-18,-120],NIGHT)
		_path([-47,-174,-30,-189,7,-196,37,-189,43,-181,34,-178],STEEL,2)
		_path([-37,-166,14,-176,35,-173,56,-165,25,-162,-33,-158],Color("2B2A31"))
		_edge(35,-173,57,-165,STEEL,2)
		_edge(57,-165,22,-162,WHITE,1)
		_path([29,-156,36,-140,32,-135,34,-125,29,-113,23,-112],GREY,2)
		_path([10,-109,25,-104,55,-86,63,-74,76,-14],STEEL,1.5)
		_path([-64,-47,-55,-79,-31,-101,-19,-103,-31,-69,-29,-38,-56,-29],Color("151419"))
		_edge(-30,-97,-43,-87,STEEL,3)
		_box(-22,-66,54,18,Color("36323A"))
		draw_string(FONT,Vector2(-19,-54),"POLICE",HORIZONTAL_ALIGNMENT_LEFT,-1,11,STEEL)
		_box(-30,-29,65,3,WALL)
		_box(-18,-92,2,22,GREY)
		_edge(8,-187,15,-180,STEEL,2)
		_edge(15,-180,21,-189,GREY,2)
	draw_set_transform(Vector2.ZERO)
