## Attacks a random foe, but sometimes uses one of its skills. It doesn't heal who is well.
class_name BrainSkills extends Brain

@export_range(0.0, 1.0, 0.05) var skill_chance: float = 0.35

func get_action(request: BattleRequest) -> BattleAction:
	var options: Array[BattleAction] = []
	if request.rng.randf() < skill_chance:
		options = request.get_legal_actions().filter(func(action: BattleAction):
			return action is BattleActionSkill and not get_useful_groups(request, action).is_empty())
	if options.is_empty():
		return BrainDumb.new().get_action(request)
	var chosen := options[request.rng.randi_range(0, options.size() - 1)]
	var groups := get_useful_groups(request, chosen)
	return chosen.with_targets(groups[request.rng.randi_range(0, groups.size() - 1)])

func get_useful_groups(request: BattleRequest, action: BattleActionSkill) -> Array[Array]:
	return request.get_target_groups(action).filter(func(group: Array): return group.any(action.skill.is_useful))
