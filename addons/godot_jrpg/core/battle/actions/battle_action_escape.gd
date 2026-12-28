## The whole party tries to run away. Only possible when [member BattleSettings.can_escape] is on.
class_name BattleActionEscape extends BattleAction

var target := Target.new()

func _init(_actor: Battler = null) -> void:
	super(_actor)
	target.side = Target.Side.SELF
	targets = [actor]

func get_rank(rules: BattleRules) -> int:
	return rules.escape_rank

func get_target() -> Target:
	return target

func perform(engine: BattleEngine) -> void:
	engine.try_to_escape()

func get_label() -> String:
	return "Escape"
