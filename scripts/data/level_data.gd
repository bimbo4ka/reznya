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
		"sight_range": 430.0,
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
		"sight_range": 490.0,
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
		"sight_range": 450.0,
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
		"sight_range": 470.0,
		"sight_fov": 110.0,
		"reaction_time": 0.44,
		"weapon": "shotgun",
		"body_color": Color("0F172A"),
		"accent_color": Color("F59E0B")
	}
}

static func get_cutscenes() -> Dictionary:
	return {
		"CS_01": {
			"id": "CS_01",
			"title": "CS_01 // ГЛЯНЕЦ И ПУСТОТА",
			"bg_color": Color("160B18"),
			"accent_color": Color("F4A6C1"),
			"next_action": "level",
			"next_level": 0,
			"frames": [
				{
					"speaker": "ВОСПОМИНАНИЕ",
					"tag": "ПРОЛОГ",
					"text": "Софиты, глянцевые постеры, обещания большого дебюта. Для зрителей она была идеальной айдол-мечтой с обложки.",
					"mood": "pastel"
				},
				{
					"speaker": "СЕСТРА (ИЗ ЧЕРНОВИКА)",
					"tag": "ЗАПИСЬ",
					"text": "«Контракт загнал меня в долг ещё до первого клипа. Они называют это “частными встречами для спонсоров”. Я больше не хочу улыбаться по команде».",
					"mood": "pastel"
				},
				{
					"speaker": "НОВОЕ СООБЩЕНИЕ [04]",
					"tag": "КУРАТОР",
					"text": "«Ты ищешь тех, кто сломал её. Начни с того, кто первым улыбался ей в лицо и подсовывал бумаги. Танцевальная студия “Pink Step”. Сегодня там никого лишнего — только охрана и менеджер».",
					"mood": "curator"
				},
				{
					"speaker": "ГЕРОИНЯ",
					"tag": "НАСТРОЙ",
					"text": "Руки дрожат, но отступать некуда. Если система прячет правду за неоном — придётся выбить её силой.",
					"mood": "blood"
				}
			]
		},
		"CS_02": {
			"id": "CS_02",
			"title": "CS_02 // ЦЕНА КОНТРАКТА",
			"bg_color": Color("120D24"),
			"accent_color": Color("E0218A"),
			"next_action": "level",
			"next_level": 1,
			"frames": [
				{
					"speaker": "ТИШИНА ПОСЛЕ СХВАТКИ",
					"tag": "PINK STEP",
					"text": "Музыка обрывается. На светлом паркете студии остаются только осколки зеркал, гильзы и бумаги с бесконечными штрафами.",
					"mood": "dark"
				},
				{
					"speaker": "НОВОЕ СООБЩЕНИЕ [04]",
					"tag": "КУРАТОР",
					"text": "«Ты быстрая. Он был не один. Те, кто покупал её время и передавал заказы, сегодня в закрытой зоне клуба “Afterglow”. Служебный вход открыт. Он всё ещё думает, что это просто работа».",
					"mood": "curator"
				},
				{
					"speaker": "ГЕРОИНЯ",
					"tag": "МЫСЛИ",
					"text": "Дышать становится проще только тогда, когда в руках тяжёлый ствол. Кто этот отправитель — не важно, пока он даёт точные адреса.",
					"mood": "blood"
				}
			]
		},
		"CS_03": {
			"id": "CS_03",
			"title": "CS_03 // КОНВЕЙЕР",
			"bg_color": Color("151C24"),
			"accent_color": Color("5E81AC"),
			"next_action": "level",
			"next_level": 2,
			"frames": [
				{
					"speaker": "АРХИВ AFTERGLOW",
					"tag": "УЛИКИ",
					"text": "Журнал VIP-гостей сходится на одной компании — агентство “Starlight” прикрывало отбор и списание артисток под видом продюсирования.",
					"mood": "dark"
				},
				{
					"speaker": "НОВОЕ СООБЩЕНИЕ [04]",
					"tag": "КУРАТОР",
					"text": "«В офисе “Starlight” лежат документы, по которым её списали как “проблемную”. Человек на третьем этаже знает, кому её передали в ту ночь. Забери ответы».",
					"mood": "curator"
				},
				{
					"speaker": "ГЕРОИНЯ",
					"tag": "НАДЛОМ",
					"text": "Я уже не считаю, сколько дверей выбила. В голове только маршрут, тайминги и шум выстрелов.",
					"mood": "blood"
				}
			]
		},
		"CS_04": {
			"id": "CS_04",
			"title": "CS_04 // ЗЕРКАЛО В КРОВИ (ФИНАЛ ПРОТОТИПА)",
			"bg_color": Color("0B0B10"),
			"accent_color": Color("C81D25"),
			"next_action": "menu",
			"next_level": 0,
			"frames": [
				{
					"speaker": "ОФИС STARLIGHT",
					"tag": "ТИШИНА",
					"text": "Последний выстрел глохнет в бетонном коридоре. В отчёте со стола значится: “Объект сорвала закрытую встречу и пыталась предупредить стажёрок. Ликвидация одобрена”.",
					"mood": "dark"
				},
				{
					"speaker": "ПРАВДА",
					"tag": "ОТПОР",
					"text": "Она не сломалась тихо. Сестра дала им отпор, сорвала сделку и погибла за неповиновение.",
					"mood": "pastel"
				},
				{
					"speaker": "ГЕРОИНЯ",
					"tag": "ПЕРЕЛОМ",
					"text": "Я смотрю на свои руки в крови. Всю эту комнату я прошла на полном автомате — без злости, без слёз, без жалости. Во что я превратилась? Я уже не мщу за неё. Я просто убиваю, потому что мне сказали...",
					"mood": "blood"
				},
				{
					"speaker": "НОВОЕ СООБЩЕНИЕ [04]",
					"tag": "КУРАТОР",
					"text": "«Отлично сработано. Помехи в “Starlight” устранены. Следующая точка — закрытый приём “Aurelia”. Жду отчёт».",
					"mood": "curator"
				},
				{
					"speaker": "ПРОДОЛЖЕНИЕ СЛЕДУЕТ",
					"tag": "ПРОТОТИП",
					"text": "В полной версии: уровень 04 «Aurelia», архив «Prism» и финал на объекте «Velvet Crown» под вой полицейских сирен.",
					"mood": "dark"
				}
			]
		}
	}

