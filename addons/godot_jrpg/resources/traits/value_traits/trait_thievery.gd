## Can pick the pockets of the people on the maps, and every [Lock] of this level or less. The best one of the party does it.
class_name TraitThievery extends TraitValue

const EDITOR_TEXT := "Picks pockets, and locks up to level {level}"

@export_range(1, 5) var level: int = 1

func _to_string() -> String:
	return "[Trait:THIEVERY | Level %d]" % level
