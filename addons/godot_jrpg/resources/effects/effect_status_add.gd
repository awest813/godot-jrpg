class_name EffectStatusAdd extends Effect

const EDITOR_TEXT := "Gives {status} ({chance}%)"
const EDITOR_REQUIRED: PackedStringArray = ["status"]

@export var status: Status
## How often it works, from 0 to 100. A [TraitStatusCancel] always stops it.
@export_range(0.0, 100.0, 1.0) var chance: float = 100.0

func apply(target: Battler, _attacker: Battler = null, engine: BattleEngine = null):
	if engine:
		engine.add_status(target, status, chance)
	elif randf() * 100.0 < chance:
		target.add_status(status)

## The preview only shows what is sure.
func forecast(scheduler: TurnScheduler, target: Battler) -> void:
	if chance >= 100.0 and not target.is_immune_to(status):
		scheduler.get_draft(target).put_status(status.create_runtime_copy())

func is_useful(target: Battler) -> bool:
	return not target.is_immune_to(status) and not target.status.any(func(other: Status): return other.name == status.name)
