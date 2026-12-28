class_name BattleActionDefend extends BattleAction

var target := Target.new()

func _init(_actor: Battler = null) -> void:
	super(_actor)
	target.side = Target.Side.SELF
	targets = [actor]

func get_rank(rules: BattleRules) -> int:
	return rules.defend_rank

func get_target() -> Target:
	return target

func perform(engine: BattleEngine) -> void:
	engine.add_status(actor, engine.rules.defend_status)

func get_label() -> String:
	return "Defend"
