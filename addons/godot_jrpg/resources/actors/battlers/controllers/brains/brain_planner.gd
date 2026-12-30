## Weighs everything it can do now, to anyone, and does what helps most. The numbers say what matters to it, so
## the same brain can be careful, reckless or a healer. It is what the members of the party use to follow a
## [PartyOrder].
##
## The best blow it has is worth 1, and the rest is compared with that.
class_name BrainPlanner extends Brain

## Who falls doesn't act anymore, so it is as good as another blow.
const KILL := 1.0
const STATUS_CURE := 1.2
const REVIVE := 2.5
const SUPPORT := 1.4
## A battle with this many blows left is long, and what lasts some turns is worth it.
const LONG_BATTLE := 6.0
## An item doesn't come back like MP does, so a skill goes first.
const ITEM_COST := 0.4
## A blow would wake up who sleeps.
const WAKE_COST := 0.5

## How much it wants to hurt the enemies.
@export_range(0.0, 3.0, 0.05) var damage: float = 1.0
## How much it wants to heal, to cure and to raise the fallen.
@export_range(0.0, 3.0, 0.05) var care: float = 1.0
## How much it wants to make the party stronger and the enemies weaker.
@export_range(0.0, 3.0, 0.05) var support: float = 1.0
## How much it wants to steal, while an enemy has something left. 0 never steals, because it doesn't help to win.
@export_range(0.0, 5.0, 0.1) var greed: float = 0.0
## Allies with this part of their HP or less need a cure.
@export_range(0.0, 1.0, 0.05) var heals_below: float = 0.5
@export_group("Costs")
@export var uses_mp: bool = true
## How much it thinks of the MP that it will need later. 0 spends all.
@export_range(0.0, 5.0, 0.1) var mp_care: float = 1.0
## Only to heal and cure: the player keeps the rest.
@export var uses_items: bool = false

func get_action(request: BattleRequest) -> BattleAction:
	var options: Array[Dictionary] = []
	for action in request.get_legal_actions():
		if is_allowed(action):
			for group: Array in request.get_target_groups(action):
				options.append({action = action, targets = group, harm = get_harm(request, action, group)})
	# The part of the enemies' HP that its best blow takes tells how long the battle will be.
	var best_harm: float = options.reduce(func(best: float, option: Dictionary): return maxf(best, option.harm.amount), 1.0)
	var hp_left: float = request.get_alive(request.foes).reduce(func(sum: float, foe: Battler): return sum + foe.current_hp, 0.0)
	var length := clampf(hp_left / best_harm / LONG_BATTLE, 0.0, 1.0)
	var best: Array[Dictionary] = []
	var best_score := -INF
	for option in options:
		var score := get_score(request, option, best_harm, length)
		if score > best_score + 0.001:
			best.clear()
			best_score = score
		if score > best_score - 0.001:
			best.append(option)
	var chosen := best[request.rng.randi_range(0, best.size() - 1)]
	var targets: Array[Battler] = []
	targets.assign(chosen.targets)
	return chosen.action.with_targets(targets)

## Running away, changing places and spending a turn to focus are left to the player.
func is_allowed(action: BattleAction) -> bool:
	# Nobody spends the charge of someone who chooses for themselves.
	if action is BattleActionTeam and action.members.any(func(member: Battler): return member is Player and member.order == null):
		return false
	if action is BattleActionSkill:
		return uses_mp or action.skill.mp_cost == 0
	if action is BattleActionItem:
		return uses_items and action.get_target().side in [Target.Side.ALLIES, Target.Side.SELF]
	return action is BattleActionAttack or action is BattleActionDefend

func get_score(request: BattleRequest, option: Dictionary, best_harm: float, length: float) -> float:
	var action: BattleAction = option.action
	var score: float = damage * (option.harm.amount / best_harm + option.harm.kills * KILL)
	# With everything else equal, the weakest goes first, and the quick action.
	if option.harm.amount > 0.0:
		score += 0.1 * (1.0 - Tactic.get_hp_rate(option.targets[0]))
		score -= support * WAKE_COST * option.targets.filter(func(target: Battler): return is_helpless(target)).size() / option.targets.size()
	score -= 0.02 * action.get_rank(request.rules)
	for effect in action.get_effects():
		if effect is EffectSteal and option.targets.any(func(target: Battler): return target in request.foes and effect.is_useful(target)):
			score += greed
		score += care * get_care(request, effect, option.targets)
		if not action is BattleActionItem:
			score += support * length * get_support(request, action, effect, option.targets)
	if action is BattleActionSkill and action.skill.mp_cost > 0:
		score -= mp_care * action.skill.mp_cost / maxf(request.actor.current_mp, 1.0)
	elif action is BattleActionItem:
		score -= ITEM_COST
	return score

