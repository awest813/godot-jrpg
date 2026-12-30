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
	await view.start_attack([target])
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

func test_changing_places() -> void:
	var member := make_player()
	var old_view := stage.get_view(players[1])
	var place := old_view.home
	await stage.swap(players[1], member)
	check(not stage.views.has(players[1]), "who left has no body")
	check(stage.get_view(member).global_position.distance_to(place) < 0.01, "the other one stands in the same place")
	check_near(stage.get_view(member).global_rotation.y, stage.get_view(players[0]).global_rotation.y, "and looks at the enemies", 0.001)

func test_an_enemy_arrives_where_nobody_stands() -> void:
	var entry := EnemySettings.new()
	var enemy := make_enemy()
	await stage.add_enemy(enemy, entry)
	var view := stage.get_view(enemy)
	for other in enemies:
		check(stage.get_view(other).home.distance_to(view.home) > 1.2, "far from the others")
	check(view.global_position.distance_to(view.home) < 0.01 and view.global_basis.z.z > 0.0, "in its place, looking at the party")
	var place := stage.get_view(enemies[1]).home
	await stage.get_view(enemies[1]).die()
	enemy = make_enemy()
	await stage.add_enemy(enemy, entry)
	check(stage.get_view(enemy).home.distance_to(place) < 0.6, "the place of who fell")

func test_a_model_without_the_animation_uses_a_common_one() -> void:
	var view := stage.get_view(players[0])
	await view.start_attack(stage.get_views([enemies[0], enemies[1]]), &"nothing_like_it")
	check_eq(view.visual.animation_player.current_animation, view.visual.get_own_name(CharacterVisual3D.ATTACK), "it attacks")
	await view.finish_action()
	await view.start_cast(stage.get_view(enemies[0]), &"nothing_like_it")
	check_eq(view.visual.animation_player.current_animation, view.visual.get_own_name(CharacterVisual3D.CAST), "it casts")

func test_a_hit_leaves_everything_as_it_was() -> void:
	var view := stage.get_view(players[0])
	view.play_hit(2.5)
	view.freeze(0.1)
	check(not view.visual.animation_player.active, "it stops")
	view.dodge()
	await view.wait(1.0)
	check(view.visual.animation_player.active, "it goes on")
	check_near(view.visual.position.z, 0.0, "the body is back", 0.001)

func test_only_blades_leave_a_light() -> void:
	check(WeaponTrail3D.find_tip(AABB(Vector3(-0.2, -0.3, 0.0), Vector3(0.4, 1.6, 0.1))) == Vector3(0.0, 1.3, 0.0), "a sword")
	check(WeaponTrail3D.find_tip(AABB(Vector3(-0.4, -0.5, 0.0), Vector3(0.8, 1.0, 0.2))) == Vector3.ZERO, "a shield")
	var visual := stage.get_view(players[0]).visual
	visual.set_trails(true)
	check(visual.trails.all(func(trail: WeaponTrail3D): return trail.is_on), "on")
	visual.set_trails(false)
	check(not visual.trails.any(func(trail: WeaponTrail3D): return trail.is_on), "off")

func test_who_falls_beside_a_target_goes_back() -> void:
	var view := stage.get_view(players[0])
	await view.start_attack([stage.get_view(enemies[2])])
	await view.die()
	await view.finish_action()
	check(view.is_down and view.visible, "still on the ground")
	check(view.global_position.distance_to(view.home) < 0.01, "in its own place")
	check_near(view.shadow.strength, BattlerView3D.SHADOW, "its shadow", 0.001)
	await stage.get_view(enemies[0]).die()
	stage.get_view(enemies[0]).revive()
	check_near(stage.get_view(enemies[0]).shadow.strength, BattlerView3D.SHADOW, "the shadow of an enemy that comes back", 0.001)

