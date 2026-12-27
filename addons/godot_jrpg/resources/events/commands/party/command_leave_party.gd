## Takes a character out of the party. The last one can't leave.
class_name CommandLeaveParty extends Command

const EDITOR_MENU := "Party/Someone leaves"
const EDITOR_TEXT := "{player} leaves the party"
const EDITOR_REQUIRED: PackedStringArray = ["player"]

@export var player: Player
## Gives what they wear to the party. Otherwise they take it with them.
@export var leaves_equipment: bool = false
@export var shows_message: bool = true

func execute(context: CommandContext) -> void:
	var member := GameManager.party.find_member(player)
	if GameManager.party.leave(player, leaves_equipment) and shows_message:
		await CommandShowMessage.create(tr("%s left the party.") % tr(member.name)).execute(context)
