class_name DamageCalculator extends Resource

## Formula used to calculate hit physical damage.
@export var physical_damage_formula: FormulaDamage
## Formula used to calculate critical hit damage.
@export var critical_damage_formula: FormulaCriticalDamage

# ==========================
# PHYSICAL DAMAGE
# ==========================
## Calculate the physical damage.
func calculate_physical_damage(attacker: Battler, defender: Battler, engine: BattleEngine) -> int:
	engine.last_affinities = get_affinities(attacker.get_attack_elements(), defender)
	var damage: float = get_critical_damage(attacker, defender, estimate_physical_damage(attacker, defender), engine)
	return int(max(damage * engine.use_power() * engine.get_spread(), 0))

## The damage without a critical hit. It uses no chance, so it can be asked before attacking.
func estimate_physical_damage(attacker: Battler, defender: Battler) -> int:
	var param = FormulaDamageParameter.new()
	param.attacker = attacker
	param.defender = defender
	var damage: float = float(physical_damage_formula.calculate(param))
	damage = get_modified_damage(attacker, defender, damage)
	return get_elemental_damage(attacker, defender, damage)

## Calculate the critical damage.
func calculate_critical_damage(damage: int, engine: BattleEngine) -> int:
	var param = FormulaCriticalDamageParameter.new()
	param.rng = engine.rng
	var critical_multiplier = critical_damage_formula.calculate(param)
	return int(critical_multiplier * damage)

## Get the critical damage, if critical attack success.
func get_critical_damage(attacker: Battler, defender: Battler, damage: int, engine: BattleEngine) -> int:
	if engine.is_attack_critical(attacker, defender):
		var crit_damage = calculate_critical_damage(int(damage), engine)
		damage = int(crit_damage)
	return damage

func get_elemental_damage(attacker: Battler, defender: Battler, damage: int) -> int:
	for element in attacker.get_attack_elements():
		damage = attacker.trait_aggregator.get_elemental_damage_dealt_modified(element, damage)
		damage = defender.trait_aggregator.get_elemental_damage_received_modified(element, damage)
	return damage

## What a blow of 100 of each element becomes, divided by 100: more than 1 is a weakness, and less is a resistance.
func get_affinities(elements: Array[Element], defender: Battler, is_effect: bool = false) -> Dictionary[Element, float]:
	var affinities: Dictionary[Element, float] = {}
	var traits := defender.trait_aggregator
	for element in elements:
		if element:
			affinities[element] = (traits.get_effect_elemental_damage_received_modified(element, 100.0) if is_effect
					else traits.get_elemental_damage_received_modified(element, 100.0)) / 100.0
	return affinities

func get_modified_damage(attacker: Battler, defender: Battler, damage: int) -> int:
	damage = attacker.trait_aggregator.get_damage_dealt_modified(damage)
	damage = defender.trait_aggregator.get_damage_received_modified(damage)
	return damage

# ==========================
# EFFECTS DAMAGE
# ==========================
## Calculate the damage for an effect.
func calculate_effect_damage(effect: Effect, attacker: Battler, defender: Battler, engine: BattleEngine) -> int:
	var damage: float = estimate_effect_damage(effect, attacker, defender)
	engine.last_affinities = get_affinities(effect.elements, defender, true)
	if effect is EffectDamage:
		damage = get_effect_critical_damage(effect, attacker, defender, damage, engine)
	return int(max(damage * engine.use_power() * engine.get_spread(), 0))

## Like [method estimate_physical_damage], for an effect.
func estimate_effect_damage(effect: Effect, attacker: Battler, defender: Battler) -> int:
	var param = FormulaEffectDamageParameter.new()
	param.attacker = attacker
	param.defender = defender
	param.effect = effect
	var damage: float = float(effect.damage_formula.calculate(param))
	damage = get_effect_modified_damage(effect, attacker, defender, damage)
	return get_effect_elemental_damage(effect, attacker, defender, damage)

func get_effect_modified_damage(effect: Effect, attacker: Battler, defender: Battler, damage: int) -> int:
	damage = attacker.trait_aggregator.get_effect_damage_dealt_modified(damage)
	damage = defender.trait_aggregator.get_effect_damage_received_modified(damage)
	return damage

func get_effect_elemental_damage(effect: Effect, attacker: Battler, defender: Battler, damage: int) -> int:
	if not effect.elements.is_empty():
		for element in effect.elements:
			damage = attacker.trait_aggregator.get_effect_elemental_damage_dealt_modified(element, damage)
			damage = defender.trait_aggregator.get_effect_elemental_damage_received_modified(element, damage)
	return damage

## Get the critical damage for an effect, if critical attack success.
func get_effect_critical_damage(effect: Effect, attacker: Battler, defender: Battler, damage: int, engine: BattleEngine) -> int:
	if effect.is_critical and effect.critical_chance_formula != null:
		if engine.is_effect_critical(effect, attacker, defender):
			var crit_damage = calculate_critical_damage(int(damage), engine)
			damage = int(crit_damage)
	return damage
