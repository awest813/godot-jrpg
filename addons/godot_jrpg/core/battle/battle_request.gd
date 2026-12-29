## The question "what does this battler do now?", with everything needed to answer it. A
## [BattlerController] answers it with one of the actions and one of its groups of targets:
## [codeblock]
## var action := request.get_legal_actions()[0]
## return action.with_targets(request.get_target_groups(action)[0])
## [/codeblock]
class_name BattleRequest extends RefCounted

var actor: Battler
## Everyone on the actor's side, the actor included. Some may be dead.
var allies: Array[Battler] = []
## Everyone on the other side. Some may be dead.
var foes: Array[Battler] = []
## Everything the actor knows, even what it can't do now. See [method BattleAction.can_use].
var actions: Array[BattleAction] = []
var turn_number: int = 0
## What the actor already did in this battle.
var history: Array[BattleAction] = []
## Use this for every random choice, so a battle can be repeated.
var rng: RandomNumberGenerator
var presenter: BattlePresenter
var scheduler: TurnScheduler
## To work out what an action would do.
var rules: BattleRules

func get_legal_actions() -> Array[BattleAction]:
	return actions.filter(func(action: BattleAction): return action.can_use() and not get_target_groups(action).is_empty())

## How many times the actor did the same action, to anyone.
func count_uses(action: BattleAction) -> int:
	return history.filter(func(done: BattleAction): return done.is_same_as(action)).size()

func get_alive(battlers: Array[Battler]) -> Array[Battler]:
	return battlers.filter(func(battler: Battler): return battler.is_alive())

## The choices of targets for an action. Each one is an [code]Array[Battler][/code]: with a single battler
## when the action has one target, or with everyone it hits.
func get_target_groups(action: BattleAction) -> Array[Array]:
	var target := action.get_target()
	var side_foes := foes if target.include_dead else get_alive(foes)
	var side_allies := allies if target.include_dead else get_alive(allies)
	var everyone: Array[Battler] = side_foes + side_allies
	var just_actor: Array[Battler] = [actor]

	var sides: Array[Array] = []
	match target.side:
		Target.Side.ENEMIES: sides = [side_foes]
		Target.Side.ALLIES: sides = [side_allies]
		Target.Side.BOTH: sides = [side_foes, side_allies]
		Target.Side.SELF: return [just_actor]
		Target.Side.EVERYONE: return [everyone]

	var groups: Array[Array] = []
	for side: Array[Battler] in sides:
		if side.is_empty():
			continue
		if target.scope == Target.Scope.ALL:
			groups.append(side)
		else:
			for battler in side:
				var just_one: Array[Battler] = [battler]
				groups.append(just_one)
	return groups

func is_legal(choice: BattleAction) -> bool:
	return choice != null and choice.actor == actor \
			and get_legal_actions().any(func(action: BattleAction): return action.is_same_as(choice)) \
			and get_target_groups(choice).has(choice.targets)

## The next turns if the actor did this, assuming it hits and nobody dies. Nothing changes, so it can be
## called while the player is still choosing. See [method TurnScheduler.preview].
func preview(count: int, action: BattleAction = null, targets: Array[Battler] = []) -> Array[Battler]:
	return scheduler.preview(count, action, targets)
