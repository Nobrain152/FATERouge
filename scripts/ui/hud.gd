extends CanvasLayer
class_name HUD

## HUD - 显示血条、计时器、经验条

@export var game_manager: GameManager

@onready var hp_bar: ProgressBar = $MarginContainer/VBoxContainer/HpBar
@onready var hp_label: Label = $MarginContainer/VBoxContainer/HpBar/HpLabel
@onready var exp_bar: ProgressBar = $MarginContainer/VBoxContainer/ExpBar
@onready var exp_label: Label = $MarginContainer/VBoxContainer/ExpBar/ExpLabel
@onready var timer_label: Label = $MarginContainer/VBoxContainer/TimerLabel
@onready var level_label: Label = $MarginContainer/VBoxContainer/LevelLabel


var energy := Label.new()

func _ready() -> void:
	energy.position = Vector2(42, 275)
	energy.add_theme_constant_override("outline_size", 5)
	add_child(energy)
	visible = false

func _process(_delta: float) -> void:
	if visible and game_manager:
		var skill := $"../Abilities"
		var player := $"../Player" as Player
		energy.text = "空格   %s    NP %d%%" % [skill.NAMES[player.servant_type], game_manager.np]
		if player.servant_type != "Berserker":
			var state := "就绪"
			if skill.active > 0:
				state = "生效 %ds" % ceili(skill.active)
			elif skill.cooldown > 0:
				state = "冷却 %ds" % ceili(skill.cooldown)
			energy.text += "\nQ   %s    %s" % [skill.SUPPORT[skill.support][0], state]
		if game_manager.revives > 0:
			energy.text += "    复苏 ×%d" % game_manager.revives
		if not game_manager.pending_levels.is_empty():
			energy.text += "\n回合结束待选  ×%d" % game_manager.pending_levels.size()
		energy.modulate = Color("#ffe094") if game_manager.np == 100 else Color("#9bdfff")




func show_hud() -> void:
	visible = true
	_connect_signals()
	_update_all()
	var player := _get_player()
	var label := Label.new()
	label.text = "%s    /    %s" % [player.servant_type, player.equipment.summary()]
	label.add_theme_font_size_override("font_size", 19)
	label.modulate = Color("#94dbd4")
	$MarginContainer/VBoxContainer.add_child(label)


func hide_hud() -> void:
	visible = false


func _connect_signals() -> void:
	if game_manager == null:
		game_manager = get_tree().get_first_node_in_group("game_manager") as GameManager

	if game_manager:
		game_manager.time_updated.connect(_on_time_updated)
		game_manager.level_up.connect(_on_level_up)
		game_manager.game_over.connect(func(_victory: bool) -> void: _on_level_up(game_manager.player_level))

		var player := _get_player()
		if player:
			player.hp_changed.connect(_on_hp_changed)
			player.exp_changed.connect(_on_exp_changed)
			player.level_changed.connect(_on_level_changed)


func _get_player() -> Player:
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		return players[0]
	return null


func _update_all() -> void:
	if game_manager:
		_on_time_updated(game_manager.time_remaining)
		_on_level_up(game_manager.player_level)
		_on_hp_changed(game_manager.player_hp, game_manager.player_max_hp)
		_on_exp_changed(game_manager.player_exp, game_manager.exp_to_next_level)


func _on_time_updated(time_remaining: float) -> void:
	var minutes := floori(ceilf(time_remaining) / 60.0)
	var seconds := ceili(time_remaining) % 60
	var sp := $"../EnemySpawner" as EnemySpawner
	timer_label.text = "%s   %02d / 03   ·   %02d:%02d" % [game_manager.stage_titles[game_manager.stage - 1], game_manager.stage, minutes, seconds]
	if game_manager.stage < 3:
		timer_label.text += "   波 %d/%d" % [sp.wave, sp.waves]
	if game_manager.stage == 3:
		level_label.text = "Lv.%d     首领战     %d QP" % [game_manager.player_level, game_manager.qp]
	else:
		_on_level_up(game_manager.player_level)


func _on_hp_changed(current: int, maximum: int) -> void:
	hp_bar.max_value = maximum
	hp_bar.value = current
	hp_label.text = "HP   %d / %d" % [current, maximum]


func _on_exp_changed(current: int, required: int) -> void:
	exp_bar.max_value = required
	exp_bar.value = current
	exp_label.text = "EXP: %d / %d" % [current, required]


func _on_level_up(level: int) -> void:
	level_label.text = "Lv.%d     击败 %d / %d     %d QP" % [level, game_manager.kills, game_manager.total, game_manager.qp]


func _on_level_changed(level: int) -> void:
	level_label.text = "Lv.%d     击败 %d / %d     %d QP" % [level, game_manager.kills, game_manager.total, game_manager.qp]
