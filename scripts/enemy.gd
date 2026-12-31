extends CharacterBody2D
class_name Enemy

## 敌人基类 - 飞龙/士兵占位

signal died(position: Vector2)
signal hp_changed(current: int, maximum: int)

@export var config: GameConfig
@export var enemy_type: String = "soldier"  # "soldier" 或 "dragon"

# 对应 Obsidian 小怪复用设计 / 士兵、飞龙
const ROLE_NAMES := {"archer":"弓手","charger":"突击","diver":"俯冲","breath":"喷火","shield":"重甲","aura":"眷属"}
const ROLE_COLORS := {"archer":"#ffd45c","charger":"#ff536d","diver":"#fc8f43","breath":"#ff6530","shield":"#67cbff","aura":"#d896ff"}
static func role_color(key: String) -> Color:
	return Color(ROLE_COLORS.get(key, "#c5dbfa"))

var director: GameManager
var rules: GameConfig
var flank := 1
var recoil := 0.0
var windup := 1.0
var recovery := 0.0
var landing := Vector2.ZERO
var role := ""
var reload_time := 0.55
var prepare := 0.0
var rush := 0.0
var aim := Vector2.RIGHT
var stunned := 0.0
var stage_speed := 0.0
var hp: int = 0
var attack_interval := 1.5
var qp_value := 0
var _target: Node2D = null
var _damage_timer: float = 0.0

@onready var _collision: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	if config == null:
		config = GameConfig.new()
	_apply_enemy_type()
	if stage_speed > 0.0:
		config.enemy_speed = stage_speed
	director = get_tree().get_first_node_in_group("game_manager") as GameManager
	rules = director.config
	if role == "shield":
		config.enemy_hp = rules.shield_hp
		hp = config.enemy_hp
		$Sprite2D.scale *= 1.25
	if role == "aura":
		add_to_group("dragon_aura")
	if role == "diver":
		reload_time = 1.6
	if role != "":
		$Sprite2D.self_modulate = modulate
		modulate = Color.WHITE
	add_to_group("enemies")


func _apply_enemy_type() -> void:
	var sprite := get_node_or_null("Sprite2D") as Sprite2D
	if enemy_type in ["dragon", "strong", "dark"]:
		config.enemy_hp = config.dragon_hp
		hp = config.enemy_hp
		attack_interval = 1.2
		qp_value = randi_range(8, 12)
		config.enemy_speed = 115.0
		config.enemy_damage = 20
		if sprite:
			sprite.texture = load("res://assets/enemies/dragon.svg")
		modulate = Color(0.65, 1.0, 0.65)
		if enemy_type == "strong":
			config.enemy_hp = 30
			config.enemy_damage = 26
			qp_value = randi_range(12, 18)
			sprite.scale *= 1.25
			modulate = Color("#ffc057")
		elif enemy_type == "dark":
			config.enemy_hp = 40
			config.enemy_damage = 25
			sprite.scale *= 1.4
			modulate = Color("#bd7aff")
		hp = config.enemy_hp
	else:
		hp = config.enemy_hp
		config.enemy_speed = 80.0
		config.enemy_damage = 15
		qp_value = randi_range(5, 8)
		if sprite:
			sprite.texture = load("res://assets/enemies/soldier.svg")


var pushed := Vector2.ZERO

func push_away(origin: Vector2, distance: int) -> void:
	if role == "shield":
		distance = roundi(distance * 0.5)
	if rush <= 0 and prepare <= 0:
		pushed = (pushed + origin.direction_to(global_position) * distance).limit_length(60)

