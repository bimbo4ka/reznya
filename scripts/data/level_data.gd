class_name LevelData
extends RefCounted

const WEAPONS := {
	"fists": {
		"id": "fists",
		"name": "Кулаки",
		"type": "melee",
		"damage": 0, # Knocks down only
		"knockdown": true,
		"range": 48.0,
		"arc_deg": 90.0,
		"cooldown": 0.28,
		"noise": 160.0,
		"ammo": -1,
		"color": Color("EAE4E9")
	},
	"mic_stand": {
		"id": "mic_stand",
		"name": "Штатив",
		"type": "melee",
		"damage": 1,
		"knockdown": true,
		"range": 68.0,
		"arc_deg": 115.0,
		"cooldown": 0.34,
		"noise": 240.0,
		"ammo": -1,
		"color": Color("94A3B8")
	},
	"katana": {
		"id": "katana", "name": "Катана", "type": "melee",
		"damage": 2, "knockdown": false, "range": 58.0,
		"arc_deg": 100.0, "cooldown": 0.34, "noise": 75.0,
		"ammo": -1, "color": Color("FF5492")
	},
	"mirror_shard": {
		"id": "mirror_shard",
		"name": "Осколок зеркала",
		"type": "melee",
		"damage": 2,
		"knockdown": false,
		"range": 52.0,
		"arc_deg": 80.0,
		"cooldown": 0.20,
		"noise": 130.0,
		"ammo": -1,
		"color": Color("7CE8D5")
	},
	"bottle": {
		"id": "bottle",
		"name": "Бутылка",
		"type": "melee",
		"damage": 1,
		"knockdown": true,
		"range": 56.0,
		"arc_deg": 95.0,
		"cooldown": 0.30,
		"noise": 290.0,
		"ammo": -1,
		"color": Color("E0218A")
	},
	"pistol": {
		"id": "pistol",
		"name": "Пистолет",
		"type": "gun",
		"damage": 1,
		"pellets": 1,
		"spread_deg": 2.5,
		"range": 950.0,
		"cooldown": 0.24,
		"noise": 640.0,
		"ammo": 8,
		"max_ammo": 8,
		"sfx": "pistol",
		"color": Color("CBD5E1")
	},
	"shotgun": {
		"id": "shotgun",
		"name": "Дробовик",
		"type": "gun",
		"damage": 2,
		"pellets": 5,
		"spread_deg": 18.0,
		"range": 520.0,
		"cooldown": 0.68,
		"noise": 920.0,
		"ammo": 4,
		"max_ammo": 4,
		"sfx": "shotgun",
		"color": Color("F59E0B")
	},
	"smg": {
		"id": "smg",
		"name": "ПП «Скорпион»",
		"type": "gun",
		"damage": 1,
		"pellets": 1,
		"spread_deg": 7.0,
		"range": 820.0,
		"cooldown": 0.10,
		"noise": 760.0,
		"ammo": 20,
		"max_ammo": 20,
		"sfx": "smg",
		"color": Color("38BDF8")
	}
}

const ENEMY_TYPES := {
	"dog": {
		"label":"Доберман","hp":1,"speed": 355.0,"patrol_speed": 138.0,
		"sight_range":360.0,"sight_fov":130.0,"reaction_time":0.14,
		"weapon":"fists","body_color":Color("241C26"),"accent_color":Color("FF1837")
	},
	"bouncer": {
		"label": "Вышибала",
		"hp": 1,
		"speed": 220.0,
		"patrol_speed": 107.0,
		"sight_range": 360.0,
		"sight_fov": 115.0,
		"reaction_time": 0.22,
		"weapon": "mic_stand",
		"body_color": Color("334155"),
		"accent_color": Color("F4A6C1")
	},
	"manager": {
		"label": "Менеджер",
		"hp": 1,
		"speed": 210.0,
		"patrol_speed": 100.0,
		"sight_range": 380.0,
		"sight_fov": 125.0,
		"reaction_time": 0.20,
		"weapon": "pistol",
		"body_color": Color("1E293B"),
		"accent_color": Color("E0218A")
	},
	"hunter": {
		"label": "Охотник",
		"hp": 1,
		"speed": 307.0,
		"patrol_speed": 132.0,
		"sight_range": 370.0,
		"sight_fov": 135.0,
		"reaction_time": 0.18,
		"weapon": "mirror_shard",
		"body_color": Color("4C1D95"),
		"accent_color": Color("C81D25")
	},
	"heavy": {
		"label": "Тяжёлый",
		"hp": 2,
		"speed": 180.0,
		"patrol_speed": 88.0,
		"sight_range": 380.0,
		"sight_fov": 110.0,
		"reaction_time": 0.26,
		"weapon": "shotgun",
		"body_color": Color("0F172A"),
		"accent_color": Color("F59E0B")
	},
	"sponsor": {
		"label": "Спонсор", "hp": 1, "speed": 186.0, "patrol_speed": 78.0,
		"sight_range": 360.0, "sight_fov": 100.0, "reaction_time": 0.24,
		"weapon": "pistol", "body_color": Color("9A5750"), "accent_color": Color("FFCF78")
	}
}

