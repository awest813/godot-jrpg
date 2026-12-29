## For skills that hit with a weapon: a part of the damage of a normal attack.
class_name FormulaEffectDamageAttack extends FormulaEffectDamage

const EDITOR_TEXT := "attack x{multiplier}[, {base_damage} added]"

@export var base_damage: int
@export var multiplier: float = 1.0

func calculate(param: FormulaEffectDamageParameter) -> int:
	var result := base_damage + multiplier * (4 * param.attacker.get_attack() - 2 * param.defender.get_defense())
	return maxi(1, int(result))
