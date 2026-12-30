## Class that describes info for an enemy. It's like an enemy character sheet.
class_name Enemy extends Battler

@export var loot: Array[Loot]
## What someone with an [EffectSteal] can take from it: each one once in a battle, and the rarest is tried first. The
## chance is the one of each try.
@export var stealable: Array[Loot]
@export var money: int
@export var xp: int
## What everybody who fought earns in their class.
@export var class_points: int = 1

## What is left to steal in this battle, from the rarest to the easiest.
var pockets: Array[Loot] = []
## What it stole from the party.
var stolen: Array[Stuff] = []

func fill_pockets(things: Array[Loot]) -> void:
	pockets = things.filter(func(loot: Loot): return loot and loot.item)
	pockets.sort_custom(func(a: Loot, b: Loot): return a.chance < b.chance)
