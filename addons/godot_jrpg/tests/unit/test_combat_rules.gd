extends TestCase

var player: Player
var enemy: Enemy

func before_each() -> void:
	player = make_player()
	enemy = make_enemy()

func equip_stat_weapon(stat: Stat, sum: int) -> void:
	var weapon := Weapon.new()
	weapon.traits = make_stat_trait(stat, sum)
	player.change_equipment(player.equip.weapon, weapon)

func make_hit_param() -> FormulaHitChanceParameter:
	var param := FormulaHitChanceParameter.new()
	param.attacker = player
	param.defender = enemy
	return param

func test_equipment_changes_physical_damage() -> void:
	equip_stat_weapon(player.stats.attack, 0)
	var param := FormulaDamageParameter.new()
	param.attacker = player
	param.defender = enemy
	for formula: FormulaDamage in [FormulaDamageRPGMaker.new(), FormulaDamageBasic.new()]:
		equip_stat_weapon(player.stats.attack, 0)
		var before := formula.calculate(param)
		equip_stat_weapon(player.stats.attack, 500)
		check(formula.calculate(param) > before, "a +500 attack weapon raises damage")

func test_equipment_changes_effect_damage() -> void:
	var param := FormulaEffectDamageParameter.new()
	param.attacker = player
	param.defender = enemy
	var formula := FormulaEffectDamageRPGMaker.new()
	equip_stat_weapon(player.stats.intelligence, 0)
	var before := formula.calculate(param)
	equip_stat_weapon(player.stats.intelligence, 500)
	check_eq(formula.calculate(param), before + 2000, "damage with +500 intelligence")

func test_equipment_changes_turn_order() -> void:
	enemy.stats.speed.base_value = 100
	var battlers: Array[Battler] = [enemy, player]
	var rules: BattleRules = load(BattleEngine.DEFAULT_RULES)
	check_eq(CTBScheduler.new(battlers, rules).advance(), enemy, "first to act")
	equip_stat_weapon(player.stats.speed, 500)
	check_eq(CTBScheduler.new(battlers, rules).advance(), player, "first to act with a +500 speed weapon")

func test_starting_equipment_counts_without_reequipping() -> void:
	var definition := PARTY.players[0].create_runtime_copy() as Player
	definition.equip.weapon.item = Weapon.new()
	definition.equip.weapon.item.traits = make_stat_trait(definition.stats.attack, 70)
	var copy := definition.create_runtime_copy() as Player
	definition.equip.weapon.item.traits = null
	var bare := definition.create_runtime_copy() as Player
	check_eq(copy.get_attack(), bare.get_attack() + 70, "attack")

func test_max_hp_trait_raises_the_hp_cap() -> void:
	equip_stat_weapon(player.stats.hp, 200)
	player.current_hp = player.get_max_hp()
	check_eq(player.current_hp, player.stats.hp.get_value() + 200, "full HP with a +200 HP weapon")
	player.current_hp -= 50
	var heal := EffectHeal.new()
	heal.amount = 1000
	heal.apply(player)
	check_eq(player.current_hp, player.get_max_hp(), "HP after a big heal")
	equip_stat_weapon(player.stats.hp, 0)
	check_eq(player.current_hp, player.get_max_hp(), "HP after losing the bonus")

func test_hit_chance_fire_emblem() -> void:
	player.stats.accuracy.base_value = 90
	enemy.stats.evasion.base_value = 30
	check_near(FormulaHitChanceFireEmblem.new().calculate(make_hit_param()), 0.6, "chance")
	enemy.stats.evasion.base_value = 500
	check_near(FormulaHitChanceFireEmblem.new().calculate(make_hit_param()), 0.05, "minimum chance")

func test_hit_chance_proportion() -> void:
	player.stats.accuracy.base_value = 15
	enemy.stats.evasion.base_value = 10
	check_near(FormulaHitChanceProportion.new().calculate(make_hit_param()), 0.75, "chance")
	enemy.stats.evasion.base_value = 0
	check_near(FormulaHitChanceProportion.new().calculate(make_hit_param()), 0.95, "maximum chance")

func test_hit_chance_sigmoid_uses_the_defender() -> void:
	player.stats.accuracy.base_value = 10
	player.stats.evasion.base_value = 0
	enemy.stats.evasion.base_value = 10
	check_near(FormulaHitChanceSigmoid.new().calculate(make_hit_param()), 0.5, "chance")

func test_effect_dodge_lowers_the_hit_chance() -> void:
	var param := FormulaEffectChanceParameter.new()
	param.attacker = player
	param.defender = enemy
	var formula := FormulaEffectChanceBasic.new()
	enemy.stats.effect_dodge.base_value = 15
	check_near(formula.calculate(param), 0.85, "chance with 15% dodge")
	enemy.stats.effect_dodge.base_value = 250
	check_near(formula.calculate(param), 0.0, "chance with more than 100% dodge")

func test_effect_critical_dodge_lowers_the_critical_chance() -> void:
	var param := FormulaEffectCriticalChanceParameter.new()
	param.attacker = player
	param.defender = enemy
	player.stats.critical.base_value = 40
	enemy.stats.critical_dodge.base_value = 15
	check_near(FormulaEffectCriticalChanceBasic.new().calculate(param), 0.25, "chance")

