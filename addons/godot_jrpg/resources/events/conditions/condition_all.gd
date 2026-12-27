class_name ConditionAll extends Condition

const EDITOR_TEXT := "all of: {conditions}"

@export var conditions: Array[Condition] = []

func is_met() -> bool:
	return conditions.all(func(condition: Condition): return condition.is_met())
