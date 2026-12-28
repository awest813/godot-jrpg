## Commands that move the characters of a map.
extends TestCase

const TOWN := "res://addons/godot_jrpg/demo/maps/town.tscn"

var director: Director
var map: Map3D
var is_done: bool = false

func before_each() -> void:
	Engine.time_scale = 4.0
	is_done = false
	GameManager.start_new_game()
	GameManager.set_switch("town/Events/Opening")
	director = load("uid://idk622o1a4ry").instantiate()
	add_child(director)
	await wait_until(func(): return director.current_scene is TitleMenu and not SceneFlow.is_changing)
	director.replace_scene(load(TOWN).instantiate())
	await get_tree().create_timer(0.5).timeout
	map = director.current_scene

func after_each() -> void:
	director.queue_free()
	await director.tree_exited
	GameManager.start_new_game()

func make_walk(character: String, points: Array[String], offset: Vector3 = Vector3.ZERO) -> CommandMoveCharacter:
	var command := CommandMoveCharacter.new()
	command.character = character
	command.points = points
	command.offset = offset
	command.runs = true
	return command

func make_animation(character: String, animation: String, stays: bool) -> CommandPlayAnimation:
	var command := CommandPlayAnimation.new()
	command.character = character
	command.animation = animation
	command.stays = stays
	return command

func add_marker(marker_name: String, point: Vector3) -> void:
	var marker := Marker3D.new()
	marker.name = marker_name
	map.add_child(marker)
	marker.global_position = point

## As the commands of an event, during which the player can't move.
func run_event(commands: Array[Command]) -> void:
	var event: MapEvent3D = map.get_node("Events/Child")
	event.commands = CommandList.new()
	event.commands.commands = commands
	is_done = false
	await EventRunner.run_event(event)
	is_done = true

func flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)

func test_the_player_walks_through_the_points() -> void:
	add_marker("Corner", Vector3(2.0, 0.0, 9.5))
	add_marker("End", Vector3(2.0, 0.0, 7.5))
	var player := map.player
	run_event([make_walk("player", ["Corner", "End"])])
	check(await wait_until(func(): return player.global_position.x > 1.0), "on the way")
	check(player.global_position.z > 9.0, "first to the corner")
	check_eq(player.animation_player.current_animation, "run", "it runs")
	check(await wait_until(func(): return is_done), "the walk ends")
	check(flat(player.global_position).distance_to(Vector2(2.0, 7.5)) < 0.05, "at the end: %s" % player.global_position)
	check(player.get_facing().z < -0.9, "looking where it went")
	check(GameManager.can_act and not player.is_acting, "the player is free again")
	check(await wait_until(func(): return player.animation_player.current_animation == "idle"), "and stands")

func test_an_event_walks_to_the_player_and_keeps_looking_there() -> void:
	var event: MapEvent3D = map.get_node("Events/Child")
	await run_event([make_walk("this", ["player"])])
	var distance := flat(event.global_position).distance_to(flat(map.player.global_position))
	check_near(distance, CommandMoveCharacter.CLOSE, "in front of the player", 0.05)
	var way := (map.player.global_position - event.global_position).normalized()
	check(event.visual.global_basis.z.normalized().dot(way) > 0.95, "and looks at the player")

func test_a_walk_does_not_have_to_be_waited_for() -> void:
	var walk := make_walk("Hunter", [], Vector3(0.0, 0.0, 3.0))
	walk.is_wait = false
	var hunter: MapEvent3D = map.get_node("Events/Hunter")
	var start := hunter.global_position
	run_event([walk])
	check(is_done, "the event is already over")
	check(await wait_until(func(): return flat(hunter.global_position).distance_to(flat(start)) > 2.95), "the hunter arrives later")

func test_turning() -> void:
	var command := CommandTurnCharacter.new()
	command.character = "Hunter"
	command.towards = "Child"
	await run_event([command])
	var hunter: MapEvent3D = map.get_node("Events/Hunter")
	var way: Vector3 = (map.get_node("Events/Child").global_position - hunter.global_position).normalized()
	check(hunter.visual.global_basis.z.normalized().dot(way) > 0.99, "it looks there")

func test_a_pose_stays_until_the_event_ends() -> void:
	var player := map.player
	run_event([make_animation("player", "ko", true), CommandWait.create(3.0)])
	await get_tree().create_timer(2.0).timeout
	check(player.is_acting and player.animation_player.current_animation != "idle", "on the ground")
	check(await wait_until(func(): return is_done and player.animation_player.current_animation == "idle"), "and up again")

func test_an_animation_is_waited_for() -> void:
	await run_event([make_animation("Hunter", "attack", false)])
	check(not (map.get_node("Events/Hunter") as MapEvent3D).is_acting, "it ended")

func test_missing_characters_do_not_stop_the_event() -> void:
	await run_event([make_walk("Nobody", [], Vector3.RIGHT), make_animation("Hunter", "fly", false), make_walk("TamAside", [], Vector3.RIGHT)])
	expect_errors("nobody called")
	check(GameManager.can_act, "the player is free")

func test_enemies_stay_after_an_escape_and_can_be_met_again() -> void:
	var encounter: Encounter3D = load("res://addons/godot_jrpg/nodes/events/encounter_3d.tscn").instantiate()
	encounter.add_child(load("res://addons/godot_jrpg/demo/characters/skeleton_warrior.tscn").instantiate())
	map.add_child(encounter)
	encounter.is_running = true
	encounter.finish(true)
	check(encounter.is_present and not encounter.is_beaten, "still there")
	encounter.finish(false)
	check(not encounter.is_present, "gone when beaten")
