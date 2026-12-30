## What closes a [MapEvent3D], like a chest or a door, until the party has the key or someone who can pick it. Once
## open, it stays open.
class_name Lock extends Resource

const EDITOR_TEXT := "Lock of level {level}[, key: {key}]"

enum Way {
	NONE, ## They can't open it yet.
	KEY,
	PICK, ## Someone with a [TraitThievery] opens it.
}

## Who has a [TraitThievery] of this level or more can pick it. 0 only opens with the key.
@export_range(0, 5) var level: int = 1
@export var key: Stuff
## The key opens this one and no other.
@export var uses_up_key: bool = false
@export_multiline var text: String = "It's locked."

## The key goes first, because it is for this.
func get_way(party: Party) -> Way:
	if key and party.inventory.get_amount(key) > 0:
		return Way.KEY
	var thief := party.find_thief()
	return Way.PICK if level > 0 and thief and thief.trait_aggregator.get_thievery() >= level else Way.NONE
