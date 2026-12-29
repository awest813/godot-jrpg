class_name EffectHeal extends Effect

const EDITOR_TEXT := "Heals {amount} HP"

@export var amount: int = 20

func apply(target: Battler, _attacker: Battler = null, engine: BattleEngine = null):
	# It takes more than that to get up: see [EffectStatusCure].
	if not target.is_alive():
		return
	var before := target.current_hp
	# The battler keeps the value inside its maximum HP.
	target.current_hp += int(amount * engine.use_power()) if engine else amount
	if engine:
		engine.add_event(BattleEvent.Type.HEALED, target).amount = target.current_hp - before

func is_useful(target: Battler) -> bool:
	return target.is_alive() and target.current_hp < target.get_max_hp()
