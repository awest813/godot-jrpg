## Calling the horse, riding it, and what the maps do with it.
extends TestCase

const MOUNT: Mount = preload("res://addons/godot_jrpg/demo/mounts/clover.tres")

var director: Director
var map: Map3D
var player: FieldPlayer3D

func before_each() -> void:
	await open("road")
	GameManager.party.mount = MOUNT

func open(map_name: String) -> void:
	director = (load("res://addons/godot_jrpg/nodes/director/director.tscn") as PackedScene).instantiate()
	director.splash_screen = load("res://addons/godot_jrpg/demo/maps/%s.tscn" % map_name)
	GameManager.start_new_game()
	GameManager.set_switch("town/Events/Opening")
	add_child(director)
	await wait_until(func(): return director.current_scene is Map3D and not SceneFlow.is_changing)
	take_map()
	for foe in map.find_children("*", "Encounter3D", true, false):
		if foe.name != "Foe1":
			foe.free()
	var first := map.get_node_or_null("Events/Foe1") as Encounter3D
	if first:
		first.set_physics_process(false)

func take_map() -> void:
	map = director.current_scene
	player = map.player

func after_each() -> void:
	Input.action_release("up")
	Engine.time_scale = 1.0
	director.queue_free()
	await director.tree_exited
	GameManager.start_new_game()

