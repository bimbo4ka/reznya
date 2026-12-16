extends RefCounted
# Facing is local +X. Legs, shoulders, grip and ponytail animate separately.
const OUT := Color("140F21")
const WHITE := Color("FFF2E3")
const BERRY := Color("F82F72")
const SKIN := Color("FFAD89")
const MINT := Color("76E9D7")
const FONT := preload("res://assets/pink_step/russoone.ttf")

static func segment(c: CanvasItem,a: Vector2,b: Vector2,col: Color,w: float) -> void:
	c.draw_line(a,b,OUT,w+4)
	c.draw_line(a,b,col,w)
	c.draw_circle(b,w*0.48,col)

static func katana(c: CanvasItem) -> void:
	var blade := PackedVector2Array([Vector2(8,0),Vector2(34,-1),Vector2(49,-4),Vector2(58,-8)])
	c.draw_polyline(blade,OUT,8)
	c.draw_polyline(blade,MINT,5)
	c.draw_polyline(PackedVector2Array([Vector2(9,1),Vector2(36,0),Vector2(51,-3),Vector2(59,-9)]),WHITE,2)
	segment(c,Vector2(-12,0),Vector2(7,0),Color("42233E"),5)
	for x in [-11,-6,-1,4]:
		c.draw_line(Vector2(x,-2),Vector2(x+2,2),BERRY,2)
	segment(c,Vector2(8,-6),Vector2(8,6),Color("FFC25E"),3)

