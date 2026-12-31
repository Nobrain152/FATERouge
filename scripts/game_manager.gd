extends Node
class_name GameManager

## 游戏管理器 - 控制游戏状态和流程

signal qp_dropped(at: Vector2, value: int)
signal game_started
signal game_paused
signal game_resumed
signal game_over(victory: bool)
signal time_updated(time_remaining: float)
signal level_up(level: int)

@export var config: GameConfig

var is_running: bool = false
var is_paused: bool = false
var time_remaining: float = 0.0
var player_hp: int = 0
var player_max_hp: int = 0
var player_exp: int = 0
var player_level: int = 1
var pending_levels: Array[int] = []
var exp_to_next_level: int = 0

# 对应 Obsidian：技能系统 / NP充能机制
var np := 0
var revives := 0
var hits_taken := 0
var skills_used := 0
var debug_changed := false

var np_fraction := 0

func battle_charge(value: int) -> void:
	if not is_running or np >= 100:
		return
	var growth := ($"../Player" as Player).equipment.growth
	np_fraction += value * (100 + growth.amount("NP获取率"))
	charge(floori(np_fraction / 100.0))
	np_fraction = 0 if np == 100 else np_fraction % 100

func charge(value: int) -> void:
	if is_running:
		np = clampi(np + value, 0, 100)
		if np == 100:
			np_fraction = 0

const Campaign = preload("res://scripts/campaign.gd")
@export_range(1, 8) var chapter := 1
var transitioning := false

func enter_chapter(id: int, resume := false) -> bool:
	var story: Campaign = $"../Records".campaign
	if transitioning or is_running or not pending_levels.is_empty() or not story.playable(id):
		return false
	var data: Dictionary = $"../Records".checkpoint_for(id)
	if resume and data.is_empty():
		return false
	var tree := get_tree()
	var paused_before := tree.paused
	tree.paused = false
	transitioning = true
	var err := tree.change_scene_to_file(Campaign.BOOK[id].scene)
	if err != OK:
		tree.paused = paused_before
		transitioning = false
		return false
	if resume:
		preload("res://scripts/expedition_state.gd").prepare(tree,data)
	return true

var stage := 1
var stage_titles := ["初入奥尔良", "龙之巢穴", "邪龙的终结"]
var elapsed := 0.0

func advance() -> void:
	if transitioning or stage >= 3 or is_running or player_hp <= 0 or not pending_levels.is_empty():
		return
	if stage == 2:
		get_tree().set_meta("boss_reserves", $"../EnemySpawner".boss_reserves)
	get_tree().set_meta("next_stage", [stage + 1, player_level, player_exp, exp_to_next_level, chapter])
	get_tree().set_meta("try_loadout", $"../Player".equipment)
	get_tree().set_meta("carry_qp", qp)
	get_tree().set_meta("debug_carry", debug_changed)
	restart()

var loose_exp := 0
var output := {}
var kills := 0
var total := 0
var qp := 0
var qp_fraction := 50
var uncollected := 0

func drop_qp(at: Vector2, amount: int) -> void:
	var gear := ($"../Player" as Player).equipment
	var fortune := gear.growth.amount("财运")
	if fortune > 0 and randi_range(1,100) <= fortune:
		amount *= 2
	qp_fraction += amount * (100 + gear.growth.amount("QP获取率") + 50 * int(gear.items.get("量子", 0)))
	amount = floori(qp_fraction / 100.0)
	qp_fraction %= 100
	uncollected += amount
	qp_dropped.emit(at, amount)

func collect_qp(amount: int) -> void:
	var received := clampi(amount, 0, uncollected)
	uncollected -= received
	qp += received

var cleared := false

func record_kill(_location: Vector2) -> void:
	if not is_running:
		return
	kills += 1
	battle_charge(10)
	if stage != 3 and total > 0 and kills == total:
		cleared = true
		win_game()

func restart() -> void:
	if transitioning:
		return
	if chapter > 1 and not get_tree().has_meta("next_stage"):
		var data: Dictionary = $"../Records".checkpoint_for(chapter)
		if not data.is_empty():
			preload("res://scripts/expedition_state.gd").prepare(get_tree(),data)
			transitioning = true
			get_tree().paused = false
			get_tree().reload_current_scene()
			return
	transitioning = true
	get_tree().paused = false
	get_tree().set_meta("support_choice", $"../Abilities".support)
	get_tree().set_meta("retry_orleans", ($"../Player" as Player).servant_type)
	get_tree().reload_current_scene()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("game_manager")
	stage_titles = Campaign.BOOK[chapter].stages.duplicate()
	if config == null:
		config = GameConfig.new()
	config.survival_time = Campaign.BOOK[chapter].seconds[0]
	config.boss_time = Campaign.BOOK[chapter].seconds[2]
	reset_game()


