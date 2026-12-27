## A small map made in code: the player, the events and what the game remembers of them.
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
	map.queue_free()
	await map.tree_exited
	GameManager.start_new_game()

func add_event(event: MapEvent3D, position: Vector3, radius: float = 0.8) -> MapEvent3D:
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = radius
	event.add_child(shape)
	event.position = position + Vector3.UP * 0.8
	map.add_child(event)
	return event

func make_switch_command(switch_name: String) -> CommandList:
	var command := CommandSetSwitch.new()
	command.switch_name = switch_name
	return CommandList.new().add_command(command)

func wait_physics(steps: int = 4) -> void:
	for i in steps:
		await get_tree().physics_frame

func test_the_player_appears_where_the_marker_looks() -> void:
	check(player.get_facing().dot(Vector3.FORWARD) > 0.99, "looks to -Z")
	check(map.player_camera.follow_target == player, "the camera follows the player")
	check(GameManager.can_act and GameManager.can_open_menu, "the player can act")

func test_action_events_need_the_player_in_front() -> void:
	var event := add_event(MapEvent3D.new(), Vector3(0, 0, -1.2))
	event.commands = make_switch_command("used")
	await wait_physics()
	check_eq(player.find_event(), event, "in front of the player")
	player.look_towards(Vector3.BACK)
	check_eq(player.find_event(), null, "behind the player")
	player.look_towards(Vector3.FORWARD)
	player.find_event().start(player)
	check(GameManager.get_switch("used"), "the commands ran")
	check(GameManager.can_act, "the player can act again")

func test_touching_counts_once() -> void:
	var event := add_event(MapEvent3D.new(), Vector3(0, 0, -5))
	event.trigger = MapEvent3D.Trigger.TOUCH
	event.commands = make_switch_command("touched")
	await wait_physics()
	check(not GameManager.get_switch("touched"), "too far")
	player.global_position = Vector3(0, 0, -5)
	check(await wait_until(func(): return GameManager.get_switch("touched")), "touched")
	GameManager.set_switch("touched", false)
	await wait_physics()
	check(not GameManager.get_switch("touched"), "staying in it doesn't repeat it")

func test_an_event_that_vanishes_does_not_come_back() -> void:
	var event := MapEvent3D.new()
	event.name = "Once"
	event.trigger = MapEvent3D.Trigger.AUTO
	event.after = MapEvent3D.After.VANISH
	event.commands = make_switch_command("done")
	add_event(event, Vector3(3, 0, 0))
	check(await wait_until(func(): return GameManager.get_switch("done")), "it starts alone")
	check(not event.visible and not event.is_present, "it is gone")
	event.queue_free()
	await event.tree_exited
	var again := MapEvent3D.new()
	again.name = "Once"
	again.after = MapEvent3D.After.VANISH
	add_event(again, Vector3(3, 0, 0))
	check(not again.is_present, "it is still gone when the map opens again")

func test_a_switch_shows_and_hides_an_event() -> void:
	var event := MapEvent3D.new()
	event.switch_name = "bridge"
	add_event(event, Vector3(0, 0, -1.2))
	await wait_physics()
	check(not event.visible and player.find_event() == null, "hidden while the switch is off")
	GameManager.set_switch("bridge")
	await wait_physics()
	check(event.visible and player.find_event() == event, "there when it is on")

func test_a_chest_opens_once() -> void:
	var chest := (load("res://addons/godot_jrpg/nodes/events/chest_3d.tscn") as PackedScene).instantiate() as Chest3D
	var tonic: Item = load("res://addons/godot_jrpg/demo/items/tonic.tres")
	chest.contents = tonic
	chest.amount = 2
	map.add_child(chest)
	var before: int = GameManager.party.inventory.items[tonic]
	chest.start(player)
	check(await wait_until(func(): return get_balloons().size() > 0), "it tells what was found")
	check(not GameManager.can_act, "the player waits")
	get_balloons()[0].queue_free()
	check(await wait_until(func(): return GameManager.can_act), "the player can act again")
	check_eq(GameManager.party.inventory.items[tonic], before + 2, "the items")
	check(not chest.can_start(), "it can't be opened again")

func get_balloons() -> Array[Node]:
	return get_tree().root.find_children("*", "DialogueBalloon", true, false)

func test_enemies_see_and_chase_the_player() -> void:
	var foe := (load("res://addons/godot_jrpg/nodes/events/encounter_3d.tscn") as PackedScene).instantiate() as Encounter3D
	foe.add_child((load("res://addons/godot_jrpg/demo/characters/skeleton_minion.tscn") as PackedScene).instantiate())
	foe.rest_after_battle = 0.0
	foe.position = Vector3(0, 0, -5)
	map.add_child(foe)
	await wait_physics(30)
	check(foe.global_position.distance_to(player.global_position) < 4.5, "it runs to the player")
	foe.finish(true)
	check(foe.is_present, "still there after a battle that the party did not win")
	foe.finish(false)
	check(not foe.is_present, "gone after the party won")

func test_maps_of_the_demo_lead_to_each_other() -> void:
	var dir := "res://addons/godot_jrpg/demo/maps/"
	for file in DirAccess.get_files_at(dir):
		if not file.ends_with(".tscn"):
			continue
		var scene := (load(dir + file) as PackedScene).instantiate()
		for exit: MapExit3D in scene.find_children("*", "MapExit3D", true, false):
			check(ResourceLoader.exists(exit.target_map), "%s: %s exists" % [file, exit.target_map])
			var target := (load(exit.target_map) as PackedScene).instantiate()
			check(target.find_child(exit.spawn_point) is Marker3D, "%s has %s" % [exit.target_map, exit.spawn_point])
			target.free()
		scene.free()
