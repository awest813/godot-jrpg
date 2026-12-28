class_name BattleSettings extends Resource

## The place where it happens. The root of the scene is a [BattleStage3D]. Empty uses the default one.
@export var stage: PackedScene
@export var music: Music
@export var enemies: Array[EnemySettings]
## Whether the party can run away. Turn it off for bosses.
@export var can_escape: bool = true
## The rules of this battle. Leave it empty to use the default ones.
@export var rules: BattleRules
