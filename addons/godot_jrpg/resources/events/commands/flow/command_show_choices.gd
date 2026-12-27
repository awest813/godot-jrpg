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
	var shown := choices.filter(func(choice: Choice): return choice.condition == null or choice.condition.is_met())
	var answer := await ask(text, shown.map(func(choice: Choice): return choice.text))
	if answer >= 0:
		await EventRunner.run_in(shown[answer].commands, context)

## Asks in the dialogue balloon and returns the index of the answer, or -1 if there was none.
static func ask(question: String, answers: Array) -> int:
	var lines: PackedStringArray = ["~ start", question]
	for i in answers.size():
		lines.append("- %s\n\tset choice = %d" % [answers[i], i])
	lines.append("=> END")
	var answer := Answer.new()
	await CommandStartDialogue.show_dialogue(DialogueManager.create_resource_from_text("\n".join(lines)), "start", [answer])
	return answer.choice
