## In the scene of an [Outing]: what was said or done was nice, or it wasn't. Who came along shows it.
class_name CommandDateMood extends Command

const EDITOR_MENU := "Party/Change the mood of a date"
const EDITOR_TEXT := "The mood changes: {amount}"

## Fewer than 0 is a mistake.
@export_range(-5, 5) var amount: int = 1

func execute(context: CommandContext) -> void:
	context.mood += amount
	var map := SceneFlow.get_active_scene() as Map3D
	var partner := map.find_child(CommandGoOut.PARTNER, true, false) as CharacterVisual3D if map else null
	if partner and amount != 0:
		Emote3D.show_on(partner, &"love" if amount > 1 else &"song" if amount > 0 else &"silence")
	if amount > 0:
		Audio.play_sfx(Audio.sounds.gift)
