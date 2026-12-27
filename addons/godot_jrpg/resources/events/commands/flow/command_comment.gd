## A note for whoever makes the game. It does nothing.
class_name CommandComment extends Command

const EDITOR_MENU := "Flow/Comment"
const EDITOR_TEXT := "# {text}"

@export_multiline var text: String

func execute(_context: CommandContext) -> void:
	pass
