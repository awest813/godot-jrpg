## The times and the places that the scene editor shows, compared with what the game does.
extends TestCase

var map: Map3D
var elder: NPC3D
var plan: JRPGScenePlan
var models: Dictionary[String, Node3D] = {}

func before_each() -> void:
	GameManager.start_new_game()
	map = (load("res://addons/godot_jrpg/nodes/maps/map_3d.tscn") as PackedScene).instantiate()
	map.name = "TestMap"
	elder = make_person("Elder", Vector3(0, 0, -3))
	make_person("Guard", Vector3(4, 0, -3))
	for corner: Array in [["Corner", Vector3(0, 0, -6)], ["Gate", Vector3(3, 0, -6)], ["View", Vector3(0, 4, 5)]]:
		var marker := Marker3D.new()
		marker.name = corner[0]
		marker.position = corner[1]
		map.add_child(marker)
		marker.owner = map
	add_child(map)

func after_each() -> void:
	for model: Node3D in models.values():
		model.free()
	models = {}
	plan = null
	map.queue_free()
	await map.tree_exited
	GameManager.start_new_game()

func make_person(title: String, position: Vector3) -> NPC3D:
	var person := (load("res://addons/godot_jrpg/nodes/events/npc_3d.tscn") as PackedScene).instantiate() as NPC3D
	person.name = title
	person.position = position
	person.notice_distance = 0.0
	person.add_child((load("res://addons/godot_jrpg/demo/characters/knight.tscn") as PackedScene).instantiate())
	map.add_child(person)
	person.owner = map
	return person

func make_plan(commands: Array) -> JRPGScenePlan:
	plan = JRPGScenePlan.new(elder, map, commands, models)
	return plan

func test_what_waits_and_what_does_not() -> void:
	var shake := JRPGScenes.with_next(JRPGPeople.make(&"CommandCameraShake", {duration = 3.0}))
	var wait := CommandWait.create(1.0)
	var shot := JRPGScenes.make_shot("View", 2.0)
	make_plan([shake, wait, null, shot])
	check_eq(plan.blocks.map(func(block: Dictionary): return block.start), [0.0, 0.0, 1.0], "the shake doesn't stop the others")
	check_near(plan.length, 3.0, "until the last one ends")
	check_eq(plan.lanes, PackedStringArray(["Camera", "Story"]), "only the rows with something")
	check(plan.get_shake(0.5) != Vector2.ZERO and plan.get_shake(3.1) == Vector2.ZERO, "it shakes meanwhile")
	check_eq(plan.find_block(shot).index, 3, "its place in the list")
	check_eq(JRPGScenes.get_index_at(plan.blocks, 0.2), 0, "dropped at the start")
	check_eq(JRPGScenes.get_index_at(plan.blocks, 9.0), 4, "dropped at the end")

func test_the_camera() -> void:
	make_plan([JRPGPeople.make(&"CommandMoveCamera", {target = "View", time = 0.0, fov = 30.0}), CommandWait.create(1.0),
			JRPGPeople.make(&"CommandMoveCamera", {target = "this", time = 2.0}), JRPGPeople.make(&"CommandReturnCamera", {time = 1.0})])
	var marker := map.get_node("View") as Marker3D
	check(plan.get_camera(0.5).view.is_equal_approx(marker.global_transform), "a cut")
	check_near(plan.get_camera(0.5).fov, 30.0, "with its angle")
	var middle: Vector3 = plan.get_camera(2.0).view.origin
	var end: Vector3 = plan.get_camera(3.0).view.origin
	check_near(middle.distance_to(marker.global_position), middle.distance_to(end), "half of the way", 0.01)
	check(end.is_equal_approx(map.scene_camera.get_view_of(elder).origin), "the same place as in the game")
	check(plan.get_camera(9.0).view.is_equal_approx(plan.get_player_view(9.0)), "and back to the player")

