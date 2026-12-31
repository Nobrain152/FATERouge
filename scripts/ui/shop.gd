extends CanvasLayer

# 奥尔良补给。每个位置独立售罄，锁定可跨关保留，普通重开清空。
const SupplyIcon = preload("res://scripts/ui/supply_icon.gd")
const Preview = preload("res://scripts/ui/shop_preview.gd")
var overlay: CenterContainer
const Gear = preload("res://scripts/loadout.gd")
const GOLD := Color("#ffdc91")
const MINT := Color("#78e4d6")
const MUTED := Color("#a1b9cf")
const RANK_COLORS := [Color.WHITE, Color("#bcdbef"), MINT, Color("#ccaaff"), GOLD]
@onready var manager: GameManager = $"../GameManager"
@onready var player: Player = $"../Player"
var offers: Array[String] = ["", "", "", ""]
var tiers := [1,1,1,1]
var refreshes := 0
var opened := false
var body := VBoxContainer.new()
var special := ""
var special_sold := false
var selected := -1
var gear: Gear

func _ready() -> void:
	hide()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = Color("#071324")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_child(body)
	body.custom_minimum_size.x = 1740
	body.add_theme_constant_override("separation", 10)

func open() -> void:
	if manager.is_running or manager.player_hp <= 0 or manager.stage == 3 or not manager.pending_levels.is_empty():
		return
	_close_info()
	gear = player.equipment
	if not opened:
		opened = true
		if manager.stage == 2:
			special = Gear.STARTERS[player.servant_type]
		_roll()
	show()
	_render()

func weight(key: String) -> int:
	if key in Gear.ITEMS:
		var cost: int = Gear.ITEMS[key][0]
		var base := 10 if cost <= 22 else (7 if cost <= 40 else (4 if cost < 65 else 2))
		if cost > 40:
			base += roundi(base * gear.growth.amount("财运") / 20.0)
		for slot in gear.slots:
			if Gear.ITEMS[key][1].contains(Gear.family(slot.key)):
				return base * 2
		return base
	var family := Gear.family(key)
	var score := 2 if family == Gear.STARTERS[player.servant_type] else 1
	for slot in gear.slots:
		if slot.key == key:
			score += 3
		elif Gear.family(slot.key) == family:
			score += 1
	return score

func weapon_tier(roll: int) -> int:
	var fortune := gear.growth.amount("财运")
	if manager.stage == 1:
		return 2 if roll <= 12 + fortune else 1
	return 3 if roll <= 5 + floori(fortune * 0.5) else (2 if roll <= 35 + fortune else 1)

func _roll() -> void:
	var used := gear.locked.duplicate()
	for i in offers.size():
		if gear.locked[i] != "":
			offers[i] = gear.locked[i]
			tiers[i] = gear.locked_tiers[i]
			continue
		var pool := Gear.WEAPONS.keys() if i < 2 else Gear.ITEMS.keys()
		var bag: Array[String] = []
		for key: String in pool:
			if key in used or key == offers[i] or (i >= 2 and not gear.can_buy(key)):
				continue
			for n in weight(key):
				bag.append(key)
		offers[i] = bag.pick_random() if not bag.is_empty() else ""
		used.append(offers[i])
		var roll := randi_range(1,100)
		tiers[i] = weapon_tier(roll)
		if i >= 2 and offers[i] != "":
			var cost: int = Gear.ITEMS[offers[i]][0]
			tiers[i] = 1 if cost <= 22 else (2 if cost <= 40 else (3 if cost < 65 else 4))

func price(key: String, index := -1) -> int:
	if index >= 0 and gear.locked[index] == key:
		return gear.locked_prices[index]
	var cost: int = Gear.WEAPONS[key][0] if key in Gear.WEAPONS else Gear.ITEMS[key][0]
	var tier: int = tiers[index] if index >= 0 and key in Gear.WEAPONS else 1
	return _cost(cost, tier)

func _cost(base: int, tier: int, discount := 1.0) -> int:
	var chapter_rate := 1.0 + 0.10 * (manager.chapter - 1)
	return roundi(base * pow(1.85, tier-1) * chapter_rate * (1.15 if manager.stage == 2 else 1.0) * discount)

func special_price() -> int:
	return _cost(Gear.WEAPONS[special][0],3,0.90) if special != "" else 0

