extends Node2D

const Ink := preload("res://scripts/entities/character_ink.gd")
const Fixtures := preload("res://scripts/world/fixtures.gd")
const RunData := preload("res://scripts/pink_step/run.gd")
const BOUNDS := Rect2(60,82,990,500)
const MINT := Color("7CE8D5")
const PINK := Color("E0218A")
const CREAM := Color("FFECDB")
const WALL := Color("201629")
const WALL_TRIM := Color("F4A6C1")
const SHADOW := Color("0D08175B")

# Windows and doors stay solid to movement; their drawings remain open and readable.
const EXTERIOR_COLLISIONS := [
	Rect2(60,82,480,20),Rect2(750,82,300,20),Rect2(60,102,20,460),Rect2(1030,102,20,460),
	Rect2(60,562,540,20),Rect2(688,562,362,20),Rect2(540,82,210,20),Rect2(600,562,88,20)
]
const PARTITION_COLLISIONS := [
	Rect2(276,102,14,128),Rect2(276,310,14,252),
	Rect2(458,102,14,124),Rect2(458,310,14,68),Rect2(458,462,14,100),
	Rect2(290,346,168,14),
	Rect2(814,102,14,82),Rect2(814,268,14,110),Rect2(814,462,14,100),
	Rect2(828,346,202,14)
]
const SISTER_BED := Rect2(96,126,108,78)
const MEMORIAL := Rect2(96,458,58,58)
const BOX := Rect2(210,486,38,30)
const CABINET := Rect2(516,502,78,44)
const FURNITURE_COLLISIONS := [
	Rect2(302,122,134,98),Rect2(548,118,196,66),Rect2(624,192,44,32),Rect2(598,294,96,44),
	Rect2(304,444,128,98),Rect2(304,368,72,30),Rect2(726,516,68,32),
	Rect2(842,114,112,38),Rect2(966,114,48,56),Rect2(944,214,72,84),
	Rect2(876,370,56,38),Rect2(964,372,46,52),Rect2(912,484,104,62),
	SISTER_BED, MEMORIAL, BOX, CABINET, Rect2(876,432,56,32), Rect2(84,248,14,114),
	Rect2(212,239,34,13),Rect2(246,230,38,12),
	Rect2(486,111,36,36),Rect2(306,301,36,34),Rect2(388,368,64,24)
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
	_kitchen_details()
	_bath_details()
	_sister_room()
	_cabinet()
	_draw_walls()
	_sister_frame()
	_night_light()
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
				for k in 6:
					var v := Vector2.from_angle(k*TAU/6)
					draw_line(vent+v*6,vent+v*26+v.orthogonal()*6,Color("292441"),10)
				draw_circle(vent,6,Color("484059"))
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
	_curb()

func _draw_floors() -> void:
	draw_rect(Rect2(80,102,950,460),Color("302437"))
	# Plank variation and fine seams follow venue_art's warm dark parquet.
	for row in range(0,460,18):
		var y := 102+row
		var cursor := 80-_rng.randi_range(0,68)
		while cursor<1030:
			var width := 80+int((cursor+row*3)%77)
			var plank := Rect2(cursor,y,width-2,16).intersection(Rect2(80,102,950,460))
			if plank.has_area():
				var tone: Color = [Color("302437"),Color("382A3C"),Color("34283A"),Color("3B2C40")][posmod(int(cursor/17+row/18),4)]
				draw_rect(plank,tone)
				draw_line(plank.position,Vector2(plank.end.x,plank.position.y),Color("130D1E62"),1.5)
			cursor += width
	# Bathroom's cold checker tile is distinct from the wood floor.
	draw_rect(Rect2(828,358,202,204),Color("263543"))
	for y in range(360,560,24):
		for x in range(830,1030,24):
			var tile := Rect2(x,y,22,22).intersection(Rect2(828,358,202,204))
			var checker := (int((x-830)/24)+int((y-360)/24))%2==0
			draw_rect(tile,Color("425969") if checker else Color("263846"))
			draw_rect(tile,Color("110C204D"),false,1)
	_hall()
	_rug()

func _hall() -> void:
	# A continuous U-shaped passage with two branches to the desk.
	var stone := Color("242439")
	var joint := Color("252436")
	for area in [Rect2(472,160,56,232),Rect2(766,160,48,232),
			Rect2(472,392,342,90),Rect2(592,482,104,80)]:
		draw_rect(area,joint)
		for y in range(int(area.position.y),int(area.end.y),30):
			var width := int(area.size.x/roundf(area.size.x/50.0))
			for x in range(int(area.position.x),int(area.end.x),width):
				var tile := Rect2(x,y,width-2,28).intersection(area)
				draw_rect(tile,stone.lightened(_rng.randf_range(0.01,0.055)))
	# Brass inlay follows the inside corners of the open lounge.
	var brass := Color("B78265")
	draw_polyline(PackedVector2Array([Vector2(526,162),Vector2(526,394),Vector2(768,394),Vector2(768,162)]),brass,2)
	# Woven runner between the two lower doors.
	for inset in [0,4,8]:
		draw_rect(Rect2(506,408,276,56).grow(-inset),[Color("431F39"),Color("AD5A61"),Color("692844")][inset/4])
	for x in range(536,770,24):
		draw_polyline(PackedVector2Array([Vector2(x-10,436),Vector2(x,424),Vector2(x+10,436),Vector2(x,448),Vector2(x-10,436)]),Color("AD5261"),2)
		draw_rect(Rect2(x-2,434,4,4),Color("F39E7D"))
	for x in [458,814]:
		for y in [226 if x==458 else 184,378]:
			var tint := Color("FF976E") if x==458 else MINT
			draw_rect(Rect2(x,y,14,84),Color("45364A"))
			draw_rect(Rect2(x+6,y,2,84),Color(tint,0.35))
			for end in [y,y+84]:
				draw_rect(Rect2(x-2,end-3,18,6),Color("191325"))
				draw_rect(Rect2(x+2,end-2,10,4),tint)
				_pool(Vector2(x+7,end),48,Color(tint,0.32))
	for x in [472,696]:
		draw_rect(Rect2(x,480,118,2),brass)
	for x in [592,694]:
		draw_rect(Rect2(x,482,2,80),brass)

func _draw_window() -> void:
	draw_rect(Rect2(540,82,210,20),Color("16142C"))

func _draw_lighting() -> void:
	_pool(Vector2(374,180),120,Color("EE86AB",0.10))
	_pool(Vector2(670,170),105,Color("FFD274",0.08))
	_pool(Vector2(902,151),94,Color("7CE8D5",0.07))
	_pool(Vector2(902,398),84,Color("7CE8D5",0.055))
	_pool(Vector2(368,480),92,Color("E0218A",0.06))

func _draw_furniture() -> void:
	_bedroom()
	# Living room desk through the shared fixture system, notebook, pages and warm lamp.
	_fixture(Rect2(548,118,196,66),"СТОЛ",Color("60423C"))
	draw_rect(Rect2(578,130,60,37),Color("EAD8C8")); draw_rect(Rect2(581,133,26,31),Color("FFF0D8")); draw_rect(Rect2(609,133,26,31),Color("F3E0CB"))
	for i in 5: draw_line(Vector2(584,139+i*4),Vector2(602,139+i*4),Color("8A6974"),1); draw_line(Vector2(612,139+i*4),Vector2(630,139+i*4),Color("8A6974"),1)
	_furniture(Rect2(624,192,44,32),Color("433647"),Color("806477")); draw_rect(Rect2(630,196,32,14),Color("644758")); draw_rect(Rect2(632,210,6,9),Color("211B29")); draw_rect(Rect2(660,210,6,9),Color("211B29"))
	_furniture(FURNITURE_COLLISIONS[3],Color("61413A"),Color("B27A59"))
	_cassette_recorder(FURNITURE_COLLISIONS[3].get_center())
	_wardrobe()
	# Kitchen bar, fridge, rotary phone, answer-machine LED and cord.
	_fixture(Rect2(842,114,112,38),"КОФЕ",Color("48515A"))
	_furniture(Rect2(966,114,48,56),Color("53606A"),Color("BDC2B8")); draw_rect(Rect2(972,120,36,43),Color("82909A")); draw_line(Vector2(972,141),Vector2(1008,141),Color("34414B"),1)
	for i in 3: draw_circle(Vector2(978+i*8,126),2,Color("FFD274") if i%2 else PINK)
	_furniture(Rect2(944,214,72,84),Color("51343E"),Color("A96769")); draw_rect(Rect2(950,220,60,72),Color("70434B"))
	_phone()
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
	var target: Vector2 = {"closet":Vector2(368,493),"phone":Vector2(980,255),"journal":Vector2(646,150),"play":Vector2(644,548)}.get(interaction_zone,Vector2.ZERO)
	var pulse := 1.0+sin(room_time*4.5)*1.5
	_effects.draw_arc(target,20+pulse,0,TAU,32,Color(MINT,0.42),1.5)
	_effects.draw_arc(target,25+pulse,0,TAU,32,Color(PINK,0.25),1)

func _draw_rin() -> void:
	var palette: Array = RunData.LOOKS[hero_look]
	draw_set_transform(hero_position,hero_facing.angle())
	Ink.person(self,"hero",Color(palette[1]),Color(palette[2]),"fists",_step,hero_motion.length(),0,0,0,0)
	draw_set_transform(Vector2.ZERO)

func _cassette_recorder(center: Vector2) -> void:
	# One local unit per texel of the cached 640 x 360 backdrop.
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
		var at := mid+along*minf(span*0.5-32,74); draw_line(at-along*24,at+along*24,edge.darkened(0.5),8); draw_line(at-along*20,at+along*20,edge,2.5)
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
	draw_set_transform(Vector2(116,193))
	_furniture(Rect2(226,110,56,34),Color("342045"),Color("BC759B"))
	draw_circle(Vector2(254,126),12,Color("FF536C"))
	for i in 3:
		draw_rect(Rect2(238,126+i*4,32,2),Color("73265C"))
	_draw_poly([Vector2(228,140),Vector2(240,128),Vector2(248,136),Vector2(268,122),Vector2(280,140)],Color("16132A"))
	draw_set_transform(Vector2.ZERO)
	_furniture(FURNITURE_COLLISIONS[0],Color("844250"),Color("E59677"))
	draw_set_transform(Vector2(76,-28))
	for y in [154,160,240]:
		draw_rect(Rect2(228,y,130,4),Color("482437"))
	draw_rect(Rect2(232,164,122,72),Color("E6BEB8"))
	for i in 2:
		draw_set_transform(Vector2(340+i*58,152-i*2),0.07 if i==0 else -0.07)
		_furniture(Rect2(-24,-12,48,24),Color("F9DCD1"),CREAM)
		draw_line(Vector2(-20,8),Vector2(20,8),Color("CE96AC"),4)
		for side in [-1,1]:
			draw_line(Vector2(21*side,-8),Vector2(14*side,-4),Color("DBACBD"),2)
	draw_set_transform(Vector2(76,-28))
	draw_rect(Rect2(232,192,122,46),Color("A52759"))
	_draw_poly([Vector2(232,198),Vector2(266,194),Vector2(314,204),Vector2(354,190),Vector2(354,224),Vector2(322,230),Vector2(232,226)],Color("D64168"))
	draw_polyline(PackedVector2Array([Vector2(232,194),Vector2(274,190),Vector2(314,200),Vector2(354,188)]),Color("FF9293"),8)
	for x in [246,284,326]:
		_draw_poly([Vector2(x,230),Vector2(x+8,204),Vector2(x+6,234)],Color("891D4C"))
	for x in [280,298]:
		_ellipse(Rect2(x,260,12,24),Color("201329"))
		_ellipse(Rect2(x,260,12,14),Color("E75C76"))
	draw_set_transform(Vector2.ZERO)
	_furniture(Rect2(306,301,36,34),Color("734153"),Color("BA7958"))
	_lamp(Vector2(324,317))
	_plant(Vector2(504,129))
	# Flat vinyl sleeve and a half exposed record.
	draw_circle(Vector2(410,298),21,Color("130F23"))
	draw_arc(Vector2(410,298),16,0,TAU,24,Color("49405A"),2)
	draw_circle(Vector2(410,298),7,Color("FF667C"))
	draw_set_transform(Vector2(392,284),0.21)
	draw_rect(Rect2(-4,0,38,40),Color("CA5B76"))
	draw_rect(Rect2(0,4,30,26),Color("402046"))
	draw_circle(Vector2(14,16),9,Color("FFB761"))
	draw_rect(Rect2(0,34,18,2),CREAM)
	draw_set_transform(Vector2.ZERO)

func _wardrobe() -> void:
	_fixture(FURNITURE_COLLISIONS[4],"ГАРДЕРОБ",Color("523649"))
	draw_rect(Rect2(310,450,116,86),Color("1B1227"))
	draw_line(Vector2(312,460),Vector2(424,460),Color("C29189"),3)
	var colors := [Color("39ACAF"),Color("E4A036"),Color("564477"),Color("FF387B")]
	for i in 4:
		draw_set_transform(Vector2(328+26*i,464),0)
		var fabric: Color = colors[i]
		var hem := 46+(i%2)*8
		draw_arc(Vector2(0,-2),4,PI,TAU*1.25,10,CREAM,2)
		var shape := PackedVector2Array([Vector2(-6,4),Vector2(6,4),Vector2(16,10),Vector2(20,38),Vector2(12,40),Vector2(10,26),Vector2(10,hem),Vector2(-10,hem),Vector2(-10,26),Vector2(-14,40),Vector2(-20,38),Vector2(-16,10)])
		draw_polyline(shape,Color("140D24"),4)
		draw_colored_polygon(shape,fabric)
		draw_line(Vector2(0,10),Vector2(0,hem),fabric.darkened(0.55),2)
		draw_line(Vector2(-8,hem-4),Vector2(8,hem-4),fabric.darkened(0.32),4)
		draw_polyline(PackedVector2Array([Vector2(-8,6),Vector2(0,16),Vector2(8,6)]),fabric.lightened(0.43),4)
		draw_line(Vector2(-14,12),Vector2(-16,30),fabric.lightened(0.3),2)
	draw_set_transform(Vector2.ZERO)
	_fixture(FURNITURE_COLLISIONS[5],"ЛАВКА",Color("52404A"))
	for x in [322,344,378,400]:
		_furniture(Rect2(x,542,14,14),Color("37253F"),Color("FD6098"))
		draw_rect(Rect2(x+2,551,10,4),CREAM)
	_furniture(Rect2(388,368,64,24),Color("446284"),Color("9DCED4"))
	for x in [396,408,432]:
		draw_line(Vector2(x,390),Vector2(x+14,370),Color("A6F5ED",0.6),4)
	_pool(Vector2(370,474),88,Color("F22A87",0.24))

func _night_light() -> void:
	for i in 10:
		var x := 546+i*20
		var tint := Color("FF318B") if i<5 else Color("49E5EF")
		for y in [88,92,96]:
			draw_rect(Rect2(x,y,18,2),tint)
		_pool(Vector2(x,96),94,Color(tint,0.12))
		var bulb := Vector2(x,82+8*sin(i*0.68))
		draw_line(bulb,bulb+Vector2(20,8*(sin((i+1)*0.68)-sin(i*0.68))),Color("251628"),2)
		draw_circle(bulb,3,Color("FFDC91"))
		_pool(bulb,14,Color("FFA047",0.46))
	for i in 5:
		var x := 548+i*38
		var shade := Color("FF238F",0.105) if i<3 else Color("46FFF3",0.095)
		_draw_poly([Vector2(x,102),Vector2(x+16,102),Vector2(x+94,242),Vector2(x+68,242)],shade)
	_pool(Vector2(966,428),154,Color("1CCDEB",0.28))
	_pool(Vector2(912,144),128,Color("50FFDD",0.23))
	_pool(Vector2(383,184),110,Color("FF317A",0.26))
	_pool(Vector2(644,562),92,Color("3BE9D3",0.29))
	_lamp(Vector2(716,142))

func _rug() -> void:
	var r := Rect2(536,242,224,138)
	draw_rect(r,Color("822250"))
	draw_rect(r.grow(-4),Color("E37675"),false,2)
	draw_rect(r.grow(-14),Color("3C1F49"))
	draw_rect(r.grow(-16),Color("D35475"),false,2)
	for x in range(546,756,12):
		for y in [252,370]:
			draw_arc(Vector2(x,y),4,0,TAU,4,Color("FFAE84"),2)
	for side in [-1,1]:
		for y in range(246,380,6):
			draw_line(Vector2(648+112*side,y),Vector2(648+118*side,y),Color("BC6B78"),2)
		for y in [274,346]:
			draw_arc(Vector2(648+78*side,y),10,0,TAU,4,Color("DA5778"),3)
	for size in [42,48]:
		draw_polyline(PackedVector2Array([Vector2(548,312),Vector2(648,312-size),Vector2(748,312),Vector2(648,312+size),Vector2(548,312)]),Color("A33462"),2)

func _phone() -> void:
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

func _curb() -> void:
	for x in range(0,1280,52):
		draw_rect(Rect2(x,586,50,48),Color("40354B"),false,2)
	for x in [146,432,644,962,1124]:
		var color := MINT if x>700 or x==432 else PINK
		_pool(Vector2(x,620),104,Color(color,0.2))
		for i in 26:
			draw_rect(Rect2(x+_rng.randi_range(-40,40),_rng.randi_range(586,714),_rng.randi_range(4,38),2),Color(color,_rng.randf_range(0.06,0.34)))
	for i in 4:
		draw_rect(Rect2(594-i*4,584+i*10,100+i*8,10),Color("493447"))
		draw_rect(Rect2(594-i*4,584+i*10,100+i*8,2),Color("B37775"))
	for x in [582,706]:
		_pool(Vector2(x,596),62,Color("FFA34B",0.58))
		draw_circle(Vector2(x,596),5,Color("FFDB93"))
	# Coupe, viewed from the roof.
	draw_set_transform(Vector2(862,634),0)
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
	# Two burners, a steel kettle and a folded tea towel.
	draw_rect(Rect2(848,118,60,28),Color("201C30"))
	for x in [862,892]:
		draw_arc(Vector2(x,132),10,0,TAU,16,Color("9E5963"),2)
		draw_arc(Vector2(x,132),6,0,TAU,16,Color("EC745D"),2)
	draw_circle(Vector2(892,132),10,Color("A8CCC5"))
	draw_line(Vector2(882,130),Vector2(878,124),CREAM,4)
	draw_line(Vector2(884,132),Vector2(900,132),Color("24213A"),4)
	draw_rect(Rect2(916,132,22,26),Color("F9A27A"))
	for x in [920,926,932]:
		draw_rect(Rect2(x,132,2,26),Color("AF4960"))
	draw_rect(Rect2(974,144,6,14),Color("3D3149"))
	draw_rect(Rect2(986,138,16,20),CREAM)
	draw_rect(Rect2(988,140,12,12),Color("A85377"))
	draw_circle(Vector2(994,138),3,PINK)
	# Ribbed kitchen runner.
	draw_rect(Rect2(850,172,102,36),Color("22404C"))
	for x in range(854,952,8):
		draw_rect(Rect2(x,174,4,32),Color("326067"))
	for y in [176,202]:
		draw_rect(Rect2(850,y,102,2),Color("769392"))

func _bath_details() -> void:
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
	draw_rect(Rect2(844,492,50,48),Color("42698A"))
	for y in [496,502,528,534]:
		draw_rect(Rect2(846,y,46,2),Color("8EB7CA"))
	draw_line(Vector2(882,372),Vector2(926,372),Color("D4FFEA"),4)
	_pool(Vector2(904,374),60,Color("8EFFF9",0.3))

func _sister_room() -> void:
	var floor_area := Rect2(80,102,196,460)
	draw_rect(floor_area,Color("222436"))
	for row in 26:
		for col in 4:
			var r := Rect2(80+col*72-(row%3)*22,102+row*18,71,17).intersection(floor_area)
			if r.has_area():
				draw_rect(r,Color("323548").lightened(0.014*((row+col*3)%4)))
	# A folded cover, one pillow and an unbroken tuck.
	_furniture(SISTER_BED,Color("63505B"),Color("AB8D82"))
	_furniture(SISTER_BED.grow(-5),Color("E1D9BF"),CREAM)
	_furniture(Rect2(106,141,25,48),Color("EEEADA"),Color.WHITE)
	draw_rect(Rect2(136,131,63,68),Color("84B9B2"))
	draw_rect(Rect2(136,131,12,68),Color("C4E4D9"))
	for x in [150,192,195]:
		draw_rect(Rect2(x,132,1,66),Color("628C90"))
	draw_rect(Rect2(136,194,63,5),Color("57868B"))
	# Practice mirror with a narrow brass rail.
	_furniture(Rect2(84,248,14,114),Color("403944"),Color("B79B8A"))
	draw_rect(Rect2(87,251,8,108),Color("72939D"))
	for y in [261,276,324]:
		draw_line(Vector2(87,y),Vector2(94,y+19),Color("DBFFF5A6"),3)
	draw_rect(Rect2(95,254,2,100),Color("D5AE88"))
	_furniture(BOX,Color("977056"),Color("E8BD91"))
	draw_rect(BOX.grow(-3),Color("463039"))
	for x in [208,238]:
		_furniture(Rect2(x,484,12,30),Color("BE956C"),Color("F9D7A6"))
	draw_rect(Rect2(221,509,16,6),Color("E8DFBE"))
	for x in [223,226,228,232]:
		draw_rect(Rect2(x,510,1,4),WALL)
	_tape(Vector2(225,465),false)
	for i in 2:
		draw_set_transform(Vector2(185+i*13,505-i*4),-0.35+i*0.52)
		_ellipse(Rect2(-4,-9,10,23),SHADOW)
		_ellipse(Rect2(-5,-12,10,23),Color("FCE2D6"))
		_ellipse(Rect2(-3,-8,6,12),Color("AB7F88"))
		draw_line(Vector2(-4,-6),Vector2(4,2),CREAM,2)
		draw_line(Vector2(4,-6),Vector2(-4,2),CREAM,2)
	draw_set_transform(Vector2.ZERO)
	for side in [-1,1]:
		_draw_poly([Vector2(184,482),Vector2(184+side*10,477),Vector2(184+side*9,486)],Color("FA85AC"))
	draw_polyline(PackedVector2Array([Vector2(184,482),Vector2(180,490),Vector2(171,492)]),Color("F58DB6"),2)
	_furniture(MEMORIAL,Color("625260"),Color("BE9991"))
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
	for y in range(374,454,16):
		_draw_poly([Vector2(80,y),Vector2(80,y+11),Vector2(259,y+79),Vector2(259,y+60)],Color("90F5E71A"))
	_pool(Vector2(101,421),138,Color("91E8ED55"))

func _tape(p: Vector2,star: bool) -> void:
	_furniture(Rect2(p,Vector2(21,13)),Color("231C31"),Color("887B99"))
	draw_rect(Rect2(p+Vector2(2,2),Vector2(17,7)),Color("B38CA4"))
	for x in [5,16]:
		draw_circle(p+Vector2(x,6),2,WALL)
	if star:
		for i in 5:
			draw_line(p+Vector2(10,6),p+Vector2(10,6)+Vector2.from_angle(i*TAU/5-PI/2)*4,CREAM,2)

func _sister_frame() -> void:
	draw_rect(Rect2(63,370,15,88),Color("10162B"))
	for y in range(374,454,16):
		draw_rect(Rect2(67,y,7,12),Color("7CBCCB"))
		draw_rect(Rect2(72,y,2,12),Color("CAFFF2"))
	draw_rect(Rect2(276,230,14,80),Color("433548"))
	draw_set_transform(Vector2(283,230),-0.26)
	_furniture(Rect2(-70,-4,72,8),Color("624E60"),Color("BD9D9A"))
	draw_circle(Vector2(-61,3),3,Color("F4C38B"))
	draw_set_transform(Vector2.ZERO)

func _cabinet() -> void:
	_furniture(CABINET,Color("354155"),Color("93A9BE"))
	draw_rect(CABINET.grow(-4),Color("101528"))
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
