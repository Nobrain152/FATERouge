extends SceneTree

const Story = preload("res://scripts/campaign.gd")
const State = preload("res://scripts/expedition_state.gd")
var failures := 0

func check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var story := Story.new()
	check(not story.finish(3,true) and not story.playable(0),"locked")
	for id in range(1,8):
		check(story.finish(id,false) and story.first_clear,"advance")
		check(Story.BOOK[id].seconds == [30,45,90],"time")
	check(story.normal_end and not story.unlocked(8) and story.tokens.is_empty(),"survival")
	for id in range(7,0,-1):
		check(story.finish(id,true) and story.first_kill and not story.first_clear,"replay")
		check(story.finish(id,true) and not story.first_kill,"unique")
	check(story.unlocked(8) and not story.playable(8) and not story.finish(8,false) and not story.hidden_end,"gate")
	check(story.finish(8,true) and story.last_ending == "HIDDEN_END","temple")
	var file := ConfigFile.new()
	story.store_progress(file)
	var restored := Story.new()
	restored.restore(file)
	check(restored.hidden_end and restored.tokens.size() == 7,"endings")
	file.clear()
	file.set_value("story","items",[1,1,8])
	restored.restore(file)
	check(restored.tokens.size() == 1 and restored.unlocked(2) and not restored.hidden_end,"migration")
	change_scene_to_file(Story.BOOK[1].scene)
	await scene_changed
	var gm := current_scene.get_node("GameManager") as GameManager
	var records := current_scene.get_node("Records")
	var map := current_scene.get_node("ChapterMap")
	map.open()
	map.select(8)
	check(map.enter.disabled and not gm.enter_chapter(8),"locked map")
	map.hide()
	current_scene.get_node("StartScreen").select_servant("Lancer")
	current_scene.get_node("StartScreen").start_button.pressed.emit()
	var player := current_scene.get_node("Player") as Player
	player.equipment.items["铁杭"] = 2
	player.equipment.locked[1] = "长弓"
	player.equipment.locked_tiers[1] = 3
	player.equipment.locked_prices[1] = 187
	current_scene.get_node("Abilities").support = 1
	current_scene.get_node("Abilities").cooldown = 23
	gm.player_hp = 5
	gm.np = 67
	gm.qp = 77
	gm.stage = 3
	gm.add_exp(56)
	gm.cleared = true
	gm.win_game()
	check(records.checkpoint_for(2).is_empty(),"wait for upgrades")
	current_scene.get_node("LevelChoice").choose(0)
	map.open()
	check(map.selected == 2 and map.enter.disabled and map.info.text.contains("1577") and not gm.enter_chapter(2,true),"unreleased")
	file.clear()
	check(file.parse(records.saved.encode_to_text()) == OK,"serialize")
	var data: Dictionary = file.get_value("expedition","CH02",{})
	check(State.valid(data,2) and not State.valid(data,3) and not State.valid({},2),"snapshot")
	if data.is_empty():
		quit(1)
		return
	# Only CH01 ships. Exercise a new chapter start using its real scene.
	data.chapter = 1
	records.saved.set_value("expedition","CH01",data)
	check(gm.enter_chapter(1,true),"resume via controller")
	await scene_changed
	gm = current_scene.get_node("GameManager")
	player = current_scene.get_node("Player")
	var gear := player.equipment
	check(gm.is_running and gm.stage == 1 and gm.time_remaining == 30,"clock")
	check(gm.np == 0 and gm.player_hp == gm.player_max_hp and current_scene.get_node("Abilities").cooldown == 0,"reset")
	check(gm.player_level == 2 and gm.player_exp == 6 and gm.exp_to_next_level == 75 and gm.qp == 1577,"growth")
	check(player.servant_type == "Lancer" and current_scene.get_node("Abilities").support == 1 and gear.slots.size() == 1 and gear.slots[0].key == "长枪","job")
	check(gear.items.get("铁杭") == 2 and gear.growth.history.size() == 1 and gear.growth.totals == data.totals,"gear")
	check(gear.locked[1] == "长弓" and gear.locked_tiers[1] == 3 and gear.locked_prices[1] == 187,"lock")
	gm.debug_changed = true
	gm.stage = 3
	gm.win_game()
	check(current_scene.get_node("Records").checkpoint_for(2).is_empty(),"debug")
	print("Campaign failures: ",failures)
	quit(int(failures > 0))
