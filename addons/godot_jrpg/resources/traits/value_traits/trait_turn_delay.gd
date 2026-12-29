## Changes how long the battler waits between turns: 0.5 for haste, 2.0 for slow.
class_name TraitTurnDelay extends TraitValue

const EDITOR_TEXT := "Wait between turns x{multiplier}"

@export_range(0.1, 10.0, 0.05) var multiplier: float = 1.0

func _to_string() -> String:
	return "[Trait:TURN DELAY | Multiplier %s]" % multiplier
