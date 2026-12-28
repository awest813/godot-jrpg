## The tab "Person": how someone looks, moves, and what they do while nobody talks to them.
@tool
extends "res://addons/godot_jrpg/editor/people/person_form.gd"

## New commands for the person. The tab "Commands" shows them.
signal job_given(commands: Array)

const NEWS_NONE := "Never"

var viewport: SubViewport
var model: Node3D
var model_path: String
var name_edit: LineEdit
var look_button: MenuButton
var job_button: MenuButton
var movement_options: OptionButton
var speed_number: SpinBox
var distance_number: SpinBox
var distance_row: Control
var pause_min_number: SpinBox
var pause_max_number: SpinBox
var route_box: Control
var route_label: Label
var draw_button: Button
var gesture_box: HFlowContainer
var gesture_number: SpinBox
var notice_number: SpinBox
var remarks_edit: TextEdit
var remark_number: SpinBox
var condition_buttons: Dictionary[StringName, MenuButton] = {}
var condition_edits: Dictionary[StringName, Button] = {}
var condition_types: Array[StringName] = []
var looks: PackedStringArray = []
var shops: PackedStringArray = []
var quests: PackedStringArray = []

func _ready() -> void:
	build_look()
	var walk := add_column("How they move")
	movement_options = make_options(JRPGPeople.MOVEMENTS, func(index: int): change("Change the movement", &"movement", index))
	add_field(walk, "Movement", movement_options, "The routines of the tab Day can change it at some hours.")
	speed_number = make_number(0.2, 8.0, 0.1, "m/s", func(value: float): change("Change the speed", &"walk_speed", value))
	add_field(walk, "Speed", speed_number, "Who goes faster than 3 runs.")
	distance_number = make_number(0.5, 20.0, 0.1, "m", func(value: float): change("Change the distance", &"distance", value))
	distance_row = add_field(walk, "Up to", distance_number, "How far from their place they walk. It is the circle on the map.")
	pause_min_number = make_number(0.0, 60.0, 0.5, "s", func(value: float): change("Change the pause", &"pause_min", value))
	pause_max_number = make_number(0.0, 60.0, 0.5, "s", func(value: float): change("Change the pause", &"pause_max", value))
	add_field(walk, "Stops from", pause_min_number, "How long they stand between two walks, at least.")
	add_field(walk, "to", pause_max_number, "How long they stand between two walks, at most.")
	route_box = VBoxContainer.new()
	walk.add_child(route_box)
	route_label = make_note(route_box)
	var bar := HBoxContainer.new()
	route_box.add_child(bar)
	draw_button = make_button(bar, "Draw the route", "Edit", _on_draw_pressed, "Click on the map for each corner.")
	draw_button.toggle_mode = true
	make_button(bar, "Clear", "Clear", _on_clear_pressed, "Empties the route. The places stay on the map.")
	build_life()

func build_look() -> void:
	var column := add_column("", 0.7)
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Name"
	name_edit.tooltip_text = "The name of the node. The commands and the dialogues find the person by it."
	name_edit.text_submitted.connect(func(_text: String): rename())
	name_edit.focus_exited.connect(rename)
	column.add_child(name_edit)
	var view := SubViewportContainer.new()
	view.stretch = true
	view.custom_minimum_size.y = 120 * EditorInterface.get_editor_scale()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(view)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	view.add_child(viewport)
	var camera := Camera3D.new()
	camera.fov = 32.0
	camera.position = Vector3(0, 1.1, 4.4)
	viewport.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 30, 0)
	viewport.add_child(light)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.6, 0.62, 0.7)
	viewport.add_child(world)
	var bar := HFlowContainer.new()
	column.add_child(bar)
	look_button = add_menu(bar, "Change the look", "What they look like: any scene of a CharacterVisual3D.", fill_looks, choose_look)
	job_button = add_menu(bar, "Give a job", "Adds the commands of a shopkeeper, an innkeeper or someone with a quest.", fill_jobs, choose_job)

