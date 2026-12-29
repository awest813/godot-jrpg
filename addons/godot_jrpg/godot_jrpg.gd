@tool
extends EditorPlugin

const Database := preload("res://addons/godot_jrpg/editor/database/database.gd")
const EventPanel := preload("res://addons/godot_jrpg/editor/events/event_panel.gd")
const FormPlugin := preload("res://addons/godot_jrpg/editor/forms/form_plugin.gd")
const EventPlacer := preload("res://addons/godot_jrpg/editor/events/event_placer.gd")

var database: Database
var forms: FormPlugin
var event_panel: EventPanel
var event_dock: EditorDock
var event_placer: EventPlacer
## The dock was open before going to the Database.
var hides_dock: bool = false

func _enter_tree() -> void:
	JRPGProjectSetup.register_settings()
	forms = FormPlugin.new()
	add_inspector_plugin(forms)
	database = Database.new()
	database.name = "Database"
	EditorInterface.get_editor_main_screen().add_child(database)
	_make_visible(false)

	event_placer = EventPlacer.new()
	event_panel = EventPanel.new()
	event_panel.setup(event_placer)
	event_dock = EditorDock.new()
	event_dock.title = "Event"
	event_dock.default_slot = EditorDock.DOCK_SLOT_BOTTOM
	event_dock.available_layouts = EditorDock.DOCK_LAYOUT_HORIZONTAL | EditorDock.DOCK_LAYOUT_FLOATING
	event_dock.add_child(event_panel)
	add_dock(event_dock)
	event_panel.attention_requested.connect(event_dock.make_visible)

	add_control_to_container(CONTAINER_SPATIAL_EDITOR_MENU, event_placer)
	set_input_event_forwarding_always_enabled()
	scene_changed.connect(_on_scene_changed)
	_on_scene_changed(EditorInterface.get_edited_scene_root())

func _exit_tree() -> void:
	remove_inspector_plugin(forms)
	database.queue_free()
	remove_dock(event_dock)
	event_dock.queue_free()
	remove_control_from_container(CONTAINER_SPATIAL_EDITOR_MENU, event_placer)
	event_placer.queue_free()

func _has_main_screen() -> bool:
	return true

func _make_visible(is_visible: bool) -> void:
	if database == null:
		return
	database.visible = is_visible
	# The dock is about the map, and the Database needs its room.
	if is_visible and event_panel and event_panel.is_visible_in_tree():
		hides_dock = true
		hide_bottom_panel()
	elif not is_visible and hides_dock:
		hides_dock = false
		event_dock.make_visible()

func _get_plugin_name() -> String:
	return "Database"

func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon("ResourcePreloader", "EditorIcons")

## Ctrl+S also saves the database.
func _save_external_data() -> void:
	if database:
		database.save_all()

func _get_unsaved_status(for_scene: String) -> String:
	if for_scene == "" and database and database.get_edited():
		return "Save the changes in the Database before closing?"
	return ""

func _forward_3d_gui_input(camera: Camera3D, event: InputEvent) -> int:
	return AFTER_GUI_INPUT_STOP if event_placer.handle_input(camera, event) or event_panel.handle_input(camera, event) else AFTER_GUI_INPUT_PASS

func _on_scene_changed(root: Node) -> void:
	event_placer.cancel()
	event_panel.drawer.stop()
	event_panel.event_editor.scene_view.stop_drawing()
	event_placer.visible = JRPGLibrary.is_a(root, &"Map3D")
