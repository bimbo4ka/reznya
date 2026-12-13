class_name GlassWall2D
extends StaticBody2D

var rect_size := Vector2(14,120)
var broken := false
var _world: Node

func setup(rect: Rect2, world_ref: Node) -> void:
	rect_size = rect.size
	position = rect.get_center()
	_world = world_ref

func _ready() -> void:
	add_to_group("glass")
	collision_layer = 32
	collision_mask = 0
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect_size
	col.shape = shape
	add_child(col)
	queue_redraw()

func shatter(hit_dir: Vector2) -> void:
	if broken:
		return
	broken = true
	collision_layer = 0
	hide()
	AudioSynth.play_sfx("glass_break")
	if _world:
		_world.glass_broken(global_position,rect_size,hit_dir)
	queue_free()

func _draw() -> void:
	var horizontal := rect_size.x>rect_size.y
	var half := maxf(rect_size.x,rect_size.y)*0.5
	var w := minf(rect_size.x,rect_size.y)
	if not horizontal:
		draw_set_transform(Vector2.ZERO,PI/2)
	draw_rect(Rect2(-half,-w*0.5,half*2,w),Color("3285A985"))
	for side in [-1,1]:
		draw_line(Vector2(-half,side*w*0.41),Vector2(half,side*w*0.41),Color("85E7F5BF"),2)
		draw_rect(Rect2(side*half-4,-w*0.69,8,w*1.38),Color("55495C"))
	for x in range(-int(half)+19,int(half)-7,46):
		draw_line(Vector2(x-6,4),Vector2(x+2,-4),Color("E6FFFE"),2)
		draw_line(Vector2(x+3,4),Vector2(x+10,-4),Color("92CFEC"),3)
