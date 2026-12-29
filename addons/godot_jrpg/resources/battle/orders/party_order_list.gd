## The orders that the player can give. Choosing every action is always possible, so it isn't in the list.
class_name PartyOrderList extends Resource

const DEFAULT := "res://addons/godot_jrpg/resources/battle/orders/default_orders.tres"

@export var orders: Array[PartyOrder] = []

## The one of the project settings.
static func get_for_game() -> PartyOrderList:
	return ProjectOptions.get_resource(ProjectOptions.ORDERS, load(DEFAULT)) as PartyOrderList

## The order that comes after another one. Null is choosing every action.
func get_next(order: PartyOrder, step: int = 1) -> PartyOrder:
	var options: Array = [null]
	options.append_array(orders.filter(func(each: PartyOrder): return each != null))
	return options[posmod(maxi(options.find(order), 0) + step, options.size())]
