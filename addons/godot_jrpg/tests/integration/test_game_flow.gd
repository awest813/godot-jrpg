## Plays the game through its real scenes: splash, title, map, battle, map, save and load.
extends TestCase

const DIRECTOR := "uid://idk622o1a4ry"
const PATH := "user://tests/flow.tres"

var signals: BattleSignals = preload("uid://creqo0s1k7tlr")
var director: Director

func before_each() -> void:
	Engine.time_scale = 20.0
	GameManager.start_new_game()

func after_each() -> void:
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
	if not await wait_until(func(): return director.current_scene is Map):
		check(false, "the first map opens")
		return false
	return true

func make_settings(enemy_count: int) -> BattleSettings:
	var settings := (load("uid://caggj6rpows4p") as BattleSettings).duplicate() as BattleSettings
	var enemies: Array[EnemySettings] = []
	for i in enemy_count:
		enemies.append(settings.enemies[0])
	settings.enemies = enemies
	return settings

func start_battle(settings: BattleSettings) -> BattleEngine:
	var bus := director.current_scene.get_node("Events/Battle/EventBus")
	bus.battle_settings = settings
	(director.current_scene.get_node("Events/Battle") as Node).fire_event()
	await wait_until(func(): return find_engine() != null)
	var engine := find_engine()
	check(engine != null, "the battle starts")
	return engine

func find_engine() -> BattleEngine:
	for child in director.get_children():
		if child is Battle and not child.is_queued_for_deletion():
			return child.get_node("BattleEngine")
	return null

## Plays the battle with the same signals the menus emit: every player attacks the first enemy alive.
func play_battle(engine: BattleEngine) -> void:
	BattleInputStartBattle.new().resolve(engine)
	while is_instance_valid(engine):
		var phase := engine.current_phase
		if phase is BattlePhaseSelection:
			signals.fight_button_up.emit()
		elif phase is BattlePhasePlayers:
			signals.player_selected.emit(engine.current_player)
		elif phase is BattlePhaseFight:
			signals.attack_button_up.emit()
		elif phase is BattlePhaseAttackTarget:
			signals.enemy_button_up.emit(engine.get_first_alive_enemy())
		await get_tree().create_timer(0.02, true, false, true).timeout

func test_battle_uses_its_settings_and_returns_to_the_map() -> void:
	if not await start_game(): return
	var map := director.current_scene
	for i in 2:
		var money := GameManager.party.money
		var xp := GameManager.party.players[0].xp
		var level := GameManager.party.players[0].level
		var engine := await start_battle(make_settings(i + 1))
		if engine == null: return
		check_eq(engine.enemies.size(), i + 1, "enemies in battle %d" % (i + 1))
		check(not GameManager.can_act, "the map player can not act during a battle")
		play_battle(engine)
		check(await wait_until(func(): return map.is_inside_tree(), 20.0), "the map returns after battle %d" % (i + 1))
		check(GameManager.can_open_menu and GameManager.can_act, "the player can act and open the menu")
		check(GameManager.party.money >= money, "money was kept")
		check(GameManager.party.players[0].xp > xp or GameManager.party.players[0].level > level, "XP was earned")
		check(find_engine() == null, "the battle is gone")

func test_progress_survives_save_and_load() -> void:
	if not await start_game(): return
	var engine := await start_battle(make_settings(1))
	if engine == null: return
	var map := director.current_scene
	play_battle(engine)
	check(await wait_until(func(): return map.is_inside_tree(), 20.0), "the map returns")
	GameManager.party.money = 4321
	GameManager.party.players[0].current_hp = 77
	map.get_node("MapPlayer" if map.has_node("MapPlayer") else map.get_children().back().get_path()).position = Vector2(96, 160)
	GameManager.save_game(PATH)

	GameManager.start_new_game()
	check(GameManager.party.money != 4321, "a new game starts over")
	check(GameManager.load_game(PATH), "the save loads")
	check(director.current_scene != map and director.current_scene is Map, "the saved map was opened inside the Director")
	check_eq(GameManager.party.money, 4321, "money")
	check_eq(GameManager.party.players[0].current_hp, 77, "HP")
	var players := director.current_scene.find_children("*", "MapPlayer", true, false)
	check_eq(players[0].position if players else null, Vector2(96, 160), "position")

func test_defeat_removes_the_battle() -> void:
	if not await start_game(): return
	var engine := await start_battle(make_settings(1))
	if engine == null: return
	for player in GameManager.party.players:
		player.current_hp = 0
	play_battle(engine)
	check(await wait_until(func(): return director.current_scene is GameOver, 20.0), "the game over screen opens")
	check(await wait_until(func(): return find_engine() == null, 2.0), "the battle is gone")

func test_skill_without_mp_is_refused() -> void:
	if not await start_game(): return
	var engine := await start_battle(make_settings(1))
	if engine == null: return
	engine.current_battler = engine.players[0]
	engine.players[0].current_mp = 0
	var phase := engine.current_phase
	var skill := load("uid://kfjt3gjup8dd") as Skill
	check(skill.mp_cost > 0, "the skill costs MP")
	signals.skill_clicked.emit(skill)
	check_eq(engine.current_phase, phase, "phase after choosing a skill without MP")
