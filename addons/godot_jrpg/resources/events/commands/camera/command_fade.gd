## Covers the screen with a colour, or shows it again. What happens in between can't be seen, like someone who
## moves to another place.
class_name CommandFade extends Command

const EDITOR_MENU := "Camera/Fade"
const EDITOR_TEXT := "Fade {kind}, in {time} s"

enum Kind {OUT, IN}

@export var kind: Kind = Kind.OUT
@export var time: float = 0.6
@export var color: Color = Color.BLACK

static var is_covered: bool = false

func execute(_context: CommandContext) -> void:
	var seconds := maxf(time, 0.01)
	is_covered = kind == Kind.OUT
	if is_covered:
		await Fade.fade_out(seconds, color).finished
	else:
		await Fade.fade_in(seconds, color).finished

## Undoes a fade that an event forgot, or that a defeat left in the middle.
static func show_screen() -> void:
	if is_covered:
		is_covered = false
		if not SceneFlow.is_changing:
			Fade.fade_in(0.4)
