extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	current_scene.get_node("StartScreen").start_button.pressed.emit()
	var hero := current_scene.get_node("Player") as Player
	var gm := current_scene.get_node("GameManager") as GameManager
	var sp := current_scene.get_node("EnemySpawner") as EnemySpawner
	var gear := hero.equipment
	var growth := gear.growth
	var skills := current_scene.get_node("Abilities")
	check(growth.VALUES.size() == 20 and not growth.VALUES.has("元素伤害"), "pool")
	for k in growth.VALUES:
		check(growth.NOTES.has(k) and growth.VALUES[k].size() == 5, k)
	growth.totals = {"魔力": 4, "宝具": 25, "生命回复": 3, "NP获取率": 10, "闪避": 15, "拾取范围": 60, "击退": 20, "QP获取率": 10}
	gear.equip("短弓")
	hero._apply_servant_type()
	var sword := gear.profiles[0].attack
	var bow := gear.profiles[1].attack
	growth.totals["近战伤害"] = 20
	growth.totals["远程伤害"] = 30
	hero._apply_servant_type()
	check(is_equal_approx(gear.profiles[0].attack,sword*1.2) and is_equal_approx(gear.profiles[1].attack,bow*1.3), "split damage")
	check(is_equal_approx(skills.strength(), (sword+4)*1.25), "NP power")
	for i in 5:
		gm.battle_charge(2)
		gm.drop_qp(hero.position + Vector2(130,0), 4)
	check(gm.np == 11 and gm.uncollected == 22, "fractions")
	gm.player_hp = 90
	hero._physics_process(1)
	check(gm.player_hp == 93 and hero.dodge_rate() == 15, "regen and dodge")
	hero.set_physics_process(false)
	var orb := preload("res://scenes/experience_orb.tscn").instantiate() as ExperienceOrb
	orb.position = hero.position + Vector2(145,0)
	current_scene.add_child(orb)
	await physics_frame
	await physics_frame
	check(orb._attracting and gm.qp == 22, "pickup")
	sp.spawn_timer = 0
	sp._process(0)
	var enemy := sp.get_child(0) as Enemy
	enemy.hp = 500
	enemy.position = hero.position + Vector2.RIGHT * 100
	hero.deal_damage(enemy, 1, gear.profiles[0].source)
	check(is_equal_approx(enemy.pushed.length(),20), "knockback")
	gm.charge(100)
	skills.cast()
	check(enemy.hp == 499 - roundi((sword+4)*1.25*4.8), "cast")
	var shop := current_scene.get_node("Shop")
	shop.gear = gear
	var odds: int = shop.weight("星之砂")
	check(shop.weapon_tier(18)==1, "base shop")
	growth.totals["财运"] = 20
	check(shop.weapon_tier(18)==2 and shop.weight("星之砂") > odds, "fortune")
	gear.equip("匕首")
	hero._apply_servant_type()
	check(hero.dodge_rate()==25, "dagger")
	var pause := current_scene.get_node("PauseMenu")
	gm.pause_game()
	pause.show_pause()
	await process_frame
	await process_frame
	var size: Vector2 = pause.get_node("PanelContainer").size
	check(pause.stats.get_child_count()==20 and size.x<=1920 and size.y<=1080, "panel")
	print("Attribute checks: ", failures, " failures. Panel ",size)
	quit(failures)
