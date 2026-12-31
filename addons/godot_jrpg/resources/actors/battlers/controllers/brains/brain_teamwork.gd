## Does something with the others as soon as they are ready, and thinks with another [Brain] the rest of the time. The monsters
## of a [MonsterTeam] use it for their [TeamSkill]s.
class_name BrainTeamwork extends Brain

const EDITOR_REQUIRED: PackedStringArray = ["brain"]

@export var brain: Brain

static func create(_brain: Brain) -> BrainTeamwork:
	var teamwork := BrainTeamwork.new()
	teamwork.brain = _brain
	return teamwork

## The one that needs the most of them goes first.
func get_action(request: BattleRequest) -> BattleAction:
	var best: Array[BattleAction] = []
	var size := 0
	for action in request.get_legal_actions():
		if action is BattleActionTeam and action.members.size() >= size and get_useful_groups(request, action):
			if action.members.size() > size:
				size = action.members.size()
				best.clear()
			best.append(action)
	if best.is_empty():
		return brain.get_action(request)
	var chosen := best[request.rng.randi_range(0, best.size() - 1)]
	var groups := get_useful_groups(request, chosen)
	return chosen.with_targets(groups[request.rng.randi_range(0, groups.size() - 1)])

func get_useful_groups(request: BattleRequest, action: BattleActionTeam) -> Array[Array]:
	return request.get_target_groups(action).filter(func(group: Array): return group.any(action.skill.is_useful))
