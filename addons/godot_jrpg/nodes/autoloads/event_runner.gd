extends Node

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

## Runs what a map event does. The player can't move until it ends.
func run_event(event: MapEvent3D) -> void:
	event.is_running = true
	GameManager.change_game_state(GameManager.GameStates.MAP_ACT)
	var context := await run(event.get_commands(), event)
	# The commands can change the map, which frees the event.
	if is_instance_valid(event):
		event.finish(context.is_canceled)
	if GameManager.game_state == GameManager.GameStates.MAP_ACT:
		GameManager.change_game_state(GameManager.GameStates.MAP)
