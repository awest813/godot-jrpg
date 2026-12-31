## The monsters that joined the player, and the ones that fight in the arenas. [code]GameManager.monster_team[/code] is the one of
## the game being played.
##
## Where a monster is expected, the name of its file works too. This is for the dialogues:
## [code]if GameManager.monster_team.has("rattles")[/code]
class_name MonsterTeam extends RefCounted

## How many fight at the same time.
const SIZE := 3

## The victories of each one, in the order in which they joined.
var members: Dictionary[TeamMonster, int] = {}
## From left to right.
var fighters: Array[TeamMonster] = []

# --- Questions ---
func find(monster: Variant) -> TeamMonster:
	for member in members:
		if monster is TeamMonster and member == monster or not monster is Resource and member.resource_path.get_file().get_basename() == str(monster):
			return member
	return null

func has(monster: Variant) -> bool:
	return find(monster) != null

func get_count() -> int:
	return members.size()

func get_wins(monster: Variant) -> int:
	return members.get(find(monster), 0)

func get_level(monster: Variant) -> int:
	var member := find(monster)
	return member.get_level(members[member]) if member else 0

## The victories until the next level, or 0 if it has the last one.
func get_wins_left(monster: Variant) -> int:
	var member := find(monster)
	var level := get_level(member)
	return TeamMonster.get_wins_for(level + 1) - members[member] if member and level < member.max_level else 0

func is_full() -> bool:
	return fighters.size() >= SIZE

# --- Together ---
## What the ones that fight can do together, the ones for more of them first.
func get_team_skills() -> Array[TeamSkill]:
	var found: Array[TeamSkill] = []
	for monster in fighters:
		for skill in monster.team_skills:
			if skill and skill not in found and can_do(skill):
				found.append(skill)
	found.sort_custom(func(skill: TeamSkill, other: TeamSkill): return skill.partners.size() > other.partners.size())
	return found

## Everything that a monster does with others, also when it is another one that has it in its list.
func get_team_skills_of(monster: TeamMonster) -> Array[TeamSkill]:
	var found: Array[TeamSkill] = []
	for member: TeamMonster in members.keys():
		for skill in member.team_skills:
			if skill and skill not in found and skill.get_members().has(monster.enemy):
				found.append(skill)
	return found

## Whether everybody it needs is fighting.
func can_do(skill: TeamSkill) -> bool:
	var left := fighters.map(func(monster: TeamMonster): return monster.enemy)
	for kind in skill.get_members():
		if not left.has(kind):
			return false
		left.erase(kind)
	return true

# --- Changes ---
## It also fights, if there is a place. Returns false if it was already there.
func recruit(monster: TeamMonster) -> bool:
	if monster == null or members.has(monster):
		return false
	members[monster] = 0
	if not is_full():
		fighters.append(monster)
	return true

## Puts it in the team, or takes it out. Returns false if there is no place.
func toggle(monster: TeamMonster) -> bool:
	if fighters.has(monster):
		fighters.erase(monster)
	elif is_full() or not members.has(monster):
		return false
	else:
		fighters.append(monster)
	return true

## After a battle. Returns the ones that reached another level.
func add_victory() -> Array[TeamMonster]:
	var grown: Array[TeamMonster] = []
	for monster in fighters:
		var level := get_level(monster)
		members[monster] += 1
		if get_level(monster) > level:
			grown.append(monster)
	return grown

## The ones that fight, rested, as a party for a battle. The party of the player isn't in it, and neither are its things.
func create_party() -> Party:
	var party := Party.new()
	party.max_active = SIZE
	party.inventory = Inventory.new()
	for monster in fighters:
		party.add_member(monster.create_fighter(get_level(monster)))
	party.team_skills = get_team_skills()
	for player in party.players:
		player.team_skills = party.get_team_skills(player)
	return party
