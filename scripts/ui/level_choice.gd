extends CanvasLayer

@onready var gm: GameManager = $"../GameManager"
@onready var player: Player = $"../Player"
var cards: Array[Dictionary] = []
var total := 0
var row := HBoxContainer.new()
var title := Label.new()
var rerolls := 0
var reroll := Button.new()
var generation := 0

func _ready() -> void:
	layer = 70
	hide()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = Color("#071425ed")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	center.add_child(box)
	box.add_theme_constant_override("separation", 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 41)
	box.add_child(title)
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	box.add_child(reroll)
	reroll.custom_minimum_size = Vector2(520,56)
	reroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reroll.focus_mode = Control.FOCUS_NONE
	reroll.pressed.connect(refresh_choices)
	var tip := Label.new()
	tip.text = "按 1 / 2 / 3 或点击选择    ·    属性随本次远征保留    ·    回合已结束"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.modulate = Color("#9ed9e2")
	box.add_child(tip)

func settle() -> void:
	if gm.is_running or visible or gm.pending_levels.is_empty():
		return
	total = gm.pending_levels.size()
	get_tree().paused = true
	show()
	_deal()

func refresh_cost() -> int:
	return 8 + 4 * rerolls

func refresh_choices() -> void:
	if not visible or gm.pending_levels.is_empty() or gm.qp < refresh_cost():
		return
	gm.qp -= refresh_cost()
	rerolls += 1
	_deal(true)

func _deal(replace := false) -> void:
	reroll.text = "刷新选项    %d QP      /      持有 %d QP" % [refresh_cost(), gm.qp]
	reroll.disabled = gm.qp < refresh_cost()
	generation += 1
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	var growth := player.equipment.growth
	var level := gm.pending_levels[0]
	var skip: Array = cards.map(func(c: Dictionary) -> String: return c.key) if replace else []
	cards = growth.deal(level, skip)
	var bonus := growth.boosted(level)
	title.text = "回合成长    %d / %d    ·    Lv.%d    ·    %s" % [
		total - gm.pending_levels.size() + 1, total, level, "高概率轮  ·  史诗及以上 70%" if bonus else "选择一项强化"]
	title.modulate = Color("#ffda8d") if bonus else Color.WHITE
	for i in 3:
		var card := cards[i]
		var key: String = card.key
		var tint := Color(growth.COLORS[card.tier])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(440, 408)
		btn.focus_mode = Control.FOCUS_NONE
		for state in ["normal", "hover", "pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Color("#102339").lerp(tint, 0.07 if state == "normal" else 0.24)
			style.set_border_width_all(2)
			style.border_width_top = 7
			style.border_color = tint
			style.set_corner_radius_all(12)
			btn.add_theme_stylebox_override(state, style)
		btn.pressed.connect(choose.bind(i, generation))
		row.add_child(btn)
		var box := VBoxContainer.new()
		btn.add_child(box)
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation", 18)
		var unit := growth.unit(key)
		var old := growth.amount(key)
		_line(box, "〔 %d 〕    %s" % [i + 1, growth.TIERS[card.tier]], 25, tint)
		_line(box, growth.display_name(key), 31, Color.WHITE)
		_line(box, "+%d%s" % [card.gain, unit], 62, tint)
		_line(box, "累计加成   %d%s  →  %d%s" % [old, unit, old + card.gain, unit], 22, Color.WHITE)
		_line(box, growth.NOTES[key], 21, Color("#b3c6dd"))

func _line(parent: Control, caption: String, size_px: int, tint: Color) -> void:
	var label := Label.new()
	label.text = caption
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size_px)
	label.modulate = tint
	parent.add_child(label)

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_3:
			choose(event.keycode - KEY_1)
		get_viewport().set_input_as_handled()

func choose(index: int, ticket := -1) -> void:
	if not visible or (ticket != -1 and ticket != generation) or index < 0 or index >= cards.size():
		return
	var prev := gm.player_max_hp
	player.equipment.growth.take(cards[index])
	player._apply_servant_type()
	gm.player_max_hp = player.config.player_max_hp
	gm.player_hp += gm.player_max_hp - prev
	gm.pending_levels.pop_front()
	$"../HUD"._update_all()
	if not gm.pending_levels.is_empty():
		_deal()
		return
	hide()
	cards.clear()
	$"../GameOverScreen".show_screen(true)
