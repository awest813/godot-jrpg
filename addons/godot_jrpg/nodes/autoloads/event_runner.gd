extends Node

func run(command_list: CommandList):
	for command in command_list.commands:
		if command.is_wait:
			await run_and_wait(command)
		else:
			command.resolve()

## Runs a command and waits for its [signal Command.finished], including when the command emits it
## before [method Command.resolve] returns.
func run_and_wait(command: Command) -> void:
	var state := {"is_finished": false}
	command.finished.connect(func(): state.is_finished = true, CONNECT_ONE_SHOT)
	await command.resolve()
	if not state.is_finished:
		await command.finished
