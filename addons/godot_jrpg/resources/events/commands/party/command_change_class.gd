## Changes the class of someone in the party, who learns it first if they have to.
class_name CommandChangeClass extends Command

const EDITOR_MENU := "Party/Change a class"
const EDITOR_TEXT := "{player} becomes {player_class}"
const EDITOR_REQUIRED: PackedStringArray = ["player", "player_class"]

@export var player: Player
@export var player_class: PlayerClass

func execute(_context: CommandContext) -> void:
	var member := GameManager.party.find_member(player)
	if member:
		member.unlock_class(player_class)
		member.change_class(player_class, GameManager.party.inventory)
