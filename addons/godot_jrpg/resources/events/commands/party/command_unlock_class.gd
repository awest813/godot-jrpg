## Gives a class that can be chosen in the menu.
class_name CommandUnlockClass extends Command

const EDITOR_MENU := "Party/Teach a class"
const EDITOR_TEXT := "Teach the class {player_class}[ to {player}]"
const EDITOR_REQUIRED: PackedStringArray = ["player_class"]

@export var player_class: PlayerClass
## Empty is everybody in the party, and the ones who left it.
@export var player: Player

func execute(_context: CommandContext) -> void:
	var party := GameManager.party
	for member in party.get_members() + party.away:
		if player == null or party.find_in([member], player):
			member.unlock_class(player_class)
