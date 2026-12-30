extends Control

## While true, the player can't press anything. Used during fades that end in another scene.
var is_locked: bool = false

func _ready() -> void:
	GameSettings.load_file()

func set_ui_lock(locked: bool) -> void:
	is_locked = locked

	if is_locked:
		var focus_owner = get_viewport().gui_get_focus_owner()
		if focus_owner:
			focus_owner.release_focus()

func _input(_event: InputEvent) -> void:
	if is_locked:
		get_viewport().set_input_as_handled()