static func get_levels() -> Array:
	return [
		_build_level_01(),
		_build_level_02(),
		_build_level_03()
	]

static func _build_level_01() -> Dictionary:
	return {
		"index": 0,
		"code": "01",
		"name": "Танцевальная студия «Pink Step»",
		"subtitle": "Старт мести • Первое сообщение куратора",
		"music": "pink_step",
		"strobe": false,
		"bounds": Vector2(1200, 800),
		"palette": {
			"floor_a": Color("EAE4E9"),
			"floor_b": Color("E1D6E0"),
			"wall": Color("3D293A"),
			"wall_trim": Color("F4A6C1"),
			"neon": Color("7CE8D5"),
			"prop": Color("C48BA3"),
			"blood": Color("C81D25")
		},
		"curator_intro": "«04»: Служебный зал Pink Step. Не оставляй свидетелей и проверь бумаги менеджера.",
		"next_cutscene": "CS_02",
		"player_spawn": Vector2(120, 640),
		"exit_rect": Rect2(44, 580, 110, 160),
		"walls": [
			# Outer perimeter
			Rect2(0, 0, 1200, 24),
			Rect2(0, 776, 1200, 24),
			Rect2(0, 0, 24, 800),
			Rect2(1176, 0, 24, 800),
			# Left divider x=340 with 2 doorways (200..280, 520..600)
			Rect2(340, 24, 24, 176),
			Rect2(340, 280, 24, 240),
			Rect2(340, 600, 24, 176),
			# Left room horizontal divider y=420 with doorway (164..244)
			Rect2(24, 420, 140, 24),
			Rect2(244, 420, 96, 24),
			# Studio pillars
			Rect2(560, 220, 48, 48),
			Rect2(560, 520, 48, 48),
			# Right divider x=840 with 2 doorways (174..254, 544..624)
			Rect2(840, 24, 24, 150),
			Rect2(840, 254, 24, 290),
			Rect2(840, 624, 24, 152),
			# Right wing horizontal divider y=400 with doorway (1004..1084)
			Rect2(864, 400, 140, 24),
			Rect2(1084, 400, 92, 24)
		],
		"glass_walls": [
			Rect2(364, 460, 196, 14)
		],
		"props": [
			{"rect": Rect2(60, 80, 160, 36), "label": "РЕСЕПШН", "color": Color("F4A6C1")},
			{"rect": Rect2(400, 40, 380, 16), "label": "ЗЕРКАЛО", "color": Color("7CE8D5")},
			{"rect": Rect2(960, 60, 170, 36), "label": "ГРИМЁРКА", "color": Color("F4A6C1")},
			{"rect": Rect2(990, 680, 140, 48), "label": "СТОЛ", "color": Color("8A5A70")}
		],
		"doors": [
			{"pos": Vector2(352, 200), "vertical": true, "length": 80.0},
			{"pos": Vector2(352, 520), "vertical": true, "length": 80.0},
			{"pos": Vector2(164, 432), "vertical": false, "length": 80.0},
			{"pos": Vector2(852, 174), "vertical": true, "length": 80.0},
			{"pos": Vector2(852, 544), "vertical": true, "length": 80.0},
			{"pos": Vector2(1004, 412), "vertical": false, "length": 80.0}
		],
		"weapons": [
			{"id": "mic_stand", "pos": Vector2(210, 560)},
			{"id": "mirror_shard", "pos": Vector2(460, 110)},
			{"id": "bottle", "pos": Vector2(930, 140)},
			{"id": "pistol", "pos": Vector2(720, 680)}
		],
		"clues": [
			{
				"id": "pink_contract",
				"pos": Vector2(1060, 640),
				"type": "КОНТРАКТ И ДОЛГИ",
				"title": "Штрафной лист Pink Step",
				"body": "В бумагах имя сестры: штрафы за «недостаточную улыбчивость» и принудительные переработки. Долг списан в счёт выездов клуба «Afterglow»."
			},
			{
				"id": "pink_notebook",
				"pos": Vector2(1050, 130),
				"type": "ЛИЧНАЯ ВЕЩЬ",
				"title": "Порванный черновик текста",
				"body": "На полях тетради с хореографией почерк сестры: «Если не пустят на сцену честно — уйду сама. Никто не имеет права торговать нами»."
			}
		],
		"enemies": [
			{
				"type": "bouncer",
				"pos": Vector2(210, 260),
				"patrol": [Vector2(210, 260), Vector2(140, 180)],
				"weapon": "mic_stand"
			},
			{
				"type": "bouncer",
				"pos": Vector2(490, 360),
				"patrol": [Vector2(490, 360), Vector2(700, 360)],
				"weapon": "mic_stand"
			},
			{
				"type": "hunter",
				"pos": Vector2(680, 160),
				"patrol": [Vector2(680, 160), Vector2(680, 620)],
				"weapon": "mirror_shard"
			},
			{
				"type": "bouncer",
				"pos": Vector2(980, 230),
				"patrol": [Vector2(980, 230), Vector2(1090, 290)],
				"weapon": "bottle"
			},
			{
				"type": "manager",
				"pos": Vector2(1020, 560),
				"patrol": [Vector2(1020, 560), Vector2(930, 670)],
				"weapon": "pistol"
			}
		]
	}

