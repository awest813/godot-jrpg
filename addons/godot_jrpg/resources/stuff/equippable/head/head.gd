class_name Head extends ItemEquippable

@export var head_type: HeadType

func get_slot_name() -> String:
	return "head"

func get_type() -> Resource:
	return head_type