const Campaign := preload("res://scripts/pink_step/campaign.gd")
const Night := preload("res://scripts/data/night.gd")
const Story := preload("res://scripts/data/story.gd")

static func get_cutscenes(ending: String="") -> Dictionary:
	return Story.get_cutscenes(ending)

static func get_levels() -> Array:
	var stages := [_build_level_01(),_build_level_02(),_build_level_03(),Night.aurelia(),Night.prism(),Night.crown()]
	for i in stages.size():
		var s: Dictionary = stages[i]
		s.index = i
		s.code = "%02d"%(i+1)
		s.name = Campaign.NAMES[i]
		s.subtitle = Campaign.PLACES[i]
		s.music = Campaign.TRACKS[i]
		s.next_cutscene = "CS_01_B" if i==0 else "CS_%02d"%(i+1)
		s.clues = Campaign.notes(i+1)
		for k in s.clues.size():
			s.clues[k].pos = s.note_pos[k]
			s.clues[k].is_stash = i>0 and k==(1 if i==1 else 0)
		s.erase("note_pos")
		s.civilians = []
		s.courts = []
		# Dim corners in the original floor plans, away from permanent posts.
		s.memories = [
			[],[],[Vector2(924,558),Vector2(410,364)],
			[Vector2(1310,937),Vector2(1110,494)],
			[Vector2(1324,1106),Vector2(570,465)],
			[Vector2(498,1210),Vector2(1247,771)]
		][i]
		for pair in _crowd(i):
			s.civilians.append({"pos":Vector2(pair[0],pair[1]),"refuge":Vector2(pair[2],pair[3])})
		_stage_life(s)
		if i<3:
			_partitions(s)
		_light_wells(s)
		if i>=2:
			preload("res://scripts/data/upper_floors.gd").build(s)
		_defenses(s)
		if i!=0:
			_clear_lanes(s)
	return stages

# Keyed by the original fixture anchor so the mirrored upper floors are
# resolved before assigning final footprints. Keep wall art out of navigation.
const CLEAR_LANES := [
	{},
	{
		Vector2(1110,720):Rect2(1110,720,160,50),
		Vector2(70,80):Rect2(91,92,117,33),
		Vector2(1290,489):Rect2(1238,519,25,111),
		Vector2(984,520):Rect2(1032,520,110,45),
		Vector2(510,160):Rect2(416,106,157,30),
		Vector2(1200,349):Rect2(1184,340,79,26),
	},
	{
		Vector2(1140,90):Rect2(1140,90,200,52),
		Vector2(573,2778):Rect2(573,2736,182,48),
		Vector2(1140,680):Rect2(1140,680,180,44),
		Vector2(598,2184):Rect2(598,2298,170,46),
		Vector2(991,2241):Rect2(991,2241,154,50),
		Vector2(214,2174):Rect2(240,2273,125,33),
		Vector2(1180,2602):Rect2(1060,2602,36,182),
		Vector2(80,100):Rect2(92,100,160,40),
		Vector2(959,2592):Rect2(953,2602,42,128),
		Vector2(259,355):Rect2(235,397,32,78),
		Vector2(914,2445):Rect2(952,2407,108,38),
		Vector2(417,63):Rect2(464,90,92,35),
		Vector2(182,2544):Rect2(224,2544,98,32),
	},
	{
		Vector2(686,201):Rect2(686,201,236,62),
		Vector2(660,35):Rect2(660,89,288,36),
		Vector2(1332,612):Rect2(1332,612,96,96),
		Vector2(641,3306):Rect2(617,3264,182,48),
		Vector2(134,1005):Rect2(93,1016,165,49),
		Vector2(628,2712):Rect2(637,2747,125,34),
		Vector2(35,557):Rect2(89,557,36,216),
		Vector2(251,2769):Rect2(251,2769,154,50),
		Vector2(1012,2702):Rect2(986,2801,170,44),
		Vector2(572,555):Rect2(531,566,81,81),
		Vector2(572,816):Rect2(572,816,81,81),
		Vector2(953,555):Rect2(953,555,81,81),
		Vector2(953,816):Rect2(1007,816,81,81),
		Vector2(180,3130):Rect2(300,3130,36,182),
		Vector2(196,621):Rect2(255,562,80,80),
		Vector2(1325,246):Rect2(1313,200,124,49),
		Vector2(1540,991):Rect2(1482,1007,36,144),
		Vector2(600,2998):Rect2(588,3001,48,107),
		Vector2(374,2973):Rect2(312,2937,108,38),
		Vector2(1252,598):Rect2(1246,600,22,87),
		Vector2(1474,598):Rect2(1492,598,22,87),
		Vector2(1116,3124):Rect2(1074,3124,98,32),
		Vector2(1082,366):Rect2(1035,319,48,47),
		Vector2(1082,43):Rect2(1018,107,48,47),
		Vector2(475,975):Rect2(444,859,47,48),
		Vector2(475,366):Rect2(539,302,47,47),
		Vector2(475,43):Rect2(535,147,47,47),
	},
	{
		Vector2(1441,162):Rect2(1441,162,109,83),
		Vector2(573,2630):Rect2(573,2672,182,48),
		Vector2(914,2973):Rect2(935,3009,108,38),
		Vector2(182,2882):Rect2(224,2882,98,32),
	},
	{
		Vector2(761,975):Rect2(761,975,227,48),
		Vector2(133,1007):Rect2(145,1007,192,48),
		Vector2(1429,648):Rect2(1429,648,141,36),
		Vector2(783,453):Rect2(840,420,186,48),
		Vector2(120,1217):Rect2(97,1130,216,36),
		Vector2(1416,1217):Rect2(1400,1159,216,36),
		Vector2(251,3273):Rect2(251,3273,154,50),
		Vector2(613,3114):Rect2(619,3114,141,54),
		Vector2(374,3081):Rect2(353,3117,108,38),
		Vector2(468,435):Rect2(530,399,36,108),
		Vector2(1246,415):Rect2(1204,391,27,79),
		Vector2(1116,2958):Rect2(1074,2958,98,32),
		Vector2(1146,437):Rect2(1100,425,38,38),
		Vector2(1146,62):Rect2(1161,88,51,51),
		Vector2(1146,693):Rect2(1146,693,51,50),
		Vector2(556,1138):Rect2(531,1113,50,51),
		Vector2(556,62):Rect2(556,92,50,51),
		Vector2(556,693):Rect2(586,723,37,37),
	},
]

