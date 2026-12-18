extends Node2D

const Ink := preload("res://scripts/entities/character_ink.gd")
const RunData := preload("res://scripts/pink_step/run.gd")
const BACKGROUND := preload("res://assets/story/apartment_bg.png")
const SCREEN := Rect2(0,0,1280,720)
const START := Vector2(726,412)
const MINT := Color("7CE8D5")
const EXTERIOR_COLLISIONS := [
	Rect2(188,0,24,686), Rect2(212,0,870,34),
	Rect2(1082,0,28,686), Rect2(212,672,870,24)
]
const PARTITION_COLLISIONS := [
	Rect2(777,34,26,184), Rect2(777,304,26,126), Rect2(777,512,26,152),
	Rect2(803,346,279,29)
]
const FURNITURE_COLLISIONS := [
	Rect2(212,34,278,130), # kitchenette
	Rect2(523,34,178,132), Rect2(590,162,52,47), Rect2(706,92,52,73),
	Rect2(212,382,64,142), Rect2(440,296,73,144), Rect2(570,225,107,257),
	Rect2(530,549,97,115), Rect2(647,535,117,135),
	Rect2(847,72,103,63), Rect2(878,135,44,45), Rect2(985,61,97,255),
	Rect2(827,258,51,68), Rect2(888,285,30,35),
	Rect2(878,377,72,114), Rect2(991,420,53,107), Rect2(1045,484,30,38),
	Rect2(880,585,194,79)
]
const OBJECTS := {
	"pills":Rect2(366,63,55,64), "journal":Rect2(531,68,108,76),
	"phone":Rect2(644,65,56,53), "closet":Rect2(645,526,122,142),
	"play":Rect2(391,581,94,93), "flush":Rect2(878,422,72,69)
}
const ZONES := {
	"pills":Vector2(382,186), "journal":Vector2(542,198),
	"phone":Vector2(688,198), "closet":Vector2(698,520),
	"play":Vector2(439,594), "flush":Vector2(914,516)
}
var destination := 1
var hero_position := START
var hero_facing := Vector2.DOWN
var hero_motion := Vector2.ZERO
var hero_look := "daily"
var interaction_zone := ""
var injured := false
var restless := false
var bottle_empty := false
var _step := 0.0
var _time := 0.0
var _dirty := true

func enter(number: int, look: String, failures:=0, lost:=false, empty:=false) -> void:
	destination = number
	hero_look = look
	injured = failures>0 or lost
	restless = failures>=2
	bottle_empty = empty
	_dirty = true

func advance(delta: float, pos: Vector2, facing: Vector2, motion: Vector2, zone: String) -> void:
	var tick := int(_time*24)
	_time += delta
	if not _dirty and tick==int(_time*24) and pos==hero_position and facing==hero_facing and motion==hero_motion and zone==interaction_zone:
		return
	_dirty = false
	hero_position = pos
	hero_facing = facing
	hero_motion = motion
	_step += delta*motion.length()*14
	interaction_zone = zone
	queue_redraw()
	(get_viewport() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE

func _glow(p: Vector2,r: float,c: Color,strength: float) -> void:
	for i in range(1,13):
		draw_circle(p,r*i/12.0,Color(c,strength*(13-i)/78.0))

func _draw() -> void:
	draw_texture_rect(BACKGROUND,SCREEN,false)
	for i in 61:
		var p := Vector2(6+fposmod(i*149-_time*86,181),fposmod(i*317+_time*430,741)-21)
		draw_line(p,p+Vector2(-0.2,1)*(9+i%12),Color("B6DFFF47"),1)
	if GameState.prefs.lights:
		_lighting()
	if bottle_empty:
		draw_rect(Rect2(404,105,11,19),Color("150F1AB8"))
	if injured:
		draw_polyline(PackedVector2Array([Vector2(875,495),Vector2(890,501),Vector2(885,506),Vector2(901,510)]),Color("C6B9AA"),6)
		draw_circle(Vector2(889,501),4,Color("81253A"))
		draw_circle(Vector2(879,509),2,Color("8F2334"))
	if restless:
		for p in [Vector2(535,215),Vector2(566,234),Vector2(651,218)]:
			draw_circle(p+Vector2(2,3),7,Color("11091B99"))
			draw_circle(p,6,Color("BBAE9C"))
			draw_line(p-Vector2(3,3),p+Vector2(2,1),Color("77636B"),2)
	if OBJECTS.has(interaction_zone):
		var r: Rect2 = OBJECTS[interaction_zone]
		var pulse := sin(_time*4)
		draw_rect(r.grow(3+pulse),Color(MINT,0.64+pulse*0.2),false,1.5)
		draw_rect(r.grow(5+pulse),Color(MINT,0.17),false,3)
	_draw_rin()

func _lighting() -> void:
	var tv := 0.15+0.055*sin(_time*16)+0.04*sin(_time*39)
	draw_rect(Rect2(266,406,7,56),Color("C2F6FF",tv*2))
	_glow(Vector2(291,437),95,Color("88D9FF"),tv)
	_glow(Vector2(96,58),73,MINT,0.15+sin(_time*3)*0.04)
	var lamp := Vector2(615,65)
	_glow(lamp,97,Color("FFB830"),0.19+0.055*sin(_time*2))
	if restless and int(_time*9)%43 in [1,3,4]:
		_glow(lamp,121,Color("140C19"),0.9)
	if destination>=5:
		var phase := fmod(_time,11.0)
		if phase<1.6:
			var tint := Color("FF1744") if phase<0.8 else Color("367AFF")
			_glow(Vector2(229,286),221,tint,0.48*absf(sin(phase*PI/0.8)))


func _draw_rin() -> void:
	var palette: Array = RunData.LOOKS[hero_look]
	draw_set_transform(hero_position,hero_facing.angle())
	Ink.person(self,"hero",Color(palette[1]),Color(palette[2]),"fists",_step,hero_motion.length(),0,0,0,0)
	if injured:
		# The base sprite already wears gauze. Only deepen the stain after a loss.
		draw_line(Vector2(10,16),Vector2(14,13),Ink.RED,3)
		draw_circle(Vector2(11,15),1.6,Color("801422"))
	draw_set_transform(Vector2.ZERO)
