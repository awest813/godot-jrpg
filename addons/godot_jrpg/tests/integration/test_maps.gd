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

func add_piece(path: String, position: Vector3) -> void:
	var piece := (load("res://addons/godot_jrpg/demo/world/pieces/" + path) as PackedScene).instantiate() as Node3D
	piece.position = position
	map.add_child(piece)

func test_pieces_can_be_walked_on_and_through() -> void:
	add_piece("walls_and_fences/stone_doorway.glb", Vector3(0, 0, 3))
	add_piece("walls_and_fences/stone_wall.glb", Vector3(4, 0, 3))
	add_piece("paths_and_floors/stairs.glb", Vector3(0, 0, -1))
	add_piece("paths_and_floors/platform.glb", Vector3(0, 0, -5))
	player.global_position = Vector3(0, 0, 5)
	await wait_physics(4)
	Input.action_press("up")
	await wait_until(func(): return player.global_position.z < -5.0, 8.0)
	Input.action_release("up")
	check(player.global_position.z < -5.0, "through the doorway and up the stairs: %s" % player.global_position)
	check_near(player.global_position.y, 1.0, "on the platform", 0.05)
	player.global_position = Vector3(4, 0, 5)
	Input.action_press("up")
	await wait_physics(120)
	Input.action_release("up")
	check(player.global_position.z > 3.3, "a wall stops the player: %s" % player.global_position)

func make_foe(position: Vector3) -> Encounter3D:
	var foe := (load("res://addons/godot_jrpg/nodes/events/encounter_3d.tscn") as PackedScene).instantiate() as Encounter3D
	foe.add_child((load("res://addons/godot_jrpg/demo/characters/skeleton_minion.tscn") as PackedScene).instantiate())
	foe.position = position
	map.add_child(foe)
	return foe

func test_who_surprises_whom() -> void:
	var foe := make_foe(Vector3(0, 0, -2))
	foe.visual.rotation.y = 0.0
	check_eq(foe.get_opening(player), BattleEngine.Opening.NORMAL, "face to face")
	foe.visual.rotation.y = PI
	check_eq(foe.get_opening(player), BattleEngine.Opening.PARTY_FIRST, "it doesn't see the player behind it")
	foe.is_alert = true
	foe.visual.rotation.y = 0.0
	check_eq(foe.get_opening(player), BattleEngine.Opening.NORMAL, "it comes from the front")
	player.look_towards(Vector3.BACK)
	check_eq(foe.get_opening(player), BattleEngine.Opening.ENEMIES_FIRST, "it comes from behind")

func test_striking_an_enemy() -> void:
	check(not player.can_strike(), "nothing to hit here")
	var foe := make_foe(Vector3(0, 0, -1.5))
	foe.sight = 0.0
	foe.visual.rotation.y = PI
	await wait_physics()
	check(player.can_strike(), "there is an enemy")
	check_eq(player.find_foe(), foe, "within reach")
	player.look_towards(Vector3.BACK)
	check(player.find_foe() == null, "not behind")
	player.look_towards(Vector3.FORWARD)
	foe.settings = load("res://addons/godot_jrpg/demo/battle/road_1.tres")
	player.strike()
	check(player.is_striking, "the player swings")
	check(await wait_until(func(): return foe.is_struck), "it was hit")
	# The battle would take the tests out of the tree. This way it is refused.
	SceneFlow.is_changing = true
	check_eq(foe.opening, BattleEngine.Opening.PARTY_FIRST, "and surprised")
	var command := foe.get_commands().commands[1] as CommandStartBattle
	check_eq(command.opening, BattleEngine.Opening.PARTY_FIRST, "the battle knows it")
	check(await wait_until(func(): return not foe.is_running), "the event ends")
	SceneFlow.is_changing = false
	check(foe.is_present, "it wasn't beaten")

