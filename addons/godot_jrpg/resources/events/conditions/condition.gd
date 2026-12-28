## Something about the game that is true or false. [CommandIf] and [Choice] use it.
## [code]EDITOR_TEXT[/code] works as in [Command].
@abstract class_name Condition extends Resource

@abstract func is_met() -> bool

## For what can be counted: what there is and what is needed. A [QuestStep] shows it.
func get_progress() -> Vector2i:
	return Vector2i.ZERO
