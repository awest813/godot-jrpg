class_name FormulaHitChanceFireEmblem extends FormulaHitChance

func calculate(param: FormulaHitChanceParameter) -> float:
	var accuracy = param.attacker.get_accuracy()
	var evasion = param.defender.get_evasion()
	return clampf(accuracy - evasion, param.min_chance, param.max_chance) / 100.0
