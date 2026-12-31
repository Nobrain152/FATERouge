extends RefCounted

# 仅在副本上运行正式装备逻辑，包括满槽合成和被动专精。
const Gear = preload("res://scripts/loadout.gd")

static func simulate(player: Player, key: String, tier: int) -> Dictionary:
	var original := player.equipment
	var trial := Gear.new()
	trial.slots = original.slots.duplicate(true)
	trial.items = original.items.duplicate(true)
	trial.growth = original.growth
	if not trial.equip(key, tier):
		return {}
	var cfg := player.base_config.duplicate() as GameConfig
	trial.apply(player.servant_type, cfg)
	return {"gear":trial, "config":cfg}

static func line(p: Gear.Profile) -> String:
	var area := ""
	if p.family in ["长枪","重锤"]:
		area = ("   贯穿宽度 " if p.family == "长枪" else "   震击半径 ") + str(roundi(p.extent))
	return "%.1f 伤害   %.2f 秒   射程 %d   暴击 %d%%   暴伤 %d%%" % [
		p.attack, p.cooldown, roundi(p.reach_px), roundi(p.crit * 100), roundi(p.critical_power * 100)] + area

static func comparison(player: Player, key: String, tier: int, cost: int, balance: int) -> String:
	var gear := player.equipment
	var weapon := key in Gear.WEAPONS
	var lines := PackedStringArray()
	lines.append(Gear.TITLES[key] if weapon else Gear.ITEMS[key][1])
	lines.append("售价 %d QP    ·    %s" % [cost, ("购入后剩余 %d QP" % (balance-cost)) if balance >= cost else ("还差 %d QP" % (cost-balance))])
	var result := simulate(player,key,tier)
	if result.is_empty():
		lines.append("六槽已满，没有可合成的同名同阶武器。" if weapon else "该道具已达到持有上限。")
		return "\n".join(lines)
	var after: Gear = result.gear
	var cfg: GameConfig = result.config
	if weapon:
		if gear.slots.size() == Gear.CAPACITY:
			lines.append("自动合成    第 %d 槽 → %s %s" % [gear.matching(key,tier)+1,key,Gear.RANK[tier+1]])
		else:
			lines.append("新增第 %d 槽" % after.slots.size())
	else:
		lines.append("持有   %d → %d   /   上限 %d" % [gear.items.get(key,0),after.items[key],Gear.ITEMS[key][2]])
		if (key == "双月剑鞘" and after.slots.filter(func(s: Dictionary) -> bool: return s.key == "长剑").size() < 2):
			lines.append("尚未满足两把长剑的条件。")
		for required in ["长剑","短弓","重锤","长枪"]:
			if Gear.ITEMS[key][1].contains(required) and not after.slots.any(func(s: Dictionary) -> bool: return s.key == required):
				lines.append("尚未装备%s，专精暂不生效。" % required)
	if weapon:
		var family := Gear.family(key)
		lines.append("\n" + gear.sets.changes(after.sets))
		lines.append("购后    " + after.sets.progress(family))
		var n := after.sets.threshold(family)
		if n < 6:
			lines.append("下一档    %d 件    %s" % [n+2,Gear.Sets.effect(family,n+2)])
		lines.append("当前    " + gear.synergies())
		lines.append("购后    " + after.synergies())
	lines.append("\n单体普攻估算    %.1f → %.1f / 秒" % [gear.attack_rate(),after.attack_rate()])
	lines.append("含常驻暴击，不计距离条件、穿透、多目标与宝具。")
	lines.append("耐久 %d → %d     移速 %d → %d     减伤 %d%% → %d%%" % [
		player.config.player_max_hp,cfg.player_max_hp,roundi(player.config.player_speed),roundi(cfg.player_speed),
		roundi(gear.reduction*100),roundi(after.reduction*100)])
	var benefits := {"量子":["QP收益",50],"星之砂":["宝具威力",22],"万死的毒针":["敌方减速",10],"传承结晶":["御主冷却缩减",20]}
	if key in benefits:
		var modifier: int = benefits[key][1]
		var initial := int(gear.items.get(key,0)) * modifier
		if key == "量子":
			initial += gear.growth.amount("QP获取率")
		if key == "星之砂":
			initial += gear.growth.amount("宝具")
		lines.append("%s   +%d%% → +%d%%" % [benefits[key][0],initial,initial + modifier])
	if key == "匕首":
		lines.append("回避   %d%% → %d%%" % [player.dodge_rate(),after.growth.amount("闪避")+after.sets.bonus("匕首")[0]])
	for i in after.slots.size():
		var p := after.profiles[i]
		if i < gear.slots.size() and line(gear.profiles[i]) == line(p) and gear.profiles[i].tier == p.tier:
			continue
		lines.append("\n" + p.source)
		if i < gear.slots.size():
			lines.append("当前    " + line(gear.profiles[i]))
		lines.append("购后    " + line(p))
	return "\n".join(lines)
