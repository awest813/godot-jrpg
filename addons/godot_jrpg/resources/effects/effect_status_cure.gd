class_name EffectStatusCure extends Effect

@export var status: Status

func apply(target: Battler, _attacker: Battler = null, engine: BattleEngine = null):
	if target.remove_status(status) and engine:
		engine.add_event(BattleEvent.Type.STATUS_REMOVED, target).status = status

func forecast(scheduler: TurnScheduler, target: Battler) -> void:
	scheduler.get_draft(target).remove_status(status)

func is_useful(target: Battler) -> bool:
	return target.status.any(func(other: Status): return other.name == status.name)
