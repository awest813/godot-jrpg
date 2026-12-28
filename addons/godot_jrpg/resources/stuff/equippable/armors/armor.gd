class_name Armor extends ItemEquippable

@export var armor_type: ArmorType

func get_slot_name() -> String:
	return "armor"

func get_type() -> Resource:
	return armor_type
