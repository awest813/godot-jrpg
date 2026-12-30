## Something with a file of its own, chosen from all the ones of the game: the class of a character, a stage, a model.
@tool
extends "res://addons/godot_jrpg/editor/forms/game_property.gd"

var type: StringName
var is_scene: bool
var choose_button: Button
var open_button: Button
var clear_button: Button
## Writes the commands of a scene right here, without a file for them.
var write_button: Button

func _init(_type: StringName = &"", _is_scene: bool = false, _holder_type: StringName = &"") -> void:
	type = _type
	is_scene = _is_scene
	holder_type = _holder_type

func _ready() -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 0)
	add_child(bar)
	choose_button = make_wide_button(bar, _on_choose_pressed)
	choose_button.set_drag_forwarding(Callable(), can_drop_file, drop_file)
	add_focusable(choose_button)
	write_button = Tools.make_icon_button(bar, "Edit", _on_write_pressed, "Write what happens")
	open_button = Tools.make_icon_button(bar, "ExternalLink", _on_open_pressed, "Open it")
	clear_button = Tools.make_icon_button(bar, "Clear", func(): set_value("Leave it empty", null), "Leave it empty")

func _update_property() -> void:
	var value := get_value() as Resource
	var is_own_scene := type == &"CommandList" and value != null and JRPGLibrary.is_local(value)
	choose_button.text = "(nothing)" if value == null else JRPGCatalog.count(value.get("commands"), "command") if is_own_scene \
			else value.resource_path.get_file().get_basename().capitalize() if is_scene else JRPGCatalog.get_title(value)
	choose_button.tooltip_text = value.resource_path if value else "Click to choose one."
	choose_button.icon = JRPGCatalog.get_icon(value) if value and not is_scene else null
	choose_button.modulate.a = 1.0 if value else 0.6
	write_button.visible = type == &"CommandList"
	open_button.visible = value != null and not is_own_scene
	clear_button.visible = value != null

func _on_choose_pressed() -> void:
	Tools.Picker.open(choose_button, Tools.get_scene_entries(type) if is_scene else Tools.get_file_entries(type), choose)

func choose(path: String) -> void:
	set_value("Choose %s" % path.get_file(), load(path))

func _on_open_pressed() -> void:
	var value := get_value() as Resource
	if is_scene:
		EditorInterface.open_scene_from_path(value.resource_path)
		EditorInterface.set_main_screen_editor("3D")
	elif JRPGLibrary.is_local(value):
		EditorInterface.edit_resource(value)
	else:
		Tools.open_in_database(value.resource_path)

func _on_write_pressed() -> void:
	if get_value() == null:
		var list := JRPGLibrary.create(&"CommandList")
		# Its changes belong to the file of what has it, and not to the open scene.
		var file := (get_edited_object() as Resource).resource_path.get_slice("::", 0)
		if file:
			list.resource_path = "%s::%s" % [file, Resource.generate_scene_unique_id()]
		set_value("Write a scene", list)
	Tools.write_commands(get_value())

func can_drop_file(_at: Vector2, data: Variant) -> bool:
	if not data is Dictionary or data.get("type") != "files" or data.files.size() != 1:
		return false
	var path: String = data.files[0]
	return JRPGLibrary.is_subclass(JRPGLibrary.get_class_of_scene(path), type) if is_scene and path.get_extension() == "tscn" \
			else not is_scene and path.get_extension() == "tres" and JRPGLibrary.is_subclass(JRPGLibrary.get_class_of_file(path), type)

func drop_file(_at: Vector2, data: Variant) -> void:
	choose(data.files[0])
