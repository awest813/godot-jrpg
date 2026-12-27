## An enemy that thinks with a [Brain].
class_name EnemyAIController extends EnemyController

@export var brain: Brain

func choose(request: BattleRequest) -> BattleAction:
	return brain.get_action(request)
