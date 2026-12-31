extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var failures := 0
	for job: String in ["Saber", "Archer", "Lancer", "Berserker"]:
		for kind: String in ["dragon", "soldier"]:
			change_scene_to_file("res://scenes/main.tscn")
			await scene_changed
			var start := current_scene.get_node("StartScreen") as StartScreen
			var player := current_scene.get_node("Player") as Player
			var gm := current_scene.get_node("GameManager") as GameManager
			var sp := current_scene.get_node("EnemySpawner") as EnemySpawner
			start.select_servant(job)
			start.start_button.pressed.emit()
			sp.pending.assign([kind])
			sp.spawn_timer = 0
			sp._process(0)
			var enemy := sp.get_child(0) as Enemy
			enemy.position = player.position - Vector2(36, 0)
			player.equipment.profiles[0].remaining = 10.0
			for i in 5:
				await physics_frame
			var hp := gm.player_hp
			var gap := player.position.distance_to(enemy.position)
			Input.action_press("move_right")
			for i in 96:
				await physics_frame
			Input.action_release("move_right")
			var gained := player.position.distance_to(enemy.position) - gap
			print(job, " / ", kind, " gained=", gained, " HP=", hp, " -> ", gm.player_hp)
			if hp >= gm.player_max_hp or gm.player_hp != hp or gained < 135.0:
				failures += 1
	print("Escape failures: ", failures)
	quit(failures)
