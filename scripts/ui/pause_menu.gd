extends CanvasLayer
class_name PauseMenu

## 暂停菜单

@export var game_manager: GameManager

@onready var resume_button: Button = $PanelContainer/VBoxContainer/ResumeButton
@onready var restart_button: Button = $PanelContainer/VBoxContainer/RestartButton


var stats := GridContainer.new()
var details := RichTextLabel.new()

func _ready() -> void:
	visible = false
	var box := $PanelContainer/VBoxContainer
	stats.columns = 4
	stats.add_theme_constant_override("h_separation", 18)
	box.add_child(stats)
	box.move_child(stats, 1)
	details.custom_minimum_size = Vector2(1280, 220)
	details.add_theme_font_size_override("normal_font_size", 21)
	box.add_child(details)
	box.move_child(details, 2)
	process_mode = Node.PROCESS_MODE_ALWAYS

	if game_manager == null:
		game_manager = get_tree().get_first_node_in_group("game_manager") as GameManager


func show_pause() -> void:
	refresh_stats()
	visible = true
	get_tree().paused = true

func refresh_stats() -> void:
	var player := $"../Player" as Player
	var gear := player.equipment
	var growth := gear.growth
	$PanelContainer/VBoxContainer/TitleLabel.text = "灵基状态    /    %s    ·    Lv.%d    ·    HP %d / %d    ·    NP %d%%" % [player.servant_type, game_manager.player_level, game_manager.player_hp, game_manager.player_max_hp, game_manager.np]
	for child in stats.get_children():
		stats.remove_child(child)
		child.queue_free()
	var values := {
		"筋力": player.base_config.player_attack_damage, "生命上限": player.config.player_max_hp,
		"移动速度": roundi(player.config.player_speed), "闪避": player.dodge_rate(),
		"伤害减免": roundi(gear.reduction * 100),
		"QP获取率": growth.amount("QP获取率") + 50 * int(gear.items.get("量子",0)),
		"宝具": growth.amount("宝具") + 22 * int(gear.items.get("星之砂",0))
	}
	var order := ["筋力","生命上限","移动速度","魔力","暴击率","宝具","NP获取率","暴击伤害","近战伤害","远程伤害","攻击速度","攻击射程","伤害减免","闪避","生命回复","吸血","击退","拾取范围","财运","QP获取率"]
	for key: String in order:
		var line := Label.new()
		line.custom_minimum_size.x = 319
		line.add_theme_font_size_override("font_size", 20)
		line.modulate = Color("#ffe094") if stats.get_child_count() < 6 else Color("#a3ded6")
		line.mouse_filter = Control.MOUSE_FILTER_STOP
		line.tooltip_text = growth.NOTES[key]
		var value: int = values.get(key, growth.amount(key))
		var prefix := "+" if key in ["暴击率","暴击伤害","攻击速度","攻击射程","拾取范围","QP获取率","近战伤害","远程伤害","宝具","NP获取率"] else ""
		line.text = "%s  %s%d%s" % [growth.display_name(key),prefix,value,growth.unit(key)]
		stats.add_child(line)
	var text := "武器实值    ·    上方攻速、射程与暴击显示成长加成"
	for profile in player.equipment.profiles:
		text += "\n%s    伤害 %.1f    间隔 %.2fs    射程 %d    幸运（暴击率）%d%%" % [
			profile.weapon if profile.weapon else "初始攻击", profile.attack, profile.cooldown, profile.reach_px, roundi(profile.crit * 100)]
	for item in player.equipment.items:
		text += "\n%s × %d    %s" % [item, player.equipment.items[item], player.equipment.ITEMS[item][1]]
	var bonuses := player.equipment.sets.overview()
	if not bonuses.is_empty():
		text += "\n\n武器套装    ·    " + bonuses
	details.text = text
	details.scroll_to_line(0)


func hide_pause() -> void:
	visible = false
	get_tree().paused = false


func _input(event: InputEvent) -> void:
	if $"../LevelChoice".visible or $PanelContainer/VBoxContainer/DisplayOptions/Resolution.get_popup().visible:
		return
	if event.is_action_pressed("pause"):
		if visible:
			_resume()
		elif game_manager and game_manager.is_running:
			game_manager.pause_game()
			show_pause()


func _resume() -> void:
	if game_manager:
		game_manager.resume_game()
	hide_pause()


func _on_resume_button_pressed() -> void:
	_resume()


func _on_restart_button_pressed() -> void:
	game_manager.restart()
