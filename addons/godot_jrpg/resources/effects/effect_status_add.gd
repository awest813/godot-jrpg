class_name EffectStatusAdd extends Effect

@export var status: Status

func apply(target: Battler, _attacker: Battler = null, engine: BattleEngine = null):
	var added := target.add_status(status, engine.rng if engine else null)
	if engine:
		engine.add_event(BattleEvent.Type.STATUS_ADDED, target).status = added

func forecast(scheduler: TurnScheduler, target: Battler) -> void:
	scheduler.get_draft(target).put_status(status.create_runtime_copy())

func is_useful(target: Battler) -> bool:
	return not target.status.any(func(other: Status): return other.name == status.name)