func test_a_walk_is_like_in_the_game() -> void:
	var walk := JRPGScenes.make_walk("this", ["Corner", "Gate"])
	var after := JRPGScenes.make_walk("Guard", ["this"])
	make_plan([walk, after])
	var actor := plan.find_actor("this")
	check_eq(actor.name, "Elder", "the event has its name")
	check_near(plan.blocks[0].length, 6.0 / SceneMath.WALK_SPEED, "six metres")
	check_eq(actor.get_state(1.0).animation, &"walk", "while it walks")
	check_eq(actor.get_state(plan.length).animation, &"idle", "and then it stands")
	var goal: Vector3 = plan.find_actor("Guard").get_state(plan.length).position
	check_near(goal.distance_to(actor.get_state(plan.length).position), SceneMath.CLOSE, "the guard stops before, where the elder is now", 0.01)
	var context := CommandContext.new(elder, map)
	Engine.time_scale = 5.0
	SceneFlow.get_active_scene()
	await CharacterMover.walk(elder, [map.get_node("Corner").global_position, map.get_node("Gate").global_position], SceneMath.WALK_SPEED)
	Engine.time_scale = 1.0
	check(context.source == elder, "the event is still there")
	var state := actor.get_state(plan.blocks[0].length)
	check(elder.global_position.distance_to(state.position) < 0.05, "the same place")
	check_near(angle_difference(elder.visual.global_rotation.y, state.yaw), 0.0, "looking at the same side", 0.1)

func test_turns_gestures_and_words() -> void:
	make_plan([JRPGPeople.make(&"CommandTurnCharacter", {character = "this", towards = "Guard"}),
			JRPGPeople.make(&"CommandPlayAnimation", {character = "Guard", animation = "attack"}),
			JRPGScenes.make_talk("Elder", "Come in."), JRPGPeople.make(&"CommandFade", {kind = 0, time = 1.0})])
	check_near(angle_difference(plan.find_actor("this").get_state(1.0).yaw, PI / 2.0), 0.0, "it looks at the guard", 0.01)
	var guard := plan.find_actor("Guard")
	check_near(plan.blocks[1].length, guard.get_length(&"attack"), "as long as the animation")
	check_eq(guard.get_state(plan.blocks[1].start + 0.1).animation, &"attack", "the gesture")
	var talk := plan.blocks[2]
	check_eq(plan.get_words(talk.start + 0.1), plan.words[0], "what is said")
	check_eq(plan.words[0].speaker, "Elder", "and who says it")
	check(talk.is_open, "the player decides when it ends")
	check(plan.get_words(plan.length) == {}, "nothing at the end")
	check_near(plan.get_fade(plan.length).a, 1.0, "the screen is covered")
	check_near(plan.get_fade(0.0).a, 0.0, "not before")

func test_the_words_of_a_dialogue_file() -> void:
	var lines := JRPGScenePlan.read_dialogue(load("res://addons/godot_jrpg/demo/dialogues/town.dialogue"), "opening")
	check(lines.size() >= 2 and lines[0].text != "", "the opening has lines")

func test_ready_made_scenes() -> void:
	for template in JRPGScenes.TEMPLATES:
		var made := JRPGScenes.make_template(template.id, map, elder, Transform3D(Basis.IDENTITY, Vector3(1, 2, 3)))
		check(not made.commands.is_empty(), "%s has commands" % template.title)
		for marker: Marker3D in made.markers:
			map.add_child(marker)
			marker.owner = map
		make_plan(made.commands)
		check(plan.length > 0.5, "%s takes some time" % template.title)
		check_eq(plan.blocks.size(), made.commands.size(), "and all of it is seen")
	check_eq(JRPGScenes.find_people(map, elder), PackedStringArray(["player", "this", "Guard"]), "who can walk")

func test_emotes_are_in_the_plan() -> void:
	var talk := JRPGScenes.make_talk("Guard", "What?")
	talk.lines[0].emote = &"question"
	make_plan([JRPGPeople.make(&"CommandEmote", {character = "this", emote = "surprise", time = 2.0}), talk])
	var elder_role := plan.find_actor("this")
	check_near(plan.blocks[0].length, 2.0, "it waits for it")
	check_eq(plan.get_emote(elder_role, 1.0), &"surprise", "over the head")
	check_eq(plan.get_emote(elder_role, 2.5), &"", "and then not")
	check_eq(plan.get_emote(plan.find_actor("Guard"), 2.1), &"question", "the one of a line")
