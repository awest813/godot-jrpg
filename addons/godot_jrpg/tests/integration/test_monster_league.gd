## The monsters of the demo: beaten on the map, recruited, chosen for the team, and sent to the Bone League.
extends TestCase

const DEMO := "res://addons/godot_jrpg/demo/"

var director: Director
var map: Map3D
var party: Party
var speed: float

func before_each() -> void:
	speed = Engine.time_scale
	Engine.time_scale = 10.0
	GameManager.start_new_game()
	for switch_name: String in ["town/Events/Opening", "mission", "pit_welcome"]:
		GameManager.set_switch(switch_name)
	party = GameManager.party
	party.money = 1000

func after_each() -> void:
	for balloon in get_tree().root.find_children("*", "DialogueBalloon", true, false):
		balloon.free()
	for menu in MenuManager.stack.duplicate():
		if is_instance_valid(menu):
			menu.queue_free()
	director.queue_free()
	await director.tree_exited
	GameManager.start_new_game()
	Engine.time_scale = speed

func open(map_name: String) -> void:
	director = (load("res://addons/godot_jrpg/nodes/director/director.tscn") as PackedScene).instantiate()
	director.splash_screen = load(DEMO + "maps/%s.tscn" % map_name)
	add_child(director)
	await wait_until(func(): return director.current_scene is Map3D and not SceneFlow.is_changing)
	map = director.current_scene

func is_in(map_name: String) -> bool:
	return director.current_scene is Map3D and director.current_scene.scene_file_path.ends_with(map_name + ".tscn") and not SceneFlow.is_changing

## Reads the texts and takes an answer when there is a question, until something is true.
func read(until: Callable, answer: int = 0, time: float = 20.0) -> void:
	check(await wait_until(func():
		for balloon: DialogueBalloon in get_tree().root.find_children("*", "DialogueBalloon", true, false):
			if balloon.line == null or balloon.is_queued_for_deletion():
				continue
			if balloon.responses.is_visible_in_tree():
				(balloon.responses.get_child(answer) as Button).pressed.emit()
			elif balloon.is_waiting():
				balloon.go_to_next()
			else:
				balloon.dialogue_label.skip_typing()
		return until.call(), time), "it goes on")

func is_free() -> bool:
	return GameManager.game_state == GameManager.GameStates.MAP and EventRunner.current_event == null and not SceneFlow.is_changing

## Everybody plays alone.
func prepare(level: int) -> void:
	for player in party.get_members():
		player.raise_to_level(level)
		player.fill_up()
		var controller := PlayerNPCController.new()
		controller.brain = BrainDumb.new()
		player.controller = controller

func get_menu(type: Script) -> Control:
	return MenuManager.stack.back() if MenuManager.stack and is_instance_of(MenuManager.stack.back(), type) else null

func test_a_beaten_monster_joins() -> void:
	await open("kingdom")
	var pickles := map.get_node("Events/Pickles") as Encounter3D
	check(not pickles.is_present, "nobody wants them before meeting Fenn")
	GameManager.set_switch("met_fenn")
	check(pickles.is_present, "now it is there")
	prepare(12)
	EventRunner.run_event(pickles)
	await read(is_free, 1, 40.0)
	check(not GameManager.monster_team.has("pickles") and pickles.is_present, "not now, so it stays")
	EventRunner.run_event(pickles)
	await read(is_free, 0, 40.0)
	check(GameManager.monster_team.has("pickles") and not pickles.is_present, "it came along")
	check_eq(GameManager.monsters.get_beaten("bone_thief"), 2, "for the book it is one of its kind")

func test_the_league() -> void:
	await open("pit")
	var xp := party.players[0].xp
	EventRunner.run_event(map.get_node("Events/Fenn"))
	await read(func(): return get_menu(MenuArena) != null)
	var team: MonsterTeam = GameManager.monster_team
	check(team.has("rattles") and GameManager.get_switch("met_fenn"), "the first one is a present")
	for title: String in ["biscuit", "gravel", "mumbles"]:
		team.recruit(load(DEMO + "monsters/%s.tres" % title))
	var arena := get_menu(MenuArena) as MenuArena
	arena.team_row.pressed.emit()
	await wait_until(func(): return get_menu(MenuMonsterTeam) != null)
	var menu := get_menu(MenuMonsterTeam) as MenuMonsterTeam
	menu.rows[team.find("mumbles")].pressed.emit()
	check(menu.message.text != "" and team.fighters.size() == 3, "the team is full")
	menu.rows[team.find("rattles")].pressed.emit()
	menu.rows[team.find("mumbles")].pressed.emit()
	check_eq((menu.rows[team.find("mumbles")].get_node("Price") as Label).text, "3", "the last place")
	menu.queue_free()
	await wait_until(func(): return get_menu(MenuArena) != null)
	(arena.list.get_child(0) as Button).pressed.emit()
	check(await wait_until(func(): return get_menu(MenuAsk) != null), "it asks first")
	(get_menu(MenuAsk) as MenuAsk).close(0)
	party.players[0].current_hp = 7
	await read(func(): return GameManager.get_switch("arena/bone_league/1") and is_free(), 0, 60.0)
	check_eq([party.money, party.tokens], [1100, 20], "the prize is for the party")
	check_eq([party.players[0].current_hp, party.players[0].xp], [7, xp], "who only watched")
	check_eq([team.get_wins("gravel"), team.get_level("gravel"), team.get_wins("rattles")], [2, 2, 0], "two rounds")

func test_the_monsters_can_lose() -> void:
	await open("pit")
	GameManager.monster_team.recruit(load(DEMO + "monsters/rattles.tres"))
	GameManager.set_switch("met_fenn")
	GameManager.set_switch("arena/bone_league/1")
	EventRunner.run_event(map.get_node("Events/Fenn"))
	await read(func(): return get_menu(MenuArena) != null)
	(get_menu(MenuArena) as MenuArena).list.get_child(1).pressed.emit()
	await wait_until(func(): return get_menu(MenuAsk) != null)
	(get_menu(MenuAsk) as MenuAsk).close(0)
	await read(func(): return party.money == 970 and is_free(), 0, 60.0)
	check(not GameManager.get_switch("arena/bone_league/2"), "one against three")
	check(director.current_scene == map and map.is_inside_tree(), "no game over")
	check_eq(GameManager.monster_team.fighters.size(), 1, "it is still there")
