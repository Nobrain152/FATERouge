extends Node2D
class_name EnemySpawner

# 对应 Obsidian: 关卡设计文档/第一特异点 · 初入奥尔良
@export var enemy_scene: PackedScene
# 初入奥尔良：最慢职阶也能以最快小怪两倍的速度撤离。
@export var dragon_speed := 85.0
@export var soldier_speed := 65.0
@onready var manager: GameManager = $"../GameManager"
@onready var player: Player = $"../Player"
var pending: Array[String] = []
var boss_reserves: Array[String] = []
var reserve_interval := 0.0
var spawn_timer := 0.0
var wave := 1
var waves := 1
var spawned := 0
var spawn_at := Vector2.ZERO
var warning := false
var role := ""
var counts := {}
var side := 1
var last_spawn := Vector2.INF

func _role_for(kind: String, index: int) -> String:
	match kind:
		"soldier":
			match index % 6:
				1: return "archer"
				3: return "charger"
				5: return "shield" if manager.stage >= 2 else ""
		"dragon":
			if index % 5 == 2:
				return "diver"
		"strong": return "breath"
		"dark": return "aura"
	return ""

func _draw() -> void:
	if not warning:
		return
	var tint := Enemy.role_color(role)
	var progress := 1.0 - clampf(spawn_timer / maxf(manager.config.warning_time, 0.01), 0.0, 1.0)
	draw_arc(spawn_at, 34, -PI/2, TAU*progress-PI/2, 40, tint, 4, true)
	if role != "":
		draw_string(ThemeDB.fallback_font, spawn_at + Vector2(-50,-40), Enemy.ROLE_NAMES[role], HORIZONTAL_ALIGNMENT_CENTER, 100, 19, tint)
	draw_circle(spawn_at, 27, Color(tint,0.22))
	draw_arc(spawn_at, 27, 0, TAU, 32, tint, 3)
	for side in [-1,1]:
		var offset := Vector2(12, 12 * side)
		draw_line(spawn_at - offset, spawn_at + offset, tint, 4, true)

func _mark() -> void:
	var kind: String = pending.back()
	role = _role_for(kind, counts.get(kind, 0))
	var arena := Rect2(Vector2.ZERO, ($"../Background" as Control).size).grow(-24)
	var offset := Vector2.from_angle(randf() * TAU) * manager.config.enemy_spawn_distance
	var target := player.position + offset
	if target.x < arena.position.x or target.x > arena.end.x:
		offset.x *= -1.0
	if target.y < arena.position.y or target.y > arena.end.y:
		offset.y *= -1.0
	spawn_at = player.position + offset
	for i in 8:
		if spawn_at.distance_to(last_spawn) >= 120 and arena.has_point(spawn_at):
			break
		offset = offset.rotated(PI/4)
		spawn_at = player.position + offset
	spawn_at = spawn_at.clamp(arena.position, arena.end)
	last_spawn = spawn_at
	warning = true
	queue_redraw()

func _due(index: int) -> float:
	var span := manager.config.survival_time / waves
	var batch := floori(float(index * waves) / manager.total)
	var first := ceili(float(batch * manager.total) / waves)
	var count := ceili(float((batch + 1) * manager.total) / waves) - first
	return batch * span + manager.config.enemy_spawn_interval + (index-first) * span * 0.78 / count

func _ready() -> void:
	manager.game_started.connect(_prepare)

func _prepare() -> void:
	pending.clear()
	if manager.stage == 3:
		# 按第二关实际阵容抽取四分之一，独立测试第三关时使用中间规模。
		if get_tree().has_meta("boss_reserves"):
			pending.assign(get_tree().get_meta("boss_reserves"))
			get_tree().remove_meta("boss_reserves")
		else:
			for i in 16:
				pending.append("soldier" if i % 2 else "dragon")
		reserve_interval = manager.config.boss_time / pending.size()
		spawn_timer = reserve_interval * 0.5
		manager.total = 1 + pending.size()
		var boss := preload("res://scenes/boss.tscn").instantiate() as Enemy
		boss.position = player.position + Vector2(450, 0)
		boss.stage_speed = 100.0 * (1.0 - 0.1 * int(player.equipment.items.get("万死的毒针", 0)))
		boss.died.connect(_boss_defeated, CONNECT_ONE_SHOT)
		add_child(boss)
		return
	var second := manager.stage == 2
	var dragons := randi_range(30, 40) if second else randi_range(20, 30)
	for i in dragons:
		pending.append("strong" if second and i < roundi(dragons * 0.1) else "dragon")
	if second:
		for i in randi_range(5, 10):
			pending.append("dark")
	for i in range(randi_range(20, 25) if second else randi_range(15, 20)):
		pending.append("soldier")
	pending.shuffle()
	if second:
		boss_reserves = pending.slice(0, roundi(pending.size() * 0.25))
	manager.total = pending.size()
	spawn_timer = manager.config.enemy_spawn_interval
	waves = 4 if second else 3

func _boss_defeated(at: Vector2) -> void:
	manager.record_kill(at)
	manager.cleared = true
	manager.win_game()

func _process(delta: float) -> void:
	if not manager.is_running or manager.is_paused or pending.is_empty():
		return
	spawn_timer -= delta
	if not warning and spawn_timer <= manager.config.warning_time:
		_mark()
	if warning:
		queue_redraw()
	if spawn_timer > 0:
		return
	var enemy := enemy_scene.instantiate() as Enemy
	enemy.enemy_type = pending.pop_back()
	enemy.stage_speed = (soldier_speed if enemy.enemy_type == "soldier" else dragon_speed) * (1.0 - 0.1 * int(player.equipment.items.get("万死的毒针", 0)))
	enemy.died.connect(manager.record_kill, CONNECT_ONE_SHOT)
	enemy.position = spawn_at
	enemy.role = role
	enemy.flank = side
	side *= -1
	counts[enemy.enemy_type] = int(counts.get(enemy.enemy_type, 0)) + 1
	warning = false
	queue_redraw()
	spawned += 1
	add_child(enemy)
	if manager.stage == 3:
		spawn_timer += reserve_interval
		return
	wave = 1 + floori(float((spawned - 1) * waves) / manager.total)
	if not pending.is_empty():
		spawn_timer += _due(spawned) - _due(spawned - 1)
