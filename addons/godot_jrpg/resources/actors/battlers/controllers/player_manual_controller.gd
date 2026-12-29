## A person chooses, using whatever shows the battle. A member with a [member Player.order] follows it, unless the person
## takes over.
class_name PlayerManualController extends PlayerController

func choose(request: BattleRequest) -> BattleAction:
	var player := request.actor as Player
	if player and player.order and player.order.brain and not request.presenter.is_taking_over():
		return player.order.brain.get_action(request)
	return await request.presenter.ask(request)
