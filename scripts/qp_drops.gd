extends Node2D

# 对应 Obsidian：经济系统 / QP 获取。场上余额与已入账余额分开。
@export var pickup_radius := 90.0
@onready var player: Player = $"../Player"
@onready var manager: GameManager = $"../GameManager"
var locations: Array[Vector2] = []
var amounts: Array[int] = []

func _ready() -> void:
	manager.qp_dropped.connect(drop)
	manager.game_over.connect(func(_victory: bool) -> void: hide())

func drop(at: Vector2, amount: int) -> void:
	locations.append(at)
	amounts.append(amount)
	queue_redraw()

func _physics_process(_delta: float) -> void:
	if not manager.is_running:
		return
	var reach := pickup_radius + player.equipment.growth.amount("拾取范围")
	for i in range(locations.size() - 1, -1, -1):
		if player.global_position.distance_squared_to(locations[i]) <= reach * reach:
			manager.collect_qp(amounts[i])
			var popup := Label.new()
			popup.text = "+%d QP" % amounts[i]
			popup.position = locations[i] - Vector2(28, 36)
			popup.modulate = Color("#ffdf80")
			add_child(popup)
			var tween := popup.create_tween()
			tween.tween_property(popup, "position:y", popup.position.y - 45, 0.65)
			tween.parallel().tween_property(popup, "modulate:a", 0.0, 0.65)
			tween.tween_callback(popup.queue_free)
			amounts.remove_at(i)
			locations.remove_at(i)
			queue_redraw()

func _draw() -> void:
	for at in locations:
		draw_circle(at, 11, Color("#83582a"))
		draw_circle(at, 9, Color("#ffce52"))
		draw_circle(at, 5, Color("#fff0ae"), false, 2)