func test_a_strong_party_scares_them() -> void:
	var foe := make_foe(Vector3(0, 0, -3))
	foe.rest = 0.0
	foe.flees_from_level = 1
	var before := foe.global_position.distance_to(player.global_position)
	await wait_physics(30)
	check(foe.global_position.distance_to(player.global_position) > before + 0.5, "it runs away")
	check(foe.is_alert, "it saw the player")

func add_block(size: Vector3, position: Vector3) -> void:
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	block.add_child(shape)
	block.position = position + Vector3.UP * size.y / 2.0
	map.add_child(block)

func test_the_player_walks_up_steps() -> void:
	for i in 6:
		add_block(Vector3(3, 0.25 * (i + 1), 0.4), Vector3(0, 0, -2.0 - 0.4 * i))
	add_block(Vector3(3, 1.5, 4), Vector3(0, 0, -6.2))
	add_block(Vector3(3, 0.6, 1), Vector3(6, 0, -2))
	player.global_position = Vector3.ZERO
	await wait_physics()
	Input.action_press("up")
	var highest := 0.0
	var before := player.model.global_position.y
	for i in 90:
		await get_tree().physics_frame
		highest = maxf(highest, absf(player.model.global_position.y - before))
		before = player.model.global_position.y
		if player.global_position.z < -5.5:
			break
	Input.action_release("up")
	check_near(player.global_position.y, 1.5, "on top", 0.05)
	check(highest < 0.15, "and the model goes up smoothly: %.2f" % highest)
	player.global_position = Vector3(6, 0, 0)
	Input.action_press("up")
	await wait_physics(60)
	Input.action_release("up")
	check(player.global_position.y < 0.05 and player.global_position.z > -1.5, "but not on a high wall: %s" % player.global_position)

func test_falling_out_of_the_map() -> void:
	player.global_position = Vector3(2, 0, 2)
	await wait_physics(40)
	check(player.safe_place.distance_to(Vector3(2, 0, 2)) < 0.1, "a safe place")
	player.global_position = Vector3(2, -FieldPlayer3D.DEEPEST_FALL - 1.0, 2)
	player.safe_wait = 10.0
	player.keep_safe(0.0)
	check(player.global_position.distance_to(Vector3(2, 0, 2)) < 0.1, "the player is back")

func test_what_enemies_see_and_hear() -> void:
	var foe := make_foe(Vector3(0, 0, -5))
	foe.set_physics_process(false)
	foe.visual.rotation.y = 0.0
	await wait_physics(2)
	check(foe.can_see(player), "in front of it")
	foe.visual.rotation.y = PI
	check(not foe.can_see(player), "not behind it")
	foe.global_position.z = -2.0
	player.velocity = Vector3(0, 0, -player.walk_speed)
	check(not foe.can_see(player), "who walks can get near")
	player.velocity = Vector3(0, 0, -player.run_speed)
	check(foe.can_see(player), "who runs is heard")
	foe.visual.rotation.y = 0.0
	foe.global_position.z = -5.0
	add_block(Vector3(6, 3, 0.4), Vector3(0, 0, -2.5))
	await wait_physics(2)
	check(not foe.can_see(player), "nor through a wall")
	foe.is_alert = true
	check(foe.knows_about(player, 0.5), "but it remembers for a moment")
	check(not foe.knows_about(player, Encounter3D.MEMORY), "and then gives up")

func test_enemies_go_around_things_and_each_other() -> void:
	add_block(Vector3(1.6, 0.8, 0.5), Vector3(0, 0, -2.5))
	player.global_position = Vector3(0, 0, 0.5)
	var foe := make_foe(Vector3(0, 0, -5))
	foe.visual.rotation.y = 0.0
	foe.rest = 0.0
	await wait_until(func(): return foe.global_position.z > -1.5, 6.0)
	check(foe.global_position.z > -1.5, "around a low wall: %s" % foe.global_position)
	foe.set_physics_process(false)
	var other := make_foe(foe.global_position + Vector3(0.3, 0, 0))
	other.set_physics_process(false)
	check(other.get_push().x > 0.5 and foe.get_push().x < -0.5, "they leave room to each other")
