extends Node2D

# 战斗反馈放在独立世界节点。敌人死亡后数字仍可完成动画。
func number(at: Vector2, caption: String, tint: Color = Color("#fff4cd")) -> void:
	var label := Label.new()
	label.text = caption
	label.z_index = 8
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = at - Vector2(18, 54)
	label.add_theme_color_override("font_outline_color", Color("#061523"))
	label.add_theme_constant_override("outline_size", 6)
	label.modulate = tint
	add_child(label)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y - 46, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.28).set_delay(0.24)
	tween.tween_callback(label.queue_free)

func trail(a: Vector2, b: Vector2, width: float, color: Color, duration := 0.32) -> void:
	var line := Line2D.new()
	line.points = PackedVector2Array([a, b])
	line.width = width
	line.default_color = color
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.z_index = 3
	add_child(line)
	var tween := line.create_tween()
	tween.tween_property(line, "width", 0.0, duration)
	tween.parallel().tween_property(line, "modulate:a", 0.0, duration)
	tween.tween_callback(line.queue_free)

func pulse(at: Vector2, radius: float, color: Color) -> void:
	var ring := Line2D.new()
	for i in 65:
		ring.add_point(Vector2.from_angle(i * TAU / 64) * radius)
	ring.position = at
	ring.default_color = color
	ring.width = 6
	ring.scale = Vector2.ONE * 0.25
	add_child(ring)
	var tween := ring.create_tween()
	tween.tween_property(ring, "scale", Vector2.ONE, 0.36)
	tween.parallel().tween_property(ring, "modulate:a", 0.0, 0.36)
	tween.tween_callback(ring.queue_free)
