class_name FormulaEffectChanceBasic extends FormulaEffectChance

## The chance to hit: 100% minus the defender's effect dodge.
func calculate(param: FormulaEffectChanceParameter) -> float:
	return 1.0 - clampf(param.defender.get_effect_dodge() / 100.0, 0.0, 1.0)
