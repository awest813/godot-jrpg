## Attacks a random foe, but sometimes uses one of its skills.
class_name BrainSkills extends Brain

@export_range(0.0, 1.0, 0.05) var skill_chance: float = 0.35

func get_action(request: BattleRequest) -> BattleAction:
	var skills := request.get_legal_actions().filter(func(action: BattleAction): return action is BattleActionSkill)
	var action: BattleAction = BattleActionAttack.new(request.actor)
	if skills and request.rng.randf() < skill_chance:
		action = skills[request.rng.randi_range(0, skills.size() - 1)]
	var groups := request.get_target_groups(action)
	return action.with_targets(groups[request.rng.randi_range(0, groups.size() - 1)])
