## Calls the monsters of the player, who fight in the place of the whole party for some turns, as in Dragon Quest VIII. Once
## per battle. See [member BattleEngine.helpers].
class_name BattleActionCallTeam extends BattleAction

var helpers: Array[Player] = []
var target := Target.new()

func _init(_actor: Battler = null, _helpers: Array[Player] = []) -> void:
	super(_actor)
	helpers = _helpers
	target.side = Target.Side.SELF
	targets = [actor]

func get_rank(rules: BattleRules) -> int:
	return rules.default_rank

func get_target() -> Target:
	return target

func perform(engine: BattleEngine) -> void:
	engine.call_helpers()

func forecast(scheduler: TurnScheduler, _targets: Array[Battler]) -> void:
	var hosts: Array[Battler] = []
	hosts.assign(scheduler.get_battlers().filter(func(battler: Battler): return battler is Player))
	scheduler.start_visit(hosts, get_guests(), get_turns(scheduler.get_rules()))

func get_guests() -> Array[Battler]:
	var guests: Array[Battler] = []
	guests.assign(helpers)
	return guests

## How many turns they take between all of them.
func get_turns(rules: BattleRules) -> int:
	return rules.helper_turns * helpers.size()

func get_label() -> String:
	return "Monster team"
