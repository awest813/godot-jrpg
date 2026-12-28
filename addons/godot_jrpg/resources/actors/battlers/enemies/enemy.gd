## Class that describes info for an enemy. It's like an enemy character sheet.
class_name Enemy extends Battler

@export var loot: Array[Loot]
@export var money: int
@export var xp: int
## What everybody who fought earns in their class.
@export var class_points: int = 1
