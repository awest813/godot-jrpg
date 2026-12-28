class_name BattleActionSkill extends BattleAction

var skill: Skill

func _init(_actor: Battler = null, _skill: Skill = null) -> void:
	super(_actor)
	skill = _skill

func get_rank(_rules: BattleRules) -> int:
	return skill.rank

func get_target() -> Target:
	return skill.targets if skill.targets else Target.new()

func get_data() -> Resource:
	return skill

func get_charge(rules: BattleRules) -> int:
	return 0 if skill.is_strong else rules.charge_on_action

func uses_focus() -> bool:
	return true

func is_close() -> bool:
	return skill.is_melee

func can_use() -> bool:
	return skill.can_pay_cost(actor)

func perform(engine: BattleEngine) -> void:
	skill.pay_cost(actor)
	if skill.mp_cost > 0:
		engine.add_event(BattleEvent.Type.MP_CHANGED, actor).amount = -skill.mp_cost
	if skill.is_strong:
		engine.add_event(BattleEvent.Type.CHARGE_CHANGED, actor).amount = -Battler.MAX_CHARGE
	for target in targets:
		if not can_affect(target):
			continue
		if not is_close() and engine.reflect(target, actor):
			if actor.is_alive():
				skill.apply_effects(actor, actor, engine)
		else:
			skill.apply_effects(target, actor, engine)

func forecast(scheduler: TurnScheduler, _targets: Array[Battler]) -> void:
	forecast_effects(scheduler, skill.effects, _targets)

func get_label() -> String:
	return skill.display_name
