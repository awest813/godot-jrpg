@abstract class_name ItemEquippable extends Stuff

## The base values are added to the stats of whoever has it equipped.
@export var stats_modifiers: Stats
@export var traits: TraitList

func equip():
	pass

func unequip():
	pass
