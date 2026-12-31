class_name BattleSettings extends Resource

## The place where it happens. The root of the scene is a [BattleStage3D]. Empty uses the default one.
@export var stage: PackedScene
@export var music: Music
## The level that the party will probably have there. Only the editor uses it, to tell how hard the battle is.
@export_range(1, 99) var expected_level: int = 1
## How the screen goes from the map to it. Empty uses the one of the game.
@export var transition: BattleTransition
@export var enemies: Array[EnemySettings]
## What happens in the middle of it, like a boss who talks at half of its HP. Each one happens once.
@export var moments: Array[BattleMoment] = []
## Whether the party can run away. Turn it off for bosses.
@export var can_escape: bool = true
## Whether one side can get the first turns, because the other one was surprised. Turn it off for bosses.
@export var allows_surprise: bool = true
## Whether the party can call the monsters that joined the player. Turn it off for what it must do alone.
@export var allows_monster_team: bool = true
## After a defeat, the player can fight it again with the party as it was before. Turn it off for a game that must hurt.
@export var can_retry: bool = true
## The rules of this battle. Leave it empty to use the default ones.
@export var rules: BattleRules

## What each member gets for winning, without the ones who arrive later.
func get_xp() -> int:
	return enemies.reduce(func(total: int, entry: EnemySettings): return total + (entry.enemy.xp if entry and entry.enemy else 0), 0)
