## Small things that every screen of the editor needs.
@tool
extends RefCounted

const Picker := preload("res://addons/godot_jrpg/editor/ui/picker.gd")

static func make_button(parent: Control, text: String, icon: String, action: Callable, tooltip: String = "") -> Button:
	var button := Button.new()
	button.text = text
	button.icon = EditorInterface.get_editor_theme().get_icon(icon, "EditorIcons") if icon else null
	button.tooltip_text = tooltip
	button.pressed.connect(action)
	parent.add_child(button)
	return button

static func make_icon_button(parent: Control, icon: String, action: Callable, tooltip: String) -> Button:
	var button := make_button(parent, "", icon, action, tooltip)
	button.flat = true
	return button

## The title of a part of a form.
static func make_title(parent: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", EditorInterface.get_editor_theme().get_font("bold", "EditorFonts"))
	label.add_theme_color_override("font_color", EditorInterface.get_editor_theme().get_color("accent_color", "Editor"))
	if parent:
		parent.add_child(label)
	return label

## An explanation, less visible than the rest.
static func make_note(parent: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate.a = 0.65
	if parent:
		parent.add_child(label)
	return label

## What writes a list of commands that isn't on a map. The plugin sets it.
static var command_writer: Callable

## Opens the commands of a scene of the Database in the dock "Event".
static func write_commands(list: Resource) -> void:
	if command_writer.is_valid():
		command_writer.call(list)

## Shows a file in the Database, from anywhere in the editor.
static func open_in_database(path: String) -> void:
	var database := EditorInterface.get_editor_main_screen().get_node_or_null("Database")
	if database:
		EditorInterface.set_main_screen_editor("Database")
		database.open_path(path)

## The files of a class, to choose one with [Picker].
static func get_file_entries(type: StringName) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for path in JRPGLibrary.find_resources(type):
		var resource := load(path) as Resource
		if resource:
			entries.append({title = JRPGCatalog.get_title(resource), note = JRPGCatalog.get_note(resource),
					icon = JRPGCatalog.get_icon(resource), value = path, tooltip = path})
	sort(entries)
	return entries

## The scenes whose root is of the class. The ones that others inherit are not there.
static func get_scene_entries(type: StringName) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for path in JRPGLibrary.find_scenes(type):
		if not path.ends_with("/map_3d.tscn"):
			entries.append({title = path.get_file().get_basename().capitalize(), value = path, tooltip = path,
					icon = JRPGCatalog.load_icon("map") if type == &"Map3D" else JRPGCatalog.load_icon("player")})
	sort(entries)
	return entries

## The classes that can be made, with what each one does.
static func get_class_entries(base: StringName) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for type in JRPGLibrary.get_concrete_classes(base):
		var script := JRPGLibrary.get_script_of(type)
		var title := JRPGForms.get_class_title(type, base)
		entries.append({title = title, value = type, tooltip = JRPGCatalog.get_about(script), group = JRPGForms.get_class_group(type)})
	entries.sort_custom(func(a: Dictionary, b: Dictionary): return a.group + "/" + a.title < b.group + "/" + b.title)
	return entries

## A list to choose one of the entries in a small window. The metadata of each one is its value.
static func make_choice(entries: Array[Dictionary], chosen: String = "") -> OptionButton:
	var choice := OptionButton.new()
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for entry in entries:
		choice.add_item(entry.title)
		choice.set_item_metadata(-1, entry.value)
		if entry.value == chosen:
			choice.select(choice.item_count - 1)
	return choice

## The files of the game first.
static func sort(entries: Array[Dictionary]) -> void:
	entries.sort_custom(func(a: Dictionary, b: Dictionary): return JRPGLibrary.is_before(a.value, a.title, b.value, b.title))
