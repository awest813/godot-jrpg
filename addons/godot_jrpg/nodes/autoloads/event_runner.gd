extends Node

## Runs the commands in order. [param source] is the map event that started them, if any.
func run(command_list: CommandList, source: Node = null) -> CommandContext:
	var context := CommandContext.new(source, SceneFlow.get_active_scene())
	for command in command_list.commands:
		if context.is_canceled:
			break
		if command.is_wait:
			await command.execute(context)
		else:
			command.execute(context)
	return context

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
