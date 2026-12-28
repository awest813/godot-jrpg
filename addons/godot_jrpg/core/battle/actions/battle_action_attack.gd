class_name BattleActionAttack extends BattleAction

var target := Target.new()

func get_rank(rules: BattleRules) -> int:
	return rules.attack_rank

func get_target() -> Target:
	return target

func get_charge(rules: BattleRules) -> int:
	return rules.charge_on_action

func uses_focus() -> bool:
	return true

func is_close() -> bool:
	return true

func perform(engine: BattleEngine) -> void:
	for i in actor.trait_aggregator.get_attack_count():
		for battler in targets:
			engine.attack(actor, battler)

func get_label() -> String:
	return "Attack"
