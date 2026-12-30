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
	await CommandShowMessage.create(tr("Now you can ride %s! Press %s to call, and again to get off.") % [tr(mount.display_name), get_button()]).execute(context)

## The name of the key, or of the button if there is a gamepad.
static func get_button() -> String:
	for event in InputMap.action_get_events(Riding3D.ACTION) if InputMap.has_action(Riding3D.ACTION) else []:
		if event is InputEventJoypadButton and Input.get_connected_joypads():
			return event.as_text().get_slice("(", 1).get_slice(",", 0).trim_suffix(")")
		if event is InputEventKey and not Input.get_connected_joypads():
			return OS.get_keycode_string(event.keycode if event.keycode else event.physical_keycode)
	return "?"