func test_the_screen_shows_everything_that_can_happen() -> void:
	var battle := preload("res://addons/godot_jrpg/nodes/battle/battle.tscn").instantiate() as Battle
	add_child(battle)
	var ui := battle.ui
	ui.setup(stage, players)
	var on_enemy: Array[Battler] = [enemies[0]]
	var on_player: Array[Battler] = [players[0]]
	var poison: Status = load("res://addons/godot_jrpg/resources/status/poisoned.tres")
	var events: Array[BattleEvent] = []
	var add := func(type: BattleEvent.Type, battler: Battler, amount: int = 0) -> BattleEvent:
		events.append(BattleEvent.new(type, battler))
		events.back().amount = amount
		return events.back()
	add.call(BattleEvent.Type.ACTION_STARTED, players[0]).action = BattleActionAttack.new(players[0]).with_targets(on_enemy)
	add.call(BattleEvent.Type.DAMAGED, enemies[0], 0)
	add.call(BattleEvent.Type.COUNTERED, enemies[0]).action = BattleActionAttack.new(enemies[0]).with_targets(on_player)
	add.call(BattleEvent.Type.DAMAGED, players[0], 5)
	add.call(BattleEvent.Type.RESISTED, enemies[0]).status = poison
	await ui.play(events)
	check(ui.current_action == null and ui.played_actions.is_empty(), "the actions ended")
	for battler: Battler in [players[0], enemies[0]]:
		check(stage.get_view(battler).global_position.distance_to(stage.get_view(battler).home) < 0.01, "%s is back" % battler.name)
	events.clear()
	add.call(BattleEvent.Type.WEAKENED, players[0], 5).status = poison
	add.call(BattleEvent.Type.WEAKENED, players[0], 5)
	add.call(BattleEvent.Type.ACTION_STARTED, players[0]).action = BattleActionSkill.new(players[0],
			load("res://addons/godot_jrpg/demo/skills/fire.tres")).with_targets(on_enemy)
	add.call(BattleEvent.Type.REFLECTED, enemies[0]).other = players[0]
	await ui.play(events)
	check(ui.played_actions.is_empty(), "the skill ended")
	battle.queue_free()
	await battle.tree_exited

func test_the_opening_and_a_surprise() -> void:
	var view := stage.get_view(players[0])
	stage.play_opening()
	check(not view.visible and stage.get_view(enemies[0]).visible, "first only the enemies are seen")
	await stage.finish_opening()
	check(view.visible and view.global_position.distance_to(view.home) < 0.1, "then the party runs to its place")
	stage.play_opening(BattleEngine.Opening.ENEMIES_FIRST)
	check(view.visible and absf(angle_difference(view.global_rotation.y, view.home_rotation)) > 3.0, "a surprised party looks the other way")
	await stage.finish_opening()
	check_near(angle_difference(view.global_rotation.y, view.home_rotation), 0.0, "and turns around", 0.05)

func test_the_pieces_of_a_transition_fill_the_screen() -> void:
	var size := Vector2(640, 352)
	for pieces: Array[PackedVector2Array] in [ScreenTransition.make_shards(size), ScreenTransition.make_slices(size, 7)]:
		var area := pieces.reduce(func(sum: float, piece: PackedVector2Array): return sum + ScreenTransition.get_area(piece), 0.0) as float
		check_near(area, size.x * size.y, "without holes or overlaps", size.x * size.y * 0.003)
	for style: int in BattleTransition.Style.values():
		var transition := BattleTransition.new()
		transition.style = style as BattleTransition.Style
		transition.cover_time = 0.1
		transition.reveal_time = 0.1
		var screen := ScreenTransition.open(transition)
		await screen.cover()
		check_near(screen.progress, 1.0, "covered with style %d" % style)
		await screen.reveal()
		check(screen.is_queued_for_deletion(), "it leaves when it ends")

func test_status_and_tiredness_are_seen() -> void:
	var view := stage.get_view(enemies[0])
	var poison: Status = load("res://addons/godot_jrpg/resources/status/poisoned.tres")
	var asleep: Status = load("res://addons/godot_jrpg/resources/status/asleep.tres")
	view.show_condition(1.0, [poison, asleep])
	check_eq(view.particles.size(), 1, "poison has particles")
	check(view.mark != null, "and sleep a mark")
	check_eq(view.slump, 1.0, "it sleeps on its feet")
	view.watch(stage.get_view(players[0]))
	check(view.visual.head == null or view.visual.head.target == null, "who sleeps looks at nobody")
	view.show_condition(1.0, [])
	check(view.particles.is_empty() and view.mark == null and view.slump == 0.0, "nothing is left")
	view.show_condition(0.2, [])
	check(view.slump > 0.0, "few HP")
	view.watch(stage.get_view(players[0]))
	check_eq(view.visual.head.target, stage.get_view(players[0]).visual, "it still looks")
	view.play_hit()
	await view.wait(1.0)
	check(not view.is_tinted, "the flash went away")

