## Plays the game through its real scenes: splash, title, map, battle, map, save and load.
extends TestCase

const DIRECTOR := "uid://idk622o1a4ry"
const PATH := "user://tests/flow.tres"

var director: Director

func before_each() -> void:
	Engine.time_scale = 20.0
	GameManager.start_new_game()

func after_each() -> void:
	# A fade that goes on would block the scene changes of the next test.
	await wait_until(func(): return not SceneFlow.is_changing)
	if is_instance_valid(director):
		director.queue_free()
		await director.tree_exited
	GameManager.start_new_game()
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)

func start_game() -> bool:
	director = load(DIRECTOR).instantiate()
	add_child(director)
	if not await wait_until(func(): return director.current_scene is TitleMenu):
		check(false, "the title menu opens")
		return false
	var title := director.current_scene as TitleMenu
	if not await wait_until(func(): return title.new_game_button.pressed.get_connections().size() > 0):
		check(false, "the title menu becomes active")
		return false
	title.new_game_button.pressed.emit()
	(title.menu as MenuDifficulty).choose(DifficultyList.get_for_game().get_default())
	if not await wait_until(func(): return director.current_scene is Map3D):
		check(false, "the first map opens")
		return false
	# The story would start talking.
	GameManager.set_switch("town/Events/Opening", true)
	if not await wait_until(func(): return not SceneFlow.is_changing):
		check(false, "the fade ends")
		return false
	return true

func make_settings(enemy_count: int) -> BattleSettings:
	var settings := (load("uid://caggj6rpows4p") as BattleSettings).duplicate() as BattleSettings
	var enemies: Array[EnemySettings] = []
	for i in enemy_count:
		enemies.append(settings.enemies[0])
	settings.enemies = enemies
	return settings

func start_battle(settings: BattleSettings) -> Battle:
	SceneFlow.start_battle(settings)
	await wait_until(func(): return find_battle() != null)
	var battle := find_battle()
	check(battle != null, "the battle starts")
	return battle

func find_battle() -> Battle:
	for child in director.get_children():
		if child is Battle and not child.is_queued_for_deletion():
			return child
	return null

func get_ui(battle: Battle) -> BattleUI:
	return battle.get_node("BattleUI")

func press(action: String) -> void:
	for is_pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = is_pressed
		get_viewport().push_input(event)

## Plays the battle with the buttons and keys that a player uses: everyone attacks the first enemy.
func play_battle(battle: Battle) -> void:
	while is_instance_valid(battle) and not battle.is_queued_for_deletion():
		var ui := get_ui(battle)
		if ui.request and ui.target_groups:
			press("ui_accept")
		elif ui.request:
			ui.attack_button.pressed.emit()
		await get_tree().create_timer(0.02, true, false, true).timeout

func test_battle_uses_its_settings_and_returns_to_the_map() -> void:
	if not await start_game(): return
	var map := director.current_scene
	var battle_enemy := make_settings(1).enemies[0].enemy
	for i in 2:
		var money := GameManager.party.money
		var xp := GameManager.party.players[0].xp
		var level := GameManager.party.players[0].level
		var battle := await start_battle(make_settings(i + 1))
		if battle == null: return
		check_eq(battle.engine.enemies.size(), i + 1, "enemies in battle %d" % (i + 1))
		check(not GameManager.can_act, "the map player can not act during a battle")
		play_battle(battle)
		check(await wait_until(func(): return map.is_inside_tree() and not SceneFlow.is_changing, 20.0), "the map returns after battle %d" % (i + 1))
		check(GameManager.can_open_menu and GameManager.can_act, "the player can act and open the menu")
		check(GameManager.party.money >= money, "money was kept")
		check(GameManager.party.players[0].xp > xp or GameManager.party.players[0].level > level, "XP was earned")
		check(find_battle() == null, "the battle is gone")
		check_eq(GameManager.monsters.get_beaten(battle_enemy), [1, 3][i], "the book counts them")
		check_eq(GameManager.monsters.find(battle_enemy).places.size(), 1, "and says where")

