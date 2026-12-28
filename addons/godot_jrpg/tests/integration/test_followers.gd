## The party walks behind the player.
extends TestCase

var map: Map3D

func before_each() -> void:
	GameManager.start_new_game()
	GameManager.set_switch("town/Events/Opening")
	map = load("res://addons/godot_jrpg/demo/maps/town.tscn").instantiate()
	add_child(map)
	GameManager.can_act = true
	await wait_physics(5)

func after_each() -> void:
	Input.action_release("up")
	map.queue_free()
	await map.tree_exited

func wait_physics(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame

func get_visuals() -> Array:
	return map.followers.followers.map(func(follower: PartyFollowers3D.Follower): return follower.visual)

func test_everybody_but_the_leader_follows() -> void:
	var expected := GameManager.party.get_members().filter(func(member: Player): return member != map.player.leader)
	check_eq(map.followers.get_members(), expected, "members")
	check(map.player.leader not in map.followers.get_members(), "the leader is the player")
	var gone: Player = expected[0]
	GameManager.party.leave(gone)
	check(gone not in map.followers.get_members(), "someone who left")

func test_they_walk_in_a_line_and_stop() -> void:
	Input.action_press("up")
	await wait_physics(90)
	Input.action_release("up")
	var start := map.player.global_position
	await wait_physics(60)
	var before: float = 0.0
	for visual: CharacterVisual3D in get_visuals():
		var distance := visual.global_position.distance_to(map.player.global_position)
		check(distance > before + 0.1, "one behind the other: %.2f after %.2f" % [distance, before])
		check(distance < 5.0, "and near")
		check(absf(visual.global_position.y - start.y) < 0.5, "on the ground")
		check_eq(visual.animation_player.current_animation, "idle", "standing")
		before = distance

func test_they_come_when_the_player_appears_elsewhere() -> void:
	map.player.global_position += Vector3(0.0, 0.0, 6.0)
	await wait_physics(3)
	for visual: CharacterVisual3D in get_visuals():
		check(visual.global_position.distance_to(map.player.global_position) < 4.5, "near the player")

func test_they_hide_during_the_scenes() -> void:
	await wait_physics(40)
	check(get_visuals().any(func(visual: CharacterVisual3D): return visual.visible), "seen")
	map.scene_camera.show_view(Transform3D(Basis.IDENTITY, Vector3(0.0, 3.0, 5.0)), 0.0)
	await wait_physics(40)
	check(not get_visuals().any(func(visual: CharacterVisual3D): return visual.visible), "hidden")
	map.scene_camera.release(0.0)
	await wait_physics(40)
	check(get_visuals().any(func(visual: CharacterVisual3D): return visual.visible), "back")

func test_they_do_not_go_through_walls() -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(20.0, 6.0, 0.2)
	wall.add_child(shape)
	map.add_child(wall)
	map.player.look_towards(Vector3.FORWARD) # Its back is to the wall.
	wall.global_position = map.player.global_position + Vector3(0.0, 0.0, 1.0)
	await wait_physics(3)
	map.followers.reset_trail()
	for visual: CharacterVisual3D in get_visuals():
		check(visual.global_position.z < wall.global_position.z, "on the side of the player")
