## One thing that a battler with [BrainTactics] may do: what, to whom and when.
class_name Tactic extends Resource

const EDITOR_TEXT := "{kind}[ {skill}], weight {weight}"

enum Kind {ATTACK, SKILL, DEFEND, FOCUS}
enum Choice {
	ANYONE,
	LEAST_HP, ## Who has the smallest part of their HP.
	MOST_HP,
	NEXT_TO_ACT, ## Who acts first of all the targets. Good for what slows or pushes back.
}

@export var kind: Tactic.Kind = Tactic.Kind.ATTACK
## Only for the kind "Skill". The battler must know it.
@export var skill: Skill
## How often it is chosen, compared with the others that are possible in the same turn.
@export_range(1, 100) var weight: int = 10
## While an urgent one is possible, the others wait.
@export var is_urgent: bool = false
@export var target: Tactic.Choice = Tactic.Choice.ANYONE

@export_group("When")
## The part of the battler's own HP: 0.5 is half.
@export_range(0.0, 1.0, 0.05) var own_hp_from: float = 0.0
@export_range(0.0, 1.0, 0.05) var own_hp_to: float = 1.0
## Only for targets with this part of their HP or less.
@export_range(0.0, 1.0, 0.05) var target_hp_to: float = 1.0
## The first of the battler's own turns when it is possible, and then each how many.
@export_range(1, 20) var first_turn: int = 1
@export_range(1, 20) var every: int = 1
## How many times in a battle. 0 has no limit.
@export_range(0, 20) var max_uses: int = 0

## The action with its targets, or null when it isn't possible or would be wasted now.
func get_action(request: BattleRequest) -> BattleAction:
	var turn := request.history.size() + 1
	var own_hp := get_hp_rate(request.actor)
	if own_hp < own_hp_from or own_hp > own_hp_to or turn < first_turn or (turn - first_turn) % every != 0:
		return null
	var action := find_action(request)
	if action == null or max_uses > 0 and request.count_uses(action) >= max_uses:
		return null
	var groups := request.get_target_groups(action).filter(func(group: Array):
		return group.any(func(battler: Battler): return get_hp_rate(battler) <= target_hp_to and is_useful(battler)))
	return action.with_targets(choose_group(request, groups)) if groups else null

func find_action(request: BattleRequest) -> BattleAction:
	for action in request.get_legal_actions():
		match kind:
			Tactic.Kind.ATTACK when action is BattleActionAttack: return action
			Tactic.Kind.DEFEND when action is BattleActionDefend: return action
			Tactic.Kind.FOCUS when action is BattleActionFocus: return action
			Tactic.Kind.SKILL when action is BattleActionSkill and action.skill == skill: return action
	return null

## Healing someone who is well, or slowing someone who is already slow, would waste the turn.
func is_useful(battler: Battler) -> bool:
	if kind != Tactic.Kind.SKILL or skill.effects == null:
		return true
	return skill.effects.entries.any(func(effect: Effect): return effect and effect.is_useful(battler))

func choose_group(request: BattleRequest, groups: Array[Array]) -> Array[Battler]:
	var chosen: Array[Battler] = []
	match target:
		Tactic.Choice.ANYONE:
			chosen.assign(groups[request.rng.randi_range(0, groups.size() - 1)])
		Tactic.Choice.NEXT_TO_ACT:
			chosen.assign(groups[0])
			for battler in request.preview(20):
				var found := groups.filter(func(group: Array): return group.has(battler))
				if found:
					chosen.assign(found[0])
					break
		_:
			var way := 1.0 if target == Tactic.Choice.LEAST_HP else -1.0
			var get_value := func(group: Array): return way * group.map(get_hp_rate).min()
			chosen.assign(groups.reduce(func(best: Array, group: Array): return group if get_value.call(group) < get_value.call(best) else best))
	return chosen

static func get_hp_rate(battler: Battler) -> float:
	return float(battler.current_hp) / maxi(battler.get_max_hp(), 1)
