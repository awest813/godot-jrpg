## Ends the event here. An event that happens only once doesn't count as done, so it can start again.
class_name CommandStop extends Command

const EDITOR_MENU := "Flow/Stop the event"
const EDITOR_TEXT := "Stop the event"

func execute(context: CommandContext) -> void:
	context.cancel()
