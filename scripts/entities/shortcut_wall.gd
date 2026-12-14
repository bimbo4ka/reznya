class_name ShortcutWall2D
extends StaticBody2D

const CLOSE_RANGE := 96.0
var bounds: Rect2
var broken := false
var _world: Node2D

func setup(rect: Rect2,world: Node2D) -> void:
	bounds = rect
	position = rect.get_center()
	_world = world
	collision_layer = 1
	collision_mask = 0
	add_to_group("shortcuts")
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	col.shape = shape
	add_child(col)
	z_index = 2

func accepts_shot(weapon: String,distance: float) -> bool:
	return not broken and weapon=="shotgun" and distance<=CLOSE_RANGE

func breach(dir: Vector2) -> void:
	if broken:
		return
	broken = true
	collision_layer = 0
	queue_redraw()
	_world._schedule_passage_update()
	_world.spark(position,dir,16,Color("E6AD77"))
	_world._decal_layer.add_glass_shards(position,bounds.size,dir,true)
	AudioSynth.play_sfx("door_kick")
	AudioSynth.play_sfx("crack")
	_world.emit_noise(position,260.0)

func _draw() -> void:
	var length := maxf(bounds.size.x,bounds.size.y)
	draw_set_transform(Vector2.ZERO,PI/2 if bounds.size.y>bounds.size.x else 0.0)
	var x := -length/2
	if not broken:
		if GameState.prefs.shadows:
			draw_rect(Rect2(x+2,-9,length,25),Color("0D081775"))
		draw_rect(Rect2(x,-12,length,24),Color("201A27"))
		for i in 3:
			var y := -10+i*7
			draw_rect(Rect2(x,y,length,6),Color("654753") if i==1 else Color("503A43"))
			draw_rect(Rect2(x,y,length,1),Color("A27866"))
			var grain := x+7+i*5
			draw_rect(Rect2(grain,y+3,11,1),Color("362535"))
			draw_rect(Rect2(-grain-5,y+2,7,1),Color("835D53"))
		draw_polyline(PackedVector2Array([Vector2(3,-11),Vector2(-4,1),Vector2(2,0),Vector2(-3,10)]),Color("201523"),2)
		draw_line(Vector2(-1,-2),Vector2(-7,-5),Color("301B2D"),2)
	for side in [-1,1]:
		var edge: float = x*side
		draw_rect(Rect2(edge, -12,side*5,24).abs(),Color("312938"))
		for i in 3:
			var y := -8+i*7
			draw_circle(Vector2(edge+3*side,y),1.2,Color("C6A785"))
			if broken:
				draw_line(Vector2(edge+5*side,y),Vector2(edge+(8+i%2*4)*side,y-2),Color("B78567"),3)
