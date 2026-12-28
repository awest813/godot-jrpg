class_name Shield extends ItemEquippable

@export var shield_type: ShieldType

func get_slot_name() -> String:
	return "shield"

func get_type() -> Resource:
	return shield_type
