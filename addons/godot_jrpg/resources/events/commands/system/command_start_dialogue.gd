## Starts a conversation of a dialogue file, made in the screen Dialogue.
class_name CommandStartDialogue extends Command

const EDITOR_MENU := "Talk/Start a dialogue"
const EDITOR_TEXT := "Dialogue {dialogue}, from \"{title}\""
const EDITOR_REQUIRED: PackedStringArray = ["dialogue"]

@export var dialogue: DialogueResource
## The title in the file where it starts.
@export var title: String = "start"
## The camera goes beside the player and who they talk to.
@export var shows_speakers: bool = false

static func create(_dialogue: DialogueResource, _title: String = "start") -> CommandStartDialogue:
	var cmd = CommandStartDialogue.new()
	cmd.is_wait = true
	cmd.dialogue = _dialogue
	cmd.title = _title
	return cmd

func execute(context: CommandContext) -> void:
	var map := SceneFlow.get_active_scene() as Map3D
	if shows_speakers and map and is_instance_valid(context.source) and context.source is Node3D:
		map.scene_camera.show_view(map.scene_camera.get_view_of_talk(map.player, context.source), SceneMath.TALK_CAMERA_TIME)
	await show_dialogue(dialogue, title)

## [param extra_states] are objects whose properties the dialogue can read and change.
static func show_dialogue(_dialogue: DialogueResource, _title: String, extra_states: Array = []) -> void:
	GameManager.change_game_state(GameManager.GameStates.DIALOGUE)
	await DialogueManager.show_dialogue_balloon(_dialogue, _title, extra_states).tree_exited
	GameManager.get_back_to_last_game_state()
