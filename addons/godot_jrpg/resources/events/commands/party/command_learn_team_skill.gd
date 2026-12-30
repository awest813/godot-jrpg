## Teaches the party something to do together and tells the player. One that is known does nothing. See [TeamSkill].
class_name CommandLearnTeamSkill extends Command

const EDITOR_MENU := "Party/Teach a team attack"
const EDITOR_TEXT := "Teach the team attack {skill}"
const EDITOR_REQUIRED: PackedStringArray = ["skill"]

@export var skill: TeamSkill

func execute(context: CommandContext) -> void:
	if GameManager.party.learn_team_skill(skill):
		Audio.play_jingle(Audio.sounds.item_found)
		await CommandShowMessage.create(get_text(skill)).execute(context)

static func get_text(learned: TeamSkill) -> String:
	return TranslationServer.translate("New team attack: %s!") % TranslationServer.translate(learned.display_name)
