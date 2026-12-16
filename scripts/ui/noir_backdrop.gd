extends Node2D

# Cache the city and interiors at half resolution. Only the small particle
# layer is animated. Text and the supplied portrait keep their full resolution.
const Art := preload("res://scripts/ui/noir_art.gd")
const PORTRAIT := preload("res://assets/story/rin.png")
const INK := preload("res://assets/story/ink_portrait.gdshader")
var _cache := SubViewport.new()
var _art := Art.new()
var _portrait := Sprite2D.new()
var _rain := Node2D.new()
var _entrance: Tween
var _clock := 0.0
var _frame := -1
var _menu := false
var _wet := false
var _siren := false

func _ready() -> void:
	show_behind_parent = true
	_cache.size = Vector2i(640,360)
	_cache.disable_3d = true
	_cache.world_2d = World2D.new()
	_cache.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_cache)
	_cache.add_child(_art)
	var city := Sprite2D.new()
	city.texture = _cache.get_texture()
	city.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	city.centered = false
	city.scale = Vector2(2,2)
	add_child(city)
	_portrait.centered = false
	_portrait.texture = PORTRAIT
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var ink := ShaderMaterial.new()
	ink.shader = INK
	_portrait.material = ink
	add_child(_portrait)
	add_child(_rain)
	_rain.draw.connect(_atmosphere)
	var glass := Node2D.new()
	add_child(glass)
	glass.draw.connect(_glass.bind(glass))
	visible = false

func compose(place: String,actor: String) -> void:
	visible = true
	_menu = place=="menu"
	_wet = place in ["menu","phone","guest","police","window"]
	_siren = actor=="police"
	_art.place = place
	_art.actor = actor
	_art.queue_redraw()
	_cache.render_target_update_mode = SubViewport.UPDATE_ONCE
	_portrait.visible = actor=="rin"
	if _entrance:
		_entrance.kill()
	if _portrait.visible:
		_portrait.material.set_shader_parameter("framing",0 if _menu else 1)
		_portrait.scale = Vector2.ONE*(754.0 if _menu else 1040.0)/PORTRAIT.get_width()
		_portrait.position = Vector2(526,-12) if _menu else Vector2(-155,-48)
		_portrait.modulate.a = 1.0
		if not _menu:
			_portrait.modulate.a = 0
			_entrance = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			_entrance.tween_property(_portrait,"modulate:a",1.0,0.28)
			_entrance.tween_property(_portrait,"position:x",-131.0,0.36)
	_rain.queue_redraw()

func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	var tick := int(_clock*24)
	if tick!=_frame:
		_frame = tick
		_rain.queue_redraw()

func _atmosphere() -> void:
	var t := _frame/24.0
	if _siren and GameState.prefs.lights:
		_rain.draw_rect(Rect2(0,0,1280,495),Color("C81D25",0.065+0.058*sin(t*4.8)))
	for i in (112 if _wet else 68):
		var x := float((i*941+17)%1280)
		var y := float((i*i*73+i*157)%720)
		if _wet:
			y = fposmod(y+t*(335+i%5*61),758.0)-38.0
			x = fposmod(x-y*0.19+1280,1280)
			if (_menu and x>696) or (_portrait.visible and not _menu and x<764):
				continue
			var streak := Vector2(-2,10)*(0.6+i%4*0.45)
			_rain.draw_line(Vector2(x,y).round(),(Vector2(x,y)+streak).round(),Color("C0B9BE",0.062+i%5*0.022),1)
		else:
			var speck := Vector2(x+sin(i+t*0.4)*12,fposmod(y-t*(5+i%4*3),520.0))
			var alpha := (0.18+0.13*sin(i+t))*smoothstep(20,170,speck.y)
			_rain.draw_rect(Rect2(speck.round(),Vector2.ONE*(1+i%3)),Color("EAE6DF",alpha))

func _glass(glass: Node2D) -> void:
	for y in range(0,720,4):
		glass.draw_rect(Rect2(0,y,1280,1),Color(0,0,0,0.085))
	for i in 72:
		var a := 1.0-smoothstep(0.18,1.0,i/72.0)
		glass.draw_rect(Rect2(0,i*2,1280,2),Color("09080C",a*0.78))
		glass.draw_rect(Rect2(0,718-i*2,1280,2),Color("09080C",a*a*0.8))
