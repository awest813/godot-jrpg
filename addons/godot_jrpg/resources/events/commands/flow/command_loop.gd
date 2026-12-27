## Repeats its commands. [CommandBreak] leaves it.
class_name CommandLoop extends Command

const EDITOR_MENU := "Flow/Repeat"
const EDITOR_TEXT := "Repeat[ {times} times]"

## 0 repeats until a [CommandBreak].
@export var times: int = 0
@export var commands: CommandList

func execute(context: CommandContext) -> void:
	var count: int = 0
	while times <= 0 or count < times:
		count += 1
		var start := Time.get_ticks_usec()
		await EventRunner.run_in(commands, context)
		if context.is_breaking:
			context.is_breaking = false
			return
		if context.is_canceled:
			return
		# Commands that take no time would never let the game draw again.
		if times <= 0 and Time.get_ticks_usec() - start < 1000:
			await CommandWait.create(0.02).execute(context)
