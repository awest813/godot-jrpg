@tool
extends EditorPlugin

const Tools := preload("res://addons/godot_jrpg/editor/ui/tools.gd")
const Database := preload("res://addons/godot_jrpg/editor/database/database.gd")
const EventPanel := preload("res://addons/godot_jrpg/editor/events/event_panel.gd")
const FormPlugin := preload("res://addons/godot_jrpg/editor/forms/form_plugin.gd")
const PiecePanel := preload("res://addons/godot_jrpg/editor/pieces/piece_panel.gd")
const GroundPanel := preload("res://addons/godot_jrpg/editor/ground/ground_panel.gd")
const EventPlacer := preload("res://addons/godot_jrpg/editor/events/event_placer.gd")

var database: Database
var forms: FormPlugin
var event_panel: EventPanel
var event_dock: EditorDock
var event_placer: EventPlacer
var piece_panel: PiecePanel
var piece_dock: EditorDock
var piece_button: Button
var ground_panel: GroundPanel
var ground_dock: EditorDock
var ground_button: Button
## The one that was open before going to the Database.
var hidden_dock: EditorDock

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
	event_dock = make_dock("Event", event_panel)
	piece_panel = PiecePanel.new()
	piece_dock = make_dock("Pieces", piece_panel)
	ground_panel = GroundPanel.new()
	ground_dock = make_dock("Ground", ground_panel)
	# Only one of them has the mouse.
	event_placer.chosen.connect(piece_panel.painter.stop)
	event_placer.chosen.connect(ground_panel.painter.stop)
	piece_panel.painter.changed.connect(_on_piece_chosen)
	ground_panel.painter.changed.connect(_on_brush_chosen)
	event_panel.attention_requested.connect(event_dock.make_visible)
	Tools.command_writer = write_commands

	add_control_to_container(CONTAINER_SPATIAL_EDITOR_MENU, event_placer)
	piece_button = make_tool_button("Build", "piece", piece_dock, "Houses, walls, trees, paths and floors to build the map with.")
	ground_button = make_tool_button("Ground", "ground", ground_dock, "Hills, valleys and painted paths.")
	set_input_event_forwarding_always_enabled()
	scene_changed.connect(_on_scene_changed)
	_on_scene_changed(EditorInterface.get_edited_scene_root())

## The commands of a scene that isn't on a map, like the ones of a bond.
func write_commands(list: Resource) -> void:
	event_panel.event_editor.set_target(list)
	event_dock.make_visible()

## In the bar above the 3D view.
func make_tool_button(text: String, icon: String, dock: EditorDock, tooltip: String) -> Button:
	var button := Button.new()
	button.text = text
	button.icon = JRPGCatalog.load_icon(icon)
	button.flat = true
	button.tooltip_text = tooltip
	button.pressed.connect(dock.make_visible)
	add_control_to_container(CONTAINER_SPATIAL_EDITOR_MENU, button)
	return button

func make_dock(title: String, panel: Control) -> EditorDock:
	var dock := EditorDock.new()
	dock.title = title
	dock.default_slot = EditorDock.DOCK_SLOT_BOTTOM
	dock.available_layouts = EditorDock.DOCK_LAYOUT_HORIZONTAL | EditorDock.DOCK_LAYOUT_FLOATING
	dock.add_child(panel)
	add_dock(dock)
	return dock

func _exit_tree() -> void:
	piece_panel.painter.stop()
	ground_panel.painter.stop()
	remove_inspector_plugin(forms)
	database.queue_free()
	for dock in [event_dock, piece_dock, ground_dock]:
		remove_dock(dock)
		dock.queue_free()
	for button in [piece_button, ground_button]:
		remove_control_from_container(CONTAINER_SPATIAL_EDITOR_MENU, button)
		button.queue_free()
	remove_control_from_container(CONTAINER_SPATIAL_EDITOR_MENU, event_placer)
	event_placer.queue_free()

func _has_main_screen() -> bool:
	return true

func _make_visible(is_visible: bool) -> void:
	if database == null:
		return
	database.visible = is_visible
	# The docks are about the map, and the Database needs their room.
	if is_visible:
		for dock: EditorDock in [event_dock, piece_dock, ground_dock]:
			if dock and dock.get_child(0).is_visible_in_tree():
				hidden_dock = dock
				hide_bottom_panel()
	elif hidden_dock:
		hidden_dock.make_visible()
		hidden_dock = null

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
	var is_used := event_placer.handle_input(camera, event) or event_panel.handle_input(camera, event) \
			or piece_panel.painter.handle_input(camera, event) or ground_panel.painter.handle_input(camera, event)
	return AFTER_GUI_INPUT_STOP if is_used else AFTER_GUI_INPUT_PASS

func _on_piece_chosen() -> void:
	if piece_panel.painter.is_busy():
		event_placer.cancel()
		ground_panel.painter.stop()

func _on_brush_chosen() -> void:
	if ground_panel.painter.is_busy():
		event_placer.cancel()
		piece_panel.painter.stop()

func _on_scene_changed(root: Node) -> void:
	event_placer.cancel()
	piece_panel.painter.stop()
	ground_panel.painter.stop()
	ground_panel.refresh()
	event_panel.drawer.stop()
	event_panel.event_editor.scene_view.stop_drawing()
	event_placer.visible = JRPGLibrary.is_a(root, &"Map3D")
	piece_button.visible = event_placer.visible
	ground_button.visible = event_placer.visible
