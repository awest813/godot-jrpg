## Whether someone is in the party, fighting or waiting.
class_name ConditionHasMember extends Condition

const EDITOR_TEXT := "{player} is in the party: {value}"
const EDITOR_REQUIRED: PackedStringArray = ["player"]

@export var player: Player
@export var value: bool = true

func is_met() -> bool:
	return (GameManager.party.find_member(player) != null) == value
