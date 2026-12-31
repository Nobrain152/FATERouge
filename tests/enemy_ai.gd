extends SceneTree

var failures := 0
var sp: EnemySpawner
var hero: Player
var gm: GameManager

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)

func make(role: String, kind: String, distance: float) -> Enemy:
	var e := sp.enemy_scene.instantiate() as Enemy
	e.role = role
	e.enemy_type = kind
	e.position = hero.position - Vector2(distance,0)
	sp.add_child(e)
	e.reload_time = 0
	e.set_physics_process(false)
	return e

func run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	current_scene.get_node("StartScreen").start_button.pressed.emit()
	sp = current_scene.get_node("EnemySpawner")
	hero = current_scene.get_node("Player")
	gm = current_scene.get_node("GameManager")
	sp.set_process(false)
	hero.set_physics_process(false)
	var at := hero.position
	for role in ["charger","archer","diver","breath","shield"]:
		for dodge in [true,false]:
			hero.position = at
			gm.player_hp = 100
			var mob := make(role, "dragon" if role == "diver" else ("strong" if role == "breath" else "soldier"), 75 if role == "shield" else 200)
			await physics_frame
			mob._physics_process(0.01)
			check(mob.prepare > 0 and gm.player_hp == 100, role + " telegraph")
			if dodge:
				hero.position += Vector2.DOWN * 170
			await physics_frame
			mob._physics_process(1.5)
			for i in 62:
				if mob.rush > 0:
					mob._physics_process(1.0/60)
				await physics_frame
			check((gm.player_hp == 100) == dodge, role + " hit or dodge " + str(dodge))
			if role == "charger" and not dodge:
				check(gm.player_hp == 82 and mob.rush <= 0 and mob.recovery > 0, "single charge")
			if role == "shield" and not dodge:
				check(hero.stunned == 1 and hero.knockback.length() > 60, "shield")
			mob.queue_free()
			await physics_frame
	hero.position = at
	var first := make("aura","dark",220)
	var second := make("aura","dark",100)
	var runner := make("","dragon",160)
	runner._physics_process(0.01)
	check(is_equal_approx(runner.velocity.length(), runner.config.enemy_speed * gm.config.aura_speed), "no stacking")
	first.take_damage(first.hp)
	second.take_damage(second.hp)
	runner._physics_process(0.01)
	check(is_equal_approx(runner.velocity.length(), runner.config.enemy_speed), "aura removed")
	runner.queue_free()
	await physics_frame
	var archer := make("archer","soldier",110)
	archer.reload_time = 2
	archer._physics_process(0.01)
	check(archer.velocity.x < 0, "retreat")
	archer.reload_time = 0
	archer._physics_process(0.01)
	archer.stunned = 1
	archer._physics_process(0.01)
	check(archer.prepare == 0, "cancel cast")
	gm.stage = 2
	check(sp._role_for("soldier", 5) == "shield" and sp._role_for("dark", 0) == "aura", "second stage roles")
	archer.stunned = 0
	archer.recovery = 0
	archer.reload_time = 0
	archer.position = hero.position - Vector2(50,0)
	archer._physics_process(0.01)
	var children := current_scene.get_child_count()
	gm.player_hp = 100
	archer._physics_process(1)
	check(current_scene.get_child_count() == children+3, "volley")
	for tick in 30:
		await physics_frame
	check(gm.player_hp == 91, "one hit per volley")
	print("AI failures: ", failures)
	quit(failures)
