extends RefCounted
# Facing is local +X. The apartment and club also draw in this space.
const OUT := Color("140F21")
const WHITE := Color("FFF2E3")
const BERRY := Color("F82F72")
const SKIN := Color("FFAD89")
const MINT := Color("76E9D7")
const FONT := preload("res://assets/pink_step/russoone.ttf")
const HAIR := Color("181520")
const GAUZE := Color("C9C0BA")
const RED := Color("A61224")
const SEAM := Color("08070C")
const RIM := Color("9D999E")

# Keep the parting, fringe and plaster readable at 640x360. Never reset
# the caller's transform here (the apartment draws Rin on its own canvas).
static func _bob(c: CanvasItem,p: Vector2) -> void:
	c.draw_circle(p,12,SEAM)
	c.draw_circle(p+Vector2(3,0),9,Color("BAA5A1"))
	c.draw_line(p+Vector2(10,-6),p+Vector2(11,5),Color("DDCDC1"),2)
	var locks := PackedVector2Array([
		p+Vector2(-13,-5),p+Vector2(-8,-11),p+Vector2(0,-12),p+Vector2(12,-10),
		p+Vector2(7,-8),p+Vector2(13,-6),p+Vector2(7,-5),p+Vector2(10,-2),
		p+Vector2(6,-3),p+Vector2(11,1),p+Vector2(7,2),p+Vector2(9,6),
		p+Vector2(13,9),p+Vector2(6,9),p+Vector2(11,12),p+Vector2(0,11),
		p+Vector2(-6,13),p+Vector2(-5,10),p+Vector2(-12,8),p+Vector2(-10,6),
		p+Vector2(-14,4),p+Vector2(-12,1),p+Vector2(-14,-3),p+Vector2(-10,-2)])
	c.draw_polyline(locks,SEAM,2)
	c.draw_colored_polygon(locks,HAIR)
	c.draw_polyline(PackedVector2Array([p+Vector2(-11,-4),p+Vector2(-7,-9),p+Vector2(0,-10),p+Vector2(6,-9)]),Color("615D66"),2)
	c.draw_line(p+Vector2(-8,-8),p+Vector2(-4,-10),RIM,2)
	c.draw_line(p+Vector2(-4,-5),p+Vector2(2,-7),Color("433F4B"),2)
	c.draw_line(p+Vector2(-8,6),p+Vector2(0,9),Color("56515B"),2)
	c.draw_line(p+Vector2(-5,2),p+Vector2(4,1),Color("302E38"),2)
	c.draw_line(p+Vector2(8,1),p+Vector2(5,8),SEAM,6)
	c.draw_line(p+Vector2(8,1),p+Vector2(5,8),Color("CFC7C2"),4)
	c.draw_line(p+Vector2(7,2),p+Vector2(7,4),Color("C6BDB9"),1.2)

static func _wrap(c: CanvasItem,a: Vector2,b: Vector2) -> void:
	var along := a.direction_to(b)
	var across := along.orthogonal()
	c.draw_line(a,b,SEAM,10)
	c.draw_circle(b,5,SEAM)
	c.draw_line(a,b,Color("AAA2A1"),7)
	c.draw_line(a+across,b+across,GAUZE,5)
	c.draw_circle(b,3.9,GAUZE)
	var mid := a.lerp(b,0.42)
	c.draw_line(mid+across*3,mid-across*3+along*2,Color("6F676B"),1.4)
	c.draw_line(mid+along*2+across*3,b-across,RED,2)
	c.draw_circle(a+across,1.9,RED)

static func _coat(c: CanvasItem,tint: Color,edge: Color,stride: float,sheathed: bool,drawn: bool) -> void:
	var hem := Vector2(-19+absf(stride)*2,stride*3)
	var coat := PackedVector2Array([hem+Vector2(-2,-12),Vector2(-10,-15),
		Vector2(2,-17),Vector2(8,-11),Vector2(8,12),Vector2(3,17),Vector2(-11,15),
		hem+Vector2(-2,12),hem+Vector2(0,2),hem+Vector2(4,0),hem+Vector2(0,-2)])
	c.draw_polyline(coat,OUT,3)
	c.draw_colored_polygon(coat,tint)
	var piping := tint.lightened(0.35)
	for s in [-1,1]:
		c.draw_line(hem+Vector2(0,11*s),Vector2(-10,14*s),piping,2.4)
		c.draw_line(hem+Vector2(2,7*s),Vector2(-5,9*s),tint.darkened(0.55),3)
		c.draw_line(Vector2(-11,14*s),Vector2(-3,16*s),edge,2.5)
	c.draw_arc(Vector2(-2,0),13,1.96,4.35,9,RIM,2)
	c.draw_line(hem+Vector2(-1,-10),hem+Vector2(1,-2),piping,2)
	c.draw_line(hem+Vector2(1,2),hem+Vector2(-1,10),piping,2)
	if sheathed:
		var tip := Vector2(-24,22)
		var guard := Vector2(-4,-18)
		var end := guard+Vector2(6,-13)
		c.draw_line(tip,guard,SEAM,7)
		c.draw_line(tip,guard,Color("3E3944"),4)
		c.draw_line(tip+Vector2(1,0),guard+Vector2(1,0),RIM,1.4)
		c.draw_line(tip,tip+Vector2(1,-3),GAUZE,4)
		if not drawn:
			c.draw_line(guard,end,SEAM,7)
			for j in 4:
				var knot := guard.lerp(end,(j+0.65)/4.0)
				c.draw_line(knot-Vector2(2,1),knot+Vector2(2,0),GAUZE,2)
			c.draw_line(guard-Vector2(6,3),guard+Vector2(6,3),SEAM,6)
			c.draw_line(guard-Vector2(6,3),guard+Vector2(6,3),RIM,3)
			c.draw_line(guard-Vector2(4,2),guard+Vector2(1,0),GAUZE,2)

