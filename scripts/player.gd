extends CharacterBody2D
class_name Player

## 玩家角色 - Saber 占位

signal hp_changed(current: int, maximum: int)
signal exp_changed(current: int, required: int)
signal level_changed(level: int)
signal attacked(target: Node2D)

@export var config: GameConfig
@export var servant_type: String = "Saber"

const Attack = preload("res://scripts/weapon_attack.gd")
const Loadout = preload("res://scripts/loadout.gd")
var base_config: GameConfig
var dodge_bonus := false
var regen_time := 0.0
var decay := 0.0
var knockback := Vector2.ZERO
var stunned := 0.0
var equipment := Loadout.new()
var mounts: Array[Control] = []
const Icon = preload("res://scripts/ui/supply_icon.gd")

@onready var abilities := $"../Abilities"
@onready var _collision: CollisionShape2D = $CollisionShape2D
@onready var _attack_area: Area2D = $AttackArea
@onready var _attack_collision: CollisionShape2D = $AttackArea/CollisionShape2D
@onready var _sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	if config == null:
		config = GameConfig.new()
	_apply_servant_type()


func _apply_servant_type() -> void:
	match servant_type:
		"Archer":
			config.player_speed = 180.0
			config.player_attack_damage = 12
			config.player_attack_range = 198.0
			config.player_attack_cooldown = 0.65
			config.player_projectile_speed = 700.0
			config.player_max_hp = 80
			_sprite.texture = load("res://assets/characters/archer.svg")
		"Lancer":
			config.player_speed = 190.0
			config.player_attack_damage = 12
			config.player_attack_range = 154.0
			config.player_attack_cooldown = 0.75
			config.player_projectile_speed = 560.0
			config.player_max_hp = 100
			_sprite.texture = load("res://assets/characters/lancer.svg")
		"Berserker":
			config.player_speed = 170.0
			config.player_attack_damage = 16
			config.player_attack_range = 99.0
			config.player_attack_cooldown = 1.0
			config.player_projectile_speed = 420.0
			config.player_max_hp = 120
			_sprite.texture = load("res://assets/characters/berserker.svg")
		_:
			servant_type = "Saber"
			config.player_speed = 200.0
			config.player_attack_damage = 10
			config.player_attack_range = 110.0
			config.player_attack_cooldown = 0.8
			config.player_projectile_speed = 520.0
			config.player_max_hp = 100
			_sprite.texture = load("res://assets/characters/saber.svg")

	equipment.growth.apply_base(config)
	base_config = config.duplicate() as GameConfig
	equipment.apply(servant_type, config)
	_attack_collision.shape.radius = config.player_attack_range
	for icon in mounts:
		icon.queue_free()
	mounts.clear()
	for i in equipment.slots.size():
		var profile := equipment.profiles[i]
		var mount := Icon.new(profile.weapon)
		mount.in_world = true
		mount.size = Vector2(86, 86)
		mount.pivot_offset = Vector2(43, 43)
		mount.scale = Vector2.ONE * 0.45
		mount.position = Vector2.UP.rotated(TAU * i / equipment.slots.size()) * 53 - mount.pivot_offset
		add_child(mount)
		mounts.append(mount)


func _physics_process(delta: float) -> void:
	if not (get_tree().get_first_node_in_group("game_manager") as GameManager).is_running:
		return
	regen_time += delta
	if regen_time >= 1.0:
		var ticks := floori(regen_time)
		regen_time -= ticks
		var manager := $"../GameManager" as GameManager
		var recovered := mini(manager.player_max_hp - manager.player_hp, ticks * equipment.growth.amount("生命回复"))
		if recovered > 0 and manager.player_hp > 0:
			manager.player_hp += recovered
			hp_changed.emit(manager.player_hp, manager.player_max_hp)
			$"../CombatFX".number(position, "+%d" % recovered, Color("#8af5ae"))
	if equipment.items.has("黑兽脂"):
		decay += delta
		if decay >= 1.0:
			decay -= 1.0
			var gm := $"../GameManager" as GameManager
			gm.player_hp = maxi(1, gm.player_hp - 1)
			hp_changed.emit(gm.player_hp, gm.player_max_hp)
	if stunned > 0:
		var step := knockback.limit_length(440.0 * delta)
		if step != Vector2.ZERO:
			move_and_collide(step)
			knockback -= step
			position = position.clamp(Vector2(20,20), $"../Background".size - Vector2(20,20))
		stunned -= delta
		return
	_move(delta)
	_auto_attack(delta)


func _move(_delta: float) -> void:
	var input_dir := Vector2.ZERO

	if Input.is_action_pressed("move_up"):
		input_dir.y -= 1.0
	if Input.is_action_pressed("move_down"):
		input_dir.y += 1.0
	if Input.is_action_pressed("move_left"):
		input_dir.x -= 1.0
	if Input.is_action_pressed("move_right"):
		input_dir.x += 1.0

	input_dir = input_dir.normalized()
	velocity = input_dir * config.player_speed * (2.0 if abilities.enabled(4) else 1.0)
	move_and_slide()
	var margin := Vector2.ONE * (_collision.shape as CircleShape2D).radius
	position = position.clamp(margin, ($"../Background" as Control).size - margin)


