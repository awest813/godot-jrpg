## After [CommandPlayMusic] or [CommandStopMusic].
class_name CommandMapMusic extends Command

const EDITOR_MENU := "Screen and sound/Go back to the music of the map"
const EDITOR_TEXT := "Go back to the music of the map"

@export var fade_time: float = 0.8

func execute(_context: CommandContext) -> void:
	var map := SceneFlow.get_active_scene() as Map3D
	if map and map.music:
		Audio.play_music(map.music, fade_time)
	else:
		Audio.stop_music(fade_time)
