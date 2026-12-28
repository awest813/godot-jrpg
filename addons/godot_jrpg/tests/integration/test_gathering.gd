## Picks things up on a map and mixes them, with the keys.
extends TestCase

const TOWN := "res://addons/godot_jrpg/demo/maps/town.tscn"
const ITEMS := "res://addons/godot_jrpg/demo/items/"

var director: Director
var is_done: bool = false
var inventory: Inventory:
	get: return GameManager.party.inventory

func before_each() -> void:
	Engine.time_scale = 10.0
	is_done = false
	GameManager.start_new_game()
	GameManager.set_switch("town/Events/Opening")
	GameManager.set_switch("cauldron_seen")
	director = load("uid://idk622o1a4ry").instantiate()
	add_child(director)
	await wait_until(func(): return director.current_scene is TitleMenu and not SceneFlow.is_changing)
	director.replace_scene(load(TOWN).instantiate())
	await get_tree().create_timer(0.5).timeout

func after_each() -> void:
	for menu in MenuManager.stack.duplicate():
		if is_instance_valid(menu):
			menu.queue_free()
	director.queue_free()
	await director.tree_exited
	GameManager.start_new_game()

func press(action: String) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await get_tree().create_timer(0.3).timeout

func test_gathering() -> void:
	var map := director.current_scene as Map3D
	var well: GatherPoint3D = map.get_node("Events/WellWater")
	var water: Item = load(ITEMS + "well_water.tres")
	map.player.global_position = well.global_position + Vector3(-1.3, 0, 0)
	map.player.look_towards(Vector3.RIGHT)
	await get_tree().create_timer(0.3).timeout
	await press("action")
	var found := inventory.get_amount(water)
	check(found >= 2 and found <= 3, "water from the well")
	check(GameManager.can_act, "the player goes on walking")
	await press("action")
	check_eq(inventory.get_amount(water), found, "there is no more for now")
	check(not well.plant.visible, "it can be seen")
	GameManager.steps_walked += well.regrow_distance
	await press("action")
	check(inventory.get_amount(water) > found, "after a walk there is")

func test_finds_follow_their_chances() -> void:
	var herb: GatherPoint3D = director.current_scene.get_node("Events/Herb1")
	var totals: Dictionary[Stuff, int] = {}
	for i in 400:
		var found := herb.draw()
		var amount: int = 0
		for stuff in found:
			amount += found[stuff]
			totals[stuff] = totals.get(stuff, 0) + found[stuff]
		if amount < herb.amount_min or amount > herb.amount_max:
			check(false, "amount %d" % amount)
	var common: Stuff = load(ITEMS + "red_herb.tres")
	var rare: Stuff = load(ITEMS + "moonleaf.tres")
	check(totals[common] > totals[rare] * 4, "one is common and one is rare")

func test_mixing() -> void:
	var herb: Item = load(ITEMS + "red_herb.tres")
	var moonleaf: Item = load(ITEMS + "moonleaf.tres")
	var tonic: Item = load(ITEMS + "tonic.tres")
	inventory.add_item(herb, 2)
	inventory.add_item(moonleaf, 1)
	inventory.add_item(load(ITEMS + "well_water.tres"), 2)
	var tonics := inventory.get_amount(tonic)
	var run := func() -> void:
		await EventRunner.run_event(director.current_scene.get_node("Events/Cauldron"))
		is_done = true
	run.call()
	check(await wait_until(func(): return MenuManager.stack and MenuManager.stack.back() is MenuMixing), "the menu opens")
	var menu := MenuManager.stack.back() as MenuMixing
	await get_tree().create_timer(0.3).timeout
	await press("ui_accept")
	check_eq(get_viewport().gui_get_focus_owner(), menu.mix_button, "everything is there")
	await press("cancel")
	check_eq(menu.state, MenuMixing.States.RECIPE, "back to the recipes")
	menu.go_to_places()
	await press("ui_accept")
	check_eq(menu.state, MenuMixing.States.INGREDIENT, "another ingredient")
	await press("ui_down")
	await press("ui_accept")
	check_eq(menu.chosen[0], moonleaf, "the better one")
	menu.mix_button.grab_focus()
	await press("ui_accept")
	check_eq(inventory.get_amount(tonic), tonics + 2, "two tonics instead of one")
	await press("ui_accept")
	check_eq(inventory.get_amount(tonic), tonics + 2, "there are not enough plants now")
	while is_instance_valid(menu) and menu.is_inside_tree():
		await press("cancel")
	check(await wait_until(func(): return is_done), "the event ends")
	check(GameManager.can_act, "the player can move")
