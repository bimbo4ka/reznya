extends RefCounted

const INK := Color("100D1E")
const CREAM := Color("FFECDB")
var extent: Vector2
var high: bool
var view := Rect2()
var light_time := 0.0

func _init(size: Vector2, elevated: bool) -> void:
	extent = size
	high = elevated

func tick(t: float, area: Rect2) -> void:
	light_time = t
	view = area
	traffic.queue_redraw()

func _pool(canvas: CanvasItem,at: Vector2,r: float,light: Color) -> void:
	for i in range(1,11):
		canvas.draw_circle(at,r*(0.036+i*0.096),Color(light,light.a*0.115))

# The city is a retained canvas below the transparent floor sheet. Only
# traffic and rain redraw at the light tick. Roof details move as one layer.
var city := Node2D.new()
var traffic := Node2D.new()
var roofs := Node2D.new()
var roof_plans: Array[Rect2] = []
const BLOCK := Vector2(206,152)
const WALK := 70.0
const ROAD := 116.0

func mount_city(map: Node2D) -> void:
	city.z_index = -7
	city.draw.connect(_rooftops)
	map.add_child(city)
	city.add_child(roofs)
	roofs.draw.connect(_roof_details)
	city.add_child(traffic)
	traffic.draw.connect(_traffic)
	if high:
		for y in range(-5,ceili(extent.y/BLOCK.y)+5):
			for x in range(-5,ceili(extent.x/BLOCK.x)+5):
				var gap := posmod(13*x+7*y,4)*9
				roof_plans.append(Rect2(Vector2(x,y)*BLOCK+Vector2(12,9),Vector2(164-gap,109-posmod(x+3*y,3)*10)))
	else:
		var outer := Rect2(Vector2.ZERO,extent).grow(WALK+ROAD+32)
		for side in [-1,1]:
			for x in range(-890,int(extent.x)+900,316):
				var y := outer.position.y-395 if side<0 else outer.end.y
				roof_plans.append(Rect2(x,y,292,395))
			for y in range(int(outer.position.y),int(outer.end.y)-50,280):
				var x := outer.position.x-570 if side<0 else outer.end.x
				roof_plans.append(Rect2(x,y,570,minf(252,outer.end.y-y-14)))

func _rooftops() -> void:
	var field := Rect2(Vector2.ZERO,extent).grow(1200)
	city.draw_rect(field,Color("101729") if high else Color("171928"))
	if high:
		for r in roof_plans:
			city.draw_rect(Rect2(r.position-Vector2(8,6),BLOCK-Vector2(24,28)),Color("192237"))
			city.draw_rect(Rect2(r.position+Vector2(11,10),r.size),Color("0B1122"))
		return
	var house := Rect2(Vector2.ZERO,extent)
	var curb := house.grow(WALK)
	city.draw_rect(curb,Color("282A39"))
	city.draw_rect(curb,Color("656376"),false,5)
	city.draw_rect(curb.grow(6),Color("090D19"),false,5)
	city.draw_rect(curb.grow(ROAD),Color("404052"),false,4)
	var wet := RandomNumberGenerator.new()
	wet.seed = int(extent.x)+39
	for side in [-1,1]:
		for vertical in [true,false]:
			var axis := Vector2.DOWN if vertical else Vector2.RIGHT
			var normal := (Vector2.RIGHT if vertical else Vector2.DOWN)*float(side)
			var origin := curb.get_center()+normal*curb.size/2
			var half := axis.dot(curb.size)*0.5
			for i in range(-int(half)+28,int(half)-26,64):
				var p := origin+axis*i
				city.draw_line(p,p-normal*68,Color("13162288"),2)
				city.draw_line(p+normal*58,p+normal*58+axis*30,Color("CDBA9766"),3)
				var puddle := p+normal*wet.randf_range(-48,96)
				for k in 6:
					var a := puddle+normal*wet.randf_range(-9,9)+axis*wet.randf_range(-12,10)
					city.draw_line(a,a+axis*wet.randf_range(4,32),Color("95BEE913"),2)
			for i in range(-int(half)+103,int(half)-50,319):
				var drain := origin+axis*i+normal*12
				for j in 7:
					var slat := drain+axis*(j*4-12)
					city.draw_line(slat,slat+normal*10,Color("070B16"),3)
				var lid := drain+normal*71+axis*42
				city.draw_circle(lid,13,Color("0B101D"))
				city.draw_circle(lid,10,Color("35394A"),false,2)
			for i in [-0.62,0.55]:
				var lamp := origin+axis*half*float(i)-normal*12
				var tint := Color("FFC690") if side>0 else Color("86C6EF")
				_pool(city,lamp,111,Color(tint,0.22))
				_pool(city,lamp,44,Color(tint,0.34))
				city.draw_circle(lamp,8,INK)
				city.draw_line(lamp,lamp+normal*22,INK,5)
				var tip := lamp+normal*22
				city.draw_line(tip-axis*7,tip+axis*7,tint,6)
				city.draw_line(tip-axis*5,tip+axis*5,CREAM,2)
	for r in roof_plans:
		city.draw_rect(Rect2(r.position+r.get_center().direction_to(house.get_center())*64,r.size),Color("03061085"))

