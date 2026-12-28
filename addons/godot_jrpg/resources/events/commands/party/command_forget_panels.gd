## Takes back what was learned in the [SkillBoard], and gives the points to spend them again.
class_name CommandForgetPanels extends Command

const EDITOR_MENU := "Party/Give the skill points back"
const EDITOR_TEXT := "Give the spent skill points back[ to {player}]"

## Empty is everybody in the party.
@export var player: Player
## The player chooses who, between the ones who learned something. [member player] isn't used then.
@export var asks: bool = false
@export_group("Texts")
@export_multiline var question: String = "Who will choose their panels again?"
@export var nobody: String = "Nobody"
## [code]{name}[/code] is who, and [code]{points}[/code] what they can spend now.
@export_multiline var after: String = "{name} has {points} skill points to spend."
@export_multiline var nothing_learned: String = "Nobody has learned a panel yet."

func execute(context: CommandContext) -> void:
	if asks:
		await ask(context)
		return
	for member in GameManager.party.get_members():
		if player == null or GameManager.party.find_in([member], player):
			member.forget_panels()

func ask(context: CommandContext) -> void:
	var members := GameManager.party.get_members().filter(func(member: Player): return not member.get_learned_panels().is_empty())
	if members.is_empty():
		await CommandShowMessage.create(tr(nothing_learned)).execute(context)
		return
	var answers := members.map(func(member: Player): return member.name)
	answers.append(tr(nobody))
	var answer := await CommandShowChoices.ask(tr(question), answers)
	if answer < 0 or answer >= members.size():
		return
	var chosen: Player = members[answer]
	chosen.forget_panels()
	Audio.play_sfx(Audio.sounds.heal)
	await CommandShowMessage.create(tr(after).format({name = chosen.name, points = chosen.get_skill_points()})).execute(context)
