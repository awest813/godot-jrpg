## What someone else does in a [TeamSkill], after the one who starts it.
class_name TeamPart extends Resource

const EDITOR_TEXT := "{player}: {skill}[, x{power}]"
const EDITOR_REQUIRED: PackedStringArray = ["player", "skill"]

## A [Player], or an [Enemy] for what the monsters of the player do.
@export var player: Battler
## Its effects, its animation and how it looks. Its cost and its targets don't matter here.
@export var skill: Skill
## How many times stronger it is than when they do it alone.
@export_range(0.1, 10.0, 0.1) var power: float = 1.0
## How much longer they wait for their next turn. 0 doesn't change it.
@export_range(0, 10) var rank: int = 1
