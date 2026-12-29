## Any effect which changes a [Stat] value should use this class.
class_name EffectStatModifier extends Effect

const EDITOR_TEXT := "{stat_name} x{value_multiply}[, {value_add} added]"

## The name for the stat. It must be equal to the name you used in the .tres resource
## file. By default, the stats names are: HP, MP, Attack, Defense, Intelligence, Speed,
## Accuracy, Evasion and Luck.
@export var stat_name: String = "Attack"
## The unique ID for the effect, used to know which buff is the one we are looking for.
@export var effect_id: StringName = &"buff_attack"
## The value if there is a multiplication.
@export var value_multiply: float = 1.0
## The value if there is a sum.
@export var value_add: int = 0
## How many of the target's own turns it lasts. -1 is forever.
@export var duration: int = -1

## Apply the effect.
func apply(target: Battler, _attacker: Battler = null, engine: BattleEngine = null):
	var stat_obj = target.stats.get_stat_by_name(stat_name)
	if stat_obj:
		var before: int = stat_obj.get_value()
		stat_obj.add_modifier(StatModifier.new(effect_id, value_multiply, value_add, duration))
		if engine:
			var event := engine.add_event(BattleEvent.Type.STAT_CHANGED, target)
			event.stat = stat_obj
			event.amount = stat_obj.get_value() - before

func is_useful(target: Battler) -> bool:
	var stat := target.stats.get_stat_by_name(stat_name)
	return stat != null and (effect_id == &"" or not stat.modifiers.any(func(modifier: StatModifier): return modifier.id == effect_id))

func forecast(scheduler: TurnScheduler, target: Battler) -> void:
	apply(scheduler.get_draft(target))