static func segment(c: CanvasItem,a: Vector2,b: Vector2,col: Color,w: float) -> void:
	c.draw_line(a,b,OUT,w+4)
	c.draw_line(a,b,col,w)
	c.draw_circle(b,w*0.48,col)

static func katana(c: CanvasItem) -> void:
	# Foreshortened guard stance, full extension during the cut.
	var tip := Vector2(56,-6)
	var edge := PackedVector2Array([Vector2(7,0),Vector2(35,0),Vector2(49,-2),tip])
	c.draw_polyline(edge,Color("14101E"),6)
	c.draw_polyline(edge,Color("77929F"),4)
	c.draw_polyline(PackedVector2Array([Vector2(8,1),Vector2(35,1),Vector2(49,-1),tip]),Color("D4E5DF"),2)
	c.draw_line(Vector2(-11,0),Vector2(7,0),OUT,7)
	for x in [-10,-6,3]:
		c.draw_line(Vector2(x,-2),Vector2(x+2,2),Color("853F49"),2)
	c.draw_line(Vector2(7,-5),Vector2(7,5),OUT,5)
	c.draw_line(Vector2(7,-5),Vector2(7,5),Color("B68859"),2)
	# Fingers overlap the binding, not the guard.
	c.draw_rect(Rect2(-4,-3,7,6),Color("93736D"))
	c.draw_rect(Rect2(-3,-3,5,3),Color("D2B7A0"))

static func dog(c: CanvasItem,step: float,speed: float,fallen: bool) -> void:
	var coat := Color("231925")
	var tan := Color("D1874F")
	var stride := sin(step*1.35)*minf(speed,1.0)*9
	if GameState.prefs.shadows:
		c.draw_line(Vector2(-15,4),Vector2(22,4),Color("0A06168A"),19)
	for side in [-1,1]:
		for pair in [-1,1]:
			var hip := Vector2(pair*9,side*5)
			var paw := hip+Vector2(pair*(5+side*stride),side*(10 if fallen else 6))
			segment(c,hip,paw,coat,5)
			c.draw_circle(paw,3,tan)
	segment(c,Vector2(-19,0),Vector2(9,0),coat,13)
	c.draw_circle(Vector2(5,0),10,OUT)
	c.draw_circle(Vector2(5,0),8,Color("483343"))
	c.draw_line(Vector2(-19,0),Vector2(-26,2),OUT,4)
	c.draw_line(Vector2(11,-8),Vector2(11,8),Color("FF1336"),5)
	c.draw_circle(Vector2(18,0),8,OUT)
	for side in [-1,1]:
		c.draw_colored_polygon(PackedVector2Array([Vector2(14,3*side),Vector2(12,13*side),Vector2(21,5*side)]),coat)
		c.draw_rect(Rect2(19,side*4-1,4,2),tan)
	c.draw_rect(Rect2(23,-4,8,8),OUT)
	c.draw_rect(Rect2(23,-3,5,6),tan)

static func slash_angle(remaining: float,direction: int) -> float:
	var t := smoothstep(0.0,1.0,1.0-remaining/0.14)
	return deg_to_rad(lerpf(-80,85,t if direction>0 else 1.0-t))

# Pixel layers authored facing down, stored facing +X like the weapon rig.
const CROWN := [
	".......00...0.......",
	".....0011000100.....",
	"...00122321122100...",
	"..0123343211233210..",
	".012445432112344210.",
	".023654321212345320.",
	"01254321223211234210",
	"02342112334321123210",
	"01321123443212112210",
	"01211235532122111210",
	"02112344321123211210",
	"02112332111223212110",
	"01112221111222212110",
	"01011217711212111010",
	"00.01117771121011000",
	"0..011108711100100.0",
	"...010..01010..0....",
	"....0....0.0........"]