static func _build_level_02() -> Dictionary:
	return {
		"index": 1,
		"code": "02",
		"name": "Клуб «Afterglow»",
		"subtitle": "Вскрытие связей • Закрытые VIP-встречи",
		"music": "afterglow",
		"strobe": true,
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
		"curator_intro": "«04»: Клуб Afterglow. Спонсоры и охрана в сборе. Не подпускай «Охотников» вплотную.",
		"next_cutscene": "CS_03",
		"player_spawn": Vector2(110, 720),
		"exit_rect": Rect2(44, 660, 120, 150),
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
			Rect2(320, 304, 24, 330),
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
			{"id": "bottle", "pos": Vector2(220, 660)},
			{"id": "shotgun", "pos": Vector2(160, 200)},
			{"id": "mirror_shard", "pos": Vector2(460, 430)},
			{"id": "pistol", "pos": Vector2(780, 720)}
		],
		"clues": [
			{
				"id": "afterglow_log",
				"pos": Vector2(1160, 170),
				"type": "ЖУРНАЛ ВСТРЕЧ",
				"title": "Список VIP-броней",
				"body": "В журнале отмечены коды девушек из «Starlight». Против имени сестры стоит красная пометка: «Отказалась выходить. Передать куратору этажа»."
			},
			{
				"id": "afterglow_warning",
				"pos": Vector2(1180, 660),
				"type": "ПЕРЕПИСКА",
				"title": "Сообщение на терминале",
				"body": "«Она пыталась предупредить остальных новеньких. Менеджер Starlight велел закрыть вопрос тихо, иначе Velvet Crown заберёт контракт»."
			}
		],
		"enemies": [
			{
				"type": "bouncer",
				"pos": Vector2(180, 320),
				"patrol": [Vector2(180, 320), Vector2(180, 180)],
				"weapon": "bottle"
			},
			{
				"type": "hunter",
				"pos": Vector2(450, 310),
				"patrol": [Vector2(450, 310), Vector2(450, 560)],
				"weapon": "mirror_shard"
			},
			{
				"type": "bouncer",
				"pos": Vector2(780, 280),
				"patrol": [Vector2(780, 280), Vector2(780, 540)],
				"weapon": "mic_stand"
			},
			{
				"type": "manager",
				"pos": Vector2(810, 700),
				"patrol": [Vector2(810, 700), Vector2(620, 730)],
				"weapon": "smg"
			},
			{
				"type": "manager",
				"pos": Vector2(1080, 250),
				"patrol": [Vector2(1080, 250), Vector2(1210, 250)],
				"weapon": "pistol"
			},
			{
				"type": "hunter",
				"pos": Vector2(1050, 650),
				"patrol": [Vector2(1050, 650), Vector2(1220, 560)],
				"weapon": "mirror_shard"
			},
			{
				"type": "heavy",
				"pos": Vector2(1220, 690),
				"patrol": [Vector2(1220, 690), Vector2(1120, 690)],
				"weapon": "shotgun"
			}
		]
	}

