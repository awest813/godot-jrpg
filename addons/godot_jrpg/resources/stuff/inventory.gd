# inventory.gd
class_name Inventory extends Resource

@export var items: Dictionary[Item, int] = {}
@export var equippables: Dictionary[ItemEquippable, int] = {}

func add_item(item: Stuff, amount: int = 1):
	if item is Item:
		items[item as Item] = items.get(item, 0) + amount
	elif item is ItemEquippable:
		equippables[item as ItemEquippable] = equippables.get(item, 0) + amount

func remove_item(item: Stuff, amount: int = 1):
	if item is Item:
		remove_from_dict(items, item, amount)
	elif item is ItemEquippable:
		remove_from_dict(equippables, item, amount)

func get_amount(item: Stuff) -> int:
	return items.get(item, 0) if item is Item else equippables.get(item, 0)

func remove_from_dict(dict: Dictionary, item: Stuff, amount: int):
	if dict.has(item):
		dict[item] -= amount
		if dict[item] <= 0:
			dict.erase(item)

## The equipment that goes in a slot. See [method ItemEquippable.get_slot_name].
func get_equippables_for(slot_name: String) -> Array[ItemEquippable]:
	return equippables.keys().filter(func(item: ItemEquippable): return item.get_slot_name() == slot_name)

## What is used on the map goes first, then what is used in battle, and each part goes by name. The
## equipment goes by slot and then by price.
func sort() -> void:
	var sorted_items := items.keys()
	sorted_items.sort_custom(func(a: Item, b: Item):
		var a_is_for_battle := a.used_on == Item.USED_ON.BATTLE
		if a_is_for_battle != (b.used_on == Item.USED_ON.BATTLE):
			return not a_is_for_battle
		return a.display_name < b.display_name)
	var sorted_equippables := equippables.keys()
	sorted_equippables.sort_custom(func(a: ItemEquippable, b: ItemEquippable):
		var a_slot := EquipmentSlots.SLOT_NAMES.find(a.get_slot_name())
		var b_slot := EquipmentSlots.SLOT_NAMES.find(b.get_slot_name())
		return a_slot < b_slot if a_slot != b_slot else a.price > b.price)
	# A dictionary keeps the order in which its keys were added.
	for pair: Array in [[items, sorted_items], [equippables, sorted_equippables]]:
		for stuff: Stuff in pair[1]:
			var amount: int = pair[0][stuff]
			pair[0].erase(stuff)
			pair[0][stuff] = amount
