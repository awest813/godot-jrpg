## Leaves the [CommandLoop] around it.
class_name CommandBreak extends Command

const EDITOR_MENU := "Flow/Leave the repetition"
const EDITOR_TEXT := "Leave the repetition"

func execute(context: CommandContext) -> void:
	context.is_breaking = true
