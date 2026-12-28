## The shop, the inn and the party menu, used with the keys.
extends TestCase

const TOWN := "res://addons/godot_jrpg/demo/maps/town.tscn"
const TONIC := "res://addons/godot_jrpg/demo/items/tonic.tres"

var director: Director
var is_done: bool = false

func before_each() -> void:
	Engine.time_scale = 10.0
	is_done = false
	GameManager.start_new_game()
	GameManager.set_switch("town/Events/Opening")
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

func run_event(event_name: String) -> void:
	await EventRunner.run_event(director.current_scene.get_node("Events/" + event_name))
	is_done = true

func get_balloon() -> DialogueBalloon:
	var found := get_tree().root.find_children("*", "DialogueBalloon", true, false)
	return found[0] if found else null

## Goes through the texts, and chooses an answer when there is one.
func talk(answer: int, until: Callable) -> void:
	check(await wait_until(func():
		var balloon := get_balloon()
		if balloon and balloon.responses.get_child_count() > answer and balloon.responses.is_visible_in_tree():
			balloon.responses.get_child(answer).pressed.emit()
		elif balloon:
			press("ui_accept")
		return until.call(), 30.0), "the talk ends")

func test_shop() -> void:
	GameManager.party.money = 100
	var tonic: Item = load(TONIC)
	var before := GameManager.party.inventory.get_amount(tonic)
	run_event("Merchant")
	await talk(0, func(): return MenuManager.stack and MenuManager.stack.back() is MenuShop)
	var menu := MenuManager.stack.back() as MenuShop
	await press("ui_accept")
	await press("ui_accept")
	check_eq(menu.state, MenuShop.States.AMOUNT, "how many")
	await press("ui_right")
	await press("ui_accept")
	check_eq([GameManager.party.money, GameManager.party.inventory.get_amount(tonic)], [60, before + 2], "two tonics")
	await press("cancel")
	check_eq(menu.state, MenuShop.States.MODE, "cancel goes back one step")
	menu.sell_button.grab_focus()
	await press("ui_accept")
	check_eq(menu.chosen if menu.things.is_empty() else menu.things[0], tonic, "the tonics are first")
	await press("ui_accept")
	await press("ui_up")
	check_eq(menu.amount, mini(11, before + 2), "ten more, or all of them")
	await press("ui_accept")
	check_eq(GameManager.party.money, 60 + mini(11, before + 2) * 10, "money after selling")
	while is_instance_valid(menu) and menu.is_inside_tree():
		await press("cancel")
	check(await wait_until(func(): return is_done), "the event ends")
	check(GameManager.can_act, "the player can move")

func test_inn() -> void:
	GameManager.party.money = 15
	var player := GameManager.party.players[0]
	player.current_hp = 1
	run_event("Innkeeper")
	await talk(1, func(): return is_done)
	check_eq([GameManager.party.money, player.current_hp], [15, 1], "no")
	for expected in [[5, player.get_max_hp()], [5, 1]]:
		player.current_hp = 1
		is_done = false
		run_event("Innkeeper")
		await talk(0, func(): return is_done)
		check_eq([GameManager.party.money, player.current_hp], expected, "yes, with money and without it")
	check_eq([GameManager.clock.get_hour(), GameManager.clock.day], [7, 2], "they wake up the next morning")

func test_party_menu_changes_the_leader() -> void:
	var party := GameManager.party
	var names := party.players.map(func(player: Player): return player.name)
	var walker := (director.current_scene as Map3D).player
	var model := walker.model
	await press("cancel")
	var menu := MenuManager.stack.back() as Menu
	menu.party_button.grab_focus()
	menu.party_button.button_up.emit()
	await get_tree().create_timer(0.3).timeout
	check(MenuManager.stack.back() is MenuParty, "the party menu opens")
	for action in ["ui_accept", "ui_down", "ui_accept"]:
		await press(action)
	check_eq(party.players.map(func(player: Player): return player.name), [names[1], names[0], names[2]], "the first two changed places")
	check(walker.model != model, "the new leader is on the map")
	for action in ["ui_accept", "ui_right", "ui_accept"]:
		await press(action)
	check_eq([party.players.size(), party.reserve.size()], [2, 2], "one more waits")
	await press("cancel")
	check_eq(MenuManager.stack.back(), menu, "back in the menu")
	check_eq(menu.players_container.get_child_count(), 4, "which shows everybody")

func test_join_and_leave_commands() -> void:
	var definition: Player = load("res://addons/godot_jrpg/demo/actors/mage.tres")
	var condition := ConditionHasMember.new()
	condition.player = definition
	var leave := CommandLeaveParty.new()
	leave.player = definition
	leave.shows_message = false
	await EventRunner.run(CommandList.new().add_command(leave))
	check(not condition.is_met(), "the mage left")
	var join := CommandJoinParty.new()
	join.player = definition
	join.shows_message = false
	await EventRunner.run(CommandList.new().add_command(join))
	check(condition.is_met(), "and came back")
	check_eq(GameManager.party.get_members().size(), 4, "members")
