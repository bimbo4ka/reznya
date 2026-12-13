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
	var points := [[s.player_spawn,14,"spawn"]]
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
