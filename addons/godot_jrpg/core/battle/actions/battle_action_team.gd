## Several members of the party do a [TeamSkill]. The actor is the one whose turn it is, who can be any of them.
class_name BattleActionTeam extends BattleActionSkill

## In the order of the skill: the leader is the first.
var members: Array[Battler] = []

func _init(_actor: Battler = null, _skill: TeamSkill = null, _members: Array[Battler] = []) -> void:
	super(_actor, _skill)
	members = _members

func get_part(member: Battler) -> TeamPart:
	var index := members.find(member) - 1
	return (skill as TeamSkill).partners[index] if index >= 0 else null

## The ones who help in the turn of the actor.
func get_others() -> Array[Battler]:
	return members.filter(func(member: Battler): return member != actor)

func can_help(member: Battler) -> bool:
	return member.is_alive() and not member.is_stunned() and member.get_attack_restriction() == Status.ACTION_RESTRICTIONS.NOTHING

func can_use() -> bool:
	return members.all(func(member: Battler): return can_help(member) and skill.can_pay_cost(member))

## How much longer someone waits for their next turn because of helping.
func get_extra_rank(member: Battler) -> int:
	var part := get_part(member)
	return part.rank if part else (skill as TeamSkill).partners[0].rank

func get_parts() -> Array[Part]:
	var parts: Array[Part] = []
	for member in members:
		var part := get_part(member)
		parts.append(Part.new(member, part.skill.effects if part else skill.effects, part.power if part else 1.0))
	return parts

func perform(engine: BattleEngine) -> void:
	for member in members:
		pay(member, engine)
	do_skill(skill, members[0], engine)
	var power := engine.power
	for member in members.slice(1):
		var part := get_part(member)
		var left: Array[Battler] = targets.filter(can_affect)
		if left.is_empty() or not member.is_alive():
			continue
		var event := engine.add_event(BattleEvent.Type.JOINED_IN, member)
		event.action = BattleActionSkill.new(member, part.skill).with_targets(left)
		engine.power = power * part.power
		do_skill(part.skill, member, engine)
	engine.power = power
	for member in get_others():
		engine.scheduler.push_back(member, get_extra_rank(member))

func forecast(scheduler: TurnScheduler, _targets: Array[Battler]) -> void:
	for part in get_parts():
		forecast_effects(scheduler, part.effects, _targets)
	for member in get_others():
		scheduler.push_back(member, get_extra_rank(member))
