## Changes the music. It goes on until something else changes it.
class_name CommandPlayMusic extends Command

const EDITOR_MENU := "Screen and sound/Play music"
const EDITOR_TEXT := "Play the music {music}"
const EDITOR_REQUIRED: PackedStringArray = ["music"]

@export var music: Music
## How long the one before takes to go, in seconds.
@export var fade_time: float = 0.8

func execute(_context: CommandContext) -> void:
	Audio.play_music(music, fade_time)
