@abstract class_name Command extends Resource

## Whether the next command waits for this one to end.
@export var is_wait: bool = true

## Does what the command is for. It ends when this method returns, so use await for anything that takes
## time.
@abstract func execute(context: CommandContext) -> void
