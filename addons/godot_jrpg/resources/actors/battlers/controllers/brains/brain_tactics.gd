## Chooses between a list of [Tactic]s: only the ones that make sense now, the urgent ones first, and then
## by chance, according to their weight. Without any, it attacks someone.
##
## The idea of scoring only what the situation allows comes from utility AI, like
## https://github.com/Pennycook/godot-utility-ai (MIT).
class_name BrainTactics extends Brain

@export var tactics: Array[Tactic] = []

func get_action(request: BattleRequest) -> BattleAction:
	var options: Array[Dictionary] = []
	for tactic in tactics:
		var action := tactic.get_action(request) if tactic else null
		if action:
			options.append({tactic = tactic, action = action})
	if options.any(func(option: Dictionary): return option.tactic.is_urgent):
		options = options.filter(func(option: Dictionary): return option.tactic.is_urgent)
	if options.is_empty():
		return BrainDumb.new().get_action(request)
	var total: int = options.reduce(func(sum: int, option: Dictionary): return sum + option.tactic.weight, 0)
	var ticket := request.rng.randi_range(1, total)
	for option in options:
		ticket -= option.tactic.weight
		if ticket <= 0:
			return option.action
	return options.back().action