func wait_until(condition: Callable, seconds: float = 8.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call():
		if Time.get_ticks_msec() > end:
			return false
		await get_tree().physics_frame
	return true

func wait_frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	get_viewport().push_input(event)

## Without waiting for it to come.
func ride() -> void:
	player.riding.show_visual(player.global_position, player.model.rotation.y)
	player.riding.sit()

func test_it_comes_and_carries_the_player() -> void:
	await wait_frames(4)
	press("mount")
	check(player.riding.is_busy(), "it was called")
	check(player.riding.visual.global_position.distance_to(player.global_position) > 5.0, "it comes from far")
	check(await wait_until(player.riding.is_on), "the player got on")
	check(GameManager.party.is_riding, "for the next map")
	check(player.model.position.y > 0.5, "the player sits up")
	check(player.model.rider_pose.active, "with the legs to the sides")
	check(player.model.get_hand(&"handslot.r").visible == false, "without the sword")
	await wait_frames(30)
	check(map.followers.followers.all(func(follower): return not follower.visual.visible), "the others don't run behind")
	press("mount")
	check(await wait_until(func(): return player.riding.state == Riding3D.State.ON_FOOT), "the player got off")
	check_eq(player.model.position, Vector3.ZERO, "on the ground")
	check(not player.model.rider_pose.active and player.model.get_hand(&"handslot.r").visible, "like before")
	check(player.riding.visual != null, "it waits there")
	check_near(player.riding.get_shape().radius, 0.35, "the body is thin again")

func test_it_is_faster_and_turns_in_a_curve() -> void:
	await wait_frames(4)
	ride()
	Input.action_press("up")
	var before := player.global_position
	await wait_frames(75)
	check(player.global_position.distance_to(before) > 5.5, "faster than running")
	check(Vector2(player.velocity.x, player.velocity.z).length() > player.run_speed * 1.5, "at full speed")
	Input.action_release("up")
	player.velocity = Vector3.ZERO
	player.look_towards(Vector3.BACK)
	var first := player.riding.steer(Vector3.RIGHT * 8.0, 1.0 / 60.0)
	check(first.normalized().dot(Vector3.BACK) > 0.95, "it starts where it looks")
	for i in 60:
		first = player.riding.steer(Vector3.RIGHT * 8.0, 1.0 / 60.0)
	check(first.is_equal_approx(Vector3.RIGHT * 8.0), "and ends where the player wants")

func test_it_stays_away_when_the_player_leaves_it() -> void:
	await wait_frames(4)
	ride()
	player.riding.get_off()
	await wait_until(func(): return player.riding.state == Riding3D.State.ON_FOOT)
	player.global_position += Vector3(0, 0, -Riding3D.WAIT_DISTANCE - 5.0)
	await wait_frames(3)
	check(player.riding.visual == null, "it left")

func test_without_a_horse_or_where_it_cant_come() -> void:
	await wait_frames(4)
	GameManager.party.mount = null
	press("mount")
	check_eq(player.riding.state, Riding3D.State.ON_FOOT, "there is none")
	GameManager.party.mount = MOUNT
	player.riding.is_allowed = false
	press("mount")
	check_eq(player.riding.state, Riding3D.State.ON_FOOT, "not on this map")
	check(player.riding.hint.visible, "the player knows why")

func test_weak_enemies_are_knocked_over() -> void:
	var foe := map.get_node("Events/Foe1") as Encounter3D
	var leader := GameManager.party.players[0]
	leader.level = 1
	check(not foe.is_weak(MOUNT), "strong for a beginner")
	leader.level = 20
	check(foe.is_weak(MOUNT), "weak for a hero")
	check(not player.riding.can_trample(foe), "nobody is afraid of a walker")
	ride()
	player.velocity = player.get_facing() * MOUNT.run_speed
	check(player.riding.can_trample(foe), "but of a gallop")
	foe.trample = Encounter3D.Trample.NEVER
	check(not player.riding.can_trample(foe), "unless the map says no")
	leader.level = 1
	foe.trample = Encounter3D.Trample.ALWAYS
	var place := player.global_position
	var xp := leader.xp
	foe.set_physics_process(true)
	foe.rest = 0.0
	foe.global_position = player.global_position + player.get_facing() * 4.0
	Input.action_press("up")
	player.velocity = player.get_facing() * MOUNT.run_speed
	check(await wait_until(func(): return foe.is_down), "running into it is enough")
	Input.action_release("up")
	check(foe.is_down and not foe.can_start(), "it is down")
	check_eq(GameManager.game_state, GameManager.GameStates.MAP, "without a battle")
	check(leader.level > 1 or leader.xp > xp, "and it gives some XP")
	xp = leader.xp
	foe.give_xp(MOUNT)
	check_eq(leader.xp, xp, "only once")
	await get_tree().physics_frame
	check_eq(foe.visual.animation_player.current_animation, "ko", "it falls")
	player.global_position.z += 6.0
	await get_tree().create_timer(Encounter3D.FALL_TIME + 0.2).timeout
	check(foe.global_position.distance_to(place) > 1.0, "it flew away")
	check(absf(foe.visual.position.y) < 0.01, "and landed")
	foe.falling.custom_step(Encounter3D.DOWN_TIME)
	foe.falling.custom_step(5.0)
	check(not foe.is_down and foe.rest > 0.0, "it gets up, and needs a moment")

func test_strong_enemies_start_a_battle_and_it_goes_on_riding() -> void:
	var foe := map.get_node("Events/Foe1") as Encounter3D
	foe.trample = Encounter3D.Trample.NEVER
	ride()
	check(foe.keeps_mount and map.find_child("ToRuins", true, false).keeps_mount, "neither battles nor exits need feet")
	foe.start(player)
	check(foe.is_running and player.riding.is_on(), "still on the horse")
	for member in GameManager.party.players:
		member.controller = PlayerNPCController.new()
		member.controller.brain = BrainDumb.new()
		member.stats.attack.level_growth_value = 5000
	# With its real speed, the battle would take a minute.
	Engine.time_scale = 4.0
	check(await wait_until(func(): return GameManager.game_state in [GameManager.GameStates.BATTLE, GameManager.GameStates.BATTLE_ACT]), "a battle starts")
	check(await wait_until(func(): return GameManager.game_state == GameManager.GameStates.MAP and map.is_inside_tree() and not SceneFlow.is_changing, 40.0), "it ends on the map")
	Engine.time_scale = 1.0
	await wait_frames(2)
	check(player.riding.is_on() and player.model.position.y > 0.5, "in the saddle, as before")

func test_talking_needs_feet() -> void:
	var sign_ := map.get_node("Events/Sign") as MapEvent3D
	player.global_position = sign_.global_position + Vector3(-3, 0, 0)
	await wait_frames(4)
	ride()
	var was_on_foot: Array[bool] = [false]
	sign_.commands = CommandList.new().add_command(CommandCheck.new(func(): was_on_foot[0] = not player.riding.is_on() and player.model.position == Vector3.ZERO))
	player.riding.use(sign_)
	check(player.riding.is_busy(), "gets off first")
	await wait_until(func(): return was_on_foot[0])
	check(was_on_foot[0], "and then reads")
	check(player.riding.visual != null, "it waits")
	ride()
	sign_.start(player)
	check_eq(player.riding.state, Riding3D.State.ON_FOOT, "at once, when something else starts it")

class CommandCheck extends Command:
	var what: Callable

	func _init(_what: Callable) -> void:
		what = _what

	func execute(_context: CommandContext) -> void:
		what.call()

func test_it_goes_to_the_next_map() -> void:
	ride()
	SceneFlow.change_scene(load("res://addons/godot_jrpg/demo/maps/road.tscn"))
	await wait_until(func(): return director.current_scene is Map3D and director.current_scene != map and not SceneFlow.is_changing)
	take_map()
	check(player.riding.is_on(), "still riding")
	check_near(player.riding.foot_radius, 0.35, "a new body")
	SceneFlow.change_scene(load("res://addons/godot_jrpg/demo/maps/ruins.tscn"))
	await wait_until(func(): return director.current_scene is Map3D and director.current_scene != map and not SceneFlow.is_changing)
	take_map()
	check(not player.riding.is_on() and not GameManager.party.is_riding, "nobody rides inside")

func test_random_battles_are_rarer() -> void:
	check_eq(player.riding.get_encounter_rate(), 1.0, "on foot")
	ride()
	check_eq(player.riding.get_encounter_rate(), MOUNT.encounter_rate, "on the horse")

func test_another_leader_sits_too() -> void:
	ride()
	var party := GameManager.party
	party.players.append(party.players.pop_front())
	party.members_changed.emit()
	await wait_frames(3)
	check(player.model.rider_pose != null and player.model.rider_pose.active, "the new one rides")
	check(player.model.position.y > 0.5, "in the saddle")

func test_the_stable_gives_it() -> void:
	director.queue_free()
	await director.tree_exited
	await open("town")
	check(GameManager.party.mount == null, "none yet")
	check(not player.riding.is_allowed, "not in town")
	var list := (map.get_node("Events/Bram") as MapEvent3D).commands
	var gift := (list.commands[0] as CommandIf).otherwise.commands.filter(func(command: Command): return command is CommandSetMount)[0] as CommandSetMount
	gift.shows_message = false
	await EventRunner.run(CommandList.new().add_command(gift))
	gift.shows_message = true
	check_eq(GameManager.party.mount, MOUNT, "it is theirs")
	check(ButtonNames.get_for(&"mount") != "?", "there is a button for it")

func test_it_climbs_stairs() -> void:
	ride()
	await wait_frames(4)
	var ahead := player.get_facing()
	var from := player.global_position
	for i in 5:
		var block := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(6.0, 0.25 * (i + 1), 0.4 if i < 4 else 6.0)
		block.add_child(shape)
		map.add_child(block)
		block.global_transform = Transform3D(Basis.looking_at(ahead), from + ahead * (2.0 + 0.4 * i + (2.8 if i == 4 else 0.0)) + Vector3.UP * 0.125 * (i + 1))
	Input.action_press("up")
	check(await wait_until(func(): return player.global_position.y > from.y + 1.2), "up to the top: %s" % (player.global_position - from))
	Input.action_release("up")
	check(player.riding.is_on(), "still riding")