func test_running_away_returns_to_the_map() -> void:
	if not await start_game(): return
	var map := director.current_scene
	var money := GameManager.party.money
	var settings := make_settings(1)
	settings.can_escape = false
	var battle := await start_battle(settings)
	if battle == null: return
	var ui := get_ui(battle)
	var engine := battle.engine
	check(await wait_until(func(): return ui.request != null, 20.0), "a turn of the party")
	check(ui.escape_button.disabled, "no way out of this one")
	# From here on, there is.
	battle.engine.can_escape = true
	battle.engine.rules = battle.engine.rules.duplicate()
	battle.engine.rules.escape_chance_formula = FormulaEscapeChanceAlways.new()
	ui.defend_button.pressed.emit()
	check(await wait_until(func(): return ui.request != null and not ui.escape_button.disabled, 20.0), "another turn")
	ui.escape_button.pressed.emit()
	check(await wait_until(func(): return map.is_inside_tree(), 20.0), "the map returns")
	check_eq(engine.result, BattleEngine.Result.ESCAPED, "result")
	check_eq(GameManager.party.money, money, "money")
	check(GameManager.can_act, "the player can act")

func test_changing_places_in_battle() -> void:
	if not await start_game(): return
	var battle := await start_battle(make_settings(1))
	if battle == null: return
	var ui := get_ui(battle)
	var waiting := GameManager.party.reserve[0]
	var order := GameManager.party.players.duplicate()
	check(await wait_until(func(): return ui.request != null, 20.0), "a turn of the party")
	var old := ui.request.actor
	ui.swap_button.pressed.emit()
	check(ui.action_menu.visible, "the ones who wait")
	press("ui_accept")
	check(await wait_until(func(): return ui.request != null and ui.request.actor == waiting, 20.0), "the new one chooses in the same turn")
	check(ui.player_uis.has(waiting) and not ui.player_uis.has(old) and ui.player_uis.size() == order.size(), "the panel shows who fights")
	check(battle.stage.views.has(waiting) and not battle.stage.views.has(old), "and the stage too")
	check(ui.swap_button.disabled, "once per turn")
	play_battle(battle)
	check(await wait_until(func(): return find_battle() == null, 20.0), "the battle ends")
	check_eq(GameManager.party.players, order, "the party is as before")

func test_calling_the_monsters_in_battle() -> void:
	if not await start_game(): return
	var skeleton := TeamMonster.new()
	skeleton.display_name = "Clatter"
	skeleton.enemy = make_settings(1).enemies[0].enemy
	GameManager.monster_team.recruit(skeleton)
	var settings := make_settings(1)
	settings.enemies[0] = settings.enemies[0].duplicate()
	settings.enemies[0].enemy = settings.enemies[0].enemy.create_runtime_copy()
	settings.enemies[0].enemy.stats.hp.base_value = 5000
	var battle := await start_battle(settings)
	var ui := get_ui(battle)
	var order := GameManager.party.players.duplicate()
	check(await wait_until(func(): return ui.request != null, 20.0), "a turn of the party")
	ui.swap_button.pressed.emit()
	var rows := ui.action_menu.grid.get_children()
	rows.back().grab_focus()
	check("2 turns" in ui.messenger_label.text, "it tells for how long")
	(rows.back() as Button).pressed.emit()
	check(await wait_until(func(): return ui.players.size() == 1 and battle.stage.views.has(ui.players[0]), 20.0), "it is there")
	check_eq([ui.player_uis.size(), battle.stage.views.size()], [1, 2], "alone against the enemy")
	check(await wait_until(func(): return ui.request != null, 30.0), "the party is back")
	check_eq([ui.players, ui.player_uis.keys(), battle.stage.views.has(order[0])], [order, order, true], "in its places")
	check(ui.find_action(BattleActionCallTeam) == null, "once per battle")
	battle.engine.enemies[0].current_hp = 1
	play_battle(battle)
	check(await wait_until(func(): return find_battle() == null, 20.0), "the battle ends")
	check(GameManager.monster_team.has(skeleton), "it is still in the team")

