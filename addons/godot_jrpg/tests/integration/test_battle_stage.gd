## The bodies of the battlers, without the rules or the menus.
extends TestCase

const STAGE := preload("uid://bxyhpt281nd1")

var stage: BattleStage3D
var players: Array[Player] = []
var enemies: Array[Enemy] = []

func before_each() -> void:
	Engine.time_scale = 10.0
	stage = STAGE.instantiate()
	add_child(stage)
	var settings: Array[EnemySettings] = []
	for i in 3:
		players.append(make_player())
		enemies.append(make_enemy())
		settings.append(EnemySettings.new())
	settings[1].model_scale = 1.5
	settings[2].offset = Vector3(0.0, 0.0, -1.0)
	stage.setup(players, enemies, settings)

func after_each() -> void:
	stage.queue_free()
	await stage.tree_exited

func test_both_sides_face_each_other_in_order() -> void:
	for battler: Battler in stage.views:
		var view := stage.get_view(battler)
		var way := view.global_basis.z
		check(way.z < 0.0 if battler is Player else way.z > 0.0, "%s faces the other side" % battler.name)
	var x: Array[float] = []
	for player in players:
		x.append(stage.get_view(player).global_position.x)
	check(x[0] < x[1] and x[1] < x[2], "players go from left to right")
	x.clear()
	for enemy in enemies:
		x.append(stage.get_view(enemy).global_position.x)
	check(x[0] < x[1] and x[1] < x[2], "enemies go from left to right")
	check(stage.get_view(enemies[2]).global_position.z > stage.get_view(enemies[0]).global_position.z + 0.9, "the offset moves it towards the party")
	check(stage.get_view(enemies[1]).get_height() > stage.get_view(enemies[0]).get_height() * 1.4, "the scale changes the height")

func test_an_attacker_runs_to_the_target_and_back() -> void:
	var view := stage.get_view(players[0])
	var target := stage.get_view(enemies[2])
	await view.start_attack(target)
	check(view.global_position.distance_to(target.global_position) < 2.5, "it is next to the target")
	await view.finish_action()
	check(view.global_position.distance_to(view.home) < 0.01, "it is back")
	check_near(view.global_rotation.y, view.home_rotation, "it looks at the enemies", 0.001)

func test_dead_enemies_disappear_and_players_stay() -> void:
	await stage.get_view(enemies[0]).die()
	await stage.get_view(players[0]).die()
	check(not stage.get_view(enemies[0]).visible, "the enemy is gone")
	check(stage.get_view(players[0]).visible, "the player is on the ground")
	stage.get_view(players[0]).revive()
	check(not stage.get_view(players[0]).is_down, "the player stands up")

func test_battlers_are_found_on_the_screen() -> void:
	stage.camera.cut()
	for enemy in enemies:
		var point := stage.get_screen_position(stage.get_view(enemy).get_hit_position())
		check_eq(stage.find_battler(point), enemy, "the battler at its own position")
	check_eq(stage.find_battler(Vector2(-500.0, -500.0)), null, "nobody is there")

func test_cursors_mark_the_targets() -> void:
	stage.set_targets([enemies[0], enemies[1]])
	check_eq(stage.cursors.filter(func(cursor): return cursor.visible).size(), 2, "one for each target")
	stage.set_targets([])
	check_eq(stage.cursors.filter(func(cursor): return cursor.visible).size(), 0, "none")