func _process(delta: float) -> void:
	if not is_running or is_paused:
		return

	elapsed += delta
	time_remaining = maxf(0.0, time_remaining - delta)
	time_updated.emit(time_remaining)

	if time_remaining <= 0:
		if stage == 3:
			# 让同帧命中的最后一击先触发讨伐，win_game 会拦截重复结算。
			win_game.call_deferred()
		else:
			win_game()


func reset_game() -> void:
	is_running = false
	is_paused = false
	elapsed = 0.0
	np_fraction = 0
	np = 0
	hits_taken = 0
	skills_used = 0
	loose_exp = 0
	output.clear()
	kills = 0
	total = 0
	qp = 0
	qp_fraction = 50
	uncollected = 0
	cleared = false
	time_remaining = config.survival_time
	player_hp = config.player_max_hp
	player_max_hp = config.player_max_hp
	player_exp = 0
	player_level = 1
	pending_levels.clear()
	exp_to_next_level = config.exp_to_level


func start_game() -> void:
	if transitioning or is_running or not $"../Records".campaign.playable(chapter):
		return
	reset_game()
	if get_tree().has_meta("next_stage"):
		var carry: Array = get_tree().get_meta("next_stage")
		get_tree().remove_meta("next_stage")
		stage = carry[0]
		if carry.size() > 4:
			if carry[4] != chapter:
				return
		player_level = carry[1]
		player_exp = carry[2]
		exp_to_next_level = carry[3]
		time_remaining = config.boss_time if stage == 3 else Campaign.BOOK[chapter].seconds[stage-1]
	config.survival_time = time_remaining
	revives = 11 if $"../Player".servant_type == "Berserker" else 0
	is_running = true
	for profile in ($"../Player" as Player).equipment.profiles:
		output[profile.source] = 0
	game_started.emit()


func pause_game() -> void:
	if not is_running:
		return
	is_paused = true
	get_tree().paused = true
	game_paused.emit()


func resume_game() -> void:
	if not is_running:
		return
	is_paused = false
	get_tree().paused = false
	game_resumed.emit()


func take_damage(amount: int) -> void:
	if not is_running or is_paused:
		return
	if amount <= 0:
		return
	hits_taken += 1
	battle_charge(2)
	player_hp = maxi(player_hp - amount, 0)
	if player_hp == 0 and ($"../Player" as Player).equipment.items.erase("愚者之锁"):
		player_hp = 1
		$"../CombatFX".number($"../Player".position, "免死", Color("#ffde92"))
		return
	if player_hp == 0 and revives > 0:
		revives -= 1
		player_hp = ceili(player_max_hp * 0.5)
		$"../CombatFX".number($"../Player".position, "复苏", Color("#97ffcb"))
		return

	if player_hp <= 0:
		lose_game()


func add_exp(amount: int) -> void:
	if not is_running or is_paused:
		return
	player_exp += amount

	while player_exp >= exp_to_next_level:
		player_exp -= exp_to_next_level
		apply_level_up()


func apply_level_up() -> void:
	player_level += 1
	exp_to_next_level += config.exp_step
	pending_levels.append(player_level)
	level_up.emit(player_level)


func win_game() -> void:
	if not is_running:
		return
	if chapter == Campaign.TEMPLE and stage == 3 and not cleared:
		lose_game()
		return
	add_exp(loose_exp)
	loose_exp = 0
	collect_qp(uncollected)
	if stage == 3 and cleared:
		qp += config.boss_reward
	is_running = false
	var gear := ($"../Player" as Player).equipment
	for i in gear.slots.size():
		gear.slots[i]["last_damage"] = int(output.get(gear.profiles[i].source,0))
	game_over.emit(true)


func lose_game() -> void:
	if not is_running:
		return
	pending_levels.clear()
	is_running = false
	game_over.emit(false)


func get_progress_ratio() -> float:
	return 1.0 - (time_remaining / config.survival_time)
