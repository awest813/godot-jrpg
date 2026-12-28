class_name Accessory extends ItemEquippable

@export var accessory_type: AccessoryType

func get_slot_name() -> String:
	return "accessory"

func get_type() -> Resource:
	return accessory_type