static func _clear_lanes(s: Dictionary) -> void:
	var layout: Dictionary = CLEAR_LANES[s.index]
	for prop in s.props.duplicate():
		var at: Vector2 = prop.rect.position
		if layout.has(at):
			prop.rect = layout[at]
			prop.solid = true
		elif prop.label in ["ЗЕРКАЛО","АРХИВ","ШКАФЧИКИ","ПУЛЬТ","СЕРВЕР","ГРИМЁРКА","ВИНОТЕКА","ЛИФТ","ГАРДЕРОБ","КАШПО"]:
			prop.solid = false
		else:
			s.props.erase(prop)

# Post coordinates are in world pixels. Upstairs uses the local landing plan.
static func _defenses(s: Dictionary) -> void:
	var posts: Array
	var cover: Array
	match s.index:
		0:
			cover = [Rect2(916,688,44,44),Rect2(1370,688,44,44)]
			posts = []
		1:
			cover = [Rect2(462,322,40,44)]
			posts = [[3,"hunter","mirror_shard",432,290,438,222],[8,"manager","pistol",605,527,470,602],
				[10,"dog","fists",407,666,332,674],[13,"dog","fists",1060,639,952,677],
				[15,"manager","pistol",1248,221,952,150]]
		2:
			cover = [Rect2(720,350,38,44),Rect2(605,549,42,40)]
			posts = [[6,"hunter","mirror_shard",465,384,462,312],[4,"heavy","shotgun",792,515,532,532],
				[7,"manager","pistol",565,226,352,204]]
		3:
			cover = [Rect2(677,598,50,54),Rect2(868,762,50,54)]
			posts = [[1,"dog","fists",574,239,444,228],[5,"dog","fists",218,1089,444,1144],
				[11,"heavy","shotgun",633,922,1011,1042],[4,"manager","pistol",948,1150,1164,1144],
				[8,"hunter","bottle",733,768,1011,1042]]
		4:
			cover = [Rect2(701,548,46,46)]
			posts = [[4,"hunter","mirror_shard",1400,609,1272,586],[5,"manager","pistol",1546,501,1272,586],
				[9,"heavy","shotgun",1153,498,1272,586],[8,"bouncer","mic_stand",773,698,836,768]]
		_:
			cover = [Rect2(724,473,52,54),Rect2(973,671,52,54)]
			posts = [[1,"dog","fists",632,600,710,840],[2,"heavy","shotgun",1110,494,1308,602],
				[12,"manager","pistol",588,214,444,194],[5,"hunter","bottle",538,1049,444,1045]]
	if s.has("upstairs"):
		var base: Vector2 = s.upstairs.position
		var n: int = s.enemies.size()-[9,9,11,10][s.index-2]
		var entry: Vector2 = s.stairs[1]
		var flank: Vector2 = s.enemies[n+3].pos
		var side: Vector2 = s.enemies[n+1].pos
		posts.append([n,"hunter","mirror_shard",s.enemies[n].pos.x,s.enemies[n].pos.y,entry.x,entry.y])
		posts.append([n+3,"manager","pistol",flank.x,flank.y,entry.x,entry.y])
		posts.append([n+1,"dog" if s.index==5 else "manager","fists" if s.index==5 else "pistol",side.x,side.y,entry.x,entry.y])
		var partition := Rect2(base+Vector2([568,632,430,557][s.index-2],[465,374,207,168][s.index-2]),Vector2(38,42))
		cover.append(partition)
	for block in cover:
		s.walls.append(block)
	for p in posts:
		s.enemies[p[0]] = _post(p[1],p[2],p[3],p[4],p[5],p[6])

	# Resolve after the floor split so these slots refer to the playable roster.
	if s.index==0:
		return
	var sentries: Array
	if s.index==1:
		sentries = [[1,280,463,-145],[2,240,144,0],[11,900,540,-134],
			[14,1228,686,90],[15,1036,240,-61],[16,1204,136,172]]
	elif s.index==2:
		sentries = [[7,580,240,-158],[14,548,2368,-48],[17,1016,2472,-66]]
	else:
		sentries = Night.WATCH_POSTS[s.index-3]
	for post in sentries:
		var unit: Dictionary = s.enemies[post[0]]
		unit.pos = Vector2(post[1],post[2])
		unit.patrol = [unit.pos]
		unit.facing = deg_to_rad(post[3])

