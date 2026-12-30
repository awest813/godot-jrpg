## The arena of the demo, from the stairs of the hall to the prize.
extends TestCase

const DEMO := "res://addons/godot_jrpg/demo/"

var director: Director
var map: Map3D
var party: Party
var speed: float

func before_each() -> void:
	speed = Engine.time_scale
	Engine.time_scale = 10.0
	BattleVictory.auto_time = 0.1
	GameManager.start_new_game()
	for switch_name: String in ["town/Events/Opening", "mission", "pit_welcome"]:
		GameManager.set_switch(switch_name)
	party = GameManager.party
	party.money = 1000

func after_each() -> void:
	BattleVictory.auto_time = 0.0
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
	return GameManager.game_state == GameManager.GameStates.MAP and not (map.get_node("Events/Dorrit") as MapEvent3D).is_running

## Everybody plays alone. With 1 HP they lose at once.
func prepare(level: int, is_weak: bool = false) -> void:
	for player in party.get_members():
		player.raise_to_level(level)
		player.fill_up()
		if is_weak:
			player.current_hp = 1
		var controller := PlayerNPCController.new()
		controller.brain = BrainDumb.new()
		player.controller = controller

func choose_rank() -> void:
	EventRunner.run_event(map.get_node("Events/Dorrit"))
	await read(func(): return MenuManager.stack and MenuManager.stack.back() is MenuArena)
	var menu := MenuManager.stack.back() as MenuArena
	(menu.list.get_child(0) as Button).pressed.emit()
	check(await wait_until(func(): return MenuManager.stack.back() is MenuAsk), "it asks first")
	(MenuManager.stack.back() as MenuAsk).close(0)

func test_the_stairs() -> void:
	await open("hall")
	map.player.global_position = map.get_node("Events/ToPit").global_position
	check(await wait_until(is_in.bind("pit")), "down")
	map = director.current_scene
	map.player.global_position = map.get_node("Events/ToHall").global_position
	check(await wait_until(is_in.bind("hall")), "and up")

func test_a_rank_is_won() -> void:
	await open("pit")
	prepare(15)
	await choose_rank()
	await read(func(): return GameManager.get_switch("arena/the_pit/1") and is_free(), 0, 60.0)
	check_eq(party.tokens, 40, "the tokens")
	check_eq(party.inventory.items.get(load(DEMO + "items/strong_tonic.tres"), 0) >= 1, true, "the prize")
	check(director.current_scene == map and map.is_inside_tree(), "back on the map")
	check(party.players.all(func(player: Player): return player.current_hp == player.get_max_hp()), "healed")

func test_losing_is_not_the_end() -> void:
	await open("pit")
	prepare(1, true)
	await choose_rank()
	await read(func(): return party.money < 1000 and is_free(), 0, 60.0)
	check(not GameManager.get_switch("arena/the_pit/1") and party.tokens == 0, "nothing was won")
	check(director.current_scene == map and map.is_inside_tree(), "no game over")
	check(party.players.all(func(player: Player): return player.is_alive() and player.current_hp == player.get_max_hp()), "healed")

func test_the_party_can_give_up() -> void:
	await open("pit")
	prepare(15)
	await choose_rank()
	await read(func(): return party.money != 1000 and is_free(), 1, 60.0)
	check(not GameManager.get_switch("arena/the_pit/1"), "that is no victory")
