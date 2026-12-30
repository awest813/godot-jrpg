## How the party was before a battle, to try it again after a defeat. It changes the same [Party] back, because the
## map that waits knows it.
class_name BattleBackup extends RefCounted

var party: Party
var money: int
var items: Dictionary[Item, int] = {}
var equippables: Dictionary[ItemEquippable, int] = {}
## A copy of each member.
var members: Dictionary[Player, Player] = {}

func _init(_party: Party) -> void:
	party = _party
	money = party.money
	items.assign(party.inventory.items)
	equippables.assign(party.inventory.equippables)
	for member in party.get_members():
		members[member] = make_copy(member)

func restore() -> void:
	party.money = money
	party.inventory.items.assign(items)
	party.inventory.equippables.assign(equippables)
	for member in members:
		# Another defeat needs this one untouched.
		var copy := make_copy(members[member])
		member.stats = copy.stats
		member.skills = copy.skills
		member.status = copy.status
		member.focus = 0
		member.refresh_traits()
		member.copy_condition(copy)

func make_copy(member: Player) -> Player:
	var copy := member.create_runtime_copy() as Player
	copy.charge = member.charge
	for i in copy.status.size():
		copy.status[i].turns_left = member.status[i].turns_left
		copy.status[i].steps_left = member.status[i].steps_left
	copy.copy_condition(member)
	return copy
