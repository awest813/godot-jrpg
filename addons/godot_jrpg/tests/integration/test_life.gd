## Forging, cooking, fishing and going out, in the maps of the demo.
extends TestCase

const DEMO := "res://addons/godot_jrpg/demo/"

var director: Director
var map: Map3D
var is_done: bool = false

func before_each() -> void:
	Engine.time_scale = 10.0
	is_done = false
	GameManager.start_new_game()
	for switch_name: String in ["town/Events/Opening", "mission"]:
		GameManager.set_switch(switch_name)
	GameManager.clock.set_time(10.0)

func after_each() -> void:
	Input.action_release("ui_accept")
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

func run_event(event_name: String) -> void:
	is_done = false
	await EventRunner.run_event(map.get_node("Events/" + event_name))
	is_done = true

func run_command(command: Command) -> void:
	is_done = false
	await command.execute(CommandContext.new(null, map))
	is_done = true

func get_item(file: String) -> Stuff:
	return load(DEMO + "items/%s.tres" % file)

## The menu on top, once it is of this kind.
func get_menu(kind: Script) -> Control:
	check(await wait_until(func(): return MenuManager.stack and is_instance_of(MenuManager.stack.back(), kind)), "the menu opens")
	return MenuManager.stack.back() if MenuManager.stack else null

func close_forge(forge: MenuForge) -> void:
	var id := forge.get_instance_id()
	forge.finish()
	await wait_until(func(): return not is_instance_id_valid(id))

## Goes through the texts, taking the best answer of a date, until something else happens.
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
		return until.call(), 30.0), "the texts end")

func test_the_smith_and_the_anvil() -> void:
	await open("town")
	var party := GameManager.party
	run_event("Hilda")
	await read(func(): return is_done)
	check(party.recipes.has(load(DEMO + "recipes/iron_axe.tres")), "she teaches")
	party.inventory.add_item(get_item("road_sword"))
	party.inventory.add_item(get_item("ember_shard"), 3)
	party.money = 1000
	run_event("Anvil")
	var menu := await get_menu(MenuMixing) as MenuMixing
	check(menu.recipes.all(func(recipe: Recipe): return recipe.work == Recipe.Work.FORGING), "only what is forged")
	check_eq(menu.list.get_child_count(), menu.recipes.size() + menu.get_improvable().size(), "and what they carry")
	var ember: Recipe = load(DEMO + "recipes/ember_sword.tres")
	(menu.list.get_child(menu.recipes.find(ember)) as Button).pressed.emit()
	menu.mix_button.pressed.emit()
	var forge := await get_menu(MenuForge) as MenuForge
	for i in forge.work.goals.size():
		forge.work.bars[i] = forge.work.goals[i]
	await close_forge(forge)
	var sword := (get_item("ember_sword") as Weapon).get_improved(3)
	check_eq([party.inventory.get_amount(sword), party.works], [1, 1], "a masterpiece")
	# A worse work changes nothing, except the money.
	party.inventory.remove_item(sword)
	var better := (get_item("ember_sword") as Weapon).get_improved(1)
	party.inventory.add_item(better)
	menu.go_to_recipes()
	menu.focus_improved(better)
	(get_viewport().gui_get_focus_owner() as Button).pressed.emit()
	forge = await get_menu(MenuForge) as MenuForge
	await close_forge(forge)
	check_eq(party.inventory.get_amount(better), 1, "it never gets worse")
	check(party.money < 1000, "it was paid")
	check(await wait_until(func(): return get_viewport().gui_get_focus_owner() != null), "something has the focus")
	menu.queue_free()
	check(await wait_until(func(): return is_done), "back in the town")

func test_cooking() -> void:
	await open("town")
	var party := GameManager.party
	party.learn_recipe(load(DEMO + "recipes/grilled_fish.tres"))
	party.inventory.add_item(get_item("minnow"))
	var command := CommandOpenMixing.new()
	command.work = Recipe.Work.COOKING
	run_command(command)
	var menu := await get_menu(MenuMixing) as MenuMixing
	(menu.list.get_child(0) as Button).pressed.emit()
	menu.mix_button.pressed.emit()
	var cook := await get_menu(MenuCook) as MenuCook
	cook.timing.heat = cook.timing.target + 0.01
	cook.finish()
	await read(func(): return is_done)
	check_eq([party.meal, party.meal_battles], [get_item("grilled_fish"), 7], "a perfect one lasts longer")
	var brandt: Bond = load(DEMO + "bonds/brandt.tres")
	check_eq(GameManager.bonds.find(brandt).points, Bond.Taste.LOVES, "Brandt loves it")
	var attack := party.players[0].get_attack()
	party.digest()
	check_eq([party.meal_battles, party.players[0].get_attack()], [6, attack], "until it ends")

