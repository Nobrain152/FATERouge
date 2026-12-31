extends RefCounted

const Gear = preload("res://scripts/loadout.gd")

static func capture(gm: GameManager, player: Player, support: int) -> Dictionary:
	var gear := player.equipment
	var weapons: Array[Dictionary] = []
	for slot in gear.slots:
		weapons.append({"key":slot.key, "tier":slot.tier})
	return {
		"version":1, "chapter":gm.chapter + 1, "job":player.servant_type, "support":support,
		"level":gm.player_level, "exp":gm.player_exp, "required":gm.exp_to_next_level, "qp":gm.qp,
		"slots":weapons, "items":gear.items, "totals":gear.growth.totals, "history":gear.growth.history,
		"locked":gear.locked, "locked_tiers":gear.locked_tiers, "locked_prices":gear.locked_prices
	}.duplicate(true)

static func valid(data: Variant, id: int) -> bool:
	if not data is Dictionary or data.get("version") != 1 or data.get("chapter") != id:
		return false
	if not Gear.STARTERS.has(data.get("job")):
		return false
	for key in ["level","exp","required","qp","support"]:
		if not data.get(key) is int or data[key] < 0:
			return false
	if data.level < 1 or data.exp >= data.required or data.support >= preload("res://scripts/abilities.gd").SUPPORT.size():
		return false
	for key in ["slots","history","locked","locked_tiers","locked_prices"]:
		if not data.get(key) is Array or (key.begins_with("locked") and data[key].size() != 4):
			return false
	if data.slots.size() > Gear.CAPACITY or not data.get("items") is Dictionary or not data.get("totals") is Dictionary:
		return false
	for slot in data.slots:
		if not slot is Dictionary or not Gear.WEAPONS.has(slot.get("key")) or slot.get("tier") not in [1,2,3,4]:
			return false
	for key in data.items:
		if not Gear.ITEMS.has(key) or not data.items[key] is int or data.items[key] < 1:
			return false
	for key in data.totals:
		if not data.totals[key] is int:
			return false
	for card in data.history:
		if not card is Dictionary or not card.get("key") is String or not card.get("gain") is int or not card.get("tier") is int:
			return false
	for i in 4:
		var key: Variant = data.locked[i]
		if key != "" and not Gear.WEAPONS.has(key) and not Gear.ITEMS.has(key):
			return false
		if data.locked_tiers[i] not in [1,2,3,4] or not data.locked_prices[i] is int or data.locked_prices[i] < 0:
			return false
	return true

# 在场景切换成功后交给 Main，与章内进关共用初始化流程。
static func prepare(tree: SceneTree, snapshot: Dictionary) -> void:
	var data := snapshot.duplicate(true)
	var gear := Gear.new()
	gear.slots.assign(data.slots)
	gear.items = data.items
	gear.growth.totals = data.totals
	gear.growth.history.assign(data.history)
	gear.locked = data.locked
	gear.locked_tiers = data.locked_tiers
	gear.locked_prices = data.locked_prices
	tree.set_meta("next_stage", [1,data.level,data.exp,data.required,data.chapter])
	tree.set_meta("try_loadout",gear)
	tree.set_meta("support_choice",data.support)
	tree.set_meta("retry_orleans",data.job)
	tree.set_meta("carry_qp",data.qp)
	tree.set_meta("debug_carry",false)
