## The part of the editor of people that doesn't need the editor.
extends TestCase

func make_day(hours: Array) -> Array:
	return JRPGPeople.make_routines(hours.map(func(hour: int): return JRPGPeople.make_routine(hour)))

func test_the_parts_of_the_day() -> void:
	var routines := make_day([20, 7])
	var blocks := JRPGPeople.get_blocks(routines)
	check_eq(blocks.map(func(block: Dictionary): return [block.index, block.from, block.to]), [[0, 0, 7], [1, 7, 20], [0, 20, 24]], "one goes through midnight")
	check_eq(JRPGPeople.get_blocks(make_day([0])).size(), 1, "the whole day")
	check_eq(JRPGPeople.get_blocks([]).size(), 0, "nothing")
	check_eq(JRPGPeople.get_blocks([null] + routines).size(), 3, "an empty place doesn't matter")

func test_the_editor_and_the_game_agree() -> void:
	var npc := NPC3D.new()
	npc.routines.assign(make_day([17, 6, 12]))
	for hour in 24:
		GameManager.clock.set_time(hour)
		check(npc.get_routine() == npc.routines[JRPGPeople.get_index_at(npc.routines, hour)], "at %d" % hour)
	npc.free()
	GameManager.start_new_game()

func test_hours_do_not_pass_over_others() -> void:
	var routines := make_day([20, 7, 12])
	check_eq(JRPGPeople.clamp_hour(routines, 2, 22), 19, "before the next one")
	check_eq(JRPGPeople.clamp_hour(routines, 2, 3), 8, "after the one before")
	check_eq(JRPGPeople.clamp_hour(routines, 0, 30), 23, "in the day")
	check_eq(JRPGPeople.get_free_hour(routines, 7), 8, "the next free hour")
	check_eq(JRPGPeople.get_free_hour(make_day(range(24)), 7), -1, "a full day")

func test_a_change_does_not_touch_who_shares_it() -> void:
	var routines := make_day([7, 20])
	var changed := JRPGPeople.with_change(routines, 1, &"is_inside", true)
	check(changed[1].is_inside and not routines[1].is_inside, "a copy")
	check(changed[0] == routines[0], "the others are the same")
	var npc := NPC3D.new()
	npc.routines = changed
	check_eq(npc.routines.size(), 2, "a person takes them")
	npc.free()

func test_jobs_work_in_the_game() -> void:
	GameManager.start_new_game()
	var quest: Quest = load(JRPGLibrary.find_resources(&"Quest")[0])
	var giver: CommandIf = JRPGPeople.make_quest_giver(quest)[0]
	check(giver.condition.is_met(), "the quest is new")
	var start: CommandQuest = giver.then.commands[1]
	check_eq([start.quest, start.action], [quest, CommandQuest.Action.START], "starts it")
	GameManager.quests.start(quest)
	check(not giver.condition.is_met(), "it was started")
	var later: CommandIf = giver.otherwise.commands[0]
	check(not later.condition.is_met() and later.then and later.otherwise, "it isn't done")
	var inn: CommandStayAtInn = JRPGPeople.make_innkeeper()[0]
	check_eq(inn.wakes_at, 7, "an inn")
	GameManager.start_new_game()

func test_places_of_the_map() -> void:
	var map := (load("res://addons/godot_jrpg/demo/maps/town.tscn") as PackedScene).instantiate()
	var names := JRPGPeople.find_all(map).map(func(person: Node): return String(person.name))
	check("Merchant" in names and not "Chest" in names, "only the people")
	var merchant := map.get_node("Events/Merchant")
	check(JRPGPeople.get_visual(merchant) != null and &"item" in JRPGPeople.get_gestures(merchant), "the gestures of the model")
	check(not &"walk" in JRPGPeople.get_gestures(merchant), "walking is not a gesture")
	check_eq(JRPGPeople.get_free_name(map, "Round"), "Round5", "a free name")
	check_eq(JRPGPeople.describe_routine(merchant, merchant.routines[1]), "Inside, WestDoor", "a description")
	map.free()
