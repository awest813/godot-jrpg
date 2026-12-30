## The fish that the player can look for, in the order of their numbers. One that isn't here is a secret. See
## [ProjectOptions] for the one of the game, and [FishLog] for what the player caught.
class_name FishBook extends Resource

@export var display_name: String = "Fish"
@export var fish: Array[Fish] = []

func get_caught(log_of_game: FishLog) -> Array[Fish]:
	return fish.filter(func(kind: Fish): return kind and log_of_game.get_caught(kind) > 0)