func _physics_process(delta: float) -> void:
	if hp <= 0 or not director.is_running:
		return
	if pushed != Vector2.ZERO:
		var shift := pushed.limit_length(540 * delta)
		move_and_collide(shift)
		pushed -= shift
		_clamp_arena()
	if stunned > 0:
		stunned -= delta
		if prepare > 0 or rush > 0:
			_reset_action()
		return
	if not is_instance_valid(_target):
		_find_player()
	if not _target:
		return
	_damage_timer = maxf(0, _damage_timer - delta)
	reload_time = maxf(0, reload_time - delta)
	if recovery > 0:
		recovery -= delta
		return
	if rush > 0:
		_execute(delta)
		return
	if prepare > 0:
		prepare = maxf(0, prepare - delta)
		if role == "diver":
			var t := 1 - prepare / windup
			$Sprite2D.position = Vector2(sin(t * TAU) * 13, -42*t)
		queue_redraw()
		if prepare <= 0:
			_release()
		return
	var distance := global_position.distance_to(_target.global_position)
	if recoil > 0:
		recoil -= delta
		_walk(_target.global_position.direction_to(global_position), 110)
		return
	if reload_time <= 0 and _in_range(distance):
		aim = global_position.direction_to(_target.global_position)
		if aim == Vector2.ZERO:
			aim = Vector2.RIGHT
		landing = _target.global_position
		windup = rules.windup * (1.6 if role == "diver" else 1.0)
		prepare = windup
		queue_redraw()
		return
	var direction := global_position.direction_to(_target.global_position)
	if role == "archer" or role == "breath":
		var spacing := 270.0 if role == "archer" else 165.0
		if distance < spacing * 0.65:
			direction = -direction.rotated(flank * 0.4)
		elif distance < spacing * 1.25:
			direction = direction.orthogonal() * flank
	elif distance > 135 and enemy_type == "soldier":
		direction = direction.rotated(flank * 0.34)
	var spread := Vector2.ZERO
	for other: Enemy in get_tree().get_nodes_in_group("enemies"):
		if other == self or other.hp <= 0 or other.is_queued_for_deletion():
			continue
		var offset := position - other.position
		if offset.length_squared() < 48 * 48:
			spread += offset.normalized() * (1.0 - offset.length() / 48.0)
	var speed := config.enemy_speed
	if role == "shield":
		speed *= 0.72
	if role != "aura":
		for ally: Enemy in get_tree().get_nodes_in_group("dragon_aura"):
			if ally.hp > 0 and ally.stunned <= 0 and position.distance_to(ally.position) <= rules.aura_radius:
				speed *= rules.aura_speed
				break
	_walk((direction + spread * 1.4).normalized(), speed)
	_check_collision_damage()

func _walk(direction: Vector2, speed: float) -> void:
	velocity = direction * speed
	move_and_slide()
	_clamp_arena()

func _clamp_arena() -> void:
	position = position.clamp(Vector2(22,22), get_tree().current_scene.get_node("Background").size - Vector2(22,22))

func _in_range(distance: float) -> bool:
	match role:
		"charger": return distance >= 135 and distance <= rules.charge_range
		"archer": return distance <= rules.arrow_range
		"diver": return distance >= 100 and distance <= 470
		"breath": return distance <= rules.breath_range
		"shield": return distance <= 94
	return false

func _lanes() -> Array[float]:
	var lanes: Array[float] = [0.0]
	if director.stage == 2:
		lanes.append(-0.45)
		lanes.append(0.45)
	return lanes

func _release() -> void:
	match role:
		"charger":
			rush = rules.charge_range / rules.rush_speed
			reload_time = rules.charge_cooldown
		"diver":
			rush = 0.32
			reload_time = rules.dive_cooldown
		"archer":
			var volley := {"hit": false}
			for angle in _lanes():
				var shot := preload("res://scripts/enemy_shot.gd").new()
				shot.hero = _target as Player
				shot.volley = volley
				shot.motion = aim.rotated(angle) * rules.shot_speed
				shot.remaining = rules.arrow_range
				shot.damage = rules.arrow_damage
				shot.position = global_position
				shot.z_index = 5
				get_tree().current_scene.add_child(shot)
			reload_time = 2.2
			recovery = 0.35
		"breath":
			var offset := _target.global_position - global_position
			if offset.length() <= rules.breath_range and absf(aim.angle_to(offset)) <= PI / 6:
				_target.take_damage(30)
			get_tree().current_scene.get_node("CombatFX").trail(position, position + aim * rules.breath_range, 35, Color("#ff863eaa"))
			reload_time = 5.0
			recovery = 0.8
		"shield":
			var hero := _target as Player
			if position.distance_to(hero.position) <= 94 and not hero.abilities.enabled(3):
				var before := director.player_hp
				hero.take_damage(15)
				if director.player_hp < before and director.is_running:
					hero.stunned = 1.0
					hero.knockback = position.direction_to(hero.position) * 66
			reload_time = 6.0
			recovery = 1.1

func _execute(delta: float) -> void:
	var step := minf(delta, rush)
	if role == "diver":
		global_position = global_position.lerp(landing, step / rush)
		$Sprite2D.position.y = -42 * (rush - step) / 0.32
		queue_redraw()
	else:
		var collision := move_and_collide(aim * rules.rush_speed * step)
		var before := position
		_clamp_arena()
		if collision or before != position:
			if collision and collision.get_collider() == _target:
				_target.take_damage(rules.charge_damage)
			rush = 0
	rush -= step
	if rush <= 0:
		if role == "diver":
			if landing.distance_to(_target.global_position) <= rules.dive_radius:
				_target.take_damage(rules.dive_damage)
			get_tree().current_scene.get_node("CombatFX").pulse(landing, rules.dive_radius, role_color(role))
		_reset_action()