func _auto_attack(delta: float) -> void:
	var bodies := _attack_area.get_overlapping_bodies()
	var assigned: Array[Enemy] = []
	for i in equipment.profiles.size():
		var profile := equipment.profiles[i]
		if i < mounts.size():
			mounts[i].modulate.a = clampf(1.0 - 0.62 * profile.remaining / profile.cooldown, 0.38, 1)
		profile.remaining -= delta * (1.5 if abilities.enabled(4) else 1.0)
		if profile.remaining > 0:
			continue
		var target: Enemy = null
		var best := INF
		for body in bodies:
			if not body is Enemy or body.hp <= 0:
				continue
			var distance := global_position.distance_to(body.global_position)
			if distance > profile.reach_px:
				continue
			var score := distance + (profile.reach_px if assigned.has(body) else 0.0)
			if score < best:
				target = body
				best = score
		if target != null:
			assigned.append(target)
			profile.remaining = profile.cooldown
			_perform_attack(target, profile)
			if not $"../GameManager".is_running:
				return


func _perform_attack(target: Enemy, profile: Loadout.Profile) -> void:
	var boost := dodge_bonus
	dodge_bonus = false
	var power := profile.attack
	if boost:
		profile.attack *= 1.0 + equipment.sets.bonus("匕首")[1] / 100.0
	Attack.fire(self, target, profile, 0.3 if abilities.enabled(0) else 0.0)
	profile.attack = power
	($"../GameManager" as GameManager).battle_charge(3 if servant_type == "Berserker" else 4)
	attacked.emit(target)


# 对应 Obsidian 属性系统对比 / 生命偷取，余量按百分之一点生命累计。
var drain_remainder := 0

func deal_damage(enemy: Enemy, amount: int, source := "宝具") -> void:
	var gm := $"../GameManager" as GameManager
	if not gm.is_running or gm.is_paused or enemy.hp <= 0 or amount <= 0:
		return
	# 转阶段会立刻重置敌人 HP，须先按本阶段剩余生命计算。
	var actual := mini(amount, enemy.hp)
	gm.output[source] = int(gm.output.get(source, 0)) + actual
	if gm.player_hp < gm.player_max_hp and gm.player_hp > 0:
		drain_remainder += actual * equipment.growth.amount("吸血")
		var heal := mini(floori(drain_remainder / 100.0), gm.player_max_hp - gm.player_hp)
		if heal > 0:
			gm.player_hp += heal
			drain_remainder = 0 if gm.player_hp == gm.player_max_hp else drain_remainder % 100
			hp_changed.emit(gm.player_hp, gm.player_max_hp)
			$"../CombatFX".number(position, "+%d" % heal, Color("#8af5ae"))
	enemy.take_damage(amount)
	if source != "宝具" and enemy.hp > 0 and enemy.enemy_type != "boss":
		var distance := equipment.growth.amount("击退")
		if distance > 0:
			enemy.push_away(global_position, distance)

func has_dagger() -> bool:
	return equipment.profiles.any(func(p: Loadout.Profile) -> bool: return p.weapon == "匕首")

func dodge_rate() -> int:
	return equipment.growth.amount("闪避") + int(equipment.sets.bonus("匕首")[0])

func take_damage(amount: int) -> void:
	if abilities.enabled(3):
		return
	var chance := dodge_rate()
	if chance > 0 and randf() < chance / 100.0:
		dodge_bonus = has_dagger()
		$"../CombatFX".number(position, "闪避")
		return
	if abilities.enabled(6):
		amount = roundi(amount * 0.5)
	var game_manager := get_tree().get_first_node_in_group("game_manager") as GameManager
	if game_manager:
		var before := game_manager.player_hp
		game_manager.take_damage(roundi(amount * (1.0 - equipment.reduction)))
		if game_manager.player_hp < before:
			$"../CombatFX".number(position, str(game_manager.player_hp - before), Color("#ff776d"))
			_sprite.modulate = Color(1.8, 0.45, 0.45)
			_sprite.create_tween().tween_property(_sprite, "modulate", Color.WHITE, 0.22)
		hp_changed.emit(game_manager.player_hp, game_manager.player_max_hp)


func add_exp(amount: int) -> void:
	var game_manager := get_tree().get_first_node_in_group("game_manager") as GameManager
	if game_manager:
		game_manager.add_exp(amount)
		exp_changed.emit(game_manager.player_exp, game_manager.exp_to_next_level)


func on_level_up(level: int) -> void:
	level_changed.emit(level)
	var game_manager := get_tree().get_first_node_in_group("game_manager") as GameManager
	if game_manager:
		hp_changed.emit(game_manager.player_hp, game_manager.player_max_hp)
