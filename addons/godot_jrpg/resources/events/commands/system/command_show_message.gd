## Shows a text in the dialogue balloon, without a dialogue file.
class_name CommandShowMessage extends Command

const EDITOR_MENU := "Talk/Show a message"
const EDITOR_TEXT := "{text}"

@export_multiline var text: String

static func create(_text: String) -> CommandShowMessage:
	var cmd := CommandShowMessage.new()
	cmd.text = _text
	return cmd

func execute(context: CommandContext) -> void:
	await CommandStartDialogue.create(DialogueManager.create_resource_from_text("~ start\n%s\n=> END" % text)).execute(context)