func test_a_moment_in_a_battle() -> void:
	if not await start_game():
		return
	var settings := make_settings(1)
	var moment := BattleMoment.new()
	moment.when = BattleMoment.When.THERE
	moment.lines = [TalkLine.create("Bone King", "Rise!"), TalkLine.create("Rowan", "More of them!", &"", &"victory")]
	moment.arrivals = [settings.enemies[0]]
	settings.moments = [moment]
	var battle := await start_battle(settings)
	var ui := get_ui(battle)
	var find := func() -> Array[Node]: return get_tree().root.find_children("*", "DialogueBalloon", true, false)
	check(await wait_until(func(): return not find.call().is_empty() and find.call()[0].line != null, 20.0), "someone talks")
	check(ui.is_talking and not ui.party_panel.visible and ui.request == null, "the battle waits")
	check_eq(GameManager.game_state, GameManager.GameStates.DIALOGUE, "talking")
	while not find.call().is_empty():
		press("ui_accept")
		await get_tree().create_timer(0.02, true, false, true).timeout
	check(await wait_until(func(): return ui.request != null, 20.0), "the battle goes on")
	check_eq(GameManager.game_state, GameManager.GameStates.BATTLE, "in the battle again")
	check(ui.party_panel.visible, "the party is on the screen")
	check_eq(battle.engine.enemies.size(), 2, "help came")
	check(battle.stage.get_view(battle.engine.enemies[1]) != null, "with a body")
	var map := director.current_scene
	play_battle(battle)
	check(await wait_until(func(): return map.is_inside_tree(), 20.0), "the map returns")

func test_orders_in_a_battle() -> void:
	if not await start_game():
		return
	var party := GameManager.party
	var order := PartyOrderList.get_for_game().orders[0]
	party.players[0].order = order
	var settings := make_settings(1)
	# The files are shared, so this one is its own.
	var enemy := settings.enemies[0].enemy.create_runtime_copy() as Enemy
	enemy.stats.hp.base_value = 5000
	settings.enemies[0] = EnemySettings.new()
	settings.enemies[0].enemy = enemy
	var battle := await start_battle(settings)
	var ui := get_ui(battle)
	check(await wait_until(func(): return ui.request != null, 20.0), "a turn of the party")
	check(ui.request.actor != party.players[0], "who has an order doesn't ask")
	# Someone gets one in the middle of their turn, and follows it at once.
	var actor := ui.request.actor as Player
	ui.orders_button.pressed.emit()
	check(ui.order_menu.visible, "the list of orders")
	press("ui_right")
	check_eq(actor.order, order, "the first order")
	check_eq(ui.player_uis[actor].order_label.text, order.display_name, "next to the name")
	press("cancel")
	check(await wait_until(func(): return ui.request == null or ui.request.actor != actor), "they act alone now")
	for member in party.get_members():
		member.order = order
	if ui.request:
		ui.answered.emit(order.brain.get_action(ui.request))
	check(await wait_until(func(): return ui.request == null), "nobody asks")
	ui.show_take_over()
	check(ui.take_over_label.visible, "it says how to stop them")
	press("cancel")
	check(await wait_until(func(): return ui.request != null, 20.0), "the player takes over a turn")
	check(not ui.is_taking_over, "only one")

func test_progress_survives_save_and_load() -> void:
	if not await start_game(): return
	var battle := await start_battle(make_settings(1))
	if battle == null: return
	var map := director.current_scene
	play_battle(battle)
	check(await wait_until(func(): return map.is_inside_tree(), 20.0), "the map returns")
	GameManager.party.money = 4321
	GameManager.party.players[0].current_hp = 77
	(map as Map3D).player.position = Vector3(4, 0, -3)
	(map as Map3D).player.look_towards(Vector3.RIGHT)
	GameManager.set_variable("test_apples", 7)
	GameManager.save_game(PATH)

	GameManager.start_new_game()
	check(GameManager.party.money != 4321, "a new game starts over")
	check(GameManager.load_game(PATH), "the save loads")
	check(director.current_scene != map and director.current_scene is Map3D, "the saved map was opened inside the Director")
	check_eq(GameManager.party.money, 4321, "money")
	check_eq(GameManager.get_variable("test_apples"), 7, "variable")
	check_eq(GameManager.party.players[0].current_hp, 77, "HP")
	var player := (director.current_scene as Map3D).player
	check(player.position.distance_to(Vector3(4, 0, -3)) < 0.05, "position")
	check(player.get_facing().dot(Vector3.RIGHT) > 0.99, "where the player looks")

func test_defeat_removes_the_battle() -> void:
	if not await start_game(): return
	var battle := await start_battle(make_settings(1))
	if battle == null: return
	for player in GameManager.party.players:
		player.current_hp = 0
	play_battle(battle)
	check(await wait_until(func(): return director.current_scene is GameOver, 20.0), "the game over screen opens")
	check(await wait_until(func(): return find_battle() == null, 2.0), "the battle is gone")

