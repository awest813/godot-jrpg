class_name FormulaEffectCriticalChanceBasic extends FormulaEffectCriticalChance

## The attacker's critical chance minus the defender's critical dodge.
func calculate(param: FormulaEffectCriticalChanceParameter) -> float:
	return clampf((param.attacker.get_critical() - param.defender.get_critical_dodge()) / 100.0, 0.0, 1.0)
