## Does anything it can, to anyone it can. Made for simulations that must try every action.
class_name BrainRandom extends Brain

func get_action(request: BattleRequest) -> BattleAction:
	var actions := request.get_legal_actions()
	var action := actions[request.rng.randi_range(0, actions.size() - 1)]
	var groups := request.get_target_groups(action)
	return action.with_targets(groups[request.rng.randi_range(0, groups.size() - 1)])
