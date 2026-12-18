extends RefCounted
# Pixel cels use screen axes. One texel is two world units in combat.
const STEP := [0, 3, 5, 4, 0, -3, -5, -4]
const LIFT := [3, 2, 0, 0, 0, 0, 0, 2]
const BOB := [-1, 0, 1, 0, -1, 0, 1, 0]
const SWAY := [0, 1, 1, 2, 0, -1, -1, -2]
const INK := Color("110e19")
const BAND := Color("c9b9ab")
const SKIN := Color("c18a78")
const HAIR := [
	".....1222321.....",
	"...12344544321...",
	"..1345443433431..",
	".134343232232331.",
	".143232222122231.",
	"13423212221212231",
	"13222122212121221",
	"12221212211211221",
	"12211211211111121",
	"12211111111111121",
	"12111111111111121",
	"12111111111111121",
	"12.11111111111.21",
	"1..1.1111111.1..1",
	"...1..1..1..1...."]
const FACE := [
	"22222222222",
	"22333223222",
	"23223222222",
	"32122212212",
	"21bba21a21a",
	"1bbba1aa1aa",
	"aa111aa111a",
	"9a16aaa6199",
	"99aaa9aaa99",
	".9baaaaba9.",
	"..9aa99a9..",
	"...99aa9..."]
const COAT := [
	"....122222221....",
	"..1443222223441..",
	".143234222432341.",
	"13321234443212331",
	"13221223332212231",
	"12212322222321221",
	".121232212232121.",
	"..1233221223321..",
	"..1322321232231..",
	"..1223321233221..",
	".132323212323231.",
	".123222212222321.",
	"13223222122232231",
	"12332221112223321",
	"1322211...1122231",
	".111.........111."]
static var cells := {}

static func _stamp(im: Image, rows: Array, x: int, y: int, colors: Array, flip:=false) -> void:
	for j in rows.size():
		var row: String = rows[j]
		for i in row.length():
			if row[i]!=".":
				im.set_pixel(x+(row.length()-1-i if flip else i),y+j,colors[row[i].hex_to_int()])

static func _cell(kind: String, coat: Color, trim: Color, facing: Vector2, sway: int) -> Texture2D:
	var hero := kind=="hero"
	var key := [kind,coat,trim,facing,sway]
	if cells.has(key):
		return cells[key]
	var im := Image.create(36,36,false,Image.FORMAT_RGBA8)
	var front := facing.y>=0
	var side := int(signf(facing.x))
	var hair := Color("181520") if hero else Color("503245") if kind=="civilian" else Color("302630")
	match kind:
		"manager": hair = Color("7d6359")
		"heavy": hair = Color("242738")
		"sponsor": hair = Color("91807a")
		"boss": hair = Color("ac8a67")
	var colors := [Color.TRANSPARENT,INK,coat,coat.lightened(0.12),coat.lightened(0.28),trim,Color("d7c6ba"),BAND,trim,Color("975c57"),SKIN,Color("e1ac90")]
	_stamp(im,COAT.slice(0,10),10,14,colors)
	_stamp(im,COAT.slice(10,16 if hero else 13),10+sway,24,colors)
	for i in 4:
		im.set_pixel(18,20+i,trim if i%2==0 else INK)
		im.set_pixel(12+i,18+i,colors[4])
		im.set_pixel(24-i,18+i,colors[3])
	var hx := 18+side*2
	var hy := 5+int(signf(facing.y))
	colors[2] = hair
	colors[3] = hair.lightened(0.095)
	colors[4] = hair.lightened(0.19)
	colors[5] = Color("786677")
	_stamp(im,HAIR if hero or kind=="civilian" else HAIR.slice(0,11),hx-8,hy,colors,side<0)
	if front:
		_stamp(im,FACE,hx-5+side*2,hy+2,colors,side<0)
		if facing.y==0:
			for i in 5:
				im.set_pixel(hx-2*side,hy+6+i,hair)
				im.set_pixel(hx-3*side,hy+6+i,colors[3])
			im.set_pixel(hx+8*side,hy+9,SKIN)
		if hero:
			for i in 3:
				im.set_pixel(hx-4+side*2+i,hy+7-i/2,Color("cfc7c2"))
	elif hero:
		if side:
			im.set_pixel(hx+7*side,hy+10,SKIN)
			im.set_pixel(hx+7*side,hy+11,SKIN.darkened(0.2))
		for i in 5:
			im.set_pixel(hx-5+i*2,hy+9+i%3,colors[3])
	if hero:
		for i in 4:
			im.set_pixel(hx-7+i%2,hy+10+i+absi(sway),colors[3])
			im.set_pixel(hx+6+i%2,hy+10+i,colors[2])
	elif kind=="heavy":
		_stamp(im,["111111111111111","144333333333341","111155555551111","..11111111111.."],hx-7,hy+6,colors)
		for y in [20,23,26]:
			_stamp(im,["143332222233341","111111111111111"],11,y,colors)
	elif kind=="manager" and front:
		_stamp(im,["11111111111","14311.14311"],hx-5+side*2,hy+8,colors)
	elif kind=="civilian":
		_stamp(im,["13331","14321",".121."],hx-7,hy,colors)
	elif kind!="sponsor":
		var stripe := Color("cb304f") if kind=="hunter" else trim
		for i in 14:
			im.set_pixel(hx-7+i,hy+4+absi(i-7)/4,stripe)
			if kind=="boss":
				im.set_pixel(hx-7+i,hy+3,Color("d6af60"))
	var tex := ImageTexture.create_from_image(im)
	cells[key] = tex
	return tex

