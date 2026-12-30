## Class for the team's party.
class_name Party extends Resource

## Someone joined, left or changed places.
signal members_changed

## The players who fight. The first one is the one seen on the map.
@export var players: Array[Player]
## Members who wait. The player can swap them in the party menu.
@export var reserve: Array[Player]
## How many can fight at the same time.
@export_range(1, 6) var max_active: int = 4
## The team's inventory.
@export var inventory: Inventory
## The team's money.
@export var money: int
## What they can make. See [CommandOpenMixing].
@export var recipes: Array[Recipe] = []
## What the player can call and ride on the maps. Empty if they have none.
@export var mount: Mount

## Who left during the game. They keep their level and equipment for when they are back.
var away: Array[Player] = []
## The player is on the [member mount], so they also are on the next map.
var is_riding: bool = false

## Adds money to the team.
func add_money(amount: int):
	money += amount

## Removes money from the team.
func remove_money(amount: int):
	money -= amount

## Returns a copy that can change during the game without changing the original party.
func create_runtime_copy() -> Party:
	var copy := Party.new()
	copy.max_active = max_active
	for player in get_members():
		copy.add_member(player.create_runtime_copy())
	copy.inventory = Inventory.new()
	if inventory:
		copy.inventory.items = inventory.items.duplicate()
		copy.inventory.equippables = inventory.equippables.duplicate()
	copy.money = money
	copy.recipes = recipes.duplicate()
	copy.mount = mount
	return copy

## Returns false if it was already known.
func learn_recipe(recipe: Recipe) -> bool:
	if recipes.has(recipe):
		return false
	recipes.append(recipe)
	return true

# --- Members ---
## The ones who fight and the ones who wait.
func get_members() -> Array[Player]:
	var members: Array[Player] = players.duplicate()
	members.append_array(reserve)
	return members

## The member made from a character of the database, or null.
func find_member(definition: Player) -> Player:
	return find_in(get_members(), definition)

func find_in(list: Array[Player], definition: Player) -> Player:
	for player in list:
		if player == definition or player.definition_path != "" and player.definition_path == definition.resource_path:
			return player
	return null

func add_member(player: Player) -> void:
	if players.size() < max_active:
		players.append(player)
	else:
		reserve.append(player)

## Adds a character of the database, or brings back the one who left. When there is no place to fight,
## they wait. Returns the new member, or null if they were already here.
func join(definition: Player, min_level: int = 1) -> Player:
	if find_member(definition):
		return null
	var player := find_in(away, definition)
	if player:
		away.erase(player)
	else:
		player = definition.create_runtime_copy()
	player.raise_to_level(min_level)
	player.fill_up()
	add_member(player)
	members_changed.emit()
	return player

## Returns false, changing nothing, if they are not here or nobody else is.
func leave(definition: Player, leaves_equipment: bool = false) -> bool:
	var player := find_member(definition)
	if player == null or get_members().size() == 1:
		return false
	players.erase(player)
	reserve.erase(player)
	away.append(player)
	if leaves_equipment:
		for slot_name in EquipmentSlots.SLOT_NAMES:
			var item := player.change_equipment(player.equip.get(slot_name), null)
			if item:
				inventory.add_item(item)
	# Someone standing has to fight.
	if not players.any(func(other: Player): return other.is_alive()):
		for other in reserve:
			if other.is_alive() or players.is_empty():
				reserve.erase(other)
				if players.size() == max_active:
					reserve.append(players.pop_back())
				players.push_front(other)
				break
	members_changed.emit()
	return true

## Puts everyone in new places. Returns false, changing nothing, if nobody who fights would be standing.
func arrange(new_players: Array[Player], new_reserve: Array[Player]) -> bool:
	if new_players.size() > max_active or not new_players.any(func(player: Player): return player.is_alive()):
		return false
	players = new_players
	reserve = new_reserve
	members_changed.emit()
	return true

func get_average_level() -> int:
	var total: int = 0
	for player in get_members():
		total += player.level
	return total / maxi(get_members().size(), 1)

## How often random battles start. Two who wear the same thing don't add up.
func get_encounter_rate() -> float:
	var lowest: float = 1.0
	var highest: float = 1.0
	for player in players:
		var rate := player.trait_aggregator.get_encounter_rate()
		lowest = minf(lowest, rate)
		highest = maxf(highest, rate)
	return lowest * highest

## The one who picks the locks and the pockets, or null if nobody can. See [TraitThievery].
func find_thief() -> Player:
	var best: Player = null
	for player in get_members():
		var level := player.trait_aggregator.get_thievery()
		if player.is_alive() and level > (best.trait_aggregator.get_thievery() if best else 0):
			best = player
	return best
