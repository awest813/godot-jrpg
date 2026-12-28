## Ends what [CommandMoveCamera] did, before the event ends.
class_name CommandReturnCamera extends Command

const EDITOR_MENU := "Camera/Back to the player"
const EDITOR_TEXT := "The camera goes back to the player, in {time} s"

## In seconds. 0 is a cut.
@export var time: float = 1.0

func execute(_context: CommandContext) -> void:
	var map := SceneFlow.get_active_scene() as Map3D
	if map:
		await map.scene_camera.release(time)
