extends Node2D

const MINT := Color("7CE8D5")
const HOT := Color("E0218A")
const OUTLINE := Color("100B1A")
const SHADOW := Color(0.02,0.01,0.05,0.55)
const Ink := preload("res://scripts/entities/character_ink.gd")
const RunData := preload("res://scripts/pink_step/run.gd")
const EXTERIOR_COLLISIONS := [
	Rect2(80,45,142,14),Rect2(344,45,216,14),Rect2(80,45,14,270),Rect2(546,45,14,270),
	Rect2(80,301,212,14),Rect2(348,301,212,14)
]
const PARTITION_COLLISIONS := [
	Rect2(210,59,14,26),Rect2(210,163,14,13),Rect2(94,187,124,14),Rect2(288,187,117,14),
	Rect2(205,257,72,14),Rect2(346,257,59,14),
	Rect2(405,59,14,44),Rect2(405,161,14,54),Rect2(405,283,14,17),Rect2(415,190,130,14)
]
const FURNITURE_COLLISIONS := [
	Rect2(113,98,91,67),Rect2(253,76,125,62),Rect2(282,145,35,27),Rect2(103,211,85,62),
	Rect2(426,61,80,25),Rect2(510,61,31,54),Rect2(441,119,95,34),Rect2(452,91,22,17),
	Rect2(470,204,68,38),Rect2(470,250,34,36),Rect2(512,250,30,31),Rect2(421,204,17,29),
	Rect2(350,267,39,22)
]

var destination := 1
var hero_position := Vector2(310,174)
var hero_facing := Vector2.DOWN
var hero_motion := Vector2.ZERO
var hero_look := "daily"
var interaction_zone := ""
var room_time := 0.0

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	_draw_exterior()
	draw_set_transform(Vector2(80,45),0,Vector2(1.75,1.75))
	_draw_floor()
	_draw_neon_window()
	_draw_bedroom()
	_draw_living_room()
	_draw_kitchen()
	_draw_closet()
	_draw_bathroom()
	_draw_entry()
	_draw_walls()
	_draw_progression()
	_draw_interaction_marker()
	_draw_rin()
	draw_set_transform(Vector2.ZERO)

func _draw_exterior() -> void:
	# Night street and lit pavement around the flat replace empty black margins.
	draw_rect(Rect2(-160,-100,1600,920),Color("11121B"))
	draw_rect(Rect2(-160,0,1600,86),Color("171622"))
	for i in 12:
		var x := 28+i*112
		var h := 22+(i*29)%44
		draw_rect(Rect2(x,82-h,58,h),Color("1C1A29"))
		for w in range(0,4):
			if (i+w)%3==0: draw_rect(Rect2(x+8+w*12,78-h,4,5),Color("7CE8D5",0.22))
	# Wet sidewalk, curb and road lane markings.
	draw_rect(Rect2(-160,604,1600,44),Color("292632")); draw_rect(Rect2(-160,604,1600,2),Color("857281",0.55))
	draw_rect(Rect2(-160,648,1600,72),Color("11121A"))
	draw_line(Vector2(-160,651),Vector2(1440,651),Color("0B0B12"),3)
	for i in 7: draw_rect(Rect2(85+i*205,690,68,2),Color("C2A67C",0.22))
	# Puddles catch soft pink and cyan signage; feathering uses quiet concentric pools.
	for r in [38.0,28.0,18.0,9.0]: _ellipse(Rect2(164-r,610-r*0.25,r*2,r*0.5),Color(0.88,0.13,0.54,0.025))
	for r in [36.0,24.0,13.0]: _ellipse(Rect2(1080-r,622-r*0.25,r*2,r*0.5),Color(0.49,0.91,0.84,0.027))
	# Parked compact coupe by the entrance, drawn from roof and bumper planes.
	_furniture(Rect2(838,616,164,50),Color("262436"),Color("747081"))
	_ellipse(Rect2(858,610,122,46),Color("453649")); draw_rect(Rect2(866,618,108,33),Color("343344"))
	draw_rect(Rect2(885,620,64,26),Color("18202B")); draw_rect(Rect2(890,622,26,17),Color("496170")); draw_rect(Rect2(919,622,26,17),Color("496170"))
	draw_rect(Rect2(842,629,8,7),Color("E0218A")); draw_rect(Rect2(992,629,8,7),Color("FFCF78"))
	# Building entry steps, drain lines and a small wall light at the stoop.
	draw_rect(Rect2(598,585,84,20),Color("39313C")); draw_rect(Rect2(606,589,68,12),Color("4C3D4A"))
	draw_rect(Rect2(614,570,52,15),Color("51404A")); draw_circle(Vector2(640,577),4,Color("FFD274"))
	draw_line(Vector2(111,617),Vector2(241,617),Color("B7A1B4",0.22),1)

