class_name CommandSetSwitch extends Command

@export var switch_name: String
@export var value: bool = true

func execute(_context: CommandContext) -> void:
	GameManager.set_switch(switch_name, value)