static func _limb(c: CanvasItem, a: Vector2, b: Vector2, color: Color, width: float) -> void:
	c.draw_line(a,b,INK,width+3)
	c.draw_line(a,b,color,width)
	c.draw_line(a+Vector2(-2,0),b+Vector2(-2,0),color.lightened(0.21),2)

static func _sheath(c: CanvasItem, drawn: bool, side: float) -> void:
	var a := Vector2(-19*side,26)
	var b := Vector2(13*side,-11)
	_limb(c,a,b,Color("3a303c"),4)
	c.draw_line(a,a.lerp(b,0.07),Color("ae8367"),4)
	if not drawn:
		var end := b+Vector2(11*side,-14)
		_limb(c,b,end,Color("362134"),4)
		for j in 3:
			var at := b.lerp(end,(j+1)*0.25)
			c.draw_line(at-Vector2(1,1),at+Vector2(2,1),BAND,2)
		c.draw_line(b-Vector2(4,3*side),b+Vector2(4,3*side),Color("ba906c"),3)

static func paint(c: CanvasItem, kind: String, coat: Color, trim: Color, gear: String, step: float, speed: float, motion: Vector2, grip: Vector2, left: Vector2, preview: bool) -> void:
	var hero := kind=="hero"
	if not hero:
		coat = coat.lerp(Color("261e2d"),0.25)
		trim = trim.lerp(Color("986878"),0.22)
	var angle := 0.0 if preview else c.get_transform().get_rotation()
	var face := Vector2.DOWN if preview else Vector2.from_angle(snappedf(angle,PI/4)).snapped(Vector2.ONE)
	var travel := Vector2.from_angle(snappedf(motion.angle() if not motion.is_zero_approx() else angle,PI/4))
	var moving := speed>0.04
	var frame := posmod(floori(step*8.0/TAU),8)
	var breath: int = int(Time.get_ticks_msec()/500)%6
	var bob := int(BOB[frame]) if moving else -1 if breath in [2,3] else 0
	var swing := int(STEP[frame]) if moving else 0
	var sway := int(SWAY[frame]) if moving else int(breath==3)
	var back := face.y<0
	var side := -1.0 if face.x<0 else 1.0
	if not preview:
		c.draw_set_transform(Vector2.ZERO,-angle)
	var hip := Vector2(0,10)
	for s: int in [-1,1]:
		var foot := Vector2(s*6,28)+travel*swing*s*1.7
		if GameState.prefs.shadows:
			for r in [6,9,12]:
				c.draw_circle(foot+Vector2(2,1),r,Color(0.01,0.005,0.025,0.08))
		if moving:
			foot.y -= LIFT[(frame+(4 if s<0 else 0))%8]*2
		_limb(c,hip+Vector2(s*4,0),foot,Color("342938"),8)
		c.draw_rect(Rect2(foot-Vector2(5,3),Vector2(10,8)),INK)
		c.draw_line(foot-Vector2(3,1),foot+Vector2(3,0),Color("75606a"),2)
	var torso := Vector2(0,bob*2-4)
	var armed := gear!="fists"
	if hero and not back:
		_sheath(c,gear=="katana",side)
	for layer in 2:
		if layer==1:
			var span := 84 if kind=="heavy" else 60 if face.y==0 else 72
			c.draw_texture_rect(_cell(kind,coat,trim,face,sway),Rect2(torso-Vector2(span/2,36),Vector2(span,72)),false)
			if hero and back:
				_sheath(c,gear=="katana",side)
		for s: int in [-1,1]:
			var arm_side: int = s*(-1 if face.y>0 else 1)
			var palm := (left if s<0 else grip).rotated(angle) if armed else Vector2(arm_side*(12 if face.y==0 else 16),18)+travel*swing*(-s)
			if (layer==0)!=(palm.y<0 or (face.x!=0 and arm_side==-face.x and not armed)):
				continue
			var shoulder := torso+Vector2(arm_side*(17 if kind=="heavy" else 13),3)
			var elbow := shoulder.lerp(palm,0.42)+Vector2(arm_side*5,1)
			_limb(c,shoulder,elbow,coat,10)
			_limb(c,elbow,palm,BAND if hero else coat,6)
			if hero:
				var mid := elbow.lerp(palm,0.4)
				c.draw_line(mid-Vector2(3,0),mid+Vector2(3,2),Color("8d2635"),2)
			c.draw_rect(Rect2(palm-Vector2(3,2),Vector2(6,5)),SKIN.darkened(0.18))
	if not preview:
		c.draw_set_transform(Vector2.ZERO)