func build_life() -> void:
	var life := add_column("What they do alone")
	notice_number = make_number(0.0, 20.0, 0.1, "m", func(value: float): change("Change who they look at", &"notice_distance", value))
	add_field(life, "Look from", notice_number, "They turn the head to the player from this far. 0 is never.")
	add_condition(life, "News \"!\"", &"news", "Never", "A \"!\" over the head while this is true.")
	add_condition(life, "Is here if", &"condition", "Always", "They are on the map only while this is true.")
	gesture_number = make_number(1.0, 120.0, 0.5, "s", func(value: float): change("Change the gestures", &"gesture_pause", value))
	add_field(life, "Gesture every", gesture_number, "Of the ones chosen below, more or less.")
	gesture_box = HFlowContainer.new()
	gesture_box.tooltip_text = "Animations that they play now and then. Click to try them."
	life.add_child(gesture_box)
	var words := add_column("What they say when the player passes by")
	remarks_edit = TextEdit.new()
	remarks_edit.placeholder_text = "One remark on each line"
	remarks_edit.custom_minimum_size.y = 90 * EditorInterface.get_editor_scale()
	remarks_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_EXPAND_FILL
	remarks_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	remarks_edit.text_changed.connect(func(): change("Change the remarks", &"remarks", get_remarks()))
	words.add_child(remarks_edit)
	remark_number = make_number(0.5, 20.0, 0.1, "m", func(value: float): change("Change the remarks", &"remark_distance", value))
	add_field(words, "From", remark_number, "How near the player has to be.")

func add_menu(parent: Control, text: String, tooltip: String, filler: Callable, chooser: Callable) -> MenuButton:
	var button := MenuButton.new()
	button.text = text
	button.flat = false
	button.tooltip_text = tooltip
	button.about_to_popup.connect(filler)
	button.get_popup().id_pressed.connect(chooser)
	parent.add_child(button)
	return button

func add_condition(parent: Control, title: String, property: StringName, nothing: String, tooltip: String) -> void:
	var row := HBoxContainer.new()
	var button := add_menu(row, nothing, tooltip, fill_conditions.bind(property, nothing), choose_condition.bind(property))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.set_meta(&"nothing", nothing)
	condition_buttons[property] = button
	condition_edits[property] = make_button(row, "", "Edit", edit_condition.bind(property), "Fill it in, in the inspector.")
	add_field(parent, title, row, tooltip)

# --- Showing ---
func fill() -> void:
	if not name_edit.has_focus():
		name_edit.text = person.name
	show_model()
	movement_options.select(person.get("movement"))
	speed_number.value = person.get("walk_speed")
	distance_number.value = person.get("distance")
	pause_min_number.value = person.get("pause_min")
	pause_max_number.value = person.get("pause_max")
	gesture_number.value = person.get("gesture_pause")
	notice_number.value = person.get("notice_distance")
	remark_number.value = person.get("remark_distance")
	var remarks: PackedStringArray = person.get("remarks")
	if get_remarks() != remarks:
		remarks_edit.text = "\n".join(remarks)
	var movements: Array = [person.get("movement")]
	for routine: Resource in person.get("routines"):
		if routine:
			movements.append(routine.get("movement"))
	distance_row.visible = movements.has(JRPGPeople.WANDER)
	route_box.visible = movements.has(JRPGPeople.ROUTE)
	var is_drawing: bool = drawer.is_drawing and drawer.routine < 0
	draw_button.set_pressed_no_signal(is_drawing)
	var count: int = person.get("route").size()
	route_label.text = drawer.HINT if is_drawing else "The route has %d places." % count if count > 1 else "The route needs two places or more."
	for property in condition_buttons:
		var condition: Resource = person.get(property)
		condition_buttons[property].text = JRPGLibrary.describe(condition) if condition else condition_buttons[property].get_meta(&"nothing")
		condition_edits[property].disabled = condition == null

func show_model() -> void:
	var visual := JRPGPeople.get_visual(person)
	var path := visual.scene_file_path if visual else ""
	if path != model_path or model == null and path:
		model_path = path
		if model:
			model.free()
			model = null
		if path:
			model = (load(path) as PackedScene).instantiate() as Node3D
			viewport.add_child(model)
			play(&"idle")
		for button in gesture_box.get_children():
			button.free()
		for gesture in JRPGPeople.get_gestures(model):
			var button := Button.new()
			button.text = gesture
			button.toggle_mode = true
			button.pressed.connect(_on_gesture_pressed.bind(gesture, button))
			gesture_box.add_child(button)
	for button: Button in gesture_box.get_children():
		button.set_pressed_no_signal(StringName(button.text) in person.get("gestures"))

func play(animation: StringName) -> void:
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer if model else null
	if player == null or not player.has_animation(animation):
		return
	player.stop()
	player.play(animation)
	if animation != &"idle" and player.has_animation(&"idle"):
		player.queue(&"idle")

## Empty lines are not remarks.
func get_remarks() -> PackedStringArray:
	return PackedStringArray(Array(remarks_edit.text.split("\n")).filter(func(line: String): return line.strip_edges() != ""))

