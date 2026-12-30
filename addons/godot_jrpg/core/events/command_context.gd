## Where a list of commands is running.
class_name CommandContext extends RefCounted

## The map event that started the list, or null.
var source: Node
## The scene being played when the list started.
var scene: Node
## The rest of the list is skipped when this is true.
var is_canceled: bool = false
## Skips what is left of the [CommandLoop] being run, and leaves it.
var is_breaking: bool = false
## How an [Outing] is going. See [CommandDateMood].
var mood: int = 0

func _init(_source: Node = null, _scene: Node = null) -> void:
	source = _source
	scene = _scene

## Skips the commands that come after the current one.
func cancel() -> void:
	is_canceled = true

## Someone or something of the current map, by the name of its node. [code]player[/code] is the player and
## [code]this[/code] is the event that started the list. Returns null if there is none.
func find_character(character: String) -> Node3D:
	var map: Node = SceneFlow.get_active_scene()
	var found: Node3D = null
	match character:
		"player":
			found = map.player if map is Map3D else null
		"this":
			found = source as Node3D if is_instance_valid(source) else null
		_:
			found = map.find_child(character, true, false) as Node3D if map and character else null
	if found == null:
		push_error("[CommandContext] The map has nobody called \"%s\"." % character)
	return found
