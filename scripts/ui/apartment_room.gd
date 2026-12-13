extends Node2D

const Ink := preload("res://scripts/entities/character_ink.gd")
const Fixtures := preload("res://scripts/world/fixtures.gd")
const RunData := preload("res://scripts/pink_step/run.gd")
const BOUNDS := Rect2(190,82,860,500)
const MINT := Color("7CE8D5")
const PINK := Color("E0218A")
const CREAM := Color("FFECDB")
const WALL := Color("201629")
const WALL_TRIM := Color("F4A6C1")
const SHADOW := Color("0D08175B")

# Windows and doors stay solid to movement; their drawings remain open and readable.
const EXTERIOR_COLLISIONS := [
	Rect2(190,82,350,20),Rect2(750,82,300,20),Rect2(190,102,20,460),Rect2(1030,102,20,460),
	Rect2(190,562,410,20),Rect2(688,562,362,20),Rect2(540,82,210,20),Rect2(600,562,88,20)
]
const PARTITION_COLLISIONS := [
	Rect2(470,102,14,66),Rect2(470,252,14,102),
	Rect2(210,354,90,14),Rect2(388,354,82,14),
	Rect2(470,368,14,56),Rect2(470,504,14,58),
	Rect2(484,452,76,14),Rect2(736,452,78,14),
	Rect2(814,102,14,62),Rect2(814,252,14,92),
	Rect2(814,358,14,34),Rect2(814,474,14,88)
]
const FURNITURE_COLLISIONS := [
	Rect2(226,150,134,98),Rect2(548,118,196,66),Rect2(624,192,44,32),Rect2(598,294,96,44),
	Rect2(224,434,128,98),Rect2(376,514,72,30),Rect2(726,516,68,32),
	Rect2(842,114,112,38),Rect2(966,114,48,56),Rect2(944,214,72,84),
	Rect2(876,370,56,38),Rect2(964,372,46,52),Rect2(912,484,104,62)
]

var destination := 1
var hero_position := Vector2(644,396)
var hero_facing := Vector2.DOWN
var hero_motion := Vector2.ZERO
var hero_look := "daily"
var interaction_zone := ""
var room_time := 0.0
var _step := 0.0
var _rng := RandomNumberGenerator.new()
var background_only := false
var _background_viewport: SubViewport
var _background_node: Node2D
var _dirty := true
var _effects: Node2D
var _phone_tick := -1
var _marker_tick := -1

func enter(number: int, look: String) -> void:
	var first := _background_viewport == null
	if first:
		_mount_background()
	if first or destination!=number:
		destination = number
		_background_node.set("destination",number)
		_background_node.queue_redraw()
		_background_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	hero_look = look
	_dirty = true

func _mount_background() -> void:
	_background_viewport = SubViewport.new()
	_background_viewport.disable_3d = true
	_background_viewport.size = Vector2i(640,360)
	_background_viewport.size_2d_override = Vector2i(1280,720)
	_background_viewport.size_2d_override_stretch = true
	_background_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_background_viewport.gui_disable_input = true
	_background_viewport.world_2d = World2D.new()
	add_child(_background_viewport)
	_background_node = Node2D.new()
	_background_node.set_script(get_script())
	_background_node.set("background_only",true)
	_background_node.set("destination",destination)
	_background_viewport.add_child(_background_node)
	var backdrop := Sprite2D.new()
	backdrop.centered = false
	backdrop.scale = Vector2(2,2)
	backdrop.texture = _background_viewport.get_texture()
	backdrop.z_index = -2
	add_child(backdrop)
	_effects = Node2D.new()
	_effects.z_index = -1
	_effects.draw.connect(_draw_effects)
	add_child(_effects)

