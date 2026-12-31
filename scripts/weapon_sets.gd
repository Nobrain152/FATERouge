extends RefCounted

# Obsidian《职阶与武器系统》双持与混搭。每行两个数是该档总值，按实际槽数取最高档。
const NAMES := {"长剑":"剑系","短弓":"弓系","长枪":"长柄","重锤":"重型","匕首":"短刃"}
const VALUES := {
	"长剑":[[0,0],[30,10],[45,15],[60,20]],
	"短弓":[[0,0],[30,5],[60,10],[90,15]],
	"长枪":[[0,0],[12,8],[24,16],[36,24]],
	"重锤":[[0,0],[10,20],[20,40],[30,60]],
	"匕首":[[0,0],[15,80],[20,110],[25,140]]
}
const SINGLE_DAGGER := [10,50]
const MIXED_DAMAGE := 10
var counts: Dictionary = {}
var mixed := false

func _init(families: Array = []) -> void:
	for key: String in NAMES:
		counts[key] = families.count(key)
	mixed = counts["短弓"] > 0 and counts["短弓"] < families.size()

func pieces(key: String) -> int:
	return int(counts.get(key,0))

func threshold(key: String) -> int:
	return pieces(key) - pieces(key) % 2

func bonus(key: String) -> Array:
	if key == "匕首" and pieces(key) == 1:
		return SINGLE_DAGGER
	return VALUES[key][threshold(key) >> 1]

static func effect(key: String, amount: int) -> String:
	var pair: Array = VALUES[key][amount >> 1]
	match key:
		"长剑":
			return "攻速 +%d%%、暴击 +%d%%" % pair
		"短弓":
			return "射程 +%d 像素、暴击 +%d%%" % pair
		"长枪":
			return "贯穿宽度 +%d 像素、伤害 +%d%%" % pair
		"重锤":
			return "震击半径 +%d 像素、暴伤 +%d%%" % pair
	return "闪避 +%d%%、闪避后下一击伤害 +%d%%" % pair

func progress(key: String) -> String:
	var n := pieces(key)
	if n == 6:
		return "%s 6/6 · 已集齐" % NAMES[key]
	var goal := threshold(key)+2
	return "%s %d/%d · 再购 %d 件" % [NAMES[key],n,goal,goal-n]

func overview() -> String:
	var lines := PackedStringArray()
	for key: String in NAMES:
		if pieces(key) == 0:
			continue
		var n := threshold(key)
		var desc := effect(key,n) if n > 0 else "尚未激活"
		lines.append(progress(key) + "    " + desc)
	if mixed:
		lines.append("混搭已激活 · 全武器伤害 +%d%%" % MIXED_DAMAGE)
	return "\n".join(lines)

func removal_warning(key: String) -> String:
	var warnings := PackedStringArray()
	if pieces(key) > 0 and pieces(key) == threshold(key):
		warnings.append(NAMES[key] + ("失效" if pieces(key) == 2 else "降档"))
	var melee := 0
	for family: String in NAMES:
		if family != "短弓":
			melee += pieces(family)
	if mixed and (pieces("短弓") if key == "短弓" else melee) == 1:
		warnings.append("混搭失效")
	return "、".join(warnings)

func changes(after: RefCounted) -> String:
	var lines := PackedStringArray()
	for key: String in NAMES:
		var old := threshold(key)
		var goal: int = after.threshold(key)
		if old == goal:
			continue
		if goal == 0:
			lines.append("失去%s %d 件档    %s" % [NAMES[key],old,effect(key,old)])
		elif old == 0:
			lines.append("激活%s %d 件档    %s" % [NAMES[key],goal,effect(key,goal)])
		else:
			lines.append("%s%s  %d → %d 件档    %s" % ["升档" if goal > old else "降档",NAMES[key],old,goal,effect(key,goal)])
	if mixed != after.mixed:
		lines.append(("激活" if after.mixed else "失去") + "混搭    全武器伤害 +%d%%" % MIXED_DAMAGE)
	return "套装档位不变" if lines.is_empty() else "\n".join(lines)
