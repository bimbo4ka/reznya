extends RefCounted
const DARK := Color("120F20")
const LIGHT := Color("DDD0BA")

static func paint(c: Node2D,data: Dictionary,rng: RandomNumberGenerator,pink: Color,mint: Color) -> void:
	var r: Rect2 = data.rect
	if not data.get("solid",true):
		if data.label=="КАШПО":
			_rosette(c,r.get_center(),minf(r.size.x,r.size.y)*0.43,rng,true)
			return
		var metal: bool = data.label in ["ПУЛЬТ","СЕРВЕР","СЕЙФ"]
		var mirror: bool = data.label in ["ЗЕРКАЛО","ГРИМЁРКА"]
		c.draw_rect(r,Color("3D526480") if mirror else Color("39334494"))
		var along := Vector2.RIGHT if r.size.x>r.size.y else Vector2.DOWN
		var length := maxf(r.size.x,r.size.y)
		for j in range(7,int(length)-4,14):
			var p := r.get_center()+along*(j-length/2)
			c.draw_line(p-Vector2(3,-5),p+Vector2(3,-5),Color("9CDCDC86") if mirror else Color("8972878A"),2)
			if metal:
				c.draw_circle(p+Vector2(3,3),2,mint)
		return
	var vertical := r.size.y>r.size.x
	var w := maxf(r.size.x,r.size.y)
	var h := minf(r.size.x,r.size.y)
	var base: Color = data.get("color",Color("594556"))
	# Front face stays screen-down even for a vertical counter.
	if data.label in ["VIP-ДИВАН","ЛАВКА","КРЕСЛО"]:
		base = Color("6E142D")
	var front := Vector2(r.position.x,r.end.y-1)
	var raised: bool = data.label in ["СТОЛ","ЛАВКА","БАНКЕТ","РЕСЕПШН"]
	var depth := 7 if raised else 9
	c.draw_rect(Rect2(front+Vector2(4,3),Vector2(r.size.x+3,depth+5)),Color("07050D99"))
	c.draw_rect(Rect2(front,Vector2(r.size.x,depth)),DARK)
	c.draw_rect(Rect2(front+Vector2(2,1),Vector2(r.size.x-4,depth-3)),base.darkened(0.52))
	c.draw_line(front+Vector2(2,1),front+Vector2(r.size.x-2,1),base.lightened(0.08),2)
	if raised:
		for x in [4,r.size.x-10]:
			c.draw_rect(Rect2(front+Vector2(x,4),Vector2(7,8)),DARK)
			c.draw_rect(Rect2(front+Vector2(x,4),Vector2(2,6)),base)
	else:
		c.draw_rect(Rect2(front+Vector2(4,depth-2),Vector2(r.size.x-8,4)),Color("090912"))
	c.draw_set_transform(r.get_center(),PI*0.5 if vertical else 0.0)
	c.draw_rect(Rect2(-w/2,-h/2,w,h),DARK)
	c.draw_rect(Rect2(3-w/2,3-h/2,w-6,h-6),base.darkened(0.25))
	c.draw_rect(Rect2(3-w/2,2-h/2,w-6,3),base.lightened(0.12))
	match data.label:
		"КАШПО":
			c.draw_rect(Rect2(-w/2+3,-h/2+3,w-6,h-6),Color("B59360"),false,3)
			c.draw_rect(Rect2(-w/2+7,-h/2+7,w-14,h-14),Color("182129"))
			var count := maxi(1,roundi(w/39))
			for i in count:
				var pos := Vector2(w*((i+0.5)/count-0.5),rng.randf_range(-4,4))
				_rosette(c,pos,minf(38,h*0.68),rng,i%2==0)
		"ФОНТАН":
			c.draw_rect(Rect2(-46,-46,92,92),Color("626656"))
			c.draw_rect(Rect2(-44,-44,88,88),Color("D7AF72"),false,2)
			for i in 4:
				c.draw_circle(Vector2(49,0).rotated(PI/4+i*PI/2),5,Color("E6CE91"))
			var ring := 48
			for col in ["101C28","C9B482","657775","103440","18565E","208183","275B68"]:
				c.draw_circle(Vector2.ZERO,ring,Color(col))
				ring -= 4
			for i in 18:
				var a := rng.randf()*TAU
				c.draw_arc(Vector2.ZERO,rng.randf_range(16,35),a,a+0.28,5,Color("7CF8E885"),1.8)
			c.draw_circle(Vector2.ZERO,14,Color("10303D"))
			c.draw_circle(Vector2.ZERO,11,Color("BA965A"))
			c.draw_circle(Vector2.ZERO,7,Color("99FBEA"))
			c.draw_circle(Vector2.ZERO,4,Color.WHITE)
		"ЛАВКА","VIP-ДИВАН","КРЕСЛО":
			var n := maxi(2,roundi(w/43))
			var width := (w-10)/n
			var seat := Color("6E142D") if data.label=="VIP-ДИВАН" else Color("741B35")
			for i in n:
				var at := Vector2(6-w/2+width*i,8-h/2)
				c.draw_rect(Rect2(at,Vector2(width-2,h-14)),seat)
				c.draw_rect(Rect2(at+Vector2.ONE*3,Vector2(width-8,h-20)),seat.lightened(0.065))
				var tuft := at+Vector2(width-2,h-14)*0.5
				c.draw_circle(tuft,2.4,Color("480F24"))
				c.draw_line(tuft+Vector2(-2,2),tuft+Vector2(2,2),Color("BA5266"),1.5)
			c.draw_rect(Rect2(-w/2+2,-h/2+2,w-4,7),seat.lightened(0.12))
			if rng.randf()>0.35:
				c.draw_rect(Rect2(-w*0.28,-h*0.42,23,h*0.7),Color("29233D"))
				c.draw_rect(Rect2(-w*0.28+2,-h*0.4,6,h*0.65),mint.darkened(0.53))
		"АРХИВ","ШКАФЧИКИ","ВИНОТЕКА","ГАРДЕРОБ":
			for x in range(6,int(w)-13,19):
				var left := x-w/2
				c.draw_rect(Rect2(left,4-h/2,17,h-8),Color("33283D"))
				c.draw_rect(Rect2(left+1,6-h/2,14,h-15),base.lightened(0.04))
				if data.label=="ШКАФЧИКИ":
					c.draw_rect(Rect2(left+3,h/2-9,10,3),pink if x==25 else Color("968B9C"))
				elif data.label=="ВИНОТЕКА":
					c.draw_circle(Vector2(left+7,0),6,Color("201D26"))
					c.draw_circle(Vector2(left+7,0),3,Color("AB6163"))
				else:
					for j in 3:
						var v := Color("7C6176").lerp(mint,rng.randf()*0.44) if j else LIGHT.darkened(0.3)
						c.draw_rect(Rect2(left+1+j*5,5-h/2,4,h-16+rng.randi_range(-2,3)),v)
		"КОФЕ","БАР":
			c.draw_rect(Rect2(5-w/2,5-h/2,w-10,h-10),Color("704654"))
			c.draw_line(Vector2(5-w/2,h/2-3),Vector2(w/2-5,h/2-3),pink,4)
			for i in int(w/17):
				var pt := Vector2(-w/2+10+i*16,rng.randi_range(-6,6))
				c.draw_circle(pt,6,DARK)
				c.draw_circle(pt-Vector2.ONE*1.2,4,LIGHT if i%3 else mint)
				c.draw_circle(pt-Vector2.ONE*1.2,3,Color("472733"))
		"ЗЕРКАЛО","ГРИМЁРКА":
			c.draw_rect(Rect2(2-w/2,2-h/2,w-4,h*0.66),Color("547F94"))
			for i in range(10,int(w)-12,21):
				var pos := Vector2(i-w/2,0)
				c.draw_line(pos-Vector2(6,-3),pos+Vector2(6,-4),Color("8BD6DD"),3)
				c.draw_circle(pos+Vector2(1,-h/2+2),4,Color("FFDB90"))
			if h>26:
				for i in 7:
					c.draw_rect(Rect2(rng.randf_range(10-w/2,w/2-10),h/2-12,5,8),pink if i%2 else LIGHT)
		"ПУЛЬТ","СЕРВЕР":
			var audio: bool = data.label=="ПУЛЬТ"
			c.draw_rect(Rect2(3-w/2,3-h/2,w-6,h-6),Color("171627"))
			for x in range(8,int(w)-6,9):
				var pos := Vector2(x-w/2,0)
				c.draw_line(pos-Vector2(0,h/2-7),pos+Vector2(0,h/2-7),Color("544F65"),3)
				c.draw_rect(Rect2(pos.x-2,h/2-8,5,4),mint if (x/9)%3 else Color("F23744"))
				c.draw_rect(Rect2(pos.x-3,rng.randf_range(8-h/2,h/2-12),6,3),LIGHT if audio else pink)
		"БАНКЕТ":
			var radius := h*0.54
			for i in 6:
				var seat := Vector2.RIGHT.rotated(i*PI/3)*radius
				c.draw_circle(seat,13,DARK)
				c.draw_circle(seat,10,Color("7C1D3A"))
			c.draw_circle(Vector2.ZERO,radius,Color("4A1829"))
			c.draw_arc(Vector2.ZERO,radius-3,0,TAU,28,pink,3)
			for i in 6:
				var plate := Vector2.RIGHT.rotated(i*PI/3)*(radius-15)
				c.draw_circle(plate,9,LIGHT)
				c.draw_circle(plate,6,Color("AF998E"))
				c.draw_circle(plate+Vector2(8,7),3,Color("F3CE98"))
			c.draw_circle(Vector2.ZERO,12,Color("D99B5D"))
			c.draw_circle(Vector2(-3,-3),5,Color("FAEDAC"))
		"КОЛОНКИ","УСТАНОВКА":
			var n := maxi(2,int(w/h))
			for i in n:
				var pt := Vector2(-w/2+(i+0.5)*w/n,0)
				c.draw_circle(pt,h*0.43,DARK)
				c.draw_arc(pt,h*0.34,0,TAU,18,pink.darkened(0.30),3)
				c.draw_circle(pt,h*0.19,Color("534360"))
			if data.label=="УСТАНОВКА":
				for side in [-1,1]:
					c.draw_circle(Vector2(side*39,-24),15,Color("DDA153"))
					c.draw_circle(Vector2(side*39,-24),4,Color("674443"))
		"КОЛОННА","ЛИФТ","КОФР","СЕЙФ":
			c.draw_rect(Rect2(6-w/2,6-h/2,w-12,h-12),Color("222132"))
			c.draw_rect(Rect2(6-w/2,6-h/2,w-12,h-12),Color("727086"),false,2)
			if data.label=="ЛИФТ":
				c.draw_line(Vector2(0,5-h/2),Vector2(0,h/2-5),pink,4)
			else:
				c.draw_rect(Rect2(-6,-2,12,4),pink)
		_:
			# Reception desks have a monitor, a low keyboard, loose paperwork,
			# or a headset. They are intentionally low cover.
			c.draw_rect(Rect2(2-w/2,3-h/2,w-4,h-6),Color("724A54") if data.label=="СТОЛ" else Color("55526A"))
			c.draw_rect(Rect2(3-w/2,3-h/2,w-6,3),pink)
			c.draw_rect(Rect2(-20,6-h/2,40,11),DARK)
			c.draw_rect(Rect2(-18,12-h/2,36,3),mint)
			c.draw_rect(Rect2(-14,4,28,10),DARK)
			for i in 6:
				c.draw_rect(Rect2(-12+4*i,6,2,6),Color("98949C"))
			for i in 3:
				var pt := Vector2(-w*0.33+rng.randf_range(-4,4),rng.randf_range(-4,4))
				c.draw_rect(Rect2(pt-Vector2(8,9),Vector2(16,18)),Color("D6B8B1"))
				for j in 3:
					c.draw_line(pt+Vector2(-5,-6+j*4),pt+Vector2(4,-6+j*4),Color("926F86"),1)
			c.draw_circle(Vector2(w*0.34,5),7,LIGHT)
			c.draw_circle(Vector2(w*0.34,5),4,Color("543547"))
	c.draw_set_transform(Vector2.ZERO)
	c.draw_rect(r,Color("B2A3A7"),false,1.8)

