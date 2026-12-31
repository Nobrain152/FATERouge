extends RefCounted

const Sets = preload("res://scripts/weapon_sets.gd")

# 职阶与武器系统：每个槽单独计算射程、伤害和冷却。
var extent := 0.0
var arrow_speed := 1.0
func count(key: String) -> int:
	return items.get(key, 0)

var source := "基础攻击"
var family := ""
var tier := 1
var cooldown := 0.0
var reach_px := 0.0
var remaining := 0.0
var weapon := ""
var items: Dictionary = {}
var crit := 0.0
var critical_power := 1.5
var reduction := 0.0
var base_range := 0.0
var skill_base := 0.0
var attack := 0.0

func apply(job: String, cfg: GameConfig, weapons: Dictionary, sets: Sets) -> void:
	var power := 1.0
	var reach := 1.0
	var haste := 1.0
	var speed := 1.0
	reduction = 0.0
	base_range = cfg.player_attack_range
	crit = 0.03 * int(items.get("英雄之证", 0))
	critical_power = 1.5 + 0.5 * int(items.get("蛮神心脏", 0))
	family = weapon
	if weapon != "":
		var row: Array = weapons[weapon]
		if row.size() > 3:
			family = row[3]
			haste = row[4]
			extent = row[5]
			if family == "短弓":
				arrow_speed = extent
		power = weapons[weapon][1]
		reach = weapons[weapon][2]
		if family == "短弓":
			crit += 0.15
		if family == "重锤":
			haste *= 0.8
			critical_power += 0.3
		match job:
			"Saber":
				if family == "长剑":
					power *= 1.2
					reduction = 0.1
				elif family == "重锤":
					power *= 1.3
					haste -= 0.3
			"Archer":
				if family == "短弓":
					reach *= 2.0
					crit += 0.25
				else:
					power *= 0.8
			"Lancer":
				if family == "长枪":
					reach *= 1.5
					speed += 0.2
				elif family == "重锤":
					power *= 1.2
					haste -= 0.1
			"Berserker":
				if family == "重锤":
					power *= 1.5
					critical_power += 0.6
				else:
					power *= 1.2 if family == "短弓" else 1.3
	if count("碎刃契约") > 0:
		power *= 1.35 if weapon == "长剑" else 0.85
	match weapon:
		"长剑":
			power *= 1 + 0.08 * count("磨剑砂")
			haste += 0.07 * count("燕尾剑穗")
			if sets.threshold("长剑") >= 2:
				crit += 0.12 * count("双月剑鞘")
		"短弓":
			haste += 0.08 * count("绷弦蜡")
			arrow_speed += 0.35 * count("追风箭袋")
		"长枪":
			crit += 0.04 * count("赤缨")
		"重锤":
			power *= 1 + 0.10 * count("铸铁锤箍") + 0.24 * count("铁砧吊坠")
			haste += 0.09 * count("轻木锤柄")
			critical_power += 0.30 * count("崩岩粉")
	speed += 0.08 * count("风之结晶") - 0.05 * count("重装胸甲") - 0.08 * count("铁砧吊坠")
	reduction += 0.08 * count("重装胸甲")
	critical_power += 0.12 * count("凶骨")
	haste += 0.12 * count("魔术髓液")
	cfg.player_max_hp += 18 * count("铁杭") - 10 * count("魔术髓液")
	power *= 1.0 + 0.10 * count("黑兽脂")
	if tier >= 3:
		power *= 1.0 + 0.2 * count("极光之钢")
	# 双剑基础档延续全槽效果，进阶差额只加在剑系。
	if sets.threshold("长剑") >= 2:
		var sword: Array = sets.bonus("长剑") if family == "长剑" else sets.VALUES["长剑"][1]
		haste += sword[0] / 100.0
		crit += sword[1] / 100.0
	if family == "短弓":
		crit += sets.bonus(family)[1] / 100.0
	elif family == "长枪":
		extent = (extent if extent > 0 else 48.0) + sets.bonus(family)[0]
		power *= 1.0 + sets.bonus(family)[1] / 100.0
	elif family == "重锤":
		extent = (extent if extent > 0 else 85.0) + sets.bonus(family)[0]
		critical_power += sets.bonus(family)[1] / 100.0
	if sets.mixed:
		power *= 1.0 + sets.MIXED_DAMAGE / 100.0
	power *= pow(2.1, tier - 1)
	attack = cfg.player_attack_damage * power * (1.0 + 0.05 * int(items.get("魔石", 0)))
	cfg.player_attack_damage = roundi(attack)
	cfg.player_attack_range *= reach
	cfg.player_attack_cooldown /= haste
	if weapon == "短弓":
		cfg.player_attack_range += 30 * count("鹰翎") + 15 * count("追风箭袋")
	if weapon == "长枪":
		cfg.player_attack_range += 20 * count("白蜡枪杆")
	if family == "短弓":
		cfg.player_attack_range += sets.bonus(family)[0]
	reach_px = cfg.player_attack_range
	cooldown = cfg.player_attack_cooldown
	cfg.player_speed *= speed + 0.2 * int(items.get("虚影之尘", 0))
	cfg.player_max_hp += 100 * int(items.get("棋子", 0))

func apply_growth(growth: RefCounted) -> void:
	skill_base = attack
	var key := "远程伤害" if family in ["", "短弓"] else "近战伤害"
	attack *= 1.0 + growth.amount(key) / 100.0

func roll_damage(distance: float, bonus_crit := 0.0) -> int:
	var value := attack
	if weapon == "短弓" and distance > 250:
		value *= 1.0 + 0.18 * count("测距铜镜")
	if family == "长枪" and distance > base_range:
		value *= 1.2
	if crit + bonus_crit > 0 and randf() < crit + bonus_crit:
		value *= critical_power
	return roundi(value)
