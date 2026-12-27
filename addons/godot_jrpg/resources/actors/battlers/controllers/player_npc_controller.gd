## A party member that fights alone, thinking with a [Brain].
class_name PlayerNPCController extends PlayerController

@export var brain: Brain

func choose(request: BattleRequest) -> BattleAction:
	return brain.get_action(request)
