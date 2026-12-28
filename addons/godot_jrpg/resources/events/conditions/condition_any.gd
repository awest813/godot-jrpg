class_name ConditionAny extends Condition

const EDITOR_TEXT := "any of: {conditions}"

@export var conditions: Array[Condition] = []

func is_met() -> bool:
	return conditions.any(func(condition: Condition): return condition.is_met())
