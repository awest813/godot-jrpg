## The campfire and the statue of the demo's road.
extends TestCase

const ROAD := "res://addons/godot_jrpg/demo/maps/road.tscn"

var director: Director
var map: Map3D
var is_done: bool = false

func before_each() -> void:
	Engine.time_scale = 10.0
	is_done = false
	GameManager.start_new_game()
	director = (load("res://addons/godot_jrpg/nodes/director/director.tscn") as PackedScene).instantiate()
	director.splash_screen = load(ROAD)
	add_child(director)
	await wait_until(func(): return director.current_scene is Map3D and not SceneFlow.is_changing)
	map = director.current_scene

func after_each() -> void:
	for balloon in get_tree().root.find_children("*", "DialogueBalloon", true, false):
		balloon.free()
	for menu in MenuManager.stack.duplicate():
		if is_instance_valid(menu):
			menu.queue_free()
	director.queue_free()
	await director.tree_exited
	GameManager.start_new_game()

func run_event(event_name: String) -> void:
	is_done = false
	await EventRunner.run_event(map.get_node("Events/" + event_name))
	is_done = true

func get_balloon() -> DialogueBalloon:
	var found := get_tree().root.find_children("*", "DialogueBalloon", true, false)
	return found[0] if found else null

## The answers on the screen, once there are some.
func get_answers() -> Array:
	check(await wait_until(func(): return get_balloon() and get_balloon().responses.is_visible_in_tree() and get_balloon().line), "it asks")
	return get_balloon().responses.get_children().map(func(button: Button): return button.text)

func answer(text: String) -> void:
	var answers := await get_answers()
	check(answers.has(text), "%s is in %s" % [text, answers])
	if answers.has(text):
		var balloon := get_balloon()
		var id := balloon.get_instance_id()
		balloon.responses.get_child(answers.find(text)).pressed.emit()
		await wait_until(func(): return not is_instance_id_valid(id))

## Goes through the texts until something else happens.
func read(until: Callable) -> void:
	check(await wait_until(func():
		var balloon := get_balloon()
		if balloon and balloon.is_waiting():
			balloon.go_to_next()
		elif balloon and balloon.line:
			balloon.dialogue_label.skip_typing()
		return until.call(), 30.0), "the texts end")

func test_a_night_at_the_camp() -> void:
	var members := GameManager.party.get_members()
	members[0].current_hp = 1
	members[3].current_hp = 1
	GameManager.clock.set_time(21.0, 1)
	run_event("Campfire")
	await get_answers()
	check_eq(map.stand_ins.keys(), members, "everybody sits, also the reserve")
	var body := map.stand_ins[members[0]]
	check_eq(body.animation_player.current_animation, "sit", "on the floor")
	check(body.global_position.distance_to(map.get_node("Events/Campfire/Seats/Seat1").global_position) < 0.3, "in their place")
	check(not map.player.visible and map.scene_camera.is_active, "the player is not there twice")
	await answer("Rest until morning")
	await read(func(): return is_done)
	check_eq([GameManager.clock.day, GameManager.clock.get_hour()], [2, 7], "the next morning")
	check(members.all(func(member: Player): return member.current_hp == member.get_max_hp()), "healed")
	check(map.player.visible and map.stand_ins.is_empty() and not map.has_node("CampScene"), "they stand again")
	check(GameManager.can_act, "the player can move")

func test_talking_and_leaving() -> void:
	GameManager.party.players[0].current_hp = 1
	run_event("Campfire")
	await answer("Talk (something new)")
	await wait_until(func(): return get_balloon() and get_balloon().line)
	check_eq(get_balloon().line.character, "Wren", "the talks of the camp go first")
	var wren := map.stand_ins[GameManager.party.get_members()[3]]
	check_eq(get_balloon().find_body(GameManager.party.get_members()[3]), wren, "the one who sits is the one who talks")
	await CharacterMover.play(wren, &"item")
	check(await wait_until(func(): return wren.animation_player.current_animation == "sit"), "sits again after a gesture")
	await read(func(): return get_balloon() and get_balloon().line and get_balloon().line.responses)
	check(GameManager.get_switch((load("res://addons/godot_jrpg/demo/dialogues/party_talks_camp.tres") as PartyTalkList).talks[0].get_switch_name()), "it was said")
	await answer("Leave")
	await wait_until(func(): return is_done)
	check_eq(GameManager.party.players[0].current_hp, 1, "without sleeping")
	check(map.player.visible and GameManager.can_act, "the player can move")

