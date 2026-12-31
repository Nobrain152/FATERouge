extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	seed(42)
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	current_scene.get_node("StartScreen").start_button.pressed.emit()
	var gm := current_scene.get_node("GameManager") as GameManager
	var player := current_scene.get_node("Player") as Player
	var bounds: Vector2 = current_scene.get_node("Background").size
	print("viewport=", bounds)
	var center := bounds / 2.0
	var frames := 0
	var entered := false
	while gm.is_running and frames < 1900:
		assert(not current_scene.get_node("LevelChoice").visible)
		var angle := (player.position - center).angle() + 0.28
		var offset := center + Vector2.from_angle(angle) * 425 - player.position
		if player.position.distance_to(center) > 400:
			entered = true
		if not entered:
			offset = Vector2.RIGHT
		var direction := offset.normalized()
		var best := -INF
		for i in 8:
			var candidate := Vector2.RIGHT.rotated(i * PI / 4)
			var future := player.position + candidate * 90
			if not Rect2(Vector2.ZERO, bounds).grow(-26).has_point(future):
				continue
			var score := offset.normalized().dot(candidate)
			for enemy: Node2D in current_scene.get_node("EnemySpawner").get_children():
				var gap := future.distance_to(enemy.position)
				score -= maxf(0, 130 - gap) * 0.025
			if score > best:
				best = score
				direction = candidate
		Input.action_press("move_left", maxf(-direction.x, 0))
		Input.action_press("move_right", maxf(direction.x, 0))
		Input.action_press("move_up", maxf(-direction.y, 0))
		Input.action_press("move_down", maxf(direction.y, 0))
		for action: String in ["move_left", "move_right", "move_up", "move_down"]:
			if Input.get_action_strength(action) <= 0.01:
				Input.action_release(action)
		frames += 1
		await process_frame
	print("frames=", frames, " hp=", gm.player_hp, " kills=", gm.kills, "/", gm.total, " qp=", gm.qp, " remaining=", gm.time_remaining)
	var sp := current_scene.get_node("EnemySpawner") as EnemySpawner
	print("pending=", sp.pending.size())
	quit(0 if sp.pending.is_empty() and frames >= 1800 and gm.time_remaining <= 0 and gm.player_hp > 0 and paused else 1)
