class_name FormulaDamageRPGMaker extends FormulaDamage

func calculate(param: FormulaDamageParameter) -> int:
	var atk = param.attacker.get_attack()
	var def = param.defender.get_defense()
	var result = (4 * atk) - (2 * def)
	return max(1, result)
