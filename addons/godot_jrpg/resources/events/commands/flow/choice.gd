## One of the answers of [CommandShowChoices].
class_name Choice extends Resource

const EDITOR_TEXT := "\"{text}\""

@export var text: String = "Yes"
## The answer is only there when this is met. Empty is always.
@export var condition: Condition
@export var commands: CommandList
