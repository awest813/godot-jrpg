## The monsters that the player can read about, in the order of their numbers. Its menu fills itself while they play: see
## [MonsterLog] for what they know.
##
## An enemy that isn't here is a secret: nothing tells the player that it is missing. See [ProjectOptions] for the
## book of the game.
class_name MonsterBook extends Resource

@export var display_name: String = "Monsters"
## The first one is number 1.
@export var enemies: Array[Enemy] = []

## The ones that the player met.
func get_known(monsters: MonsterLog) -> Array[Enemy]:
	return enemies.filter(func(enemy: Enemy): return enemy and monsters.is_known(enemy))

func get_beaten(monsters: MonsterLog) -> Array[Enemy]:
	return enemies.filter(func(enemy: Enemy): return enemy and monsters.get_beaten(enemy) > 0)