## It can't act, and a blow would end that.
func is_helpless(target: Battler) -> bool:
	return target.is_stunned() and target.status.any(func(status: Status): return status.is_ended_by_damage)

# --- Harm ---
## The [code]amount[/code] of damage that it does, for each turn it takes, and how many it [code]kills[/code]. What
## hurts an ally counts against it.
func get_harm(request: BattleRequest, action: BattleAction, targets: Array) -> Dictionary:
	var result := {amount = 0.0, kills = 0.0}
	var ranks := action.get_rank(request.rules)
	if action is BattleActionTeam:
		for member: Battler in action.get_others():
			ranks += action.get_extra_rank(member)
	var time := float(ranks) / request.rules.attack_rank
	var power := request.rules.get_focus_multiplier(request.actor.focus) if action.uses_focus() else 1.0
	for target: Battler in targets:
		if not target.is_alive():
			continue
		var way := 1.0 if target in request.foes else -1.0
		for hit in get_hits(request, action, target):
			var amount: float = hit.amount * power
			result.amount += way * minf(amount, target.current_hp) * hit.chance / time
			if amount >= target.current_hp:
				result.kills += way * hit.chance
				break
	return result

## Each blow of an action, with its [code]chance[/code].
func get_hits(request: BattleRequest, action: BattleAction, target: Battler) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var calculator := request.rules.damage_calculator
	if action is BattleActionAttack:
		var param := FormulaHitChanceParameter.new()
		param.attacker = request.actor
		param.defender = target
		hits.append({amount = calculator.estimate_physical_damage(request.actor, target), chance = request.rules.hit_chance_formula.calculate(param)})
		return hits
	var arrives := 1.0 if action.is_close() else 1.0 - clampf(target.get_reflection() / 100.0, 0.0, 1.0)
	for part in action.get_parts():
		hits.append_array(get_part_hits(request, part, target, arrives))
	return hits

## [param arrives] is the chance that nobody sends it back.
func get_part_hits(request: BattleRequest, part: BattleAction.Part, target: Battler, arrives: float) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	for effect in part.effects.entries if part.effects else []:
		if effect is EffectDamage:
			var chance := 1.0
			if effect.chance_formula:
				var param := FormulaEffectChanceParameter.new()
				param.attacker = part.doer
				param.defender = target
				chance = effect.chance_formula.calculate(param)
			hits.append({amount = request.rules.damage_calculator.estimate_effect_damage(effect, part.doer, target) * part.power, chance = chance * arrives})
		elif effect is EffectStatusAdd and effect.status and effect.status.is_dead_state and effect.is_useful(target):
			hits.append({amount = target.current_hp, chance = effect.chance / 100.0 * arrives})
	return hits

# --- Help ---
func get_care(request: BattleRequest, effect: Effect, targets: Array) -> float:
	var sum := 0.0
	for target: Battler in targets:
		var is_ally := target in request.allies
		if not effect.is_useful(target):
			continue
		if effect is EffectHeal:
			var rate := Tactic.get_hp_rate(target)
			var healed := minf(effect.amount, target.get_max_hp() - target.current_hp) / target.get_max_hp()
			if not is_ally:
				sum -= healed
			elif rate <= heals_below:
				sum += 1.0 + 1.5 * (heals_below - rate) / maxf(heals_below, 0.01) + healed
		elif effect is EffectStatusCure:
			sum += (1.0 if is_ally else -1.0) * (REVIVE if effect.status.is_dead_state else STATUS_CURE)
	return sum

## What changes how the battle goes for some turns, and isn't there yet.
func get_support(request: BattleRequest, action: BattleAction, effect: Effect, targets: Array) -> float:
	var sum := 0.0
	var side := action.get_target().side
	for target: Battler in targets:
		if not target.is_alive() or not effect.is_useful(target):
			continue
		var is_ally := target in request.allies
		var way := 1.0 if is_ally else -1.0
		if effect is EffectStatModifier:
			sum += way * signf(effect.value_multiply - 1.0 + effect.value_add)
		elif effect is EffectTurnDelay:
			sum += -way * effect.ranks * 0.1
		# Whoever made the skill knows if it is good or bad. For both sides it can't be told.
		elif (effect is EffectStatusAdd and not effect.status.is_dead_state) and side in ([Target.Side.ALLIES, Target.Side.SELF] if is_ally else [Target.Side.ENEMIES]):
			sum += effect.chance / 100.0
		elif effect is EffectCharge:
			sum += way * signf(effect.charge + effect.focus) * 0.4
	# Everybody is better than one, but not as many times as they are.
	return SUPPORT * sum / targets.size() * (1.0 + 0.1 * (targets.size() - 1))