func test_menus_show_what_can_be_done() -> void:
	if not await start_game(): return
	GameManager.party.players[0].stats.speed.base_value = 500
	GameManager.party.players[0].current_mp = 0
	var battle := await start_battle(make_settings(2))
	if battle == null: return
	var ui := get_ui(battle)
	check(await wait_until(func(): return ui.request != null), "the player is asked")
	check_eq(ui.request.actor, battle.engine.players[0], "the fastest acts first")
	check(ui.turn_list.names.get_child_count() == BattleTurnList.SIZE + 1, "the turn order is shown")
	check(ui.attack_button.has_focus(), "Attack is selected")

	ui.skills_button.pressed.emit()
	check(ui.action_menu.visible and ui.action_menu.grid.get_child_count() > 0, "the skills are shown")
	for button: Button in ui.action_menu.grid.get_children():
		check(button.disabled, "%s can't be used without MP" % button.text)
	press("cancel")
	check(not ui.action_menu.visible and ui.attack_button.has_focus(), "cancel goes back to the first menu")

	ui.items_button.pressed.emit()
	check(ui.action_menu.grid.get_child_count() > 0, "the items are shown")
	press("cancel")

	ui.attack_button.pressed.emit()
	check_eq(ui.target_index, 0, "first target")
	press("ui_right")
	check_eq(ui.target_index, 1, "second target")
	press("ui_right")
	check_eq(ui.target_index, 0, "the targets go round")
	press("cancel")
	check(ui.target_groups.is_empty() and ui.request != null, "cancel goes back")

	press("ui_right")
	ui.defend_button.pressed.emit()
	check(await wait_until(func(): return battle.engine.turn_number > 1), "the battle goes on after defending")

func test_the_battle_shows_faces_and_targets() -> void:
	if not await start_game(): return
	var hero := GameManager.party.players[0]
	hero.stats.speed.base_value = 500
	var battle := await start_battle(make_settings(2))
	if battle == null: return
	var ui := get_ui(battle)
	check(await wait_until(func(): return ui.request != null), "the player is asked")
	var rows := ui.turn_list.names.get_children()
	check_eq((rows[0] as BattleTurnRow).battler, ui.request.actor, "who acts now is the first")
	for row: BattleTurnRow in rows:
		check(row.face.picture.texture == row.battler.face, "the face of %s" % row.battler.name)
		check_eq(row.face.letter.visible, row.battler.face == null, "a letter only without a picture")
	check_eq(ui.actor_name.text, hero.name, "who is asked")

	ui.attack_button.pressed.emit()
	var target: Battler = ui.target_groups[0][0]
	check(ui.target_panel.visible and not ui.messenger.visible, "the target instead of a message")
	check_eq([ui.target_panel.name_label.text, ui.target_panel.hp_label.visible], [target.name, false], "the HP of an enemy is a secret")
	for row: BattleTurnRow in rows.slice(1):
		check_eq(row.theme_type_variation == &"MarkedPanel", row.battler == target, "the turns of the target are marked")
	press("cancel")
	check(not ui.target_panel.visible, "gone after going back")

	ui.items_button.pressed.emit()
	var button := ui.action_menu.grid.get_child(0) as BattleActionButton
	check(button.cost_label.text.begins_with("x"), "how many: %s" % button.cost_label.text)
	press("cancel")
	hero.current_hp = 1
	ui.target_panel.show_one(hero, "", false)
	check_eq([ui.target_panel.hp_label.visible, ui.target_panel.hp_label.modulate], [true, MenuPlayerButton.LOW_COLOR], "the HP of a friend")

