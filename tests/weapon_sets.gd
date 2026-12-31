extends SceneTree
const Gear = preload("res://scripts/loadout.gd")
const Preview = preload("res://scripts/ui/shop_preview.gd")
var failures := 0

func check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	current_scene.get_node("StartScreen").start_button.pressed.emit()
	var player := current_scene.get_node("Player") as Player
	var gear := player.equipment
	var gm := current_scene.get_node("GameManager") as GameManager
	var shop := current_scene.get_node("Shop")
	gm.win_game()
	shop.open()
	for key: String in Gear.Sets.NAMES:
		gear.slots.clear()
		for n in range(1,7):
			gear.equip(key)
			player._apply_servant_type()
			var p := gear.profiles[0]
			var step := n >> 1
			check(gear.sets.threshold(key) == step*2,key+" threshold")
			match key:
				"长剑":
					check(is_equal_approx(p.crit,[0.0,0.1,0.15,0.2][step]),"sword crit")
					check(is_equal_approx(p.cooldown,player.base_config.player_attack_cooldown / [1.0,1.3,1.45,1.6][step]),"sword speed")
				"短弓":
					check(is_equal_approx(p.crit,0.15+0.05*step) and p.reach_px == player.base_config.player_attack_range*1.5+30*step,"bows")
				"长枪":
					check(p.extent == 48+12*step and is_equal_approx(p.attack,player.base_config.player_attack_damage*1.2*(1+0.08*step)),"polearms")
				"重锤":
					check(p.extent == 85+10*step and is_equal_approx(p.critical_power,1.8+0.2*step),"heavy")
				"匕首":
					check(player.dodge_rate() == 10+step*5 and gear.sets.bonus(key)[1] == 50+step*30,"dagger")
		var trial := Preview.simulate(player,key,1)
		check(trial.gear.sets.threshold(key) == 6 and trial.gear.slots[0].tier == 2 and gear.slots[0].tier == 1,"full auto merge")
		shop.combine(0)
		check(gear.sets.threshold(key) == 4,"manual merge")
		shop.recycle(0)
		shop.recycle(0)
		check(gear.sets.threshold(key) == 2,"recycle")
	gear.slots.clear()
	for key in ["太刀","圣剑","长弓","复合弓","斧头","巨剑"]:
		gear.equip(key)
	player._apply_servant_type()
	check(gear.sets.mixed and gear.sets.threshold("重锤") == 2 and gear.profiles[4].extent == 72,"three pairs")
	check(is_equal_approx(gear.profiles[2].crit,0.30),"bow with global dual")
	shop._select(0)
	await process_frame
	await process_frame
	check(shop.body.size.x <= 1920 and shop.body.size.y <= 1080,"shop fit")
	shop._sets_info()
	await process_frame
	await process_frame
	var size: Vector2 = shop.overlay.get_child(0).size
	check(size.x <= 1920 and size.y <= 1080,"sets fit")
	shop._close_info()
	gear.slots.clear()
	for key in ["太刀","圣剑","长剑","长剑","长枪"]:
		gear.equip(key)
	player._apply_servant_type()
	check(is_equal_approx(gear.profiles[4].crit,0.1),"four swords do not boost other families above dual")
	check(Preview.comparison(player,"战枪",1,54,60).contains("激活长柄"),"preview")
	shop.combine(2)
	check(gear.sets.threshold("长剑") == 2,"manual downgrade")
	print("Weapon set failures: ",failures," panel ",size)
	quit(int(failures>0))
