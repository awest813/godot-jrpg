class_name FormulaDamageBasic extends FormulaDamage

func calculate(param: FormulaDamageParameter) -> int:
	var atk = param.attacker.get_attack()
	var def = param.defender.get_defense()
	@warning_ignore("integer_division")
	var result = atk / maxi(def, 1)
	return max(1, result)