static func _rosette(c: Node2D,p: Vector2,r: float,rng: RandomNumberGenerator,bloom: bool) -> void:
	c.draw_circle(p+Vector2(3,5),r*0.85,Color("08161BA8"))
	for i in 14:
		var ray := Vector2.from_angle(i*2.4+rng.randf_range(-0.2,0.2))*r*rng.randf_range(0.82,1.12)*(1.0-i*0.036)
		var mid := p+ray*0.52
		var wing := ray.orthogonal()*rng.randf_range(0.15,0.29)
		var shade := Color("0E473E").lerp(Color("71C474"),i/17.0)
		c.draw_colored_polygon(PackedVector2Array([p,mid+wing,p+ray,mid-wing]),shade.darkened(0.36))
		c.draw_colored_polygon(PackedVector2Array([p,mid+wing,p+ray]),shade)
		c.draw_line(p+ray*0.2,p+ray*0.85,shade.lightened(0.23),1.6)
	if bloom:
		for i in 3:
			var bud := p+Vector2.from_angle(i*2.1)*r*0.39
			for j in 5:
				c.draw_circle(bud+Vector2.from_angle(j*TAU/5)*3.6,3.2,Color("F58F93") if i!=1 else Color("FFE8B4"))
			c.draw_circle(bud,2.4,Color("FFBC48"))