func _reset_action() -> void:
	prepare = 0
	rush = 0
	$Sprite2D.position = Vector2.ZERO
	recovery = 0.65
	_damage_timer = attack_interval
	queue_redraw()

func _find_player() -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		_target = players[0]
	else:
		_target = null


func _move_towards_player(_delta: float) -> void:
	if _target == null:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var direction := (_target.global_position - global_position).normalized()
	velocity = direction * config.enemy_speed
	move_and_slide()


func _check_collision_damage() -> void:
	if _damage_timer > 0.0:
		return

	for i in range(get_slide_collision_count()):
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if collider is Player:
			collider.take_damage(config.enemy_damage)
			_damage_timer = attack_interval
			break


func take_damage(amount: int) -> void:
	if hp <= 0:
		return
	get_tree().current_scene.get_node("CombatFX").number(global_position, str(amount))
	hp = maxi(hp - amount, 0)
	if enemy_type == "soldier" and role != "shield" and prepare <= 0 and rush <= 0:
		recoil = 0.09
	_sprite_feedback()
	hp_changed.emit(hp, config.enemy_hp)

	if hp <= 0:
		die()


func _sprite_feedback() -> void:
	$Sprite2D.modulate = Color(1.8, 0.5, 0.5)
	create_tween().tween_property($Sprite2D, "modulate", Color.WHITE, 0.14)
	queue_redraw()

func _draw() -> void:
	var tint := role_color(role)
	var elite := role in ["shield", "breath", "aura"]
	if role != "":
		draw_arc(Vector2.ZERO, 27, 0, TAU, 32, tint, 3)
		draw_string(ThemeDB.fallback_font, Vector2(-50,-46), ROLE_NAMES[role], HORIZONTAL_ALIGNMENT_CENTER, 100, 18, tint)
		if role == "aura" and stunned <= 0:
			draw_arc(Vector2.ZERO, rules.aura_radius, 0, TAU, 64, Color(tint,0.45), 2)
			draw_circle(Vector2.ZERO, rules.aura_radius, Color(tint,0.055))
		if prepare > 0 or rush > 0:
			var fill := Color(tint,0.22)
			if role == "diver" or role == "shield":
				var center := to_local(landing) if role == "diver" else Vector2.ZERO
				var radius := rules.dive_radius if role == "diver" else 94.0
				draw_circle(center, radius, fill)
				draw_arc(center, radius, 0, TAU, 48, tint, 3)
				draw_arc(center, radius * prepare / windup, 0, TAU, 48, tint, 2)
			elif role == "breath":
				var fan := PackedVector2Array([Vector2.ZERO])
				for i in 25:
					fan.append(aim.rotated((i-12)*PI/72) * rules.breath_range)
				draw_colored_polygon(fan, fill)
				draw_polyline(fan, tint, 2)
			else:
				var length := rules.arrow_range if role == "archer" else rules.charge_range
				if rush > 0:
					length = rules.rush_speed * rush
				if role == "archer":
					for angle in _lanes():
						draw_line(Vector2.ZERO, aim.rotated(angle)*length, fill, 54)
						draw_line(Vector2.ZERO, aim.rotated(angle)*length, tint, 2)
				else:
					draw_line(Vector2.ZERO, aim * length, fill, 70)
					draw_line(Vector2.ZERO, aim * length, tint, 2)
			draw_arc(Vector2.ZERO, 31, -PI/2, TAU*(1.0-prepare/windup)-PI/2, 32, Color.WHITE, 4)
	if hp > 0 and (elite or hp < config.enemy_hp):
		var width := 72.0 if elite else 40.0
		draw_rect(Rect2(-width/2,-39,width,6), Color("#182238"))
		draw_rect(Rect2(-width/2,-39,width*hp/config.enemy_hp,6), tint)

func die() -> void:
	if role == "aura":
		remove_from_group("dragon_aura")
		get_tree().current_scene.get_node("CombatFX").pulse(position, rules.aura_radius, role_color(role))
	var manager := get_tree().get_first_node_in_group("game_manager") as GameManager
	if manager.is_running:
		manager.drop_qp(global_position, maxi(1, roundi(qp_value * manager.config.drop_scale)))
		drop_exp()
	died.emit(global_position)
	queue_free()


func drop_exp() -> void:
	var game_manager := get_tree().get_first_node_in_group("game_manager") as GameManager
	if game_manager and randf() < game_manager.config.exp_drop_chance:
		game_manager.loose_exp += game_manager.config.exp_per_orb
		_spawn_exp_orb()


func _spawn_exp_orb() -> void:
	var exp_scene := preload("res://scenes/experience_orb.tscn") as PackedScene
	var exp_orb := exp_scene.instantiate() as Node2D
	exp_orb.global_position = global_position
	get_tree().current_scene.add_child.call_deferred(exp_orb)
