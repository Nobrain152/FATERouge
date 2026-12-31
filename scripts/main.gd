extends Node

## 主场景 - 整合所有游戏系统

@onready var _game_manager: GameManager = $GameManager
@onready var _player: Player = $Player
@onready var _enemy_spawner: EnemySpawner = $EnemySpawner
@onready var _hud: HUD = $HUD
@onready var _start_screen: StartScreen = $StartScreen


func _ready() -> void:
	print("FGO土豆兄弟原型已启动")
	_setup_signals()
	var map := preload("res://scripts/ui/chapter_map.gd").new()
	map.name = "ChapterMap"
	add_child(map)
	_setup_input_actions()
	if OS.is_debug_build():
		var debug_panel := preload("res://scripts/ui/debug_panel.gd").new()
		debug_panel.name = "DebugPanel"
		add_child(debug_panel)
	_hud.hide_hud()
	_player.visible = false
	_game_manager.game_started.connect(_player.show)
	get_viewport().size_changed.connect(_resize_arena)
	_resize_arena()
	_player.position = $Background.size * 0.5
	$Player/Camera2D.reset_smoothing()
	if get_tree().has_meta("try_loadout"):
		_player.equipment = get_tree().get_meta("try_loadout")
		_game_manager.debug_changed = get_tree().get_meta("debug_carry", false)
		get_tree().remove_meta("debug_carry")
		get_tree().remove_meta("try_loadout")
	if get_tree().has_meta("retry_orleans"):
		$Abilities.support = get_tree().get_meta("support_choice", 0)
		get_tree().remove_meta("support_choice")
		_start_screen.select_servant(get_tree().get_meta("retry_orleans"))
		get_tree().remove_meta("retry_orleans")
		_start_screen._on_start_button_pressed()
		if get_tree().has_meta("carry_qp"):
			_game_manager.qp = get_tree().get_meta("carry_qp")
			get_tree().remove_meta("carry_qp")
			_hud._update_all()

func _resize_arena() -> void:
	var view := get_viewport().get_visible_rect().size
	var extent := Vector2(2400, 1350)
	$Background.size = extent
	$Player/Camera2D.limit_right = int(extent.x)
	$Player/Camera2D.limit_bottom = int(extent.y)
	$Player/Camera2D.zoom = Vector2.ONE * maxf(1.0, maxf(view.x / 1920.0, view.y / 1080.0))


func _setup_signals() -> void:
	_game_manager.game_started.connect(_hud.show_hud)
	_game_manager.level_up.connect(_player.on_level_up)

	# 连接 HUD
	_hud.game_manager = _game_manager

	# 连接 StartScreen
	_start_screen.game_manager = _game_manager


func _setup_input_actions() -> void:
	# 确保输入动作存在（如果未在项目设置中定义）
	if not InputMap.has_action("move_up"):
		InputMap.add_action("move_up")
		var key := InputEventKey.new()
		key.keycode = KEY_W
		InputMap.action_add_event("move_up", key)
		key = InputEventKey.new()
		key.keycode = KEY_UP
		InputMap.action_add_event("move_up", key)

	if not InputMap.has_action("move_down"):
		InputMap.add_action("move_down")
		var key := InputEventKey.new()
		key.keycode = KEY_S
		InputMap.action_add_event("move_down", key)
		key = InputEventKey.new()
		key.keycode = KEY_DOWN
		InputMap.action_add_event("move_down", key)

	if not InputMap.has_action("move_left"):
		InputMap.add_action("move_left")
		var key := InputEventKey.new()
		key.keycode = KEY_A
		InputMap.action_add_event("move_left", key)
		key = InputEventKey.new()
		key.keycode = KEY_LEFT
		InputMap.action_add_event("move_left", key)

	if not InputMap.has_action("move_right"):
		InputMap.add_action("move_right")
		var key := InputEventKey.new()
		key.keycode = KEY_D
		InputMap.action_add_event("move_right", key)
		key = InputEventKey.new()
		key.keycode = KEY_RIGHT
		InputMap.action_add_event("move_right", key)

	if not InputMap.has_action("attack"):
		InputMap.add_action("attack")
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("attack", mb)

	if not InputMap.has_action("pause"):
		InputMap.add_action("pause")
		var key := InputEventKey.new()
		key.keycode = KEY_ESCAPE
		InputMap.action_add_event("pause", key)
