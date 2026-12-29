class_name TraitStatusChanceAttack extends TraitChance

const EDITOR_TEXT := "Its blows give {status} ({chance}%)"
const EDITOR_REQUIRED: PackedStringArray = ["status"]

@export_range(0.0,100.0,1) var chance: float
@export var status: Status

func _to_string() -> String:
	return "[Trait:STATUS CHANCE ATK | %s %.2f]" % [status.name, chance]
