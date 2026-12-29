## Plays a sound once.
class_name CommandPlaySFX extends Command

const EDITOR_MENU := "Screen and sound/Play a sound"
const EDITOR_TEXT := "Play the sound {sfx}"
const EDITOR_REQUIRED: PackedStringArray = ["sfx"]

@export var sfx: SFX
## Added to the one of the sound.
@export_range(-80.0, 6.0) var volume_db: float = 0.0
@export_range(0.01, 4.0) var pitch_scale: float = 1.0

static func create(_sfx: SFX, _vol: float = 0.0, _pitch: float = 1.0, _wait: bool = false) -> CommandPlaySFX:
	var cmd = CommandPlaySFX.new()
	cmd.sfx = _sfx
	cmd.volume_db = _vol
	cmd.pitch_scale = _pitch
	cmd.is_wait = _wait
	return cmd

## Play SFX
func execute(_context: CommandContext) -> void:
	await Audio.play_sfx(sfx, volume_db, pitch_scale)