func _draw_floor() -> void:
	# Apartment footprint 480x270, centered with generous HUD clearance.
	draw_rect(Rect2(80,45,480,270),Color("171622"))
	draw_rect(Rect2(94,59,452,242),Color("342735"))
	# Dark parquet boards with varied lengths and quiet grain, no bright grid.
	var rows := [62,75,88,101,114,127,140,153,166,179,192,205,218,231,244,257,270,283]
	for i in rows.size():
		var y: int = rows[i]
		var offset := (i%2)*18
		for j in range(9):
			var x := 96+offset+j*52
			if x>544: continue
			var width := mini(50,545-x)
			var tone: Color = [Color("382A38"),Color("3B2C39"),Color("342634"),Color("3E2C39")][(i+j*3)%4]
			draw_rect(Rect2(x,y,width,11),tone)
			draw_line(Vector2(x+3,y+2),Vector2(x+width-4,y+2),Color(0.78,0.52,0.50,0.045))
	# Area rug with stitched border and small woven diamonds.
	draw_rect(Rect2(225,144,177,49),SHADOW)
	draw_rect(Rect2(222,140,177,49),Color("24182D")); draw_rect(Rect2(226,144,169,41),Color("59304E"))
	draw_rect(Rect2(230,148,161,33),Color("34213F")); draw_rect(Rect2(234,152,153,25),Color("422547"))
	for i in range(10):
		var x := 238+i*15
		draw_line(Vector2(x,148),Vector2(x+4,152),Color("C15B89",0.52),1)
		draw_line(Vector2(x+4,152),Vector2(x,156),Color("C15B89",0.52),1)
	# Bath is a distinct cold checker tile floor.
	draw_rect(Rect2(420,200,126,91),Color("263543"))
	for y in range(202,290,11):
		for x in range(422,544,11):
			var checker := (int((x-422)/11)+int((y-202)/11))%2==0
			draw_rect(Rect2(x,y,10,10),Color("425969") if checker else Color("263846"))
	# Soft diagonal colored spill from the blinds; intentionally low contrast.
	_draw_poly([Vector2(236,58),Vector2(247,58),Vector2(354,188),Vector2(326,188)],Color(0.88,0.13,0.54,0.11))
	_draw_poly([Vector2(259,58),Vector2(270,58),Vector2(392,188),Vector2(362,188)],Color(0.49,0.91,0.84,0.09))

func _draw_neon_window() -> void:
	# Window set into the upper wall, with horizontal blinds rather than bars.
	_furniture(Rect2(222,43,122,22),Color("252238"),Color("8E557E"))
	draw_rect(Rect2(227,48,112,11),Color("111B2B"))
	for i in 5:
		draw_line(Vector2(230,49+i*2),Vector2(336,49+i*2),Color("B18AA8",0.56),1)
	draw_rect(Rect2(227,59,112,1),HOT)

