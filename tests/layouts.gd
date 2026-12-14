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
	var blocks: Array = s.walls.duplicate()
	for prop in s.props:
		blocks.append(prop.rect)
	blocks.append_array(s.glass_walls)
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
		points.append([e.pos,6,e.id])
	for p in s.goals+s.tapes+s.panels+s.get("terminals",[]):
		points.append([p,9,"objective"])
	for p in points:
		count += 1
		for area in blocks:
			var limit: Vector2 = p[0].clamp(area.position,area.end)
			if limit.distance_to(p[0])<p[1]:
				print("FAIL ",s.code," ",p[2]," at ",p[0]," intersects ",area)
				issues += 1
