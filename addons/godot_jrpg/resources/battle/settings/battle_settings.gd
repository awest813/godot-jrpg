class_name BattleSettings extends Resource

@export var background: CompressedTexture2D
@export var background_size: Vector2
@export var music: AudioStream
@export var enemies: Array[EnemySettings]
## The rules of this battle. Leave it empty to use the default ones.
@export var rules: BattleRules
