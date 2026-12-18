extends RefCounted

# Plans for the second side are authored on a 36-pixel grid. Split a wall
# around each opening so doors, glass, artwork and navigation share one plan.
# Final watch positions after the upstairs roster has been assembled.
# Each entry is [roster slot, x, y, facing in degrees].
const WATCH_POSTS := [
	[[3,1484,980,155],[6,132,940,35],[17,782,2960,-128],[20,444,2928,-155]],
	[[16,566,3064,55],[21,1012,2984,65]],
	[[7,268,912,130],[19,846,3188,145],[23,380,3092,115]]
]

const CELL := 36.0
const BORDER := 12.0
var data: Dictionary
var width: int
var depth: int

func _init(w: int,h: int,hall: int,colors: Array) -> void:
	width = w
	depth = h
	data = {
		"bounds":Vector2(w,h+5)*CELL+Vector2.ONE*24,
		"palette":{"floor_a":Color(colors[2]),"floor_b":Color(colors[2]).lightened(0.05),"wall":Color("14111F"),"wall_trim":Color(colors[0]),"neon":Color(colors[1])},
		"safe":rect(hall,h,10,5),"player_spawn":p(hall+2.55,h+2.55),"exit_rect":rect(hall+0.36,h+1.26,2.73,2.65),
		"enemies":[],"shortcuts":[],"glass_walls":[],"doors":[],"props":[],"gates":[],"weapons":[],
		"walls":[],"rooms":[[rect(hall,h,10,5),"СЛУЖЕБНЫЙ",0,Color("302939")]]
	}
	horizontal(0,0,w,[])
	vertical(0,0,h,[])
	vertical(w,0,h,[])
	horizontal(h,0,w,[[hall+5.6,hall+8.4,"door"]])
	vertical(hall,h,h+5,[])
	vertical(hall+10,h,h+5,[])
	horizontal(h+5,hall,hall+10,[])
	prop(hall+2.9,h+0.84,4.12,0.70,"ШКАФЧИКИ")
	prop(hall+8.91,h+3.83,1.03,0.97,"КОФР")
	data.weapons.append({"id":"smg","pos":p(hall+2.93,h+1.95)})
	data.weapons.append({"id":"pistol","pos":p(hall+4.8,h+2.55)})

static func p(x: float,y: float) -> Vector2:
	return (Vector2(x,y)*CELL).round()+Vector2.ONE*BORDER

static func rect(x: float,y: float,w: float,h: float) -> Rect2:
	return Rect2(p(x,y),p(x+w,y+h)-p(x,y))

func vertical(x: float,y: float,end: float,ports: Array) -> void:
	_split(true,x,y,end,ports)

func horizontal(y: float,x: float,end: float,ports: Array) -> void:
	_split(false,y,x,end,ports)

func _split(vertical_wall: bool,fixed: float,start: float,end: float,ports: Array) -> void:
	var across := Vector2.RIGHT if vertical_wall else Vector2.DOWN
	var origin := (across*fixed*CELL).round()+Vector2.ONE*BORDER
	cut(data,vertical_wall,origin,roundf(CELL*start),roundf(CELL*end),ports,CELL)

# Split a wall in local pixels or on the 36 px module used by the larger venues.
static func cut(plan: Dictionary,upright: bool,origin: Vector2,start: float,end: float,ports: Array,unit:=1.0) -> void:
	var axis := Vector2.DOWN if upright else Vector2.RIGHT
	var across := Vector2.RIGHT if upright else Vector2.DOWN
	var last := start
	for gap in ports+[[end/unit,end/unit,""]]:
		var a := roundf(unit*float(gap[0]))
		var b := roundf(unit*float(gap[1]))
		if a>last:
			plan.walls.append(Rect2(origin+axis*last-across*12,axis*(a-last)+across*24))
		if gap[2]=="shortcut":
			plan.shortcuts.append(Rect2(origin+axis*a-across*12,axis*(b-a)+across*24))
		if gap[2]=="glass":
			plan.glass_walls.append(Rect2(origin+axis*a-across*6,axis*(b-a)+across*12))
		if gap[2] in ["door","gate"]:
			if gap[2]=="gate":
				plan.gates.append(plan.doors.size())
			plan.doors.append({"pos":origin+axis*a,"length":b-a,"vertical":upright})
		last = b