static func person(c: Node2D,kind: String,jacket: Color,edge: Color,gear: String,step: float,speed: float,recoil: float,swing: float,hit: float,wind: float) -> void:
	var hero := kind=="hero"
	var leader := kind=="boss"
	var gun := gear in ["pistol","smg","shotgun"]
	var angle := c.rotation
	var stride := clampf(speed,0,1)*sin(step)
	var shade := Color("110A1EAB")
	var kick := recoil*5
	var torso := WHITE if hit>0.046 else jacket
	var hand := SKIN if hero or leader else Color("AA6C52")
	if GameState.prefs.shadows:
		var drop := Vector2(5,7).rotated(-angle)
		c.draw_circle(drop,18,shade)
		c.draw_circle(drop+Vector2(-3,0),14,shade)
		c.draw_line(drop,drop+Vector2(16,-7),shade,9)
	for side in [-1,1]:
		var leg := Vector2(12*stride*side-3,7*side)
		segment(c,Vector2(-6,5*side),leg,Color("302642"),9)
		c.draw_rect(Rect2(leg+Vector2(-4,-4),Vector2(12,8)),OUT)
		c.draw_rect(Rect2(leg+Vector2(1,-3),Vector2(6,6)),WHITE if hero else Color("5E5367"))
	var lateral := 3*stride
	var reach := 18.0-kick if gun else 12.0+5.0*float(swing>0)
	var arc := clampf(swing*6.45,0.0,1.0)
	var turn := 0.0 if gun else (0.85 if wind>0 else -1.03+1.96*arc if arc>0.0 else 0.21)
	var grip := Vector2(reach,5 if gun else 10).rotated(turn)
	var left := Vector2(reach+4,-2) if gun else Vector2(13-lateral,-11)
	for side in [-1,1]:
		var shoulder := Vector2(-1,lateral+13*side)
		var elbow := Vector2(7-side*stride*3,side*(16 if not gun else 13))
		var palm := left if side<0 else grip
		segment(c,elbow,palm,torso.darkened(0.16),7)
		segment(c,shoulder,elbow,torso,10)
		c.draw_circle(shoulder,6,torso)
		c.draw_line(shoulder+Vector2(1,-4),shoulder+Vector2(1,4),edge,3.6)
		c.draw_circle(palm,4.9,OUT)
		c.draw_circle(palm,3.5,hand)
	c.draw_rect(Rect2(-12,-14,23,28),OUT)
	c.draw_rect(Rect2(-10,-12,18,24),torso)
	c.draw_rect(Rect2(-10,-12,5,24),torso.darkened(0.32))
	c.draw_rect(Rect2(-12,-9,3,17),edge)
	if leader:
		c.draw_line(Vector2(-7,-16),Vector2(9,-16),Color("FFE58F"),4)
		c.draw_line(Vector2(-7,16),Vector2(9,16),Color("FFE58F"),4)
	if gear!="fists":
		c.draw_set_transform(grip,turn)
		match gear:
			"katana":
				katana(c)
			"mirror_shard":
				c.draw_colored_polygon(PackedVector2Array([Vector2(-2,-4),Vector2(23,-10),Vector2(7,3)]),OUT)
				c.draw_colored_polygon(PackedVector2Array([Vector2(0,-3),Vector2(21,-9),Vector2(6,1)]),MINT)
			"mic_stand":
				c.draw_line(Vector2(-6,4),Vector2(24,-12),OUT,7)
				c.draw_line(Vector2(-6,4),Vector2(24,-12),Color("BAB3D0"),3)
				c.draw_circle(Vector2(24,-12),5,OUT)
				c.draw_circle(Vector2(24,-12),3,BERRY)
			"bottle":
				segment(c,Vector2(3,0),Vector2(17,0),Color("48B3AC"),8)
				c.draw_rect(Rect2(6,-5,6,10),WHITE)
			_:
				var w := 13.0 if gear=="pistol" else 26.0 if gear=="shotgun" else 19.0
				c.draw_rect(Rect2(-6,-9,w+9,10),OUT)
				c.draw_rect(Rect2(-4,-7,w+5,4),Color("BBACBA"))
				c.draw_rect(Rect2(w-2,-8,5,7),Color("463950"))
				if gear!="pistol":
					c.draw_rect(Rect2(3,-9,10,8),Color("894747") if gear=="shotgun" else Color("61526D"))
					c.draw_rect(Rect2(13,-9,3,8),edge)
		c.draw_set_transform(Vector2.ZERO)
	var head := Vector2(1-kick*0.53,0.5*stride)
	var hair := Color("31122D") if hero else Color("E4BA81") if leader else Color("21172D")
	c.draw_circle(head,11.5,OUT)
	c.draw_circle(head+Vector2(2,0),9,hand)
	c.draw_circle(head+Vector2(-1,0),9.7,hair)
	c.draw_line(head+Vector2(-6,-6),head+Vector2(4,-6),Color("682446") if hero else edge.darkened(0.31),3.2)
	if hero:
		var tail := Vector2(-27+absf(stride)*4,5+stride*4)
		c.draw_line(Vector2(-6,0),tail,OUT,11)
		c.draw_line(Vector2(-6,0),tail,hair,7)
		c.draw_line(Vector2(-7,-1),tail-Vector2(0,3),Color("90204B"),2.4)
		c.draw_line(Vector2(-14,-5),Vector2(-12,5),BERRY,5)
		c.draw_line(Vector2(-12,3),Vector2(-24,13+stride*2),BERRY,3)
		c.draw_rect(Rect2(-6,6,5,4),Color("FFDE74"))
		c.draw_line(Vector2(9,-7),Vector2(10,4),MINT,2)
	elif kind=="civilian":
		c.draw_circle(head,9,Color("76455A"))
		c.draw_line(Vector2(-4,-8),Vector2(-4,8),edge,3)
	elif kind=="sponsor":
		c.draw_circle(head,13,WHITE)
		c.draw_circle(head,9.4,Color("BD8355"))
		c.draw_rect(Rect2(-7,-6,12,12),Color("FFDA98"))
	elif kind=="hunter":
		c.draw_line(Vector2(-12,0),Vector2(9,0),Color("EF3261"),5)
	else:
		c.draw_rect(Rect2(5,-8,5,16),OUT)
		c.draw_rect(Rect2(7,-7,3,13),edge)
		if leader:
			var n := GameState.run.chapter
			if n in [2,5]:
				for side in [-1,1]:
					c.draw_circle(Vector2(-1,10*side),5,OUT)
					c.draw_circle(Vector2(-1,10*side),3,Color("67EDDB") if n==5 else BERRY)
				c.draw_line(Vector2(-2,-9),Vector2(-2,9),OUT,4)
			elif n==6:
				c.draw_circle(head,9,Color("D9D7E4"))
				c.draw_rect(Rect2(-4,-5,3,10),Color("6B6074"))
			elif n==4:
				c.draw_arc(head,11,1.2,5.1,19,WHITE,3.5)
	if wind>0:
		c.draw_arc(Vector2.ZERO,24,-0.8,0.8,11,Color("FFF2A2") if hero else Color("FF594B"),3.5)

