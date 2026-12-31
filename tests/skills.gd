extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)

func run() -> void:
	for job in ["Saber", "Archer", "Lancer", "Berserker"]:
		paused = false
		change_scene_to_file("res://scenes/main.tscn")
		await scene_changed
		var gm := current_scene.get_node("GameManager") as GameManager
		var player := current_scene.get_node("Player") as Player
		var sp := current_scene.get_node("EnemySpawner") as EnemySpawner
		var skills := current_scene.get_node("Abilities")
		var start := current_scene.get_node("StartScreen") as StartScreen
		start.select_servant(job)
		start.start_button.pressed.emit()
		gm.charge(100)
		skills.cast()
		check(gm.np == 100, "no target")
		sp.spawn_timer = 0
		sp._process(0)
		var enemy := sp.get_child(0) as Enemy
		enemy.position = player.position + Vector2(120, 0)
		enemy.hp = 500
		enemy.config.enemy_hp = 500
		gm.player_hp = 10
		player.deal_damage(enemy, 10)
		check(gm.player_hp == 10, "no base drain")
		player.equipment.growth.take({"key":"吸血", "gain": 5})
		player.deal_damage(enemy, 8)
		check(gm.player_hp == 10, "fraction retained")
		player.deal_damage(enemy, 12)
		check(gm.player_hp == 11, "accumulate drain")
		enemy.hp = 500
		skills.cast()
		skills._process(0.1)
		check(gm.player_hp == 11 + floori((500 - enemy.hp) * 0.05), "skill drain " + job)
		check(gm.np == 0 and enemy.hp < 500 and gm.skills_used == 1, job)
		player.equipment.growth.totals["吸血"] = 20
		gm.player_hp = gm.player_max_hp - 1
		player.deal_damage(enemy, 15)
		check(gm.player_hp == gm.player_max_hp and player.drain_remainder == 0, "heal capped")
		for roll in 30:
			for card in player.equipment.growth.deal():
				check(card.key != "吸血", "remove capped drain")
		if job == "Berserker":
			skills.use_support()
			check(gm.skills_used == 1 and enemy.stunned == 5, "berserker")
			for i in 11:
				gm.take_damage(200)
				check(gm.player_hp == 60, "revive")
			gm.take_damage(200)
			check(not gm.is_running, "last life")
		else:
			for i in 7:
				skills.support = i
				skills.cooldown = 0
				gm.player_hp = 20
				gm.np = 0
				skills.use_support()
				check(skills.cooldown > 0, "skill %d" % i)
				if i == 2:
					check(gm.player_hp > 20, "heal")
				if i == 3:
					player.take_damage(10)
					check(gm.player_hp == 20, "immunity")
				if i == 5:
					check(gm.np == 100, "charge")
			skills.active = 0
			if job == "Saber":
				for item in ["愚者之锁","蛮神心脏","万死的毒针","量子"]:
					player.equipment.equip(item)
				player._apply_servant_type()
				check(player.equipment.profiles[0].critical_power == 2.0, "critical item")
				gm.drop_qp(Vector2.ZERO, 10)
				check(gm.uncollected == 15, "gold item")
				sp.spawn_timer = 0
				sp._process(0)
				var slowed := sp.get_child(-1) as Enemy
				check(is_equal_approx(slowed.config.enemy_speed, 76.5 if slowed.enemy_type == "dragon" else 58.5), "slow")
				gm.take_damage(500)
				check(gm.player_hp == 1 and not player.equipment.items.has("愚者之锁"), "lethal guard")
			gm.win_game()
			check(current_scene.get_node("Records").unlocked.has("无伤过关") == (job != "Saber"), "achievement")
	print("Skill checks: ", failures, " failures")
	quit(failures)