func prop(x: float,y: float,w: float,h: float,label: String) -> void:
	data.props.append({"rect":rect(x-w*0.5,y-h*0.5,w,h),"label":label})

func populate(plan: Array,cast: Array,entry_count: int,hp: int,items: Array,plates: Array) -> void:
	for room in plan:
		var pattern := 3 if room[4] in ["ПРИЁМНАЯ","КАБИНЕТ","САЛОН","ЗИМНИЙ САД"] else 2 if room[4] in ["БАНКЕТ","ВОКАЛ","ГАЛЕРЕЯ"] else 5 if room[6]==4 else 1
		data.rooms.append([rect(room[0],room[1],room[2],room[3]),room[4],pattern,Color(room[5])])
	for thing in items:
		data.weapons.append({"id":thing[0],"pos":p(thing[1],thing[2])})
	for i in cast.size():
		var dude: Array = cast[i]
		var role: String = {"guard":"bouncer","gunner":"manager","hunter":"hunter","sponsor":"sponsor","boss":"manager"}[dude[2]]
		var at := p(dude[0],dude[1])
		data.enemies.append({"type":role,"weapon":dude[3],"pos":at,"patrol":[at,p(dude[4],dude[5])],"armor":i in plates})
	data.last_group = cast.size()-entry_count
	data.boss_hp = hp

