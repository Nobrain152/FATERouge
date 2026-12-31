extends SceneTree

var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	seed(52)
	var forged := preload("res://scripts/loadout.gd").new()
	for i in 8:
		forged.equip("长剑")
		while forged.partner(forged.slots.size() - 1) >= 0:
			forged.merge(forged.slots.size() - 1)
	check(forged.slots.size() == 1 and forged.slots[0].tier == 4 and not forged.merge(0), "rank four")
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var gm := current_scene.get_node("GameManager") as GameManager
	var player := current_scene.get_node("Player") as Player
	var start := current_scene.get_node("StartScreen") as StartScreen
	var store := current_scene.get_node("Shop")
	var ranges := {"Saber": 110.0, "Archer": 198.0, "Lancer": 154.0, "Berserker": 99.0}
	var starter_ranges := {"Saber": 110.0, "Archer": 594.0, "Lancer": 300.3, "Berserker": 99.0}
	for job: String in ranges:
		start.select_servant(job)
		var gear := player.equipment
		check(is_equal_approx(player.base_config.player_attack_range, ranges[job]), "base range " + job)
		check(is_equal_approx(gear.profiles[0].reach_px, starter_ranges[job]), "starter range " + job)
		check(is_equal_approx(player.get_node("AttackArea/CollisionShape2D").shape.radius, starter_ranges[job]), "target area " + job)
		check(gear.slots.size() == 1 and gear.slots[0].key == gear.STARTERS[job], "starter " + job)
		for key: String in gear.WEAPONS:
			gear.slots.clear()
			gear.equip(key)
			player._apply_servant_type()
			var stats := gear.profiles[0].attack
			player._apply_servant_type()
			check(stats == gear.profiles[0].attack, "idempotent " + job + key)
		gear.slots.clear()
	start.select_servant("Archer")
	start.start_button.pressed.emit()
	check(gm.player_hp == 80, "Archer HP")
	gm.drop_qp(player.position + Vector2(300, 0), 10)
	gm.drop_qp(player.position, 7)
	await physics_frame
	await physics_frame
	check(gm.qp == 7 and gm.uncollected == 10, "nearby only")
	gm._process(30)
	check(gm.qp == 17 and gm.uncollected == 0, "sweep")
	current_scene.get_node("GameOverScreen/PanelContainer/VBoxContainer/OpenShop").pressed.emit()
	check(store.visible and store.offers.size() == 4, "shop open")
	var gear := player.equipment
	await process_frame
	await process_frame
	print("shop dimensions ", store.body.size)
	check(store.body.size.x <= 1920 and store.body.size.y <= 1080, "shop fits")
	store.tiers = [1,1,1,1]
	store.offers.assign(["短弓", "长剑", "魔石", "棋子"])
	store.buy(0)
	check(gm.qp == 17 and gear.slots.size() == 1, "insufficient funds")
	gm.qp = 81
	store.buy(0)
	store.buy(0)
	store.buy(2)
	check(gm.qp == 18 and gear.slots.size() == 2, "sold once")
	store.toggle_lock(1)
	store.refresh()
	check(gm.qp == 10 and store.offers[1] == "长剑", "lock")
	store.hide()
	store.open()
	check(store.refresh_cost() == 12, "refresh price")
	gm.qp = 500
	store.tiers = [1,1,1,1]
	store.offers.assign(["短弓", "长剑", "魔石", "棋子"])
	store.buy(2)
	store.buy(3)
	store.combine(0)
	check(gear.slots.size() == 1 and gear.slots[0].tier == 2, "merge")
	for i in 5:
		gear.equip("长枪")
	check(gear.equip("长枪") and gear.slots[1].tier == 2 and gear.slots.size() == 6, "full merge")
	check(not gear.equip("重锤"), "reject overflow")
	var prior := gm.qp
	store.recycle(1)
	check(gm.qp == prior + 45 and gear.slots.size() == 5, "refund")
	store.tiers[0] = 1
	store.offers[0] = "重锤"
	store.buy(0)
	store._select(1)
	await process_frame
	await process_frame
	check(store.body.size.y <= 1080, "actions fit")
	var balance := gm.qp
	store.try_again()
	await scene_changed
	player = current_scene.get_node("Player")
	gm = current_scene.get_node("GameManager")
	check(gm.qp == balance and gm.player_hp == 180 and player.servant_type == "Archer", "carry")
	check(player.equipment.profiles.size() == 6 and player.equipment.items["魔石"] == 2, "stack")
	var sp := current_scene.get_node("EnemySpawner") as EnemySpawner
	sp.spawn_timer = 0
	sp._process(0)
	# 近战立即命中，使用能承受六槽齐射的目标。
	sp.get_child(0).hp = 1000
	sp.get_child(0).config.enemy_hp = 1000
	sp.get_child(0).position = player.position + Vector2(80, 0)
	for i in 5:
		await physics_frame
	var fired := 0
	for p in player.equipment.profiles:
		if p.remaining > 0:
			fired += 1
	check(fired == 6, "six independent attacks")
	gm._process(45)
	store = current_scene.get_node("Shop")
	store.open()
	check(store.offers[1] == "长剑", "lock persisted")
	gm.restart()
	await scene_changed
	player = current_scene.get_node("Player")
	check(player.equipment.summary() == "短弓Ⅰ" and player.config.player_max_hp == 80, "fresh retry")
	print("Shop checks: ", failures, " failures")
	quit(failures)
