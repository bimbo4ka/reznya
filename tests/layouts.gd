extends SceneTree
const Levels := preload("res://scripts/data/level_data.gd")
var count := 0
var issues := 0

func _initialize() -> void:
	for level in Levels.get_levels():
		verify(level)
	if issues==0:
		print("PASS 6 floor plans, ",count," spawn, patrol and pickup locations")
	quit(int(issues!=0))

func verify(s: Dictionary) -> void:
	var shortcuts: Array = s.get("shortcuts",[])
	var stashes := 0
	for note in s.clues:
		if note.is_stash:
			stashes += 1
	if stashes!=int(s.index>0) or (s.index>0 and shortcuts.size() not in [1,2]) or (s.index==0 and shortcuts):
		print("FAIL ",s.code," unexpected stash or shortcut count")
		issues += 1
	if s.index==0:
		var areas := {}
		for room in s.rooms:
			areas[room[1]] = room[0].get_area()
		if areas["КАБИНЕТ"]*5 > areas["ПАРКЕТ"]:
			print("FAIL Pink Step manager office exceeds one fifth of the studio")
			issues += 1
		if areas["ПАРКЕТ"] < 2*areas["РЕСЕПШН"] or areas["ПАРКЕТ"] != areas.values().max():
			print("FAIL Pink Step studio must dominate the floor plan")
			issues += 1
	verify_gates(s)
	if (s.index<2)!=bool(s.civilians.size()):
		print("FAIL crowd ",s.code)
		issues += 1
	var blocks: Array = s.walls.duplicate()
	for prop in s.props:
		if not prop.solid:
			for obstacle in s.props:
				if obstacle.solid and prop.rect.intersects(obstacle.rect):
					print("FAIL ",s.code," decor overlaps ",obstacle.label)
					issues += 1
			continue
		for solid in blocks+s.glass_walls+shortcuts:
			if prop.rect.grow(64).intersects(solid):
				print("FAIL ",s.code," overlapping ",prop.label," ",prop.rect," and ",solid)
				issues += 1
		blocks.append(prop.rect)
	blocks.append_array(s.glass_walls)
	blocks.append_array(shortcuts)
	for door in s.doors:
		var dim := Vector2(12,door.length) if door.vertical else Vector2(door.length,12)
		blocks.append(Rect2(door.pos-Vector2(6,0) if door.vertical else door.pos-Vector2(0,6),dim))
	# Any door can now be an approach. Check both landings on either axis.
	for door in s.doors:
		var axis := Vector2.DOWN if door.vertical else Vector2.RIGHT
		var center: Vector2 = door.pos+axis*door.length*0.5
		for side in [-1,1]:
			var landing := center+axis.orthogonal()*float(side)*55
			for block: Rect2 in blocks:
				if block.grow(16).has_point(landing):
					print("FAIL ",s.code," blocked door approach ",landing," by ",block)
					issues += 1
	var points := [[s.player_spawn,14,"spawn"]]
	for landing in s.get("stairs",[]):
		points.append([landing,44,"stairs"])
	if (s.index<2 and s.memories) or (s.index>=2 and s.memories.size() not in [1,2]):
		print("FAIL ",s.code," unexpected memory count")
		issues += 1
	for memory in s.memories:
		points.append([memory,30,"memory"])
	for post in s.get("reserve_posts",[]):
		points.append([post,16,"reserve post"])
	for guest in s.civilians:
		for door in s.doors:
			var end: Vector2 = door.pos+(Vector2.DOWN if door.vertical else Vector2.RIGHT)*door.length
			for point in [guest.pos,guest.refuge]:
				if Geometry2D.get_closest_point_to_segment(point,door.pos,end).distance_to(point)<90:
					print("FAIL ",s.code," civilian near door ",point)
					issues += 1
		points.append([guest.pos,16,"guest"])
		points.append([guest.refuge,19,"refuge"])
	var who := 0
	for e in s.enemies:
		for other in s.enemies.slice(0,who):
			if e.pos.distance_to(other.pos)<160:
				print("FAIL ",s.code," posts ",e.pos,other.pos)
				issues += 1
		if s.safe.has_point(e.pos):
			print("FAIL ",s.code," enemy inside safe zone")
			issues += 1
		for p in e.patrol:
			points.append([p,15,"enemy %d"%who])
		who += 1
	for e in s.weapons+s.clues:
		points.append([e.pos,19 if e.get("is_stash",false) else 6,e.id])
	if s.boss_hp not in [2,3]:
		print("FAIL ",s.code," boss HP ",s.boss_hp)
		issues += 1
	for p in s.tapes+s.panels+s.get("terminals",[]):
		points.append([p,9,"objective"])
	for p in points:
		count += 1
		for area in blocks:
			var limit: Vector2 = p[0].clamp(area.position,area.end)
			if limit.distance_to(p[0])<p[1]:
				print("FAIL ",s.code," ",p[2]," at ",p[0]," intersects ",area)
				issues += 1

# Give the player every breakable opening. Only permanent walls and locked gates
# should keep the final area unreachable until the objectives are complete.
func verify_gates(s: Dictionary) -> void:
	const STEP := 8.0
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO,Vector2i((s.bounds/STEP).ceil()))
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var solids: Array = s.walls.duplicate()
	for index in s.gates:
		var d: Dictionary = s.doors[index]
		var span := Vector2.DOWN if d.vertical else Vector2.RIGHT
		solids.append(Rect2(d.pos,span*d.length).grow(6))
	for wall in solids:
		var a := Vector2i((wall.grow(13).position/STEP).ceil()).max(Vector2i.ZERO)
		var b := Vector2i((wall.grow(13).end/STEP).floor()).min(grid.region.end-Vector2i.ONE)
		grid.fill_solid_region(Rect2i(a,b-a+Vector2i.ONE))
	var start := Vector2i((s.player_spawn/STEP).round())
	var upper := start
	if s.has("stairs"):
		upper = Vector2i((s.stairs[1]/STEP).round())
		if grid.get_id_path(start,Vector2i((s.stairs[0]/STEP).round())).is_empty():
			print("FAIL stairs ",s.code)
			issues += 1
	var boss := Vector2i((s.enemies[-1].pos/STEP).round())
	if grid.is_point_solid(start) or grid.is_point_solid(boss) or not grid.get_id_path(upper,boss).is_empty():
		print("FAIL ",s.code," boss reachable before unlock or invalid start/goal")
		issues += 1
	# All guards outside the final group must be reachable before the gates open.
	for unit in s.enemies.slice(0,s.enemies.size()-s.last_group):
		var post := Vector2i((unit.pos/STEP).round())
		if grid.get_id_path(upper if s.has("stairs") and s.upstairs.has_point(unit.pos) else start,post).is_empty():
			print("FAIL ",s.code," guard behind gate ",unit.pos)
			issues += 1
	for panel in s.shortcuts:
		var cell := Vector2i((panel.get_center()/STEP).round())
		if grid.get_id_path(start,cell).is_empty():
			print("FAIL ",s.code," shortcut inside locked area ",panel)
			issues += 1