static func aurelia() -> Dictionary:
	var v := new(44,34,29,["CBA263","9E394F","261E24"])
	# Banquet court with a stepped west wing. The kitchen links the
	# wine cellar to the salon without crossing the formal dining floor.
	v.vertical(12,0,12,[[4.4,7.6,"gate"]])
	v.vertical(12,12,20,[[14,17,"glass"]])
	v.horizontal(20,9,12,[])
	v.vertical(9,20,27,[[21,23.5,"door"]])
	v.horizontal(27,9,12,[])
	v.vertical(12,27,34,[[29.9,33,"door"]])
	v.horizontal(9,0,12,[[1.5,4,"door"],[8,10.6,""]])
	v.horizontal(13,0,12,[[4.8,7.5,""]])
	v.horizontal(24,0,9,[[1.7,4.4,"door"],[5.7,8,"shortcut"]])
	v.vertical(32,0,34,[[4.4,7.6,"gate"],[14,17.17,"glass"],[20.15,22.98,""],[29.9,33,"door"]])
	v.horizontal(12,32,44,[[36,39.3,"door"]])
	v.horizontal(24,32,44,[[36.56,39.6,"door"],[40.6,42.9,"shortcut"]])
	v.horizontal(12,12,32,[[15,17.5,"gate"],[25,27.8,"gate"]])
	v.horizontal(28.6,12,32,[[13.1,16.3,""],[20.4,23.6,"glass"],[26.2,29.3,"door"]])
	v.vertical(24,28.6,34,[[30,32.6,""]])
	v.vertical(19.35,12,17.8,[[13,15.4,""]])
	v.vertical(25.5,22,28.6,[[24.8,27.5,""]])
	v.horizontal(8.7,32,44,[[33.1,36.1,""],[40.1,42.7,"door"]])
	v.prop(6.1,10.9,3.8,1.1,"БАР")
	v.prop(10.6,17.1,1,3.7,"VIP-ДИВАН")
	v.prop(11.9,25.9,3.7,0.9,"БАР")
	for x in [16.67,27.27]:
		for y in [16.22,23.47]:
			v.prop(x,y,2.25,2.25,"БАНКЕТ")
	for x in [13.51,30.39]:
		for y in [1.52,10.49,27.42]:
			v.prop(x,y,1.32,1.32,"КОЛОННА")
	v.prop(42.95,29.2,1,4,"VIP-ДИВАН")
	v.prop(22,1.15,8,1,"VIP-ДИВАН")
	v.prop(22,6.1,6.54,1.72,"СТОЛ")
	v.prop(1.13,18.13,1,6,"VIP-ДИВАН")
	v.prop(6.21,18.03,2.22,2.22,"БАНКЕТ")
	v.prop(4.48,1.13,5.89,0.92,"ВИНОТЕКА")
	v.prop(4.59,5.15,5.91,0.92,"ВИНОТЕКА")
	v.prop(37.6,1.14,7.83,0.86,"АРХИВ")
	v.prop(37.3,3.5,6.48,0.86,"АРХИВ")
	v.prop(38.2,7.18,3.44,1.35,"СТОЛ")
	v.prop(42.86,6.2,1,4,"VIP-ДИВАН")
	v.prop(5.69,28.26,4.59,1.35,"РЕСЕПШН")
	v.prop(5.81,32.75,8.14,0.88,"ГАРДЕРОБ")
	v.data.note_pos = [p(2.21,30.57),p(25.3,7.4)]
	v.data.panels = [p(3.22,2.6),p(42.37,10.19)]
	v.data.tapes = [p(1.5,25.38),p(41.42,2.68),p(16.5,2.51)]
	v.data.terminals = []
	v.populate([
		[0,0,12,9,"ВИНОТЕКА","471F2B",2],
		[0,9,12,4,"КУХНЯ","32262A",4],
		[0,13,12,11,"САЛОН","3A0D16",3],
		[0,24,12,10,"ГАРДЕРОБ","39232C",2],
		[12,0,20,12,"ПРИЁМНАЯ","4C1824",3],
		[12,12,20,16.6,"БАНКЕТ","391B21",0],
		[9,20,3,7,"","291822",0],
		[24,28.6,8,5.4,"ФОЙЕ","3B2028",0],
		[12,28.6,12,5.4,"ГАЛЕРЕЯ","1A1210",3],
		[32,8.7,12,3.3,"","2C2029",0],
		[32,0,12,8.7,"БИБЛИОТЕКА","352329",2],
		[32,12,12,12,"ЗИМНИЙ САД","153635",0],
		[32,24,12,10,"ВЕСТИБЮЛЬ","482334",3]
	],[
		[36.2,28.4,"guard","mic_stand",39.4,28.4],
		[42,26.6,"hunter","mirror_shard",36,25.6],
		[26,31.6,"gunner","pistol",18.4,31.6],
		[8.1,30,"guard","mic_stand",5.1,30.1],
		[3.7,26.3,"hunter","mirror_shard",7.5,26.3],
		[4.5,15,"sponsor","pistol",9.2,15.1],
		[7.4,20.8,"guard","bottle",4,21.5],
		[4.7,7,"gunner","smg",7.3,7],
		[9.5,2.8,"guard","bottle",9.5,5.3],
		[19.4,25.8,"sponsor","pistol",23.5,25.8],
		[15.2,19.4,"guard","mic_stand",20.4,19.9],
		[23,15.9,"gunner","shotgun",20.9,17],
		[29,21.4,"hunter","mirror_shard",24,19.7],
		[39.4,20.8,"sponsor","pistol",35,20.8],
		[39,14.2,"guard","mic_stand",35,14.2],
		[37,5.3,"gunner","pistol",41,5.3],
		[34.5,7.6,"hunter","mirror_shard",37.3,10.2],
		[15.6,6.3,"guard","mic_stand",18,8.4],
		[28.8,4.8,"gunner","smg",27.8,8],
		[22.7,9.5,"sponsor","pistol",20.3,9.5],
		[21.9,2.8,"boss","pistol",25.6,3.1]
	],17,3,[["bottle",38,32],["smg",29.6,30.5],["shotgun",8.79,29.78],["mirror_shard",6.6,14],["pistol",2.1,8.2],["mic_stand",18.6,21.2],["smg",30.12,21.15],["pistol",41.1,21.7],["shotgun",39,9.74],["bottle",14,8.9],["smg",30,3.2]],[6,10,14,17])
	return v.data

