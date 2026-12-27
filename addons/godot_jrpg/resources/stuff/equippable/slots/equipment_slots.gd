class_name EquipmentSlots extends Resource

## The name of each slot property.
const SLOT_NAMES: PackedStringArray = ["weapon", "armor", "head", "shield", "accessory"]

@export var accessory: AccessorySlot
@export var armor: ArmorSlot
@export var head: HeadSlot
@export var shield: ShieldSlot
@export var weapon: WeaponSlot

## Returns a copy with its own slots. The items inside are shared.
func create_runtime_copy() -> EquipmentSlots:
	var copy := EquipmentSlots.new()
	copy.weapon = weapon.duplicate()
	copy.armor = armor.duplicate()
	copy.head = head.duplicate()
	copy.shield = shield.duplicate()
	copy.accessory = accessory.duplicate()
	return copy
