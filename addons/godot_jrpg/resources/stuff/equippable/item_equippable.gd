## Something that a [Player] wears. A trait on it also counts for whoever wears it: with a
## [TraitCanUseSkill], for example, a sword teaches a skill while it is in the hand.
@abstract class_name ItemEquippable extends Stuff

## The base values are added to the stats of whoever has it equipped.
@export var stats_modifiers: Stats
@export var traits: TraitList
## How a weapon or a shield looks in the hand. Without one, the character keeps what its own model has.
@export var model: PackedScene

## The property of [EquipmentSlots] where it goes.
@abstract func get_slot_name() -> String

## Its kind, which decides who can wear it. Can be null.
@abstract func get_type() -> Resource
