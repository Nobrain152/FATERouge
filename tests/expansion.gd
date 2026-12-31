extends SceneTree
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	seed(521)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	current_scene.get_node("StartScreen").start_button.pressed.emit()
	var gm := current_scene.get_node("GameManager") as GameManager
	var p := current_scene.get_node("Player") as Player
	var sp := current_scene.get_node("EnemySpawner") as EnemySpawner
	var gear := p.equipment
	check(gear.WEAPONS.size() >= 12 and gear.ITEMS.size() >= 30, "catalog")
	p.set_physics_process(false)
	sp.set_process(false)
	sp._process(0.4)
	check(sp.warning and sp.get_child_count() == 0, "advance warning")
	var mark := sp.spawn_at
	sp._process(0.31)
	var dummy := sp.get_child(0) as Enemy
	check(dummy.position == mark, "spawn at warning")
	dummy.set_physics_process(false)
	dummy.position = p.position + Vector2(45,0)
	dummy.hp = 10000
	for key: String in gear.WEAPONS:
		gear.slots.clear()
		gear.equip(key)
		p._apply_servant_type()
		var profile := gear.profiles[0]
		var before := dummy.hp
		p._perform_attack(dummy, profile)
		for i in 10:
			await physics_frame
		check(before > dummy.hp and gm.output.get(profile.source,0) == before - dummy.hp, "output " + key)
	gear.select_starter("Saber")
	gear.equip("魔术髓液")
	gear.equip("重装胸甲")
	p._apply_servant_type()
	check(p.config.player_max_hp == 90 and p.config.player_attack_cooldown < 0.8 and p.config.player_speed == 190, "tradeoffs")
	while not sp.pending.is_empty():
		sp.spawn_timer = 0
		sp._process(0)
	var archer: Enemy
	var charger: Enemy
	for e: Enemy in sp.get_children():
		if e.role == "archer":
			archer = e
		if e.role == "charger":
			charger = e
	check(sp.wave == 3 and archer.enemy_type == "soldier" and charger.enemy_type == "soldier", "specials")
	for e in [archer, charger]:
		e.position = p.position + Vector2(180,0)
		e.reload_time = 0
		e._physics_process(0.01)
		check(e.prepare > 0, "enemy tell")
		e._physics_process(1)
	check(charger.rush > 0 and current_scene.get_child(-1).get_script() == preload("res://scripts/enemy_shot.gd"), "shot and rush")
	gm.config.exp_drop_chance = 1
	dummy.hp = 3
	p.deal_damage(dummy, 999, "test")
	check(gm.output.test == 3 and gm.loose_exp == 10, "overkill")
	gm.win_game()
	check(gm.loose_exp == 0 and gm.player_exp == 10, "sweep")
	var screen := current_scene.get_node("GameOverScreen")
	screen.get_node("PanelContainer/VBoxContainer/Report").pressed.emit()
	check(screen.has_node("DamageReport"), "report")
	var shop := current_scene.get_node("Shop")
	shop.open()
	check(shop.weight("长剑") > shop.weight("太刀") and shop.weight("太刀") > shop.weight("短弓"), "weights")
	shop.offers[0] = "战枪"
	shop.tiers[0] = 2
	gm.qp = 500
	shop.buy(0)
	check(gear.slots.back().tier == 2 and gm.qp == 400, "tier price")
	print("Expansion checks: ", failures, " failures")
	quit(failures)
