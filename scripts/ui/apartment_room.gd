extends Node2D

const Ink := preload("res://scripts/entities/character_ink.gd")
const Fixtures := preload("res://scripts/world/fixtures.gd")
const RunData := preload("res://scripts/pink_step/run.gd")
const BOUNDS := Rect2(290,96,680,468)
const MINT := Color("7CE8D5")
const PINK := Color("E0218A")
const CREAM := Color("FFECDB")
const WALL := Color("201629")
const WALL_TRIM := Color("F4A6C1")
const SHADOW := Color("0D08175B")

const EXTERIOR_COLLISIONS := [
	Rect2(290,96,680,18),Rect2(290,114,18,432),Rect2(952,114,18,432),
	Rect2(290,546,680,18)
]
const PARTITION_COLLISIONS := [
	Rect2(488,114,12,100),Rect2(488,294,12,94),Rect2(488,468,12,78),
	Rect2(308,364,180,12),Rect2(780,114,12,116),Rect2(780,310,12,88),
	Rect2(780,478,12,68),Rect2(792,340,160,12)
]
const SISTER_BED := Rect2(324,128,108,78)
const MEMORIAL := Rect2(320,294,58,58)
const BOX := Rect2(436,320,38,30)
const CABINET := Rect2(516,492,78,44)
const DESK := Rect2(512,126,116,58)
const PHONE := Rect2(870,228,72,84)
const CLOSET := Rect2(322,442,128,98)
const EXIT := Rect2(604,492,80,72)
const BEDSIDE := Rect2(736,176,36,48)
const SINK := Rect2(884,398,56,32)
const OBJECTS := {"closet":CLOSET,"phone":PHONE,"journal":DESK,"play":EXIT,"pills":BEDSIDE,"flush":SINK}
const FURNITURE_COLLISIONS := [
	Rect2(638,126,94,98),DESK,Rect2(548,188,44,32),Rect2(592,316,96,44),
	CLOSET,Rect2(322,382,72,18),Rect2(702,508,64,28),
	Rect2(800,122,98,42),Rect2(900,122,44,56),PHONE,
	Rect2(884,360,56,38),Rect2(814,362,46,52),Rect2(836,474,104,62),
	SISTER_BED,MEMORIAL,BOX,CABINET,SINK,Rect2(312,210,14,76),
	Rect2(478,134,10,80),Rect2(404,382,64,18),Rect2(724,464,36,36),
	BEDSIDE,Rect2(510,186,23,26)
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

var injured := false
var restless := false
var bottle_empty := false

func enter(number: int, look: String, failures:=0, lost:=false, empty:=false) -> void:
	var first := _background_viewport == null
	if first:
		_mount_background()
	var needs_bandage := failures>0 or lost
	var needs_clutter := failures>=2
	if first or destination!=number or injured!=needs_bandage or restless!=needs_clutter or bottle_empty!=empty:
		bottle_empty = empty
		_background_node.set("bottle_empty",empty)
		injured = needs_bandage
		restless = needs_clutter
		_background_node.set("injured",injured)
		_background_node.set("restless",restless)
		destination = number
		_background_node.set("destination",number)
		_background_node.queue_redraw()
		_background_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	hero_look = look
	_dirty = true

const NightStreet := preload("res://scripts/world/night_street.gd")
# The block extends beyond the camera on three sides. Only its south
# pavement and one lane of traffic are visible below the entrance.
const BLOCK_SIZE := Vector2(2080,960)
const BLOCK_ORIGIN := Vector2(-400,BOUNDS.end.y-BLOCK_SIZE.y)
const STREET_VIEW := Rect2(Vector2(0,BOUNDS.end.y)-BLOCK_ORIGIN,Vector2(1280,720-BOUNDS.end.y))
var _street: NightStreet
var _street_tick := -1

func _mount_background() -> void:
	_street = NightStreet.new(BLOCK_SIZE,false)
	_street.mount_city(self)
	_street.city.position = BLOCK_ORIGIN
	_background_viewport = SubViewport.new()
	_background_viewport.disable_3d = true
	_background_viewport.transparent_bg = true
	_background_viewport.size = Vector2i(1280,720)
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
	var ink := CanvasItemMaterial.new()
	ink.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	backdrop.material = ink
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
	var tick := int(room_time*24)
	var weather_changed := tick!=_street_tick
	if weather_changed:
		_street_tick = tick
		_street.tick(room_time,STREET_VIEW)
	var effects_changed := weather_changed or _dirty or zone!=interaction_zone or marker!=_marker_tick or phone!=_phone_tick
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
	_draw_block()
	_rng.seed = 7307
	_curb()
	_draw_floors()
	_draw_furniture()
	_sister_room()
	_cabinet()
	_draw_walls()
	_sister_frame()
	_night_light()
	_draw_progression()

func _draw_block() -> void:
	# Common landing, stairs and service cupboards above the three flats.
	draw_rect(Rect2(0,0,1280,564),Color("292836"))
	for x in range(0,1280,48):
		for y in [0,48]:
			draw_rect(Rect2(x,y,47,47),Color("363441"))
	_wall(Rect2(0,-6,1280,18),WALL,WALL_TRIM)
	for x in [325,858]:
		_wall(Rect2(x,10,14,86),WALL,WALL_TRIM)
		_pool(Vector2(x+34,23),78,Color("ECA66C66"))
		draw_rect(Rect2(x+20,15,32,5),Color("FFE1A8"))
	for i in 12:
		var x := 352+i*13
		draw_rect(Rect2(x,34,12,53),Color("605966"))
		draw_rect(Rect2(x,34,3,53),Color("978690"))
		draw_rect(Rect2(x+4,34,9,53),Color("0D0A1B",i*0.05))
	for y in [30,89]:
		draw_line(Vector2(348,y),Vector2(510,y),Color("95848B"),3)
	for x in range(694,840,24):
		_furniture(Rect2(x,14,22,26),Color("514858"),Color("A19891"))
		draw_rect(Rect2(x+4,21,14,3),WALL)
		draw_rect(Rect2(x+6,30,7,3),CREAM)
	draw_rect(Rect2(0,0,1280,96),Color("0809199A"))
	_rng.seed = 154
	_neighbor(0,290,false)
	_neighbor(970,310,true)

func _neighbor(x: int,width: int,right: bool) -> void:
	draw_set_transform(Vector2(x,0))
	draw_rect(Rect2(0,114,width,432),Color("473948") if not right else Color("313E48"))
	for y in range(114,546,18):
		draw_line(Vector2(0,y),Vector2(width,y),Color("201B2877"),1)
		for j in range((y*7)%89,width,92):
			draw_line(Vector2(j,y),Vector2(j,y+18),Color("201B2866"),1)
	for y in [96,546]:
		_wall(Rect2(0,y,width,18),WALL,WALL_TRIM)
	var door_x := 260 if right else 145
	draw_rect(Rect2(door_x-42,66,84,26),Color("513844"))
	draw_rect(Rect2(door_x-38,70,76,18),Color("996A59"),false,2)
	draw_rect(Rect2(door_x-38,96,76,18),Color("170F1D"))
	_furniture(Rect2(door_x-35,100,70,10),Color("956559"),Color("CCA784"))
	draw_circle(Vector2(door_x+26,105),3,Color("E6BE75"))
	var window_x := 104 if right else 160
	draw_rect(Rect2(window_x-54,546,108,18),Color("131626"))
	for i in 4:
		draw_rect(Rect2(window_x-50+i*26,550,22,10),Color("98C9DA") if right else Color("EDB381"))
	_pool(Vector2(window_x,565),66,Color("88B4CC39") if right else Color("EDAB7047"))
	var split := 312 if right else 344
	for r in [Rect2(0,split,64,14),Rect2(140,split,width-140,14)]:
		_wall_shadow(r)
		_wall(r,WALL,WALL_TRIM)
	_furniture(Rect2(60,split+14,6,68),Color("78575B"),Color("BE9781"))
	if right:
		# A kitchen nook and a small bedroom.
		_furniture(Rect2(16,123,238,44),Color("596575"),Color("ADB5BC"))
		for i in 4:
			draw_circle(Vector2(34+i%2*20,136+floori(i/2.0)*18),8,WALL)
		_furniture(Rect2(88,130,48,30),Color("293749"),Color("95A5B6"))
		draw_circle(Vector2(112,145),4,Color("708397"))
		for p in [Vector2(58,226),Vector2(172,226)]:
			_furniture(Rect2(p,Vector2(32,34)),Color("855658"),Color("B18975"))
		_furniture(Rect2(91,203,80,74),Color("815855"),Color("D19677"))
		for p in [Vector2(110,239),Vector2(151,239)]:
			draw_circle(p,13,CREAM)
			draw_circle(p,9,Color("BCAF9F"))
		_plant(Vector2(250,260))
		_furniture(Rect2(148,350,125,179),Color("92797C"),Color("CBB1A5"))
		for i in 2:
			_furniture(Rect2(155+i*56,361,52,32),Color("D5C9B9"),CREAM)
		_furniture(Rect2(150,401,121,125),Color("556D89"),Color("A9D0C9"))
		draw_rect(Rect2(150,402,121,18),Color("92B9B7"))
		_furniture(Rect2(98,350,42,42),Color("73494F"),Color("BE9282"))
		_lamp(Vector2(119,370))
	else:
		# A lounge with a low table, television and a reading lamp.
		draw_rect(Rect2(74,157,154,146),Color("784059"))
		draw_rect(Rect2(81,164,140,132),Color("C78E80"),false,3)
		_furniture(Rect2(16,153,37,138),Color("5C4045"),Color("B9856A"))
		draw_rect(Rect2(38,165,10,114),WALL)
		draw_rect(Rect2(46,170,3,104),MINT)
		_pool(Vector2(52,220),100,Color("60CAEE72"))
		_furniture(Rect2(103,185,62,88),Color("815653"),Color("B99179"))
		draw_rect(Rect2(112,195,26,34),Color("CCC2AC"))
		draw_rect(Rect2(115,198,20,20),Color("936279"))
		draw_circle(Vector2(145,251),8,CREAM)
		draw_circle(Vector2(145,251),5,WALL)
		_furniture(Rect2(197,159,68,155),Color("693347"),Color("D4928B"))
		for y in [167,214,261]:
			_furniture(Rect2(200,y,46,43),Color("A45560"),Color("CE8880"))
		_lamp(Vector2(246,136))
		_plant(Vector2(38,407))
		_furniture(Rect2(160,375,107,48),Color("856256"),Color("CEA283"))
		_furniture(Rect2(196,425,42,39),Color("6F4A55"),Color("A37F83"))
		draw_rect(Rect2(176,387,30,22),CREAM)
		draw_rect(Rect2(211,385,36,26),WALL)
		draw_rect(Rect2(214,387,30,18),Color("739AA9"))
	# Unplayable rooms stay in shadow.
	draw_rect(Rect2(0,96,width,468),Color("07071998"))
	draw_set_transform(Vector2.ZERO)

func _draw_floors() -> void:
	draw_rect(Rect2(308,114,644,432),Color("302437"))
	# Plank variation and fine seams follow venue_art's warm dark parquet.
	for row in range(0,432,18):
		var y := 114+row
		var cursor := 308-_rng.randi_range(0,68)
		while cursor<952:
			var width := 80+int((cursor+row*3)%77)
			var plank := Rect2(cursor,y,width-2,16).intersection(Rect2(308,114,644,432))
			if plank.has_area():
				var tone: Color = [Color("302437"),Color("382A3C"),Color("34283A"),Color("3B2C40")][posmod(int(cursor/17+row/18),4)]
				draw_rect(plank,tone)
				draw_line(plank.position,Vector2(plank.end.x,plank.position.y),Color("130D1E62"),1.5)
			cursor += width
	var tiles := Rect2(792,352,160,194)
	draw_rect(tiles,Color("263543"))
	for row in 9:
		for col in 7:
			var tile := Rect2(793+col*24,353+row*24,22,22).intersection(tiles)
			draw_rect(tile,Color("425969") if (row+col)%2==0 else Color("263846"))
	var rug := Rect2(566,292,148,94)
	draw_rect(rug,Color("503040"))
	draw_rect(rug.grow(-5),Color("AA6865"),false,2)
	draw_rect(rug.grow(-9),Color("713B4B"))
	for x in range(580,710,10):
		for y in [290,386]:
			draw_rect(Rect2(x,y,5,3),Color("BA8C76"))

func _draw_furniture() -> void:
	_bedroom()
	# Living room desk through the shared fixture system, notebook, pages and warm lamp.
	_fixture(DESK,"СТОЛ",Color("60423C"))
	draw_rect(Rect2(522,138,60,37),Color("EAD8C8")); draw_rect(Rect2(525,141,26,31),Color("FFF0D8")); draw_rect(Rect2(553,141,26,31),Color("F3E0CB"))
	for i in 5: draw_line(Vector2(528,147+i*4),Vector2(546,147+i*4),Color("8A6974"),1); draw_line(Vector2(556,147+i*4),Vector2(574,147+i*4),Color("8A6974"),1)
	_furniture(Rect2(548,188,44,32),Color("433647"),Color("806477")); draw_rect(Rect2(554,192,32,14),Color("644758")); draw_rect(Rect2(556,206,6,9),Color("211B29")); draw_rect(Rect2(584,206,6,9),Color("211B29"))
	_furniture(FURNITURE_COLLISIONS[3],Color("61413A"),Color("B27A59"))
	_cassette_recorder(FURNITURE_COLLISIONS[3].get_center())
	_wardrobe()
	# Kitchen bar, fridge, rotary phone, answer-machine LED and cord.
	_fixture(Rect2(800,122,98,42),"КОФЕ",Color("48515A"))
	_furniture(Rect2(900,122,44,56),Color("53606A"),Color("BDC2B8")); draw_rect(Rect2(906,128,36,43),Color("82909A")); draw_line(Vector2(906,149),Vector2(942,149),Color("34414B"),1)
	for i in 3: draw_circle(Vector2(912+i*8,134),2,Color("FFD274") if i%2 else PINK)
	_kitchen_details()
	_furniture(Rect2(870,228,72,84),Color("51343E"),Color("A96769")); draw_rect(Rect2(876,234,60,72),Color("70434B"))
	_phone()
	# Bathroom fixtures have bevel, shadow and metallic highlights.
	_fixture(Rect2(884,360,56,38),"ЗЕРКАЛО",Color("414457")); draw_rect(Rect2(892,365,40,26),Color("778E9A")); draw_line(Vector2(895,368),Vector2(928,388),Color("C7DFD7",0.55),2)
	_furniture(Rect2(814,362,46,52),Color("ADBFC4"),Color("E9ECE4")); draw_rect(Rect2(820,368,34,13),Color("CFD9D5")); _ellipse(Rect2(820,380,34,28),Color("E4E9E1")); _ellipse(Rect2(827,385,20,17),Color("607983"))
	_furniture(Rect2(836,474,104,62),Color("A6B8BE"),Color("E3E9DF")); draw_rect(Rect2(842,480,92,50),Color("56717D")); draw_rect(Rect2(847,484,82,41),Color("8AA2A9")); draw_line(Vector2(850,490),Vector2(926,490),Color("C5DADA"),2); draw_circle(Vector2(922,520),3,Color("D4E1DC"))
	_furniture(SINK,Color("6B5361"),Color("B58B8E")); _ellipse(Rect2(890,400,43,21),Color("D5E0D9")); _ellipse(Rect2(899,406,24,11),Color("657F87")); draw_line(Vector2(911,392),Vector2(911,398),Color("D8DDCF"),2)
	_bath_details()
	_plant(Vector2(742,482))
	_fixture(Rect2(702,508,64,28),"ЛАВКА",Color("4D3740"))
	_student_desk()
	_delivery_bag()
	_bedside()
	draw_rect(Rect2(604,492,80,48),Color("453044"))
	draw_rect(Rect2(609,497,70,38),Color("6E3D59"))
	for i in 6:
		draw_line(Vector2(614+i*11,499),Vector2(618+i*11,532),Color("D886A861"),1)

func _student_desk() -> void:
	# Two spiral notebooks peeking out beneath a loose lecture sheet.
	draw_set_transform(Vector2(604,171),-0.09)
	_furniture(Rect2(-14,-8,29,18),Color("245268"),MINT)
	draw_rect(Rect2(-11,-9,26,16),Color("BA5E68"))
	draw_rect(Rect2(-10,-10,23,15),CREAM)
	draw_rect(Rect2(-4,-8,10,2),Color("9F394B"))
	for i in 3:
		draw_rect(Rect2(-4,-4+3*i,14-i*2,1),Color("77667E"))
	for i in 4:
		draw_rect(Rect2(-12,-9+4*i,5,2),Color("493953"))
	draw_rect(Rect2(7,-7,4,3),Color("ECA349"))
	draw_set_transform(Vector2(521,200))
	_ellipse(Rect2(-11,5,29,13),SHADOW)
	var ink := Color("180F26")
	draw_arc(Vector2(0,-10),5,PI,TAU,8,Color("E48D90"),2)
	for side in [-1,1]:
		draw_line(Vector2(8*side,-4),Vector2(12*side,9),ink,5)
		draw_line(Vector2(8*side,-4),Vector2(12*side,8),Color("695773"),2)
	_ellipse(Rect2(-12,-13,24,24),ink)
	draw_rect(Rect2(-11,-3,22,17),ink)
	_ellipse(Rect2(-10,-11,20,19),Color("475573"))
	draw_rect(Rect2(-9,-5,18,17),Color("38465F"))
	draw_arc(Vector2(0,-2),8,PI,TAU,10,Color("8CABC2"),2)
	draw_rect(Rect2(-8,-1,16,11),Color("181528"))
	draw_rect(Rect2(-7,1,14,8),Color("A04B6B"))
	draw_rect(Rect2(-7,1,14,2),Color("EE91A3"))
	draw_rect(Rect2(4,2,2,4),Color("FFE09B"))
	draw_rect(Rect2(-3,-8,6,5),Color("ECD5B3"))
	draw_rect(Rect2(-2,-6,4,1),Color("A04B6B"))
	draw_set_transform(Vector2.ZERO)

func _delivery_bag() -> void:
	draw_set_transform(Vector2(718,516),0.17 if destination>=3 else -0.07)
	var kraft := Color("BB8156")
	var fold := Color("87513D")
	var paper := Color("F0C28A")
	if destination<3:
		_ellipse(Rect2(-12,5,35,16),SHADOW)
		draw_arc(Vector2(0,-13),7,PI,TAU,10,paper,2)
		draw_rect(Rect2(-16,-13,32,31),Color("281B28"))
		draw_rect(Rect2(-15,-12,30,29),kraft)
		draw_rect(Rect2(10,-12,5,29),fold)
		draw_rect(Rect2(-15,-12,30,4),paper)
		draw_rect(Rect2(-15,-8,26,2),fold)
		draw_rect(Rect2(-11,-3,17,13),CREAM)
		draw_rect(Rect2(-9,-1,8,2),Color("D9456E"))
		for i in [0,2,3,6,8,11,12]:
			draw_rect(Rect2(-9+i,3,1,5),Color("574256"))
		draw_rect(Rect2(-14,14,24,2),Color("D89F68"))
	else:
		_ellipse(Rect2(-14,2,38,19),SHADOW)
		var outline := PackedVector2Array([Vector2(-17,-9),Vector2(-4,-7),Vector2(12,-14),Vector2(10,-9),Vector2(16,-5),Vector2(14,3),Vector2(18,9),Vector2(9,15),Vector2(-1,13),Vector2(-13,17),Vector2(-17,5),Vector2(-13,-1),Vector2(-17,-9)])
		draw_colored_polygon(outline,kraft)
		draw_polyline(outline,Color("49303A"),2)
		_draw_poly([Vector2(-16,-8),Vector2(-4,-6),Vector2(10,-12),Vector2(4,-4),Vector2(-7,-2)],fold)
		_draw_poly([Vector2(-12,1),Vector2(-3,4),Vector2(9,0),Vector2(-2,9)],paper)
		_draw_poly([Vector2(-11,16),Vector2(-5,8),Vector2(3,10),Vector2(14,5),Vector2(9,14)],fold)
		draw_line(Vector2(-12,-2),Vector2(4,-5),paper,2)
		draw_line(Vector2(13,-6),Vector2(10,4),fold,2)
	draw_set_transform(Vector2.ZERO)

func _bedside() -> void:
	_furniture(BEDSIDE,Color("643E44"),Color("C4886A"))
	draw_set_transform(BEDSIDE.get_center())
	draw_rect(Rect2(-16,-21,32,39),Color("89544D"))
	draw_rect(Rect2(-16,17,32,2),Color("42283B"))
	draw_rect(Rect2(-4,19,8,2),Color("E0B679"))
	if destination>=2:
		for i in (2 if destination>=3 else 1):
			draw_set_transform(Vector2(744+i*19,209-i*20),-0.25+i*0.4)
			draw_rect(Rect2(-5,-7,12,17),Color("41253B"))
			draw_rect(Rect2(-5,-8,11,16),Color("BEC9CD"))
			for j in 6:
				var p := Vector2(-4+(j%2)*5,-7+floorf(j/2.0)*5)
				draw_rect(Rect2(p,Vector2(4,4)),CREAM)
				draw_rect(Rect2(p+Vector2.ONE,Vector2(3,3)),Color("625873"))
	draw_set_transform(Vector2(749,191))
	_ellipse(Rect2(-6,3,19,10),Color("4017329C"))
	draw_rect(Rect2(-8,-8,16,19),Color("26162F"))
	draw_rect(Rect2(-7,-7,14,16),Color("713545") if bottle_empty else Color("C46036"))
	draw_rect(Rect2(-6,-6,3,14),Color("FFA857") if not bottle_empty else Color("987681"))
	draw_rect(Rect2(-7,-3,14,9),CREAM)
	draw_rect(Rect2(-2,-2,3,7),Color("CF3565"))
	draw_rect(Rect2(-4,0,7,3),Color("CF3565"))
	if not bottle_empty:
		draw_rect(Rect2(-8,-12,16,6),Color("302238"))
		draw_rect(Rect2(-7,-11,14,4),Color("E1DADC"))
		for x in [-5,-2,1,4]:
			draw_rect(Rect2(x,-10,1,3),Color("998699"))
		var tint := Color("FF116A") if destination>=4 else Color("77CFC5")
		if destination>=4:
			_pool(Vector2(11,17),15,Color("FF1473",0.48))
		for i in (1 if destination==6 else 2):
			draw_set_transform(Vector2(760+i*2,206+i*8),0.48 if i else -0.55)
			draw_line(Vector2(-5,1),Vector2(6,1),Color("46233F"),7)
			draw_line(Vector2(-5,0),Vector2(5,0),CREAM,5)
			draw_line(Vector2(0,0),Vector2(5,0),tint,5)
			draw_rect(Rect2(1,-2,3,1),tint.lightened(0.58))
	else:
		draw_rect(Rect2(-6,-9,12,3),Color("271726"))
		_ellipse(Rect2(5,11,13,9),Color("ABA3B0"))
		_ellipse(Rect2(6,10,11,8),CREAM)
	draw_set_transform(Vector2.ZERO)

func _draw_walls() -> void:
	for r in EXTERIOR_COLLISIONS+PARTITION_COLLISIONS:
		_wall_shadow(r)
		_wall(r,WALL,WALL_TRIM)
	draw_rect(Rect2(604,546,80,18),Color("16111F"))
	draw_rect(Rect2(607,546,74,2),MINT)
	draw_rect(Rect2(607,561,74,2),Color("A55075"))
	draw_circle(Vector2(674,554),3,Color("FFD274"))

func _draw_progression() -> void:
	if injured:
		_ellipse(Rect2(860,431,37,11),Color("23132590"))
		draw_set_transform(Vector2(870,430),-0.28)
		_draw_poly([Vector2(-10,-5),Vector2(4,-8),Vector2(11,-3),Vector2(6,7),Vector2(-8,6)],Color("D2C0B4"))
		_ellipse(Rect2(-8,-4,14,9),Color("8D2E47"))
		draw_line(Vector2(-9,-5),Vector2(4,-7),CREAM,2)
		draw_line(Vector2(4,-7),Vector2(0,5),Color("5C2644A0"),2)
		draw_circle(Vector2(-12,5),1.6,Color("942D44"))
		draw_rect(Rect2(7,3,14,5),CREAM)
		draw_rect(Rect2(9,4,4,3),Color("A5575E"))
		draw_circle(Vector2(21,5),6,Color("897177"))
		draw_circle(Vector2(21,3),6,CREAM)
		draw_circle(Vector2(21,3),2,Color("786371"))
		draw_set_transform(Vector2.ZERO)
	if restless:
		for p in [Vector2(520,226),Vector2(548,231)]:
			draw_set_transform(p,0.5 if p.y>210 else 0.0)
			draw_circle(Vector2(1,2),6,Color("160E24AA"))
			_draw_poly([Vector2(-5,-3),Vector2(0,-6),Vector2(6,-2),Vector2(4,4),Vector2(-3,6)],Color("BCABA1"))
			draw_line(Vector2(-4,-3),Vector2(2,1),CREAM,2)
			draw_line(Vector2(2,1),Vector2(4,-2),Color("876978"),2)
		draw_set_transform(Vector2(611,215),0.29)
		_ellipse(Rect2(3,0,26,10),Color("27111ECD"))
		draw_circle(Vector2(30,7),1.7,Color("2A1721"))
		draw_arc(Vector2(-2,-5),4,PI,TAU,8,CREAM,2)
		draw_rect(Rect2(-9,-5,14,12),Color("8F696C"))
		draw_rect(Rect2(-9,-5,14,7),Color("D3A998"))
		draw_rect(Rect2(-9,-4,13,2),CREAM)
		_ellipse(Rect2(1,-5,8,12),CREAM)
		_ellipse(Rect2(3,-3,5,8),Color("502636"))
		draw_set_transform(Vector2.ZERO)
	if destination>=3:
		for sheet in [Rect2(552,401,42,28),Rect2(603,407,45,25),Rect2(681,394,38,29)]:
			draw_rect(sheet,Color("16111F",0.48)); draw_rect(sheet.grow(-3),Color("D5C2B6"))
			for i in 3: draw_line(sheet.position+Vector2(5,8+i*5),sheet.position+Vector2(sheet.size.x-6,8+i*5),Color("896D7E"),1)
		_ellipse(Rect2(705,438,9,4),Color("D1C3B1"))
		# Mirror crack zigzags over the reflective pane.
		draw_line(Vector2(903,368),Vector2(909,379),Color("E9F1E9",0.9),2); draw_line(Vector2(909,379),Vector2(902,386),Color("E9F1E9",0.9),2)
	if destination>=5:
		draw_rect(Rect2(904,426,38,4),Color("E5DBD4")); draw_rect(Rect2(911,421,28,4),Color("D8C7C2"))
		_ellipse(Rect2(897,420,33,12),Color("781934",0.38))
		for i in 6:
			var tint := Color("E0218A",0.17) if i%2==0 else Color("4A86D4",0.19)
			draw_rect(Rect2(550+i*28,103,25,3),tint)

func _draw_effects() -> void:
	_effects.draw_set_transform(BLOCK_ORIGIN)
	_street.rain(_effects,Rect2(Vector2.ZERO,BLOCK_SIZE).grow(4))
	_effects.draw_set_transform(Vector2.ZERO)
	# Keep the title legible above the shared landing.
	_effects.draw_rect(Rect2(12,21,266,31),Color("0A0919CD"))
	if restless and GameState.prefs.lights:
		var intensity := 0.035 if _phone_tick%11 in [1,3,8] else 0.13
		for i in 5:
			_effects.draw_circle(Vector2(607,148),12+i*13,Color("FFAE68",intensity*0.52))
	_effects.draw_circle(Vector2(933,236),3,PINK if _phone_tick%2==0 else MINT)
	if interaction_zone=="": return
	var target: Vector2 = OBJECTS[interaction_zone].get_center()
	var pulse := 1.0+sin(room_time*4.5)*1.5
	_effects.draw_arc(target,20+pulse,0,TAU,32,Color(MINT,0.42),1.5)
	_effects.draw_arc(target,25+pulse,0,TAU,32,Color(PINK,0.25),1)

func _draw_rin() -> void:
	var palette: Array = RunData.LOOKS[hero_look]
	draw_set_transform(hero_position,hero_facing.angle())
	Ink.person(self,"hero",Color(palette[1]),Color(palette[2]),"fists",_step,hero_motion.length(),0,0,0,0)
	if injured:
		# The base sprite already wears gauze. Only deepen the stain after a loss.
		draw_line(Vector2(10,16),Vector2(14,13),Ink.RED,3)
		draw_circle(Vector2(11,15),1.6,Color("801422"))
	draw_set_transform(Vector2.ZERO)

func _cassette_recorder(center: Vector2) -> void:
	# Two-pixel keys on the recorder.
	draw_set_transform(center-Vector2(44,14),0,Vector2(2,2))
	var ink := Color("100D20")
	var silver := Color("DAD1CA")
	var steel := Color("67677D")
	draw_rect(Rect2(9,-3,26,4),ink)
	draw_rect(Rect2(11,-2,22,2),Color("61413A"))
	draw_rect(Rect2(10,-3,24,1),steel)
	draw_rect(Rect2(1,2,44,15),SHADOW)
	draw_rect(Rect2(0,0,44,16),ink)
	draw_rect(Rect2(1,1,42,13),steel)
	draw_rect(Rect2(1,1,42,1),silver)
	draw_rect(Rect2(1,14,42,1),Color("353045"))
	for x in [8,36]:
		# Stepped rims keep both grilles symmetric at twelve pixels across.
		for row in 6:
			var radius: int = [2,4,5,5,6,6][row]
			for y in [2+row,13-row]:
				draw_rect(Rect2(x-radius,y,2*radius,1),ink)
				if row>0:
					draw_rect(Rect2(x-radius+1,y,2*radius-2,1),Color("A19BAC"))
				if row>1:
					draw_rect(Rect2(x-radius+2,y,2*radius-4,1),Color("242034"))
		draw_rect(Rect2(x-2,6,4,4),steel)
		draw_rect(Rect2(x-1,7,2,2),ink)
	# Amber tuning dial, cassette window and transport keys.
	draw_rect(Rect2(14,2,16,12),ink)
	draw_rect(Rect2(15,3,14,1),Color("FFB34F"))
	draw_rect(Rect2(24,2,1,3),CREAM)
	draw_rect(Rect2(15,5,14,6),Color("EB9775"))
	draw_rect(Rect2(16,6,12,4),Color("45223B"))
	for x in [19,25]:
		draw_circle(Vector2(x,8),2,CREAM)
		draw_rect(Rect2(x-1,7,2,2),ink)
	for i in 5:
		draw_rect(Rect2(15+i*3,12,2,2),[Color("FF315C"),silver,MINT,silver,silver][i])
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

func _wall(r: Rect2,body: Color,trim: Color) -> void:
	draw_rect(r,Color("0E0B18")); draw_rect(r.grow(-2),Color("38263C")); draw_rect(r.grow(-4),body); draw_rect(r.grow(-5),Color("161222"))
	var horizontal := r.size.x>r.size.y
	var span := maxf(r.size.x,r.size.y); var across := minf(r.size.x,r.size.y)
	var along := Vector2.RIGHT if horizontal else Vector2.DOWN; var normal := along.orthogonal(); var mid := r.get_center()
	for side in [-1,1]:
		var at: Vector2 = mid+normal*side*(across*0.5-2)
		draw_line(at-along*(span*0.5-2),at+along*(span*0.5-2),Color(trim,0.54),2.4)
	for offset in range(0,int(span),76):
		var at := mid+along*(offset-span*0.5+3); draw_line(at-normal*8,at+normal*8,Color("403245"),3)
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

# Static details are recorded only when the room backdrop is baked.
func _lamp(p: Vector2) -> void:
	_pool(p,116,Color("FF743D",0.32))
	_pool(p,56,Color("FFBB58",0.46))
	draw_circle(p+Vector2(2,4),14,Color("492034"))
	draw_circle(p,13,Color("FF9851"))
	draw_circle(p,10,Color("FFDA81"))
	draw_circle(p,6,Color("FFFAD9"))

func _plant(p: Vector2) -> void:
	_ellipse(Rect2(p-Vector2(20,12),Vector2(50,38)),SHADOW)
	draw_circle(p,19,Color("B55B58"))
	draw_circle(p,15,Color("29162C"))
	for i in 12:
		var v := Vector2.from_angle(i*2.4)*(34-i*1.6)
		var n := v.orthogonal()*0.26
		var leaf: Color = [Color("246564"),Color("399975"),Color("216052"),Color("64BB85")][i%4]
		_draw_poly([p,p+v*0.46+n,p+v,p+v*0.52-n],leaf)
		draw_line(p,p+v*0.8,leaf.lightened(0.23),2)

func _bedroom() -> void:
	# Sunrise print with a mountain silhouette.
	draw_set_transform(Vector2(595,254),PI/2)
	_furniture(Rect2(226,110,56,34),Color("342045"),Color("BC759B"))
	draw_circle(Vector2(254,126),12,Color("FF536C"))
	for i in 3:
		draw_rect(Rect2(238,126+i*4,32,2),Color("73265C"))
	_draw_poly([Vector2(228,140),Vector2(240,128),Vector2(248,136),Vector2(268,122),Vector2(280,140)],Color("16132A"))
	draw_set_transform(Vector2.ZERO)
	_furniture(FURNITURE_COLLISIONS[0],Color("844250"),Color("E59677"))
	draw_set_transform(Vector2(640,126))
	for y in [4,10,90]:
		draw_rect(Rect2(0,y,90,4),Color("482437"))
	draw_rect(Rect2(4,14,82,72),Color("E6BEB8"))
	for i in 2:
		draw_set_transform(Vector2(665+i*39,156-i*2),0.07 if i==0 else -0.07)
		_furniture(Rect2(-17,-12,34,24),Color("F9DCD1"),CREAM)
		draw_line(Vector2(-14,8),Vector2(14,8),Color("CE96AC"),4)
		for side in [-1,1]:
			draw_line(Vector2(15*side,-8),Vector2(9*side,-4),Color("DBACBD"),2)
	draw_set_transform(Vector2(644,168))
	draw_rect(Rect2(0,0,82,46),Color("A52759"))
	_draw_poly([Vector2(0,6),Vector2(24,2),Vector2(54,12),Vector2(82,-2),Vector2(82,32),Vector2(60,38),Vector2(0,34)],Color("D64168"))
	draw_polyline(PackedVector2Array([Vector2(0,2),Vector2(28,-2),Vector2(54,8),Vector2(82,-4)]),Color("FF9293"),8)
	for x in [9,35,65]:
		_draw_poly([Vector2(x,38),Vector2(x+6,12),Vector2(x+4,42)],Color("891D4C"))
	for x in [27,45]:
		_ellipse(Rect2(x,68,12,24),Color("201329"))
		_ellipse(Rect2(x,68,12,14),Color("E75C76"))
	draw_set_transform(Vector2.ZERO)
	# Flat vinyl sleeve and a half exposed record.
	draw_circle(Vector2(552,350),21,Color("130F23"))
	draw_arc(Vector2(552,350),16,0,TAU,24,Color("49405A"),2)
	draw_circle(Vector2(552,350),7,Color("FF667C"))
	draw_set_transform(Vector2(524,332),0.21)
	draw_rect(Rect2(-4,0,38,40),Color("CA5B76"))
	draw_rect(Rect2(0,4,30,26),Color("402046"))
	draw_circle(Vector2(14,16),9,Color("FFB761"))
	draw_rect(Rect2(0,34,18,2),CREAM)
	draw_set_transform(Vector2.ZERO)

func _wardrobe() -> void:
	_fixture(FURNITURE_COLLISIONS[4],"ГАРДЕРОБ",Color("523649"))
	draw_rect(Rect2(328,448,116,86),Color("1B1227"))
	draw_line(Vector2(330,458),Vector2(442,458),Color("C29189"),3)
	var colors := [Color("39ACAF"),Color("E4A036"),Color("564477"),Color("FF387B")]
	for i in 4:
		draw_set_transform(Vector2(344+22*i,462),0)
		var fabric: Color = colors[i]
		var hem := 46+(i%2)*8
		draw_arc(Vector2(0,-2),4,PI,TAU*1.25,10,CREAM,2)
		var shape := PackedVector2Array([Vector2(-6,4),Vector2(6,4),Vector2(34,-6),Vector2(38,22),Vector2(30,24),Vector2(28,10),Vector2(10,hem),Vector2(-10,hem),Vector2(-10,26),Vector2(-14,40),Vector2(-20,38),Vector2(-16,10)])
		draw_polyline(shape,Color("140D24"),4)
		draw_colored_polygon(shape,fabric)
		draw_line(Vector2(0,10),Vector2(0,hem),fabric.darkened(0.55),2)
		draw_line(Vector2(-8,hem-4),Vector2(8,hem-4),fabric.darkened(0.32),4)
		draw_polyline(PackedVector2Array([Vector2(-8,6),Vector2(0,16),Vector2(8,6)]),fabric.lightened(0.43),4)
		draw_line(Vector2(-14,12),Vector2(-16,30),fabric.lightened(0.3),2)
	draw_set_transform(Vector2.ZERO)
	_fixture(FURNITURE_COLLISIONS[5],"ЛАВКА",Color("52404A"))
	for x in [326,342,360,376]:
		_furniture(Rect2(x,384,14,14),Color("37253F"),Color("FD6098"))
		draw_rect(Rect2(x+2,393,10,4),CREAM)
	_furniture(Rect2(404,382,64,18),Color("446284"),Color("9DCED4"))
	for x in [412,424,448]:
		draw_line(Vector2(x,398),Vector2(x+14,384),Color("A6F5ED",0.6),3)

func _night_light() -> void:
	draw_rect(Rect2(540,97,180,16),Color("141225"))
	for i in 9:
		var x := 543+i*20
		var tint := Color("D57892") if i<5 else Color("69ACA9")
		for y in [100,104,108]:
			draw_rect(Rect2(x,y,16,2),tint)
		_draw_poly([Vector2(x,114),Vector2(x+14,114),Vector2(x+64,245),Vector2(x+42,245)],Color(tint,0.10))
	_pool(Vector2(868,412),112,Color("65D6D628"))
	_pool(Vector2(901,245),110,Color("65D6D622"))
	_lamp(Vector2(607,148))
	_pool(Vector2(644,546),64,Color("72DAD42F"))

func _phone() -> void:
	draw_set_transform(Vector2(-74,14))
	_furniture(Rect2(956,232,48,44),Color("C73557"),Color("FF8091"))
	draw_circle(Vector2(980,254),16,Color("4D1639"))
	draw_circle(Vector2(980,254),7,CREAM)
	for i in 10:
		draw_circle(Vector2(980,254)+Vector2.from_angle(i*TAU/10)*12,2,Color("FFBA99"))
	draw_line(Vector2(960,232),Vector2(1000,232),Color("2A112A"),12)
	draw_line(Vector2(960,228),Vector2(1000,228),Color("FA4362"),6)
	for x in [960,1000]:
		draw_circle(Vector2(x,234),9,Color("451330"))
		draw_circle(Vector2(x,230),8,Color("EE365C"))
		draw_line(Vector2(x-4,226),Vector2(x+4,226),Color("FFA48D"),2)
	for i in 9:
		draw_arc(Vector2(952,242+i*5),4,0,TAU,8,Color("240E21"),2)
	draw_rect(Rect2(972,280,28,8),CREAM)
	draw_line(Vector2(976,284),Vector2(994,284),Color("88526A"),2)
	draw_set_transform(Vector2.ZERO)

func _curb() -> void:
	for i in 5:
		draw_rect(Rect2(594-i*4,568+i*10,100+i*8,10),Color("493447"))
		draw_rect(Rect2(594-i*4,568+i*10,100+i*8,2),Color("B37775"))
	for x in [582,706]:
		_pool(Vector2(x,596),62,Color("FFA34B",0.58))
		draw_circle(Vector2(x,596),5,Color("FFDB93"))
	# Coupe, viewed from the roof.
	draw_set_transform(Vector2(962,665),0,Vector2(0.64,0.64))
	var body := PackedVector2Array([Vector2(-82,-22),Vector2(-70,-28),Vector2(54,-28),Vector2(80,-20),Vector2(84,0),Vector2(80,20),Vector2(54,28),Vector2(-70,28),Vector2(-82,22)])
	draw_polyline(body,Color("100E20"),8)
	draw_colored_polygon(body,Color("B51C56"))
	draw_rect(Rect2(-62,-24,96,48),Color("12172D"))
	draw_rect(Rect2(-30,-20,42,40),Color("E93065"))
	for side in [-1,1]:
		draw_rect(Rect2(-72,side*24-2,128,4),Color("FF6691"))
		draw_rect(Rect2(-80,side*14-6,6,12),Color("FF553E"))
		draw_rect(Rect2(74,side*14-6,6,12),Color("FFF4BD"))
		draw_rect(Rect2(16,side*30-4,8,8),Color("FC4781"))
		draw_line(Vector2(40,side*16),Vector2(66,side*12),Color("F04472"),2)
		_pool(Vector2(80,side*14),40,Color("FFCF72",0.33))
		draw_line(Vector2(16,side*20),Vector2(30,side*16),Color("619DB0"),4)
	for i in 4:
		draw_rect(Rect2(-56+i*6,-16,4,32),Color("38405B"))
	draw_line(Vector2(20,16),Vector2(28,-16),Color("346778"),6)
	draw_set_transform(Vector2.ZERO)

func _kitchen_details() -> void:
	draw_set_transform(Vector2(-42,8))
	# Two burners, a steel kettle and a folded tea towel.
	draw_rect(Rect2(848,118,60,28),Color("201C30"))
	for x in [862,892]:
		draw_arc(Vector2(x,132),10,0,TAU,16,Color("9E5963"),2)
		draw_arc(Vector2(x,132),6,0,TAU,16,Color("EC745D"),2)
	draw_circle(Vector2(892,132),10,Color("A8CCC5"))
	draw_line(Vector2(882,130),Vector2(878,124),CREAM,4)
	draw_line(Vector2(884,132),Vector2(900,132),Color("24213A"),4)
	draw_rect(Rect2(911,132,22,26),Color("F9A27A"))
	for x in [915,921,927]:
		draw_rect(Rect2(x,132,2,26),Color("AF4960"))
	draw_set_transform(Vector2(-66,8))
	draw_rect(Rect2(974,144,6,14),Color("3D3149"))
	draw_rect(Rect2(986,138,16,20),CREAM)
	draw_rect(Rect2(988,140,12,12),Color("A85377"))
	draw_circle(Vector2(994,138),3,PINK)
	draw_set_transform(Vector2.ZERO)

func _bath_details() -> void:
	draw_set_transform(Vector2(-76,-10))
	var water := Rect2(924,494,80,40)
	draw_rect(water,Color("38869E"))
	for i in 16:
		var p := Vector2(_rng.randi_range(928,990),_rng.randi_range(498,530))
		draw_line(p,p+Vector2(10,0),Color("8FEAE9",0.48),2)
	for i in 12:
		var p := Vector2(_rng.randi_range(928,948),_rng.randi_range(498,526))
		draw_circle(p,_rng.randf_range(3,7),Color("D2F4EC",0.84))
	draw_line(Vector2(916,514),Vector2(930,514),CREAM,4)
	for y in [504,524]:
		draw_circle(Vector2(918,y),3,Color("F36A7A") if y==504 else MINT)
	for x in [982,994]:
		draw_rect(Rect2(x,480,8,12),Color("F68789") if x==982 else MINT)
		draw_rect(Rect2(x+2,476,4,4),CREAM)
	draw_set_transform(Vector2(8,-10))
	draw_line(Vector2(882,372),Vector2(926,372),Color("D4FFEA"),4)
	_pool(Vector2(904,374),60,Color("8EFFF9",0.3))
	draw_set_transform(Vector2.ZERO)

func _sister_room() -> void:
	var floor_area := Rect2(308,114,180,250)
	draw_rect(floor_area,Color("222436"))
	for row in 14:
		for col in 4:
			var r := Rect2(308+col*72-(row%3)*22,114+row*18,71,17).intersection(floor_area)
			if r.has_area():
				draw_rect(r,Color("323548").lightened(0.014*((row+col*3)%4)))
	# A folded cover, one pillow and an unbroken tuck.
	_furniture(SISTER_BED,Color("63505B"),Color("AB8D82"))
	_furniture(SISTER_BED.grow(-5),Color("E1D9BF"),CREAM)
	_furniture(Rect2(334,143,25,48),Color("EEEADA"),Color.WHITE)
	draw_rect(Rect2(364,133,63,68),Color("84B9B2"))
	draw_rect(Rect2(364,133,12,68),Color("C4E4D9"))
	for x in [378,420,423]:
		draw_rect(Rect2(x,134,1,66),Color("628C90"))
	draw_rect(Rect2(364,196,63,5),Color("57868B"))
	_furniture(Rect2(312,210,14,76),Color("403944"),Color("B79B8A"))
	draw_rect(Rect2(315,213,8,70),Color("72939D"))
	for y in [218,228,254]:
		draw_line(Vector2(315,y),Vector2(322,y+19),Color("DBFFF5A6"),3)
	draw_rect(Rect2(323,216,2,64),Color("D5AE88"))
	_furniture(BOX,Color("977056"),Color("E8BD91"))
	draw_rect(BOX.grow(-3),Color("463039"))
	draw_set_transform(Vector2(226,-166))
	for x in [208,238]:
		_furniture(Rect2(x,484,12,30),Color("BE956C"),Color("F9D7A6"))
	draw_rect(Rect2(221,509,16,6),Color("E8DFBE"))
	for x in [223,226,228,232]:
		draw_rect(Rect2(x,510,1,4),WALL)
	_tape(Vector2(225,465),false)
	for i in 2:
		draw_set_transform(Vector2(411+i*13,339-i*4),-0.35+i*0.52)
		_ellipse(Rect2(-4,-9,10,23),SHADOW)
		_ellipse(Rect2(-5,-12,10,23),Color("FCE2D6"))
		_ellipse(Rect2(-3,-8,6,12),Color("AB7F88"))
		draw_line(Vector2(-4,-6),Vector2(4,2),CREAM,2)
		draw_line(Vector2(4,-6),Vector2(-4,2),CREAM,2)
	draw_set_transform(Vector2(410,316),-0.18)
	draw_rect(Rect2(-8,-6,16,12),Color("282131"))
	draw_rect(Rect2(-7,-5,14,10),CREAM)
	draw_rect(Rect2(-6,-4,5,7),Color("90617C"))
	for row in [-3,0,3]:
		draw_line(Vector2(0,row),Vector2(5,row),Color("534153"))
	draw_set_transform(Vector2.ZERO)
	_furniture(MEMORIAL,Color("625260"),Color("BE9991"))
	draw_set_transform(Vector2(224,-164))
	_furniture(Rect2(130,465,17,21),Color("E7C08C"),CREAM)
	draw_rect(Rect2(132,467,13,16),Color("455076"))
	for x in [135,141]:
		draw_circle(Vector2(x,474),3,Color("FFD5B9"))
		draw_rect(Rect2(x-2,477,5,6),MINT if x==135 else PINK)
	_tape(Vector2(116,494),true)
	draw_circle(Vector2(113,477),10,Color("23283C"))
	draw_circle(Vector2(112,475),9,Color("6AA4A4"))
	for i in 5:
		var bud := Vector2(112,469)+Vector2.from_angle(i*2.4)*9
		draw_line(Vector2(112,477),bud,Color("49786B"),2)
		for j in 4:
			draw_circle(bud+Vector2.from_angle(j*PI/2)*2,2,CREAM)
		draw_circle(bud,1.5,Color("EBB960"))
	draw_set_transform(Vector2.ZERO)
	for y in range(290,346,14):
		_draw_poly([Vector2(308,y),Vector2(308,y+9),Vector2(466,y+16),Vector2(466,y)],Color("90F5E71A"))
	_pool(Vector2(332,306),104,Color("91E8ED55"))

func _tape(p: Vector2,star: bool) -> void:
	_furniture(Rect2(p,Vector2(21,13)),Color("231C31"),Color("887B99"))
	draw_rect(Rect2(p+Vector2(2,2),Vector2(17,7)),Color("B38CA4"))
	for x in [5,16]:
		draw_circle(p+Vector2(x,6),2,WALL)
	if star:
		for i in 5:
			draw_line(p+Vector2(10,6),p+Vector2(10,6)+Vector2.from_angle(i*TAU/5-PI/2)*4,CREAM,2)

func _sister_frame() -> void:
	draw_rect(Rect2(293,286,13,64),Color("10162B"))
	for y in range(290,346,14):
		draw_rect(Rect2(296,y,7,10),Color("7CBCCB"))
		draw_rect(Rect2(301,y,2,10),Color("CAFFF2"))
	draw_rect(Rect2(488,214,12,80),Color("433548"))
	_furniture(Rect2(480,134,8,80),Color("624E60"),Color("BD9D9A"))
	draw_circle(Vector2(479,144),3,Color("F4C38B"))

func _cabinet() -> void:
	_furniture(CABINET,Color("354155"),Color("93A9BE"))
	draw_rect(CABINET.grow(-4),Color("101528"))
	draw_set_transform(Vector2(0,-10))
	draw_rect(Rect2(522,507,64,2),MINT)
	_pool(Vector2(556,510),38,Color("79F1EF35"))
	_furniture(Rect2(520,510,9,32),Color("44566C"),Color("A2C0C9"))
	draw_rect(Rect2(523,520,2,9),Color("192838"))
	var steel := Color("ADBBC9")
	draw_line(Vector2(533,518),Vector2(544,514),Color("C07F61"),5)
	draw_rect(Rect2(543,512,37,3),steel)
	draw_rect(Rect2(551,515,14,2),Color("956969"))
	draw_rect(Rect2(533,523,20,5),steel)
	draw_rect(Rect2(552,524,6,2),steel)
	draw_rect(Rect2(535,528,4,6),Color("826B7E"))
	draw_rect(Rect2(546,528,4,7),steel)
	draw_rect(Rect2(564,523,16,4),steel)
	draw_rect(Rect2(564,527,5,6),Color("AE7880"))
	draw_line(Vector2(533,539),Vector2(560,537),Color("C4AAC0"),2)
	draw_circle(Vector2(559,537),3,Color("EE8B98"))
	for x in [569,579]:
		draw_rect(Rect2(x,535,8,6),Color("B16B48"))
		draw_rect(Rect2(x,535,8,2),Color("FFD493"))
	draw_set_transform(Vector2.ZERO)
