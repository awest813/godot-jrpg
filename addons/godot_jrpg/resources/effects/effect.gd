@abstract class_name Effect extends Resource

@export var elements: Array[Element]

@warning_ignore("unused_parameter")
func apply(target: Battler, attacker: Battler = null, engine: BattleEngine = null):
	pass

## Whether it would change something in the target now. A [Tactic] doesn't waste turns.
@warning_ignore("unused_parameter")
func is_useful(target: Battler) -> bool:
	return true

## Repeats what the effect does to the turn order, for previews. To change the battler, change
## [method TurnScheduler.get_draft] instead of the target. Effects that don't touch turns can skip this.
@warning_ignore("unused_parameter")
func forecast(scheduler: TurnScheduler, target: Battler) -> void:
	pass
