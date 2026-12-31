extends Node

# 成就系统 / 战斗成就、收集成就、挑战成就。仅在结算时写入。
const PATH := "user://orleans_records.cfg"
var saved := ConfigFile.new()
var unlocked: Array = []
var kills := 0
var wins := 0
var new_titles := PackedStringArray()
var persist := false
const Campaign = preload("res://scripts/campaign.gd")
var campaign := Campaign.new()
var chapter_two_unlocked: bool:
	get: return campaign.unlocked(2)
var chapter_items: Array[int]:
	get: return campaign.tokens
var new_item := false

func collect_chapter(id: int) -> bool:
	return campaign.collect(id)

@onready var gm: GameManager = $"../GameManager"
@onready var player: Player = $"../Player"

func _ready() -> void:
	persist = DisplayServer.get_name() != "headless"
	if persist and FileAccess.file_exists(PATH):
		var err := saved.load(PATH)
		if err != OK:
			persist = false
			push_warning("成就存档读取失败，保留原文件")
	read_progress()
	gm.game_over.connect(settle)

func read_progress() -> void:
	kills = saved.get_value("career", "kills", 0)
	wins = saved.get_value("career", "wins", 0)
	unlocked = saved.get_value("career", "badges", [])
	campaign.restore(saved)

func award(title: String) -> void:
	if not unlocked.has(title):
		unlocked.append(title)
		new_titles.append(title)

func settle(won: bool) -> void:
	new_titles.clear()
	new_item = false
	if gm.debug_changed:
		return
	kills += gm.kills
	for n in [100, 1000, 10000]:
		if kills >= n:
			award("累计击败 %d 名敌人" % n)
	if won:
		wins += 1
		if gm.stage == 3 and campaign.finish(gm.chapter,gm.cleared):
			campaign.store_progress(saved)
			new_item = campaign.first_kill
			if gm.cleared:
				var place: String = Campaign.BOOK[gm.chapter].name
				award("首次讨伐%s首领" % place)
				if gm.hits_taken == 0:
					award("无伤讨伐%s首领" % place)
		if gm.hits_taken == 0:
			award("无伤过关")
		if gm.skills_used == 0:
			award("未使用技能过关")
		if player.equipment.items.is_empty():
			award("无道具过关")
		if gm.player_level == 1:
			award("一级过关")
	var weapons: Array = saved.get_value("career", "weapons", [])
	for slot in player.equipment.slots:
		if not weapons.has(slot.key):
			weapons.append(slot.key)
	if weapons.size() == player.equipment.WEAPONS.size():
		award("收齐基础武器")
	saved.set_value("career", "weapons", weapons)
	saved.set_value("career", "kills", kills)
	saved.set_value("career", "wins", wins)
	saved.set_value("career", "badges", unlocked)
	if persist and saved.save(PATH) != OK:
		push_warning("无法写入成就存档")

func summary() -> String:
	var story := "章节信物 %d / 7" % chapter_items.size()
	if campaign.normal_end:
		story += "    ·    普通结局"
	if campaign.unlocked(8):
		story += "    ·    神殿已解锁"
	if campaign.hidden_end:
		story += "    ·    真结局已解锁"
	return "累计击败 %d    ·    通关 %d    ·    成就 %d\n%s" % [kills, wins, unlocked.size(), story]

const Expedition = preload("res://scripts/expedition_state.gd")

func checkpoint_for(id: int) -> Dictionary:
	var data: Variant = saved.get_value("expedition","CH%02d" % id,{})
	return data.duplicate(true) if Expedition.valid(data,id) else {}

func checkpoint() -> bool:
	if gm.stage != 3 or gm.chapter > Campaign.MAIN or gm.is_running or gm.debug_changed or not gm.pending_levels.is_empty() or gm.chapter not in campaign.cleared:
		return false
	var data := Expedition.capture(gm,player,$"../Abilities".support)
	if not Expedition.valid(data,gm.chapter+1):
		push_warning("远征数据无效，保留上次进度")
		return false
	saved.set_value("expedition","CH%02d" % (gm.chapter+1),data)
	if persist and saved.save(PATH) != OK:
		push_warning("远征进度保存失败")
		return false
	return persist or DisplayServer.get_name() == "headless"
