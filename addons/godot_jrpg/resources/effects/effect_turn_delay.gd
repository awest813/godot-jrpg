## Moves the target's next turn away, or closer with a negative value.
class_name EffectTurnDelay extends Effect

const EDITOR_TEXT := "Moves the next turn by {ranks}"

## Measured like the rank of an action, so 3 is the wait after a normal attack.
@export_range(-10.0, 10.0, 0.5) var ranks: float = 1.5

func apply(target: Battler, _attacker: Battler = null, engine: BattleEngine = null) -> void:
	if engine:
		engine.delay_turn(target, ranks)

func forecast(scheduler: TurnScheduler, target: Battler) -> void:
	scheduler.push_back(target, ranks)
