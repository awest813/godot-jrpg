## Walks around the 3D look test room.
extends TestCase

const LOW: GraphicsPreset = preload("res://addons/godot_jrpg/resources/graphics/low.tres")
const HIGH: GraphicsPreset = preload("res://addons/godot_jrpg/resources/graphics/high.tres")

var room: LookTest
var player: FieldPlayer3D

func before_each() -> void:
	GameManager.can_act = true
	room = load("res://addons/godot_jrpg/demo/look_test/look_test.tscn").instantiate()
	add_child(room)
	player = room.get_node("Player")
	await wait_physics(10)

func after_each() -> void:
	for action in ["up", "down", "left", "right", "walk", "camera_left", "camera_right"]:
		Input.action_release(action)
	GameManager.can_act = true
	room.queue_free()
	await room.tree_exited

func wait_physics(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame

func set_camera_yaw(degrees: float) -> void:
	room.camera.set_third_person_rotation_degrees(Vector3(-14.0, degrees, 0.0))
	await wait_physics(30)

func test_player_walks_away_from_the_camera() -> void:
	for yaw: float in [0.0, 90.0]:
		player.global_position = Vector3(0.0, 0.05, 2.0)
		await set_camera_yaw(yaw)
		var start := player.global_position
		Input.action_press("up")
		await wait_physics(15)
		var moved := player.global_position - start
		Input.action_release("up")
		await wait_physics(20)
		var away := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(yaw))
		check(moved.length() > 0.4, "moved with the camera at %d" % yaw)
		check(moved.normalized().dot(away) > 0.97, "moves away from the camera at %d, moved %s" % [yaw, moved])
		check(player.get_facing().dot(away) > 0.9, "faces where it walks at %d" % yaw)

func test_stick_and_walk_button_choose_the_speed() -> void:
	check_eq(player.get_target_speed(Vector2.ZERO), 0.0, "no input")
	check_eq(player.get_target_speed(Vector2(0.4, 0.0)), player.walk_speed, "stick partly pushed")
	check_eq(player.get_target_speed(Vector2(1.0, 0.0)), player.run_speed, "stick pushed")
	Input.action_press("walk")
	check_eq(player.get_target_speed(Vector2(1.0, 0.0)), player.walk_speed, "walk button")

func test_animations_follow_the_speed() -> void:
	check_eq(player.animation_player.current_animation, "idle", "standing")
	Input.action_press("down")
	await wait_physics(12)
	check_eq(player.animation_player.current_animation, "run", "running")
	Input.action_press("walk")
	await wait_physics(15)
	check_eq(player.animation_player.current_animation, "walk", "walking")

func test_player_can_not_move_during_events() -> void:
	GameManager.can_act = false
	var start := player.global_position
	Input.action_press("up")
	await wait_physics(20)
	check(player.global_position.distance_to(start) < 0.01, "stays in place")

func test_player_climbs_the_steps_and_stops_at_walls() -> void:
	player.global_position = Vector3(-1.2, 0.05, 0.0)
	await set_camera_yaw(0.0)
	Input.action_press("up")
	await wait_physics(120)
	check_near(player.global_position.y, 0.6, "height on the dais", 0.05)
	check(player.global_position.z > -6.0, "the wall stops the player")
	check(player.is_on_floor(), "on the floor")

func test_blob_shadow_stays_on_the_ground() -> void:
	var shadow: BlobShadow3D = player.get_node("BlobShadow")
	player.process_mode = Node.PROCESS_MODE_DISABLED
	shadow.process_mode = Node.PROCESS_MODE_ALWAYS
	player.global_position = Vector3(0.0, 1.0, 2.0)
	await wait_physics(3)
	check(shadow.mesh.visible, "visible above the ground")
	check_near(shadow.mesh.global_position.y, 0.02, "height of the shadow", 0.005)
	player.global_position = Vector3(0.0, 9.0, 2.0)
	await wait_physics(3)
	check(not shadow.mesh.visible, "hidden far above the ground")

func test_camera_swings_behind_a_player_that_runs_sideways() -> void:
	var follow: FollowCamera3D = room.get_node("FollowCamera")
	player.velocity = Vector3(player.run_speed, 0.0, 0.0)
	check(follow.get_recenter_turn(0.0) < -0.5, "turns right when running right")
	player.velocity = Vector3(-player.run_speed, 0.0, 0.0)
	check(follow.get_recenter_turn(0.0) > 0.5, "turns left when running left")
	player.velocity = Vector3(0.0, 0.0, player.run_speed)
	check_near(follow.get_recenter_turn(0.0), 0.0, "running to the camera", 0.001)
	player.velocity = Vector3.ZERO
	check_eq(follow.get_recenter_turn(1.0), 0.0, "standing")

func test_camera_input_turns_the_camera() -> void:
	await set_camera_yaw(0.0)
	Input.action_press("camera_right")
	await wait_physics(15)
	check(room.camera.get_third_person_rotation().y < -0.1, "turned right")

func test_presets_change_the_scene_and_are_undone() -> void:
	var viewport := get_viewport()
	var environment := room.quality.world_environment.environment
	room.quality.preset = HIGH
	check(room.quality.sun.shadow_enabled and environment.glow_enabled, "High has shadows and bloom")
	check_eq(viewport.msaa_3d, HIGH.antialiasing, "antialiasing on High")
	room.quality.preset = LOW
	check(not room.quality.sun.shadow_enabled and not environment.glow_enabled, "Low has no shadows or bloom")
	check_near(room.get_node("TorchLeft/Flame").amount_ratio, LOW.particles, "particles on Low")
	check_near(viewport.scaling_3d_scale, LOW.get_scale(viewport.size.y), "scale on Low")
	room.quality.preset = HIGH
	remove_child(room)
	check_eq(viewport.msaa_3d, Viewport.MSAA_DISABLED, "antialiasing after leaving")
	check_near(viewport.scaling_3d_scale, 1.0, "scale after leaving")
	add_child(room)
	check_eq(viewport.msaa_3d, HIGH.antialiasing, "antialiasing after coming back")

func test_preset_scale() -> void:
	check_near(LOW.get_scale(720), 448.0 / 720.0, "Low at 720p")
	check_near(LOW.get_scale(1080), 448.0 / 1080.0, "Low at 1080p")
	check_near(LOW.get_scale(300), 1.0, "never enlarges a small window")
	check_near(HIGH.get_scale(1080), 1.0, "High uses the window")
