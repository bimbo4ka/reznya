extends RefCounted

const Night := preload("res://scripts/data/night.gd")

# Separate navigation islands. Only the player can cross between landings.
static func build(s: Dictionary) -> void:
	var k: int = s.index-2
	var first := {}
	for key in ["walls","rooms","props","doors","glass_walls","weapons"]:
		first[key] = s[key].size()
	var origin := Vector2(148,s.bounds.y+1240)
	s.lower_bounds = s.bounds
	s.upstairs = Rect2(origin,Vector2(1100,720))
	s.bounds.y = s.upstairs.end.y+24
	s.stairs = [[Vector2(1220,394),Vector2(966,1135),Vector2(1188,552),Vector2(895,210)][k],origin+Vector2(100,588)]
	# Former security doors below are ordinary doors. Lock only the target suite.
	s.gates.clear()
	var names: Array = [
		["АРХИВ","РЕДАКЦИЯ","ДИРЕКТОР","КОПИРНАЯ"],
		["ГАРДЕРОБ","МАЛЫЙ САЛОН","ПРИЁМНАЯ","ВИНОТЕКА"],
		["АППАРАТНАЯ","СТУДИЯ B","МАСТЕРИНГ","ФОНОТЕКА"],
		["ОХРАНА","СОВЕТ","ВЛАДЕЛЕЦ","СЕЙФЫ"]
	][k]
	var tint: Color = s.palette.floor_b
	var left: int = [308,370,310,350][k]
	var wing: int = [720,742,700,710][k]
	var split: int = [318,370,316,348][k]
	for room in [
		[Rect2(12,12,left-24,split-24),names[0],1],
		[Rect2(12,split+12,left-24,696-split),"",0],
		[Rect2(left+12,12,wing-left-24,696),names[1],3],
		[Rect2(wing+12,12,1088-wing,360),names[2],3],
		[Rect2(wing+12,396,1088-wing,312),names[3],2]]:
		s.rooms.append([Rect2(origin+room[0].position,room[0].size),room[1],room[2],tint.lightened(0.035*room[2])])
	for y in [0,720]:
		Night.cut(s,false,origin+Vector2(0,y),-12,1112,[])
	for x in [0,1100]:
		Night.cut(s,true,origin+Vector2(x,0),0,720,[])
	Night.cut(s,false,origin+Vector2(0,split),0,left,[[86,190,"door"]])
	Night.cut(s,true,origin+Vector2(left,0),0,720,[[118,222,"glass" if k==2 else "door"],[474,584,""]])
	Night.cut(s,true,origin+Vector2(wing,0),0,720,[[126,232,"gate"],[476,580,"door"]])
	Night.cut(s,false,origin+Vector2(0,384),wing,1100,[[902,1006,"gate"]])
	if k in [0,3]:
		Night.cut(s,false,origin+Vector2(0,392),left,wing,[[416,522,"door"],[589,682,""]])
	else:
		Night.cut(s,true,origin+Vector2(535,0),242,455,[[288,394,"glass" if k==1 else ""]])
	var details: Array = [
		[["СЕРВЕР",270,50,24,94],["ШКАФЧИКИ",664,255,36,95],["СТОЛ",811,452,42,128]],
		[["КАШПО",610,226,54,67],["VIP-ДИВАН",600,330,48,107],["КАШПО",401,570,46,48]],
		[["КОЛОНКИ",363,36,32,55],["КОЛОНКИ",636,46,38,64],["КОФР",582,350,68,46]],
		[["СЕРВЕР",277,54,33,84],["СТОЛ",494,256,141,54],["СЕРВЕР",974,32,85,34]]
	][k]
	var desk: String = ["СТОЛ","БАР","ПУЛЬТ","СЕРВЕР"][k]
	for item in details+[
		[desk,66,34,170,44],["ШКАФЧИКИ",30,148,34,118],
		["ЛАВКА",34,split+86,98,32],["КАШПО",32,654,48,38],
		[desk,450,44,170,46],["VIP-ДИВАН",425,638,182,48],
		["КАШПО" if k==1 else "КОФР",399,267,42,45],
		["СТОЛ" if k!=2 else "ПУЛЬТ",843,101,154,50],
		["КАШПО",1018,294,46,54],["VIP-ДИВАН",766,305,108,38],
		[desk,1032,462,36,182],["ШКАФЧИКИ",798,646,166,40]]:
		s.props.append({"label":item[0],"rect":Rect2(origin+Vector2(item[1],item[2]),Vector2(item[3],item[4]))})
	s.clues[1].pos = origin+Vector2(808,238)
	s.weapons.append({"id":"pistol","pos":origin+Vector2(201,635)})
	s.weapons.append({"id":"shotgun","pos":origin+Vector2(973,590)})
	var posts := [
		[248,501,"phone"],[161,112,"mix" if k==2 else "papers"],
		[545,134,"drink" if k==1 else "papers"],[638,530,"",-108,0],
		[986,508,"mix" if k==2 else "phone"],[415,215,"",0,-96],
		[829,598,"",108,0],[245,250,"phone"],
		[812,86,""],[1006,229,"phone"],[916,194,"papers"]]
	var count: int = [9,9,11,10][k]
	# Keep some of the original far-wing posts occupied downstairs.
	for i in 2:
		var guard: Dictionary = s.enemies.pop_at(s.enemies.size()-s.last_group+i)
		s.enemies.insert(1+i,guard)
	s.last_group = 3
	for i in count:
		var post: Array = posts[i if i<count-3 else posts.size()+i-count]
		var unit: Dictionary = s.enemies[s.enemies.size()-count+i]
		unit.pos = origin+Vector2(post[0],post[1])
		unit.facing = -PI/2 if post[2] in ["papers","mix"] else PI
		unit.duty = post[2]
		unit.patrol = [unit.pos]
		if post.size()>3:
			unit.patrol.append(unit.pos+Vector2(post[3],post[4]))
	# Alternate the approach side and depth of the suite with each venue.
	var flip := Vector2(-1 if k&1 else 1,-1 if k&2 else 1)
	var center: Vector2 = s.upstairs.get_center()
	var reflect := func(p: Vector2) -> Vector2: return center+(p-center)*flip
	var box := func(r: Rect2) -> Rect2: return Rect2(reflect.call(r.position),r.size*flip).abs()
	for key in ["walls","glass_walls","rooms","props","doors","weapons"]:
		for i in range(first[key],s[key].size()):
			var obj = s[key][i]
			match key:
				"rooms": obj[0] = box.call(obj[0])
				"props": obj.rect = box.call(obj.rect)
				"doors":
					var axis := Vector2.DOWN if obj.vertical else Vector2.RIGHT
					obj.pos = reflect.call(obj.pos+axis*obj.length if axis.dot(flip)<0 else obj.pos)
				"weapons": obj.pos = reflect.call(obj.pos)
				_: s[key][i] = box.call(obj)
	for unit in s.enemies.slice(-count):
		unit.pos = reflect.call(unit.pos)
		unit.patrol = unit.patrol.map(reflect)
		unit.facing = (Vector2.from_angle(unit.facing)*flip).angle()
	s.stairs[1] = reflect.call(s.stairs[1])
	s.clues[1].pos = reflect.call(s.clues[1].pos)
