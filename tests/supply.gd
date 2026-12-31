extends SceneTree
const Preview = preload("res://scripts/ui/shop_preview.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	seed(789)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	current_scene.get_node("StartScreen").start_button.pressed.emit()
	var gm := current_scene.get_node("GameManager") as GameManager
	var p := current_scene.get_node("Player") as Player
	var choice := current_scene.get_node("LevelChoice")
	var shop := current_scene.get_node("Shop")
	var gear := p.equipment
	gm.output[gear.profiles[0].source] = 214
	gm.player_level = 4
	gm.add_exp(125)
	gm.qp = 8
	gm.win_game()
	var old: Array = choice.cards.map(func(c: Dictionary) -> String: return c.key)
	var gen: int = choice.generation
	choice.reroll.pressed.emit()
	check(gm.qp == 0 and gm.pending_levels == [5,6] and choice.title.text.contains("高概率轮"),"boosted refresh")
	for c in choice.cards:
		check(c.key not in old, "new choices")
	choice.refresh_choices()
	choice.choose(1,gen)
	check(choice.generation == gen+1 and gm.pending_levels.size() == 2,"no funds and stale card")
	choice.choose(0)
	check(choice.refresh_cost() == 12, "shared cost")
	choice.choose(1)
	shop.open()
	check(gear.slots[0].last_damage == 214 and shop.special.is_empty() and shop.refresh_cost() == 8,"records and independent costs")
	gm.qp = 1000
	shop.offers.assign(["长剑","短弓","魔术髓液","棋子"])
	shop.tiers = [1,1,2,2]
	for i in [0,1,2]:
		var before := gear.slots.duplicate(true)
		var items := gear.items.duplicate()
		var result := Preview.simulate(p,shop.offers[i],shop.tiers[i])
		shop._inspect(i)
		check(shop.overlay.visible and gear.slots == before and items == gear.items,"no mutations")
		shop.buy(i)
		check(is_equal_approx(result.gear.attack_rate(),gear.attack_rate()) and result.config.player_max_hp == p.config.player_max_hp,"preview matches")
	check(gear.synergies().contains("双剑已激活") and gear.synergies().contains("混搭已激活"),"synergy")
	shop._weapon_info(1)
	shop._close_info()
	shop.combine(1)
	check(gear.slots[0].last_damage == 214, "merge history")
	shop._attributes()
	await process_frame
	await process_frame
	check(shop.overlay.get_child(0).size.y < 1080 and shop.overlay.get_child(0).size.x < 1920, "sheet fits")
	shop._close_info()
	shop._intel()
	shop._close_info()
	shop._item_info("魔术髓液")
	shop._close_info()
	shop.toggle_lock(3)
	var locked: int = shop.price("棋子",3)
	gm.chapter = 2
	check(shop.price("棋子",3) == locked and shop.price("棋子") == 44,"chapter pricing")
	gm.chapter = 1
	gm.advance()
	await scene_changed
	gm = current_scene.get_node("GameManager")
	gm.win_game()
	shop = current_scene.get_node("Shop")
	shop.open()
	shop._intel()
	shop._close_info()
	shop._special_info()
	var cost: int = shop.special_price()
	var budget := gm.qp
	shop.buy_special()
	shop.buy_special()
	check(cost > 0 and gm.qp == budget-cost and shop.special_sold, "one special")
	shop.refresh()
	shop.hide()
	shop.open()
	check(shop.special_sold, "no restock")
	await process_frame
	await process_frame
	check(shop.body.size.y <= 1080 and shop.body.size.x <= 1920, "fit")
	print("Supply failures: ",failures,"   ",shop.body.size)
	quit(failures)
