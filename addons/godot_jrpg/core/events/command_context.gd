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

func _init(_source: Node = null, _scene: Node = null) -> void:
	source = _source
	scene = _scene

## Skips the commands that come after the current one.
func cancel() -> void:
	is_canceled = true
