extends CanvasLayer

# 仅由调试版主场景创建。所有参数改动都属于当前这一局。
@onready var gm: GameManager = $"../GameManager"
@onready var player: Player = $"../Player"
@onready var spawner: EnemySpawner = $"../EnemySpawner"
@onready var hud: HUD = $"../HUD"
var stats: Label
var box: VBoxContainer
var freeze_button: Button
var initial: Array[float] = []
var sliders: Array[HSlider] = []
var frozen := false
var refresh_in := 0.0

func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	gm.game_started.connect(_build)
	gm.game_over.connect(_on_end)

func _build() -> void:
	stats = Label.new()
	box = VBoxContainer.new()
	var panel := PanelContainer.new()
	add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	panel.offset_left = -640
	panel.offset_right = -32
	panel.offset_top = -454
	panel.offset_bottom = 454
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.add_child(box)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	_heading("战斗调试    /    Insert 收起")
	box.add_child(stats)
	stats.add_theme_font_size_override("font_size", 22)
	var row := _row()
	freeze_button = _button(row, "实时观察", _toggle_freeze)
	_button(row, "关闭面板", _close)
	_heading("移速    ·    像素 / 秒")
	initial = [player.config.player_speed, spawner.dragon_speed, spawner.soldier_speed]
	_slider("角色", 0)
	if gm.stage == 3:
		initial[1] = spawner.get_child(0).config.enemy_speed
		_slider("首领", 1)
	else:
		_slider("飞龙", 1)
		_slider("士兵", 2)
	_button(box, "恢复本局初始移速", _restore)
	_heading("本局操作")
	row = _row()
	_button(row, "回满生命", _heal)
	_button(row, "升一级", _level)
	_button(row, "+500 QP", _money)
	_button(row, "满 NP", _charge)
	row = _row()
	_button(row, "剩余 10 秒", _shorten)
	_button(row, "击破本阶段" if gm.stage == 3 else "立即通关", _finish)
	_button(row, "重新开始", gm.restart)
	var hint := Label.new()
	hint.text = "调整对场上及后续敌人生效，重新开始后重置。"
	hint.add_theme_font_size_override("font_size", 20)
	hint.modulate = Color("#94dbd4")
	box.add_child(hint)

func _heading(title: String) -> void:
	var label := Label.new()
	label.text = title
	label.modulate = Color("#ffda8d")
	box.add_child(label)

func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	return row

func _button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _slider(title: String, index: int) -> void:
	var row := _row()
	var caption := Label.new()
	caption.custom_minimum_size.x = 140
	row.add_child(caption)
	var slider := HSlider.new()
	slider.focus_mode = Control.FOCUS_NONE
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.max_value = maxf(400, initial[index])
	slider.step = 1
	slider.value = initial[index]
	caption.text = "%s   %d" % [title, slider.value]
	slider.value_changed.connect(func(value: float) -> void:
		caption.text = "%s   %d" % [title, value]
		_change_speed(index, value))
	row.add_child(slider)
	sliders.append(slider)

func _change_speed(index: int, value: float) -> void:
	gm.debug_changed = true
	if index == 0:
		player.config.player_speed = value
		return
	if gm.stage == 3:
		spawner.get_child(0).config.enemy_speed = value
		return
	var dragon := index == 1
	if dragon:
		spawner.dragon_speed = value
	else:
		spawner.soldier_speed = value
	for enemy: Enemy in spawner.get_children():
		if (enemy.enemy_type in ["dragon", "strong", "dark"]) == dragon:
			enemy.config.enemy_speed = value

func _restore() -> void:
	for i in sliders.size():
		sliders[i].value = initial[i]
		_change_speed(i, initial[i])

func _input(event: InputEvent) -> void:
	if not gm.is_running or gm.is_paused:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_INSERT:
		get_viewport().set_input_as_handled()
		if visible:
			_close()
		elif not get_tree().paused:
			show()
			_toggle_freeze()
			_update_stats()
	elif visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_close()

func _toggle_freeze() -> void:
	# GameManager 在普通暂停时仍处理倒计时，因此同步停用其 _process。
	frozen = not frozen
	get_tree().paused = frozen
	gm.set_process(not frozen)
	freeze_button.text = "实时观察" if frozen else "暂停战斗"
	_update_stats()

func _close() -> void:
	if frozen:
		_toggle_freeze()
	hide()

func _on_end(_victory: bool) -> void:
	# 结算界面接管暂停，不能在这里恢复场景。
	hide()
	frozen = false

func _process(delta: float) -> void:
	if not visible:
		return
	refresh_in -= delta
	if refresh_in <= 0:
		refresh_in = 0.15
		_update_stats()

func _update_stats() -> void:
	stats.text = "%s    ·    %s    ·    %d FPS    ·    %d 秒\nHP %d / %d     Lv.%d     EXP %d / %d     QP %d\n场上 %d    待生成 %d    击败 %d / %d    待拾取 %d" % [
		player.servant_type, "已暂停" if frozen else "实时", Engine.get_frames_per_second(), ceili(gm.time_remaining),
		gm.player_hp, gm.player_max_hp, gm.player_level, gm.player_exp, gm.exp_to_next_level, gm.qp,
		spawner.get_child_count(), spawner.pending.size(), gm.kills, gm.total, gm.uncollected]

func _sync() -> void:
	hud._update_all()
	_update_stats()

func _charge() -> void:
	gm.debug_changed = true
	gm.charge(100)

func _heal() -> void:
	gm.debug_changed = true
	gm.player_hp = gm.player_max_hp
	_sync()

func _level() -> void:
	gm.debug_changed = true
	player.add_exp(gm.exp_to_next_level - gm.player_exp)
	_sync()

func _money() -> void:
	gm.debug_changed = true
	gm.qp += 500
	_sync()

func _shorten() -> void:
	gm.debug_changed = true
	gm.time_remaining = minf(10, gm.time_remaining)
	_sync()

func _finish() -> void:
	gm.debug_changed = true
	_close()
	if gm.stage == 3:
		var boss := spawner.get_node_or_null("OrleansBoss")
		if boss:
			boss.take_damage(boss.hp)
		return
	gm.time_remaining = 0
	gm.time_updated.emit(0)
	gm.win_game()
