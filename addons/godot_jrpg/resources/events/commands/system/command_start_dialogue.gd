class_name CommandStartDialogue extends Command

@export var dialogue: DialogueResource
## The title in the file where it starts.
@export var title: String = "start"

static func create(_dialogue: DialogueResource, _title: String = "start") -> CommandStartDialogue:
	var cmd = CommandStartDialogue.new()
	cmd.is_wait = true
	cmd.dialogue = _dialogue
	cmd.title = _title
	return cmd

func execute(_context: CommandContext) -> void:
	GameManager.change_game_state(GameManager.GameStates.DIALOGUE)
	await DialogueManager.show_dialogue_balloon(dialogue, title).tree_exited
	GameManager.get_back_to_last_game_state()
