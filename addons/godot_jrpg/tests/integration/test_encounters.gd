## Random battles and the quests of the demo, on the road.
extends TestCase

var director: Director
var map: Map3D

func before_each() -> void:
	director = (load("res://addons/godot_jrpg/nodes/director/director.tscn") as PackedScene).instantiate()
	director.splash_screen = load("res://addons/godot_jrpg/demo/maps/road.tscn")
	GameManager.start_new_game()
	add_child(director)
	await wait_until(func(): return director.current_scene is Map3D and not SceneFlow.is_changing)
	map = director.current_scene
	for event in map.find_children("*", "Encounter3D", true, false):
		event.free()

func after_each() -> void:
	Input.action_release("up")
	Engine.time_scale = 1.0
	director.queue_free()
	await director.tree_exited
	GameManager.start_new_game()

func wait_until(condition: Callable, seconds: float = 10.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call():
		if Time.get_ticks_msec() > end:
			return false
		await get_tree().create_timer(0.02).timeout
	return true

func go_to(position: Vector3) -> void:
	map.player.global_position = position
	for i in 4:
		await get_tree().physics_frame

func make_table(distance: float = 10.0) -> EncounterTable:
	var table := EncounterTable.new()
	table.average_distance = distance
	for path: String in ["grass_1", "road_1"]:
		var entry := EncounterEntry.new()
		entry.battle = load("res://addons/godot_jrpg/demo/battle/%s.tres" % path)
		table.entries.append(entry)
	return table

func test_only_the_tall_grass_has_battles() -> void:
	await go_to(Vector3(0, 0, 36))
	check(map.random_encounters.get_table() == null, "the road is safe")
	await go_to(Vector3(5, 0, 30))
	check(map.random_encounters.get_table() != null, "the grass isn't")

func test_a_zone_without_battles_is_safe() -> void:
	map.encounters = make_table()
	await go_to(Vector3(0, 0, 36))
	check_eq(map.random_encounters.get_table(), map.encounters, "the battles of the map")
	var zone := map.get_node("TallGrass1") as EncounterZone3D
	zone.encounters = null
	await go_to(Vector3(5, 0, 30))
	check(map.random_encounters.get_table() == null, "nothing in the zone")

func test_walking_starts_a_battle_and_comes_back() -> void:
	map.encounters = make_table(5.0)
	var steps := GameManager.steps_walked
	var skeleton: Enemy = load("res://addons/godot_jrpg/demo/actors/enemies/skeleton.tres")
	var hunt := Quest.new()
	hunt.steps = [QuestStep.new(), QuestStep.new()]
	hunt.steps[0].enemy = skeleton
	GameManager.quests.start(hunt)
	for player in GameManager.party.players:
		player.controller = PlayerNPCController.new()
		player.controller.brain = BrainDumb.new()
		player.stats.attack.level_growth_value = 5000
	# With its real speed, the battle would take a minute.
	Engine.time_scale = 4.0
	Input.action_press("up")
	check(await wait_until(func(): return GameManager.game_state in [GameManager.GameStates.BATTLE, GameManager.GameStates.BATTLE_ACT]), "a battle starts")
	Input.action_release("up")
	check(await wait_until(func(): return Audio.music == Audio.sounds.battle_music), "with its music")
	check(await wait_until(func(): return GameManager.game_state == GameManager.GameStates.MAP and map.is_inside_tree() and not SceneFlow.is_changing, 40.0), "the battle ends on the map")
	check_eq(GameManager.quests.get_step_number(hunt), 2, "the victory counts for the hunt")
	check_eq(Audio.music, map.music, "the music of the map is back")
	check_eq(Audio.ambience, map.ambience, "and the sound of the place")
	check(GameManager.steps_walked > steps, "the steps are counted")
	check_near(map.random_encounters.danger, 0.0, "the danger starts again", 0.05)

func test_distance_between_battles() -> void:
	var encounters := map.random_encounters
	encounters.rng.seed = 5
	var goals: Array = range(200).map(func(_i: int) -> float:
		encounters.reset()
		return encounters.goal)
	check(goals.min() >= EncounterTable.SHORTEST and goals.max() <= 1.5, "never too soon or too late")
	check_near(goals.reduce(func(sum: float, goal: float): return sum + goal) / 200.0, 1.0, "the average", 0.06)

func test_weights_and_conditions() -> void:
	var table := make_table()
	table.entries[0].weight = 30.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var first: int = 0
	for i in 400:
		first += int(table.pick(rng) == table.entries[0].battle)
	check_near(first, 300, "three of four", 30)
	var condition := ConditionSwitch.new()
	condition.switch_name = "awake"
	table.entries[0].condition = condition
	check_eq(table.get_possible(), [table.entries[1]] as Array[EncounterEntry], "one is asleep")
	table.condition = condition
	check(table.pick(rng) == null, "all of them are")

func test_the_charm_halves_the_danger() -> void:
	map.encounters = make_table(100.0)
	await go_to(Vector3(0, 0, 36))
	map.random_encounters.reset()
	map.random_encounters._on_player_walked(10.0)
	var normal := map.random_encounters.danger
	var charm: Accessory = load("res://addons/godot_jrpg/demo/items/quiet_charm.tres")
	for player in GameManager.party.players:
		player.change_equipment(player.equip.get_slot_for(charm), charm)
	map.random_encounters.reset()
	map.random_encounters._on_player_walked(10.0)
	check_near(map.random_encounters.danger, normal / 2.0, "half, however many wear it", 0.001)

func test_news_are_shown_on_the_map() -> void:
	var notice := map.get_node("UI/QuestNotice") as QuestNotice
	check(not notice.visible, "nothing to tell")
	var quest: Quest = load("res://addons/godot_jrpg/demo/quests/quiet_nights.tres")
	GameManager.change_game_state(GameManager.GameStates.DIALOGUE)
	GameManager.quests.start(quest)
	await get_tree().create_timer(0.1).timeout
	check(not notice.visible, "not during a dialogue")
	GameManager.get_back_to_last_game_state()
	check(await wait_until(func(): return notice.visible, 2.0), "it is shown")
	check(notice.title.text.contains("Quiet Nights") and notice.text.text.contains("0/5"), "what it says")
	check(GameManager.quests.news.is_empty(), "only once")
	var menu := Control.new()
	get_tree().root.add_child(menu)
	MenuManager.register_menu(menu)
	await get_tree().create_timer(0.1).timeout
	check(not notice.visible, "a menu hides it")
	MenuManager.unregister_menu(menu)
	menu.queue_free()
	check(await wait_until(func(): return notice.visible, 2.0), "and it goes on afterwards")

func test_surprises_in_random_battles() -> void:
	var table := make_table()
	table.party_first_chance = 0.5
	table.enemies_first_chance = 0.25
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var counts := {BattleEngine.Opening.NORMAL: 0, BattleEngine.Opening.PARTY_FIRST: 0, BattleEngine.Opening.ENEMIES_FIRST: 0}
	for i in 400:
		counts[table.pick_opening(rng)] += 1
	check_near(counts[BattleEngine.Opening.PARTY_FIRST], 200, "half", 30)
	check_near(counts[BattleEngine.Opening.ENEMIES_FIRST], 100, "a quarter", 30)
