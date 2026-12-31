extends Control

var key := ""
var in_world := false
const LIGHT := Color("#fff0c7")
const GOLD := Color("#e9b260")
const BLUE := Color("#78e4d6")
const VIOLET := Color("#b4a8ff")

func _init(item: String) -> void:
	key = item
	custom_minimum_size = Vector2(0, 86)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	draw_set_transform(size * 0.5)
	draw_circle(Vector2.ZERO, 42, Color("#0b1b30"))
	draw_circle(Vector2.ZERO, 40, Color("#416477"), false, 1.6, true)
	for side in ([] if in_world else [-1, 1]):
		draw_line(Vector2(50 * side, 0), Vector2(120 * side, 0), Color("#416477"), 1.5)
		draw_circle(Vector2(52 * side, 0), 3, GOLD)
	var icon := preload("res://scripts/loadout.gd").family(key)
	if icon == "匕首":
		icon = "长剑"
	match icon:
		"长剑", "长枪", "重锤":
			draw_set_transform(size * 0.5, PI / 4)
			draw_line(Vector2(0, 30), Vector2(0, -15), GOLD, 5)
			if icon == "重锤":
				draw_rect(Rect2(-21, -25, 42, 21), VIOLET)
				draw_rect(Rect2(-21, -25, 42, 21), LIGHT, false, 2)
				draw_rect(Rect2(-6, -26, 12, 23), GOLD)
			else:
				var h := 12 if icon == "长剑" else -8
				draw_colored_polygon(PackedVector2Array([Vector2(-6,h), Vector2(-6,-19), Vector2(0,-33), Vector2(6,-19), Vector2(6,h)]), LIGHT)
				draw_line(Vector2(0,h), Vector2(0,-24), BLUE, 2)
				draw_line(Vector2(-14,h), Vector2(14,h), GOLD, 5)
		"短弓":
			draw_arc(Vector2(-15,0), 31, -PI/2, PI/2, 32, GOLD, 5, true)
			draw_line(Vector2(-15,-31),Vector2(-15,31),LIGHT,2)
			draw_line(Vector2(-27,0),Vector2(28,0),BLUE,3)
			draw_colored_polygon(PackedVector2Array([Vector2(33,0),Vector2(18,-7),Vector2(18,7)]), LIGHT)
		"蛮神心脏":
			for side in [-1, 1]:
				draw_circle(Vector2(11 * side, -9), 14, Color("#e96d86"))
			draw_colored_polygon(PackedVector2Array([Vector2(-24,-4), Vector2(24,-4), Vector2(0,26)]),Color("#e96d86"))
			draw_line(Vector2(0,-9), Vector2(0,10),LIGHT,4)
		"万死的毒针":
			for i in [-1,0,1]:
				draw_set_transform(size * 0.5, i * 0.48)
				draw_line(Vector2(0,24),Vector2(0,-24),BLUE,4)
				draw_circle(Vector2(0,-22),5,VIOLET)
		"量子":
			for i in 3:
				draw_set_transform(size * 0.5, i * PI / 3.0, Vector2(1,0.4))
				draw_arc(Vector2.ZERO,30,0,TAU,40,BLUE,3,true)
			draw_set_transform(size * 0.5)
			draw_circle(Vector2.ZERO,7,GOLD)
		"愚者之锁":
			for i in [-1,1]:
				draw_set_transform(size * 0.5 + Vector2(8,-8)*i, PI / 4, Vector2(0.6,1))
				draw_arc(Vector2.ZERO,18,0,TAU,32,GOLD,6,true)
		"魔石":
			draw_colored_polygon(PackedVector2Array([Vector2(0,-32),Vector2(22,-5),Vector2(0,31),Vector2(-22,-5)]), VIOLET)
			draw_colored_polygon(PackedVector2Array([Vector2(0,-32),Vector2(0,31),Vector2(-22,-5)]), LIGHT)
			draw_line(Vector2(-22,-5),Vector2(22,-5),BLUE,3)
		"英雄之证":
			draw_colored_polygon(PackedVector2Array([Vector2(-16,4),Vector2(-21,32),Vector2(0,21),Vector2(21,32),Vector2(16,4)]),Color("#d66356"))
			draw_circle(Vector2(0,-8),22,GOLD)
			draw_circle(Vector2(0,-8),16,LIGHT,false,2)
			draw_line(Vector2(0,-18),Vector2(0,2),LIGHT,5)
			draw_line(Vector2(-10,-8),Vector2(10,-8),LIGHT,5)
		"棋子":
			draw_circle(Vector2(0,-17),12,LIGHT)
			draw_colored_polygon(PackedVector2Array([Vector2(-6,-8),Vector2(6,-8),Vector2(15,20),Vector2(-15,20)]),LIGHT)
			draw_line(Vector2(-20,24),Vector2(20,24),GOLD,6)
			draw_line(Vector2(-12,-4),Vector2(12,-4),GOLD,4)
		"虚影之尘":
			for i in 19:
				var point := Vector2.from_angle(i * 2.4) * sqrt(i + 1) * 7
				draw_circle(point, 2 + i % 4, BLUE if i % 2 else VIOLET)
		_:
			draw_set_transform(size * 0.5)
			draw_circle(Vector2.ZERO, 27, VIOLET, false, 2)
			draw_string(ThemeDB.fallback_font, Vector2(-16,11), key.left(1), HORIZONTAL_ALIGNMENT_CENTER, 32, 28, LIGHT)
