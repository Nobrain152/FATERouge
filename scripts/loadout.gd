extends RefCounted

const Sets = preload("res://scripts/weapon_sets.gd")
var sets := Sets.new()
const Profile = preload("res://scripts/weapon_stats.gd")
const CAPACITY := 6
const STARTERS := {"Saber": "长剑", "Archer": "短弓", "Lancer": "长枪", "Berserker": "重锤"}
const RANK := ["", "Ⅰ", "Ⅱ", "Ⅲ", "Ⅳ"]
# 价格、伤害、距离、攻击类型、攻速、角度/宽度/半径/弹速
const WEAPONS := {
	"太刀": [42,0.88,1.1,"长剑",1.24,90],
	"圣剑": [65,1.36,1.15,"长剑",0.82,155],
	"战枪": [54,1.48,1.3,"长枪",0.84,72],
	"长弓": [55,1.42,1.85,"短弓",0.76,1.35],
	"复合弓": [60,0.76,1.5,"短弓",1.55,1.12],
	"斧头": [48,1.28,1.05,"重锤",1.18,62],
	"巨剑": [62,1.65,1.2,"重锤",0.78,102],
	"匕首": [32,0.54,0.76,"匕首",2.2,65],
	"长剑": [35, 1.0, 1.0], "短弓": [45, 1.0, 1.5],
	"长枪": [45, 1.2, 1.3], "重锤": [55, 1.5, 1.0],
}
# 对应道具图鉴 / 被动道具
const ITEMS := {
	"磨剑砂": [18, "长剑伤害+8%", 3],
	"燕尾剑穗": [18, "长剑攻速+7%", 3],
	"双月剑鞘": [45, "装备两把以上长剑时，长剑暴击率+12%", 1],
	"碎刃契约": [45, "长剑伤害+35%，其他武器伤害−15%", 1],
	"鹰翎": [18, "短弓射程+30像素", 3],
	"绷弦蜡": [18, "短弓攻速+8%", 3],
	"测距铜镜": [30, "距离超过250像素时，短弓伤害+18%", 2],
	"追风箭袋": [30, "短弓弹速+35%，射程+15像素", 2],
	"白蜡枪杆": [18, "长枪射程+20像素", 3],
	"赤缨": [18, "长枪暴击率+4%", 3],
	"铸铁锤箍": [18, "重锤伤害+10%", 3],
	"轻木锤柄": [18, "重锤攻速+9%", 3],
	"崩岩粉": [30, "重锤暴伤+30%", 2],
	"铁砧吊坠": [30, "重锤伤害+24%，移速−8%", 1],
	"黑兽脂": [45, "武器伤害+10%，战斗中每秒损失1生命，最低保留1点", 1],
	"魔术髓液": [30, "攻速+12%，生命上限−10", 2],
	"凶骨": [18, "暴伤+12%", 3],
	"极光之钢": [45, "武器合成至Ⅲ阶及以上时，该武器伤害+20%", 1],
	"铁杭": [18, "生命上限+18", 3],
	"重装胸甲": [30, "减伤+8%，移速−5%", 2],
	"风之结晶": [18, "移速+8%", 3],
	"传承结晶": [65, "主动技能冷却−20%，不影响道具", 1],
	"星之砂": [45, "宝具伤害+22%", 1],
	"魔石": [18, "攻击伤害 +5%", 20],
	"英雄之证": [22, "暴击率 +3%", 10],
	"棋子": [40, "生命上限 +100", 2],
	"虚影之尘": [30, "移动速度 +20%", 3],
	"蛮神心脏": [45, "暴击伤害 +50%", 2],
	"万死的毒针": [35, "敌方移速 −10%", 3],
	"量子": [40, "击杀获得 QP +50%", 2],
	"愚者之锁": [50, "抵挡一次致命伤害", 1],
}
const TITLES := {
	"太刀":"90° 快斩", "圣剑":"155° 横扫", "战枪":"宽 72 贯穿 · 远距增伤",
	"长弓":"远射 · 弹速 +35%", "复合弓":"速射 · 攻速 +55%",
	"斧头":"半径 62 快速震击", "巨剑":"半径 102 重击", "匕首":"65° 连斩 · 闪避 +10%",
	"长剑": "120° 横扫 · 剑阶减伤", "短弓": "单体箭 · 射程 +50% · 暴击 +15%",
	"长枪": "宽 48 贯穿 · 远距增伤", "重锤": "半径 85 震击 · 攻速 −20%",
}
var growth := preload("res://scripts/growth.gd").new()
var slots: Array[Dictionary] = []
var items: Dictionary = {}
static func family(key: String) -> String:
	if key in WEAPONS and WEAPONS[key].size() > 3:
		return WEAPONS[key][3]
	return key

