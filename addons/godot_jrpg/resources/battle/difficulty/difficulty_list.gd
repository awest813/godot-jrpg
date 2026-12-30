## The difficulties that the player can choose when a game starts, from the easiest one. With only one, or none, nobody
## asks.
class_name DifficultyList extends Resource

const DEFAULT := "res://addons/godot_jrpg/resources/battle/difficulty/default_difficulties.tres"

@export var difficulties: Array[Difficulty] = []
## The one that is marked first. It has to be in the list. Battles are tried with it in the Database.
@export var normal: Difficulty

## The one of the project settings.
static func get_for_game() -> DifficultyList:
	return ProjectOptions.get_resource(ProjectOptions.DIFFICULTIES, load(DEFAULT)) as DifficultyList

func get_options() -> Array[Difficulty]:
	return difficulties.filter(func(difficulty: Difficulty): return difficulty != null)

## Null if there are none.
func get_default() -> Difficulty:
	var options := get_options()
	return normal if normal else options[0] if options else null

## The one before it, or null if there is nothing easier.
func get_easier(difficulty: Difficulty) -> Difficulty:
	var options := get_options()
	var place := options.find(difficulty)
	return options[place - 1] if place > 0 else null
