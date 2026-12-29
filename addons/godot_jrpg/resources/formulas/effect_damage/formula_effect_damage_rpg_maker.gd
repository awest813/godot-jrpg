class_name FormulaEffectDamageRPGMaker extends FormulaEffectDamage

const EDITOR_TEXT := "power {base_damage}"

@export var base_damage: int

func calculate(param: FormulaEffectDamageParameter) -> int:
	var atk = param.attacker.get_intelligence()
	var def = param.defender.get_intelligence()
	var result = base_damage + (4 * atk) - (2 * def)
	return max(1, result)
