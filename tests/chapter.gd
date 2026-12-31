extends SceneTree

var failures := 0

func check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	seed(99)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var gm := current_scene.get_node("GameManager") as GameManager
	var player := current_scene.get_node("Player") as Player
	var choice := current_scene.get_node("LevelChoice")
	var growth := player.equipment.growth
	for key in growth.VALUES:
		for i in range(1, 5):
			check(growth.VALUES[key][i] > growth.VALUES[key][i-1], "increasing " + key)
	for i in 500:
		var cards := growth.deal()
		check(cards.size() == 3 and cards[0].key != cards[1].key and cards[1].key != cards[2].key and cards[0].key != cards[2].key, "unique cards")
	current_scene.get_node("StartScreen").start_button.pressed.emit()
	check(gm.stage == 1 and gm.time_remaining == 30, "stage 1")
	for level in [4, 5, 6, 10, 15]:
		var counts := [0, 0, 0, 0, 0]
		for roll in range(1, 101):
			counts[growth.roll_tier(level, roll)] += 1
		check(counts == ([5,25,40,23,7] if level % 5 == 0 else [48,30,15,6,1]), "tier weights")
	player.add_exp(125)
	for i in 3:
		player.add_exp(gm.exp_to_next_level)
	await process_frame
	await process_frame
	check(not paused and not choice.visible and gm.pending_levels.size() == 5 and gm.time_remaining < 30, "no interruption")
	check(growth.history.is_empty(), "no early upgrade")
	gm.qp = 88
	gm._process(30)
	var results := current_scene.get_node("GameOverScreen")
	check(paused and choice.visible and not results.visible, "before results")
	current_scene.get_node("Shop").open()
	check(not current_scene.get_node("Shop").visible, "no early shopping")
	for index in 5:
		check(choice.cards[0].level == index + 2, "in order")
		check(choice.title.text.contains("高概率轮") == (index == 3), "boosted only at 5")
		var k: String = choice.cards[0].key
		var goal: int = growth.amount(k) + choice.cards[0].gain
		var press := InputEventKey.new()
		press.keycode = KEY_1
		press.pressed = true
		root.push_input(press)
		press.pressed = false
		root.push_input(press)
		check(growth.amount(k) == goal, "apply once")
	check(paused and gm.player_level == 6 and not gm.is_running and results.visible and not choice.visible, "results")
	current_scene.get_node("GameOverScreen/PanelContainer/VBoxContainer/Advance").pressed.emit()
	await scene_changed
	gm = current_scene.get_node("GameManager")
	var sp := current_scene.get_node("EnemySpawner") as EnemySpawner
	check(gm.stage == 2 and gm.time_remaining == 45 and gm.qp == 88, "stage 2 carry")
	check(gm.player_level == 6 and current_scene.get_node("Player").equipment.growth.history.size() == 5, "growth carry")
	check(gm.total >= 55 and gm.total <= 75 and sp.pending.count("strong") >= 3 and sp.pending.count("dark") >= 5, "stage 2 enemies")
	var reserves := roundi(gm.total * 0.25)
	gm._process(44.9)
	check(gm.is_running, "45s timer")
	gm._process(0.2)
	var store := current_scene.get_node("Shop")
	store.open()
	store.try_again()
	await scene_changed
	gm = current_scene.get_node("GameManager")
	sp = current_scene.get_node("EnemySpawner")
	var boss := sp.get_node("OrleansBoss")
	var records := current_scene.get_node("Records")
	check(gm.stage == 3 and boss.hp == 800 and gm.time_remaining == 90, "boss")
	check(sp.pending.size() == reserves and gm.total == reserves + 1, "quarter of stage two")
	for second in 90:
		sp._process(1)
		check(sp.get_child_count() - 1 == roundi((second + 1) * reserves / 90.0), "evenly spaced %d" % second)
	check(sp.pending.is_empty() and gm.is_running, "reserves complete")
	gm._process(20)
	boss.take_damage(900)
	check(boss.phase == 2 and boss.hp == 1200 and gm.time_remaining == 70, "phase 2")
	boss.take_damage(1200)
	check(boss.phase == 3 and boss.hp == 1600 and gm.time_remaining == 70 and gm.kills == 0 and gm.qp == 88, "phase 3")
	gm._process(70)
	boss.take_damage(1600)
	await process_frame
	await process_frame
	check(not gm.is_running and paused and gm.cleared and gm.qp == 1588 and gm.kills == 1, "kill priority")
	check(records.wins == 1 and records.chapter_two_unlocked and records.new_item and not records.collect_chapter(1), "unique reward")
	check(not current_scene.get_node("GameOverScreen/PanelContainer/VBoxContainer/Advance").visible, "final screen")
	var snapshot: String = records.saved.encode_to_text()
	for scenario in [1, 2, 3, 4, 5]:
		paused = false
		reload_current_scene()
		await scene_changed
		set_meta("next_stage", [3, 1, 0, 50])
		current_scene.get_node("StartScreen").start_button.pressed.emit()
		gm = current_scene.get_node("GameManager")
		records = current_scene.get_node("Records")
		boss = current_scene.get_node("EnemySpawner/OrleansBoss")
		for i in mini(2, scenario - 1):
			boss.take_damage(boss.hp)
		boss.take_damage(boss.hp - 1)
		if scenario == 4:
			gm.take_damage(9999)
			check(not gm.is_running and not records.chapter_two_unlocked and records.chapter_items.is_empty(), "defeat")
		elif scenario == 5:
			check(records.saved.parse(snapshot) == OK, "read progress")
			records.read_progress()
			check(records.chapter_two_unlocked and records.chapter_items.has(1), "restored chapter")
			boss.take_damage(1)
			check(gm.qp == 1500 and not records.new_item and records.chapter_items.size() == 1, "repeat reward")
			for id in range(2, 9):
				records.collect_chapter(id)
			check(records.chapter_items.size() == 7 and records.summary().contains("神殿已解锁") and not records.campaign.hidden_end, "seven tokens unlock entry only")
		else:
			gm._process(90)
			await process_frame
			await process_frame
			boss.take_damage(1)
			check(not gm.is_running and not gm.cleared and gm.qp == 0 and records.chapter_two_unlocked, "survival %d" % scenario)
			check(records.chapter_items.is_empty() and not records.unlocked.has("首次讨伐奥尔良首领") and boss.hp == 1, "no reward")
	gm.restart()
	await scene_changed
	gm = current_scene.get_node("GameManager")
	check(gm.stage == 1 and gm.qp == 0 and gm.player_level == 1 and current_scene.get_node("Player").equipment.growth.history.is_empty(), "reset")
	var cfg := GameConfig.new()
	var strength := preload("res://scripts/growth.gd").new()
	strength.take({"key": "筋力", "gain": 5})
	strength.apply_base(cfg)
	check(cfg.player_attack_damage == 15, "strength increases attack")
	print("Chapter checks: ", failures, " failures")
	quit(failures)
