## Asks the player something and runs the commands of the answer.
class_name CommandShowChoices extends Command

const EDITOR_MENU := "Talk/Ask with choices"
const EDITOR_TEXT := "Ask: {text}"

@export_multiline var text: String = "Really?"
@export var choices: Array[Choice] = []

## What the dialogue writes the answer in.
class Answer extends RefCounted:
	var choice: int = -1

func execute(context: CommandContext) -> void:
	var lines: PackedStringArray = ["~ start", text]
	for i in choices.size():
		if choices[i].condition == null or choices[i].condition.is_met():
			lines.append("- %s\n\tset choice = %d" % [choices[i].text, i])
	lines.append("=> END")
	var answer := Answer.new()
	await CommandStartDialogue.show_dialogue(DialogueManager.create_resource_from_text("\n".join(lines)), "start", [answer])
	if answer.choice >= 0:
		await EventRunner.run_in(choices[answer.choice].commands, context)
