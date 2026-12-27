## Attacks a random foe.
class_name BrainDumb extends Brain

func get_action(request: BattleRequest) -> BattleAction:
	var action := BattleActionAttack.new(request.actor)
	var groups := request.get_target_groups(action)
	return action.with_targets(groups[request.rng.randi_range(0, groups.size() - 1)])
