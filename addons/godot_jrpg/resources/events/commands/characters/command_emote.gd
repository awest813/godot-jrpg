## Shows a small bubble over the head of a character: surprise, a question, anger... See [Emote3D].
class_name CommandEmote extends Command

const EDITOR_MENU := "Characters/Show an emote"
const EDITOR_TEXT := "{character}: {emote}"
const EDITOR_REQUIRED: PackedStringArray = ["character", "emote"]

## "player", "this" for the event that is running, or the name of another event of the map.
@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, "player,this") var character: String = "this"
@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, "surprise,question,silence,anger,love,song,worry,idea,sleep") var emote: String = "surprise"
## How long it stays, in seconds.
@export_range(0.3, 10.0, 0.1) var time: float = SceneMath.EMOTE_TIME

func execute(context: CommandContext) -> void:
	var who := context.find_character(character)
	var visual := CharacterMover.get_visual(who) if who else null
	if visual == null:
		return
	Emote3D.show_on(visual, emote, time)
	if is_wait:
		var tween := visual.create_tween()
		tween.tween_interval(time)
		await tween.finished
