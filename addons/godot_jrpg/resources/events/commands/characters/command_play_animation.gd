## Plays an animation of a character. See [CharacterVisual3D].
class_name CommandPlayAnimation extends Command

const EDITOR_MENU := "Characters/Play an animation"
const EDITOR_TEXT := "{character} plays {animation}"
const EDITOR_REQUIRED: PackedStringArray = ["character", "animation"]

## "player", "this" for the event that is running, or the name of another event of the map.
@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, "player,this") var character: String = "this"
@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, "attack,cast,item,hit,defend,ko,victory,idle") var animation: String = "attack"
## Stays in the last pose, like someone who fell. The player gets up when the event ends.
@export var stays: bool = false

func execute(context: CommandContext) -> void:
	var who := context.find_character(character)
	if who:
		await CharacterMover.play(who, animation, stays)