func test_fishing() -> void:
	await open("kingdom")
	var party := GameManager.party
	run_event("FishingPier")
	await read(func(): return is_done)
	check(MenuManager.stack.is_empty(), "nobody fishes with their hands")
	run_event("Oda")
	await read(func(): return is_done)
	check(FishingRod.find_best(party.inventory) != null and party.recipes.has(load(DEMO + "recipes/grilled_fish.tres")), "Oda helps")
	var spot := map.get_node("Events/FishingPier") as FishingSpot3D
	map.player.global_position = spot.global_position + Vector3.UP * 0.1
	run_event("FishingPier")
	var menu := await get_menu(MenuFishing) as MenuFishing
	check(await wait_until(func(): return menu.state == MenuFishing.States.WAITING), "the bobber is in the water")
	menu.found.item = get_item("silver_trout")
	menu.size_of_fish = 40
	menu.bite()
	menu.hook()
	menu.fight.distance = 0.01
	menu.fight.is_running = false
	menu.update_fight(0.1, true)
	check_eq(menu.state, MenuFishing.States.RESULT, "caught")
	check_eq([GameManager.fish.get_longest("silver_trout"), party.inventory.get_amount(get_item("silver_trout"))], [40, 1], "in the book and in the bag")
	check_eq(spot.get_left(), spot.fish_count - 1, "one less")
	for i in spot.get_left():
		spot.take_fish()
	check(not spot.has_fish(), "the others hide")
	GameManager.steps_walked += spot.regrow_distance
	check_eq(spot.get_left(), spot.fish_count, "and come back")
	spot.take_fish()
	check_eq(spot.get_left(), spot.fish_count - 1, "from the start")
	menu.queue_free()
	check(await wait_until(func(): return is_done and GameManager.can_act), "the player can move")
	check(not map.player.is_acting and not map.has_node("FishingScene"), "without the rod")
	check(MenuFish.is_available(), "there is a book to read")

func test_the_two_books() -> void:
	await open("town")
	GameManager.fish.add(get_item("minnow"), 9)
	MenuManager.open(MenuMonsters.FISH_MENU)
	var fish := await get_menu(MenuFish)
	check_eq(fish.list.get_child_count(), GameManager.fish_book.fish.size(), "a row for each")
	GameManager.monsters.meet(GameManager.monster_book.enemies[0])
	MenuManager.switch_to(fish, MenuFish.MONSTERS_MENU)
	check(await get_menu(MenuMonsters) != null and MenuManager.stack.size() == 1, "one takes the place of the other")

func test_a_date() -> void:
	await open("town")
	var lyra: Bond = load(DEMO + "bonds/lyra.tres")
	GameManager.bonds.meet(lyra)
	var music := Audio.get_music_state()
	var place := map.player.global_position
	run_command(CommandGoOut.create(lyra, lyra.outings[1]))
	check(await wait_until(func(): return SceneFlow.get_active_scene() != map and SceneFlow.get_active_scene().has_node(CommandGoOut.PARTNER)), "the pier")
	var pier := SceneFlow.get_active_scene() as Map3D
	check_eq(GameManager.clock.get_hour(), 21, "in the evening")
	check(not GameManager.can_act and not map.is_inside_tree(), "the town waits")
	var partner := pier.get_node(CommandGoOut.PARTNER) as Node3D
	check(absf(partner.global_position.distance_to(pier.player.global_position) - CommandGoOut.DISTANCE) < 0.3, "side by side")
	await read(func(): return is_done)
	check(SceneFlow.get_active_scene() == map and map.is_inside_tree() and SceneFlow.visited_from == null, "they came back")
	check(map.player.global_position.distance_to(place) < 0.1, "to the same place")
	check_eq(GameManager.bonds.find(lyra).outings.values(), [Outing.Success.WONDERFUL as int], "a wonderful evening")
	check_eq(GameManager.party.inventory.get_amount(get_item("star_shell")), 1, "and something to remember it by")
	check_eq(Audio.get_music_state().music, music.music, "with the music of the town")

## Somebody in the town asked for it, so it isn't eaten.
func test_a_dish_for_the_notice_board() -> void:
	await open("town")
	var party := GameManager.party
	var dish := get_item("grilled_fish")
	var event := map.get_node("Events/NoticeBoard") as NoticeBoard3D
	check(event.has_news() and CornerMap.has_news(event), "there are new requests")
	party.learn_recipe(load(DEMO + "recipes/grilled_fish.tres"))
	party.inventory.add_item(get_item("minnow"))
	run_event("NoticeBoard")
	var menu := await get_menu(MenuBoard) as MenuBoard
	var request: BoardRequest = event.board.requests.filter(func(paper: BoardRequest): return paper.quest.steps[0].delivery == dish)[0]
	(menu.list.get_child(menu.requests.find(request)) as Button).pressed.emit()
	check(GameManager.quests.is_active(request.quest), "it was taken")
	menu.queue_free()
	await wait_until(func(): return is_done)
	check(GameManager.quests.news.is_empty(), "it isn't told twice")

	var command := CommandOpenMixing.new()
	command.work = Recipe.Work.COOKING
	run_command(command)
	var pot := await get_menu(MenuMixing) as MenuMixing
	(pot.list.get_child(0) as Button).pressed.emit()
	pot.mix_button.pressed.emit()
	(await get_menu(MenuCook) as MenuCook).finish()
	(await get_menu(MenuAsk) as MenuAsk).close(0)
	await read(func(): return is_done)
	check_eq([party.meal, party.inventory.get_amount(dish)], [null, 1], "packed, not eaten")

	run_event("NoticeBoard")
	menu = await get_menu(MenuBoard) as MenuBoard
	check_eq(menu.requests[0], request, "what is ready goes first")
	var money := party.money
	(menu.list.get_child(0) as Button).pressed.emit()
	(await get_menu(MenuAsk) as MenuAsk).close(0)
	check(await wait_until(func(): return GameManager.quests.is_done(request.quest)), "handed over")
	check_eq([party.inventory.get_amount(dish), party.money - money], [0, request.quest.money], "for the reward")
	check(menu.message.text.contains(str(request.quest.money)), "which is told")
	check(await wait_until(func(): return get_viewport().gui_get_focus_owner() != null), "something has the focus")
	menu.queue_free()
	check(await wait_until(func(): return is_done), "back in the town")