func _special_info() -> void:
	if special == "" or special_sold:
		return
	var box := _dialog("决战特供    /    %s Ⅲ    ·    九折" % special)
	_text(box, Preview.comparison(player,special,3,special_price(),manager.qp))
	_button(box,"仅此一件    ·    %d QP" % special_price(), buy_special, manager.qp < special_price() or not gear.can_buy(special,3))

func buy_special() -> void:
	if not visible or manager.stage != 2 or special == "" or special_sold:
		return
	var cost := special_price()
	if manager.qp < cost or not gear.equip(special,3):
		return
	manager.qp -= cost
	special_sold = true
	_changed()

func toggle_lock(i: int) -> void:
	if not visible or offers[i] == "":
		return
	gear.locked_prices[i] = price(offers[i], i)
	gear.locked_tiers[i] = tiers[i]
	gear.locked[i] = offers[i] if gear.locked[i] == "" else ""
	_render()

func buy(i: int) -> void:
	if not visible or offers[i] == "":
		return
	var key := offers[i]
	if manager.qp < price(key, i) or not gear.equip(key, tiers[i] if key in Gear.WEAPONS else 1):
		return
	manager.qp -= price(key, i)
	offers[i] = ""
	gear.locked[i] = ""
	_changed()

func refresh_cost() -> int:
	return 8 + 4 * refreshes

func refresh() -> void:
	if not visible or manager.qp < refresh_cost() or not gear.locked.has(""):
		return
	manager.qp -= refresh_cost()
	refreshes += 1
	_roll()
	_render()

func _changed() -> void:
	_close_info()
	selected = -1
	player._apply_servant_type()
	manager.player_max_hp = player.config.player_max_hp
	manager.player_hp = mini(manager.player_hp, manager.player_max_hp)
	_render()

func combine(i: int) -> void:
	if visible and gear.merge(i):
		_changed()

func recycle(i: int) -> void:
	if not visible or i < 0 or i >= gear.slots.size():
		return
	manager.qp += gear.refund(i)
	gear.slots.remove_at(i)
	_changed()

func try_again() -> void:
	manager.advance()

func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)
	return row

func _label(parent: Control, caption: String, size := 23, tint := Color.WHITE) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", size)
	label.modulate = tint
	parent.add_child(label)
	return label

func _button(parent: Control, caption: String, action: Callable, inactive := false) -> Button:
	var button := Button.new()
	button.text = caption
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 22)
	button.custom_minimum_size.y = 46
	for state in ["normal","hover","pressed","disabled"]:
		var skin := StyleBoxFlat.new()
		skin.bg_color = {"normal":Color("#1c3a54"),"hover":Color("#275c70"),"pressed":Color("#12685f"),"disabled":Color("#14273a")}[state]
		skin.set_corner_radius_all(6)
		skin.content_margin_left = 14
		skin.content_margin_right = 14
		button.add_theme_stylebox_override(state,skin)
	button.disabled = inactive
	if action.is_valid():
		button.pressed.connect(action)
	parent.add_child(button)
	return button

