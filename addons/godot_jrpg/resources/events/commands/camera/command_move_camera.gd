## Shows a place or someone of the map. The camera goes back to the player when the event ends.
class_name CommandMoveCamera extends Command

const EDITOR_MENU := "Camera/Show a place or someone"
const EDITOR_TEXT := "The camera shows {target}, in {time} s"
const EDITOR_REQUIRED: PackedStringArray = ["target"]

## A [Marker3D] is the place of the camera, which looks to its -Z. For someone, the camera goes in front of
## them: "player", "this" for the event that is running, or the name of another event.
@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, "player,this") var target: String = ""
## How long it takes, in seconds. 0 is a cut.
@export var time: float = 1.5
## In metres, from someone. A marker doesn't use it.
@export var distance: float = 3.0
## In degrees. A small one is like a telescope. 0 doesn't change it.
@export_range(0.0, 100.0) var fov: float = 0.0

func execute(context: CommandContext) -> void:
	var map := SceneFlow.get_active_scene() as Map3D
	var node := context.find_character(target)
	if map == null or node == null:
		return
	var view := node.global_transform if node is Marker3D else map.scene_camera.get_view_of(node, distance)
	await map.scene_camera.show_view(view, time, fov)
