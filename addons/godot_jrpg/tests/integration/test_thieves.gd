## Locks and pockets on the maps of the demo.
extends TestCase

const TOWN := "res://addons/godot_jrpg/demo/maps/town.tscn"
const RUINS := "res://addons/godot_jrpg/demo/maps/ruins.tscn"
const ITEMS := "res://addons/godot_jrpg/demo/items/"

var director: Director
var map: Map3D
var is_done: bool = false
var inventory: Inventory:
	get: return GameManager.party.inventory

func before_each() -> void:
	Engine.time_scale = 10.0
	GameManager.start_new_game()
	GameManager.set_switch("town/Events/Opening")
	GameManager.set_switch("ruins/Events/Entrance")

func after_each() -> void:
	for balloon in get_tree().root.find_children("*", "DialogueBalloon", true, false):
		balloon.free()
	director.queue_free()
	await director.tree_exited
	GameManager.start_new_game()

func open(path: String) -> void:
	director = (load("res://addons/godot_jrpg/nodes/director/director.tscn") as PackedScene).instantiate()
	director.splash_screen = load(path)
	add_child(director)
	await wait_until(func(): return director.current_scene is Map3D and not SceneFlow.is_changing)
	map = director.current_scene

func get_balloon() -> DialogueBalloon:
	var found := get_tree().root.find_children("*", "DialogueBalloon", true, false)
	return found[0] if found else null

## Everything that was shown until [param action] ended.
func read(action: Callable) -> Array[String]:
	var texts: Array[String] = []
	is_done = false
	var run := func():
		await action.call()
		is_done = true
	run.call()
	check(await wait_until(func():
		var balloon := get_balloon()
		if balloon and balloon.line and not texts.has(balloon.line.text):
			texts.append(balloon.line.text)
		if balloon and balloon.is_waiting():
			balloon.go_to_next()
		elif balloon and balloon.line:
			balloon.dialogue_label.skip_typing()
		return is_done), "the texts end")
	return texts

func use(event: MapEvent3D) -> Array[String]:
	return await read(EventRunner.run_event.bind(event))

func forget_thieves() -> void:
	for member in GameManager.party.get_members():
		if member.name == "Wren":
			member.player_class = GameManager.party.players[0].player_class
			member.refresh_traits()

func test_a_thief_opens_the_chest() -> void:
	await open(TOWN)
	var chest: Chest3D = map.get_node("Events/LockedChest")
	var gloves: ItemEquippable = load(ITEMS + "light_gloves.tres")
	check_eq(chest.get_prompt(), "Unlock", "they can")
	forget_thieves()
	check_eq(chest.get_prompt(), "Locked", "without a thief")
	await use(chest)
	check(chest.is_locked() and not chest.is_done() and chest.lid.rotation == Vector3.ZERO, "it stays closed")
	check_eq(inventory.get_amount(gloves), 0, "and gives nothing")
	check(GameManager.can_act, "the player goes on")
	GameManager.start_new_game()
	var texts := await use(chest)
	check(texts[0].contains("Wren"), "she picks it: %s" % [texts])
	check(not chest.is_locked() and chest.is_done(), "open for good")
	check_eq(inventory.get_amount(gloves), 1, "the gloves")

func test_a_key_opens_the_iron_chest() -> void:
	await open(RUINS)
	var chest: Chest3D = map.get_node("Events/IronChest")
	await use(chest)
	check(chest.is_locked(), "too hard for Wren")
	inventory.add_item(load(ITEMS + "crypt_key.tres"))
	check_eq(chest.get_prompt(), "Unlock", "with the key")
	var money := GameManager.party.money
	await use(chest)
	check_eq(GameManager.party.money, money + 250, "the money")
	check_eq(inventory.get_amount(load(ITEMS + "crypt_key.tres")), 1, "the key stays")

func rob(npc: NPC3D, attempt: Pickpocket, answer: int, roll: float) -> void:
	is_done = false
	var run := func():
		await EventRunner.run_event(npc, func(context: CommandContext): await attempt.run(context, roll))
		is_done = true
	run.call()
	await wait_until(func(): return get_balloon() and get_balloon().responses.is_visible_in_tree() and get_balloon().line)
	get_balloon().responses.get_child(answer).pressed.emit()
	await read(func(): await wait_until(func(): return is_done))

func test_pockets() -> void:
	await open(TOWN)
	var npc: NPC3D = map.get_node("Events/Merchant")
	var wren := GameManager.party.find_thief()
	check_eq(wren.name, "Wren", "the thief")
	npc.visual.global_rotation = Vector3.ZERO
	var attempt := Pickpocket.new(npc, wren, map.player)
	attempt.is_behind = attempt.is_back_turned(npc.global_position + Vector3.BACK * 2.0)
	check(not attempt.is_behind, "in front of them")
	check_near(attempt.get_chance(npc.pockets[0]), 0.6, "the chance by day")
	check(attempt.is_back_turned(npc.global_position + Vector3.FORWARD * 2.0), "behind them")
	attempt.is_behind = true
	check_near(attempt.get_chance(npc.pockets[0]), 0.9, "better from behind")
	attempt.is_behind = false

	var tonics := inventory.get_amount(npc.pockets[0].item)
	check(npc.get_prompt().contains("Steal"), "the player can see it: " + npc.get_prompt())
	await rob(npc, attempt, 0, 0.1)
	check_eq(inventory.get_amount(npc.pockets[0].item), tonics + 1, "a tonic")
	check_eq(npc.get_pockets(), [npc.pockets[1]] as Array[Loot], "it can't be taken again")
	check(npc.can_be_robbed(), "nobody noticed")
	await rob(npc, attempt, 1, 0.1)
	check_eq(npc.get_pockets().size(), 1, "the player thinks better of it")
	await rob(npc, attempt, 0, 0.99)
	check_eq(npc.get_pockets().size(), 1, "it went wrong")
	check(not npc.can_be_robbed(), "they are careful now")
	check(not npc.get_prompt().contains("Steal"), "and it can be seen")
	GameManager.clock.set_time(9.0, GameManager.clock.day + 1)
	check(npc.can_be_robbed(), "until the next day")
