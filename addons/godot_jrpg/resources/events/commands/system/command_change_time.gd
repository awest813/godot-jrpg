## Goes to the next time that it is this hour. People are where they should be then.
class_name CommandChangeTime extends Command

const EDITOR_MENU := "Story/Change the time"
const EDITOR_TEXT := "Wait until {hour}:00"
const FADE_TIME := 0.8

@export_range(0, 23) var hour: int = 20
## The screen goes dark meanwhile.
@export var fades: bool = true

func execute(_context: CommandContext) -> void:
	if fades:
		await Fade.fade_out(FADE_TIME).finished
	GameManager.clock.go_to(hour)
	if fades:
		await Fade.fade_in(FADE_TIME).finished
