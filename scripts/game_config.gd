extends Resource
class_name GameConfig

## 游戏配置资源 - 集中管理策划数值

# 玩家配置
@export var player_speed: float = 200.0
@export var player_max_hp: int = 100
@export var player_attack_damage: int = 10
@export var player_attack_range: float = 110.0
@export var player_attack_cooldown: float = 0.8
@export var player_projectile_speed: float = 520.0

# 敌人配置
@export var enemy_speed: float = 80.0
@export var enemy_damage: int = 10
# 初入奥尔良：30 秒短局，初始剑气两击击败飞龙、一击击败士兵。
@export var enemy_hp: int = 10
@export var dragon_hp: int = 20
@export var enemy_spawn_interval: float = 0.7
@export var enemy_spawn_distance: float = 400.0

# 经验配置
@export var exp_per_orb: int = 10
@export var exp_to_level: int = 50
@export var exp_drop_chance: float = 0.8

# 奥尔良第三关，三个形态共用倒计时
@export var boss_time := 90.0
@export var boss_hp := Vector3i(800, 1200, 1600)
@export var boss_reward := 1500

# 游戏时长
@export var survival_time: float = 30.0

# 奥尔良短局配置
@export var exp_step := 25
@export var drop_scale := 0.5
@export var warning_time := 0.42
@export var shot_speed := 235.0
@export var rush_speed := 390.0
@export var windup := 0.72

# 奥尔良小怪行为
@export var charge_range := 350.0
@export var charge_damage := 20
@export var charge_cooldown := 10.0
@export var arrow_range := 520.0
@export var arrow_damage := 10
@export var dive_radius := 72.0
@export var dive_damage := 35
@export var dive_cooldown := 15.0
@export var breath_range := 270.0
@export var aura_radius := 190.0
@export var aura_speed := 1.18
@export var shield_hp := 30
