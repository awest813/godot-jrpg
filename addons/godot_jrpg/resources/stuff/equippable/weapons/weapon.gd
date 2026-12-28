class_name Weapon extends ItemEquippable

@export var weapon_type: WeaponType
## Takes both hands, so its user can't have a shield.
@export var is_two_handed: bool = false
## The elements of a normal attack, besides the ones of its user.
@export var elements: Array[Element] = []
## Shown on whoever is attacked, besides the hit.
@export var vfx: VFX
## The model of the other hand, for a pair of weapons.
@export var other_hand_model: PackedScene

func get_slot_name() -> String:
	return "weapon"

func get_type() -> Resource:
	return weapon_type