func _panel(parent: Control, tint: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#112942")
	style.border_color = tint
	style.border_width_top = 4
	style.set_corner_radius_all(8)
	style.set_content_margin_all(15)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	panel.add_child(col)
	return col

func _offer(row: Control, i: int) -> void:
	var key := offers[i]
	var tint: Color = RANK_COLORS[tiers[i]]
	var card := _panel(row, tint)
	card.custom_minimum_size = Vector2(340, 253)
	_label(card, "%02d    /    %s" % [i + 1, ("武器" if i < 2 else "被动道具") + "   ·   " + ["","普通","稀有","史诗","传说"][tiers[i]]], 20, tint)
	if key == "":
		_label(card, "已购入", 32, MUTED)
		_label(card, "刷新后补货", 22, MUTED)
		return
	card.add_child(SupplyIcon.new(key))
	var weapon := key in Gear.WEAPONS
	var full := weapon and gear.slots.size() == Gear.CAPACITY
	_label(card, key + ("  " + Gear.RANK[tiers[i]] if weapon else ""), 34)
	var note := _label(card, Gear.TITLES[key] if weapon else Gear.ITEMS[key][1], 19, MUTED)
	if weapon:
		note.text = Gear.Sets.NAMES[Gear.family(key)] + " · " + note.text
	note.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	note.custom_minimum_size.y = 54
	if weapon:
		var result := Preview.simulate(player,key,tiers[i])
		if result.is_empty():
			_label(card,"需空槽或同名同阶武器",19,MUTED)
		else:
			var index := gear.matching(key,tiers[i]) if full else gear.slots.size()
			var p: Gear.Profile = result.gear.profiles[index]
			var sets: Gear.Sets = result.gear.sets
			var status := sets.progress(p.family)
			if full:
				status = "满槽合成 · 件数不变"
			elif sets.threshold(p.family) > gear.sets.threshold(p.family):
				status = "激活%s %d 件档" % [Gear.Sets.NAMES[p.family],sets.threshold(p.family)]
			elif sets.mixed and not gear.sets.mixed:
				status = "激活混搭 · 全武器伤害 +%d%%" % Gear.Sets.MIXED_DAMAGE
			_label(card,status,20,MINT)
			_label(card, "购后  %.1f 伤害  /  %.2fs  /  %d 射程" % [p.attack, p.cooldown, p.reach_px], 19, tint)
	else:
		_label(card, "持有  %d / %d" % [gear.items.get(key, 0), Gear.ITEMS[key][2]], 20, tint)
	var available := gear.can_buy(key, tiers[i])
	var title := "购入合成" if full else "购买"
	if not available:
		title = "槽位已满" if weapon else "已达上限"
	_button(card, "%s   ·   %d QP" % [title, price(key, i)], buy.bind(i), not available or manager.qp < price(key, i))
	var controls := _row(card)
	_button(controls, "购入对比", _inspect.bind(i))
	var lock := _button(controls, "解锁" if gear.locked[i] != "" else "锁定", toggle_lock.bind(i))
	if gear.locked[i] != "":
		lock.text = "已锁 · 解锁"
		lock.modulate = GOLD
	card.get_parent().tooltip_text = note.text + "\n点击购入对比查看全套装备变化"

func _select(i: int) -> void:
	selected = -1 if selected == i else i
	_render()

func _render() -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var header := _row(body)
	_label(header, "奥尔良   /   战地补给", 40, GOLD).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(header, "%s      %d QP" % [player.servant_type, manager.qp], 32, MINT)
	_button(header, "武器套装", _sets_info)
	_button(header, "灵基属性", _attributes)
	_button(header, "下一关情报", _intel)
	var row := _row(body)
	for i in offers.size():
		_offer(row, i)
	var tools := _row(body)
	_label(tools, "锁定保价保阶   ·   满槽时同名同阶自动合成   ·   最高Ⅳ阶", 22, MUTED).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var offer_text := "特供 · 通过第二关解锁" if special == "" else ("特供已售罄" if special_sold else "决战特供   %sⅢ   ·   九折" % special)
	_button(tools,offer_text,_special_info,special == "" or special_sold).modulate = GOLD
	var reroll := _button(tools, "刷新    %d QP" % refresh_cost(), refresh, manager.qp < refresh_cost() or not gear.locked.has(""))
	reroll.size_flags_horizontal = Control.SIZE_SHRINK_END
	reroll.custom_minimum_size.x = 290
	_label(body, "武器阵列    %d / 6       ·       %s" % [gear.slots.size(), gear.synergies()], 24, GOLD)
	var rack := _row(body)
	for i in Gear.CAPACITY:
		if i >= gear.slots.size():
			_button(rack, "%02d    空槽" % (i + 1), Callable(), true)
			continue
		var p := gear.profiles[i]
		var slot := _button(rack, "%s  %s%s\n%.1f  /  %.2fs\n上关 %d" % [p.weapon, Gear.RANK[p.tier], "   ◆" if selected == i else "", p.attack, p.cooldown, gear.slots[i].get("last_damage",0)], _select.bind(i))
		slot.add_theme_font_size_override("font_size", 19)
		slot.modulate = RANK_COLORS[p.tier]
		slot.tooltip_text = Gear.TITLES[p.weapon] + "\n" + Preview.line(p)
	var actions := _row(body)
	actions.custom_minimum_size.y = 60
	if selected >= 0:
		var match_at := gear.partner(selected)
		var family := gear.profiles[selected].family
		var warning := gear.sets.removal_warning(family)
		if not warning.is_empty():
			_label(actions,"移除后 " + warning,20,Color("#ffb198"))
		_label(actions, "第 %d 槽    %s" % [selected + 1, gear.slots[selected].key], 24, MINT)
		_button(actions, "武器详情", _weapon_info.bind(selected))
		_button(actions, "与第 %d 槽合成" % (match_at + 1) if match_at >= 0 else "无可合成对象", combine.bind(selected), match_at < 0)
		_button(actions, "回收   +%d QP" % gear.refund(selected), recycle.bind(selected))
	else:
		_label(actions, "筋力（基础攻击）%d     耐久（生命）%d     敏捷（移速）%d     减伤 %d%%     最远射程 %d     吸血 %d%%" % [player.base_config.player_attack_damage, player.config.player_max_hp, player.config.player_speed, roundi(gear.reduction * 100), player.config.player_attack_range, gear.growth.amount("吸血")], 23, MINT)
	_inventory(body)
	var footer := _row(body)
	_button(footer, "返回结算", hide)
	_button(footer, "进入第 %d 关   ·   %s" % [manager.stage + 1, manager.stage_titles[manager.stage]], manager.advance)
	$"../GameOverScreen".update_summary()
	$"../HUD"._on_level_up(manager.player_level)

func _close_info() -> void:
	if is_instance_valid(overlay):
		overlay.hide()
		overlay.queue_free()
		overlay = null
	body.show()

func _input(event: InputEvent) -> void:
	if visible and is_instance_valid(overlay) and event.is_action_pressed("pause"):
		_close_info()
		get_viewport().set_input_as_handled()

func _dialog(title: String) -> VBoxContainer:
	_close_info()
	body.hide()
	overlay = CenterContainer.new()
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := _panel(overlay, MINT)
	box.custom_minimum_size.x = 1380
	var head := _row(box)
	_label(head, title, 32, GOLD).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close := _button(head, "返回补给    Esc", _close_info)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.grab_focus()
	return box

func _text(box: Control, content: String) -> void:
	var note := RichTextLabel.new()
	note.custom_minimum_size = Vector2(1340,620)
	note.add_theme_font_size_override("normal_font_size",24)
	note.add_theme_constant_override("line_separation",8)
	note.text = content
	box.add_child(note)

func _inspect(i: int) -> void:
	var key := offers[i]
	if key.is_empty():
		return
	var box := _dialog("购入对比    /    " + key + (Gear.RANK[tiers[i]] if key in Gear.WEAPONS else ""))
	_text(box, Preview.comparison(player,key,tiers[i],price(key,i),manager.qp))
	var unavailable := manager.qp < price(key,i) or not gear.can_buy(key,tiers[i])
	_button(box, "购入   ·   %d QP" % price(key,i), buy.bind(i), unavailable)

func _sets_info() -> void:
	var box := _dialog("武器套装    /    同系武器按占用槽位计数")
	_label(box,"同系不同名也计入。只取最高档，不同系可同时生效。手动合成减少一件，满槽购入合成不变。",22,MINT)
	for key: String in Gear.Sets.NAMES:
		var names := PackedStringArray()
		for weapon: String in Gear.WEAPONS:
			if Gear.family(weapon) == key:
				names.append(weapon)
		var active := gear.sets.threshold(key)
		_label(box,gear.sets.progress(key) + "     /     " + "、".join(names),23,GOLD)
		var row := _row(box)
		for n: int in [2,4,6]:
			var current := active == n
			var label := _label(row,("◆ " if current else "◇ ") + "%d 件    %s" % [n,Gear.Sets.effect(key,n)],19,MINT if current else MUTED)
			label.custom_minimum_size.x = 452
	_label(box,"双剑的 2 件效果惠及全槽，进阶差额仅加成剑系。弓系、长柄和重型只强化本系。",21)
	_label(box,"短刃按最高档替代单匕首效果，闪避后强化下一次普攻。",21)
	_label(box,("◆ 已激活" if gear.sets.mixed else "◇ 未激活") + "    混搭    弓系与近战同时装备时，全武器伤害 +%d%%" % Gear.Sets.MIXED_DAMAGE,22,MINT if gear.sets.mixed else MUTED)

func _attributes() -> void:
	var menu := $"../PauseMenu" as PauseMenu
	menu.refresh_stats()
	var box := _dialog("灵基状态    /    %s    ·    Lv.%d" % [player.servant_type, manager.player_level])
	box.add_child(menu.stats.duplicate())
	_label(box, gear.synergies(), 23, MINT)
	_text(box, menu.details.text)
	box.get_child(-1).custom_minimum_size.y = 380

func _intel() -> void:
	var box := _dialog("下一关    /    " + manager.stage_titles[manager.stage])
	if manager.stage == 1:
		_text(box, "龙之巢穴    ·    45 秒    ·    4 波    ·    55～75 名敌人\n\n飞龙 30～40 只，其中约一成为强化飞龙。士兵 20～25 名，邪龙眷属 5～10 只。\n\n弓手    三向齐射，同一轮最多命中一次。\n突击兵    横移躲开红色冲锋路线。\n俯冲飞龙    远离橙色落点。\n重甲盾兵    退出蓝圈，避免被击退和眩晕。\n强化飞龙    绕至侧面避开吐息。\n眷属    紫色光环提高周围小怪移速，击杀后解除。\n\n清场或存活到计时结束，均可进入首领战前补给。")
	else:
		var hp := manager.config.boss_hp
		_text(box, "邪龙的终结    ·    三阶段共用 %d 秒    ·    援兵 %d 只\n\nⅠ    黑贞    %d HP    ·    横移避开直线突刺\nⅡ    满破黑贞    %d HP    ·    退出焰环\nⅢ    术阶元帅    %d HP    ·    离开定点轰击区域\n\n生存通关    坚持到倒计时结束。\n讨伐通关    击破全部三阶段，额外获得 %d QP 与章节信物。\n\n击破最后阶段即可结算，无须清空援兵。" % [int(manager.config.boss_time),$"../EnemySpawner".boss_reserves.size(),hp.x,hp.y,hp.z,manager.config.boss_reward])

func _inventory(parent: Control) -> void:
	var row := _row(parent)
	_label(row, "被动道具   %d" % gear.items.size(), 22, GOLD)
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0,82)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(scroll)
	var icons := _row(scroll)
	if gear.items.is_empty():
		_label(icons,"尚未装备",20,MUTED)
	for key: String in gear.items:
		var icon := SupplyIcon.new(key)
		icon.in_world = true
		icon.custom_minimum_size = Vector2.ZERO
		icon.size = Vector2(86,86)
		icon.scale = Vector2.ONE * 0.63
		var button := _button(icons, "          %s ×%d" % [key,gear.items[key]], _item_info.bind(key))
		button.custom_minimum_size = Vector2(190,60)
		button.add_theme_font_size_override("font_size",18)
		icon.position = Vector2(4,4)
		button.add_child(icon)
		button.tooltip_text = Gear.ITEMS[key][1]

