## Takes something from the target. From an enemy it is one of its [member Enemy.stealable]. An enemy that does it takes
## an item of the party, and gives it back when it falls. See [method BattleEngine.steal].
class_name EffectSteal extends Effect

const EDITOR_TEXT := "Steals, chance x{rate}"

## Multiplies the chance of each thing: 2 is twice as easy.
@export_range(0.1, 5.0, 0.1) var rate: float = 1.0

func apply(target: Battler, attacker: Battler = null, engine: BattleEngine = null) -> void:
	if engine:
		engine.steal(attacker, target, rate)

func is_useful(target: Battler) -> bool:
	return target is Player or target is Enemy and not target.pockets.is_empty()
