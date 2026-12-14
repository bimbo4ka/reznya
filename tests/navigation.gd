extends SceneTree

var failures := 0
var count := 0

func _initialize() -> void:
	test.call_deferred()

func test() -> void:
	var state = root.get_node("GameState")
	state.use_profile("")
	state.prefs.source = ""
	for i in 6:
		state.start_level(i)
		await scene_changed
		for j in 5:
			await physics_frame
		var w = current_scene
		var data: Dictionary = w._level_data
		var map: RID = w._nav_region.get_navigation_map()
		var points: Array = [data.exit_rect.get_center()]
		points.append_array(data.get("reserve_posts",[]))
		for guest in data.civilians:
			points.append_array([guest.pos,guest.refuge])
		for e in data.enemies:
			points.append_array(e.patrol)
		for l in [data.clues,data.weapons]:
			for item in l:
				points.append(item.pos)
		for key in ["tapes","panels","terminals"]:
			points.append_array(data.get(key,[]))
		for target in points:
			var path := NavigationServer2D.map_get_path(map,data.player_spawn,target,true)
			count += 1
			if path.is_empty() or path[-1].distance_to(target)>6.0:
				failures += 1
				print("FAIL ",i+1," ",target," path end ",path[-1] if path else Vector2.ZERO)
		for door in w._doors:
			var c: Vector2 = door.get_frame_center()
			var n := Vector2.RIGHT if door.vertical else Vector2.DOWN
			var through := NavigationServer2D.map_get_path(map,c+n*55,c-n*55,true)
			count += 1
			var distance := 0.0
			for j in range(1,through.size()):
				distance += through[j-1].distance_to(through[j])
			if through.is_empty() or through[0].distance_to(c+n*55)>3 or through[-1].distance_to(c-n*55)>3 or distance>112:
				failures += 1
				print("FAIL ",i+1," door ",c," obstructed ",through)
		if not w._civilians.is_empty():
			for guard in w._enemies:
				guard.set_physics_process(false)
			w.begin_combat()
			w.warn_crowd(data.player_spawn,5000)
			for tick in 210:
				await physics_frame
			for guest in w._civilians:
				count += 1
				if guest.state!=guest.State.COWER or guest.position.distance_to(guest.refuge)>13:
					failures += 1
					print("FAIL ",i+1," civilian shelter ",guest.position," -> ",guest.refuge)
	root.get_node("AudioSynth").stop_music()
	for i in 32:
		OS.delay_msec(6)
		await process_frame
	print("PASS " if failures==0 else "FAIL ",count," navigable patrols, items and exits")
	quit(int(failures>0))
