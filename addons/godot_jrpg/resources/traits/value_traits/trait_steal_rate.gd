## Changes how often they manage to steal, in a battle and from people: 2 is twice as often.
class_name TraitStealRate extends TraitValue

const EDITOR_TEXT := "Stealing works x{multiplier}"

@export_range(0.0, 5.0, 0.05) var multiplier: float = 1.5

func _to_string() -> String:
	return "[Trait:STEAL RATE | Multiplier %s]" % multiplier
