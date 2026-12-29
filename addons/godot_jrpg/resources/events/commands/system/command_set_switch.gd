## Remembers something that is true or false, like whether a door is open.
class_name CommandSetSwitch extends Command

const EDITOR_MENU := "Story/Set a switch"
const EDITOR_TEXT := "Switch \"{switch_name}\" = {value}"
const EDITOR_REQUIRED: PackedStringArray = ["switch_name"]

@export var switch_name: String
@export var value: bool = true

func execute(_context: CommandContext) -> void:
	GameManager.set_switch(switch_name, value)