# Non-walkable light wells cut sightlines. Use one solid footprint so
# pathfinding and projectiles never treat the roof as a room.
static func _light_wells(s: Dictionary) -> void:
	var footprints := [
		[],
		[Rect2(964,271,135,118)],
		[Rect2(24,580,164,188)],
		[Rect2(1164,932,102,125)],
		[Rect2(24,369,68,140),Rect2(989,24,144,99)],
		[Rect2(1320,24,116,124),Rect2(146,516,110,94)]
	]
	for footprint: Rect2 in footprints[s.index]:
		s.courts.append(footprint)
		s.walls.append(footprint)

# Wall centre lines, in pixels. Gaps without a door are open arches.
static func _v(s: Dictionary,x: int,top: int,bottom: int,gaps: Array) -> void:
	Night.cut(s,true,Vector2(x,0),top,bottom,gaps)

static func _h(s: Dictionary,y: int,left: int,right: int,gaps: Array) -> void:
	Night.cut(s,false,Vector2(0,y),left,right,gaps)

static func _partitions(s: Dictionary) -> void:
	match s.index:
		0:
			_studio_walls(s)
		1:
			# Split-level club. The bar feeds the north suite, the green room the south.
			_h(s,512,24,320,[[144,224,"door"]])
			_v(s,332,24,836,[[94,184,"door"],[324,388,"shortcut"],[634,714,"door"]])
			_v(s,952,24,836,[[105,195,"gate"],[632,722,"gate"]])
			_h(s,442,964,1336,[[1096,1186,"door"],[1210,1302,""]])
			_h(s,222,344,940,[[393,483,""],[545,689,"glass"],[770,858,"door"]])
			_h(s,602,344,940,[[423,518,"door"],[732,826,""]])
			_v(s,696,234,590,[[253,343,"door"],[412,508,"glass"]])
			_v(s,507,614,836,[[680,770,""]])
			_h(s,344,708,940,[[777,880,""]])
			_v(s,1161,24,133,[])
			_h(s,203,24,320,[[60,145,""],[184,272,"door"]])
		2:
			# Three entrances around a central records core with offset cross passages.
			_v(s,352,24,876,[[164,244,"door"],[420,500,""],[660,740,"door"]])
			_h(s,312,364,1020,[[419,505,"door"],[704,784,"shortcut"],[855,948,""]])
			_h(s,612,364,1020,[[524,604,""],[755,839,"door"]])
			_v(s,1032,24,876,[[194,274,"gate"],[614,694,"gate"]])
			_h(s,462,1044,1416,[[1194,1274,"door"],[1305,1392,""]])
			_h(s,321,24,340,[[75,174,""]])
			_h(s,568,24,340,[[194,286,""]])
			_v(s,634,24,300,[[57,156,"glass"],[175,267,""]])
			_v(s,682,624,876,[[656,729,"glass"],[765,853,"door"]])
			_v(s,532,324,600,[[363,452,""],[490,574,"door"]])
			_v(s,861,324,600,[[373,461,"door"],[490,575,""]])
			_h(s,326,1044,1416,[[1080,1170,""],[1260,1360,"glass"]])