# Called only while the apartment is visible. Keep the last rendered frame between changes.
func advance(delta: float, pos: Vector2, facing: Vector2, motion: Vector2, zone: String) -> void:
	room_time += delta
	var phone := int(room_time*3.0)
	var marker := -1 if zone.is_empty() else int(room_time*20.0)
	var effects_changed := _dirty or zone!=interaction_zone or marker!=_marker_tick or phone!=_phone_tick
	if effects_changed:
		_marker_tick = marker
		_phone_tick = phone
		interaction_zone = zone
		_effects.queue_redraw()
	if _dirty or motion!=Vector2.ZERO or pos!=hero_position or facing!=hero_facing or motion!=hero_motion:
		hero_position = pos
		hero_motion = motion
		hero_facing = facing
		_step += delta*motion.length()*14.0
		_dirty = false
		queue_redraw()
	elif not effects_changed:
		return
	var pixels := get_viewport() as SubViewport
	pixels.render_target_update_mode = SubViewport.UPDATE_ONCE

func _draw() -> void:
	if not background_only:
		if _background_viewport != null:
			_draw_rin()
		return
	_rng.seed = 7307
	_draw_rooftops()
	_draw_street()
	_draw_floors()
	_draw_window()
	_draw_lighting()
	_draw_furniture()
	_draw_walls()
	_draw_progression()

func _draw_rooftops() -> void:
	draw_rect(Rect2(-1200,-1200,3680,2600),Color("080610"))
	for x in range(-980,2380,198):
		for y in range(-820,1220,179):
			var area := Rect2(x,y,_rng.randf_range(115,178),_rng.randf_range(123,157))
			if BOUNDS.encloses(area): continue
			draw_rect(area,Color("111022") if _rng.randf()<0.6 else Color("0E0A1A"))
			draw_rect(area.grow(-5),Color("171328"),false,4)
			for i in 7:
				draw_rect(Rect2(area.position+Vector2(9+i*14,1),Vector2(10,5)),Color(MINT if i%2 else PINK,_rng.randf_range(0.025,0.12)))
			if _rng.randf()>0.59:
				var vent: Vector2 = area.get_center()
				draw_rect(Rect2(vent-Vector2(38,38),Vector2(76,76)),Color("1B172A"))
				draw_circle(vent,31,Color("080610"))
			else:
				for i in 6: draw_rect(Rect2(area.position+Vector2(21,25+i*12),Vector2(area.size.x-47,6)),Color("1A162C"))
	for i in 18:
		var from := Vector2(78*i-375,-240)
		draw_line(from,Vector2(1940,i*58-132),Color("151024"),3)

func _draw_street() -> void:
	# Lit landing, wet pavement, neon puddles and the compact coupe below the apartment.
	draw_rect(Rect2(0,582,1280,56),Color("292632"))
	draw_rect(Rect2(0,582,1280,3),Color("857281",0.55))
	draw_rect(Rect2(0,638,1280,82),Color("11121A"))
	draw_line(Vector2(0,642),Vector2(1280,642),Color("0B0B12"),3)
	for i in 9: draw_rect(Rect2(35+i*165,682,68,2),Color("C2A67C",0.22))
	for radius in [58.0,41.0,25.0,12.0]: _ellipse(Rect2(232-radius,590-radius*0.25,radius*2,radius*0.5),Color(0.88,0.13,0.54,0.025))
	for radius in [52.0,34.0,18.0]: _ellipse(Rect2(1085-radius,596-radius*0.25,radius*2,radius*0.5),Color(0.49,0.91,0.84,0.027))
	_fixture(Rect2(780,608,166,54),"VIP-ДИВАН",Color("262436"))
	_ellipse(Rect2(799,603,128,46),Color("453649")); draw_rect(Rect2(807,611,111,34),Color("343344"))
	draw_rect(Rect2(829,614,66,27),Color("18202B")); draw_rect(Rect2(834,616,27,18),Color("496170")); draw_rect(Rect2(864,616,27,18),Color("496170"))
	draw_rect(Rect2(784,626,9,8),PINK); draw_rect(Rect2(941,626,8,8),Color("FFCF78"))
	# Entry steps and amber porch lamp.
	draw_rect(Rect2(594,572,100,18),Color("39313C")); draw_rect(Rect2(602,576,84,10),Color("4C3D4A"))
	draw_rect(Rect2(618,552,52,16),Color("51404A")); _pool(Vector2(644,558),48,Color("FFD274",0.1))
	draw_circle(Vector2(644,557),5,Color("FFD274"))

