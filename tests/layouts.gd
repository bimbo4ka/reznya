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
	if s.index>0:
		verify_gates(s)
	var blocks: Array = s.walls.duplicate()
	for prop in s.props:
		blocks.append(prop.rect)
	blocks.append_array(s.glass_walls)
	blocks.append_array(shortcuts)
	for door in s.doors:
		var dim := Vector2(12,door.length) if door.vertical else Vector2(door.length,12)
		blocks.append(Rect2(door.pos-Vector2(6,0) if door.vertical else door.pos-Vector2(0,6),dim))
	# Check the entire corridor and the aligned approaches, even on routes
	# that only use one of the doors.
	var hall: Rect2 = s.gallery
	for block in blocks:
		if hall.intersects(block):
			print("FAIL ",s.code," blocked corridor ",block)
			issues += 1
	var portals := 0
	for door in s.doors:
		if not door.vertical or absf(door.pos.x-hall.get_center().x) != hall.size.x/2+12:
			continue
		portals += 1
		var x := hall.end.x if door.pos.x < hall.position.x else hall.position.x-24
		var passage := Rect2(x,door.pos.y,24,door.length)
		for block in blocks:
			if passage.intersects(block):
				print("FAIL ",s.code," obstructed threshold ",passage)
				issues += 1
	if portals < 2:
		print("FAIL ",s.code," missing corridor entrances")
		issues += 1
	var points := [[s.player_spawn,14,"spawn"]]
	if (s.index<2 and s.memories) or (s.index>=2 and s.memories.size() not in [1,2]):
		print("FAIL ",s.code," unexpected memory count")
		issues += 1
	for memory in s.memories:
		points.append([memory,30,"memory"])
	for post in s.get("reserve_posts",[]):
		points.append([post,16,"reserve post"])
	for guest in s.civilians:
		points.append([guest.pos,16,"guest"])
		points.append([guest.refuge,19,"refuge"])
	var who := 0
	for e in s.enemies:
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
	var boss := Vector2i((s.enemies[-1].pos/STEP).round())
	if grid.is_point_solid(start) or grid.is_point_solid(boss) or not grid.get_id_path(start,boss).is_empty():
		print("FAIL ",s.code," boss reachable before unlock or invalid start/goal")
		issues += 1
	for panel in s.shortcuts:
		var cell := Vector2i((panel.get_center()/STEP).round())
		if grid.get_id_path(start,cell).is_empty():
			print("FAIL ",s.code," shortcut inside locked area ",panel)
			issues += 1
