## Takes back what was learned in the [SkillBoard], and gives the points to spend them again.
class_name CommandForgetPanels extends Command

const EDITOR_MENU := "Party/Give the skill points back"
const EDITOR_TEXT := "Give the spent skill points back[ to {player}]"

## Empty is everybody in the party.
@export var player: Player

func execute(_context: CommandContext) -> void:
	for member in GameManager.party.get_members():
		if player == null or GameManager.party.find_in([member], player):
			member.forget_panels()