func _draw_floors() -> void:
	draw_rect(Rect2(210,102,820,460),Color("302437"))
	# Plank variation and fine seams follow venue_art's warm dark parquet.
	for row in range(0,460,18):
		var y := 102+row
		var cursor := 210-(row%2)*37
		while cursor<1030:
			var width := 80+int((cursor+row*3)%77)
			var plank := Rect2(cursor,y,width-2,16).intersection(Rect2(210,102,820,460))
			if plank.has_area():
				var tone: Color = [Color("302437"),Color("382A3C"),Color("34283A"),Color("3B2C40")][int((cursor/17+row/18)%4)]
				draw_rect(plank,tone)
				draw_line(plank.position,Vector2(plank.end.x,plank.position.y),Color("130D1E62"),1.5)
			cursor += width
	# Bathroom's cold checker tile is distinct from the wood floor.
	draw_rect(Rect2(828,358,202,204),Color("263543"))
	for y in range(360,560,24):
		for x in range(830,1030,24):
			var tile := Rect2(x,y,22,22)
			var checker := (int((x-830)/24)+int((y-360)/24))%2==0
			draw_rect(tile,Color("425969") if checker else Color("263846"))
			draw_rect(tile,Color("110C204D"),false,1)
	# Rug is fully inside the lounge, with a stitched border and woven diamonds.
	draw_rect(Rect2(541,248,224,138),SHADOW)
	draw_rect(Rect2(536,242,224,138),Color("24182D")); draw_rect(Rect2(542,248,212,126),Color("59304E"))
	draw_rect(Rect2(548,254,200,114),Color("34213F")); draw_rect(Rect2(554,260,188,102),Color("422547"))
	for i in 12:
		var x := 564+i*15
		draw_line(Vector2(x,258),Vector2(x+5,263),Color("C15B89",0.52),1)
		draw_line(Vector2(x+5,263),Vector2(x,268),Color("C15B89",0.52),1)

func _draw_window() -> void:
	# Frame sits in the reserved top-wall gap; horizontal blinds cast diagonal neon spill.
	draw_rect(Rect2(540,82,210,20),Color("100B1A"))
	draw_rect(Rect2(546,85,198,14),Color("111B2B"))
	draw_rect(Rect2(546,84,198,2),Color("B45E89"))
	for i in 6: draw_line(Vector2(550,87+i*2),Vector2(740,87+i*2),Color("B18AA8",0.58),1)
	draw_line(Vector2(546,100),Vector2(744,100),PINK,2)
	for i in 9: _ellipse(Rect2(550+i*22,83,4,4),Color("FFD274",0.8))
	_draw_poly([Vector2(566,102),Vector2(583,102),Vector2(770,310),Vector2(700,310)],Color(0.88,0.13,0.54,0.10))
	_draw_poly([Vector2(610,102),Vector2(625,102),Vector2(812,350),Vector2(752,350)],Color(0.49,0.91,0.84,0.085))

func _draw_lighting() -> void:
	_pool(Vector2(310,200),120,Color("EE86AB",0.10))
	_pool(Vector2(670,170),105,Color("FFD274",0.08))
	_pool(Vector2(902,151),94,Color("7CE8D5",0.07))
	_pool(Vector2(902,398),84,Color("7CE8D5",0.055))
	_pool(Vector2(280,480),92,Color("E0218A",0.06))

