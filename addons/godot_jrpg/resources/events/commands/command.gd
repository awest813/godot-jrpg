class_name Command extends Resource

@export var is_wait: bool = true

@warning_ignore("unused_signal")
signal finished

## Abstract method for resolving commands. Overwrite in the child classes, and always emit
## [signal finished] at the end, otherwise a command with [member is_wait] blocks its list forever.
func resolve() -> void:
	finished.emit()
