extends SceneTree
var game
var state
var count := 0
var save_images := false
var failures := 0

func _initialize() -> void:
	start.call_deferred()

func wait_frames(n:=4) -> void:
	for i in n:
		await process_frame

func shot(tag: String) -> void:
	await wait_frames(6)
	if not save_images:
		return
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("res://.godot/flat-"+tag+".png")
	var err := root.get_texture().get_image().save_png(path)
	if err!=OK:
		failures += 1
	count += 1

func start() -> void:
	state = root.get_node("GameState")
	state.use_profile("")
	state.prefs.source = ""
	state.prefs.restore_keys()
	save_images = DisplayServer.get_name()!="headless"
	for n in range(1,7):
		state.start_level(n-1)
		await scene_changed
		game = current_scene
		await wait_frames(10)
		var player: CharacterBody2D = game._player
		var occupied := 0
		for unit in game._enemies:
			if unit.duty!="":
				occupied += 1
				if unit.patrol_points.size()!=1 or unit.position!=unit.patrol_points[0]:
					print("FAIL misplaced duty ",unit.duty)
					failures += 1
		if occupied==0 or occupied==game._enemies.size():
			print("FAIL missing mix of duties and security posts ",n)
			failures += 1
		var nav = game._nav_region
		var viewport: SubViewport = game.get_node("Field/Pixels")
		print("Chapter ",n," actors ",game._enemies.size()," polygons ",nav.navigation_polygon.get_polygon_count()," pixels ",viewport.size," override ",viewport.size_2d_override," hero at ",player.get_global_transform_with_canvas().origin," zoom ",player._camera.zoom)
		if game._enemies.size()!=game._total_enemies or player.hp!=state.prefs.hearts or game._hud._capacity!=player.hp or state.run.entered or nav.navigation_polygon.get_polygon_count()==0 or viewport.size!=Vector2i(640,360):
			failures += 1
		await shot(str(n)+"entry")
		if not save_images:
			continue
		for e in game._enemies:
			e.set_physics_process(false)
		player.set_physics_process(false)
		# Capture the complete layout without changing the gameplay camera.
		var camera: Camera2D = player._camera
		var zoom := camera.zoom
		var origin := player.position
		var bounds: Vector2 = game._level_data.get("lower_bounds",game._level_data.bounds)
		camera.zoom = Vector2.ONE*minf(1200/bounds.x,660/bounds.y)
		player.position = bounds/2
		camera.offset = Vector2.ZERO
		camera.reset_smoothing()
		camera.force_update_scroll()
		game._hud.hide()
		player.hide()
		await shot(str(n)+"plan")
		if game.stairs:
			camera.zoom = Vector2.ONE*0.88
			player.position = game._level_data.upstairs.get_center()
			camera.reset_smoothing()
			camera.force_update_scroll()
			await shot(str(n)+"upper")
		game._hud.show()
		player.show()
		player.position = origin
		camera.zoom = zoom
		game.begin_combat()
		var places := [[Vector2(534,353),Vector2(1022,517)],[Vector2(524,404),Vector2(1100,360)],[Vector2(741,505),Vector2(1100,295)],[Vector2(790,712),Vector2(238,706)],[Vector2(760,591),Vector2(420,582)],[Vector2(810,575),Vector2(909,1024)]]
		if n==4:
			places[3].append(Vector2(1312,735))
		for j in places[n-1].size():
			player.global_position = places[n-1][j]
			player._camera.offset = Vector2.ZERO
			player._camera.reset_smoothing()
			player._camera.force_update_scroll()
			await shot(str(n)+"map"+str(j))
			if j==0:
				state.run.mono = true
				await shot(str(n)+"mono")
				state.run.mono = false
	root.get_node("AudioSynth").stop_music()
	for i in 32:
		OS.delay_msec(6)
		await process_frame
	if failures:
		print("FAIL ",failures," scenes")
	else:
		print("PASS 6 stage starts and ",count," rendered frames")
	quit(int(failures>0))