func _draw_bedroom() -> void:
	# Poster frame.
	_furniture(Rect2(105,65,28,30),Color("30213B"),Color("A14B7E"))
	draw_rect(Rect2(109,69,20,22),Color("6B2A62")); draw_circle(Vector2(119,78),6,Color("E0218A",0.42)); draw_rect(Rect2(112,83,14,2),Color("FFD274"))
	# Bed frame and headboard.
	_furniture(Rect2(113,98,91,67),Color("573642"),Color("A66B63"))
	draw_rect(Rect2(118,102,81,58),Color("B89591")); draw_rect(Rect2(121,105,75,51),Color("D6B6AA"))
	# Two offset pillows, individually shaded.
	_furniture(Rect2(122,107,33,18),Color("D7C6C5"),Color("FFF0E5"))
	_furniture(Rect2(159,104,31,20),Color("C9B5BE"),Color("F6E2E4"))
	# Crumpled blanket with folded corner and crease highlights.
	draw_rect(Rect2(121,126,75,29),Color("552948")); draw_rect(Rect2(124,127,69,25),Color("9E3D70"))
	draw_line(Vector2(126,131),Vector2(164,132),Color("E2769E",0.62),1)
	_draw_poly([Vector2(168,127),Vector2(193,127),Vector2(193,145),Vector2(179,138)],Color("C65B88"))
	draw_line(Vector2(177,134),Vector2(190,141),Color("F49CB3",0.7),1)
	# Bedside table with warm lamp halo.
	_furniture(Rect2(206,103,23,24),Color("6A483F"),Color("C08A68"))
	for r in [16.0,12.0,8.0]: draw_circle(Vector2(217,107),r,Color(1.0,0.65,0.28,0.035))
	draw_circle(Vector2(217,107),5,Color("FFE1A2")); draw_circle(Vector2(217,107),2,Color("FFF5D8"))
	# Slippers and small loose tape near the bed.
	_furniture(Rect2(129,169,19,7),Color("36283E"),Color("80506B")); draw_line(Vector2(136,170),Vector2(141,173),Color("D87A9B"),1)
	draw_rect(Rect2(164,173,10,6),Color("16111F")); draw_rect(Rect2(166,174,3,2),HOT)
	# Plant tucked into the bedroom corner.
	_furniture(Rect2(100,158,17,18),Color("5D3944"),Color("A76B5B"))
	for leaf in [Vector2(106,159),Vector2(111,157),Vector2(114,161),Vector2(105,155)]: draw_line(Vector2(108,164),leaf,Color("648A69"),2)

