## Leaves the map in silence.
class_name CommandStopMusic extends Command

const EDITOR_MENU := "Screen and sound/Stop the music"
const EDITOR_TEXT := "Stop the music"

@export var fade_time: float = 1.5

func execute(_context: CommandContext) -> void:
	Audio.stop_music(fade_time)