static func _stage_life(s: Dictionary) -> void:
	var fittings: Array
	var duties: Array
	match s.index:
		0:
			fittings = []
			duties = [[0,"papers",480,1256,90],[14,"papers",1904,1488,-135]]
		1: # Coat check queue and staff lane.
			fittings = [["КАШПО",40,433,46,46],["КАШПО",1260,125,52,65],["VIP-ДИВАН",1290,489,34,152],["КОФЕ",147,221,38,56]]
			duties = [[0,"drink",194,312,-129],[2,"phone",242,167,0],[4,"phone",836,380,55],[6,"drink",596,124,90],[8,"drink",551,460,-72],[9,"mix",615,744,-90],[12,"drink",1227,308,90],[14,"phone",1204,686,90]]
		2: # Service aisle behind the security station.
			fittings = [["КАШПО",256,52,56,95],["КАШПО",1056,361,65,57],["СЕРВЕР",155,193,42,104],["КОФЕ",1351,500,40,49]]
			duties = [[0,"papers",443,133,-90],[1,"papers",790,183,-90],[3,"papers",517,704,90],[5,"phone",554,236,163],[6,"drink",956,448,-90],[9,"papers",905,766,90],[11,"phone",610,835,-95],[13,"papers",1224,645,90],[14,"phone",1140,177,-90]]
		3: # A cloister along the west side of the banquet hall.
			fittings = [["КАШПО",472,90,52,94],["КАШПО",1010,65,52,36],
				["КАШПО",1187,467,105,69],["КАШПО",1477,467,91,86],
				["КАШПО",1187,578,51,121],["КАШПО",1514,587,54,143],
				["КАШПО",1194,798,106,52],["КАШПО",1530,764,40,76],
				["ФОНТАН",1332,612,96,96],["ЛАВКА",1252,598,30,118],["ЛАВКА",1474,598,30,118]]
			duties = [[1,"phone",1460,1007,70],[3,"papers",218,1089,-90],[5,"drink",234,599,90],[7,"phone",238,249,-90],[8,"drink",314,100,170],[9,"drink",633,922,-110],[11,"phone",932,601,180],[13,"drink",1450,748,-112],[14,"phone",1447,541,170],[15,"papers",1350,219,90],[19,"drink",824,303,-90]]
		4: # Cable duct between the recording booths.
			fittings = [["КОФР",1633,846,49,78],["КОЛОНКИ",1296,57,51,98],["СЕРВЕР",907,506,26,133],["КОФР",169,455,60,65]]
			duties = [[0,"papers",1598,901,-25],[2,"mix",1489,625,-90],[3,"phone",1394,481,66],[4,"mix",1494,278,-90],[6,"phone",1144,175,155],[9,"papers",1178,1011,180],[10,"mix",770,228,-90],[12,"mix",875,560,0],[14,"mix",744,994,90],[16,"mix",387,141,-90],[18,"papers",170,1056,-90],[20,"phone",334,768,-105]]
		_: # Back route behind the two lift lobbies.
			fittings = [["КАШПО",55,43,59,72],["КАШПО",1646,38,56,66],["КАШПО",490,884,74,78],["КАШПО",1195,885,68,72],["БАР",1659,988,44,174],["СЕРВЕР",43,975,46,112]]
			duties = [[0,"papers",816,1056,-90],[2,"phone",1136,934,145],[4,"mix",119,998,180],[6,"papers",230,723,-90],[9,"phone",196,99,-90],[11,"drink",900,117,-90],[13,"phone",1536,112,-90],[15,"papers",1496,612,90],[16,"phone",1620,771,-142],[17,"drink",1620,1057,0],[19,"phone",632,600,-110],[22,"phone",937,710,-105]]
	for item in fittings:
		s.props.append({"label":item[0],"rect":Rect2(item[1],item[2],item[3],item[4])})
	for post in duties:
		var unit: Dictionary = s.enemies[post[0]]
		unit.pos = Vector2(post[2],post[3])
		unit.patrol = [unit.pos]
		unit.facing = deg_to_rad(post[4])
		unit.duty = post[1]

static func _enemy(role: String,gear: String,x: float,y: float,tx: float,ty: float) -> Dictionary:
	return {"type":role,"weapon":gear,"pos":Vector2(x,y),"patrol":[Vector2(x,y),Vector2(tx,ty)]}

static func _post(role: String,gear: String,x: float,y: float,look_x: float,look_y: float) -> Dictionary:
	var pos := Vector2(x,y)
	return {"type":role,"weapon":gear,"pos":pos,"patrol":[pos],"facing":pos.angle_to_point(Vector2(look_x,look_y))}

# Each guest has a start and a separate refuge inside the same room.
static func _crowd(index: int) -> Array:
	if index>=2:
		return []
	return [
		[[1080,620,840,560],[1350,634,1490,564],[1040,786,852,840]],
		[[527,275,377,266],[555,484,390,511],[842,446,905,410],[769,550,854,769],[665,122,470,65]],
	][index]

# Wall centres on the source painting. Keep the same wall thickness as other venues.
const STUDIO_SCALE := 1.6

