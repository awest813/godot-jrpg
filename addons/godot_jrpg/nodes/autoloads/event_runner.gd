extends Node

## How long the camera takes to go back to the player after an event, in seconds.
const CAMERA_RETURN_TIME := 0.6

## The map event that is running, or null.
var current_event: MapEvent3D

## Runs the commands in order. [param source] is the map event that started them, if any.
func run(command_list: CommandList, source: Node = null) -> CommandContext:
	var context := CommandContext.new(source, SceneFlow.get_active_scene())
	await run_in(command_list, context)
	return context

## Runs a list as a part of another one, with the same context. Commands with branches use it.
func run_in(command_list: CommandList, context: CommandContext) -> void:
	if command_list == null:
		return
	for command in command_list.commands:
		if context.is_canceled or context.is_breaking:
			break
		if command == null:
			continue
		if command.is_wait:
			await command.execute(context)
		else:
			command.execute(context)

## Opens a menu in the middle of an event and waits until it closes.
func show_menu(menu: Control) -> void:
	GameManager.change_game_state(GameManager.GameStates.MENU)
	get_tree().root.add_child(menu)
	await menu.tree_exited
	# Closing a menu lets the player walk, but the event goes on.
	GameManager.change_game_state(GameManager.GameStates.MAP_ACT)

## Runs what a map event does. The player can't move until it ends. [param action] is something else to do with it, like
## a [Pickpocket], which gets the context.
func run_event(event: MapEvent3D, action: Callable = Callable()) -> void:
	event.is_running = true
	current_event = event
	if not event.keeps_mount:
		for player: FieldPlayer3D in get_tree().get_nodes_in_group("player"):
			player.riding.stop_now()
	GameManager.change_game_state(GameManager.GameStates.MAP_ACT)
	var context := CommandContext.new(event, SceneFlow.get_active_scene())
	if action.is_valid():
		await action.call(context)
		# What it does itself hasn't happened.
		context.cancel()
	elif event.is_locked() and not await event.unlock(context):
		context.cancel()
	else:
		event.begin()
		await run_in(event.get_commands(), context)
	current_event = null
	finish_view()
	# The commands can change the map, which frees the event.
	if is_instance_valid(event):
		event.finish(context.is_canceled)
	if GameManager.game_state == GameManager.GameStates.MAP_ACT:
		GameManager.change_game_state(GameManager.GameStates.MAP)

## What the event did to the camera and the screen doesn't stay after it.
func finish_view() -> void:
	CommandFade.show_screen()
	var map := SceneFlow.get_active_scene() as Map3D
	if map:
		map.scene_camera.release(CAMERA_RETURN_TIME)
