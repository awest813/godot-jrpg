## Changes how fast the strong moves charge: 2 is twice as fast, 0 is never.
class_name TraitChargeRate extends TraitValue

const EDITOR_TEXT := "Strong moves charge x{multiplier}"

@export_range(0.0, 5.0, 0.05) var multiplier: float = 1.5

func _to_string() -> String:
	return "[Trait:CHARGE RATE | Multiplier %s]" % multiplier
