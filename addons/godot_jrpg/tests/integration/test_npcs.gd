## The people of a map: walking, stepping aside, looking, and what they show over the head.
extends TestCase

var map: Map3D
var player: FieldPlayer3D

func before_each() -> void:
	GameManager.start_new_game()
	map = (load("res://addons/godot_jrpg/nodes/maps/map_3d.tscn") as PackedScene).instantiate()
	map.name = "TestMap"
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	map.add_child(ground)
	add_child(map)
	player = map.player

func after_each() -> void:
	Input.action_release("up")
	map.queue_free()
	await map.tree_exited
	GameManager.start_new_game()

func make_npc(position: Vector3) -> NPC3D:
	var npc := (load("res://addons/godot_jrpg/nodes/events/npc_3d.tscn") as PackedScene).instantiate() as NPC3D
	npc.add_child((load("res://addons/godot_jrpg/demo/characters/villager.tscn") as PackedScene).instantiate())
	npc.position = position
	npc.pause_min = 0.0
	npc.pause_max = 0.0
	return npc

func add_npc(position: Vector3) -> NPC3D:
	var npc := make_npc(position)
	map.add_child(npc)
	return npc

func wait_physics(steps: int = 4) -> void:
	for i in steps:
		await get_tree().physics_frame

func make_message(text: String) -> CommandList:
	return CommandList.new().add_command(CommandShowMessage.create(text))

func get_balloon() -> Node:
	var found := get_tree().root.find_children("*", "DialogueBalloon", true, false)
	return found[0] if found else null

func test_a_route_goes_to_every_marker() -> void:
	var npc := make_npc(Vector3(5, 0, 5))
	npc.movement = NPC3D.Movement.ROUTE
	npc.walk_speed = 6.0
	for point: Vector3 in [Vector3(6, 0, 5), Vector3(6, 0, 6)]:
		var marker := Marker3D.new()
		marker.position = point
		map.add_child(marker)
		npc.route.append(marker)
	map.add_child(npc)
	for marker in npc.route:
		check(await wait_until(func(): return npc.global_position.distance_to(marker.global_position) < 0.15), "gets to %s" % marker.position)
	check(await wait_until(func(): return npc.global_position.distance_to(npc.route[0].global_position) < 0.15), "starts over")

func test_a_walk_stays_near_its_place_and_out_of_walls() -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(6, 3, 0.4)
	wall.add_child(shape)
	wall.position = Vector3(10, 1, 11)
	map.add_child(wall)
	var npc := make_npc(Vector3(10, 0, 10))
	npc.movement = NPC3D.Movement.WANDER
	npc.walk_speed = 8.0
	npc.distance = 2.0
	map.add_child(npc)
	var farthest := 0.0
	for i in 300:
		await get_tree().physics_frame
		farthest = maxf(farthest, npc.global_position.distance_to(npc.home))
		if npc.global_position.z > 10.8:
			check(false, "went into the wall")
			break
	check(farthest > 0.5 and farthest < 2.2, "walked %s metres away" % farthest)

func test_who_walks_waits_for_the_player_and_steps_aside() -> void:
	var npc := make_npc(Vector3(0, 0, -1.0))
	npc.movement = NPC3D.Movement.WANDER
	map.add_child(npc)
	await wait_physics(30)
	check(npc.global_position.distance_to(npc.home) < 0.01, "waits while the player is near")
	Input.action_press("up")
	check(await wait_until(func(): return player.global_position.z < -2.0), "the player gets through")

func test_who_stays_still_does_not_step_aside() -> void:
	var npc := add_npc(Vector3(0, 0, -1.0))
	Input.action_press("up")
	await wait_physics(60)
	check(npc.global_position.distance_to(npc.home) < 0.01, "a guard keeps the place")

func test_talking_turns_them_and_the_head_follows() -> void:
	var npc := add_npc(Vector3(0, 0, -1.2))
	npc.visual.rotation.y = PI / 2.0
	npc.home_rotation = PI / 2.0
	npc.commands = make_message("Hello")
	check(await wait_until(func(): return npc.visual.head != null and npc.visual.head.angles.x < -0.8), "the head turns to the player")
	npc.start(player)
	check_near(npc.visual.rotation.y, PI / 2.0, "not at once", 0.3)
	check(await wait_until(func(): return absf(angle_difference(npc.visual.rotation.y, 0.0)) < 0.02), "looks at the player")
	check(await wait_until(func(): return get_balloon() != null), "talks")
	get_balloon().queue_free()
	check(await wait_until(func(): return absf(angle_difference(npc.visual.rotation.y, PI / 2.0)) < 0.02), "turns back")
	player.global_position = Vector3(0, 0, 20)
	check(await wait_until(func(): return not npc.visual.head.active), "forgets the player")

func test_remarks_take_turns() -> void:
	var npc := make_npc(Vector3(0, 0, -6))
	npc.remarks = ["One", "Two"]
	map.add_child(npc)
	await wait_physics()
	check(not npc.remark.visible, "too far")
	player.global_position = Vector3(0, 0, -3)
	await wait_physics()
	check(npc.remark.visible and npc.remark.text == "One", "says it")
	npc.remark_wait = 0.0
	await wait_physics()
	check(not npc.remark.visible, "not again while the player stays")
	player.global_position = Vector3.ZERO
	await wait_physics()
	player.global_position = Vector3(0, 0, -3)
	await wait_physics()
	check(npc.remark.visible and npc.remark.text == "Two", "the next one")

func test_news_and_the_prompt() -> void:
	var npc := make_npc(Vector3(0, 0, -6))
	var told := ConditionSwitch.new()
	told.switch_name = "told"
	told.value = false
	npc.news = told
	map.add_child(npc)
	await wait_physics()
	check(npc.mark.visible, "has news")
	var prompt := map.find_children("*", "ActionPrompt3D", true, false)[0] as ActionPrompt3D
	check(not prompt.visible, "nothing to use")
	player.global_position = Vector3(0, 0, -4.8)
	check(await wait_until(func(): return prompt.visible), "something to use")
	await wait_physics()
	check_eq(prompt.text, "Talk", "what it does")
	check(not npc.mark.visible, "one text at a time")
	player.global_position = Vector3.ZERO
	GameManager.set_switch("told")
	await wait_physics(8)
	check(not npc.mark.visible and not prompt.visible, "nothing new")

func test_a_condition_decides_who_is_there() -> void:
	var quest: Quest = load("res://addons/godot_jrpg/demo/quests/quiet_nights.tres")
	var known := ConditionQuest.new()
	known.quest = quest
	var npc := make_npc(Vector3(5, 0, 0))
	npc.condition = known
	map.add_child(npc)
	check(not npc.is_present, "not yet")
	GameManager.quests.start(quest)
	GameManager.change_game_state(GameManager.GameStates.MAP)
	check(npc.is_present, "after the event that started the quest")

func test_any_condition() -> void:
	var any := ConditionAny.new()
	check(not any.is_met(), "none")
	for value: bool in [true, false]:
		var part := ConditionSwitch.new()
		part.switch_name = "x"
		part.value = value
		any.conditions.append(part)
	check(any.is_met(), "one of them")
