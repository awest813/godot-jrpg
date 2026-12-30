## How hard the battles of a game are. The player chooses it at the start. See [DifficultyList].
class_name Difficulty extends Resource

const EDITOR_TEXT := "{display_name}"

@export var display_name: String = "Normal"
## What the player reads before choosing it.
@export_multiline var description: String
@export_group("Enemies")
## Every enemy has them: more HP, stronger blows...
@export var enemy_traits: TraitList
@export_group("After a battle")
@export_range(0.0, 5.0, 0.05) var xp_rate: float = 1.0
@export_range(0.0, 5.0, 0.05) var money_rate: float = 1.0
