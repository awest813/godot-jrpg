## Something that two or more members of the party do together. The [member leader] does its effects, and then each
## partner does their own part to the same targets.
##
## Any of them can start it in their turn, when all are fighting and can act. Each one pays its cost: with
## [member Skill.is_strong], everybody needs a full charge. The party learns it from a [BondLevel] or from
## [CommandLearnTeamSkill].
class_name TeamSkill extends Skill

const EDITOR_REQUIRED: PackedStringArray = ["leader"]

## Who does the effects of this skill, with its animation.
@export var leader: Player
@export var partners: Array[TeamPart] = []

## Everybody who does it, in order, as they are in the database.
func get_members() -> Array[Player]:
	var members: Array[Player] = [leader]
	for part in partners:
		members.append(part.player if part else null)
	return members

## The names of the ones who do it with someone.
func get_others_text(player: Player) -> String:
	var others := get_members().filter(func(member: Player): return member != null and member != player and member.resource_path != player.definition_path)
	return tr(" and ").join(others.map(func(member: Player): return tr(member.name)))

## Whether someone takes part in it.
func includes(party: Party, player: Player) -> bool:
	return get_members().any(func(member: Player): return member != null and party.find_in([player], member) == player)

## The ones of a list who do it, in order. Empty if someone is missing.
func find_members(party: Party, among: Array[Player]) -> Array[Battler]:
	var found: Array[Battler] = []
	for member in get_members():
		var player := party.find_in(among, member) if member else null
		if player == null or player in found:
			return []
		found.append(player)
	return found if found.size() > 1 else ([] as Array[Battler])
