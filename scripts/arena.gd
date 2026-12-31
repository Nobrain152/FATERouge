extends ColorRect

# 奥尔良战场的装饰线不参与碰撞。
func _ready() -> void:
	resized.connect(queue_redraw)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var center := size * 0.5
	var ink := Color("#324d60")
	var tint := Color("#243d50")
	for x in range(-int(size.x), int(size.x), 128):
		var a := center + Vector2(x, 0)
		for slope in [-1, 1]:
			var d := Vector2(size.y * 0.5 * slope, size.y * 0.5)
			draw_line(a - d, a + d, tint, 1.5, true)
	for radius in [200, 210, 360, 390]:
		draw_arc(center, radius, 0, TAU, 160, ink, 2, true)
	for i in 60:
		var d := Vector2.from_angle(TAU * i / 60.0)
		draw_line(center + d * 366, center + d * (386 if i % 5 == 0 else 374), ink, 3, true)
	for i in 8:
		var axis := Vector2.from_angle(TAU * i / 8.0)
		var side := axis.orthogonal()
		var tip := center + axis * (325 if i % 2 == 0 else 248)
		draw_polyline(PackedVector2Array([center + side * 64, tip, center - side * 64]), ink, 2, true)
		var point := center + axis * 390
		draw_colored_polygon(PackedVector2Array([point + axis * 17, point + side * 9,
			point - axis * 17, point - side * 9]), Color("#66838c"))
	draw_rect(Rect2(Vector2.ZERO, size).grow(-14), ink, false, 2)
	for corner in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var p: Vector2 = center + (center - Vector2(22, 22)) * corner
		draw_polyline(PackedVector2Array([p - Vector2(86 * corner.x, 0), p,
			p - Vector2(0, 86 * corner.y)]), Color("#c5ad78"), 3)
