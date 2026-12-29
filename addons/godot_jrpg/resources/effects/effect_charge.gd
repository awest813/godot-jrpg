## Fills or empties what the target has gathered: the charge of its strong moves and its focus.
class_name EffectCharge extends Effect

const EDITOR_TEXT := "Charge {charge}[, focus {focus}]"

## A strong move needs 100.
@export_range(-100, 100) var charge: int = 0
## How many times the target focuses. A negative one takes them away.
@export_range(-5, 5) var focus: int = 0

func apply(target: Battler, _attacker: Battler = null, engine: BattleEngine = null) -> void:
	if engine == null:
		target.charge += charge
		return
	if charge != 0:
		engine.change_charge(target, charge)
	if focus != 0:
		engine.change_focus(target, focus)

func is_useful(target: Battler) -> bool:
	return charge > 0 and target.has_strong_move() and target.charge < Battler.MAX_CHARGE \
			or charge < 0 and target.charge > 0 or focus > 0 or focus < 0 and target.focus > 0
