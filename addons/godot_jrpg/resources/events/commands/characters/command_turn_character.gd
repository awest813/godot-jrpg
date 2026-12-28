## Turns a character to someone or something.
class_name CommandTurnCharacter extends Command

const EDITOR_MENU := "Characters/Turn"
const EDITOR_TEXT := "{character} turns to {towards}"
const EDITOR_REQUIRED: PackedStringArray = ["character", "towards"]

## "player", "this" for the event that is running, or the name of another event of the map.
@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, "player,this") var character: String = "this"
## Like [member character], or the name of a marker.
@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, "player,this") var towards: String = "player"

func execute(context: CommandContext) -> void:
	var who := context.find_character(character)
	var target := context.find_character(towards)
	if who and target:
		await CharacterMover.turn(who, target.global_position)