static func fallen(c: Node2D,jacket: Color,severed: bool,hero:=false,down:=false) -> void:
	var shade := jacket.darkened(0.18 if down else 0.35)
	var leg := Color("352439")
	c.draw_line(Vector2(-24,3),Vector2(22,3),Color("140B20CC"),19)
	segment(c,Vector2(-4,1),Vector2(-16,6),leg,9)
	segment(c,Vector2(-16,6),Vector2(-28,2),leg,7)
	if not severed:
		segment(c,Vector2(-5,-2),Vector2(-23,-11),leg,8)
		segment(c,Vector2(6,-6),Vector2(19,-16),shade,7)
		c.draw_circle(Vector2(19,-16),3,SKIN)
	segment(c,Vector2(6,5),Vector2(0,17),shade,8)
	segment(c,Vector2(0,17),Vector2(13,19),shade,6)
	c.draw_circle(Vector2(13,19),3,SKIN)
	segment(c,Vector2(-7,0),Vector2(9,0),shade,16)
	c.draw_circle(Vector2(17,0),10,OUT)
	c.draw_circle(Vector2(17,2),7,SKIN.darkened(0.25))
	c.draw_circle(Vector2(19,-1),7,Color("411831") if hero else Color("231628"))
	if not down:
		c.draw_circle(Vector2(4,-3),6,Color("961126"))
		c.draw_line(Vector2(4,4),Vector2(-8,3),Color("CF1527"),3)
	if severed:
		c.draw_circle(Vector2(7,-9),5,Color("D60F2B"))
		c.draw_circle(Vector2(-10,-6),4,Color("A81424"))

static func sister_memory(c: Node2D,at: Vector2,angle: float,fade: float,remaining: float) -> void:
	# The peach bob, gold star and long ribbon echo the soundcheck portrait.
	var wave := sin(remaining*4.2)
	var glow := Color(MINT,fade*0.68)
	var satin := Color("F9DCD7",fade*0.65)
	var ribbon := Color("FF4688",fade*0.9)
	c.draw_set_transform(at+Vector2.UP*wave*2.0,angle)
	for i in 3:
		c.draw_circle(Vector2.ZERO,24+i*7,Color(MINT,0.038*fade))
	for side in [-1,1]:
		var elbow := Vector2(8,side*19)
		var wrist := Vector2(19+wave*2,side*13)
		var arm := PackedVector2Array([Vector2(-1,side*13),elbow,wrist])
		c.draw_polyline(arm,glow,10)
		c.draw_polyline(arm,satin,5)
		c.draw_circle(wrist,3.8,satin)
		c.draw_line(Vector2(-9,side*6),Vector2(-18,side*9),glow,7)
	c.draw_rect(Rect2(-13,-14,22,28),glow)
	c.draw_rect(Rect2(-10,-12,16,24),Color("275666",fade*0.6))
	c.draw_circle(Vector2(1,0),12,satin)
	c.draw_circle(Vector2(-2,0),11,Color("E66C79",fade*0.72))
	c.draw_arc(Vector2(-1,0),11.5,0.5,5.9,15,Color("FFB187",fade*0.88),3.0)
	c.draw_line(Vector2(-8,-5),Vector2(-3,6),Color("FFC393",fade*0.59),2)
	c.draw_polyline(PackedVector2Array([Vector2(-8,8),Vector2(-20,17),Vector2(-32,14+4*wave)]),ribbon,3)
	c.draw_line(Vector2(-9,8),Vector2(-26,5+wave*4),ribbon,3)
	var star := PackedVector2Array()
	for i in 10:
		star.append(Vector2(4,-10)+Vector2.UP.rotated(i*TAU/10)*(6.0 if i%2==0 else 2.8))
	c.draw_colored_polygon(star,Color("FFE396",fade))
	c.draw_set_transform(Vector2.ZERO)

static func memory_ripple(c: Node2D,at: Vector2,progress: float) -> void:
	var opacity := 1.0-progress
	for i in 2:
		var tint := Color(MINT if i==0 else BERRY,opacity*0.69)
		c.draw_arc(at,11.0+progress*(46.0-i*14.0),0,TAU,32,tint,2.4)
	for i in 14:
		var axis := Vector2.from_angle(2.4*i)
		var point := at+axis*(8.0+(37.0+i*2.5)*progress)
		var width := Vector2(4.0+(i%3)*3,0)*opacity
		c.draw_line(point-width,point+width,Color(WHITE if i%3==0 else BERRY if i%2 else MINT,opacity),2)

static func badge(c: CanvasItem,s: String,angle: float) -> void:
	c.draw_set_transform(Vector2(0,-33).rotated(-angle),-angle)
	c.draw_rect(Rect2(-9,-11,18,21),OUT)
	c.draw_rect(Rect2(-7,-9,14,17),BERRY if s=="!" else Color("FFD072"))
	c.draw_string(FONT,Vector2(-7,6),s,HORIZONTAL_ALIGNMENT_CENTER,14,16,WHITE if s=="!" else OUT)
	c.draw_set_transform(Vector2.ZERO)
