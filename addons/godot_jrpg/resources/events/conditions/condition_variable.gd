class_name ConditionVariable extends Condition

const EDITOR_TEXT := "variable \"{variable_name}\" {comparison} {value}"
const EDITOR_REQUIRED: PackedStringArray = ["variable_name"]

enum Comparison {EQUAL, NOT_EQUAL, AT_LEAST, AT_MOST}

@export var variable_name: String
@export var comparison: Comparison = Comparison.AT_LEAST
@export var value: int = 1

func is_met() -> bool:
	var current := GameManager.get_variable(variable_name)
	match comparison:
		Comparison.EQUAL: return current == value
		Comparison.NOT_EQUAL: return current != value
		Comparison.AT_LEAST: return current >= value
	return current <= value

func get_progress() -> Vector2i:
	return Vector2i(GameManager.get_variable(variable_name), value) if comparison == Comparison.AT_LEAST else Vector2i.ZERO
