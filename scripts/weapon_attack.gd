extends Node2D

# 对应 Obsidian 职阶与武器系统。近战在出手时判定一次，特效只负责回放。
const Profile = preload("res://scripts/weapon_stats.gd")
const PROJECTILE = preload("res://scenes/combat/sword_wave.tscn")
var SWEEP := 120.0
var WIDTH := 48.0
var RADIUS := 85.0
const GOLD := Color("#ffcd60")
const ICE := Color("#68edff")
const FIRE := Color("#ff9345")
var kind := ""
var reach := 0.0
var impact := Vector2.ZERO
var age := 0.0
var duration := 0.26

static func fire(hero: Player, target: Enemy, stats: Profile, crit: float) -> void:
	var origin := hero.global_position
	var aim := target.global_position
	var world := hero.get_tree().current_scene
	if stats.family == "短弓" or stats.weapon.is_empty():
		var arrow := PROJECTILE.instantiate() as SwordWave
		arrow.attacker = hero
		arrow.source = stats.source
		arrow.speed = hero.config.player_projectile_speed * stats.arrow_speed
		arrow.lifetime = maxf(arrow.lifetime, stats.reach_px / arrow.speed + 0.1)
		arrow.weapon = stats.family
		world.add_child(arrow)
		arrow.global_position = origin
		arrow.setup(aim, stats.roll_damage(origin.distance_to(aim), crit))
		return
	var fx := new()
	fx.kind = "长剑" if stats.family == "匕首" else stats.family
	if stats.extent > 0:
		fx.SWEEP = stats.extent
		fx.WIDTH = stats.extent
		fx.RADIUS = stats.extent
	fx.reach = stats.reach_px
	fx.z_index = 4
	world.get_node("CombatFX").add_child(fx)
	fx.global_position = origin
	fx.global_rotation = (aim - origin).angle()
	fx.impact = fx.to_local(aim)
	if fx.kind == "重锤":
		fx.duration = 0.38
	for enemy: Enemy in hero.get_tree().get_nodes_in_group("enemies"):
		if enemy.hp <= 0 or not fx.covers(fx.to_local(enemy.global_position)):
			continue
		var distance := origin.distance_to(enemy.global_position)
		hero.deal_damage(enemy, stats.roll_damage(distance, crit), stats.source)

# 局部坐标的 +X 指向目标，判定和绘制共享尺寸。
func covers(point: Vector2) -> bool:
	match kind:
		"长剑":
			return point.length() <= reach + 0.001 and absf(point.angle()) <= deg_to_rad(SWEEP / 2) + 0.00001
		"长枪":
			return point.x >= -0.001 and point.x <= reach + 0.001 and absf(point.y) <= WIDTH / 2 + 0.001
		"重锤":
			return point.distance_to(impact) <= RADIUS + 0.001
	return false

func _process(delta: float) -> void:
	age += delta
	if age >= duration:
		queue_free()
		return
	modulate.a = 1.0 - smoothstep(0.35, 1.0, age / duration)
	queue_redraw()

func _draw() -> void:
	var t := clampf(age / duration, 0, 1)
	match kind:
		"长剑":
			var half := deg_to_rad(SWEEP * 0.5)
			var tip := lerpf(-half, half, 1.0 - pow(1.0 - t, 4))
			var fan := PackedVector2Array([Vector2.ZERO])
			for i in 33:
				fan.append(Vector2.from_angle(lerpf(-half, half, i / 32.0)) * reach)
			draw_colored_polygon(fan, Color(GOLD, 0.16))
			draw_arc(Vector2.ZERO, reach, -half, half, 36, GOLD, 2, true)
			for i in 12:
				var a := maxf(-half, tip - (i + 1) * 0.09)
				if a < tip:
					draw_arc(Vector2.ZERO, reach - 2 - i * 1.25, a, tip, 24, Color(GOLD, 0.6 - i * 0.045), 3, true)
			var blade := Vector2.from_angle(tip)
			draw_line(blade * 15, blade * reach, Color.WHITE, 5, true)
		"长枪":
			draw_rect(Rect2(0, -WIDTH / 2, reach, WIDTH), Color(ICE, 0.14))
			var head := Vector2.RIGHT * reach * (1.0 - pow(1.0 - t, 6))
			for side in [-1, 1]:
				var edge := Vector2(0, side * WIDTH / 2)
				draw_line(edge, edge + Vector2.RIGHT * reach, Color(ICE, 0.7), 2, true)
			draw_line(Vector2.ZERO, head, ICE, 9, true)
			draw_line(Vector2.ZERO, head, Color.WHITE, 3, true)
			draw_colored_polygon(PackedVector2Array([head, head + Vector2(-32,-14), head + Vector2(-23,0), head + Vector2(-32,14)]), ICE)
		"重锤":
			draw_circle(impact, RADIUS, Color(FIRE, 0.17))
			draw_arc(impact, RADIUS, 0, TAU, 48, FIRE, 3, true)
			draw_arc(impact, RADIUS * (1 - pow(1 - t, 3)), 0, TAU, 48, Color("#ffda8c"), 9 - 6*t, true)
			for i in 10:
				var ray := Vector2.from_angle(i * TAU / 10)
				var mid := impact + ray.rotated(0.16) * 38
				draw_polyline(PackedVector2Array([impact + ray * 10, mid, impact + ray * (74 if i % 2 else 60)]), FIRE, 3, true)
			draw_circle(impact, 22 * (1 - t), Color.WHITE)