func _draw_furniture() -> void:
	# Bedroom: poster, bedside lamp, plant, proper bed planes and folded blanket.
	_furniture(Rect2(224,112,46,34),Color("30213B"),Color("A14B7E"))
	draw_rect(Rect2(230,118,34,22),Color("6B2A62")); _ellipse(Rect2(238,119,20,17),Color("E0218A",0.38)); draw_rect(Rect2(239,131,18,3),Color("FFD274"))
	_furniture(Rect2(220,265,38,38),Color("30293A"),Color("9A6C83")); draw_rect(Rect2(226,271,26,25),Color("1C1724"))
	for i in 4: draw_line(Vector2(239,293),Vector2(229+i*6,277),Color("457864"),2)
	_furniture(Rect2(226,150,134,98),Color("573642"),Color("A66B63"))
	draw_rect(Rect2(234,158,118,82),Color("B89591")); draw_rect(Rect2(238,162,110,74),Color("D6B6AA"))
	_fixture(Rect2(240,164,50,24),"ЛАВКА",Color("D7C6C5")); _fixture(Rect2(295,163,49,26),"ЛАВКА",Color("C9B5BE"))
	draw_rect(Rect2(237,193,112,42),Color("552948")); draw_rect(Rect2(242,194,103,36),Color("9E3D70"))
	_draw_poly([Vector2(242,194),Vector2(290,194),Vector2(307,204),Vector2(294,214),Vector2(345,213),Vector2(345,230),Vector2(242,230)],Color("B5487B"))
	draw_line(Vector2(290,194),Vector2(305,205),Color("E77D9E",0.78),2)
	_fixture(Rect2(376,148,42,38),"ЛАВКА",Color("5B3D45")); _ellipse(Rect2(387,145,20,19),Color("FFD274",0.10)); draw_circle(Vector2(397,155),6,Color("FFD274"))
	# Living room desk through the shared fixture system, notebook, pages and warm lamp.
	_fixture(Rect2(548,118,196,66),"СТОЛ",Color("60423C"))
	draw_rect(Rect2(578,130,60,37),Color("EAD8C8")); draw_rect(Rect2(581,133,26,31),Color("FFF0D8")); draw_rect(Rect2(609,133,26,31),Color("F3E0CB"))
	for i in 5: draw_line(Vector2(584,139+i*4),Vector2(602,139+i*4),Color("8A6974"),1); draw_line(Vector2(612,139+i*4),Vector2(630,139+i*4),Color("8A6974"),1)
	_furniture(Rect2(688,128,35,27),Color("222436"),Color("667485")); draw_rect(Rect2(692,132,27,16),Color("34515D")); draw_circle(Vector2(715,138),2,MINT)
	_furniture(Rect2(624,192,44,32),Color("433647"),Color("806477")); draw_rect(Rect2(630,196,32,14),Color("644758")); draw_rect(Rect2(632,210,6,9),Color("211B29")); draw_rect(Rect2(660,210,6,9),Color("211B29"))
	_pool(Vector2(712,143),45,Color("FFD274",0.11)); _furniture(Rect2(706,119,25,25),Color("59443E"),Color("C28D65")); draw_circle(Vector2(718,125),5,Color("FFD274")); draw_line(Vector2(718,129),Vector2(718,137),Color("A66F52"),2)
	# Coffee table on the rug with cassette deck and scattered magazines.
	_furniture(Rect2(598,294,96,44),Color("61413A"),Color("B27A59")); _fixture(Rect2(613,301,67,30),"ПУЛЬТ",Color("2C2B3D"))
	draw_rect(Rect2(557,278,27,19),Color("C9B8AC")); draw_line(Vector2(560,282),Vector2(580,282),Color("806D7A"),1)
	# Wardrobe: open rail with mixed coats, hangers, shoes, mirror and bench.
	_fixture(Rect2(224,434,128,98),"ГАРДЕРОБ",Color("3A2D3C"))
	draw_rect(Rect2(356,438,5,92),Color("100B1A")); draw_line(Vector2(362,445),Vector2(443,445),Color("C8A998"),3)
	var coat_colors := [Color("D92775"),Color("5797AD"),Color("24232F"),Color("D9A22D"),Color("805C8F"),Color("3F6678")]
	for i in coat_colors.size():
		var x := 369+i*12
		draw_line(Vector2(x+4,444),Vector2(x+4,450),Color("D9C1AA"),1)
		draw_line(Vector2(x+4,450),Vector2(x,456),Color("D9C1AA"),1); draw_line(Vector2(x+4,450),Vector2(x+8,456),Color("D9C1AA"),1)
		_draw_poly([Vector2(x+1,456),Vector2(x+4,453),Vector2(x+7,456),Vector2(x+10,460),Vector2(x+9,484),Vector2(x+1,484)],coat_colors[i])
		draw_line(Vector2(x+4,457),Vector2(x+4,481),coat_colors[i].lightened(0.16),1)
	_fixture(Rect2(376,514,72,30),"ЛАВКА",Color("52404A"))
	_fixture(Rect2(226,540,70,16),"ЛАВКА",Color("4A3646"))
	# Kitchen bar, fridge, rotary phone, answer-machine LED and cord.
	_fixture(Rect2(842,114,112,38),"КОФЕ",Color("48515A"))
	_furniture(Rect2(966,114,48,56),Color("53606A"),Color("BDC2B8")); draw_rect(Rect2(972,120,36,43),Color("82909A")); draw_line(Vector2(972,141),Vector2(1008,141),Color("34414B"),1)
	for i in 3: draw_circle(Vector2(978+i*8,126),2,Color("FFD274" if i%2 else PINK))
	_furniture(Rect2(944,214,72,84),Color("51343E"),Color("A96769")); draw_rect(Rect2(950,220,60,72),Color("70434B"))
	_ellipse(Rect2(961,239,37,29),Color("281A27")); _ellipse(Rect2(967,243,25,21),Color("533342")); draw_circle(Vector2(979,253),10,Color("C08D7C")); draw_circle(Vector2(979,253),6,Color("322233"))
	for i in 8: draw_circle(Vector2(968+(i%4)*7,250+(i/4)*7),1.1,Color("E8D6C7"))
	_furniture(Rect2(974,218,14,30),Color("3B2B37"),Color("B6757E")); draw_line(Vector2(984,220),Vector2(990,216),Color("A9878A"),1); draw_circle(Vector2(1007,222),3,MINT)
	draw_line(Vector2(1009,231),Vector2(1022,234),Color("251B27"),2); draw_line(Vector2(1022,234),Vector2(1022,285),Color("251B27"),2); draw_line(Vector2(1022,285),Vector2(1014,290),Color("251B27"),2)
	# Bathroom fixtures have bevel, shadow and metallic highlights.
	_fixture(Rect2(876,370,56,38),"ЗЕРКАЛО",Color("414457")); draw_rect(Rect2(884,375,40,26),Color("778E9A")); draw_line(Vector2(887,378),Vector2(920,398),Color("C7DFD7",0.55),2)
	_furniture(Rect2(964,372,46,52),Color("ADBFC4"),Color("E9ECE4")); draw_rect(Rect2(970,378,34,13),Color("CFD9D5")); _ellipse(Rect2(970,390,34,28),Color("E4E9E1")); _ellipse(Rect2(977,395,20,17),Color("607983"))
	_furniture(Rect2(912,484,104,62),Color("A6B8BE"),Color("E3E9DF")); draw_rect(Rect2(918,490,92,50),Color("56717D")); draw_rect(Rect2(923,494,82,41),Color("8AA2A9")); draw_line(Vector2(926,500),Vector2(1002,500),Color("C5DADA"),2); draw_circle(Vector2(998,530),3,Color("D4E1DC"))
	_furniture(Rect2(876,432,56,32),Color("6B5361"),Color("B58B8E")); _ellipse(Rect2(882,434,43,21),Color("D5E0D9")); _ellipse(Rect2(891,440,24,11),Color("657F87")); draw_line(Vector2(903,426),Vector2(903,432),Color("D8DDCF"),2)
	# Foyer shelf, rug, shoes, exit threshold and neon edge.
	_fixture(Rect2(726,516,68,32),"ЛАВКА",Color("4D3740"))
	draw_rect(Rect2(602,506,84,50),Color("453044")); draw_rect(Rect2(608,512,72,38),Color("6E3D59"))
	for i in 6: draw_line(Vector2(612+i*11,514),Vector2(616+i*11,546),Color("D886A8",0.38),1)
	draw_rect(Rect2(600,558,88,24),Color("16111F")); draw_rect(Rect2(604,557,80,3),MINT); draw_rect(Rect2(600,582,88,2),PINK)
	draw_circle(Vector2(674,568),3,Color("FFD274"))

