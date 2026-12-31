extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	current_scene.get_node("StartScreen").start_button.pressed.emit()
	var player := current_scene.get_node("Player") as Player
	var cam := player.get_node("Camera2D") as Camera2D
	var sp := current_scene.get_node("EnemySpawner") as EnemySpawner
	var extent: Vector2 = current_scene.get_node("Background").size
	assert(extent == Vector2(2400, 1350))
	for pos: Vector2 in [Vector2(1200, 675), Vector2(1300, 725), Vector2(20, 20), Vector2(2380, 20), Vector2(20, 1330), extent - Vector2(20, 20)]:
		player.position = pos
		cam.reset_smoothing()
		cam.force_update_scroll()
		await process_frame
		var center := cam.get_screen_center_position()
		print("player=", pos, " camera=", center)
		assert(center.distance_to(pos.clamp(Vector2(960, 540), extent - Vector2(960, 540))) < 2)
		for i in 5:
			sp.spawn_timer = 0
			sp._process(0)
			assert(Rect2(Vector2.ZERO, extent).has_point(sp.get_child(-1).position))
	print("Camera checks passed")
	quit()
