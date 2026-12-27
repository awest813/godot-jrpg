class_name FormulaHitChanceSigmoid extends FormulaHitChance

func calculate(param: FormulaHitChanceParameter) -> float:
	var diff = param.attacker.get_accuracy() - param.defender.get_evasion()
	return 1.0 / (1.0 + exp(-0.1 * diff))