func test_what_a_camp_offers() -> void:
	var command := CommandCamp.new()
	var get_texts := func(): return command.get_options(null, null, null).map(func(option: CommandCamp.Option): return option.text)
	GameManager.party.recipes.clear()
	check_eq(get_texts.call().slice(0, 2), ["Rest until morning", "Rest until evening"], "two hours")
	check(not get_texts.call().has("Mix ingredients"), "nothing to mix")
	GameManager.party.recipes.append(load("res://addons/godot_jrpg/demo/recipes/tonic.tres"))
	check(get_texts.call().has("Mix ingredients"), "a recipe")
	command.can_mix = false
	command.morning = -1
	command.evening = -1
	check_eq(get_texts.call().front(), "Rest", "the time stays")
	check(not get_texts.call().has("Mix ingredients"), "not here")
	check(not get_texts.call().has("Cook"), "nothing to cook")
	GameManager.party.recipes.append(load("res://addons/godot_jrpg/demo/recipes/grilled_fish.tres"))
	check(get_texts.call().has("Cook"), "a meal")
	command.can_cook = false
	check(not get_texts.call().has("Cook"), "no pan")

func test_mixing_at_the_camp() -> void:
	GameManager.party.recipes.assign([load("res://addons/godot_jrpg/demo/recipes/tonic.tres")])
	run_event("Campfire")
	await answer("Mix ingredients")
	check(await wait_until(func(): return MenuManager.stack and MenuManager.stack.back() is MenuMixing), "the menu opens")
	MenuManager.stack.back().queue_free()
	await answer("Leave")
	check(await wait_until(func(): return is_done), "and they are back at the fire")

func test_the_statue_gives_the_points_back() -> void:
	var members := GameManager.party.get_members()
	run_event("Statue")
	await answer("Take skill points back")
	await read(func(): return is_done)
	members[0].raise_to_level(5)
	members[1].raise_to_level(5)
	var points := members[0].get_skill_points()
	for member in [members[0], members[1]]:
		member.learn_panel(member.skill_board.panels[0])
	run_event("Statue")
	await answer("Take skill points back")
	check_eq(await get_answers(), [members[0].name, members[1].name, "Nobody"], "only the ones who learned something")
	await answer(members[0].name)
	await read(func(): return is_done)
	check_eq([members[0].learned_panels.size(), members[0].get_skill_points()], [0, points], "all of them")
	check_eq(members[1].learned_panels.size(), 1, "not the others")

func test_the_statue_saves() -> void:
	run_event("Statue")
	await answer("Save the game")
	check(await wait_until(func(): return MenuManager.stack and MenuManager.stack.back() is MenuSave), "the save menu")
	MenuManager.stack.back().queue_free()
	check(await wait_until(func(): return is_done), "it ends")

func test_sitting_with_someone() -> void:
	var bonds: BondLog = GameManager.bonds
	var flowers: Item = load("res://addons/godot_jrpg/demo/items/wildflowers.tres")
	var cake: Item = load("res://addons/godot_jrpg/demo/items/honey_cake.tres")
	var lyra: Player = GameManager.party.players[2]
	var mp := lyra.get_max_mp()
	GameManager.party.inventory.add_item(flowers)
	GameManager.party.inventory.add_item(cake)
	run_event("Campfire")
	await answer("Sit with someone")
	await answer("Lyra")
	check(not (await get_answers()).has("What is on your mind?"), "she has nothing to say yet")
	await answer("I have something for you.")
	await answer("Wildflowers")
	var is_asking := func(): return get_balloon() and get_balloon().line and get_balloon().line.responses
	await read(is_asking)
	check_eq(bonds.get_points("lyra"), 6, "her points wait for the scene")
	check_eq(GameManager.party.inventory.get_amount(flowers), 0, "the flowers are hers")
	check((await get_answers()).has("(Another gift can wait until tomorrow.)"), "one gift for each day")
	await answer("What is on your mind?")
	await read(is_asking)
	check_eq(bonds.get_level("lyra"), 1, "friends")
	check_eq(lyra.get_max_mp(), mp + 10, "the bond gives something")
	check(not (await get_answers()).any(func(text: String): return text.begins_with("There's")), "it is too soon for more")
	bonds.raise("lyra")
	bonds.raise("lyra")
	await answer("See you later.")
	await answer("Sit with someone")
	await answer("Lyra")
	await answer("There's something I want to tell you.")
	await read(is_asking)
	check(bonds.is_sweetheart("lyra"), "together")
	check_eq(lyra.get_hp_regen(), 3, "both of them")
	check_eq(GameManager.party.players[0].get_hp_regen(), 3, "have it")
	await answer("See you later.")
	await answer("Leave")
	await wait_until(func(): return is_done)
	check(GameManager.can_act, "the player can move")
