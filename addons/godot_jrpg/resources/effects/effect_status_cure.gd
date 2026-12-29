class_name EffectStatusCure extends Effect

const EDITOR_TEXT := "Cures {status}"
const EDITOR_REQUIRED: PackedStringArray = ["status"]

@export var status: Status

func apply(target: Battler, _attacker: Battler = null, engine: BattleEngine = null):
	if not target.remove_status(status):
		return
	if status.is_dead_state:
		target.current_hp = maxi(target.current_hp, 1)
	if engine:
		engine.add_event(BattleEvent.Type.STATUS_REMOVED, target).status = status

func forecast(scheduler: TurnScheduler, target: Battler) -> void:
	scheduler.get_draft(target).remove_status(status)

func is_useful(target: Battler) -> bool:
	return target.status.any(func(other: Status): return other.name == status.name)
