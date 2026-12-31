extends SceneTree

var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	seed(38)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var gm := current_scene.get_node("GameManager") as GameManager
	var sp := current_scene.get_node("EnemySpawner") as EnemySpawner
	var player := current_scene.get_node("Player") as Player
	var start := current_scene.get_node("StartScreen") as StartScreen
	check(not gm.is_running and start.visible, "title")
	start.start_button.pressed.emit()
	check(gm.time_remaining == 30.0 and sp.spawn_timer == 0.7, "short round settings")
	var dragons := sp.pending.count("dragon")
	var soldiers := sp.pending.count("soldier")
	check(dragons >= 20 and dragons <= 30 and soldiers >= 15 and soldiers <= 20, "roster")
	check(gm.total == dragons + soldiers and gm.is_running, "total")
	gm.pause_game()
	var before := gm.time_remaining
	await process_frame
	await process_frame
	check(paused and gm.time_remaining == before, "pause")
	gm.resume_game()
	Input.action_press("move_left")
	var x := player.position.x
	for i in 5:
		await physics_frame
	Input.action_release("move_left")
	check(player.position.x < x, "movement")
	sp.pending.sort()
	sp.pending.reverse()
	sp.spawn_timer = 0
	sp._process(0)
	var first := sp.get_child(0) as Enemy
	gm.player_hp = 50
	player.equipment.growth.totals["吸血"] = 10
	first.position = player.position + Vector2(106, 0)
	for i in 25:
		await physics_frame
	check(first.enemy_type == "dragon" and first.hp == 8, "automatic anti-air")
	gm.config.exp_drop_chance = 1
	first.position = player.position
	check(gm.player_hp == 51 and player.drain_remainder == 20, "sweep drain")
	player.deal_damage(first, 1000)
	check(gm.player_hp == 52 and player.drain_remainder == 0, "no overkill drain")
	player.equipment.growth.totals.clear()
	first.take_damage(10)
	for i in 6:
		await physics_frame
	check(gm.player_exp == 10 and gm.kills == 1 and gm.is_running, "orb and no premature win")
	player.add_exp(40)
	var choices := current_scene.get_node("LevelChoice")
	check(gm.player_level == 2 and not choices.visible and not paused, "level up")
	while not sp.pending.is_empty():
		sp.spawn_timer = 0
		sp._process(0)
		var enemy := sp.get_child(-1) as Enemy
		check(enemy.hp == (20 if enemy.enemy_type == "dragon" else 10), "short round HP")
		enemy.take_damage(enemy.hp)
	await process_frame
	check(choices.visible and paused, "settle on clear")
	var count := gm.pending_levels.size()
	while choices.visible:
		choices.choose(0)
	check(paused and player.equipment.growth.history.size() == count, "growth applied")
	check(gm.cleared and gm.kills == gm.total and paused, "clear")
	check(gm.qp >= dragons * 4 + soldiers * 3 and gm.qp <= dragons * 6 + soldiers * 4, "QP")
	current_scene.get_node("GameOverScreen").restart_button.pressed.emit()
	await scene_changed
	gm = current_scene.get_node("GameManager")
	check(gm.is_running and not paused and gm.qp == 0 and gm.kills == 0 and gm.player_level == 1, "retry")
	gm._process(29.9)
	check(gm.is_running and gm.time_remaining > 0, "still running before 30 seconds")
	gm._process(0.11)
	check(paused and not gm.cleared and gm.time_remaining == 0 and current_scene.get_node("GameOverScreen").message_label.text.contains("30 秒"), "survival")
	gm.restart()
	await scene_changed
	gm = current_scene.get_node("GameManager")
	gm.add_exp(50)
	gm.take_damage(100)
	check(gm.pending_levels.is_empty() and not current_scene.get_node("LevelChoice").visible, "no rewards on loss")
	check(paused and gm.player_hp == 0 and current_scene.get_node("GameOverScreen").visible, "defeat")
	print("Orleans checks: ", failures, " failures")
	quit(failures)
