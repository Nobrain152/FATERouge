extends Node

# 窗口尺寸与 1920 × 1080 设计视口分离。模式只在首次启动及用户选择时应用。
const PATH := "user://display.cfg"
const SIZES := [
	Vector2i(800, 450), Vector2i(960, 540), Vector2i(1152, 648),
	Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900),
	Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)
]
var selectors: Array[OptionButton] = []
var window: Window
var headless := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	window = get_window()
	headless = DisplayServer.get_name() == "headless"
	if not headless and not window.has_meta("display_initialized"):
		window.set_meta("display_initialized", true)
		var config := ConfigFile.new()
		var target := Vector2i(1280, 720)
		if FileAccess.file_exists(PATH) and config.load(PATH) == OK:
			var saved: Variant = config.get_value("display", "size", target)
			if saved is Vector2i and (saved == Vector2i.ZERO or saved in SIZES):
				target = saved
		_apply(target)
	for menu in [$"../StartScreen", $"../PauseMenu"]:
		var box := menu.get_node("PanelContainer/VBoxContainer") as VBoxContainer
		var row := HBoxContainer.new()
		row.name = "DisplayOptions"
		row.add_theme_constant_override("separation", 24)
		box.add_child(row)
		var anchor := box.get_node("StartButton" if menu is StartScreen else "ResumeButton")
		box.move_child(row, anchor.get_index())
		var label := Label.new()
		label.text = "显示分辨率"
		label.modulate = Color("#94dbd4")
		row.add_child(label)
		var select := OptionButton.new()
		select.name = "Resolution"
		select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		select.custom_minimum_size.y = 48
		row.add_child(select)
		selectors.append(select)
		select.item_selected.connect(_select.bind(select))
		select.get_popup().about_to_popup.connect(_refresh.bind(select))
		menu.visibility_changed.connect(_refresh.bind(select))
		_refresh(select)
	window.size_changed.connect(_sync)

func _usable() -> Rect2i:
	if headless:
		return Rect2i(0, 0, 1920, 1040)
	return DisplayServer.screen_get_usable_rect(window.current_screen)

func _native() -> Vector2i:
	return Vector2i(1920, 1080) if headless else DisplayServer.screen_get_size(window.current_screen)

func _caption(size: Vector2i) -> String:
	return "%d × %d" % [size.x, size.y]

func _refresh(select: OptionButton) -> void:
	var available := _usable().size - Vector2i(24, 56)
	select.clear()
	for size: Vector2i in SIZES:
		if size.x <= available.x and size.y <= available.y:
			select.add_item("窗口    " + _caption(size))
			select.set_item_metadata(select.item_count - 1, size)
	select.add_item("全屏    " + _caption(_native()) + "    ·    原生")
	select.set_item_metadata(select.item_count - 1, Vector2i.ZERO)
	_mark_current(select)

func _mark_current(select: OptionButton) -> void:
	var current := Vector2i.ZERO if window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN] else window.size
	for i in select.item_count:
		if select.get_item_metadata(i) == current:
			select.select(i)
			return
	select.select(-1)
	select.text = "自定义窗口    " + _caption(current)

func _sync() -> void:
	for select in selectors:
		_mark_current(select)

func _select(index: int, source: OptionButton) -> void:
	var target: Vector2i = source.get_item_metadata(index)
	_apply(target)
	_sync()
	if headless:
		return
	var config := ConfigFile.new()
	config.set_value("display", "size", target)
	if config.save(PATH) != OK:
		push_warning("显示设置未能保存")

func _apply(target: Vector2i) -> void:
	if target == Vector2i.ZERO:
		window.mode = Window.MODE_FULLSCREEN
		return
	var area := _usable()
	var available := area.size - Vector2i(24, 56)
	if target.x > available.x or target.y > available.y:
		target = Vector2i.ZERO
		for size: Vector2i in SIZES:
			if size.x <= available.x and size.y <= available.y:
				target = size
		if target == Vector2i.ZERO:
			window.mode = Window.MODE_FULLSCREEN
			return
	window.mode = Window.MODE_WINDOWED
	window.size = target
	if not headless:
		window.position = area.position + (area.size - target) / 2
