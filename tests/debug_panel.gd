extends SceneTree

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var panel := current_scene.get_node("DebugPanel")
	var gm := current_scene.get_node("GameManager") as GameManager
	var sp := current_scene.get_node("EnemySpawner") as EnemySpawner
	key(KEY_INSERT)
	assert(not panel.visible)
	current_scene.get_node("StartScreen").start_button.pressed.emit()
	sp.pending.append("dragon")
	sp.spawn_timer = 0
	sp._process(0)
	gm.take_damage(50)
	key(KEY_INSERT)
	var left := gm.time_remaining
	await process_frame
	await process_frame
	assert(panel.visible and paused and gm.time_remaining == left)
	panel.sliders[1].value = 55
	assert(sp.dragon_speed == 55 and sp.get_child(0).config.enemy_speed == 55)
	panel._restore()
	assert(sp.dragon_speed == 85 and sp.get_child(0).config.enemy_speed == 85)
	panel._money()
	panel._level()
	assert(panel.visible and not current_scene.get_node("LevelChoice").visible)
	panel._heal()
	assert(gm.qp == 500 and gm.player_level == 2 and gm.player_hp == gm.player_max_hp)
	panel._shorten()
	panel.freeze_button.pressed.emit()
	await process_frame
	await process_frame
	assert(not paused and gm.time_remaining < 10)
	key(KEY_ESCAPE)
	assert(not paused and not panel.visible and not gm.is_paused)
	key(KEY_ESCAPE)
	assert(paused and gm.is_paused)
	key(KEY_INSERT)
	assert(not panel.visible)
	key(KEY_ESCAPE)
	key(KEY_INSERT)
	key(KEY_INSERT)
	assert(not paused and not panel.visible)
	key(KEY_INSERT)
	panel._finish()
	assert(current_scene.get_node("LevelChoice").visible)
	current_scene.get_node("LevelChoice").choose(0)
	assert(paused and not panel.visible and not gm.is_running)
	gm.restart()
	await scene_changed
	assert(not paused and current_scene.get_node("GameManager").qp == 0)
	print("Debug panel checks passed")
	quit()