func _draw_walls() -> void:
	for r in EXTERIOR_COLLISIONS:
		if r in [Rect2(540,82,210,20),Rect2(600,562,88,20)]: continue
		_wall_shadow(r); _wall(r,WALL,WALL_TRIM,MINT)
	for r in PARTITION_COLLISIONS:
		_wall_shadow(r); _wall(r,Color("302238"),Color("A15D7E"),MINT)
	# Lower wall between living room and hall retains the wide central arch.
	draw_line(Vector2(560,452),Vector2(560,466),Color("D7A5AC",0.34),1)
	# Window frame and outer exit are visual doors/windows with solid movement boundaries.
	draw_rect(Rect2(540,82,210,5),Color("100B1A")); draw_rect(Rect2(540,97,210,5),Color("100B1A"))
	for rect in [Rect2(540,87,5,10),Rect2(745,87,5,10)]: draw_rect(rect,Color("100B1A"))
	# Exit door reads as a threshold while its opening remains blocked until interaction.
	draw_rect(Rect2(600,562,6,20),Color("0E0B18")); draw_rect(Rect2(682,562,6,20),Color("0E0B18"))
	draw_line(Vector2(606,563),Vector2(682,563),MINT,2); draw_line(Vector2(606,580),Vector2(682,580),PINK,2)
	draw_circle(Vector2(670,572),3,Color("FFD274"))

