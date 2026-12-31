class_name EnemySettings extends Resource

const EDITOR_TEXT := "[{nickname}, ]{enemy}"

@export var enemy: Enemy
## A name for this one, like for a [TeamMonster]. Empty is the one of the enemy.
@export var nickname: String = ""
## Moves it from its place in the line. X is to its right, and negative Z is towards the party. In metres.
@export var offset: Vector3
@export_range(0.1, 5.0, 0.05, "or_greater") var model_scale: float = 1.0