func test_every_critical_chance_formula_accepts_an_enemy_attacker() -> void:
	var param := FormulaCriticalChanceParameter.new()
	param.attacker = enemy
	param.defender = player
	for formula: FormulaCriticalChance in [FormulaCriticalChancePokemon.new(), FormulaCriticalChancePokemonNewGen.new(),
			FormulaCriticalChancePokemonStadium.new(), FormulaCriticalChanceRagnarok.new()]:
		var chance := formula.calculate(param)
		check(chance >= 0.0 and chance <= 1.0, "%s is between 0 and 1" % chance)

## The critical was rolled twice, so a 50% chance behaved like 25%.
func test_effect_critical_is_rolled_once() -> void:
	player.stats.critical.base_value = 50
	enemy.stats.critical_dodge.base_value = 0
	var effect := EffectDamage.new()
	var damage_formula := FormulaEffectDamageRPGMaker.new()
	damage_formula.base_damage = 100
	effect.damage_formula = damage_formula
	effect.critical_chance_formula = FormulaEffectCriticalChanceBasic.new()
	effect.is_critical = true
	var calculator := DamageCalculator.new()
	calculator.critical_damage_formula = FormulaCriticalDamageBasic.new()
	var engine := BattleEngine.new(BattleSettings.new(), PARTY, HeadlessPresenter.new(), 1234)
	engine.rules = engine.rules.duplicate()
	engine.rules.damage_spread = 0.0
	var normal: int = calculator.calculate_effect_damage(effect, player, enemy, engine)
	var criticals: int = 0
	var highest: int = 0
	var lowest: int = normal
	for i in 2000:
		var damage := calculator.calculate_effect_damage(effect, player, enemy, engine)
		highest = maxi(highest, damage)
		lowest = mini(lowest, damage)
	for i in 2000:
		if calculator.calculate_effect_damage(effect, player, enemy, engine) == highest:
			criticals += 1
	check_eq(highest, lowest * 2, "critical damage")
	check_near(criticals / 2000.0, 0.5, "critical rate", 0.05)

func test_default_stat_effect_changes_attack() -> void:
	var before := player.get_attack()
	var effect := EffectStatModifier.new()
	effect.value_add = 9
	effect.apply(player)
	check(player.get_attack() > before, "the default effect raises attack")

func test_buffs_expire() -> void:
	var before := player.get_attack()
	var effect := EffectStatModifier.new()
	effect.value_add = 9
	effect.duration = 2
	effect.apply(player)
	player.begin_turn()
	player.end_turn()
	check(player.get_attack() > before, "a 2-turn buff is active after 1 turn")
	player.begin_turn()
	player.end_turn()
	check_eq(player.get_attack(), before, "attack after 2 turns")

func test_buff_received_in_the_own_turn_starts_counting_in_the_next_one() -> void:
	var before := player.get_attack()
	var effect := EffectStatModifier.new()
	effect.value_add = 9
	effect.duration = 1
	player.begin_turn()
	effect.apply(player)
	player.end_turn()
	check(player.get_attack() > before, "the buff is still active")
	player.begin_turn()
	player.end_turn()
	check_eq(player.get_attack(), before, "attack after the next turn")

func test_permanent_buffs_do_not_expire() -> void:
	var before := player.get_attack()
	var effect := EffectStatModifier.new()
	effect.value_add = 9
	effect.apply(player)
	for i in 10:
		player.begin_turn()
		player.end_turn()
	check(player.get_attack() > before, "the buff is still active")

func test_skill_needs_enough_mp() -> void:
	var skill := Skill.new()
	skill.mp_cost = 10
	player.current_mp = 9
	check(not skill.can_pay_cost(player), "9 MP is not enough")
	player.current_mp = 10
	check(skill.can_pay_cost(player), "10 MP is enough")

func test_equipment_adds_its_stats() -> void:
	var player := make_player()
	var bare := player.get_attack()
	var axe := Weapon.new()
	axe.stats_modifiers = Stats.new()
	axe.stats_modifiers.attack = Stat.new()
	axe.stats_modifiers.attack.base_value = 7
	player.change_equipment(WeaponSlot.new(), axe)
	check_eq(player.get_attack(), bare + 7, "with the axe")
	player.change_equipment(WeaponSlot.new(), null)
	check_eq(player.get_attack(), bare, "without it")

func test_equal_blows_are_a_bit_different() -> void:
	var settings := (load("uid://caggj6rpows4p") as BattleSettings).duplicate() as BattleSettings
	settings.rules = (load("res://addons/godot_jrpg/resources/battle/rules/default_battle_rules.tres") as BattleRules).duplicate()
	var engine := BattleEngine.new(settings, PARTY.create_runtime_copy(), HeadlessPresenter.new(), 1)
	var spreads: Array = range(200).map(func(_i: int): return engine.get_spread())
	check(spreads.min() >= 0.9 and spreads.min() < 0.92 and spreads.max() <= 1.1 and spreads.max() > 1.08, "a tenth less or more: %s to %s" % [spreads.min(), spreads.max()])
	settings.rules.damage_spread = 0.0
	check_eq(engine.get_spread(), 1.0, "or always the same")
