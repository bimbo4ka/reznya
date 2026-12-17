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
		"damage": 2, "knockdown": false, "range": 76.0,
		"arc_deg": 128.0, "cooldown": 0.39, "noise": 155.0,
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
	"bouncer": {
		"label": "Вышибала",
		"hp": 1,
		"speed": 175.0,
		"patrol_speed": 85.0,
		"sight_range": 360.0,
		"sight_fov": 115.0,
		"reaction_time": 0.38,
		"weapon": "mic_stand",
		"body_color": Color("334155"),
		"accent_color": Color("F4A6C1")
	},
	"manager": {
		"label": "Менеджер",
		"hp": 1,
		"speed": 165.0,
		"patrol_speed": 80.0,
		"sight_range": 385.0,
		"sight_fov": 125.0,
		"reaction_time": 0.36,
		"weapon": "pistol",
		"body_color": Color("1E293B"),
		"accent_color": Color("E0218A")
	},
	"hunter": {
		"label": "Охотник",
		"hp": 1,
		"speed": 245.0,
		"patrol_speed": 105.0,
		"sight_range": 370.0,
		"sight_fov": 135.0,
		"reaction_time": 0.30,
		"weapon": "mirror_shard",
		"body_color": Color("4C1D95"),
		"accent_color": Color("C81D25")
	},
	"heavy": {
		"label": "Тяжёлый",
		"hp": 2,
		"speed": 140.0,
		"patrol_speed": 70.0,
		"sight_range": 380.0,
		"sight_fov": 110.0,
		"reaction_time": 0.44,
		"weapon": "shotgun",
		"body_color": Color("0F172A"),
		"accent_color": Color("F59E0B")
	},
	"sponsor": {
		"label": "Спонсор", "hp": 1, "speed": 148.0, "patrol_speed": 62.0,
		"sight_range": 360.0, "sight_fov": 100.0, "reaction_time": 0.51,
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
		# Dim corners in the original floor plans, before the gallery is inserted.
		s.memories = [
			[],[],[Vector2(924,558),Vector2(410,364)],
			[Vector2(1484,929),Vector2(1110,494)],
			[Vector2(1324,1106),Vector2(570,465)],
			[Vector2(498,1210),Vector2(1247,771)]
		][i]
		for pair in _crowd(i):
			s.civilians.append({"pos":Vector2(pair[0],pair[1]),"refuge":Vector2(pair[2],pair[3])})
		s.weapons.append({"id":"katana","pos":s.player_spawn+(Vector2(65,20) if i==0 else Vector2(88,40))})
		_stage_life(s)
		_insert_gallery(s, [852,952,1032,444,948,444][i], i != 4)
	return stages

# Local coordinates before gallery expansion. Each lane is open at both ends.
static func _stage_life(s: Dictionary) -> void:
	var lane: Rect2
	var fittings: Array
	var duties: Array
	match s.index:
		0: # Backstage passage behind the dressing mirrors.
			lane = Rect2(864,214,312,110)
			s.walls.append(Rect2(957,190,126,24))
			fittings = [["КОФЕ",1120,336,38,52],["КАШПО",40,696,50,48],["КАШПО",281,464,42,45]]
			duties = [[0,"papers",194,430,-90],[14,"papers",1022,648,90]]
		1: # Coat check queue and staff lane.
			lane = Rect2(24,166,90,246)
			s.walls.append(Rect2(114,214,24,164))
			fittings = [["КАШПО",40,433,46,46],["КАШПО",1260,125,52,65],["VIP-ДИВАН",1290,489,34,152],["КОФЕ",147,221,38,56]]
			duties = [[0,"drink",194,312,-129],[2,"phone",242,187,0],[4,"phone",836,380,55],[6,"drink",596,124,90],[8,"drink",551,460,-72],[9,"mix",615,744,-90],[12,"drink",1227,308,90],[14,"phone",1204,686,90]]
		2: # Service aisle behind the security station.
			lane = Rect2(24,163,105,587)
			s.walls.append_array([Rect2(129,201,24,124),Rect2(129,531,24,184)])
			fittings = [["КАШПО",256,52,56,95],["КАШПО",1056,361,65,57],["СЕРВЕР",155,210,42,104],["КОФЕ",1351,500,40,49]]
			duties = [[0,"papers",443,133,-90],[1,"papers",790,183,-90],[3,"papers",517,704,90],[5,"phone",554,236,163],[6,"drink",956,448,-90],[9,"papers",905,766,90],[11,"phone",610,835,-95],[13,"papers",1224,645,90],[14,"phone",1140,177,-90]]
		3: # A cloister along the west side of the banquet hall.
			lane = Rect2(456,497,91,443)
			s.walls.append_array([Rect2(547,539,24,133),Rect2(547,833,24,94)])
			fittings = [["КАШПО",472,90,52,94],["КАШПО",1010,65,52,78],
				["КАШПО",1187,467,105,69],["КАШПО",1477,467,91,86],
				["КАШПО",1187,578,51,121],["КАШПО",1514,587,54,143],
				["КАШПО",1194,798,106,52],["КАШПО",1530,764,40,76],
				["ФОНТАН",1332,612,96,96],["ЛАВКА",1252,598,30,118],["ЛАВКА",1474,598,30,118]]
			duties = [[1,"phone",1460,1007,70],[3,"papers",218,1089,-90],[5,"drink",234,599,90],[7,"phone",238,249,-90],[8,"drink",314,100,170],[9,"drink",633,922,-110],[11,"phone",932,601,180],[13,"drink",1450,748,-112],[14,"phone",1447,541,170],[15,"papers",1350,219,90],[19,"drink",824,303,-90]]
		4: # Cable duct between the recording booths.
			lane = Rect2(1096,405,164,335)
			s.walls.append_array([Rect2(1072,421,24,105),Rect2(1072,636,24,62)])
			fittings = [["КОФР",1633,846,49,78],["КОЛОНКИ",1296,57,51,98],["СЕРВЕР",907,506,26,133],["КОФР",169,437,60,65]]
			duties = [[0,"papers",1598,901,-25],[2,"mix",1489,625,-90],[3,"phone",1394,481,66],[4,"mix",1494,278,-90],[6,"phone",1144,175,155],[9,"papers",1178,1011,180],[10,"mix",770,228,-90],[12,"mix",875,560,0],[14,"mix",744,994,90],[16,"mix",387,141,-90],[18,"papers",170,1056,-90],[20,"phone",334,768,-105]]
		_: # Back route behind the two lift lobbies.
			lane = Rect2(455,24,842,101)
			s.walls.append_array([Rect2(656,125,126,24),Rect2(964,125,121,24)])
			fittings = [["КАШПО",55,43,59,72],["КАШПО",1646,38,56,66],["КАШПО",490,884,74,78],["КАШПО",1195,885,68,72],["БАР",1659,988,44,174],["СЕРВЕР",43,975,46,112]]
			duties = [[0,"papers",816,1056,-90],[2,"phone",1136,934,145],[4,"mix",119,998,180],[6,"papers",230,723,-90],[9,"phone",196,99,-90],[11,"drink",900,117,-90],[13,"phone",1536,112,-90],[15,"papers",1496,612,90],[16,"phone",1620,771,-142],[17,"drink",1620,1057,0],[19,"phone",632,600,-110],[22,"phone",937,710,-105]]
	s.rooms.append([lane,"",0,Color("202031")])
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
	return [
		[[483,377,393,324],[532,147,397,87],[623,656,807,744]],
		[[527,275,377,266],[565,503,383,546],[725,324,906,287],[790,565,901,769],[640,123,470,65]],
		[[480,148,390,56],[837,366,985,347],[592,682,396,828]],
		[[815,681,696,950],[884,670,1090,680],[262,262,395,385],[1307,570,1368,484]],
		[[666,242,558,339],[795,943,886,833],[1476,337,1332,341]],
		[]
	][index]

static func _build_level_01() -> Dictionary:
	return {
		"bounds": Vector2(1200, 940),
		"palette": {
			"floor_a": Color("302437"),
			"floor_b": Color("392D42"),
			"wall": Color("201629"),
			"wall_trim": Color("F4A6C1"),
			"neon": Color("7CE8D5"),
			"prop": Color("C48BA3"),
			"blood": Color("C81D25")
		},
		"player_spawn": Vector2(160, 864),
		"exit_rect": Rect2(76, 816, 86, 88),
		"safe": Rect2(64,788,192,128), "gates": [4,5], "last_group": 3, "boss_hp": 2,
		"reserve_posts": [Vector2(636,170),Vector2(800,198),Vector2(667,615),Vector2(792,635),Vector2(1140,300),Vector2(890,150),Vector2(1050,345)],
		"rooms": [[Rect2(64,788,192,128),"ТАМБУР",0],[Rect2(24,24,316,740),"РЕСЕПШН",1],
			[Rect2(364,24,476,740),"ПАРКЕТ",2],[Rect2(864,24,312,376),"ГРИМЁРКА",3],[Rect2(864,424,312,340),"КАБИНЕТ",1]],
		"panels": [Vector2(125,318),Vector2(775,137)],
		"tapes": [Vector2(67,164),Vector2(682,563),Vector2(1100,478)],
		"walls": [
			# Outer perimeter
			Rect2(0, 0, 1200, 24),
			Rect2(0,764,120,24),Rect2(200,764,1000,24),
			Rect2(40,788,24,128),Rect2(256,788,24,128),Rect2(40,916,240,24),
			Rect2(0, 0, 24, 788),
			Rect2(1176, 0, 24, 788),
			# Left divider x=340 with 2 doorways (200..280, 520..600)
			Rect2(340, 24, 24, 176),
			Rect2(340, 280, 24, 240),
			Rect2(340, 600, 24, 164),
			# Studio pillars
			Rect2(560, 220, 48, 48),
			Rect2(560, 520, 48, 48),
			# Right divider x=840 with 2 doorways (174..254, 544..624)
			Rect2(840, 24, 24, 150),
			Rect2(840, 254, 24, 290),
			Rect2(840, 624, 24, 140),
			# Right wing horizontal divider y=400 with doorway (1004..1084)
			Rect2(864, 400, 140, 24),
			Rect2(1084, 400, 92, 24)
		],
		"glass_walls": [
			Rect2(364, 460, 196, 14)
		],
		"props": [
			{"rect":Rect2(42,64,134,40),"label":"ШКАФЧИКИ"},
			{"rect":Rect2(51,533,40,60),"label":"КОФЕ"},
			{"rect":Rect2(38,350,40,137),"label":"ЛАВКА"},
			{"rect":Rect2(282,64,35,126),"label":"ШКАФЧИКИ"},
			{"rect":Rect2(409,597,43,103),"label":"КОЛОНКИ"},
			{"rect":Rect2(730,246,66,53),"label":"ПУЛЬТ"},
			{"rect":Rect2(895,335,96,40),"label":"ЛАВКА"},
			{"rect":Rect2(1112,476,38,86),"label":"СЕЙФ"},
			{"rect": Rect2(102, 361, 160, 36), "label": "РЕСЕПШН", "color": Color("F4A6C1")},
			{"rect": Rect2(400, 40, 380, 16), "label": "ЗЕРКАЛО", "color": Color("7CE8D5")},
			{"rect": Rect2(960, 60, 170, 36), "label": "ГРИМЁРКА", "color": Color("F4A6C1")},
			{"rect": Rect2(990, 680, 140, 48), "label": "СТОЛ", "color": Color("8A5A70")}
		],
		"doors": [
			{"pos": Vector2(352, 200), "vertical": true, "length": 80.0},
			{"pos": Vector2(352, 520), "vertical": true, "length": 80.0},
			{"pos": Vector2(120, 776), "vertical": false, "length": 80.0},
			{"pos": Vector2(852, 174), "vertical": true, "length": 80.0},
			{"pos": Vector2(852, 544), "vertical": true, "length": 80.0},
			{"pos": Vector2(1004, 412), "vertical": false, "length": 80.0}
		],
		"weapons": [
			{"id": "mic_stand", "pos": Vector2(193, 836)},
			{"id":"pistol","pos":Vector2(248,128)},
			{"id": "mirror_shard", "pos": Vector2(460, 110)},
			{"id": "bottle", "pos": Vector2(930, 140)},
			{"id": "pistol", "pos": Vector2(720, 680)}
		],
		"note_pos": [Vector2(1060, 640),Vector2(1050, 130)],
		"enemies": [
			_post("bouncer","mic_stand",194,434,160,745),
			_post("bouncer","bottle",667,92,452,310),
			_post("bouncer","mic_stand",805,133,501,380),
			_post("bouncer","mic_stand",618,351,413,360),
			_post("hunter","mirror_shard",678,158,678,620),
			_post("bouncer","bottle",634,703,510,535),
			_post("bouncer","pistol",771,716,758,541),
			_post("bouncer","bottle",784,370,700,368),
			_post("hunter","mirror_shard",655,490,477,147),
			_post("bouncer","bottle",980,230,1090,290),
			_post("bouncer","pistol",1101,185,964,191),
			_post("hunter","mic_stand",923,277,986,269),
			_post("bouncer","mic_stand",940,518,932,667),
			_post("hunter","bottle",1091,601,977,602),
			_post("manager","pistol",1020,560,1077,528)
		]
	}

static func _build_level_02() -> Dictionary:
	return {
		"bounds": Vector2(1360, 860),
		"palette": {
			"floor_a": Color("12101A"),
			"floor_b": Color("181424"),
			"wall": Color("1B1438"),
			"wall_trim": Color("E0218A"),
			"neon": Color("E0218A"),
			"prop": Color("3B1D5E"),
			"blood": Color("C81D25")
		},
		"player_spawn": Vector2(110, 720),
		"exit_rect": Rect2(44, 660, 120, 150),
		"shortcuts": [Rect2(320,324,24,64)],
		"safe": Rect2(24,524,298,313), "gates": [3,4], "last_group": 5, "boss_hp": 3,
		"rooms": [[Rect2(24,524,296,312),"СЛУЖЕБНЫЙ",0],[Rect2(24,24,296,476),"ГАРДЕРОБ",1],
			[Rect2(344,24,596,812),"ТАНЦПОЛ",4],[Rect2(964,24,372,406),"VIP-ЗАЛ",3],[Rect2(964,454,372,382),"ЛОЖА",1]],
		"panels": [Vector2(76,361),Vector2(824,81)],
		"tapes": [Vector2(264,147),Vector2(442,714),Vector2(1020,385)],
		"walls": [
			Rect2(0, 0, 1360, 24),
			Rect2(0, 836, 1360, 24),
			Rect2(0, 0, 24, 860),
			Rect2(1336, 0, 24, 860),
			# Left storage divider y=500 with doorway (144..224)
			Rect2(24, 500, 120, 24),
			Rect2(224, 500, 96, 24),
			# Vertical x=320 with doorways (224..304, 634..714)
			Rect2(320, 24, 24, 200),
			Rect2(320,304,24,20), Rect2(320,388,24,246),
			Rect2(320, 714, 24, 122),
			# Bar counters & DJ booth
			Rect2(500, 200, 220, 36),
			Rect2(500, 620, 220, 36),
			Rect2(600, 390, 80, 80),
			# Right VIP wall x=940 with doorways (174..254, 564..644)
			Rect2(940, 24, 24, 150),
			Rect2(940, 254, 24, 310),
			Rect2(940, 644, 24, 192),
			# Right horizontal y=430 with doorway (1114..1194)
			Rect2(964, 430, 150, 24),
			Rect2(1194, 430, 142, 24)
		],
		"glass_walls": [
			Rect2(634, 236, 14, 154),
			Rect2(634, 470, 14, 150)
		],
		"props": [
			{"rect":Rect2(43,549,81,41),"label":"ШКАФЧИКИ"},
			{"rect":Rect2(278,58,34,140),"label":"ГАРДЕРОБ"},
			{"rect":Rect2(374,383,44,88),"label":"КОЛОНКИ"},
			{"rect":Rect2(866,402,42,107),"label":"КОЛОНКИ"},
			{"rect":Rect2(534,669,171,42),"label":"ПУЛЬТ"},
			{"rect":Rect2(1181,349,108,35),"label":"БАР"},
			{"rect":Rect2(1006,501,129,45),"label":"VIP-ДИВАН"},
			{"rect": Rect2(70, 80, 160, 44), "label": "СКЛАД", "color": Color("4C1D95")},
			{"rect": Rect2(510, 160, 200, 30), "label": "БАР", "color": Color("E0218A")},
			{"rect": Rect2(1060, 70, 190, 46), "label": "VIP-ДИВАН", "color": Color("9D174D")},
			{"rect": Rect2(1110, 720, 160, 50), "label": "СЕЙФ", "color": Color("312E81")}
		],
		"doors": [
			{"pos": Vector2(144, 512), "vertical": false, "length": 80.0},
			{"pos": Vector2(332, 224), "vertical": true, "length": 80.0},
			{"pos": Vector2(332, 634), "vertical": true, "length": 80.0},
			{"pos": Vector2(952, 174), "vertical": true, "length": 80.0},
			{"pos": Vector2(952, 564), "vertical": true, "length": 80.0},
			{"pos": Vector2(1114, 442), "vertical": false, "length": 80.0}
		],
		"weapons": [
			{"id": "bottle", "pos": Vector2(155, 706)},
			{"id":"pistol","pos":Vector2(247,637)},
			{"id": "shotgun", "pos": Vector2(160, 200)},
			{"id": "mirror_shard", "pos": Vector2(460, 430)},
			{"id": "pistol", "pos": Vector2(780, 720)}
		],
		"note_pos": [Vector2(1160, 170),Vector2(1180, 660)],
		"enemies": [
			_enemy("bouncer","bottle",180,320,180,180),
			_enemy("hunter","mirror_shard",214,431,87,418),
			_enemy("bouncer","pistol",253,185,66,182),
			_enemy("hunter","mirror_shard",450,310,452,560),
			_enemy("bouncer","mic_stand",781,280,780,540),
			_enemy("manager","smg",810,700,747,751),
			_enemy("bouncer","bottle",744,107,411,104),
			_enemy("manager","pistol",848,159,853,312),
			_enemy("hunter","bottle",545,414,553,537),
			_enemy("bouncer","mic_stand",561,774,389,761),
			_enemy("bouncer","mic_stand",386,601,452,752),
			_enemy("hunter","mirror_shard",749,391,745,575),
			_enemy("manager","pistol",1080,250,1210,250),
			_enemy("hunter","mirror_shard",1050,650,1220,560),
			_enemy("heavy","shotgun",1220,690,1120,690),
			_enemy("bouncer","mic_stand",1256,237,1130,300),
			_enemy("manager","smg",1141,168,1295,251)
		]
	}

static func _build_level_03() -> Dictionary:
	return {
		"bounds": Vector2(1440, 900),
		"palette": {
			"floor_a": Color("2C3540"),
			"floor_b": Color("252E38"),
			"wall": Color("151B22"),
			"wall_trim": Color("5E81AC"),
			"neon": Color("38BDF8"),
			"prop": Color("475569"),
			"blood": Color("C81D25")
		},
		"player_spawn": Vector2(110, 450),
		"exit_rect": Rect2(44, 380, 110, 150),
		"shortcuts": [Rect2(704,300,80,24)],
		"safe": Rect2(24,24,317,853), "gates": [7,8], "last_group": 5, "boss_hp": 3,
		"rooms": [[Rect2(24,24,316,852),"ОХРАНА",0],[Rect2(364,24,656,276),"ОТДЕЛ КАДРОВ",5],
			[Rect2(364,324,656,276),"ГАЛЕРЕЯ",1],[Rect2(364,624,656,252),"АРХИВ",5],
			[Rect2(1044,24,372,426),"ДИРЕКТОР",3],[Rect2(1044,474,372,402),"ПЕРЕГОВОРЫ",5]],
		"terminals": [Vector2(926,85),Vector2(443,785)],
		"panels": [Vector2(423,250),Vector2(928,768)],
		"tapes": [Vector2(196,350),Vector2(901,538),Vector2(1355,578)],
		"walls": [
			Rect2(0, 0, 1440, 24),
			Rect2(0, 876, 1440, 24),
			Rect2(0, 0, 24, 900),
			Rect2(1416, 0, 24, 900),
			# Left lobby x=340 with 3 doorways (164..244, 420..500, 660..740)
			Rect2(340, 24, 24, 140),
			Rect2(340, 244, 24, 176),
			Rect2(340, 500, 24, 160),
			Rect2(340, 740, 24, 136),
			# Top corridor y=300 with doorways (564..644, 844..924)
			Rect2(364, 300, 200, 24),
			Rect2(644,300,60,24), Rect2(784,300,60,24),
			Rect2(924, 300, 96, 24),
			# Bottom archive y=600 with doorways (524..604, 824..904)
			Rect2(364, 600, 160, 24),
			Rect2(604, 600, 220, 24),
			Rect2(904, 600, 116, 24),
			# Cubicles & corridor cover
			Rect2(520, 120, 90, 28),
			Rect2(740, 120, 90, 28),
			Rect2(600, 440, 140, 32),
			# Right executive wing x=1020 with doorways (194..274, 614..694)
			Rect2(1020, 24, 24, 170),
			Rect2(1020, 274, 24, 340),
			Rect2(1020, 694, 24, 182),
			# Executive divider y=450 with doorway (1194..1274)
			Rect2(1044, 450, 150, 24),
			Rect2(1274, 450, 142, 24)
		],
		"glass_walls": [
			Rect2(630, 24, 14, 136),
			Rect2(680, 624, 14, 96)
		],
		"props": [
			{"rect":Rect2(267,747,46,110),"label":"ШКАФЧИКИ"},
			{"rect":Rect2(259,282,43,104),"label":"ЛАВКА"},
			{"rect":Rect2(417,63,92,35),"label":"СТОЛ"},
			{"rect":Rect2(925,375,62,36),"label":"КОФЕ"},
			{"rect":Rect2(793,800,173,37),"label":"АРХИВ"},
			{"rect":Rect2(1114,765,170,45),"label":"VIP-ДИВАН"},
			{"rect": Rect2(80, 100, 160, 40), "label": "ОХРАНА", "color": Color("475569")},
			{"rect": Rect2(460, 740, 200, 44), "label": "АРХИВ", "color": Color("5E81AC")},
			{"rect": Rect2(1140, 90, 200, 52), "label": "ДИРЕКТОР", "color": Color("334155")},
			{"rect": Rect2(1140, 680, 180, 44), "label": "ПЕРЕГОВОРЫ", "color": Color("475569")}
		],
		"doors": [
			{"pos": Vector2(352, 164), "vertical": true, "length": 80.0},
			{"pos": Vector2(352, 420), "vertical": true, "length": 80.0},
			{"pos": Vector2(352, 660), "vertical": true, "length": 80.0},
			{"pos": Vector2(564, 312), "vertical": false, "length": 80.0},
			{"pos": Vector2(844, 312), "vertical": false, "length": 80.0},
			{"pos": Vector2(524, 612), "vertical": false, "length": 80.0},
			{"pos": Vector2(824, 612), "vertical": false, "length": 80.0},
			{"pos": Vector2(1032, 194), "vertical": true, "length": 80.0},
			{"pos": Vector2(1032, 614), "vertical": true, "length": 80.0},
			{"pos": Vector2(1194, 462), "vertical": false, "length": 80.0}
		],
		"weapons": [
			{"id": "mic_stand", "pos": Vector2(155, 447)},
			{"id": "pistol", "pos": Vector2(240, 660)},
			{"id": "smg", "pos": Vector2(670, 520)},
			{"id": "mirror_shard", "pos": Vector2(1085, 787)}
		],
		"note_pos": [Vector2(740, 760),Vector2(1280, 180)],
		"enemies": [
			_enemy("bouncer","pistol",450,210,660,210),
			_enemy("manager","smg",880,170,706,209),
			_enemy("heavy","shotgun",780,516,468,518),
			_enemy("hunter","mirror_shard",510,689,470,650),
			_enemy("bouncer","mic_stand",468,384,668,391),
			_enemy("hunter","bottle",574,236,427,235),
			_enemy("manager","pistol",970,514,852,513),
			_enemy("bouncer","bottle",980,244,760,244),
			_enemy("bouncer","pistol",412,672,461,665),
			_enemy("bouncer","mic_stand",940,667,912,762),
			_enemy("hunter","mirror_shard",815,747,744,669),
			_enemy("bouncer","pistol",638,847,421,839),
			_enemy("hunter","mic_stand",806,355,792,555),
			_enemy("bouncer","mic_stand",1130,560,1290,560),
			_enemy("manager","smg",1140,280,1290,320),
			_enemy("heavy","shotgun",1280,236,1140,200),
			_enemy("hunter","mirror_shard",1348,818,1300,792),
			_enemy("manager","pistol",1353,363,1161,364)
		]
	}

# Split a partition into two aligned faces. Keep the original locks and
# glass on the objective side and use open portals on the approach side.
const GALLERY_STEP := 168.0

static func _expand_rect(r: Rect2, seam: float) -> Rect2:
	if r.position.x >= seam:
		r.position.x += GALLERY_STEP
	elif r.end.x > seam:
		r.size.x += GALLERY_STEP
	return r

static func _shift_points(points: Array, seam: float) -> void:
	for i in points.size():
		if points[i].x > seam:
			points[i] += Vector2.RIGHT * GALLERY_STEP

static func _insert_gallery(s: Dictionary, seam: float, locks_right: bool) -> void:
	var offset := Vector2.RIGHT * GALLERY_STEP
	var bottom: float = s.bounds.y - 24 if s.index<3 else s.safe.position.y - 12
	if s.index==0:
		bottom = s.safe.position.y-24
	s.gallery = Rect2(seam+12,24,GALLERY_STEP-24,bottom-24)
	s.bounds += offset
	for i in s.walls.size():
		var wall: Rect2 = s.walls[i]
		if wall.size.x == 24 and wall.get_center().x == seam:
			s.walls.append(Rect2(wall.position+offset,wall.size))
		else:
			s.walls[i] = _expand_rect(wall,seam)
	for room in s.rooms:
		room[0] = _expand_rect(room[0],seam)
	for key in ["safe","exit_rect"]:
		s[key] = _expand_rect(s[key],seam)
	if s.player_spawn.x > seam:
		s.player_spawn += offset
	for prop in s.props:
		prop.rect = _expand_rect(prop.rect,seam)
	for i in s.get("shortcuts",[]).size():
		s.shortcuts[i] = _expand_rect(s.shortcuts[i],seam)
	for i in s.glass_walls.size():
		var pane: Rect2 = s.glass_walls[i]
		if pane.get_center().x > seam or (locks_right and pane.get_center().x == seam):
			s.glass_walls[i] = Rect2(pane.position+offset,pane.size)
	for item in s.doors + s.enemies + s.weapons + s.clues:
		if item.pos.x > seam or (locks_right and item.pos.x == seam):
			item.pos += offset
	for guest in s.civilians:
		if guest.pos.x > seam:
			guest.pos += offset
		if guest.refuge.x > seam:
			guest.refuge += offset
	for enemy in s.enemies:
		_shift_points(enemy.patrol,seam)
	for key in ["panels","tapes","terminals","memories"]:
		_shift_points(s.get(key,[]),seam)
	_shift_points(s.get("reserve_posts",[]),seam)
