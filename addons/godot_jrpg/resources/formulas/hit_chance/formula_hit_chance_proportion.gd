class_name FormulaHitChanceProportion extends FormulaHitChance

func calculate(param: FormulaHitChanceParameter) -> float:
	var accuracy = param.attacker.get_accuracy()
	var evasion = param.defender.get_evasion()
	var base_chance = param.base_chance
	return clampf(base_chance * accuracy / maxf(evasion, 1.0), param.min_chance, param.max_chance) / 100.0
