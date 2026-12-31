extends Area2D
class_name SwordWave

@export var speed: float = 520.0
@export var damage: int = 10
@export var lifetime: float = 1.2

var source := "基础攻击"
var attacker: Player
var weapon := ""
var direction: Vector2 = Vector2.RIGHT
var _life: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	$Sprite2D.visible = weapon.is_empty()

func _draw() -> void:
	var gold := Color("#ffcf76")
	var steel := Color("#d8f5ff")
	match weapon:
		"短弓":
			draw_line(Vector2(-60, 0), Vector2(-8, 0), Color("#63efad66"), 7)
			draw_line(Vector2(-26, 0), Vector2(12, 0), gold, 3)
			draw_colored_polygon(PackedVector2Array([Vector2(20, 0), Vector2(6, -7), Vector2(6, 7)]), steel)
			for side in [-1, 1]:
				draw_line(Vector2(-14, 0), Vector2(-23, 6 * side), gold, 3)

func _physics_process(delta: float) -> void:
	_life += delta
	if _life >= lifetime:
		queue_free()
		return

	global_position += direction * speed * delta
	rotation = direction.angle()


func setup(target_position: Vector2, attack_damage: int) -> void:
	damage = attack_damage
	direction = (target_position - global_position).normalized()
	rotation = direction.angle()


func _on_body_entered(body: Node2D) -> void:
	if body is Enemy and not is_queued_for_deletion() and body.hp > 0:
		if is_instance_valid(attacker):
			if weapon == "短弓":
				get_tree().current_scene.get_node("CombatFX").pulse(global_position, 20, Color("#86ffc4"))
			attacker.deal_damage(body, damage, source)
		else:
			body.take_damage(damage)
		queue_free()
