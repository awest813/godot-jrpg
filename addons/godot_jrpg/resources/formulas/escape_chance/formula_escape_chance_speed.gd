## A party as fast as the enemies has [member base_chance], and one that is twice as fast has twice that.
## Each failed attempt makes the next one easier.
class_name FormulaEscapeChanceSpeed extends FormulaEscapeChance

@export_range(0.0, 1.0, 0.05) var base_chance: float = 0.5
@export_range(0.0, 1.0, 0.05) var chance_per_attempt: float = 0.2

func calculate(param: FormulaEscapeChanceParameter) -> float:
	var chance := base_chance * get_average_speed(param.players) / maxf(get_average_speed(param.enemies), 1.0)
	return clampf(chance + chance_per_attempt * param.failed_attempts, 0.0, 1.0)

func get_average_speed(battlers: Array[Battler]) -> float:
	var total: int = 0
	for battler in battlers:
		total += battler.get_speed()
	return float(total) / maxi(battlers.size(), 1)
