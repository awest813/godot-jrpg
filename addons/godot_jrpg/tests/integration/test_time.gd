## The clock, the light, and what the people do at each hour.
extends TestCase

const MAP := preload("res://addons/godot_jrpg/nodes/maps/map_3d.tscn")
const LOOK: DayLook = preload("res://addons/godot_jrpg/resources/time/default_day.tres")

var map: Map3D

func before_each() -> void:
	GameManager.start_new_game()
	GameManager.clock.set_time(12.0)
	map = MAP.instantiate()
	map.name = "TestMap"
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	map.add_child(ground)
	for place: Array in [["Shop", Vector3(6, 0, 0)], ["Corner", Vector3(6, 0, 2)], ["Door", Vector3(8, 0, 2)]]:
		var marker := Marker3D.new()
		marker.name = place[0]
		marker.position = place[1]
		map.add_child(marker)

func after_each() -> void:
	map.free()
	GameManager.start_new_game()

func make_routine(hour: int, way: Array[String], is_inside: bool = false) -> NPCRoutine:
	var routine := NPCRoutine.new()
	routine.from_hour = hour
	routine.way = way
	routine.is_inside = is_inside
	return routine

func add_keeper() -> NPC3D:
	var npc := (load("res://addons/godot_jrpg/nodes/events/npc_3d.tscn") as PackedScene).instantiate() as NPC3D
	npc.add_child((load("res://addons/godot_jrpg/demo/characters/villager.tscn") as PackedScene).instantiate())
	npc.walk_speed = 6.0
	npc.position = Vector3(12, 0, 12)
	npc.routines = [make_routine(8, ["Shop"]), make_routine(20, ["Corner", "Door"], true)]
	map.add_child(npc)
	return npc

func test_the_clock() -> void:
	var clock := GameClock.new()
	var hours := [0]
	clock.hour_changed.connect(func(): hours[0] += 1)
	clock.set_time(23.5)
	clock.advance(20.0)
	check_eq(hours[0], 0, "the same hour")
	clock.advance(20.0)
	check_eq([hours[0], clock.day, clock.get_hour()], [1, 2, 0], "midnight")
	check(clock.is_night() and clock.get_name() == "Night" and clock.get_lamp_light() == 1.0, "night")
	clock.go_to(7)
	check_eq([clock.day, clock.time], [2, 7.0], "the same day")
	clock.go_to(7)
	check_eq(clock.day, 3, "tomorrow")
	check(clock.is_between(6, 20) and not clock.is_between(20, 6) and clock.is_between(7, 7), "between hours")
	check_eq(clock.get_lamp_light(), 0.0, "the lamps are off")

func test_the_time_passes_only_while_the_player_can_walk() -> void:
	map.time_speed = 60.0
	add_child(map)
	check(await wait_until(func(): return GameManager.clock.time > 12.01), "it passes")
	GameManager.change_game_state(GameManager.GameStates.MAP_ACT)
	var before := GameManager.clock.time
	for i in 5:
		await get_tree().physics_frame
	check_eq(GameManager.clock.time, before, "it waits")

func test_people_go_where_they_should() -> void:
	add_child(map)
	var npc := add_keeper()
	check(npc.global_position.distance_to(Vector3(6, 0, 0)) < 0.1, "already in the shop")
	GameManager.clock.time = 19.99
	GameManager.clock.advance(2.0)
	check(npc.is_present and npc.way.size() == 2, "goes home")
	check(await wait_until(func(): return not npc.is_present), "goes in")
	check(npc.global_position.distance_to(Vector3(8, 0, 2)) < 0.2, "through the door")
	GameManager.clock.time = 7.99
	GameManager.clock.advance(2.0)
	check(npc.is_present, "comes out")
	check(await wait_until(func(): return npc.global_position.distance_to(Vector3(6, 0, 0)) < 0.2), "walks to the shop")
	GameManager.clock.go_to(23)
	check(not npc.is_present and npc.global_position.distance_to(Vector3(8, 0, 2)) < 0.1, "at once after a jump")

func test_a_conversation_is_not_interrupted() -> void:
	add_child(map)
	var npc := add_keeper()
	npc.is_running = true
	GameManager.clock.go_to(21)
	check(npc.is_present, "still talking")
	npc.finish(false)
	check(npc.way.size() == 2, "goes home afterwards")

func test_conditions_with_hours() -> void:
	add_child(map)
	var event := MapEvent3D.new()
	var condition := ConditionTime.new()
	condition.from_hour = 20
	condition.to_hour = 6
	event.condition = condition
	map.add_child(event)
	check(not event.is_present, "not by day")
	GameManager.clock.go_to(22)
	check(event.is_present, "at night")

func test_the_light_changes_and_the_files_do_not() -> void:
	var original: Environment = load("res://addons/godot_jrpg/demo/world/outdoors.tres")
	var fog := original.fog_light_color
	var world := WorldEnvironment.new()
	world.environment = original
	map.add_child(world)
	var sun := DirectionalLight3D.new()
	map.add_child(sun)
	map.day_look = LOOK
	add_child(map)
	check(sun.light_color.is_equal_approx(Color.WHITE), "by day it is like it was made")
	check(world.environment.fog_light_color.is_equal_approx(fog), "the fog too")
	GameManager.clock.go_to(23)
	check(await wait_until(func(): return sun.light_color.get_luminance() < 0.7), "the moon")
	check(world.environment.fog_light_color.get_luminance() < fog.get_luminance() * 0.3, "a dark fog")
	check_eq(original.fog_light_color, fog, "the file")

func test_lamps() -> void:
	add_child(map)
	var lamp := (load("res://addons/godot_jrpg/nodes/time/lamp_post_3d.tscn") as PackedScene).instantiate() as Node3D
	map.add_child(lamp)
	var flame := lamp.get_node("Flame") as HoursOnly3D
	check(not flame.visible, "off by day")
	GameManager.clock.go_to(19)
	check(flame.visible, "on at night")

func test_old_saves_have_no_time() -> void:
	add_child(map)
	var save := SaveState.new()
	save.version = 9
	save.migrate()
	check_eq([save.version, save.time], [SaveState.CURRENT_VERSION, -1.0], "it starts at the hour of a new game")

func test_waiting_until_an_hour() -> void:
	add_child(map)
	var command := CommandChangeTime.new()
	command.hour = 21
	command.fades = false
	await EventRunner.run(CommandList.new().add_command(command))
	check_eq(GameManager.clock.time, 21.0, "the hour")
