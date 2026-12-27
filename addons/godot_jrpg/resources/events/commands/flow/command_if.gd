## Runs one list or the other.
class_name CommandIf extends Command

const EDITOR_MENU := "Flow/If"
const EDITOR_TEXT := "If {condition}"

## Empty is always true.
@export var condition: Condition
@export var then: CommandList
@export var otherwise: CommandList

func execute(context: CommandContext) -> void:
	await EventRunner.run_in(then if condition == null or condition.is_met() else otherwise, context)