static func _studio_walls(s: Dictionary) -> void:
	var vertical := [
		[478,305,576,[[433,483,"door"]]],
		[384,478,682,[[566,618,"door"]]],
		[108,196,422],[396,36,422],[697,36,242],[1000,36,242],
		[1042,218,696,[[570,626,"door"]]], [1336,218,442],[1364,442,696],
		[80,478,682],[138,422,478],[134,682,762],[110,762,966],
		[394,750,966],[478,576,750],[766,576,750],
		[970,305,576,[[355,424,"glass"]]],
		[862,652,736],[988,736,812],[560,750,822],
		[560,822,1020],[912,822,1020],
		[1016,812,966,[[828,878,"gate"]]], [1210,812,966],
		[134,966,1066],[274,966,1066],
	]
	var horizontal := [
		[966,110,394,[[179,229,"door"]]],
		[1066,134,274],[36,396,1000],[196,108,396],
		[242,396,1042,[[530,588,"door"],[815,872,"door"]]],
		[218,1000,1336],[422,108,396,[[238,296,"door"]]],
		[478,80,384],[682,80,384],[762,110,394,[[228,284,"door"]]],
		[305,478,970],[576,478,970,[[598,652,"door"],[786,842,"door"]]],
		[442,1042,1364,[[1146,1202,"door"]]], [696,1042,1364],
		[750,394,766,[[600,654,"door"]]],
		[652,862,1042],[736,862,988],
		[822,560,912,[[704,756,"door"]]], [812,988,1210],
		[882,912,1016],[966,1016,1210],[1020,560,912],
	]
	for upright in [true,false]:
		for segment in (vertical if upright else horizontal):
			var axis := Vector2.RIGHT if upright else Vector2.DOWN
			var start := roundf(segment[1]*STUDIO_SCALE)
			var end := roundf(segment[2]*STUDIO_SCALE)
			var ports: Array = segment[3] if segment.size()>3 else []
			Night.cut(s,upright,axis*roundf(segment[0]*STUDIO_SCALE),start,end,ports,STUDIO_SCALE)

static func _build_level_01() -> Dictionary:
	return {
		"bounds": Vector2(2256,1728),
		"palette": {
			"floor_a": Color("24222A"),
			"floor_b": Color("2D1F24"),
			"wall": Color("211524"),
			"wall_trim": Color("DF86A8"),
			"neon": Color("7CE8D5"),
			"prop": Color("C48BA3"),
			"blood": Color("C81D25")
		},
		"player_spawn": Vector2(326,1630),
		"exit_rect": Rect2(243,1572,88,96),
		"safe": Rect2(226,1558,200,136), "last_group": 2, "boss_hp": 2,
		"reserve_posts": [Vector2(350,550),Vector2(1290,168),Vector2(1502,256),Vector2(1920,571),Vector2(678,492),Vector2(1470,830),Vector2(988,1400)],
		"rooms": [
			[Rect2(185,326,437,337),"МАЛЫЙ ЗАЛ",2],
			[Rect2(646,70,457,305),"ДУШЕВАЯ",5],
			[Rect2(1127,70,461,305),"ХОРЕОГРАФИЯ",2],
			[Rect2(1679,361,447,334),"ОТДЫХ",3],
			[Rect2(140,777,462,302),"РАЗДЕВАЛКА",5],
			[Rect2(777,500,763,410),"ПАРКЕТ",2],
			[Rect2(1679,719,491,383),"ГРИМЁРКА",3],
			[Rect2(188,1231,430,303),"РЕСЕПШН",1],
			[Rect2(777,934,437,254),"ЗВУК",1],
			[Rect2(908,1327,539,293),"РАСТЯЖКА",2],
			[Rect2(1638,1311,282,221),"КАБИНЕТ",1]],
		"panels": [Vector2(850,1080),Vector2(1450,620)],
		"tapes": [Vector2(525,898),Vector2(1240,250),Vector2(1280,1570)],
		"walls": [],"glass_walls": [],"shortcuts": [],"gates": [],"doors": [],
		"props": [
			{"rect":Rect2(360,1296,158,58),"label":"РЕСЕПШН","solid":true},
			{"rect":Rect2(888,1018,212,103),"label":"ПУЛЬТ","solid":true},
			{"rect":Rect2(230,855,276,40),"label":"ЛАВКА","solid":true},
			{"rect":Rect2(230,980,276,34),"label":"ЛАВКА","solid":true},
			{"rect":Rect2(1720,748,200,44),"label":"ЗЕРКАЛО","solid":false},
			{"rect":Rect2(1730,1390,112,54),"label":"СТОЛ","solid":true},
			{"rect":Rect2(1830,449,172,78),"label":"VIP-ДИВАН","solid":true},
		],
		"weapons": [
			{"id":"pistol","pos":Vector2(360,1602)},
			{"id":"pistol","pos":Vector2(536,947)},
			{"id":"mirror_shard","pos":Vector2(839,625)},
			{"id":"bottle","pos":Vector2(1776,909)},
			{"id":"pistol","pos":Vector2(1160,1120)}
		],
		"note_pos": [Vector2(1868,1418),Vector2(1870,830)],
		"enemies": [
			_post("bouncer","mic_stand",480,1256,326,1546),
			_post("manager","pistol",1340,550,775,730),
			_post("bouncer","mic_stand",464,448,426,670),
			_post("bouncer","mic_stand",314,1148,410,1219),
			_post("hunter","mirror_shard",640,1140,690,1180),
			_post("bouncer","bottle",828,1095,1000,1050),
			_post("bouncer","pistol",1370,1360,1170,1300),
			_post("manager","pistol",1488,814,1290,940),
			_post("hunter","mirror_shard",1008,816,765,740),
			_post("bouncer","bottle",1890,1036,1666,953),
			_post("bouncer","pistol",2010,610,1880,704),
			_post("hunter","mic_stand",1420,308,1350,374),
			_post("bouncer","mic_stand",760,214,896,380),
			_post("hunter","bottle",1680,1338,1630,1360),
			_post("manager","pistol",1904,1488,1640,1360)
		]
	}

