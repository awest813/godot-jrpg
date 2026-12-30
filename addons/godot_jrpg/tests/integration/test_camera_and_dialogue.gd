## The cameras of a map and the box of the dialogues, on the town of the demo.
extends TestCase

var director: Director
var map: Map3D

func before_each() -> void:
	director = (load("res://addons/godot_jrpg/nodes/director/director.tscn") as PackedScene).instantiate()
	director.splash_screen = load("res://addons/godot_jrpg/demo/maps/town.tscn")
	GameManager.start_new_game()
	GameManager.set_switch("town/Events/Opening", true)
	add_child(director)
	await wait_until(func(): return director.current_scene is Map3D and not SceneFlow.is_changing)
	map = director.current_scene
	await wait_physics(3)

func after_each() -> void:
	for action in ["up", "cancel"]:
		Input.action_release(action)
	GameSettings.auto_text = false
	GameSettings.text_speed = 1
	for balloon in get_tree().root.find_children("*", "DialogueBalloon", true, false):
		balloon.free()
	director.queue_free()
	await director.tree_exited
	GameManager.start_new_game()

func wait_until(condition: Callable, seconds: float = 10.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call():
		if Time.get_ticks_msec() > end:
			return false
		await get_tree().create_timer(0.02).timeout
	return true

func wait_physics(steps: int) -> void:
	for i in steps:
		await get_tree().physics_frame

func get_camera() -> Camera3D:
	return get_viewport().get_camera_3d()

func press(action: String) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		get_viewport().push_input(event)

func show_dialogue(text: String) -> DialogueBalloon:
	return DialogueManager.show_dialogue_balloon(DialogueManager.create_resource_from_text("~ start\n%s\n=> END" % text), "start")

# --- Camera ---
func test_settings_change_how_the_camera_turns() -> void:
	var follow := map.follow_camera
	var get_yaw := func(): return follow.camera.get_third_person_rotation().y
	var start: float = get_yaw.call()
	follow.turn(Vector2(10, 0))
	check_near(angle_difference(start, get_yaw.call()), -deg_to_rad(10), "to the right", 0.001)
	GameSettings.camera_invert_x = true
	GameSettings.camera_speed = 2.0
	follow.turn(Vector2(10, 0))
	GameSettings.camera_invert_x = false
	GameSettings.camera_speed = 1.0
	check_near(angle_difference(start, get_yaw.call()), deg_to_rad(10), "inverted and twice as fast", 0.001)
	map.player.look_towards(Vector3.RIGHT)
	press("camera_reset")
	await get_tree().create_timer(follow.reset_time + 0.1).timeout
	check(Vector3.FORWARD.rotated(Vector3.UP, get_yaw.call()).dot(Vector3.RIGHT) > 0.99, "behind the player")

func test_scene_camera_shows_and_comes_back() -> void:
	var command := CommandMoveCamera.new()
	command.target = "FromRoad"
	command.time = 0.2
	command.fov = 30.0
	var marker := map.find_child("FromRoad") as Marker3D
	var context := CommandContext.new(null, map)
	await command.execute(context)
	await wait_physics(3)
	check(get_camera().global_position.distance_to(marker.global_position) < 0.05, "at the marker")
	check_near(get_camera().fov, 30.0, "fov", 0.1)
	command.target = "Elder"
	await command.execute(context)
	await wait_physics(3)
	var elder := map.find_child("Elder") as MapEvent3D
	var to_camera := (get_camera().global_position - elder.global_position).normalized()
	check(to_camera.dot(elder.visual.global_basis.z.normalized()) > 0.7, "in front of the elder")
	var back := CommandReturnCamera.new()
	back.time = 0.1
	await back.execute(context)
	check(await wait_until(func(): return get_camera().global_position.distance_to(map.player.global_position) < 7.0, 3.0), "back to the player")
	check(not map.scene_camera.is_active, "the scene ended")

func test_the_camera_returns_when_the_event_ends() -> void:
	var event := MapEvent3D.new()
	var command := CommandMoveCamera.new()
	command.target = "FromRoad"
	command.time = 0.0
	event.commands = CommandList.new().add_command(command).add_command(CommandFade.new())
	event.commands.commands[1].time = 0.05
	map.add_child(event)
	await EventRunner.run_event(event)
	check(not map.scene_camera.is_active, "the camera")
	check(not CommandFade.is_covered, "and the screen")

func test_talk_is_seen_from_the_side() -> void:
	var elder := map.find_child("Elder") as MapEvent3D
	map.player.global_position = elder.global_position + Vector3(0, 0, 1.4)
	var view := map.scene_camera.get_view_of_talk(map.player, elder)
	var way := (elder.global_position - map.player.global_position).normalized()
	check(absf(-view.basis.z.dot(way)) < 0.75, "not from behind")
	for character: Node3D in [map.player, elder]:
		var place := view.affine_inverse() * (character.global_position + Vector3.UP)
		check(place.z < 0.0 and absf(place.x / place.z) < 0.7, "%s is on the screen" % character.name)

func test_fixed_camera() -> void:
	var zone: CameraZone3D = load("res://addons/godot_jrpg/nodes/camera/camera_zone_3d.tscn").instantiate()
	zone.blend_time = 0.0
	zone.position = map.player.global_position
	(zone.get_node("View") as Marker3D).rotation_degrees = Vector3(-28, 120, 0)
	Input.action_press("up")
	await wait_physics(3)
	var direction := map.player.get_camera_direction(Vector2(0, -1))
	map.add_child(zone)
	check(await wait_until(func(): return zone.is_active, 2.0), "the player is in it")
	await wait_physics(3)
	check(get_camera().global_position.distance_to(zone.view.global_position) < 0.05, "the camera is there")
	check(map.player.get_camera_direction(Vector2(0, -1)).dot(direction) > 0.99, "up is still the same way")
	Input.action_release("up")
	await wait_physics(3)
	check(map.player.get_camera_direction(Vector2(0, -1)).dot(direction) < 0.9, "until the stick is released")
	map.player.global_position += Vector3(9, 0, 0)
	check(await wait_until(func(): return not zone.is_active, 2.0), "the player left")

# --- Dialogue ---
func test_faces_and_moods() -> void:
	var maro := GameManager.cast.find("Maro")
	var angry := PlaceholderTexture2D.new()
	maro.moods[&"angry"] = angry
	var balloon := show_dialogue("Maro: One. [#mood=angry]\nMaro: Two.\nRowan: Three.\nNobody knows this one.")
	await wait_until(func(): return balloon.line != null)
	check_eq(balloon.face.texture, angry, "the mood")
	maro.moods.clear()
	var expected: Array = [maro.face, GameManager.party.players[0].face, null]
	for face: Texture2D in expected:
		balloon.go_to_next()
		await wait_until(func(): return balloon.line != null)
		check_eq(balloon.face.texture, face, "face")
	check(not balloon.face.visible, "no place for a face that isn't there")

func test_a_line_can_play_an_animation() -> void:
	var elder := map.find_child("Elder") as MapEvent3D
	EventRunner.current_event = elder
	var balloon := show_dialogue("Maro: Look. [#animation=cast]")
	await wait_until(func(): return balloon.line != null)
	EventRunner.current_event = null
	check_eq(elder.visual.animation_player.current_animation, "cast", "the one who talks")

func test_who_talks_moves_and_shows_an_emote() -> void:
	var elder := map.find_child("Elder") as MapEvent3D
	EventRunner.current_event = elder
	var balloon := show_dialogue("Maro: A long line, so that there is time to see it. [#emote=surprise]\nMaro: Another one.\nA sign.")
	check(await wait_until(func(): return elder.visual.body_pose != null and elder.visual.body_pose.nod_angle > 0.0), "the head moves")
	check_eq(balloon.body, elder.visual, "the one who talks")
	check_eq(balloon.emote.texture, Emote3D.find_picture(&"surprise"), "over the head")
	balloon.go_to_next()
	await wait_until(func(): return balloon.line != null)
	check(await wait_until(func(): return elder.visual.find_children("*", "Emote3D", false, false).is_empty()), "it leaves with its line")
	balloon.go_to_next()
	await wait_until(func(): return balloon.line != null)
	EventRunner.current_event = null
	check_eq(balloon.body, null, "a sign has no head")
	check_eq(Emote3D.show_on(elder.visual, &"nothing_like_it"), null, "an unknown emote shows nothing")

func test_cancel_goes_to_the_last_answer() -> void:
	GameSettings.text_speed = 3
	var balloon := show_dialogue("Maro: Well?\n- Yes\n- No")
	await wait_until(func(): return balloon.is_node_ready() and balloon.responses_box.visible)
	press("cancel")
	check(balloon.responses.get_child(1).has_focus(), "no")
	check(balloon.line != null, "it isn't chosen yet")

func test_text_speed_auto_and_fast() -> void:
	GameSettings.text_speed = 3
	var balloon := show_dialogue("Maro: First.\nMaro: Second.\nMaro: Third.")
	check(await wait_until(func(): return balloon.is_node_ready() and balloon.is_waiting(), 0.5), "the text is there at once")
	GameSettings.auto_text = true
	check(await wait_until(func(): return balloon.line and balloon.line.text == "Second.", 4.0), "it goes on alone")
	GameSettings.auto_text = false
	Input.action_press("cancel")
	check(await wait_until(func(): return get_tree().root.find_children("*", "DialogueBalloon", true, false).is_empty(), 2.0), "cancel goes to the end")

func test_log() -> void:
	GameSettings.text_speed = 3
	var balloon := show_dialogue("Maro: Well?\n- Yes\n\tMaro: Good.\n- No\n\tMaro: Bad.")
	await wait_until(func(): return balloon.is_node_ready() and balloon.responses_box.visible)
	balloon.responses.get_child(0).pressed.emit()
	await wait_until(func(): return balloon.is_waiting())
	press("up")
	check(balloon.log_box.visible, "up opens it")
	check_eq(balloon.log_label.text, "Maro: Well?\n> Yes", "what was said")
	press("ui_accept")
	check(not balloon.log_box.visible, "it closes")
	check_eq(balloon.line.text, "Good.", "and the dialogue stays")
