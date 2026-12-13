extends Node2D

const PIXEL := preload("res://assets/pink_step/pixelifysans.ttf")
const MINT := Color("7CE8D5")
const HOT := Color("E0218A")

var destination := 1
var hero_position := Vector2(310,184)
var hero_facing := Vector2.DOWN
var interaction_zone := ""
var room_time := 0.0

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(0,0,640,360),Color("080914"))
	draw_rect(Rect2(40,20,560,320),Color("261D31"))
	draw_rect(Rect2(40,20,560,5),MINT); draw_rect(Rect2(40,20,5,320),HOT); draw_rect(Rect2(595,20,5,320),MINT)
	draw_rect(Rect2(40,335,220,5),Color("493553")); draw_rect(Rect2(354,335,241,5),Color("493553"))
	for x in range(48,592,24): draw_line(Vector2(x,29),Vector2(x,329),Color(0.89,0.54,0.61,0.10))
	for y in range(36,333,24):
		for x in range(50+(int(y/24)%2)*12,592,48): draw_line(Vector2(x,y),Vector2(x+20,y),Color(0.89,0.54,0.61,0.08))
	var late := destination>=3
	var final := destination>=6
	# Neon-lit window and rain.
	draw_rect(Rect2(209,24,202,34),Color("11152A")); draw_rect(Rect2(209,24,202,3),MINT); draw_rect(Rect2(209,55,202,3),HOT)
	for i in 17:
		draw_line(Vector2(214+i*11,30),Vector2(214+i*11,52),Color(0.49,0.91,0.84,0.65 if final else 0.34))
		if i%4==0: draw_rect(Rect2(217+i*11,33,6,9),Color("30254A"))
	if final:
		for i in 6: draw_rect(Rect2(212+i*34,29,13,26),Color(0.88,0.13,0.54,0.28))
	# Bed.
	draw_rect(Rect2(54,63,137,102),Color("100D20")); draw_rect(Rect2(59,68,127,92),Color("4A344D")); draw_rect(Rect2(64,72,48,22),Color("E5CDD0")); draw_rect(Rect2(64,99,117,57),Color("9A416C")); draw_rect(Rect2(64,99,57,57),Color("49304C"))
	# Wardrobe, hangers, coat and fox mask.
	draw_rect(Rect2(54,213,94,83),Color("100D20")); draw_rect(Rect2(59,218,84,73),Color("32253D")); draw_rect(Rect2(68,225,65,4),Color("D99D31"))
	for i in 3:
		draw_line(Vector2(76+i*19,229),Vector2(76+i*19,237),Color("BAA9C8")); draw_line(Vector2(72+i*19,237),Vector2(82+i*19,237),Color("FFD274"))
	draw_rect(Rect2(82,241,38,39),Color("D99D31")); draw_rect(Rect2(89,244,24,28),Color("F0B33E")); _label("МАСКА",104,288,9,MINT,true)
	# Notebook desk and lamp.
	draw_rect(Rect2(265,67,133,66),Color("100D20")); draw_rect(Rect2(270,72,123,56),Color("705443")); draw_rect(Rect2(279,81,48,35),Color("E5CDD0")); draw_rect(Rect2(302,83,2,30),Color("9A416C")); draw_rect(Rect2(337,79,42,30),Color("263348")); draw_rect(Rect2(342,84,32,2),MINT)
	draw_circle(Vector2(383,79),5,Color("FFD274")); draw_circle(Vector2(383,79),2,Color("FFF4EE"))
	if late:
		for i in 5: draw_rect(Rect2(277+(i*19)%95,119-(i%3)*7,18,7),Color("D7B5AE"))
		draw_rect(Rect2(364,119,6,3),Color("C9BFC7"))
	# Phone and answering machine.
	draw_rect(Rect2(440,78,104,75),Color("100D20")); draw_rect(Rect2(445,83,94,65),Color("765255")); draw_rect(Rect2(456,95,52,36),Color("33283C")); _label("04",482,119,11,MINT,true)
	draw_rect(Rect2(514,94,16,24),Color("35263C")); draw_circle(Vector2(522,100),3,Color("E0218A") if interaction_zone=="phone" or sin(room_time*5)>0 else Color("493553"))
	# Bathroom mirror and sink.
	draw_rect(Rect2(450,197,94,68),Color("48515C")); draw_rect(Rect2(459,202,47,37),Color("15202C")); draw_rect(Rect2(459,202,47,3),MINT); draw_circle(Vector2(483,221),7,Color("394958")); draw_rect(Rect2(514,207,23,34),Color("B8A7B2")); draw_rect(Rect2(518,211,15,20),Color("697C87"))
	if late:
		for i in 5: draw_line(Vector2(461+i*7,203+(i*13)%31),Vector2(461+i*7,212+(i*13)%31),Color("F4A6C1"),2)
	if final:
		draw_rect(Rect2(512,242,28,3),Color("7B153A")); draw_rect(Rect2(523,246,14,3),Color("7B153A")); draw_rect(Rect2(513,252,11,3),Color("7B153A"))
	# Neon exit and accumulated disorder.
	draw_rect(Rect2(285,330,70,10),Color("100D20")); draw_rect(Rect2(292,328,56,3),MINT); draw_rect(Rect2(285,339,70,2),HOT); _label("ВЫХОД",320,323,9,MINT,true)
	if late:
		draw_rect(Rect2(390,73,2,15),HOT); draw_rect(Rect2(390,88,10,2),HOT); draw_rect(Rect2(371,63,6,4),HOT)
	if final:
		draw_rect(Rect2(206,343,39,3),Color("7B153A")); draw_rect(Rect2(213,347,22,2),Color("7B153A")); draw_rect(Rect2(410,168,38,5),Color("A37B74")); draw_rect(Rect2(416,165,5,29),Color("A37B74"))
	# Rin's compact pixel silhouette.
	draw_circle(hero_position+Vector2(1,3),8,Color("080914")); draw_rect(Rect2(roundi(hero_position.x-6),roundi(hero_position.y-5),12,12),Color("D99D31")); draw_rect(Rect2(roundi(hero_position.x-4),roundi(hero_position.y-3),8,8),Color("F0B33E"))
	draw_circle(hero_position+Vector2(0,-8),5,Color("171323")); draw_rect(Rect2(roundi(hero_position.x-5),roundi(hero_position.y-10),10,3),Color("D02158")); draw_circle(hero_position+hero_facing*10,2,Color("FFF4EE"))
	if interaction_zone!="": draw_arc(hero_position,11,0,TAU,20,MINT,1.2)

func _label(value: String, x: float, y: float, size: int, color: Color, centered:=false) -> void:
	var width := PIXEL.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	draw_string(PIXEL,Vector2(x-width*0.5 if centered else x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)
