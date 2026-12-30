## A text with the names of the keys, or of the buttons if there is a gamepad: "{cancel} Back" is "Backspace Back".
class_name KeyHints extends Label

@export var pattern: String = "":
	set(value):
		pattern = value
		update()

func _ready() -> void:
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	update()

func update() -> void:
	var names: Dictionary[String, String] = {}
	for found in RegEx.create_from_string("\\{(\\w+)\\}").search_all(pattern):
		names[found.get_string(1)] = ButtonNames.get_for(StringName(found.get_string(1)))
	text = tr(pattern).format(names)

func _on_joy_connection_changed(_device: int, _is_connected: bool) -> void:
	update()
