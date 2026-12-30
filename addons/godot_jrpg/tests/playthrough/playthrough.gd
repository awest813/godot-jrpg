## Plays the whole demo, from the title to the ending, with the same input as a player: it walks, talks,
## opens chests and touches enemies. Only the choices in battle are made by a [Brain]. Run it with a
## fixed frame rate, which makes it go as fast as the computer can:
## [codeblock]
## godot --headless --path . --fixed-fps 60 --scene res://addons/godot_jrpg/tests/playthrough/playthrough.tscn
## [/codeblock]
## The exit code is 1 if the game can't be finished.
extends Node

## In minutes of the game. It needs about 10.
const LIMIT := 30.0
const MOVES: Array[String] = ["left", "right", "up", "down"]

## Fights with the orders of the game, and lets someone fresh take the place of who is badly hurt.
class PlayerBrain extends Brain:
	const ORDERS := "res://addons/godot_jrpg/resources/battle/orders/%s.tres"

	func get_action(request: BattleRequest) -> BattleAction:
		if request.actor.current_hp < request.actor.get_max_hp() * 0.4:
			for action in request.get_legal_actions():
				if action is BattleActionSwap and action.member.current_hp > action.member.get_max_hp() * 0.6:
					return action.with_targets(request.get_target_groups(action)[0])
		var order: PartyOrder = load(ORDERS % ("heal_first" if request.actor.name == "Lyra" else "fight_wisely"))
		return order.brain.get_action(request)

var director: Director
var time: float = 0.0
var battle_count: int = 0

func _physics_process(delta: float) -> void:
	time += delta
	if time > LIMIT * 60.0:
		fail("it takes too long")

func _ready() -> void:
	# The rewards go on by themselves.
	BattleVictory.auto_time = 0.5
	director = (load("res://addons/godot_jrpg/nodes/director/director.tscn") as PackedScene).instantiate()
	add_child(director)
	await wait_until(func(): return director.current_scene is TitleMenu and not SceneFlow.is_changing)
	await wait(0.5)
	# "Continue" is the first one when there is a saved game.
	(director.current_scene as TitleMenu).new_game_button.grab_focus()
	await press("ui_accept")
	await wait_until(func(): return get_viewport().gui_get_focus_owner() is Button and MenuManager.stack and MenuManager.stack.back() is MenuDifficulty)
	await press("ui_accept")
	await wait_until(func(): return director.current_scene is Map3D)
	for player in GameManager.party.get_members():
		var controller := PlayerNPCController.new()
		controller.brain = PlayerBrain.new()
		player.controller = controller
	await play_town()
	await play_kingdom()
	await play_road()
	await play_ruins()
	await wait_until(func(): return director.current_scene is TitleMenu)
	say("Finished after %d battles." % battle_count)
	get_tree().quit()

func play_town() -> void:
	await use(2.4, 3.2)
	expect(GameManager.get_switch("mission"), "the elder gives the mission")
	await walk([[3.4, 4.6], [4, 2], [4, -5], [8, -6.2]])
	await use(12.7, -6.2)
	await walk([[4, -6], [0, -10], [-2.6, -10.6]])
	await use(-4.1, -11.9)
	expect(GameManager.party.mount != null, "the stable gives a horse")
	await walk([[0, -10], [0, -26.5]])
	expect(director.current_scene.name == "Kingdom", "the gate leads to the land")

func play_kingdom() -> void:
	await press("map")
	expect(GameManager.game_state == GameManager.GameStates.MENU, "the map of the land opens")
	await press("map")
	await wait_for_control()
	await walk([[-27, 34], [-14, 22], [0, 13], [0, 4], [0, -7], [7, -22], [19, -40], [24, -60], [30, -78], [30, -93]], 1.0)
	expect(director.current_scene.name == "Road", "the pass leads to the road")

func play_road() -> void:
	await walk([[0, 28], [-7, 18], [-8, 12.2], [-12, 11.6]])
	await use(-15.5, 11.3)
	await walk([[-12, 11.6], [-8, 10], [2, 0], [9, -8], [9, -12], [13, -12.6]])
	await use(16.6, -12.8)
	await walk([[9, -12], [8, -18], [-2, -26], [-3, -31], [-8, -32.4]])
	await use(-11.6, -32.9)
	await walk([[-3.5, -32], [-4, -36], [0, -46], [3, -46.4]])
	get_ready()
	await use(8.2, -47.8)
	expect(GameManager.party.players[0].current_hp == GameManager.party.players[0].get_max_hp(), "a night at the camp heals")
	await walk([[3, -46.4], [0, -48]])
	await press("mount")
	await wait_until(func(): return (director.current_scene as Map3D).player.riding.is_on())
	await walk([[0, -59.5]])
	expect(battle_count >= 3, "there are battles on the road")
	expect(director.current_scene.name == "Ruins", "the road leads to the ruins")
	expect(not GameManager.party.is_riding, "nobody rides in the ruins")

