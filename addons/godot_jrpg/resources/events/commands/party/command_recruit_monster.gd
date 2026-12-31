## A monster joins the ones of the player. After a [CommandStartBattle], or in an [Encounter3D], it is the one that they beat.
## If the player doesn't want it, what goes after this doesn't happen, and an [Encounter3D] stays where it is.
class_name CommandRecruitMonster extends Command

const EDITOR_MENU := "Party/Recruit a monster"
const EDITOR_TEXT := "Recruit: {monster}"
const EDITOR_REQUIRED: PackedStringArray = ["monster"]

@export var monster: TeamMonster
## The player can say no.
@export var asks: bool = true
## What the player reads first. Empty is the usual text.
@export_multiline var text: String = ""

static func create(_monster: TeamMonster, _asks: bool = true) -> CommandRecruitMonster:
	var cmd := CommandRecruitMonster.new()
	cmd.monster = _monster
	cmd.asks = _asks
	return cmd

func execute(context: CommandContext) -> void:
	var team: MonsterTeam = GameManager.monster_team
	if team.has(monster):
		return
	var title := tr(monster.get_title())
	if asks:
		var question := tr(text) if text else tr("%s gets up, and looks at you. It wants to join you!") % title
		if await CommandShowChoices.ask(TalkLine.create("", question).to_script_line(), [tr("Come with us!"), tr("Not now")]) != 0:
			await CommandShowMessage.create(tr("%s goes back to its place.") % title).execute(context)
			context.cancel()
			return
	team.recruit(monster)
	Audio.play_jingle(Audio.sounds.quest_done)
	await CommandShowMessage.create(tr("%s joined your monsters!") % title if team.fighters.has(monster)
			else tr("%s joined your monsters, and waits for a place in the team.") % title).execute(context)
	GameManager.quests.check()
