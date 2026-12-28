## A conversation written in the event itself. For answers, put a [CommandShowChoices] after it.
class_name CommandTalk extends Command

const EDITOR_MENU := "Talk/Conversation"
const EDITOR_TEXT := "{lines}"
const EDITOR_REQUIRED: PackedStringArray = ["lines"]

@export var lines: Array[TalkLine] = []
## The camera goes beside the player and who they talk to.
@export var shows_speakers: bool = false

static func create(_lines: Array[TalkLine]) -> CommandTalk:
	var cmd := CommandTalk.new()
	cmd.lines = _lines
	return cmd

func execute(context: CommandContext) -> void:
	var dialogue := TalkLine.make_dialogue(lines)
	if dialogue == null:
		return
	var command := CommandStartDialogue.create(dialogue)
	command.shows_speakers = shows_speakers
	await command.execute(context)
