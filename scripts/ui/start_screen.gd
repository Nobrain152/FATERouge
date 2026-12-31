extends CanvasLayer
class_name StartScreen

## 开始画面

@export var game_manager: GameManager

@onready var start_button: Button = $PanelContainer/VBoxContainer/StartButton

var support := OptionButton.new()
var _selected_servant: String = "Saber"


func _ready() -> void:
	visible = true
	process_mode = Node.PROCESS_MODE_ALWAYS

	if game_manager == null:
		game_manager = get_tree().get_first_node_in_group("game_manager") as GameManager


	var abilities := $"../Abilities"
	var box := $PanelContainer/VBoxContainer
	var records := $"../Records"
	var progress := Label.new()
	progress.text = records.summary()
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress.modulate = Color("#91b9d0")
	progress.tooltip_text = "已获得的成就\n" + "\n".join(records.unlocked)
	progress.mouse_filter = Control.MOUSE_FILTER_STOP
	box.add_child(progress)
	box.add_child(support)
	box.move_child(support, start_button.get_index())
	for s: Array in abilities.SUPPORT:
		support.add_item("Q   御主技能    /    %s    ·    %s    ·    冷却 %d 秒" % [s[0], s[1], s[3]])
	support.selected = abilities.support
	support.item_selected.connect(func(index: int) -> void: abilities.support = index)
	var row := $PanelContainer/VBoxContainer/Classes
	for job: String in ["Saber", "Archer", "Lancer", "Berserker"]:
		var button := Button.new()
		button.name = job
		button.text = "%s\n%s Ⅰ" % [job, Player.Loadout.STARTERS[job]]
		button.icon = load("res://assets/characters/%s.svg" % job.to_lower())
		button.add_theme_constant_override("icon_max_width", 64)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(select_servant.bind(job))
		row.add_child(button)
	select_servant(_selected_servant)


func show_screen() -> void:
	visible = true


func hide_screen() -> void:
	visible = false


func select_servant(servant_name: String) -> void:
	_selected_servant = servant_name
	support.disabled = servant_name == "Berserker"
	support.visible = not support.disabled
	var player := get_tree().get_first_node_in_group("player") as Player
	if player:
		player.servant_type = servant_name
		if not get_tree().has_meta("next_stage") and not game_manager.is_running:
			player.equipment.select_starter(servant_name)
		player._apply_servant_type()
		game_manager.config.player_max_hp = player.config.player_max_hp
		for button: Button in $PanelContainer/VBoxContainer/Classes.get_children():
			button.modulate = Color.WHITE if button.name == servant_name else Color(0.62, 0.7, 0.8)
		$PanelContainer/VBoxContainer/Stats.text = "%s    ·    %s    ·    筋力（基础攻击）%d    ·    武器伤害 %.1f\n耐久（生命）%d    ·    射程 %d    ·    敏捷（移速）%d" % [
			servant_name, player.equipment.summary(), player.base_config.player_attack_damage,
			player.equipment.profiles[0].attack, player.config.player_max_hp,
			player.config.player_attack_range, player.config.player_speed]
		if support.disabled:
			$PanelContainer/VBoxContainer/Stats.text += "\n狂阶无法使用御主技能   ·   每场可复苏 11 次"


func _on_saber_pressed() -> void:
	select_servant("Saber")


func _on_archer_pressed() -> void:
	select_servant("Archer")


func _on_lancer_pressed() -> void:
	select_servant("Lancer")


func _on_berserker_pressed() -> void:
	select_servant("Berserker")


func _on_start_button_pressed() -> void:
	select_servant(_selected_servant)
	hide_screen()
	if game_manager:
		game_manager.start_game()