static func _build_level_02() -> Dictionary:
	return {
		"bounds": Vector2(1360, 860),
		"palette": {
			"floor_a": Color("1D1E26"),
			"floor_b": Color("211C28"),
			"wall": Color("1D1328"),
			"wall_trim": Color("C72C60"),
			"neon": Color("C72C60"),
			"prop": Color("3B1D5E"),
			"blood": Color("C81D25")
		},
		"player_spawn": Vector2(110, 720),
		"exit_rect": Rect2(44, 660, 120, 150),
		"safe": Rect2(24,524,298,313), "last_group": 5, "boss_hp": 3,
		"rooms": [[Rect2(24,524,296,312),"СЛУЖЕБНЫЙ",0],
			[Rect2(24,24,296,167),"ГАРДЕРОБ",1],[Rect2(24,215,296,285),"КУХНЯ",5],
			[Rect2(344,234,340,356),"ТАНЦПОЛ",4],[Rect2(708,234,232,98),"",0],
			[Rect2(708,356,232,234),"КАРАОКЕ",2],[Rect2(344,24,596,186),"БАР",3],
			[Rect2(344,614,151,222),"",0],[Rect2(519,614,421,222),"ЗАКУЛИСЬЕ",2],
			[Rect2(964,24,372,406),"VIP-ЗАЛ",3],[Rect2(964,454,372,382),"ЛОЖА",1]],
		"panels": [Vector2(76,361),Vector2(877,69)],
		"tapes": [Vector2(264,147),Vector2(442,714),Vector2(1129,352)],
		"walls": [Rect2(0,0,1360,24),Rect2(0,836,1360,24),Rect2(0,24,24,812),Rect2(1336,24,24,812),Rect2(574,365,48,94)],
		"glass_walls": [],"shortcuts": [],"gates": [],"doors": [],
		"props": [
			{"rect":Rect2(43,549,81,41),"label":"ШКАФЧИКИ"},
			{"rect":Rect2(256,36,34,84),"label":"ГАРДЕРОБ"},
			{"rect":Rect2(374,383,44,88),"label":"КОЛОНКИ"},
			{"rect":Rect2(866,402,42,107),"label":"КОЛОНКИ"},
			{"rect":Rect2(534,669,171,42),"label":"ПУЛЬТ"},
			{"rect":Rect2(1200,349,108,35),"label":"БАР"},
			{"rect":Rect2(984,520,110,45),"label":"VIP-ДИВАН"},
			{"rect": Rect2(70, 80, 160, 44), "label": "СКЛАД", "color": Color("4C1D95")},
			{"rect": Rect2(510, 160, 157, 30), "label": "БАР", "color": Color("C72C60")},
			{"rect": Rect2(982, 56, 144, 46), "label": "VIP-ДИВАН", "color": Color("9D174D")},
			{"rect": Rect2(1110, 720, 160, 50), "label": "СЕЙФ", "color": Color("312E81")}
		],
		"weapons": [
			{"id": "bottle", "pos": Vector2(155, 706)},
			{"id":"pistol","pos":Vector2(247,637)},
			{"id": "shotgun", "pos": Vector2(160, 157)},
			{"id": "mirror_shard", "pos": Vector2(460, 430)},
			{"id": "pistol", "pos": Vector2(780, 720)}
		],
		"note_pos": [Vector2(1087, 169),Vector2(1180, 660)],
		"enemies": [
			_enemy("bouncer","bottle",180,320,180,180),
			_enemy("hunter","mirror_shard",214,431,87,418),
			_enemy("bouncer","pistol",253,185,66,182),
			_enemy("hunter","mirror_shard",450,310,452,535),
			_enemy("bouncer","mic_stand",781,280,780,540),
			_enemy("manager","smg",810,700,747,751),
			_enemy("bouncer","bottle",744,107,411,104),
			_enemy("manager","pistol",865,114,771,106),
			_enemy("hunter","bottle",545,414,553,537),
			_enemy("bouncer","mic_stand",561,774,389,761),
			_enemy("bouncer","mic_stand",386,670,452,752),
			_enemy("hunter","mirror_shard",749,391,745,575),
			_enemy("manager","pistol",1080,250,1210,250),
			_enemy("hunter","mirror_shard",1050,650,1220,560),
			_enemy("heavy","shotgun",1220,690,1120,690),
			_enemy("bouncer","mic_stand",1256,237,1130,300),
			_enemy("manager","smg",1197,179,1295,251)
		]
	}

