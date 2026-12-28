## Spends the turn gathering strength: the next blow or cure is stronger. It can be done more than once.
class_name BattleActionFocus extends BattleAction

var target := Target.new()
## See [member BattleRules.focus_multipliers].
var multipliers: Array[float] = []

func _init(_actor: Battler = null, _multipliers: Array[float] = []) -> void:
	super(_actor)
	multipliers = _multipliers
	target.side = Target.Side.SELF
	targets = [actor]

func get_rank(rules: BattleRules) -> int:
	return rules.focus_rank

func get_target() -> Target:
	return target

func get_charge(rules: BattleRules) -> int:
	return rules.charge_on_focus

func can_use() -> bool:
	return actor.focus < multipliers.size()

## What the next move would be multiplied by.
func get_next_multiplier() -> float:
	return multipliers[mini(actor.focus, multipliers.size() - 1)]

func perform(engine: BattleEngine) -> void:
	engine.change_focus(actor, 1)

func get_label() -> String:
	return "Focus"