static func _build_level_03() -> Dictionary:
	return {
		"index": 2,
		"code": "03",
		"name": "Офис «Starlight» (3-й этаж)",
		"subtitle": "Контракты и списание • Правда о системе",
		"music": "starlight",
		"strobe": false,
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
		"curator_intro": "«04»: Третий этаж Starlight. Тяжёлая охрана носит броню — бей в упор, сбивай или добивай.",
		"next_cutscene": "CS_04",
		"player_spawn": Vector2(110, 450),
		"exit_rect": Rect2(44, 380, 110, 150),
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
			Rect2(644, 300, 200, 24),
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
			{"id": "mic_stand", "pos": Vector2(210, 260)},
			{"id": "pistol", "pos": Vector2(240, 660)},
			{"id": "smg", "pos": Vector2(670, 520)},
			{"id": "mirror_shard", "pos": Vector2(1120, 790)}
		],
		"clues": [
			{
				"id": "starlight_writeoff",
				"pos": Vector2(740, 760),
				"type": "СПИСАНИЕ АКТИВА",
				"title": "Приказ №14-Б",
				"body": "«Артистку списать как проблемную. Долг закрыть через фонды Aurelia. Документы о конфликте изъять из общего архива»."
			},
			{
				"id": "starlight_defiance",
				"pos": Vector2(1280, 180),
				"type": "УЛИКА ОБ ОТПОРЕ",
				"title": "Аудиорасшифровка инцидента",
				"body": "Она выбила дверь, ударила сопровождающего и успела крикнуть другим девушкам бежать. Её убрали показательно — не как жертву, а как угрозу рынку."
			}
		],
		"enemies": [
			{
				"type": "bouncer",
				"pos": Vector2(450, 210),
				"patrol": [Vector2(450, 210), Vector2(660, 210)],
				"weapon": "pistol"
			},
			{
				"type": "manager",
				"pos": Vector2(880, 170),
				"patrol": [Vector2(880, 170), Vector2(660, 210)],
				"weapon": "smg"
			},
			{
				"type": "heavy",
				"pos": Vector2(780, 450),
				"patrol": [Vector2(780, 450), Vector2(460, 450)],
				"weapon": "shotgun"
			},
			{
				"type": "hunter",
				"pos": Vector2(510, 720),
				"patrol": [Vector2(510, 720), Vector2(860, 720)],
				"weapon": "mirror_shard"
			},
			{
				"type": "bouncer",
				"pos": Vector2(1130, 560),
				"patrol": [Vector2(1130, 560), Vector2(1290, 560)],
				"weapon": "mic_stand"
			},
			{
				"type": "manager",
				"pos": Vector2(1140, 280),
				"patrol": [Vector2(1140, 280), Vector2(1290, 320)],
				"weapon": "smg"
			},
			{
				"type": "heavy",
				"pos": Vector2(1280, 220),
				"patrol": [Vector2(1280, 220), Vector2(1140, 200)],
				"weapon": "shotgun"
			}
		]
	}
