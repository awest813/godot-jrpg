## A person chooses, using whatever shows the battle.
class_name PlayerManualController extends PlayerController

func choose(request: BattleRequest) -> BattleAction:
	return await request.presenter.ask(request)
