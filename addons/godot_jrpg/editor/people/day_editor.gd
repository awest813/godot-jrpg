## The tab "Day": where everybody is at each hour. Drag the start of a part of the day, or the hour at the top to see
## on the map where they are.
@tool
extends "res://addons/godot_jrpg/editor/people/person_form.gd"

signal hour_moved

const Timeline := preload("res://addons/godot_jrpg/editor/people/day_timeline.gd")

var timeline: Timeline
var details: Control
var hour_number: SpinBox
var place_label: Label
var draw_button: Button
var clear_button: Button
var inside_box: CheckBox
var movement_options: OptionButton
var movement_row: Control
var delete_button: Button
var home_button: Button
var clock_button: Button
var note: Label
## The routine being edited.
var index: int = -1

func _ready() -> void:
	var left := add_column("", 1.7)
	timeline = Timeline.new()
	timeline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timeline.person_chosen.connect(_on_person_chosen)
	timeline.start_moved.connect(func(moved: int, hour: int): change_routine(moved, &"from_hour", hour))
	timeline.hour_moved.connect(func(_hour: float): hour_moved.emit())
	left.add_child(timeline)
	var right := add_column("")
	var bar := HFlowContainer.new()
	right.add_child(bar)
	make_button(bar, "Add", "Add", _on_add_pressed, "Something else to do from the hour of the line on.")
	home_button = make_button(bar, "Goes home at night", "", _on_home_pressed, "Here from 7, and at home from 20. Then click on the way to the door.")
	delete_button = make_button(bar, "Delete", "Remove", _on_delete_pressed)
	clock_button = make_button(right, "Turn on day and night in this map", "", _on_clock_pressed, "Sets \"Time Speed\" and \"Day Look\" of the map.")
	note = make_note(right)
	details = VBoxContainer.new()
	right.add_child(details)
	hour_number = make_number(0, 23, 1, ":00", _on_hour_changed)
	hour_number.allow_greater = false
	add_field(details, "From", hour_number)
	place_label = Label.new()
	place_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_field(details, "Goes to", place_label, "The places they walk through. The last one is where they stay.")
	var way_bar := HBoxContainer.new()
	details.add_child(way_bar)
	draw_button = make_button(way_bar, "Draw the way", "Edit", _on_draw_pressed, "Click on the map for each corner. The last one is the place.")
	draw_button.toggle_mode = true
	clear_button = make_button(way_bar, "Own place", "Clear", func(): change_routine(index, &"way", Array([], TYPE_STRING, &"", null)),
			"They go back to where they stand on the map.")
	inside_box = CheckBox.new()
	inside_box.text = "through a door"
	inside_box.toggled.connect(func(is_on: bool): change_routine(index, &"is_inside", is_on))
	add_field(details, "Goes in", inside_box, "Nobody sees them or can talk to them until the next hour of their day.")
	movement_options = make_options(JRPGPeople.MOVEMENTS, func(chosen: int): change_routine(index, &"movement", chosen))
	movement_row = add_field(details, "There", movement_options)

func edit(_person: Node3D) -> void:
	if _person != person:
		index = -1
	super(_person)

func fill() -> void:
	var routines: Array = person.get("routines")
	if index >= routines.size() or index >= 0 and routines[index] == null:
		index = -1
	if index < 0:
		index = JRPGPeople.get_index_at(routines, timeline.hour)
	var map := JRPGPeople.get_map(person)
	timeline.show_people(JRPGPeople.find_all(map), person, index)
	details.visible = index >= 0
	delete_button.visible = index >= 0
	home_button.visible = index < 0
	clock_button.visible = JRPGLibrary.is_a(map, &"Map3D") and map.get("time_speed") == 0.0
	var is_drawing: bool = drawer.is_drawing and drawer.routine >= 0
	draw_button.set_pressed_no_signal(is_drawing)
	note.visible = is_drawing or index < 0
	note.text = drawer.HINT if is_drawing else "%s is always in the same place. Add the first part of their day." % person.name
	if index < 0:
		return
	var routine: Resource = routines[index]
	var way: Array = routine.get("way")
	hour_number.value = routine.get("from_hour")
	place_label.text = " > ".join(way) if way else "Own place"
	place_label.tooltip_text = place_label.text
	clear_button.disabled = way.is_empty()
	inside_box.button_pressed = routine.get("is_inside")
	movement_options.select(routine.get("movement"))
	movement_row.visible = not routine.get("is_inside")

# --- Changes ---
func change_routine(changed: int, property: StringName, value: Variant) -> void:
	if is_filling or person == null:
		return
	var routines: Array = person.get("routines")
	if changed >= 0 and changed < routines.size() and routines[changed].get(property) != value:
		change("Change the day", &"routines", JRPGPeople.with_change(routines, changed, property, value))

func add_routines(added: Array) -> void:
	var routines: Array = person.get("routines") + added
	index = routines.size() - 1
	change("Add to the day", &"routines", JRPGPeople.make_routines(routines))
	refresh()

# --- Signals ---
func _on_person_chosen(chosen: Node, chosen_index: int) -> void:
	drawer.stop()
	if chosen != person:
		edit(chosen)
		index = chosen_index
		EditorInterface.get_selection().clear()
		EditorInterface.get_selection().add_node(chosen)
	index = chosen_index
	refresh()

func _on_hour_changed(hour: float) -> void:
	if is_filling:
		return
	change_routine(index, &"from_hour", JRPGPeople.clamp_hour(person.get("routines"), index, int(hour)))
	refresh()

func _on_add_pressed() -> void:
	var hour := JRPGPeople.get_free_hour(person.get("routines"), int(timeline.hour))
	if hour >= 0:
		add_routines([JRPGPeople.make_routine(hour)])

func _on_home_pressed() -> void:
	var day := JRPGPeople.make_routine(7)
	day.set("movement", person.get("movement"))
	add_routines([day, JRPGPeople.make_routine(20, true)])
	drawer.start(person, index)

func _on_delete_pressed() -> void:
	drawer.stop()
	var routines: Array = person.get("routines").duplicate()
	routines.remove_at(index)
	index = -1
	change("Delete from the day", &"routines", routines)
	refresh()

func _on_draw_pressed() -> void:
	if drawer.is_drawing:
		drawer.stop()
		return
	# A new way, instead of a longer one.
	change_routine(index, &"way", Array([], TYPE_STRING, &"", null))
	drawer.start(person, index)

func _on_clock_pressed() -> void:
	var map := JRPGPeople.get_map(person)
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action("Turn on day and night", UndoRedo.MERGE_DISABLE, map)
	undo_redo.add_do_property(map, "time_speed", 2.0)
	undo_redo.add_undo_property(map, "time_speed", map.get("time_speed"))
	if map.get("day_look") == null:
		undo_redo.add_do_property(map, "day_look", load("res://addons/godot_jrpg/resources/time/default_day.tres"))
		undo_redo.add_undo_property(map, "day_look", null)
	undo_redo.commit_action()
