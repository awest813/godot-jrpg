class_name TraitStatusChanceDefend extends TraitChance

const EDITOR_TEXT := "Who hits it gets {status} ({chance}%)"
const EDITOR_REQUIRED: PackedStringArray = ["status"]

@export_range(0.0,100.0,1) var chance: float
@export var status: Status

func _to_string() -> String:
	return "[Trait:STATUS CHANCE DEF | %s %.2f]" % [status.name, chance]
