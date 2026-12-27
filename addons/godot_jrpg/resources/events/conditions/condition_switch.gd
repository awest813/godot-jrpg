class_name ConditionSwitch extends Condition

const EDITOR_TEXT := "switch \"{switch_name}\" is {value}"
const EDITOR_REQUIRED: PackedStringArray = ["switch_name"]

@export var switch_name: String
@export var value: bool = true

func is_met() -> bool:
	return GameManager.get_switch(switch_name) == value
