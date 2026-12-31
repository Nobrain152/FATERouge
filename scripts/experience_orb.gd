extends Area2D
class_name ExperienceOrb

## 经验球 - 掉落并可供玩家拾取

@export var config: GameConfig

var _attracting: bool = false
var _target: Node2D = null
var _move_speed: float = 420.0

@onready var _collision: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	if config == null:
		config = GameConfig.new()


func _physics_process(delta: float) -> void:
	if not _attracting:
		var player := get_tree().get_first_node_in_group("player") as Player
		if player and global_position.distance_to(player.global_position) <= 100 + player.equipment.growth.amount("拾取范围"):
			attract_to(player)
	if _attracting and _target != null:
		var direction := (_target.global_position - global_position).normalized()
		global_position += direction * _move_speed * delta


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		var gm := get_tree().get_first_node_in_group("game_manager") as GameManager
		if not gm.is_running or is_queued_for_deletion():
			return
		gm.loose_exp -= gm.config.exp_per_orb
		body.add_exp(gm.config.exp_per_orb)
		queue_free()


func attract_to(player: Node2D) -> void:
	_attracting = true
	_target = player
