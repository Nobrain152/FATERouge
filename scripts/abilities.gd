extends Node

# 对应 Obsidian：技能系统、从者系统。以当前武器中攻击力最高的一件计算。
const NAMES := {"Saber":"破晓光束", "Archer":"箭雨", "Lancer":"贯穿", "Berserker":"震地重击"}
@onready var gm: GameManager = $"../GameManager"
@onready var player: Player = $"../Player"
@onready var fx := $"../CombatFX"
# 御主系统：按七套方案分别取一项主动技能，名称、持续时间、冷却时间。
const SUPPORT := [
	["武器强化", "暴击率 +30%", 10, 45],
	["魔力补给", "NP +40%", 0, 90],
	["治愈魔术", "恢复 30% 最大生命", 0, 100],
	["令咒·防御", "免疫伤害", 8, 150],
	["令咒·速度", "移速 +100%  攻速 +50%", 12, 100],
	["令咒·魔力", "充满 NP", 0, 180],
	["防御结界", "减伤 50%", 10, 80],
]
var support := 0
var active := 0.0
var cooldown := 0.0

func enabled(index: int) -> bool:
	return active > 0 and support == index

func use_support() -> void:
	if not gm.is_running or get_tree().paused or cooldown > 0 or player.servant_type == "Berserker":
		return
	match support:
		1, 5:
			if gm.np == 100:
				return
			gm.charge(40 if support == 1 else 100)
		2:
			if gm.player_hp == gm.player_max_hp:
				return
			gm.player_hp = mini(gm.player_max_hp, gm.player_hp + roundi(gm.player_max_hp * 0.3))
			player.hp_changed.emit(gm.player_hp, gm.player_max_hp)
	active = SUPPORT[support][2]
	cooldown = SUPPORT[support][3] * (0.8 if player.equipment.items.has("传承结晶") else 1.0)
	gm.skills_used += 1
	fx.number(player.position, SUPPORT[support][0], Color("#8bf2c3"))
	fx.pulse(player.position, 120, Color("#8bf2c3"))

var rain_ticks := 0
var rain_damage := 0
var rain_center := Vector2.ZERO
var rain_timer := 0.0

func _unhandled_key_input(event: InputEvent) -> void:
	if not gm.is_running or not event.is_pressed() or event.is_echo():
		return
	if event.keycode == KEY_Q:
		use_support()
		get_viewport().set_input_as_handled()
	if event.keycode == KEY_SPACE:
		cast()
		get_viewport().set_input_as_handled()

func targets() -> Array[Enemy]:
	var result: Array[Enemy] = []
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.hp > 0:
			result.append(enemy)
	result.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return player.position.distance_squared_to(a.position) < player.position.distance_squared_to(b.position))
	return result

func strength() -> float:
	var value := 0.0
	for p in player.equipment.profiles:
		value = maxf(value, p.skill_base)
	var growth := player.equipment.growth
	var bonus := growth.amount("宝具") + (22 if player.equipment.items.has("星之砂") else 0)
	return (value + growth.amount("魔力")) * (1.0 + bonus / 100.0)

func equipped(key: String) -> bool:
	return player.equipment.slots.any(func(slot: Dictionary) -> bool: return slot.key == key)

func cast() -> void:
	if not gm.is_running or get_tree().paused or gm.np < 100 or rain_ticks > 0:
		return
	var enemies := targets()
	if enemies.is_empty():
		fx.number(player.position, "暂无目标")
		return
	gm.np = 0
	gm.skills_used += 1
	var at := player.position
	var target := enemies[0]
	var damage := strength()
	var color := Color("#ffe189")
	fx.number(at, NAMES[player.servant_type], color)
	match player.servant_type:
		"Saber":
			var direction := at.direction_to(target.position)
			var width := 300.0 if equipped("长剑") else 220.0
			var end := at + direction * 1200.0
			fx.trail(at, end, width, Color("#74deff99"), 0.55)
			fx.trail(at, end, width * 0.45, color, 0.42)
			for enemy in enemies:
				var diff := enemy.position - at
				if diff.dot(direction) >= 0 and diff.dot(direction) <= 1200 and absf(diff.cross(direction)) <= width / 2:
					player.deal_damage(enemy, roundi(damage * (4.8 if equipped("长剑") else 4.0)))
		"Archer":
			rain_center = target.position
			rain_ticks = 8 if equipped("短弓") else 5
			var bonus := 1.3 if equipped("短弓") else (1.2 if equipped("长剑") else 1.0)
			rain_damage = roundi(damage * 3.5 * bonus / 5.0)
			rain_timer = 0
		"Lancer":
			for enemy in enemies:
				if enemy.hp > target.hp:
					target = enemy
			fx.trail(at, target.position, 20, Color("#ff5786"))
			var power := 8.0 * (2 if target.hp < target.config.enemy_hp * 0.3 else 1)
			player.deal_damage(target, roundi(damage * power * (1.8 if equipped("长枪") else 1.0)))
		"Berserker":
			fx.pulse(target.position, 140, Color("#f38764"))
			target.stunned = 5 if equipped("重锤") else 3
			player.deal_damage(target, roundi(damage * (11.7 if equipped("重锤") else 9.0)))

func _process(delta: float) -> void:
	active = maxf(0, active - delta)
	cooldown = maxf(0, cooldown - delta)
	if not gm.is_running or rain_ticks <= 0:
		return
	rain_timer -= delta
	if rain_timer > 0:
		return
	rain_timer += 1
	rain_ticks -= 1
	fx.pulse(rain_center, 310, Color("#8caafa"))
	for enemy in targets():
		if enemy.position.distance_to(rain_center) <= 310:
			fx.trail(enemy.position - Vector2(60, 180), enemy.position, 9, Color("#8caafa"))
			player.deal_damage(enemy, rain_damage)
