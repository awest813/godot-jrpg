## Gives the party a [Mount], like a horse, and tells the player how to call it. Without one, takes away theirs.
class_name CommandSetMount extends Command

const EDITOR_MENU := "Party/Give a horse"
const EDITOR_TEXT := "The party can ride[ {mount}]"

## Empty takes away the one they have.
@export var mount: Mount
## Tells the player about it.
@export var shows_message: bool = true

func execute(context: CommandContext) -> void:
	GameManager.party.mount = mount
	GameManager.party.is_riding = false
	if mount == null or not shows_message:
		return
	Audio.play_jingle(Audio.sounds.item_found)
	await CommandShowMessage.create(tr("Now you can ride %s! Press %s to call, and again to get off.") % [tr(mount.display_name), ButtonNames.get_for(Riding3D.ACTION)]).execute(context)
