## Adds a character to the party. Someone who left before comes back as they were.
class_name CommandJoinParty extends Command

const EDITOR_MENU := "Party/Someone joins"
const EDITOR_TEXT := "{player} joins the party"
const EDITOR_REQUIRED: PackedStringArray = ["player"]

@export var player: Player
## Comes with at least the average level of the party.
@export var catches_up: bool = true
@export var shows_message: bool = true

func execute(context: CommandContext) -> void:
	var joined := GameManager.party.join(player, GameManager.party.get_average_level() if catches_up else 1)
	if joined and shows_message:
		await CommandShowMessage.create(tr("%s joined the party!") % tr(joined.name)).execute(context)