func play_ruins() -> void:
	await walk([[3, 16], [3, 13]])
	await use(4.1, 12.4)
	await use(0, 13.65)
	expect(GameManager.party.players[0].current_hp == GameManager.party.players[0].get_max_hp(), "the crystal heals")
	# It meets the guards on purpose: they would come after the crystal otherwise.
	await walk([[2.4, 10.5], [0, 8.5], [0, 0], [0, -6], [-3, -7.5], [5.5, -10.5]])
	await use(8.1, -12)
	await use(-5.5, -14)
	get_ready()
	await walk([[0, -12], [0, -18]])
	await wait_until(func(): return not director.current_scene is Map3D)
	expect(GameManager.get_switch("king_defeated"), "the king is defeated")

# --- What a player does ---
## Wears the best things and spends the skill points.
func get_ready() -> void:
	for member: Player in GameManager.party.get_members():
		member.wear_best(GameManager.party.inventory)
		while member.can_learn_something():
			member.learn_panel(member.skill_board.panels.filter(member.can_learn_panel)[0])

## Walks through the points, and deals with whatever happens on the way. It ends when the map changes.
func walk(points: Array, near: float = 0.5) -> void:
	var map := director.current_scene as Map3D
	for point: Array in points:
		var goal := Vector3(point[0], 0.0, point[1])
		var last_position := Vector3.INF
		var stuck_time: float = 0.0
		while true:
			await wait_for_control()
			if not is_instance_valid(map) or director.current_scene != map:
				release_moves()
				return
			var way := goal - map.player.global_position
			way.y = 0.0
			if way.length() < near:
				break
			push_stick(way.normalized())
			await get_tree().physics_frame
			stuck_time += 1.0 / Engine.physics_ticks_per_second
			if map.player.global_position.distance_to(last_position) > 0.02:
				last_position = map.player.global_position
				stuck_time = 0.0
			elif stuck_time > 3.0:
				fail("stuck at %s on the way to %s in %s" % [last_position, goal, map.name])
				await wait(1.0)
	release_moves()

## The stick is relative to the camera.
func push_stick(direction: Vector3) -> void:
	var stick := direction.rotated(Vector3.UP, -get_viewport().get_camera_3d().global_rotation.y)
	release_moves()
	if absf(stick.x) > 0.05:
		Input.action_press("right" if stick.x > 0.0 else "left", absf(stick.x))
	if absf(stick.z) > 0.05:
		Input.action_press("down" if stick.z > 0.0 else "up", absf(stick.z))

func release_moves() -> void:
	for action in MOVES:
		Input.action_release(action)

## Walks up to an event and presses the action button.
func use(x: float, z: float) -> void:
	await walk([[x, z]], 1.3)
	var player := (director.current_scene as Map3D).player
	await wait(0.1)
	player.look_towards(Vector3(x, 0.0, z) - player.global_position)
	expect(player.find_event() != null, "there is something at %s, %s" % [x, z])
	await press("action")
	await wait(0.3)
	await wait_for_control()

## Goes through dialogues, battles and menus until the player can walk, or there is no map.
func wait_for_control() -> void:
	var was_in_battle: bool = false
	while true:
		var is_in_battle := director.get_children().any(func(child: Node): return child is Battle)
		if is_in_battle and not was_in_battle:
			release_moves()
			battle_count += 1
			var members := GameManager.party.get_members().map(func(player: Player): return "%s Lv %d %d/%d" % [player.name, player.level, player.current_hp, player.get_max_hp()])
			say("Battle %d: %s" % [battle_count, ", ".join(members)])
		was_in_battle = is_in_battle
		if director.current_scene is GameOver:
			fail("the party lost")
		if get_tree().root.find_children("*", "DialogueBalloon", true, false):
			release_moves()
			await press("ui_accept")
			await wait(0.3)
		elif is_in_battle and not UI.is_locked:
			# Like a player who has read the message.
			var battle: Battle = director.get_children().filter(func(child: Node): return child is Battle)[0]
			if battle.ui.message_tween and battle.ui.message_tween.is_running():
				await wait(0.5)
				await press("action")
		elif not SceneFlow.is_changing and not is_in_battle:
			if not director.current_scene is Map3D or GameManager.game_state == GameManager.GameStates.MAP:
				return
			if MenuManager.stack:
				await press("cancel")
		await wait(0.05)

func press(action: String) -> void:
	for is_pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = is_pressed
		Input.parse_input_event(event)
		await wait(0.05)

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func wait_until(condition: Callable) -> void:
	while not condition.call():
		await wait(0.1)

# --- Results ---
func say(text: String) -> void:
	print("[Playthrough] %4.1f min: %s" % [time / 60.0, text])

func expect(condition: bool, text: String) -> void:
	if not condition:
		fail("expected that " + text)

func fail(text: String) -> void:
	push_error("[Playthrough] %s" % text)
	say("FAILED: " + text)
	get_tree().quit(1)
