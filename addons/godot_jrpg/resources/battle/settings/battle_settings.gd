class_name BattleSettings extends Resource

## The place where it happens. The root of the scene is a [BattleStage3D]. Empty uses the default one.
@export var stage: PackedScene
@export var music: Music
## How the screen goes from the map to it. Empty uses the one of the game.
@export var transition: BattleTransition
@export var enemies: Array[EnemySettings]
## What happens in the middle of it, like a boss who talks at half of its HP. Each one happens once.
@export var moments: Array[BattleMoment] = []
## Whether the party can run away. Turn it off for bosses.
@export var can_escape: bool = true
## Whether one side can get the first turns, because the other one was surprised. Turn it off for bosses.
@export var allows_surprise: bool = true
## The rules of this battle. Leave it empty to use the default ones.
@export var rules: BattleRules
