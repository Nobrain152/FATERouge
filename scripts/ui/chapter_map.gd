extends CanvasLayer

const Campaign = preload("res://scripts/campaign.gd")
const GOLD := Color("#ffe0a1")
const AQUA := Color("#92e6db")
var campaign: Campaign
var grid := GridContainer.new()
var title := Label.new()
var line := Label.new()
var info := Label.new()
var enter := Button.new()
var selected := 1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 80
	hide()
	campaign = $"../Records".campaign
	var backdrop := ColorRect.new()
	backdrop.color = Color("#081523")
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	center.add_child(box)
	box.add_theme_constant_override("separation",22)
	box.add_child(title)
	title.add_theme_font_size_override("font_size",38)
	title.modulate = GOLD
	grid.columns = 4
	grid.add_theme_constant_override("h_separation",18)
	grid.add_theme_constant_override("v_separation",18)
	box.add_child(grid)
	for id in Campaign.BOOK:
		var b := Button.new()
		b.custom_minimum_size = Vector2(366,172)
		b.add_theme_font_size_override("font_size",22)
		grid.add_child(b)
		b.pressed.connect(select.bind(id))
	box.add_child(line)
	line.modulate = AQUA
	line.add_theme_font_size_override("font_size",26)
	box.add_child(info)
	info.add_theme_font_size_override("font_size",22)
	info.custom_minimum_size.y = 130
	var buttons := HBoxContainer.new()
	box.add_child(buttons)
	var back := Button.new()
	back.text = "返回    Esc"
	back.pressed.connect(hide)
	for button in [back, enter]:
		button.custom_minimum_size.y = 58
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(button)
	enter.pressed.connect(_enter)
	for path in ["../StartScreen/PanelContainer/VBoxContainer","../GameOverScreen/PanelContainer/VBoxContainer"]:
		var link := Button.new()
		link.name = "ChapterMap"
		link.text = "章节地图    ·    信物收藏"
		link.pressed.connect(open)
		get_node(path).add_child(link)

func open() -> void:
	if $"../GameManager".is_running:
		return
	show()
	var gm := $"../GameManager" as GameManager
	select(gm.chapter+1 if gm.stage == 3 and gm.chapter < 8 and campaign.unlocked(gm.chapter+1) else gm.chapter)

func select(id: int) -> void:
	selected = id
	title.text = "第一部    /    章节地图      ·      信物 %d / 7" % campaign.tokens.size()
	for n: int in Campaign.BOOK:
		var data: Dictionary = Campaign.BOOK[n]
		var b := grid.get_child(n-1) as Button
		var state := "未解锁"
		if n in campaign.cleared:
			state = "已通关"
		elif campaign.unlocked(n):
			state = "已解锁"
		if data.scene.is_empty():
			state += " · 未开放"
		var got := campaign.hidden_end if n == 8 else n in campaign.tokens
		b.text = "CH %02d    %s\n%s\n%s  %s" % [n,data.name,state,"◆" if got else "◇",data.item]
		b.modulate = GOLD if n == id else (AQUA if campaign.unlocked(n) else Color("#93a4bd"))
	var chapter: Dictionary = Campaign.BOOK[id]
	line.text = "%s    /    %s" % [chapter.name, "    →    ".join(chapter.stages)]
	var reason := "已满足进入条件"
	if not campaign.unlocked(id):
		reason = "需要先通关「%s」" % Campaign.BOOK[id-1].name
		if id == 8:
			var places := PackedStringArray()
			for n in campaign.missing():
				places.append(Campaign.BOOK[n].name)
			reason = "尚缺信物    " + "、".join(places)
	info.text = reason + "\n" + ("限时讨伐才能通关，获得纪念品「止时的指环」。" if id == 8 else "完整讨伐获得「%s」。生存通关也能推进主线。" % chapter.item)
	info.text += "\n普通结局 %s    ·    隐藏结局 %s" % ["已达成" if campaign.normal_end else "未达成", "已达成" if campaign.hidden_end else "未达成"]
	enter.disabled = not campaign.playable(id)
	enter.text = "重新选择职阶   ·   " + chapter.name if not enter.disabled else ("内容未开放" if campaign.unlocked(id) else "尚未解锁")
	var data: Dictionary = $"../Records".checkpoint_for(id)
	if not data.is_empty():
		info.text += "\n远征记录    %s    ·    Lv.%d    ·    %d QP" % [data.job,data.level,data.qp]
		if not enter.disabled:
			enter.text = "继承远征    ·    " + chapter.name

func _enter() -> void:
	$"../GameManager".enter_chapter(selected, not $"../Records".checkpoint_for(selected).is_empty())

func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		hide()
		get_viewport().set_input_as_handled()
