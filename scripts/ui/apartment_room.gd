extends Node2D

const RIN := preload("res://assets/story/rin_topdown.png")
# Shoulder span measured across the coat, excluding the sword.
const RIN_SCALE := 62.0/1100.0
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
	Rect2(212,382,64,142), Rect2(444,296,65,144), Rect2(574,225,99,253),
	Rect2(530,549,97,115), Rect2(647,538,117,132),
	Rect2(847,72,103,63), Rect2(878,135,44,45), Rect2(985,61,97,255),
	Rect2(827,276,51,50), Rect2(888,285,30,35),
	Rect2(878,377,72,114), Rect2(991,420,53,107), Rect2(1045,484,30,38),
	Rect2(880,585,194,79)
]
const OBJECTS := {
	"pills":Rect2(366,63,55,64), "journal":Rect2(531,68,108,76),
	"phone":Rect2(644,65,56,53), "closet":Rect2(645,526,122,142),
	"play":Rect2(391,581,94,93), "flush":Rect2(878,422,72,69)
}
const ZONES := {
	"pills":Vector2(382,194), "journal":Vector2(542,198),
	"phone":Vector2(688,198), "closet":Vector2(698,510),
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
var _rin := Node2D.new()
const GRID := Vector2.ONE

func _ready() -> void:
	add_child(_rin)
	_rin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_rin.scale = Vector2.ONE*RIN_SCALE
	_rin.draw.connect(_draw_rin)

func _tint() -> Color:
	var p := hero_position
	if p.x>790 and p.y<356:
		return Color(0.64,0.72,0.88)
	var base := Color(0.80,0.76,0.84)
	if not GameState.prefs.lights:
		return base
	var amber := 1.0-smoothstep(125,245,p.distance_to(Vector2(615,70)))
	var tint := base.lerp(Color(1.0,0.88,0.72),amber)
	var lateral := p.y-0.44*(p.x-220)
	var neon := Color("78EBEB").lerp(Color("FF85BC"),smoothstep(257,313,lateral))
	var beam := smoothstep(160,220,lateral)*(1.0-smoothstep(365,430,lateral))
	return tint.lerp(neon,beam*0.52*(1.0-smoothstep(270,500,p.x)))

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
	var redraw_actor := _dirty
	_dirty = false
	hero_position = pos
	hero_facing = facing
	hero_motion = motion
	_step += delta*motion.length()*14
	interaction_zone = zone
	var stride := sin(_step) if motion.length_squared()>0.01 else 0.0
	_rin.position = pos+facing.orthogonal()*stride*0.85
	_rin.rotation = facing.angle()+deg_to_rad(3)*stride
	_rin.scale = Vector2.ONE*RIN_SCALE*(1.0+stride*0.03)
	# Compensate for the dark coat losing its fine highlights at gameplay size.
	_rin.modulate = _tint()*Color(1.18,1.18,1.18,1.0)
	if redraw_actor:
		_rin.queue_redraw()
	queue_redraw()
	(get_viewport() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE

# Hard stepped bands, measured in whole viewport pixels.
func _glow(p: Vector2,r: float,c: Color,strength: float) -> void:
	var center := p.snapped(GRID)
	for scale_factor in [1.0,0.66,0.35]:
		var radius := snappedf(r*scale_factor,4)
		var band := Color(c,strength*0.32)
		for y in range(-int(radius),int(radius),4):
			var half := snappedf(radius-0.48*absf(y+2),2)
			draw_rect(Rect2(center+Vector2(-half,y),Vector2(half*2,4)),band)

func _draw() -> void:
	draw_texture_rect(BACKGROUND,SCREEN,false)
	for i in 61:
		var p := Vector2(6+fposmod(i*149-_time*86,181),fposmod(i*317+_time*430,741)-21).snapped(GRID)
		for j in 2+i%3:
			draw_rect(Rect2(p+Vector2(-2,6)*j,Vector2(2,6)),Color("B6DFFF47"))
	if GameState.prefs.lights:
		_lighting()
	if bottle_empty:
		draw_rect(Rect2(404,106,12,18),Color("150F1AB8"))
	if injured:
		draw_rect(Rect2(880,500,18,6),Color("481428"))
		draw_rect(Rect2(886,498,8,10),Color("671B2D"))
		draw_rect(Rect2(892,504,10,4),Color("772437"))
		draw_rect(Rect2(876,496,4,4),Color("581424"))
		draw_rect(Rect2(904,510,2,2),Color("481428"))
	if OBJECTS.has(interaction_zone):
		var r: Rect2 = OBJECTS[interaction_zone]
		var at := r.position.snapped(GRID)-GRID*2
		var size := r.size.snapped(GRID)+GRID*4
		var ink := Color(MINT,0.64+0.22*sin(_time*4))
		for y in [0,size.y-2]:
			draw_rect(Rect2(at+Vector2(0,y),Vector2(size.x,2)),ink)
		for x in [0,size.x-2]:
			draw_rect(Rect2(at+Vector2(x,2),Vector2(2,size.y-4)),ink)

	if GameState.prefs.shadows:
		draw_set_transform(_rin.position+Vector2(2,4),_rin.rotation,_rin.scale)
		draw_texture(RIN,-RIN.get_size()*0.5,Color(0,0,0,0.24))
		draw_set_transform(Vector2.ZERO)

func _lighting() -> void:
	var tv := 0.15+0.055*sin(_time*16)+0.04*sin(_time*39)
	draw_rect(Rect2(266,406,8,56),Color("C2F6FF",tv*2))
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
	var tint := Color.WHITE
	if hero_look!="daily":
		tint = tint.lerp(Color(RunData.LOOKS[hero_look][1]),0.26)
	_rin.draw_texture(RIN,-RIN.get_size()*0.5,tint)
	if injured:
		_rin.draw_line(Vector2(276,331),Vector2(294,376),Color("741728BB"),19)