var locked_tiers := [1,1,1,1]
var locked_prices := [0,0,0,0]
var locked := ["", "", "", ""]
var profiles: Array[Profile] = []
var reduction := 0.0

func select_starter(job: String) -> void:
	slots.clear()
	equip(STARTERS[job])

func apply(job: String, cfg: GameConfig) -> void:
	profiles.clear()
	reduction = 0
	var base := cfg.duplicate() as GameConfig
	var names := slots.map(func(s: Dictionary) -> String: return s.key)
	var families := names.map(func(k: String) -> String: return family(k))
	sets = Sets.new(families)
	for i in maxi(1, slots.size()):
		var part := base.duplicate() as GameConfig
		var profile := Profile.new()
		if not slots.is_empty():
			profile.weapon = slots[i].key
			profile.tier = slots[i].tier
		profile.source = "%d 槽 · %s%s" % [i+1, profile.weapon, RANK[profile.tier]] if profile.weapon != "" else "基础攻击"
		profile.items = items.duplicate()
		if names.count("长剑") < 2:
			profile.items.erase("双月剑鞘")
		if not names.has("长剑"):
			profile.items.erase("碎刃契约")
		if not names.has("重锤"):
			profile.items.erase("铁砧吊坠")
		profile.apply(job, part, WEAPONS, sets)
		profile.apply_growth(growth)
		profile.crit = minf(1.0, profile.crit + growth.amount("暴击率") / 100.0)
		profile.critical_power += growth.amount("暴击伤害") / 100.0
		profile.reduction += growth.amount("伤害减免") / 100.0
		profiles.append(profile)
		reduction = maxf(reduction, profile.reduction)
		cfg.player_speed = part.player_speed if i == 0 else maxf(cfg.player_speed, part.player_speed)
		cfg.player_max_hp = part.player_max_hp
		cfg.player_attack_range = maxf(cfg.player_attack_range, profile.reach_px)
		if i == 0:
			cfg.player_attack_damage = roundi(profile.attack)
			cfg.player_attack_cooldown = profile.cooldown

func matching(key: String, tier: int, skip := -1) -> int:
	for i in slots.size():
		if i != skip and slots[i].key == key and slots[i].tier == tier:
			return i
	return -1

func can_buy(key: String, tier := 1) -> bool:
	if key in WEAPONS:
		return slots.size() < CAPACITY or (tier < 4 and matching(key, tier) >= 0)
	return key in ITEMS and int(items.get(key, 0)) < int(ITEMS[key][2])

func equip(key: String, tier := 1) -> bool:
	if tier < 1 or tier > 4 or not can_buy(key, tier):
		return false
	if key in ITEMS:
		items[key] = int(items.get(key, 0)) + 1
	elif slots.size() == CAPACITY:
		slots[matching(key, tier)].tier = tier + 1
	else:
		slots.append({"key": key, "tier": tier})
	return true

func partner(i: int) -> int:
	if i < 0 or i >= slots.size() or slots[i].tier >= 4:
		return -1
	return matching(slots[i].key, slots[i].tier, i)

func merge(i: int) -> bool:
	var other := partner(i)
	if other < 0:
		return false
	slots[i]["last_damage"] = int(slots[i].get("last_damage",0)) + int(slots[other].get("last_damage",0))
	slots[i].tier += 1
	slots.remove_at(other)
	return true

func refund(i: int) -> int:
	var slot := slots[i]
	return floori(WEAPONS[slot.key][0] * 0.5 * pow(2, slot.tier - 1))

func summary() -> String:
	var result := PackedStringArray()
	for slot in slots:
		result.append(slot.key + RANK[slot.tier])
	return "初始攻击" if result.is_empty() else "  ".join(result)

func synergies() -> String:
	var list := PackedStringArray()
	for key: String in Sets.NAMES:
		var n := sets.threshold(key)
		if n > 0:
			list.append(("双剑已激活" if key == "长剑" else Sets.NAMES[key]) + " %d件档" % n)
	if sets.mixed:
		list.append("混搭已激活 +%d%%" % Sets.MIXED_DAMAGE)
	return "尚无套装 · 同系两件起效" if list.is_empty() else "    |    ".join(list)

func attack_rate() -> float:
	var value := 0.0
	for p in profiles:
		value += p.attack * (1.0 + p.crit * (p.critical_power - 1.0)) / p.cooldown
	return value