func test_two_attack_together() -> void:
	if not await start_game(): return
	var party: Party = GameManager.party
	var hero := party.players[0]
	hero.stats.speed.base_value = 500
	var skill: TeamSkill = load("res://addons/godot_jrpg/demo/skills/team/timberfall.tres")
	party.learn_team_skill(skill)
	var partner := party.find_member(skill.partners[0].player)
	hero.charge = Battler.MAX_CHARGE
	partner.charge = 40
	var battle := await start_battle(make_settings(2))
	if battle == null: return
	var ui := get_ui(battle)
	check(await wait_until(func(): return ui.request != null), "the player is asked")
	var action: BattleActionTeam = ui.request.actions.filter(func(each: BattleAction): return each is BattleActionTeam)[0]
	check(ui.get_team_text(action).contains(partner.name) and ui.get_team_text(action).contains("40"), "who isn't ready: %s" % ui.get_team_text(action))
	partner.charge = Battler.MAX_CHARGE
	check(ui.get_team_text(action).contains(partner.name), "with whom: %s" % ui.get_team_text(action))
	ui.player_uis[partner].show_charge(Battler.MAX_CHARGE)
	check(ui.get_charged_text(hero).contains(skill.display_name), "it is announced: %s" % ui.get_charged_text(hero))
	ui.skills_button.pressed.emit()
	var rows := ui.action_menu.grid.get_children()
	var index := rows.find_custom(func(row: BattleActionButton): return row.faces.get_child_count() > 0)
	check(index >= 0 and not rows[index].disabled, "it is in the list, with a face")
	var row: BattleActionButton = rows[index]
	row.set(&"text", "A name that is much too long")
	row.fit_name()
	check(row.get_theme_font_size(&"font_size") < BattleActionButton.FONT_SIZES.y, "a long name gets smaller")
	rows[index].grab_focus()
	check(ui.player_uis[partner].highlight.visible, "who helps is marked")
	rows[index].pressed.emit()
	check(not ui.player_uis[partner].highlight.visible, "and not while choosing an enemy")
	press("ui_accept")
	check(await wait_until(func(): return ui.current_action and ui.current_action.actor == partner), "the partner does its part")
	check(await wait_until(func(): return ui.request != null or battle.engine.result != BattleEngine.Result.NONE), "the battle goes on")
	for member: Battler in [hero, partner]:
		check(ui.stage.get_view(member).global_position.distance_to(ui.stage.get_view(member).home) < 0.1, "%s is back" % member.name)

func test_scene_changes_place_the_player_at_a_spawn_point() -> void:
	if not await start_game(): return
	var map := (director.current_scene as Map3D)
	var marker := Marker3D.new()
	marker.name = "BackDoor"
	marker.position = Vector3(3, 0, 2)
	map.add_child(marker)
	var usual := map.default_spawn.global_position
	SceneFlow.set_arrival(&"BackDoor")
	check_eq(SceneFlow.take_arrival(map, map.default_spawn).origin, Vector3(3, 0, 2), "spawn point")
	check_eq(SceneFlow.take_arrival(map, map.default_spawn).origin, usual, "it is used only once")
	SceneFlow.set_arrival(&"Missing")
	check_eq(SceneFlow.take_arrival(map, map.default_spawn).origin, usual, "a missing one falls back")
	expect_errors("no spawn point named Missing")

func test_an_exit_without_a_place_arrives_where_the_other_map_begins() -> void:
	if not await start_game(): return
	check_eq(MapExit3D.get_arrival_name("res://game/maps/old_cave_2.tscn"), &"FromOldCave2", "the name of the place")
	var town := director.current_scene as Map3D
	var road := "res://addons/godot_jrpg/demo/maps/road.tscn"
	SceneFlow.change_scene(load(road))
	check(await wait_until(func(): return director.current_scene != town and not SceneFlow.is_changing), "the road")
	SceneFlow.change_scene(load("res://addons/godot_jrpg/demo/maps/town.tscn"))
	check(await wait_until(func(): return director.current_scene.scene_file_path.ends_with("town.tscn") and not SceneFlow.is_changing), "the town")
	var map := director.current_scene as Map3D
	check(map.player.global_position.distance_to((map.find_child("FromRoad") as Marker3D).global_position) < 1.0, "next to the road")
	check_eq(SceneFlow.take_arrival(map, map.default_spawn).origin, map.default_spawn.global_position, "it is used only once")

func test_only_one_scene_change_at_a_time() -> void:
	if not await start_game(): return
	SceneFlow.change_scene(load("uid://daeh6hcpb60r1"), 4.0)
	check(await SceneFlow.start_battle(make_settings(1)) == BattleEngine.Result.NONE, "a battle can't start during a change")
	check(await wait_until(func(): return director.current_scene is TitleMenu and not SceneFlow.is_changing), "the first change ends")
	check(find_battle() == null, "no battle")