func _draw_living_room() -> void:
	# Writing desk with a shaped chair, notebook, photographs and cassette deck.
	_furniture(Rect2(253,76,125,62),Color("5F3C35"),Color("A9785B"))
	draw_rect(Rect2(258,80,115,53),Color("865743")); draw_line(Vector2(262,82),Vector2(368,82),Color("C68D67",0.62),1)
	# desk legs add a little depth under the tabletop
	draw_rect(Rect2(260,132,5,13),Color("392630")); draw_rect(Rect2(365,132,5,13),Color("392630"))
	# Open notebook spread with ruled lines.
	draw_rect(Rect2(270,87,42,27),Color("EAD8C8")); draw_rect(Rect2(271,88,19,25),Color("FFF0D8")); draw_rect(Rect2(291,88,19,25),Color("F3E0CB"))
	draw_line(Vector2(290,89),Vector2(290,112),Color("9D6C72"),1)
	for i in 5: draw_line(Vector2(274,92+i*3),Vector2(287,92+i*3),Color("77728A",0.64),1)
	for i in 4: draw_line(Vector2(294,93+i*4),Vector2(307,93+i*4),Color("77728A",0.55),1)
	# Photos and loose case papers.
	draw_rect(Rect2(315,88,17,14),Color("E8D7C7")); draw_rect(Rect2(317,90,13,9),Color("6F6577")); draw_line(Vector2(318,97),Vector2(328,92),Color("DA7292"),1)
	draw_rect(Rect2(335,108,19,12),Color("D8C6BA")); draw_rect(Rect2(337,110,15,8),Color("594258"))
	# Cassette player, tape, mug and desk lamp.
	_furniture(Rect2(340,84,29,18),Color("343247"),Color("657081"))
	draw_rect(Rect2(344,88,8,8),Color("201B2D")); draw_circle(Vector2(348,92),2,Color("B84572")); draw_circle(Vector2(356,92),2,Color("B84572")); draw_rect(Rect2(362,89,4,2),MINT)
	draw_circle(Vector2(323,119),5,Color("D8B9A5")); draw_circle(Vector2(323,118),3,Color("45354A")); draw_line(Vector2(319,115),Vector2(327,115),Color("FFE0BD"),1)
	# Lamp and its mellow pool.
	for r in [18.0,13.0,8.0]: draw_circle(Vector2(368,119),r,Color(1.0,0.7,0.37,0.035))
	draw_circle(Vector2(368,119),5,Color("FFD08B")); draw_line(Vector2(368,119),Vector2(368,126),Color("E5C69C"),2)
	# Outlet, cable, and chair in front of desk.
	draw_rect(Rect2(387,124,5,10),Color("C6B4BF")); draw_circle(Vector2(389,127),0.7,MINT); draw_circle(Vector2(389,131),0.7,MINT)
	draw_line(Vector2(369,131),Vector2(385,131),Color("17111F"),1); draw_line(Vector2(385,131),Vector2(390,138),Color("17111F"),1)
	_furniture(Rect2(292,148,35,25),Color("393044"),Color("786080"))
	draw_rect(Rect2(297,152,25,12),Color("76516F")); draw_rect(Rect2(300,165,19,5),Color("B38378"))
	# A couple of magazines beside the rug.
	draw_rect(Rect2(370,174,22,10),Color("17111F")); draw_rect(Rect2(367,170,22,10),Color("B74F79")); draw_line(Vector2(371,172),Vector2(384,172),Color("F0B7B6"),1)

func _draw_kitchen() -> void:
	# Counter run and mini-bar.
	_furniture(Rect2(423,67,81,21),Color("48515A"),Color("A6AAA5"))
	draw_rect(Rect2(429,72,48,10),Color("65727B")); draw_rect(Rect2(434,74,20,5),Color("17202A")); draw_circle(Vector2(463,77),2,Color("7CE8D5"))
	_furniture(Rect2(510,61,31,54),Color("53606A"),Color("BDC2B8"))
	draw_rect(Rect2(515,67,21,39),Color("82909A")); draw_line(Vector2(515,83),Vector2(536,83),Color("34414B"),1)
	# Fridge keepsakes and magnets.
	draw_rect(Rect2(518,70,6,5),HOT); draw_rect(Rect2(527,72,5,5),Color("FFD274")); draw_rect(Rect2(520,90,11,7),Color("E9D7CA")); draw_line(Vector2(522,92),Vector2(529,95),Color("73556F"),1)
	# Stool tucked under the counter.
	_furniture(Rect2(452,91,22,17),Color("72513F"),Color("C19363")); draw_rect(Rect2(456,104,3,10),Color("382A31")); draw_rect(Rect2(468,104,3,10),Color("382A31"))
	# Telephone cabinet and retro phone, no giant digits.
	_furniture(Rect2(441,119,95,34),Color("51343E"),Color("A96769"))
	draw_rect(Rect2(446,124,85,24),Color("70434B"))
	# phone base, rotary dial, handset and curled cord
	_ellipse(Rect2(462,128,37,17),Color("281A27")); _ellipse(Rect2(468,131,24,11),Color("533342")); draw_circle(Vector2(480,136),5,Color("C08D7C")); draw_circle(Vector2(480,136),2,Color("322233"))
	draw_line(Vector2(464,129),Vector2(461,125),Color("241923"),3); draw_line(Vector2(496,129),Vector2(499,125),Color("241923"),3); draw_line(Vector2(461,125),Vector2(499,125),Color("D4B6A1"),3)
	for i in 6: draw_line(Vector2(500+i*2,131+(i%2)*2),Vector2(500+i*2,133+((i+1)%2)*2),Color("D6B4A9"),1)
	# Answering machine, memo pad and breathing LED.
	draw_rect(Rect2(508,130,17,12),Color("25202E")); draw_rect(Rect2(511,132,9,4),Color("66717B"))
	var led := HOT if int(room_time*2.7)%2==0 else MINT
	draw_circle(Vector2(523,138),2.1,led); draw_circle(Vector2(523,138),4.4,Color(0.88,0.13,0.54,0.12))
	draw_rect(Rect2(446,107,22,10),Color("E9D7C8")); draw_line(Vector2(449,110),Vector2(464,110),Color("8A6974"),1); draw_line(Vector2(449,113),Vector2(461,113),Color("8A6974"),1)