func _draw_progression() -> void:
	if destination>=3:
		for sheet in [Rect2(552,401,42,28),Rect2(603,407,45,25),Rect2(681,394,38,29)]:
			draw_rect(sheet,Color("16111F",0.48)); draw_rect(sheet.grow(-3),Color("D5C2B6"))
			for i in 3: draw_line(sheet.position+Vector2(5,8+i*5),sheet.position+Vector2(sheet.size.x-6,8+i*5),Color("896D7E"),1)
		_ellipse(Rect2(705,438,9,4),Color("D1C3B1"))
		# Mirror crack zigzags over the reflective pane.
		draw_line(Vector2(895,378),Vector2(901,389),Color("E9F1E9",0.9),2); draw_line(Vector2(901,389),Vector2(894,396),Color("E9F1E9",0.9),2)
	if destination>=5:
		draw_rect(Rect2(896,460,38,4),Color("E5DBD4")); draw_rect(Rect2(903,455,28,4),Color("D8C7C2"))
		_ellipse(Rect2(889,454,33,12),Color("781934",0.38))
		for i in 6:
			var tint := Color("E0218A",0.17) if i%2==0 else Color("4A86D4",0.19)
			draw_rect(Rect2(550+i*31,88,25,3),tint)

func _draw_effects() -> void:
	_effects.draw_circle(Vector2(1007,222),3,PINK if _phone_tick%2==0 else MINT)
	if interaction_zone=="": return
	var target: Vector2 = {"closet":Vector2(288,483),"phone":Vector2(980,255),"journal":Vector2(646,150),"play":Vector2(644,548)}.get(interaction_zone,Vector2.ZERO)
	var pulse := 1.0+sin(room_time*4.5)*1.5
	_effects.draw_arc(target,20+pulse,0,TAU,32,Color(MINT,0.42),1.5)
	_effects.draw_arc(target,25+pulse,0,TAU,32,Color(PINK,0.25),1)