const SLEEVE := [
	"...0000.",
	"..012210",
	".0143210",
	"01333210",
	"02422110",
	"01311210",
	"01123210",
	"01232110",
	"00111100",
	".087880.",
	".097770.",
	".087970.",
	"..078870",
	"..098770",
	"...08800",
	"....00.."]
static var _crown: Texture2D
static var _sleeve: Texture2D
static var _other_sleeve: Texture2D

static func _pixels(rows: Array) -> Texture2D:
	var colors := [SEAM,Color("14111f"),Color("211d30"),Color("353048"),Color("504863"),Color("746887"),Color("99889b"),Color("efc4bb"),Color("b8787c"),Color("8e2639")]
	var image := Image.create(rows.size(),rows[0].length(),false,Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].length():
			var index: String = rows[y][x]
			if index!=".":
				image.set_pixel(y,image.get_height()-1-x,colors[int(index)])
	return ImageTexture.create_from_image(image)

static func _hair(c: CanvasItem, at: Vector2) -> void:
	if not _crown:
		_crown = _pixels(CROWN)
	c.draw_texture_rect(_crown,Rect2(at-Vector2(14,15),Vector2(28,30)),false)

static func _resting_rin(c: CanvasItem, coat: Color, edge: Color, stride: float) -> void:
	if not _sleeve:
		_sleeve = _pixels(SLEEVE)
		var mirrored := _sleeve.get_image()
		mirrored.flip_y()
		_other_sleeve = ImageTexture.create_from_image(mirrored)
	_coat(c,coat,edge,stride,true,false)
	for side: int in [-1,1]:
		var origin := Vector2(-9+stride*side*4,side*16-6)
		c.draw_texture_rect(_sleeve if side>0 else _other_sleeve,Rect2(origin,Vector2(28,12)),false,coat.lightened(0.87))
	_hair(c,Vector2(2,roundf(stride)))

static func person(c: CanvasItem,kind: String,jacket: Color,edge: Color,gear: String,step: float,speed: float,recoil: float,swing: float,hit: float,wind: float,swing_dir:=1) -> void:
	var hero := kind=="hero"
	var leader := kind=="boss"
	var gun := gear in ["pistol","smg","shotgun"]
	var angle := c.get_transform().get_rotation()
	var stride := clampf(speed,0,1)*sin(step)
	var shade := Color("110A1EAB")
	var kick := recoil*5
	var torso := Color("221F2A") if hero and jacket==Color("1E1C24") else jacket
	if hit>0.046:
		torso = Color("B37579") if hero else WHITE
	var hand := SKIN if leader else Color("AA6C52")
	if GameState.prefs.shadows and hero:
		var offset := Vector2(2,3).rotated(-angle)
		for side in [-1,1]:
			var foot := offset+Vector2(12*stride*side-3,7*side)
			for radius in [10,13,16]:
				c.draw_circle(foot,radius,Color(0.02,0.01,0.04,0.065))
	elif GameState.prefs.shadows:
		var drop := Vector2(5,7).rotated(-angle)
		c.draw_circle(drop,18,shade)
		c.draw_circle(drop+Vector2(-3,0),14,shade)
		c.draw_line(drop,drop+Vector2(16,-7),shade,9)
	for side in [-1,1]:
		var leg := Vector2(12*stride*side-3,7*side)
		segment(c,Vector2(-6,5*side),leg,HAIR if hero else Color("302642"),9)
		c.draw_rect(Rect2(leg+Vector2(-4,-4),Vector2(12,8)),OUT)
		c.draw_rect(Rect2(leg+Vector2(1,-3),Vector2(6,6)),Color("605B63") if hero else Color("5E5367"))
		if hero:
			c.draw_line(leg+Vector2(4,-3),leg+Vector2(5,3),GAUZE,1.8)
	if hero and gear=="fists":
		_resting_rin(c,torso,edge,stride)
		return
	var lateral := 3*stride
	var reach := 18.0-kick if gun else 12.0+5.0*float(swing>0)
	var arc := clampf(swing*7.14,0.0,1.0)
	var turn := 0.0 if gun else (0.85 if wind>0 else -1.03+1.96*arc if arc>0.0 else 0.21)
	var grip := Vector2(reach,5 if gun else 10).rotated(turn)
	var cutting := hero and gear=="katana" and swing>0
	if hero and gear=="katana" and not cutting:
		turn = -0.46+stride*0.06
		grip = Vector2(15-stride,12+stride)
	if cutting:
		turn = slash_angle(swing,swing_dir)
		grip = Vector2(17,0).rotated(turn)
	var left := Vector2(reach+4,-2) if gun else Vector2(13-lateral,-11)
	if hero:
		_coat(c,torso,edge,stride,true,gear=="katana")
		if not gun:
			left += Vector2(3,-1)
			if gear!="katana":
				grip += Vector2(4,1)
	for side in [-1,1]:
		var shoulder := Vector2(-1,lateral+(18 if kind=="heavy" else 13)*side)
		var elbow := Vector2(7-side*stride*3,side*(16 if not gun else 13))
		if cutting and side>0:
			elbow = Vector2(9,8).rotated(turn*0.68)
		var palm := left if side<0 else grip
		if hero:
			var cuff := elbow.lerp(shoulder,0.12)+Vector2(0,2*side)
			segment(c,shoulder,cuff,torso,11)
			c.draw_line(shoulder+Vector2(0,5*side),cuff+Vector2(2,5*side),RIM,2.4)
			c.draw_line(cuff-Vector2(3,0),cuff+Vector2(1,3*side),torso.lightened(0.42),2)
			_wrap(c,cuff+Vector2(2,0),palm)
			continue
		segment(c,elbow,palm,torso.darkened(0.16),7)
		segment(c,shoulder,elbow,torso,15 if kind=="heavy" else 10)
		c.draw_circle(shoulder,6,torso)
		c.draw_line(shoulder+Vector2(1,-4),shoulder+Vector2(1,4),edge,3.6)
		c.draw_circle(palm,4.9,OUT)
		c.draw_circle(palm,3.5,hand)
	if not hero:
		if kind=="heavy":
			c.draw_rect(Rect2(-16,-20,29,40),OUT)
			c.draw_rect(Rect2(-14,-18,25,36),Color("414059"))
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
				if hero and not cutting:
					c.draw_set_transform(grip,turn,Vector2(0.78,1))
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
	if hero:
		_hair(c,head)
		if wind>0:
			c.draw_arc(Vector2.ZERO,24,-0.8,0.8,11,Color("FFF2A2"),3.5)
		return
	if kind not in ["civilian","sponsor"]:
		for side in [-1,1]:
			c.draw_colored_polygon(PackedVector2Array([Vector2(-9,side*9),Vector2(-4,side*15),Vector2(7,side*10)]),Color("F4E9DE"))
	var hair := Color("E4BA81") if leader else Color("21172D")
	c.draw_circle(head,11.5,OUT)
	c.draw_circle(head+Vector2(2,0),9,hand)
	c.draw_circle(head+Vector2(-1,0),9.7,hair)
	c.draw_line(head+Vector2(-6,-6),head+Vector2(4,-6),edge.darkened(0.31),3.2)
	if kind=="civilian":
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
		c.draw_arc(Vector2.ZERO,24,-0.8,0.8,11,Color("FF594B"),3.5)

