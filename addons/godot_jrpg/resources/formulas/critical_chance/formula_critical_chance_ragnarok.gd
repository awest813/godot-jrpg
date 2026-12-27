class_name FormulaCriticalChanceRagnarok extends FormulaCriticalChance

func calculate(param: FormulaCriticalChanceParameter) -> float:
	var attacker_luck = param.attacker.get_luck()
	# Enemies don't have levels.
	var attacker_level = param.attacker.level if param.attacker is Player else 1
	var defender_luck = param.defender.get_luck()
	var multiplier = param.attacker_luck_multiplier
	var divider = param.defender_luck_divider
	
	var attacker_chance = (attacker_luck * multiplier) / attacker_level
	var defender_resist = defender_luck / divider
	var chance = attacker_chance - defender_resist
	
	return clamp(chance, 0.0, 100.0) / 100.0
