## The hero and someone get closer, or not. See [Bond].
class_name CommandChangeBond extends Command

const EDITOR_MENU := "Party/Change a bond"
const EDITOR_TEXT := "Bond with {bond}: {action}[ {points}]"
const EDITOR_REQUIRED: PackedStringArray = ["bond"]

enum Action {
	ADD_POINTS, ## Fewer than 0 takes them. This is also how they meet.
	NEXT_LEVEL, ## At once, without its scene.
	START_ROMANCE,
	END_ROMANCE,
}

@export var bond: Bond
@export var action: Action = Action.ADD_POINTS
## Only for the first action.
@export var points: int = 5
## Tells the player.
@export var is_shown: bool = true

func execute(context: CommandContext) -> void:
	var bonds: BondLog = GameManager.bonds
	var level := bonds.get_level(bond)
	bonds.meet(bond)
	match action:
		Action.ADD_POINTS:
			bonds.add_points(bond, points)
		Action.NEXT_LEVEL:
			bonds.raise(bond)
		Action.START_ROMANCE, Action.END_ROMANCE:
			bonds.set_sweetheart(bond, action == Action.START_ROMANCE)
	bonds.apply_to(GameManager.party)
	if not is_shown:
		return
	if bonds.get_level(bond) > level or action == Action.START_ROMANCE:
		await show_level(bond, context, action == Action.START_ROMANCE)
	elif action == Action.ADD_POINTS and points != 0:
		await CommandShowMessage.create((tr("%s will remember this.") if points > 0 else tr("%s won't forget this.")) % tr(bond.get_person())).execute(context)

## What they are now, and what it gives.
static func show_level(bond: Bond, context: CommandContext, is_romance: bool = false) -> void:
	var bonds: BondLog = GameManager.bonds
	Audio.play_jingle(Audio.sounds.item_found)
	var text := TranslationServer.translate("Bond with %s: %s!") % [TranslationServer.translate(bond.get_person()), bonds.get_title(bond)]
	var gift := bond.romance_description if is_romance else bond.levels[bonds.get_level(bond) - 1].description if bonds.get_level(bond) else ""
	if gift:
		text += "\n" + TranslationServer.translate(gift)
	await CommandShowMessage.create(text).execute(context)
	var team_skill := bond.levels[bonds.get_level(bond) - 1].team_skill if bonds.get_level(bond) and not is_romance else null
	if team_skill:
		await CommandShowMessage.create("%s\n%s" % [CommandLearnTeamSkill.get_text(team_skill), TranslationServer.translate(team_skill.description)]).execute(context)
