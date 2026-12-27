## The same amount every level.
class_name FormulaStatGrowthLinear extends StatGrowth

@export var per_level: float = 1.0

func calculate(param: FormulaStatGrowthParameter) -> int:
	return int((param.level - 1) * per_level)
