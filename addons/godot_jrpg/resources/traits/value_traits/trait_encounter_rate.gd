## Changes how often random battles start, for the whole party: 0.5 is half of them, 0 is none.
class_name TraitEncounterRate extends TraitValue

const EDITOR_TEXT := "Random battles x{multiplier}"

@export_range(0.0, 5.0, 0.05) var multiplier: float = 0.5

func _to_string() -> String:
	return "[Trait:ENCOUNTER RATE | Multiplier %s]" % multiplier
