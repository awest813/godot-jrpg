## What the player reads for an action: the key, or the button if there is a gamepad.
class_name ButtonNames extends RefCounted

## From the button below, to the right, to the left and above, as each maker calls them.
const FACES: Dictionary[String, Array] = {
	"xbox": ["A", "B", "X", "Y"],
	"sony": ["Cross", "Circle", "Square", "Triangle"],
	"nintendo": ["B", "A", "Y", "X"],
}
## Parts of the names of the gamepads. Any other is like the first one.
const MAKERS: Dictionary[String, String] = {
	"ps3": "sony", "ps4": "sony", "ps5": "sony", "playstation": "sony", "dualshock": "sony", "dualsense": "sony", "sony": "sony",
	"nintendo": "nintendo", "switch": "nintendo", "joy-con": "nintendo",
}
## In the order of [constant FACES].
const OTHERS: Dictionary[JoyButton, Array] = {
	JOY_BUTTON_LEFT_SHOULDER: ["LB", "L1", "L"],
	JOY_BUTTON_RIGHT_SHOULDER: ["RB", "R1", "R"],
	JOY_BUTTON_START: ["Menu", "Options", "+"],
	JOY_BUTTON_BACK: ["View", "Share", "-"],
}

static func get_for(action: StringName) -> String:
	var pads := Input.get_connected_joypads()
	for event in InputMap.action_get_events(action) if InputMap.has_action(action) else []:
		if event is InputEventJoypadButton and pads:
			return get_button_name(event.button_index, Input.get_joy_name(pads[0]))
		if event is InputEventKey and pads.is_empty():
			return OS.get_keycode_string(event.keycode if event.keycode else event.physical_keycode)
	return "?"

static func get_button_name(button: JoyButton, pad_name: String) -> String:
	var maker := "xbox"
	for part in MAKERS:
		if pad_name.containsn(part):
			maker = MAKERS[part]
			break
	if button >= JOY_BUTTON_A and button <= JOY_BUTTON_Y:
		return FACES[maker][button]
	if OTHERS.has(button):
		return OTHERS[button][FACES.keys().find(maker)]
	var event := InputEventJoypadButton.new()
	event.button_index = button
	return event.as_text().get_slice("(", 1).get_slice(",", 0).trim_suffix(")")
