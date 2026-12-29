## Makes a character walk to some places, one after the other. Nothing stops them, so put a [Marker3D] on each
## corner of the way. They are back in their place when the player returns to the map.
class_name CommandMoveCharacter extends Command

const EDITOR_MENU := "Characters/Walk"
const EDITOR_TEXT := "{character} walks[ to {points}][, by {offset}]"
const EDITOR_REQUIRED: PackedStringArray = ["character"]

## "player", "this" for the event that is running, or the name of another event of the map.
@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, "player,this") var character: String = "player"
## The names of the markers or events to go to, in order. "player" goes to the player.
@export var points: Array[String] = []
## In metres, from the last point, or from where they are if there is none.
@export var offset: Vector3 = Vector3.ZERO
@export var runs: bool = false

func execute(context: CommandContext) -> void:
	var walker := context.find_character(character)
	if walker == null:
		return
	var path: Array[Vector3] = []
	for point in points:
		var target := context.find_character(point)
		if target:
			path.append(target.global_position)
			if point == points.back() and offset == Vector3.ZERO and (target is FieldPlayer3D or target is MapEvent3D):
				SceneMath.stop_before(path, walker.global_position)
	if offset != Vector3.ZERO:
		path.append((path.back() if path else walker.global_position) + offset)
	await CharacterMover.walk(walker, path, CharacterMover.RUN_SPEED if runs else CharacterMover.WALK_SPEED)
