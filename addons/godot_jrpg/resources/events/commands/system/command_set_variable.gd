## Remembers a number, like how many bells were found.
class_name CommandSetVariable extends Command

const EDITOR_MENU := "Story/Change a variable"
const EDITOR_TEXT := "Variable \"{variable_name}\": {operation} {value}"
const EDITOR_REQUIRED: PackedStringArray = ["variable_name"]

enum Operation {SET, ADD, SUBTRACT}

@export var variable_name: String
@export var operation: Operation = Operation.SET
@export var value: int = 0

func execute(_context: CommandContext) -> void:
	var before := GameManager.get_variable(variable_name)
	match operation:
		Operation.SET: GameManager.set_variable(variable_name, value)
		Operation.ADD: GameManager.set_variable(variable_name, before + value)
		Operation.SUBTRACT: GameManager.set_variable(variable_name, before - value)
