## Something a battler can do in its turn.
@abstract class_name BattleAction extends RefCounted

var actor: Battler
var targets: Array[Battler] = []

func _init(_actor: Battler = null) -> void:
	actor = _actor

func with_targets(_targets: Array[Battler]) -> BattleAction:
	targets = _targets
	return self

## How long the actor waits after it. See [BattleRules].
@abstract func get_rank(rules: BattleRules) -> int

## Who can be chosen as a target.
@abstract func get_target() -> Target

## Does it. This only changes the battlers and adds events: it never waits.
@abstract func perform(engine: BattleEngine) -> void

@abstract func get_label() -> String

## How much of the actor's strong moves it charges.
@warning_ignore("unused_parameter")
func get_charge(rules: BattleRules) -> int:
	return 0

## Whether it is stronger after focusing.
func uses_focus() -> bool:
	return false

## Whether the actor goes near its targets, who can strike back.
func is_close() -> bool:
	return false

## Whether the actor can pay for it.
func can_use() -> bool:
	return true

## The skill or item used, or null.
func get_data() -> Resource:
	return null

func is_same_as(other: BattleAction) -> bool:
	return get_script() == other.get_script() and get_data() == other.get_data()

## Repeats what the action does to the turn order on the drafts of a preview.
@warning_ignore("unused_parameter")
func forecast(scheduler: TurnScheduler, _targets: Array[Battler]) -> void:
	pass

func forecast_effects(scheduler: TurnScheduler, effects: EffectList, _targets: Array[Battler]) -> void:
	if effects == null:
		return
	for target in _targets:
		for effect in effects.entries:
			if effect:
				effect.forecast(scheduler, target)

## The targets that the action can still affect. An earlier hit may have changed that.
func can_affect(target: Battler) -> bool:
	return target.is_alive() or get_target().include_dead
