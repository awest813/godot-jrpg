## The music waits until it ends.
class_name CommandPlayJingle extends Command

const EDITOR_MENU := "Screen and sound/Play a short tune"
const EDITOR_TEXT := "Play the short tune {jingle}"
const EDITOR_REQUIRED: PackedStringArray = ["jingle"]

@export var jingle: Music

func execute(_context: CommandContext) -> void:
	await Audio.play_jingle(jingle)
