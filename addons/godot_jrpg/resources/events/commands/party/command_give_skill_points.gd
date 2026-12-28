## Gives points for the [SkillBoard], besides the ones of the levels, and tells the player.
class_name CommandGiveSkillPoints extends Command

const EDITOR_MENU := "Party/Give skill points"
const EDITOR_TEXT := "Give {points} skill points[ to {player}]"
const EDITOR_REQUIRED: PackedStringArray = ["points"]

@export var points: int = 5
## Empty is everybody in the party.
@export var player: Player

func execute(context: CommandContext) -> void:
	var names: PackedStringArray = []
	for member in GameManager.party.get_members():
		if member.skill_board and (player == null or GameManager.party.find_in([member], player)):
			member.bonus_skill_points += points
			names.append(tr(member.name))
	if names:
		Audio.play_jingle(Audio.sounds.item_found)
		await CommandShowMessage.create(tr("%s: +%d skill points!") % [", ".join(names), points]).execute(context)
