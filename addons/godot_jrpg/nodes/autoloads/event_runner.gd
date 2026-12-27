extends Node

## Runs the commands in order. [param source] is the map event that started them, if any.
func run(command_list: CommandList, source: Node = null) -> void:
	var context := CommandContext.new(source, SceneFlow.get_active_scene())
	for command in command_list.commands:
		if context.is_canceled:
			return
		if command.is_wait:
			await command.execute(context)
		else:
			command.execute(context)
