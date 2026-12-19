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
		# A new region may still be syncing after the scene has changed.
		var ready := false
		for tick in 120:
			if NavigationServer2D.map_get_iteration_id(map)>0 and NavigationServer2D.map_get_closest_point_owner(map,data.player_spawn)==w._nav_region.get_rid():
				ready = true
				break
			await physics_frame
		if not ready:
			failures += 1
			print("FAIL ",i+1," navigation region did not synchronize")
		var points: Array = [data.exit_rect.get_center()]
		if i==0:
			var rooms := {}
			for room in data.rooms:
				rooms[room[1]] = true
				var center: Vector2 = room[0].get_center()
				var reachable := NavigationServer2D.map_get_closest_point(map,center)
				if not room[0].has_point(reachable):
					failures += 1
					print("FAIL studio room has no walkable floor ",room[1])
				points.append(reachable)
			if rooms.size()!=11:
				failures += 1
				print("FAIL expected 11 studio rooms")
		points.append_array(data.get("reserve_posts",[]))
		for guest in data.civilians:
			points.append_array([guest.pos,guest.refuge])
		for e in data.enemies:
			points.append_array(e.patrol)
		for l in [data.clues,data.weapons]:
			for item in l:
				points.append(item.pos)
		for key in ["tapes","panels","terminals","memories"]:
			points.append_array(data.get(key,[]))
		points.append_array(data.get("stairs",[]))
		for target in points:
			var source: Vector2 = data.stairs[1] if data.has("stairs") and data.upstairs.has_point(target) else data.player_spawn
			var path := NavigationServer2D.map_get_path(map,source,target,true)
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
		if i==0:
			continue
		if not w._stash or w._stash.unlocked or w._shortcuts.is_empty():
			failures += 1
			print("FAIL missing stash or panel ",i+1)
			continue
		for panel in w._shortcuts:
			var center: Vector2 = panel.position
			var normal := Vector2.DOWN if panel.bounds.size.x>24 else Vector2.RIGHT
			var start := center-normal*50
			count += 1
			if NavigationServer2D.map_get_closest_point(map,center).distance_to(center)<24:
				failures += 1
				print("FAIL shortcut initially walkable ",center)
			w._player.position = start
			if i==1:
				w.fire_gun(start,normal,LevelData.WEAPONS.pistol,true)
				for tick in 6:
					await physics_frame
				if panel.broken:
					failures += 1
					print("FAIL pistol breached panel")
				w.fire_gun(start,normal,LevelData.WEAPONS.shotgun,true)
			elif i==2:
				w.spawn_thrown_weapon("mic_stand",start,normal)
			else:
				w._player.weapon_id = "mic_stand"
				w._player._perform_melee_hit(LevelData.WEAPONS.mic_stand,normal)
			for tick in 9:
				await physics_frame
			var path := NavigationServer2D.map_get_path(map,start,center+normal*50,true)
			if not panel.broken or panel.collision_layer!=0 or path.is_empty() or NavigationServer2D.map_get_closest_point(map,center).distance_to(center)>1:
				failures += 1
				print("FAIL blocked breach ",i+1," ",center)
		var stash = w._stash
		w._player.position = stash.position-Vector2.RIGHT*38
		if i%2==0:
			w._player.weapon_id = "katana"
			w._player._perform_melee_hit(LevelData.WEAPONS.katana,Vector2.RIGHT)
		else:
			w.fire_gun(w._player.position,Vector2.RIGHT,LevelData.WEAPONS.shotgun,true)
			for tick in 6:
				await physics_frame
		if not stash.unlocked or stash.collected or w.has_stash_code:
			failures += 1
			print("FAIL forced stash ",i+1)
	# The final breach and lock still have active WAV playbacks in headless mode.
	paused = true
	var audio = root.get_node("AudioSynth")
	audio.stop_music()
	for player in audio.get_children():
		if player is AudioStreamPlayer or player is AudioStreamPlayer2D:
			player.stop()
	for i in 32:
		OS.delay_msec(6)
		await process_frame
	print("PASS " if failures==0 else "FAIL ",count," navigable patrols, items and exits")
	quit(int(failures>0))