func _draw_rin() -> void:
	var palette: Array = RunData.LOOKS[hero_look]
	draw_set_transform(hero_position,hero_facing.angle())
	Ink.person(self,"hero",Color(palette[1]),Color(palette[2]),"fists",_step,hero_motion.length(),0,0,0,0)
	draw_set_transform(Vector2.ZERO)

func _fixture(rect: Rect2,label: String,color: Color) -> void:
	var data := {"rect":rect,"label":label,"color":color}
	Fixtures.paint(self,data,_rng,PINK,MINT)

func _furniture(rect: Rect2,base: Color,highlight: Color) -> void:
	draw_rect(Rect2(rect.position+Vector2(5,8),rect.size),Color("0D08175B"))
	draw_rect(rect.grow(1),Color("100B1A")); draw_rect(rect,base)
	draw_rect(Rect2(rect.position,Vector2(rect.size.x,1)),highlight)
	draw_rect(Rect2(rect.position,Vector2(1,rect.size.y)),highlight.darkened(0.08))
	draw_rect(Rect2(Vector2(rect.position.x,rect.end.y-1),Vector2(rect.size.x,1)),Color("17111F",0.82))
	draw_rect(Rect2(Vector2(rect.end.x-1,rect.position.y),Vector2(1,rect.size.y)),Color("17111F",0.68))

func _wall_shadow(r: Rect2) -> void:
	draw_rect(Rect2(r.position+Vector2(5,8),r.size),Color("0D08175B"))
	draw_rect(r.grow(6),Color("0D08173F")); draw_rect(r.grow(3),Color("06040C90"))

func _wall(r: Rect2,body: Color,trim: Color,edge: Color) -> void:
	draw_rect(r,Color("0E0B18")); draw_rect(r.grow(-2),Color("38263C")); draw_rect(r.grow(-4),body); draw_rect(r.grow(-7),Color("161222"))
	var horizontal := r.size.x>r.size.y
	var span := maxf(r.size.x,r.size.y); var across := minf(r.size.x,r.size.y)
	var along := Vector2.RIGHT if horizontal else Vector2.DOWN; var normal := along.orthogonal(); var mid := r.get_center()
	for side in [-1,1]:
		var at: Vector2 = mid+normal*side*(across*0.5-2)
		draw_line(at-along*(span*0.5-2),at+along*(span*0.5-2),Color(trim,0.54),2.4)
	for offset in range(0,int(span),76):
		var at := mid+along*(offset-span*0.5+3); draw_line(at-normal*8,at+normal*8,Color("403245"),3)
	if span>65:
		var at := mid+along*minf(span*0.36,74); draw_line(at-along*24,at+along*24,edge.darkened(0.5),8); draw_line(at-along*20,at+along*20,edge,2.5)
		_pool(at,72,Color(edge,0.12))

func _pool(at: Vector2,radius: float,light: Color) -> void:
	for i in range(1,11): draw_circle(at,radius*(0.036+i*0.096),Color(light,light.a*0.115))

func _ellipse(rect: Rect2,color: Color) -> void:
	var points := PackedVector2Array()
	for i in 20:
		var angle := TAU*float(i)/20.0
		points.append(rect.get_center()+Vector2(cos(angle)*rect.size.x*0.5,sin(angle)*rect.size.y*0.5))
	draw_colored_polygon(points,color)

func _draw_poly(points: PackedVector2Array,color: Color) -> void:
	draw_colored_polygon(points,color)
