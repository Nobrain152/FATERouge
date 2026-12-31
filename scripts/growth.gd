extends RefCounted

# 对应 Obsidian 属性系统 / 成长系统。各列按稀有度独立配置，百分比用整数点数。
const TIERS := ["普通", "稀有", "史诗", "传说", "神话"]
const COLORS := ["#d6e1ed", "#65baff", "#cb96ff", "#ffce6b", "#ff777c"]
const WEIGHTS := [48, 30, 15, 6, 1]
const BONUS_WEIGHTS := [5, 25, 40, 23, 7]

static func boosted(level: int) -> bool:
	return level > 0 and level % 5 == 0

const VALUES := {
	"魔力": [2,4,6,9,13],
	"宝具": [10,16,24,35,50],
	"NP获取率": [10,16,25,35,50],
	"生命回复": [1,2,3,4,5],
	"闪避": [3,5,7,10,14],
	"近战伤害": [8,13,19,27,38],
	"远程伤害": [8,13,19,27,38],
	"击退": [5,9,14,20,28],
	"拾取范围": [25,40,60,85,120],
	"财运": [3,5,8,12,16],
	"QP获取率": [10,16,24,35,50],
	"生命上限": [10, 16, 24, 35, 50],
	"筋力": [2, 3, 5, 7, 10],
	"攻击速度": [6, 10, 15, 22, 32],
	"攻击射程": [15, 25, 40, 60, 85],
	"移动速度": [8, 14, 22, 32, 45],
	"暴击率": [3, 5, 8, 12, 18],
	"暴击伤害": [10, 16, 25, 38, 55],
	"吸血": [1, 2, 3, 4, 5],
	"伤害减免": [3, 5, 8, 11, 15],
}
const NOTES := {
	"魔力": "每点使宝具倍率计算前的攻击 +1",
	"宝具": "按比例提高宝具伤害",
	"NP获取率": "提高出手、受击与击杀充能",
	"生命回复": "战斗中每秒回复生命",
	"闪避": "概率避开伤害，匕首按短刃件数另加10%～25%",
	"近战伤害": "剑、枪、重型与短刃普攻增伤",
	"远程伤害": "弓系与基础剑气普攻增伤",
	"击退": "普攻击退小怪，首领免疫",
	"拾取范围": "扩大经验球和QP的拾取半径",
	"财运": "提高商品品质和额外QP掉落率",
	"QP获取率": "小怪掉落增加，不影响讨伐奖励",
	"吸血":"普攻和宝具按实际伤害比例回血",
	"生命上限":"同时恢复等量生命", "筋力":"筋力每 +1，基础攻击 +1",
	"攻击速度":"缩短所有武器的出手间隔", "攻击射程":"所有武器的索敌距离增加",
	"移动速度":"每秒移动距离增加", "暴击率":"提高武器暴击概率",
	"暴击伤害":"增加暴击伤害倍率", "伤害减免":"降低受到的伤害",
}
const LABELS := {
	"魔力": "魔力（宝具基础值）",
	"宝具": "宝具（宝具威力）",
	"NP获取率": "NP获得量",
	"生命回复": "自我回复（生命）",
	"闪避": "回避（闪避率）",
	"近战伤害": "武艺（近战伤害）",
	"远程伤害": "射击（远程伤害）",
	"击退": "怪力（击退距离）",
	"拾取范围": "魔力感知（拾取范围）",
	"财运": "财运（补给运）",
	"QP获取率": "黄金律（QP获取）",
	"伤害减免":"防御力（减伤）", "暴击伤害":"暴击威力", "攻击射程":"攻击范围（射程）",
	"筋力": "筋力（基础攻击）", "生命上限": "耐久（生命上限）",
	"移动速度": "敏捷（移动速度）", "暴击率": "幸运（暴击率）"
}

func display_name(key: String) -> String:
	return LABELS.get(key, key)

const CAPS := {"NP获取率": 150, "生命回复": 10, "闪避": 50, "击退": 60, "拾取范围": 400, "财运": 40, "QP获取率": 150, "吸血": 20, "伤害减免": 65, "暴击率": 60}
var totals: Dictionary = {}
var history: Array[Dictionary] = []

func amount(key: String) -> int:
	return totals.get(key, 0)

func unit(key: String) -> String:
	if key == "生命回复":
		return " HP/s"
	if key in ["攻击射程", "拾取范围", "击退"]:
		return " px"
	return "%" if key in ["宝具", "NP获取率", "闪避", "近战伤害", "远程伤害", "财运", "QP获取率", "吸血", "攻击速度", "暴击率", "暴击伤害", "伤害减免"] else ""

func roll_tier(level: int, roll := randi_range(1, 100)) -> int:
	var weights := BONUS_WEIGHTS if boosted(level) else WEIGHTS
	for i in weights.size():
		roll -= weights[i]
		if roll <= 0:
			return i
	return 0

func deal(level := 1, skip: Array = []) -> Array[Dictionary]:
	var pool := VALUES.keys().filter(func(k: String) -> bool: return k not in skip and amount(k) < CAPS.get(k, 999999))
	pool.shuffle()
	var cards: Array[Dictionary] = []
	for i in 3:
		var k: String = pool[i]
		var tier := roll_tier(level)
		var gain := mini(VALUES[k][tier], CAPS.get(k, 999999) - amount(k))
		cards.append({"level": level, "key": k, "tier": tier, "gain": gain})
	return cards

func take(card: Dictionary) -> void:
	totals[card.key] = amount(card.key) + card.gain
	history.append(card)

func apply_base(cfg: GameConfig) -> void:
	cfg.player_max_hp += amount("生命上限")
	cfg.player_attack_damage += amount("筋力")
	cfg.player_speed += amount("移动速度")
	cfg.player_attack_range += amount("攻击射程")
	cfg.player_attack_cooldown /= 1.0 + amount("攻击速度") / 100.0

func summary() -> String:
	var lines := PackedStringArray()
	for key in totals:
		lines.append("%s +%d%s" % [display_name(key), amount(key), unit(key)])
	return "    ".join(lines)
