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
	var status := actor.add_status(engine.rules.defend_status, engine.rng)
	engine.add_event(BattleEvent.Type.STATUS_ADDED, actor).status = status

func get_label() -> String:
	return "Defend"
