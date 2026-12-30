## The hall of the demo: its door, its people and its games, with the buttons that a player uses.
extends TestCase

const DEMO := "res://addons/godot_jrpg/demo/"

var director: Director
var map: Map3D
var party: Party

func before_each() -> void:
	Engine.time_scale = 10.0
	GameManager.start_new_game()
	for switch_name: String in ["town/Events/Opening", "mission"]:
		GameManager.set_switch(switch_name)
	GameManager.clock.set_time(10.0)
	party = GameManager.party

func after_each() -> void:
	for balloon in get_tree().root.find_children("*", "DialogueBalloon", true, false):
		balloon.free()
	for menu in MenuManager.stack.duplicate():
		if is_instance_valid(menu):
			menu.queue_free()
	director.queue_free()
	await director.tree_exited
	GameManager.start_new_game()

func open(map_name: String) -> void:
	director = (load("res://addons/godot_jrpg/nodes/director/director.tscn") as PackedScene).instantiate()
	director.splash_screen = load(DEMO + "maps/%s.tscn" % map_name)
	add_child(director)
	await wait_until(func(): return director.current_scene is Map3D and not SceneFlow.is_changing)
	map = director.current_scene

func get_menu(kind: Script) -> Control:
	check(await wait_until(func(): return MenuManager.stack and is_instance_of(MenuManager.stack.back(), kind)), "the menu opens")
	return MenuManager.stack.back() if MenuManager.stack else null

## Goes through the texts and takes the first answer, until something is true.
func read(until: Callable) -> void:
	check(await wait_until(func():
		for balloon: DialogueBalloon in get_tree().root.find_children("*", "DialogueBalloon", true, false):
			if balloon.line == null or balloon.is_queued_for_deletion():
				continue
			if balloon.responses.is_visible_in_tree():
				(balloon.responses.get_child(0) as Button).pressed.emit()
			elif balloon.is_waiting():
				balloon.go_to_next()
			else:
				balloon.dialogue_label.skip_typing()
		return until.call()), "the talk goes on")

func is_free() -> bool:
	return GameManager.game_state == GameManager.GameStates.MAP and not map.get_node("Events").get_children().any(func(event: MapEvent3D): return event.is_running)

func test_in_and_out() -> void:
	await open("town")
	map.player.global_position = map.get_node("Events/ToHall").global_position
	check(await wait_until(func(): return director.current_scene is Map3D and director.current_scene.scene_file_path.ends_with("hall.tscn") and not SceneFlow.is_changing), "the door leads there")
	map = director.current_scene
	await get_tree().create_timer(3.0).timeout
	check(absf(map.player.global_position.y) < 0.2, "there is a floor")
	map.player.global_position = map.get_node("Events/ToTown").global_position
	check(await wait_until(func(): return director.current_scene is Map3D and director.current_scene.scene_file_path.ends_with("town.tscn") and not SceneFlow.is_changing), "and back")
	map = director.current_scene
	check(map.player.global_position.distance_to((map.find_child("FromHall") as Marker3D).global_position) < 1.0, "in front of the door")

func test_the_first_tokens_are_a_present() -> void:
	await open("hall")
	party.money = 120
	EventRunner.run_event(map.get_node("Events/Nell"))
	await read(func(): return party.tokens == 20 and is_free())
	check_eq(party.money, 120, "for nothing")
	EventRunner.run_event(map.get_node("Events/Nell"))
	await read(func(): return party.tokens == 30 and is_free())
	check_eq(party.money, 20, "the next ones are not")

func test_a_machine() -> void:
	await open("hall")
	party.tokens = 0
	EventRunner.run_event(map.get_node("Events/Machine1"))
	await read(is_free)
	check(MenuManager.stack.is_empty(), "nobody plays without tokens")
	party.tokens = 7
	EventRunner.run_event(map.get_node("Events/Machine1"))
	var menu := await get_menu(MenuSlots) as MenuSlots
	if menu == null: return
	menu.bets.get_child(2).pressed.emit()
	check_eq(party.tokens, 2, "five lines are paid")
	check(menu.handle_back(), "nobody leaves while it turns")
	var result := menu.spin
	check(await wait_until(func(): return not menu.is_spinning), "the reels stop alone")
	check_eq(party.tokens, 2 + result.prize, "the prize")
	for i in menu.reels.size():
		check_eq(roundi(menu.reels[i].place), result.stops[i], "reel %d shows what came" % i)
	party.tokens = 0
	menu.bets.get_child(0).pressed.emit()
	check(not menu.is_spinning and party.tokens == 0, "no tokens, no turn")
	check(not menu.handle_back(), "now they can leave")

func test_the_poker_table() -> void:
	await open("hall")
	party.tokens = 20
	EventRunner.run_event(map.get_node("Events/PokerTable"))
	var menu := await get_menu(MenuPoker) as MenuPoker
	if menu == null: return
	menu.start(5)
	check(await wait_until(func(): return menu.play.phase == PokerGame.Phase.CHANGE and not menu.is_busy and menu.buttons.get_child_count() == 1), "five cards")
	check(menu.handle_back(), "nobody leaves in the middle")
	# Three fives, whatever came.
	menu.play.cards = [12, 13, 14, 0, 21]
	for i in 5:
		menu._on_card_pressed(i)
	menu.change()
	check(await wait_until(func(): return menu.play.phase == PokerGame.Phase.WON and menu.buttons.get_child_count() == 2), "a prize, and a question")
	check_eq([menu.play.pot, party.tokens], [10, 15], "not taken yet")
	menu.queue_free()
	await menu.tree_exited
	check_eq(party.tokens, 25, "a prize is never lost")
