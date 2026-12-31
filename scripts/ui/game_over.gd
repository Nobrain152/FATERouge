extends CanvasLayer
class_name GameOverScreen

## 游戏结束画面 - 胜利或失败

@export var game_manager: GameManager

@onready var title_label: Label = $PanelContainer/VBoxContainer/TitleLabel
@onready var message_label: Label = $PanelContainer/VBoxContainer/MessageLabel
@onready var restart_button: Button = $PanelContainer/VBoxContainer/RestartButton


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS

	if game_manager == null:
		game_manager = get_tree().get_first_node_in_group("game_manager") as GameManager

	var shop_button := Button.new()
	shop_button.name = "OpenShop"
	shop_button.text = "进入商店"
	shop_button.pressed.connect($"../Shop".open)
	restart_button.add_sibling(shop_button)
	var report := Button.new()
	report.name = "Report"
	report.text = "战斗统计"
	shop_button.add_sibling(report)
	report.pressed.connect(_report)
	var advance := Button.new()
	advance.name = "Advance"
	advance.pressed.connect(game_manager.advance)
	shop_button.add_sibling(advance)
	restart_button.text = "从第一关重新开始"
	var home := Button.new()
	home.text = "返回职阶选择"
	home.pressed.connect(func() -> void:
		get_tree().paused = false
		get_tree().reload_current_scene())
	shop_button.add_sibling(home)
	if game_manager:
		game_manager.game_over.connect(_on_game_over)


func show_screen(victory: bool) -> void:
	visible = true
	get_tree().paused = true

	var place: String = GameManager.Campaign.BOOK[game_manager.chapter].name
	var next := $PanelContainer/VBoxContainer/Advance
	next.visible = victory and game_manager.stage < 3
	$PanelContainer/VBoxContainer/OpenShop.visible = next.visible
	if next.visible:
		next.text = "跳过商店    ·    " + game_manager.stage_titles[game_manager.stage]
	if victory:
		title_label.text = "胜利!"
		title_label.add_theme_color_override("font_color", Color.GREEN)
		message_label.text = "已消灭全部敌人" if game_manager.cleared else "成功存活 %d 秒" % int(game_manager.config.survival_time)
	else:
		title_label.text = "失败"
		title_label.add_theme_color_override("font_color", Color.RED)
		message_label.text = "生命值耗尽" if game_manager.player_hp <= 0 else "未在时限内完成讨伐"
	if victory and game_manager.stage == 3:
		if game_manager.cleared:
			title_label.text = place + "  ·  讨伐通关"
			message_label.text = "三阶段击破    ·    用时 %.1f 秒    ·    奖励 +%d QP" % [game_manager.elapsed, game_manager.config.boss_reward]
		else:
			title_label.text = place + "  ·  生存通关"
			message_label.text = "存活 %d 秒    ·    未获得讨伐奖励与章节道具" % int(game_manager.config.boss_time)
	update_summary()
	if victory and game_manager.stage == 3 and game_manager.chapter <= 7 and not game_manager.debug_changed:
		message_label.text += "\n远征进度已保存" if $"../Records".checkpoint() else "\n远征进度保存失败"

func update_summary() -> void:
	message_label.text = message_label.text.get_slice("\n", 0)
	message_label.text += "\n击败 %d / %d    ·    Lv.%d    ·    %d QP" % [
		game_manager.kills, game_manager.total, game_manager.player_level, game_manager.qp]
	message_label.text += "\n受击 %d 次    ·    技能 %d 次" % [game_manager.hits_taken, game_manager.skills_used]
	var records := $"../Records"
	if game_manager.stage == 3 and game_manager.player_hp > 0 and not game_manager.debug_changed and (game_manager.chapter != 8 or game_manager.cleared):
		var id := game_manager.chapter
		var book := GameManager.Campaign.BOOK
		if id < 7:
			var next_id := id + 1
			message_label.text += "\n%s已解锁" % book[next_id].name
			if not records.campaign.playable(next_id):
				message_label.text += "（内容未开放）"
		if records.campaign.last_ending != "":
			message_label.text += "\n" + ("普通结局" if records.campaign.last_ending == "NORMAL_END" else "隐藏结局")
		if game_manager.cleared:
			message_label.text += "\n「%s」%s" % [book[id].item, "已获得" if records.new_item else "已收录"]
	if game_manager.debug_changed:
		message_label.text += "\n调试局 · 不保存成就与章节进度"
	elif not records.new_titles.is_empty():
		message_label.text += "\n新成就    " + "  /  ".join(records.new_titles)


func hide_screen() -> void:
	visible = false
	get_tree().paused = false


func _on_game_over(victory: bool) -> void:
	if victory and not game_manager.pending_levels.is_empty():
		$"../LevelChoice".settle()
		return
	show_screen(victory)


func _on_restart_button_pressed() -> void:
	game_manager.restart()

func _report() -> void:
	var panel := PanelContainer.new()
	panel.name = "DamageReport"
	add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -410
	panel.offset_right = 410
	panel.offset_top = -340
	panel.offset_bottom = 340
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	var data := game_manager.output
	var keys := data.keys()
	keys.sort_custom(func(a: String,b: String) -> bool: return data[a] > data[b])
	var total := 0
	for key in keys:
		total += int(data[key])
	var title := Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text = "本关有效伤害   %d    ·    %.1f 秒    ·    %.1f DPS" % [total, game_manager.elapsed, total / maxf(game_manager.elapsed, 0.01)]
	col.add_child(title)
	for key in keys:
		var bar := ProgressBar.new()
		bar.max_value = maxi(1, total)
		bar.value = data[key]
		bar.show_percentage = false
		bar.custom_minimum_size.y = 48
		var ink := StyleBoxFlat.new()
		ink.bg_color = Color("#185968") if key != "宝具" else Color("#855636")
		bar.add_theme_stylebox_override("fill", ink)
		col.add_child(bar)
		var label := Label.new()
		bar.add_child(label)
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.text = "    %s     ·     %d     ·     %.1f%%" % [key, data[key], data[key] * 100.0 / maxi(1, total)]
	var close := Button.new()
	close.text = "返回结算"
	col.add_child(close)
	$PanelContainer.hide()
	close.pressed.connect(func() -> void:
		panel.queue_free()
		$PanelContainer.show())
	close.grab_focus()
