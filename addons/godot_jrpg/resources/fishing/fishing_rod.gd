## Without one nobody can fish. The party uses the best that it has.
class_name FishingRod extends Item

@export_group("Fishing")
## A strong rod holds stronger fish. See [member Fish.strength].
@export_range(1, 10) var power: int = 2
## In the hand. Its node "Tip" is where the line starts.
@export var model: PackedScene = preload("res://addons/godot_jrpg/nodes/fishing/fishing_rod.tscn")

## Null if there is none.
static func find_best(inventory: Inventory) -> FishingRod:
	var best: FishingRod = null
	for item: Item in inventory.items:
		if item is FishingRod and (best == null or item.power > best.power):
			best = item
	return best
