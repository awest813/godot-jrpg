## Class for the team's party.
class_name Party extends Resource

## The players who are in the team's party.
@export var players: Array[Player]
## The team's inventory.
@export var inventory: Inventory
## The team's money.
@export var money: int

## Adds money to the team.
func add_money(amount: int):
	money += amount

## Removes money from the team.
func remove_money(amount: int):
	money -= amount

## Returns a copy that can change during the game without changing the original party.
func create_runtime_copy() -> Party:
	var copy := Party.new()
	for player in players:
		copy.players.append(player.create_runtime_copy())
	copy.inventory = Inventory.new()
	if inventory:
		copy.inventory.items = inventory.items.duplicate()
		copy.inventory.equippables = inventory.equippables.duplicate()
	copy.money = money
	return copy
