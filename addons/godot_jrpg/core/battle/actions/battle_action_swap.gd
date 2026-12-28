## Someone who waits takes the place of the actor, and chooses what to do in the same turn. Once per turn.
class_name BattleActionSwap extends BattleAction

var member: Player
var target := Target.new()

func _init(_actor: Battler = null, _member: Player = null) -> void:
	super(_actor)
	member = _member
	target.side = Target.Side.SELF
	targets = [actor]

func get_rank(rules: BattleRules) -> int:
	return rules.default_rank

func get_target() -> Target:
	return target

func get_data() -> Resource:
	return member

func perform(engine: BattleEngine) -> void:
	engine.swap(member)

func forecast(scheduler: TurnScheduler, _targets: Array[Battler]) -> void:
	scheduler.replace(actor, member)
	if member.has_temporary_changes():
		scheduler.get_draft(member).begin_turn()

func get_label() -> String:
	return member.name