static func prism() -> Dictionary:
	var v := new(47,32,36,["668CB0","99C7DC","1D2029"])
	v.vertical(14,0,32,[[3.3,6.6,"gate"],[14.46,17.6,"gate"],[25,28.1,"gate"]])
	# Staggered acoustic locks. Left and right studio doors never face
	# each other down a continuous firing lane.
	v.vertical(26,0,11,[[3,5.8,"door"],[7,9.7,"glass"]])
	v.vertical(26,11,21,[[12,14.7,""],[16.8,19.5,"glass"]])
	v.vertical(26,21,32,[[24.4,27.6,"door"]])
	v.vertical(35,0,32,[[6.7,9.6,""],[14.1,17.8,"door"],[22,24.7,"glass"],[27.8,30.6,"door"]])
	v.horizontal(10,26,35,[[27.2,30,"door"]])
	v.horizontal(21,26,35,[[31.6,34.3,""]])
	v.vertical(30.6,10,21,[[12.1,14.8,""],[17.4,20.2,"door"]])
	v.horizontal(9,0,14,[[4.32,7.24,"door"],[9.65,12.4,"glass"]])
	v.horizontal(24,0,14,[[2.65,5.5,""],[9.1,12.28,"door"]])
	v.horizontal(11,14,26,[[16,18.92,"door"],[21.4,24.4,"glass"]])
	v.horizontal(21,14,26,[[16,18.92,"glass"],[21.4,24.4,"door"]])
	v.horizontal(11,35,47,[[38.65,42.1,"door"],[44,46.25,"shortcut"]])
	v.horizontal(21,35,47,[[39,41.6,"door"],[44,46.25,"shortcut"]])
	v.vertical(42,21,32,[[22.6,25.1,""],[28.5,31,"door"]])
	v.prop(28.2,16.4,1.95,1.5,"КОФР")
	v.prop(32.7,9.1,2.4,0.9,"СЕРВЕР")
	v.prop(40.81,15.43,5.45,1.2,"СЕРВЕР")
	for x in [38.33,42.76]:
		v.prop(x,19.19,1.68,1.2,"СЕРВЕР")
	for x in [3.31,10.23]:
		for y in [2.1,7.17]:
			v.prop(x,y,3.28 if x<5 and y>6 else 4.36,1.2,"СЕРВЕР")
	v.prop(41.15,1.1,5,1,"VIP-ДИВАН")
	v.prop(41.2,5.31,3.03,2.31,"УСТАНОВКА")
	v.prop(20.4,4.37,5.16,1.35,"ПУЛЬТ")
	v.prop(19.6,28.83,5.16,1.35,"ПУЛЬТ")
	v.prop(7,27.91,8.11,1,"АРХИВ")
	v.prop(5.6,30.93,7.88,1,"АРХИВ")
	v.prop(7.82,16.13,6.24,1.36,"ПУЛЬТ")
	v.data.note_pos = [p(17.2,15.94),p(2.35,19.91)]
	v.data.panels = [p(45.51,18.97),p(32.74,7.28)]
	v.data.tapes = [p(44.2,2.45),p(16.09,23.01),p(2.3,5.5)]
	v.data.terminals = [p(16.02,3.66),p(23.8,29.1)]
	v.populate([
		[0,0,14,9,"СЕРВЕРНАЯ","182430",4],
		[0,9,14,15,"МАСТЕРИНГ","2D3F54",0],
		[0,24,14,8,"ФОНОТЕКА","263549",4],
		[14,0,12,11,"АППАРАТНАЯ А","1D3142",4],
		[14,11,12,10,"ВОКАЛ","283040",2],
		[14,21,12,11,"АППАРАТНАЯ Б","1D3142",4],
		[26,0,9,10,"МОНТАЖ","243346",4],
		[26,10,4.6,11,"","251B34",0],
		[30.6,10,4.4,11,"","192537",0],
		[26,21,9,11,"СКЛАД","312435",2],
		[35,0,12,11,"РЕПЕТИЦИЯ","363049",2],
		[35,11,12,10,"КОММУТАЦИЯ","0F172A",4],
		[42,21,5,11,"","242033",2],
		[35,21,7,11,"ПОГРУЗКА","222F42",4]
	],[
		[42.5,26.7,"guard","mic_stand",39.4,27.6],
		[37.2,23.6,"gunner","pistol",40.6,23.6],
		[43,17.4,"hunter","mirror_shard",40.4,17.4],
		[38,13.6,"guard","bottle",44.1,13.6],
		[40,8.1,"gunner","smg",44,8.1],
		[38.2,3.2,"hunter","mirror_shard",44.2,3.2],
		[29,4.8,"guard","mic_stand",29,8.7],
		[31.7,13.5,"gunner","shotgun",31.7,19],
		[29.1,20.1,"hunter","mirror_shard",29.1,26],
		[32.6,28.2,"guard","mic_stand",33,27.5],
		[24,6.5,"gunner","pistol",18,6.5],
		[17.1,2.21,"hunter","mirror_shard",22.5,2.21],
		[16.3,14.1,"gunner","smg",22.2,14.1],
		[21.7,18.7,"guard","bottle",16.3,18.7],
		[22.1,25.9,"hunter","mirror_shard",17.6,25.9],
		[16.1,29.5,"gunner","pistol",16.1,26],
		[4.1,5.2,"gunner","pistol",10,5.2],
		[8,26.2,"hunter","mirror_shard",11,26.2],
		[3.2,29.5,"guard","mic_stand",8.9,29.5],
		[11.6,11.6,"guard","mic_stand",8,11.6],
		[10,21.3,"gunner","shotgun",6,21.4],
		[3,15.72,"boss","smg",3,12.2]
	],16,3,[["smg",44.5,24],["shotgun",37.1,18.7],["bottle",40.2,9.2],["pistol",32.5,2.7],["mic_stand",27.6,12.7],["smg",28.9,29.3],["shotgun",22.2,23],["smg",23.7,8.53],["mirror_shard",18.7,12.4],["shotgun",6,3.6],["smg",11.3,30.35],["pistol",10.6,13.67]],[4,7,13,16,20])
	return v.data