static func _build_level_03() -> Dictionary:
	return {
		"bounds": Vector2(1440, 900),
		"palette": {
			"floor_a": Color("242631"),
			"floor_b": Color("20232B"),
			"wall": Color("151B22"),
			"wall_trim": Color("5E81AC"),
			"neon": Color("82CBE3"),
			"prop": Color("475569"),
			"blood": Color("C81D25")
		},
		"player_spawn": Vector2(110, 450),
		"exit_rect": Rect2(44, 380, 110, 150),
		"safe": Rect2(24,333,316,223), "last_group": 5, "boss_hp": 3,
		"rooms": [[Rect2(24,333,316,223),"",0],[Rect2(24,24,316,285),"ОХРАНА",5],
			[Rect2(24,580,316,296),"СКЛАД",1],[Rect2(364,24,258,276),"КАДРЫ",2],
			[Rect2(646,24,374,276),"БУХГАЛТЕРИЯ",5],[Rect2(364,324,156,276),"",0],
			[Rect2(544,324,305,276),"ГАЛЕРЕЯ",1],[Rect2(873,324,147,276),"",0],
			[Rect2(364,624,306,252),"АРХИВ",5],[Rect2(694,624,326,252),"КОПИРНАЯ",2],
			[Rect2(1044,24,372,290),"ДИРЕКТОР",3],[Rect2(1044,338,372,112),"",0],
			[Rect2(1044,474,372,402),"ПЕРЕГОВОРЫ",5]],
		"terminals": [Vector2(926,85),Vector2(443,785)],
		"panels": [Vector2(423,250),Vector2(928,768)],
		"tapes": [Vector2(196,350),Vector2(901,538),Vector2(1355,578)],
		"walls": [Rect2(0,0,1440,24),Rect2(0,876,1440,24),Rect2(0,24,24,852),Rect2(1416,24,24,852),Rect2(600,440,140,32)],
		"glass_walls": [],"shortcuts": [],"gates": [],"doors": [],
		"props": [
			{"rect":Rect2(275,778,40,82),"label":"ШКАФЧИКИ"},
			{"rect":Rect2(259,355,43,106),"label":"ЛАВКА"},
			{"rect":Rect2(417,63,92,35),"label":"СТОЛ"},
			{"rect":Rect2(954,365,62,36),"label":"КОФЕ"},
			{"rect":Rect2(793,800,173,37),"label":"АРХИВ"},
			{"rect":Rect2(1114,765,170,45),"label":"VIP-ДИВАН"},
			{"rect": Rect2(80, 100, 160, 40), "label": "ОХРАНА", "color": Color("475569")},
			{"rect": Rect2(460, 740, 200, 44), "label": "АРХИВ", "color": Color("5E81AC")},
			{"rect": Rect2(1140, 90, 200, 52), "label": "ДИРЕКТОР", "color": Color("334155")},
			{"rect": Rect2(1140, 680, 180, 44), "label": "ПЕРЕГОВОРЫ", "color": Color("475569")}
		],
		"weapons": [
			{"id": "pistol", "pos": Vector2(155, 447)},
			{"id": "pistol", "pos": Vector2(240, 660)},
			{"id": "smg", "pos": Vector2(670, 520)},
			{"id": "mirror_shard", "pos": Vector2(1085, 787)}
		],
		"note_pos": [Vector2(775, 745),Vector2(1280, 180)],
		"enemies": [
			_enemy("bouncer","pistol",450,210,660,210),
			_enemy("manager","smg",880,170,706,209),
			_enemy("heavy","shotgun",780,516,468,518),
			_enemy("hunter","mirror_shard",510,689,470,650),
			_enemy("bouncer","mic_stand",468,384,668,391),
			_enemy("hunter","bottle",566,231,427,235),
			_enemy("manager","pistol",970,514,852,513),
			_enemy("bouncer","bottle",980,244,760,244),
			_enemy("bouncer","pistol",412,672,461,665),
			_enemy("bouncer","mic_stand",940,667,912,762),
			_enemy("hunter","mirror_shard",815,747,744,669),
			_enemy("bouncer","pistol",638,847,421,839),
			_enemy("hunter","mic_stand",807,382,792,555),
			_enemy("bouncer","mic_stand",1130,560,1290,560),
			_enemy("manager","smg",1140,280,1290,320),
			_enemy("heavy","shotgun",1280,236,1140,200),
			_enemy("hunter","mirror_shard",1348,818,1300,792),
			_enemy("manager","pistol",1353,363,1161,364)
		]
	}