func _draw_closet() -> void:
	# Open wardrobe niche with different silhouettes and hues.
	_furniture(Rect2(103,211,85,62),Color("33263A"),Color("886075"))
	draw_rect(Rect2(108,216,75,49),Color("211A2B")); draw_line(Vector2(111,222),Vector2(180,222),Color("C8A998"),2)
	var coats := [[Color("DF4D83"),12,27],[Color("5CB7C5"),11,32],[Color("262330"),13,24],[Color("E6A62E"),12,31],[Color("A755A0"),10,25],[Color("647B9D"),12,28]]
	for i in coats.size():
		var coat: Array = coats[i]
		var x := 113+i*11
		# hanger
		draw_line(Vector2(x+5,218),Vector2(x+5,221),Color("D8C6B6"),1); draw_line(Vector2(x+2,222),Vector2(x+5,219),Color("D8C6B6"),1); draw_line(Vector2(x+5,219),Vector2(x+8,222),Color("D8C6B6"),1)
		var coat_w: int = coat[1]; var coat_h: int = coat[2]
		draw_rect(Rect2(x,223,coat_w,coat_h),coat[0]); draw_rect(Rect2(x+coat_w/2,224,1,coat_h-3),Color("100B1A",0.7)); draw_rect(Rect2(x+1,224,2,coat_h-3),Color(1,1,1,0.12))
	# Low shoe rack and two separate shoes.
	_furniture(Rect2(108,276,75,13),Color("52404A"),Color("9C776D"))
	draw_rect(Rect2(113,279,20,5),Color("C04068")); draw_rect(Rect2(139,279,17,5),Color("667C9A")); draw_rect(Rect2(161,279,16,5),Color("25222E"))
	draw_rect(Rect2(124,291,39,9),Color("4A3646")); draw_line(Vector2(128,292),Vector2(136,292),Color("C58F9B"),1)

func _draw_bathroom() -> void:
	# Long tub at the north wall leaves an open central lane through the room.
	_furniture(Rect2(470,204,68,38),Color("A6B8BE"),Color("E3E9DF"))
	draw_rect(Rect2(475,209,58,28),Color("56717D")); draw_rect(Rect2(479,212,50,21),Color("8AA2A9")); draw_line(Vector2(481,216),Vector2(527,216),Color("C5DADA"),1)
	draw_circle(Vector2(524,230),2,Color("D4E1DC")); draw_line(Vector2(524,230),Vector2(526,230),Color("2E4550"),1)
	# Toilet below the bath and sink to its right; the full west side stays walkable.
	_furniture(Rect2(470,250,34,36),Color("ADBFC4"),Color("E9ECE4")); draw_rect(Rect2(475,254,24,9),Color("CFD9D5")); _ellipse(Rect2(474,262,26,20),Color("E4E9E1")); _ellipse(Rect2(479,266,16,11),Color("607983"))
	_furniture(Rect2(512,250,30,31),Color("6B5361"),Color("B58B8E")); _ellipse(Rect2(516,251,22,16),Color("D5E0D9")); _ellipse(Rect2(522,255,10,7),Color("657F87"))
	draw_line(Vector2(527,245),Vector2(527,250),Color("D8DDCF"),2); draw_line(Vector2(527,245),Vector2(531,245),Color("D8DDCF"),2)
	_furniture(Rect2(421,204,17,29),Color("414457"),Color("92C1C1")); draw_rect(Rect2(424,208,11,20),Color("778E9A")); draw_line(Vector2(425,210),Vector2(433,225),Color("C7DFD7",0.55),1)