func test_a_fast_battle_with_a_surprise() -> void:
	if not await start_game(): return
	GameSettings.battle_speed = 1
	var settings := make_settings(2)
	SceneFlow.start_battle(settings, BattleEngine.Opening.ENEMIES_FIRST)
	await wait_until(func(): return find_battle() != null and get_ui(find_battle()).request != null, 20.0)
	var battle := find_battle()
	if battle == null:
		check(false, "the battle starts")
		return
	check_near(Engine.time_scale, 20.0 * GameSettings.BATTLE_SPEEDS[1], "it runs faster")
	check(battle.engine.history.keys().any(func(battler: Battler): return battler is Enemy), "the enemies acted first")
	play_battle(battle)
	var map := director.current_scene
	check(await wait_until(func(): return map.is_inside_tree() and not SceneFlow.is_changing, 20.0), "the map returns")
	check_near(Engine.time_scale, 20.0, "at its normal speed")
	GameSettings.battle_speed = 0
	battle = null
	settings.allows_surprise = false
	SceneFlow.start_battle(settings, BattleEngine.Opening.ENEMIES_FIRST)
	await wait_until(func(): return find_battle() != null)
	check_eq(find_battle().engine.opening, BattleEngine.Opening.NORMAL, "a boss can't be surprised")
	play_battle(find_battle())
	await wait_until(func(): return map.is_inside_tree() and not SceneFlow.is_changing, 20.0)

func test_trying_a_lost_battle_again() -> void:
	if not await start_game(): return
	var map := director.current_scene
	var party := GameManager.party
	var potion: Item = party.inventory.items.keys()[0]
	var count: int = party.inventory.items[potion]
	party.players[0].current_hp -= 7
	var hp := party.players[0].current_hp
	var battle := await start_battle(make_settings(1))
	if battle == null: return
	check(await wait_until(func(): return get_ui(battle).request != null, 20.0), "a turn of the party")
	party.inventory.remove_item(potion)
	for player in party.players:
		battle.engine.kill(player)
	get_ui(battle).defend_button.pressed.emit()
	check(await wait_until(func(): return director.current_scene is GameOver and director.current_scene.title_button.visible, 20.0), "the party lost")
	var game_over := director.current_scene as GameOver
	check(game_over.retry_button.visible and game_over.retry_button.has_focus(), "the player can try again")
	game_over.retry_button.pressed.emit()
	check(await wait_until(func(): return find_battle() != null and get_ui(find_battle()).request != null, 20.0), "the battle starts again")
	battle = find_battle()
	if battle == null: return
	check(GameManager.party == party and party.players[0].is_alive() and party.players[0].current_hp >= hp - 60, "with the party as before")
	check_eq(party.inventory.get_amount(potion), count, "and its things")
	play_battle(battle)
	check(await wait_until(func(): return director.current_scene is Map3D and director.current_scene.is_inside_tree() and not SceneFlow.is_changing, 20.0), "winning goes back to the map")
	check(director.current_scene == map and GameManager.can_act, "the same one, where the player can walk")

func test_giving_up_after_a_defeat() -> void:
	if not await start_game(): return
	var settings := make_settings(1)
	settings.can_retry = false
	var battle := await start_battle(settings)
	if battle == null: return
	check(await wait_until(func(): return get_ui(battle).request != null, 20.0), "a turn of the party")
	for player in GameManager.party.players:
		battle.engine.kill(player)
	get_ui(battle).defend_button.pressed.emit()
	check(await wait_until(func(): return director.current_scene is GameOver and director.current_scene.title_button.visible, 20.0), "the party lost")
	check(not director.current_scene.retry_button.visible, "this battle can't be tried again")
	director.current_scene.title_button.pressed.emit()
	check(await wait_until(func(): return director.current_scene is TitleMenu and not SceneFlow.is_changing, 20.0), "the title opens")

func test_a_press_goes_on_with_the_messages() -> void:
	if not await start_game(): return
	Engine.time_scale = 1.0
	var battle := await start_battle(make_settings(1))
	if battle == null: return
	var ui := get_ui(battle)
	check(await wait_until(func(): return not UI.is_locked and ui.message_tween != null and ui.message_tween.is_running(), 20.0), "the names of the enemies")
	var tween := ui.message_tween
	press("action")
	check(not tween.is_running(), "it doesn't wait anymore")
	Engine.time_scale = 20.0
	play_battle(battle)
	check(await wait_until(func(): return find_battle() == null and not SceneFlow.is_changing, 20.0), "and the battle goes on")
