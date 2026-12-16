extends SubViewport

# One canvas texel per gameplay pixel. Source art is in world coordinates,
# just like actors and collision shapes. Each surface is private to a run.
const Player := preload("res://scripts/entities/player.gd")
const DENSITY := Player.CAMERA_ZOOM / 2.0
var sheet: Sprite2D

func mount(map: Node2D,art: Node2D,bounds: Vector2,margin: Vector2,layer: int,accumulate:=false) -> void:
	disable_3d = true
	gui_disable_input = true
	world_2d = World2D.new()
	transparent_bg = accumulate
	size = Vector2i(((bounds+margin*2)*DENSITY).ceil())
	render_target_clear_mode = CLEAR_MODE_ONCE if accumulate else CLEAR_MODE_ALWAYS
	render_target_update_mode = UPDATE_ONCE
	map.add_child(self)
	canvas_transform = Transform2D(0,Vector2.ONE*DENSITY,0,margin*DENSITY)
	add_child(art)
	sheet = Sprite2D.new()
	sheet.z_index = layer
	sheet.centered = false
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sheet.position = -margin
	sheet.scale = Vector2.ONE/DENSITY
	sheet.texture = get_texture()
	if accumulate:
		var ink := CanvasItemMaterial.new()
		ink.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
		sheet.material = ink
	map.add_child(sheet)