func _draw_entry() -> void:
	# Hall runner, shoe rack, slippers and closed entry door.
	draw_rect(Rect2(278,265,68,31),Color("453044")); draw_rect(Rect2(282,269,60,23),Color("6E3D59"))
	for i in 5: draw_line(Vector2(286+i*11,271),Vector2(290+i*11,290),Color("D886A8",0.38),1)
	_furniture(Rect2(350,267,39,22),Color("4D3740"),Color("947064")); draw_rect(Rect2(354,271,31,5),Color("B58B66")); draw_rect(Rect2(358,278,10,5),Color("25202A")); draw_rect(Rect2(372,278,10,5),Color("25202A"))
	draw_rect(Rect2(292,300,56,11),Color("16111F")); draw_rect(Rect2(296,298,48,3),MINT); draw_rect(Rect2(292,311,56,2),HOT)
	# Door knob and a soft exit glint.
	draw_circle(Vector2(340,305),2.2,Color("FFD274")); draw_line(Vector2(299,314),Vector2(341,314),Color("7CE8D5",0.4),1)

func _draw_walls() -> void:
	# Combat-level wall body, one-pixel bevels, drop shadow and restrained neon trim.
	for rect in EXTERIOR_COLLISIONS:
		_draw_wall_shadow(rect)
		_wall(rect,Color("302337"),Color("B45E89"))
	for rect in PARTITION_COLLISIONS:
		_draw_wall_shadow(rect)
		_wall(rect,Color("4A344A"),Color("9F5C7C"))
	# Low wall dividing the closet from the living room retains its wide doorway.
	# Door leaves are drawn open into clear floor; the clear widths match collision gaps.
	_draw_door(Vector2(182,95),Vector2(28,8),Color("805565"),true)
	_draw_door(Vector2(218,157),Vector2(8,30),Color("805565"),false)
	_draw_door(Vector2(405,103),Vector2(30,8),Color("5D586C"),true)
	_draw_door(Vector2(375,215),Vector2(30,8),Color("5D586C"),true)
	draw_line(Vector2(95,59),Vector2(545,59),Color("D7A5AC",0.34),1)

func _draw_progression() -> void:
	var late := destination>=3
	var final := destination>=5
	if late:
		# scattered dossier sheets and a spent casing on the carpeted work area
		for sheet in [Rect2(267,168,16,10),Rect2(288,171,18,9),Rect2(335,160,14,11)]:
			draw_rect(sheet,Color("16111F",0.45)); draw_rect(sheet.grow(-1),Color("D5C2B6")); draw_line(sheet.position+Vector2(3,3),sheet.position+Vector2(sheet.size.x-3,3),Color("896D7E"),1)
		_ellipse(Rect2(393,179,5,2),Color("D1C3B1"))
		# mirror crack
		draw_line(Vector2(530,210),Vector2(527,216),Color("E9F1E9",0.85),1); draw_line(Vector2(527,216),Vector2(531,220),Color("E9F1E9",0.8),1)
	if final:
		# chair dragged off its place; bandage and blood at the washbasin
		draw_line(Vector2(323,154),Vector2(344,167),Color("B58A83"),5); draw_line(Vector2(326,168),Vector2(342,151),Color("8D646C"),4)
		draw_rect(Rect2(516,284,17,3),Color("E5DBD4")); draw_rect(Rect2(521,281,13,3),Color("D8C7C2"))
		_ellipse(Rect2(514,284,15,5),Color("781934"))
		# alternating blue/red siren reflections rake across the venetian slats
		for i in 4:
			var tint := Color("E0218A",0.16) if i%2==0 else Color("4A86D4",0.17)
			draw_rect(Rect2(227+i*27,49,20,2),tint)