func test_one_attack_with_many_blows() -> void:
	var battle := preload("res://addons/godot_jrpg/nodes/battle/battle.tscn").instantiate() as Battle
	add_child(battle)
	var ui := battle.ui
	ui.setup(stage, players)
	var targets: Array[Battler] = [enemies[0]]
	var fire: Element = load("res://addons/godot_jrpg/resources/elements/fire.tres")
	enemies[0].definition_path = "res://test_enemy.tres"
	var events: Array[BattleEvent] = [BattleEvent.new(BattleEvent.Type.ACTION_STARTED, players[0])]
	events[0].action = BattleActionAttack.new(players[0]).with_targets(targets)
	for i in 3:
		events.append(BattleEvent.new(BattleEvent.Type.DAMAGED, enemies[0]))
		events[-1].amount = 1
		events[-1].affinities[fire] = 1.5
	check_eq(ui.get_pause(events, 1), BattleUI.NEXT_BLOW, "the next one is soon")
	check_eq(ui.get_pause(events, 3), 0.6, "and the last one is seen")
	check_eq(ui.get_affinity_text(events[1]), "Weak!", "the word below the number")
	await ui.play(events)
	check_eq(GameManager.monsters.get_affinity(enemies[0], fire), 1, "the player knows it from now on")
	players[0].elements = [fire]
	ui.show_target_panel(BattleActionAttack.new(players[0]).with_targets(targets))
	check_eq([ui.target_panel.name_label.text, ui.target_panel.note_label.text], [enemies[0].name, "Weak to it"], "and reads it")
	check(stage.get_view(players[0]).global_position.distance_to(stage.get_view(players[0]).home) < 0.01, "back in its place")
	check(not stage.is_last_enemy(enemies[0]), "others stand")
	for enemy in [enemies[1], enemies[2]]:
		stage.get_view(enemy).is_down = true
	check(stage.is_last_enemy(enemies[0]), "now it is the last one")
	battle.queue_free()
	await battle.tree_exited
	GameManager.start_new_game()

func test_nobody_hides_the_one_who_is_struck() -> void:
	var action := BattleActionAttack.new(players[0]).with_targets([enemies[1]] as Array[Battler])
	stage.start_action(action)
	check_eq(stage.ghosts.size(), 1, "the neighbour between the camera and the target")
	var ghost := stage.ghosts[0]
	check(ghost.battler is Enemy and ghost.battler != enemies[1], "not the target")
	await ghost.wait(1.5)
	check(ghost.shadow.strength < 0.2, "it is seen through")
	await stage.finish_action(action)
	await ghost.wait(1.0)
	check(stage.ghosts.is_empty() and is_equal_approx(ghost.shadow.strength, BattlerView3D.SHADOW), "and then not")

func test_a_member_who_falls_while_the_camera_looks_through_them() -> void:
	var view := stage.get_view(players[1])
	stage.ghosts.append(view)
	await view.fade(1.0, BattleStage3D.GHOST, 0.05)
	view.is_down = true
	await stage.finish_action(BattleActionAttack.new(players[0]).with_targets([enemies[0]] as Array[Battler]))
	await view.wait(0.4)
	check(is_equal_approx(view.shadow.strength, BattlerView3D.SHADOW), "the body is still on the ground")

func test_who_gets_up_with_few_hp_is_tired() -> void:
	var view := stage.get_view(players[0])
	view.is_down = true
	view.show_condition(0.1, [])
	view.revive()
	check(view.visual.body_pose != null and view.visual.body_pose.goal > 0.0, "bent")

func test_a_paralysed_body_arrives_at_its_pose_before_it_stops() -> void:
	var view := stage.get_view(players[0])
	view.show_condition(1.0, [load("res://addons/godot_jrpg/resources/status/paralysed.tres")] as Array[Status])
	view.play_hit()
	check(await wait_until(func(): return view.visual.animation_player.speed_scale == 0.0, 6.0), "it stops")
	check(view.visual.animation_player.current_animation_position >= BattlerView3D.BLEND_TIME, "in its own pose")