# --- Changes ---
func rename() -> void:
	if is_filling or person == null or not is_instance_valid(person):
		return
	var title := name_edit.text.strip_edges().validate_node_name()
	if title == "" or title == String(person.name):
		name_edit.text = person.name
		return
	if person.get_parent().has_node(NodePath(title)):
		title = JRPGPeople.get_free_name(JRPGPeople.get_map(person), title)
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action("Rename a person", UndoRedo.MERGE_DISABLE, person)
	undo_redo.add_do_property(person, "name", title)
	undo_redo.add_undo_property(person, "name", person.name)
	undo_redo.commit_action()
	name_edit.text = person.name

func fill_looks() -> void:
	var popup := look_button.get_popup()
	popup.clear()
	looks = JRPGLibrary.find_scenes(&"CharacterVisual3D")
	for i in looks.size():
		popup.add_radio_check_item(looks[i].get_file().get_basename().capitalize(), i)
		popup.set_item_checked(i, looks[i] == model_path)

func choose_look(id: int) -> void:
	if person == null or looks[id] == model_path:
		return
	var root := JRPGPeople.get_map(person)
	var old := JRPGPeople.get_visual(person)
	var visual := (load(looks[id]) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	visual.name = old.name if old else &"Visual"
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action("Change the look", UndoRedo.MERGE_DISABLE, person)
	if old:
		visual.transform = old.transform
		undo_redo.add_do_method(person, "remove_child", old)
	undo_redo.add_do_method(person, "add_child", visual, true)
	undo_redo.add_do_property(visual, "owner", root)
	undo_redo.add_do_reference(visual)
	undo_redo.add_undo_method(person, "remove_child", visual)
	if old:
		undo_redo.add_undo_method(person, "add_child", old, true)
		undo_redo.add_undo_property(old, "owner", old.owner)
		undo_redo.add_undo_reference(old)
	undo_redo.commit_action()

func fill_jobs() -> void:
	var popup := job_button.get_popup()
	popup.clear(true)
	shops = JRPGLibrary.find_resources(&"Shop")
	quests = JRPGLibrary.find_resources(&"Quest")
	add_job_menu(popup, "Shopkeeper", shops, 1000)
	popup.add_item("Innkeeper", 0)
	add_job_menu(popup, "Gives a quest", quests, 2000)

func add_job_menu(popup: PopupMenu, title: String, paths: PackedStringArray, first_id: int) -> void:
	var menu := PopupMenu.new()
	menu.id_pressed.connect(choose_job)
	for i in paths.size():
		menu.add_item(JRPGLibrary.get_title(load(paths[i])), first_id + i)
	if paths.is_empty():
		menu.add_item("Make one in the Database first", -1)
		menu.set_item_disabled(0, true)
	popup.add_submenu_node_item(title, menu)

func choose_job(id: int) -> void:
	if id >= 2000:
		var quest := load(quests[id - 2000]) as Resource
		if person.get("news") == null:
			change("Show the quest", &"news", JRPGPeople.make_quest_condition(quest, "UNKNOWN"))
		job_given.emit(JRPGPeople.make_quest_giver(quest))
	elif id >= 1000:
		job_given.emit(JRPGPeople.make_shopkeeper(load(shops[id - 1000])))
	elif id == 0:
		job_given.emit(JRPGPeople.make_innkeeper())

func fill_conditions(property: StringName, nothing: String) -> void:
	var popup := condition_buttons[property].get_popup()
	popup.clear()
	popup.add_item(nothing, 0)
	condition_types = JRPGLibrary.get_concrete_classes(&"Condition")
	for i in condition_types.size():
		popup.add_item(JRPGLibrary.humanize(String(condition_types[i]).trim_prefix("Condition")), i + 1)

func choose_condition(id: int, property: StringName) -> void:
	change("Change a condition", property, JRPGLibrary.create(condition_types[id - 1]) if id > 0 else null)
	if id > 0:
		edit_condition(property)

func edit_condition(property: StringName) -> void:
	EditorInterface.edit_resource(person.get(property))

# --- Signals ---
func _on_gesture_pressed(gesture: StringName, button: Button) -> void:
	var gestures: Array = person.get("gestures").duplicate()
	if button.button_pressed:
		gestures.append(gesture)
		play(gesture)
	else:
		gestures.erase(gesture)
	change("Change the gestures", &"gestures", Array(gestures, TYPE_STRING_NAME, &"", null))

func _on_draw_pressed() -> void:
	if drawer.is_drawing:
		drawer.stop()
	else:
		drawer.start(person)

func _on_clear_pressed() -> void:
	change("Clear the route", &"route", Array([], TYPE_OBJECT, &"Marker3D", null))