func _draw_interaction_marker() -> void:
	if interaction_zone=="": return
	var target: Vector2 = {"closet":Vector2(145,239),"phone":Vector2(485,137),"journal":Vector2(312,103),"play":Vector2(320,304)}.get(interaction_zone,Vector2.ZERO)
	var pulse := 1.0+sin(room_time*4.5)*0.8
	draw_arc(target,13+pulse,0,TAU,32,Color(MINT,0.42),1)
	draw_arc(target,16+pulse,0,TAU,32,Color(HOT,0.28),1)

func _draw_rin() -> void:
	var palette: Array = RunData.LOOKS[hero_look]
	# Keep the battle sprite at its native logical size; only its position follows the room's layout scale.
	draw_set_transform(Vector2(80,45)+hero_position*1.75,hero_facing.angle(),Vector2.ONE)
	Ink.person(self,"hero",Color(palette[1]),Color(palette[2]),"fists",room_time*14.0,hero_motion.length(),0,0,0,0)
	draw_set_transform(Vector2(80,45),0,Vector2(1.75,1.75))

func _furniture(rect: Rect2, base: Color, highlight: Color) -> void:
	# Standard prop recipe: offset soft shadow, 1px ink outline, top bevel and lower edge shade.
	draw_rect(Rect2(rect.position+Vector2(3,4),rect.size),SHADOW)
	draw_rect(rect.grow(1),OUTLINE)
	draw_rect(rect,base)
	draw_rect(Rect2(rect.position,Vector2(rect.size.x,1)),highlight)
	draw_rect(Rect2(rect.position,Vector2(1,rect.size.y)),highlight.darkened(0.08))
	draw_rect(Rect2(Vector2(rect.position.x,rect.end.y-1),Vector2(rect.size.x,1)),Color("17111F",0.82))
	draw_rect(Rect2(Vector2(rect.end.x-1,rect.position.y),Vector2(1,rect.size.y)),Color("17111F",0.68))

func _ellipse(rect: Rect2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 16:
		var angle := TAU*float(i)/16.0
		points.append(rect.get_center()+Vector2(cos(angle)*rect.size.x*0.5,sin(angle)*rect.size.y*0.5))
	draw_colored_polygon(points,color)

func _draw_wall_shadow(rect: Rect2) -> void:
	draw_rect(Rect2(rect.position+Vector2(5,8),rect.size),Color("0A0610",0.58))

func _wall(rect: Rect2, body: Color, neon: Color) -> void:
	draw_rect(rect,Color("100B1A")); draw_rect(rect.grow(-1),body)
	draw_rect(Rect2(rect.position+Vector2(1,1),Vector2(maxf(0,rect.size.x-2),1)),neon)
	draw_rect(Rect2(rect.position+Vector2(1,rect.size.y-2),Vector2(maxf(0,rect.size.x-2),1)),Color("17111F"))

func _draw_door(origin: Vector2, size: Vector2, color: Color, horizontal: bool) -> void:
	var leaf := Rect2(origin,size)
	draw_rect(Rect2(leaf.position+Vector2(3,4),leaf.size),SHADOW); draw_rect(leaf.grow(1),OUTLINE); draw_rect(leaf,color)
	var hinge := leaf.position+Vector2(1,1)
	draw_line(hinge,hinge+(Vector2(size.x-2,0) if horizontal else Vector2(0,size.y-2)),Color("C99B85"),1)
	draw_circle(leaf.position+size*0.68,1.3,Color("FFD274"))

func _draw_poly(points: PackedVector2Array, color: Color) -> void:
	draw_colored_polygon(points,color)
