extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	await process_frame
	var settings := current_scene.get_node("DisplaySettings")
	var start := settings.selectors[0] as OptionButton
	var pause := settings.selectors[1] as OptionButton
	assert(start.item_count == 7 and pause.item_count == start.item_count)
	assert(start.get_item_metadata(start.item_count - 1) == Vector2i.ZERO)
	assert(start.get_item_metadata(3) == Vector2i(1280, 720))
	assert(start.is_visible_in_tree())
	settings._apply(Vector2i(3840, 2160))
	await process_frame
	assert(root.size == Vector2i(1600, 900))
	start.item_selected.emit(3)
	await process_frame
	assert(root.size == Vector2i(1280, 720))
	assert(pause.selected == 3 and start.selected == 3)
	print("Title height ", current_scene.get_node("StartScreen/PanelContainer").size.y)
	current_scene.get_node("StartScreen").start_button.pressed.emit()
	var gm := current_scene.get_node("GameManager") as GameManager
	gm.pause_game()
	current_scene.get_node("PauseMenu").show_pause()
	await process_frame
	assert(pause.is_visible_in_tree() and paused)
	var left := gm.time_remaining
	pause.item_selected.emit(1)
	await process_frame
	assert(paused and gm.time_remaining == left)
	assert(root.size == Vector2i(960, 540) and start.selected == 1 and pause.selected == 1)
	print("Display menu checks passed, headless window reports ", root.size)
	quit()