static func fallen(c: Node2D,jacket: Color,severed: bool,hero:=false,down:=false) -> void:
	var shade := jacket.darkened(0.18 if down else 0.35)
	var leg := HAIR if hero else Color("352439")
	c.draw_line(Vector2(-24,3),Vector2(22,3),Color("140B20CC"),19)
	segment(c,Vector2(-4,1),Vector2(-16,6),leg,9)
	segment(c,Vector2(-16,6),Vector2(-28,2),leg,7)
	if not severed:
		segment(c,Vector2(-5,-2),Vector2(-23,-11),leg,8)
		segment(c,Vector2(6,-6),Vector2(19,-16),shade,7)
		if hero:
			_wrap(c,Vector2(13,-11),Vector2(22,-17))
		else:
			c.draw_circle(Vector2(19,-16),3,SKIN)
	segment(c,Vector2(6,5),Vector2(0,17),shade,8)
	if hero:
		_coat(c,jacket,RED,0,false,false)
		_wrap(c,Vector2(0,17),Vector2(13,19))
		_bob(c,Vector2(15,1))
	else:
		segment(c,Vector2(0,17),Vector2(13,19),shade,6)
		c.draw_circle(Vector2(13,19),3,SKIN)
		segment(c,Vector2(-7,0),Vector2(9,0),shade,16)
		c.draw_circle(Vector2(17,0),10,OUT)
		c.draw_circle(Vector2(17,2),7,SKIN.darkened(0.25))
		c.draw_circle(Vector2(19,-1),7,Color("231628"))
	if not down:
		c.draw_circle(Vector2(4,-3),6,Color("961126"))
		c.draw_line(Vector2(4,4),Vector2(-8,3),Color("CF1527"),3)
	if severed:
		c.draw_circle(Vector2(7,-9),5,Color("D60F2B"))
		c.draw_circle(Vector2(-10,-6),4,Color("A81424"))

static func sister_memory(c: Node2D,at: Vector2,angle: float,fade: float,remaining: float) -> void:
	# The peach bob and gold star echo the soundcheck portrait.
	var wave := sin(remaining*4.2)
	var glow := Color(MINT,fade*0.68)
	var satin := Color("F9DCD7",fade*0.65)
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