func _item_info(key: String) -> void:
	var box := _dialog("被动道具    /    " + key)
	_label(box,"持有 %d / %d    ·    %s" % [gear.items[key],Gear.ITEMS[key][2],Gear.ITEMS[key][1]],24,MINT)

func _weapon_info(i: int) -> void:
	var p := gear.profiles[i]
	var box := _dialog("武器档案    /    " + p.source)
	var lines := PackedStringArray()
	lines.append(Gear.TITLES[p.weapon])
	lines.append(Preview.line(p))
	lines.append("上关有效伤害 %d    ·    回收 %d QP" % [gear.slots[i].get("last_damage",0),gear.refund(i)])
	lines.append("\n当前    " + gear.synergies())
	var remaining := gear.slots.duplicate(true)
	remaining.remove_at(i)
	var after := Gear.Sets.new(remaining.map(func(slot: Dictionary) -> String: return Gear.family(slot.key)))
	lines.append("回收后    " + gear.sets.changes(after))
	if gear.partner(i) >= 0:
		var next := Gear.new()
		next.slots = gear.slots.duplicate(true)
		next.items = gear.items.duplicate(true)
		next.growth = gear.growth
		var other := gear.partner(i)
		next.merge(i)
		next.apply(player.servant_type,player.base_config.duplicate() as GameConfig)
		var merged := next.profiles[i-1 if other < i else i]
		lines.append("合成后    " + gear.sets.changes(next.sets))
		lines.append("\n%s%s     %s" % [p.weapon,Gear.RANK[merged.tier],Preview.line(merged)])
		lines.append("全套单体普攻估算    %.1f → %.1f / 秒" % [gear.attack_rate(),next.attack_rate()])
	else:
		lines.append("已达最高阶" if p.tier == 4 else "需要另一把同名同阶武器才能合成")
	_text(box,"\n\n".join(lines))
