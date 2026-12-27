## Runs a [CommandList] that was saved as a file, so many events can share it.
class_name CommandRunList extends Command

const EDITOR_MENU := "Flow/Run a shared event"
const EDITOR_TEXT := "Run {list}"
const EDITOR_REQUIRED: PackedStringArray = ["list"]

## Tells the event editor that this list is not a part of the command.
const SHARED_LIST := "list"

@export var list: CommandList

func execute(context: CommandContext) -> void:
	await EventRunner.run_in(list, context)
