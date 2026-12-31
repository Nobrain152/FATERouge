extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)

func run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	current_scene.get_node("StartScreen").start_button.pressed.emit()
	var hero := current_scene.get_node("Player") as Player
	var gm := current_scene.get_node("GameManager") as GameManager
	var sp := current_scene.get_node("EnemySpawner") as EnemySpawner
	sp.set_process(false)
	hero.set_physics_process(false)
	var enemies: Array[Enemy] = []
	for i in 5:
		var e := sp.enemy_scene.instantiate() as Enemy
		sp.add_child(e)
		e.set_physics_process(false)
		enemies.append(e)
	var cases := {
		"长剑": [Vector2(80,0), Vector2.from_angle(PI/3)*105, Vector2.from_angle(1.1)*100, Vector2(-70,0), Vector2(111,0)],
		"长枪": [Vector2(80,0), Vector2(180,24), Vector2(150,25), Vector2(-10,0), Vector2(301,0)],
		"重锤": [Vector2(80,0), Vector2(165,0), Vector2(80,86), Vector2(-6,0), Vector2(166,0)],
		"短弓": [Vector2(100,0), Vector2(205,0), Vector2(120,80), Vector2(-90,0), Vector2(360,0)]
	}
	for job: String in hero.equipment.STARTERS:
		hero.servant_type = job
		hero.equipment.select_starter(job)
		hero._apply_servant_type()
		var stats := hero.equipment.profiles[0]
		stats.crit = 0
		gm.np = 0
		for i in enemies.size():
			enemies[i].hp = 200
			enemies[i].global_position = hero.global_position + Vector2(cases[stats.weapon][i]).rotated(PI/2)
		hero._perform_attack(enemies[0], stats)
		for frame in 30:
			await physics_frame
		for i in enemies.size():
			var expected := 0
			if i == 0 or (i == 1 and job != "Archer"):
				expected = stats.roll_damage(hero.position.distance_to(enemies[i].position))
			check(enemies[i].hp == 200 - expected, "%s target %d HP %d" % [job,i,enemies[i].hp])
		check(gm.np == (3 if job == "Berserker" else 4), "charge once")
	print("Weapon checks: ", failures, " failures")
	quit(failures)