func _roof_details() -> void:
	for r in roof_plans:
		roofs.draw_rect(r,Color("151E32") if high else Color("121420"))
		roofs.draw_rect(r.grow(-5),Color("222E44") if high else Color("343444"),false,3 if high else 6)
		var center := r.get_center()
		if not high:
			center = center.clamp(Vector2(-275,-274),extent+Vector2(275,274))
			center = center.clamp(r.position+Vector2(42,40),r.end-Vector2(42,40))
		var variant := posmod(roundi(r.position.x/27)+roundi(r.position.y/41),5)
		if variant in [0,2,4]:
			var box := Vector2(32,16) if high else Vector2(80,44)
			var vent := Rect2(center-box/2,box)
			roofs.draw_rect(vent,Color("0D1423"))
			roofs.draw_rect(vent,Color("282F40"),false,2)
			if variant==2:
				roofs.draw_line(center,Vector2(center.x,r.position.y+7),Color("25293B"),4)
			for k in range(1,7):
				var at := vent.position+Vector2(box.x*k/7,3)
				roofs.draw_line(at,at+Vector2(0,box.y-6),Color("262B3D"),3)
			continue
		var radius := 8 if high else 21
		for i in [-1,1]:
			var hub := center+Vector2(i*radius*1.35,0)
			roofs.draw_rect(Rect2(hub-Vector2.ONE*(radius+3),Vector2.ONE*(radius+3)*2),Color("252C40"))
			roofs.draw_circle(hub,radius,Color("090F1E"))
			for j in 5:
				var spoke := Vector2.from_angle(j*TAU/5)*radius
				roofs.draw_line(hub,hub+spoke*0.8,Color("35394B"),radius*0.35)
			roofs.draw_circle(hub,radius*0.22,INK)
	if high:
		roofs.draw_rect(Rect2(Vector2.ZERO,extent).grow(1100),Color("101D3680"))

func _traffic() -> void:
	if high:
		var local_view := Rect2(view.position-city.position,view.size)
		for y in range(floori(local_view.position.y/BLOCK.y),ceili(local_view.end.y/BLOCK.y)+1):
			for side in [-1,1]:
				var x := fposmod(y*313+light_time*side*53+side*167,704)
				for k in range(floori(local_view.position.x/704),ceili(local_view.end.x/704)):
					var p := Vector2(k*704+x,y*BLOCK.y-11+side*4)
					traffic.draw_line(p,p+Vector2(side*4,0),Color("AAC7DB99"),2)
					traffic.draw_circle(p-Vector2(side*5,0),1.6,Color("E568788C"))
		return
	for side in [-1,1]:
		for vertical in [true,false]:
			var axis := Vector2.DOWN if vertical else Vector2.RIGHT
			var normal := (Vector2.RIGHT if vertical else Vector2.DOWN)*float(side)
			var span := axis.dot(extent)+1800
			var dir := axis*float(side if vertical else -side)
			var center: Vector2 = extent/2
			var car := center+normal*(normal.abs().dot(center)+WALK+ROAD*0.68)
			car += dir*(fposmod(light_time*246+side*531+(1700 if vertical else 335),span)-span/2)
			if not view.grow(140).has_point(car):
				continue
			traffic.draw_set_transform(car,dir.angle())
			traffic.draw_rect(Rect2(-37,-17,76,38),Color("050813"))
			traffic.draw_rect(Rect2(-36,-17,72,34),Color("455066") if side>0 else Color("603344"))
			traffic.draw_rect(Rect2(-25,-15,47,30),Color("101829"))
			traffic.draw_rect(Rect2(-16,-13,26,26),Color("34384A"))
			for j in [-1,1]:
				var lamp := Vector2(35,j*11)
				traffic.draw_colored_polygon(PackedVector2Array([lamp,lamp+Vector2(85,-19),lamp+Vector2(85,19)]),Color("FFEDBE18"))
				traffic.draw_circle(lamp,3,CREAM)
				traffic.draw_circle(Vector2(-35,j*11),3,Color("FA4862"))
			traffic.draw_set_transform(Vector2.ZERO)

func rain(live: Node2D,shelter: Rect2,porch:=Rect2()) -> void:
	var step := Vector2(-2,8)
	for i in 145:
		var p := view.position+Vector2(fposmod(i*251-light_time*105-view.position.x,1320),fposmod(i*173+light_time*420-view.position.y,808))
		if not shelter.has_point(p) and not porch.has_point(p):
			var start := p.snapped(Vector2(2,2))
			for j in 1+i%3:
				live.draw_rect(Rect2(start+step*j,Vector2(2,8)),Color("AACFE537"))
