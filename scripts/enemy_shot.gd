extends Node2D

var volley := {"hit": false}
var motion: Vector2
var remaining := 520.0
var damage := 10
var hero: Player

func _physics_process(delta: float) -> void:
	if volley.hit:
		queue_free()
		return
	var step := minf(remaining, motion.length() * delta)
	remaining -= step
	var last := global_position
	global_position += motion.normalized() * step
	if Geometry2D.get_closest_point_to_segment(hero.global_position, last, global_position).distance_to(hero.global_position) <= 27:
		volley.hit = true
		hero.take_damage(damage)
		queue_free()
	elif remaining <= 0:
		queue_free()

func _draw() -> void:
	draw_line(Vector2.ZERO, -motion.normalized()*30, Color("#ff683399"), 9)
	draw_circle(Vector2.ZERO, 10, Color("#9f202b"))
	draw_circle(Vector2.ZERO, 7, Color("#fff185"))
