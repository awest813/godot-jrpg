## What the player reads for an action: the key, or the button if there is a gamepad.
class_name ButtonNames extends RefCounted

static func get_for(action: StringName) -> String:
	for event in InputMap.action_get_events(action) if InputMap.has_action(action) else []:
		if event is InputEventJoypadButton and Input.get_connected_joypads():
			return event.as_text().get_slice("(", 1).get_slice(",", 0).trim_suffix(")")
		if event is InputEventKey and not Input.get_connected_joypads():
			return OS.get_keycode_string(event.keycode if event.keycode else event.physical_keycode)
	return "?"
