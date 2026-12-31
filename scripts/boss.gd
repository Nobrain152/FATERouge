extends Enemy

# 对应 Obsidian 怪物设计/Boss设计/贞德Alter。技能参数暂用于短局测试。
const FORMS := ["黑贞 · 普通", "黑贞 · 满破", "术阶元帅 · 吉尔·德·雷"]
const SKILLS := ["突刺", "焰环", "定点轰击"]
const COLORS := ["#fc9b70", "#ff407b", "#a78bff"]
const RADII := [45.0, 230.0, 135.0]
const DAMAGE := [18, 24, 28]
var phase := 1
var skill_in := 3.0
var warning := ""
var wait := 0.0
var mark := Vector2.ZERO
var manager: GameManager
var bar := ProgressBar.new()
var label := Label.new()
var hero: Player

func _ready() -> void:
	manager = get_tree().get_first_node_in_group("game_manager") as GameManager
	super()
	hero = get_tree().get_first_node_in_group("player") as Player
	_collision.shape = _collision.shape.duplicate()
	_collision.shape.radius = 48
	var hud := get_tree().current_scene.get_node("HUD")
	bar.show_percentage = false
	bar.position = Vector2(535, 35)
	bar.size = Vector2(850, 38)
	var fill := StyleBoxFlat.new()
	bar.add_theme_stylebox_override("fill", fill)
	hud.add_child(bar)
	bar.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_constant_override("outline_size", 4)
	_status()

func _apply_enemy_type() -> void:
	hp = manager.config.boss_hp[phase - 1]
	config.enemy_hp = hp
	config.enemy_damage = 14 + phase * 2
	_damage_timer = 1.0
	skill_in = 3.0
	stunned = 0.0
	warning = ""
	$Sprite2D.self_modulate = Color(COLORS[phase - 1])
	queue_redraw()

func _status() -> void:
	bar.max_value = config.enemy_hp
	bar.value = hp
	bar.get_theme_stylebox("fill").bg_color = Color(COLORS[phase - 1]).darkened(0.4)
	var extra := "    %s %.1fs" % [warning, wait] if warning != "" else ""
	label.text = "%d / 3    %s    %d / %d%s" % [phase, FORMS[phase - 1], hp, config.enemy_hp, extra]

func take_damage(amount: int) -> void:
	if not manager.is_running or hp <= 0:
		return
	super(amount)
	_status()

func die() -> void:
	if phase < 3:
		phase += 1
		_apply_enemy_type()
		hp_changed.emit(hp, hp)
		return
	warning = ""
	died.emit(global_position)
	queue_free()

func _physics_process(delta: float) -> void:
	if hp <= 0 or not manager.is_running:
		return
	if stunned > 0:
		stunned -= delta
		return
	if warning != "":
		wait = maxf(0, wait - delta)
		if wait <= 0:
			var center := mark
			if phase == 1:
				center = Geometry2D.get_closest_point_to_segment(hero.position, position, mark)
			if hero.position.distance_to(center) <= RADII[phase - 1]:
				hero.take_damage(DAMAGE[phase - 1])
			warning = ""
			queue_redraw()
		_status()
		return
	skill_in -= delta
	if skill_in <= 0:
		warning = SKILLS[phase - 1]
		wait = 1.2
		skill_in = 6.0
		mark = position
		if phase == 1:
			mark += position.direction_to(hero.position) * 460
		elif phase == 3:
			mark = hero.position
		_status()
		queue_redraw()
		return
	_target = hero
	_move_towards_player(delta)
	_damage_timer -= delta
	if position.distance_to(hero.position) <= 78 and _damage_timer <= 0:
		hero.take_damage(config.enemy_damage)
		_damage_timer = 1.2

func _draw() -> void:
	var color := Color(COLORS[phase - 1])
	for i in phase:
		draw_arc(Vector2.ZERO, 78 + i * 7, 0, TAU, 64, color, 3)
	if warning.is_empty():
		return
	var radius: float = RADII[phase - 1]
	var tint := Color(1, 0.26, 0.15, 0.4)
	var offset := mark - position
	if phase == 1:
		draw_line(Vector2.ZERO, offset, tint, radius * 2)
		draw_circle(Vector2.ZERO, radius, tint)
	draw_circle(offset, radius, tint)
	draw_arc(offset, radius, 0, TAU, 64, color, 4)