static func crown() -> Dictionary:
	var v := new(48,35,17,["C49B65","B2D8F1","1D1E26"])
	# An off-centre ring. Security opens into the west gallery, the
	# eastern bar runs beside the boardroom and has a staff entrance.
	v.vertical(12,0,35,[[3.55,6.55,"door"],[14.67,18.15,"gate"],[27.1,30.28,"door"]])
	v.vertical(36,0,35,[[3.55,6.55,"door"],[14.67,18.15,"gate"],[30,32.6,""]])
	v.horizontal(10,0,12,[[3,5.6,"door"],[8.6,10.9,"shortcut"]])
	v.horizontal(23,0,12,[[1.1,3.8,""],[5,8,"glass"]])
	v.vertical(8.6,10,23,[[12.4,15.2,""],[19,21.8,"door"]])
	v.horizontal(12,36,48,[[37,39.6,""],[44.6,46.9,"shortcut"]])
	v.horizontal(25,36,48,[[37.2,40,"glass"],[43.7,46.5,"door"]])
	v.vertical(45.5,13,22,[[15.3,18.1,"door"]])
	v.horizontal(8,12,36,[[22.16,25.85,"gate"]])
	v.horizontal(23,12,36,[[18,20.8,"gate"],[27,30,"gate"]])
	v.vertical(21,0,8,[[2.6,5.4,""]])
	v.vertical(29,0,8,[[1.5,4.3,"door"]])
	v.vertical(18,23,35,[[24,26.8,"door"],[30.4,33.2,""]])
	v.horizontal(30.5,18,36,[[19.9,22.7,""],[25.7,28.5,"door"],[30,33.6,"glass"]])
	v.horizontal(17.5,12,20,[[14.8,17.6,""]])
	v.horizontal(15,27,36,[[30,32.8,""]])
	for x in [0,36]:
		v.prop(x+6.02,28.31 if x==0 else 18.33,5.34,1.35,"СТОЛ")
		v.prop(x+6,33.96,6,1,"VIP-ДИВАН")
		v.prop(x+6.08,1.29,4.68,1.28,"ЛИФТ")
	for x in [15.81,32.21]:
		for y in [2.1,12.51,19.61,31.99]:
			v.prop(x,y,1.4,1.4,"КОЛОННА")
	v.prop(5.2,18.06,4.83,1,"АРХИВ")
	v.prop(40.1,26.09,5.1,1,"АРХИВ")
	v.prop(31.05,33.91,5.15,1,"АРХИВ")
	v.prop(23.96,27.42,6.29,1.35,"РЕСЕПШН")
	v.prop(24,12.92,5.16,1.35,"ДИРЕКТОР")
	v.prop(25,1.23,5.7,1,"VIP-ДИВАН")
	v.prop(13.16,13.26,1,3,"VIP-ДИВАН")
	v.prop(34.79,12.7,1,3,"VIP-ДИВАН")
	v.data.note_pos = [p(16.7,26.62),p(27.36,12.6)]
	v.data.panels = [p(2.36,3.66),p(45.61,3.33)]
	v.data.tapes = [p(2.55,13.51),p(44.51,10.13),p(14.59,20.96)]
	v.data.terminals = []
	v.populate([
		[0,0,12,10,"ЗАПАДНЫЙ ЛИФТ","192435",4],
		[8.6,10,3.4,13,"","141C29",0],
		[0,10,8.6,13,"ГАЛЕРЕЯ","241D2C",2],
		[0,23,12,12,"ОХРАНА","243047",4],
		[12,0,9,8,"САЛОН","332538",3],
		[29,0,7,8,"БУФЕТ","2A2029",2],
		[21,0,8,8,"ПАНОРАМА","22273C",0],
		[12,8,24,15,"КАБИНЕТ","201D28",0],
		[12,23,6,12,"АРХИВ","22273C",4],
		[18,30.5,18,4.5,"","212332",0],
		[18,23,18,7.5,"ПРИЁМНАЯ","302231",3],
		[36,0,12,12,"ВОСТОЧНЫЙ ЛИФТ","192435",4],
		[36,12,12,13,"СОВЕТ","302632",2],
		[36,25,12,10,"ЛОЖА","231E2B",3]
	],[
		[19.3,30,"guard","mic_stand",24.5,30],
		[27.1,32.3,"hunter","mirror_shard",30.4,28.6],
		[32.5,25.4,"gunner","pistol",29,25.38],
		[14.6,28.8,"guard","bottle",14.6,31.6],
		[7.6,30.7,"gunner","shotgun",3.3,30.7],
		[4,26.7,"hunter","mirror_shard",7.2,26.7],
		[7.1,21.9,"guard","mic_stand",3.3,20.2],
		[7.6,14.3,"gunner","smg",3.1,14.3],
		[6.3,7.7,"hunter","mirror_shard",9.1,6.1],
		[3.2,4,"gunner","pistol",9.1,4],
		[16,5.6,"guard","mic_stand",20,5.6],
		[26.1,3.6,"sponsor","pistol",22,3.6],
		[31.4,5.9,"gunner","shotgun",27.3,5.9],
		[43.9,6.4,"hunter","mirror_shard",39,6.4],
		[38.4,9.3,"gunner","pistol",43.4,9.3],
		[40.1,15,"guard","mic_stand",44.3,15],
		[44,22,"gunner","smg",40.1,22],
		[41.5,28.1,"sponsor","pistol",45.5,28.6],
		[38.6,30.8,"hunter","mirror_shard",43.6,30.8],
		[17.3,16.7,"guard","mic_stand",18.5,13.2],
		[30.5,13.4,"gunner","pistol",27.8,16.2],
		[18.9,20.5,"hunter","mirror_shard",22,20.3],
		[29.8,20,"guard","mic_stand",26.9,20.3],
		[24,10.6,"boss","smg",26.5,10.6]
	],19,3,[["shotgun",28.77,29.3],["smg",3.46,32.7],["mirror_shard",9.2,20.23],["pistol",2.34,8.4],["mic_stand",17.14,3.2],["shotgun",26.8,5.89],["smg",44.5,4.6],["pistol",39,20.3],["smg",45.4,30.4],["shotgun",14.34,14.41],["smg",33.88,18.8],["mirror_shard",28.4,9.4]],[3,4,7,12,14,19,22])
	return v.data
