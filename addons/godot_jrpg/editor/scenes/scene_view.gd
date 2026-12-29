## The commands of an event as a scene: a preview, a timeline, and tools to make shots and walks on the map.
## [code]event_editor.gd[/code] shows it instead of the tree, and does the changes of the list.
@tool
extends VBoxContainer

signal picked(command: Resource)
## The commands inside this one.
signal opened(command: Resource)
signal closed
signal insert_wanted(commands: Array, markers: Array)
signal order_changed(command: Resource, index: int)

const Preview := preload("res://addons/godot_jrpg/editor/scenes/scene_preview.gd")
const Timeline := preload("res://addons/godot_jrpg/editor/scenes/scene_timeline.gd")
const MapView := preload("res://addons/godot_jrpg/editor/people/map_view.gd")
const DRAW_HINT := "Click on the ground for each corner. Enter or right click ends."
const SHOT_COLOR := Color(0.45, 0.75, 1.0)
const SHOT_TIME := 1.5
## How often it looks whether something moved on the map, in seconds.
const WATCH_TIME := 0.15

var placer: Object
var preview: Preview
var timeline: Timeline
var scroll: ScrollContainer
var play_button: Button
var time_label: Label
var together_box: CheckBox
var shot_button: Button
var retake_button: Button
var walk_button: MenuButton
var template_button: MenuButton
var up_button: Button
var hint: Label

var event: Node3D
var map: Node
var commands: Array = []
var selected: Resource
var can_edit: bool = false
var plan: JRPGScenePlan
## Kept while the event is the same.
var models: Dictionary[String, Node3D] = {}
var is_playing: bool = false
var watch: float = 0.0
var places: Array = []
## The walk that the clicks on the map draw, or null.
var drawn_walk: Resource
var is_drawing: bool = false

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bar := HFlowContainer.new()
	add_child(bar)
	add_button(bar, "", "From the start", "PlayStart", func(): move_to(0.0))
	play_button = add_button(bar, "", "Play or stop", "MainPlay", toggle_play)
	time_label = Label.new()
	time_label.custom_minimum_size.x = 84 * EditorInterface.get_editor_scale()
	bar.add_child(time_label)
	shot_button = add_button(bar, "New shot", "The camera goes to what the 3D view shows now. It adds a marker to the map.", "Camera3D", _on_shot_pressed)
	retake_button = add_button(bar, "Retake", "Moves the chosen shot to what the 3D view shows now.", "Reload", _on_retake_pressed)
	walk_button = add_menu(bar, "Walk", "Choose who walks, and click on the map for each corner.", fill_walks, _on_walk_chosen)
	template_button = add_menu(bar, "Ready-made", "Some commands that go together, to change them later.", fill_templates, _on_template_chosen)
	together_box = CheckBox.new()
	together_box.text = "With the next"
	together_box.tooltip_text = "The next command starts at the same time, instead of waiting for this one."
	together_box.toggled.connect(_on_together_toggled)
	bar.add_child(together_box)
	up_button = add_button(bar, "Back", "Leaves this branch.", "MoveUp", closed.emit)
	hint = Label.new()
	hint.add_theme_color_override("font_color", get_theme_color("warning_color", "Editor"))
	bar.add_child(hint)
	var row := HSplitContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(row)
	preview = Preview.new()
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.size_flags_stretch_ratio = 0.7
	row.add_child(preview)
	scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(scroll)
	timeline = Timeline.new()
	timeline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timeline.size_flags_vertical = Control.SIZE_EXPAND_FILL
	timeline.picked.connect(_on_picked)
	timeline.opened.connect(opened.emit)
	timeline.time_moved.connect(move_to)
	timeline.length_changed.connect(_on_length_changed)
	timeline.order_changed.connect(order_changed.emit)
	scroll.add_child(timeline)
	visibility_changed.connect(_on_visibility_changed)

func _exit_tree() -> void:
	forget()

func add_button(parent: Control, text: String, tooltip: String, icon: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tooltip
	button.icon = get_theme_icon(icon, "EditorIcons")
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func add_menu(parent: Control, text: String, tooltip: String, filler: Callable, chooser: Callable) -> MenuButton:
	var button := MenuButton.new()
	button.text = text
	button.flat = false
	button.tooltip_text = tooltip
	button.about_to_popup.connect(filler)
	button.get_popup().id_pressed.connect(chooser)
	parent.add_child(button)
	return button

# --- Showing ---
## [param is_branch] is for the commands inside another one.
func edit(_event: Node3D, _commands: Array, _selected: Resource, _can_edit: bool, is_branch: bool) -> void:
	if _event != event:
		forget()
		event = _event
		map = JRPGPeople.get_map(event) if event else null
		timeline.set_time(0.0)
	commands = _commands
	selected = _selected
	can_edit = _can_edit
	up_button.visible = is_branch
	if is_drawing and not commands.has(drawn_walk):
		stop_drawing()
	refresh()

## Forgets the event, and leaves the map as it was.
func forget() -> void:
	is_playing = false
	stop_drawing()
	if preview:
		preview.clear()
	for model: Variant in models.values():
		if is_instance_valid(model):
			model.queue_free()
	models = {}
	plan = null
	event = null
	map = null

func refresh() -> void:
	if not is_visible_in_tree() or not is_instance_valid(event) or not event.is_inside_tree():
		return
	var world := event.get_world_3d()
	plan = JRPGScenePlan.new(event, map, commands, models, world.direct_space_state)
	places = get_places()
	preview.show_plan(plan, world)
	timeline.selected = selected
	timeline.show_plan(plan)
	move_to(minf(timeline.time, plan.length))
	shot_button.disabled = not can_edit
	retake_button.disabled = not can_edit or get_shot() == null
	walk_button.disabled = not can_edit
	template_button.disabled = not can_edit
	together_box.disabled = not can_edit or selected == null
	together_box.set_pressed_no_signal(selected != null and not selected.get("is_wait"))

func move_to(time: float) -> void:
	timeline.set_time(time)
	preview.show_time(time)
	time_label.text = "%.1f / %.1f s" % [time, plan.length if plan else 0.0]

func toggle_play() -> void:
	is_playing = not is_playing and plan != null and plan.length > 0.0
	if is_playing and timeline.time >= plan.length - 0.05:
		move_to(0.0)
	play_button.icon = get_theme_icon("Pause" if is_playing else "MainPlay", "EditorIcons")

func _process(delta: float) -> void:
	if plan == null or not is_visible_in_tree():
		return
	if not is_instance_valid(event) or not event.is_inside_tree():
		forget()
		return
	if is_playing:
		move_to(minf(timeline.time + delta, plan.length))
		# Goes on with the next part when the line leaves.
		var x := timeline.get_x(timeline.time)
		if x > scroll.scroll_horizontal + scroll.size.x or x < scroll.scroll_horizontal:
			scroll.scroll_horizontal = int(x - timeline.get_names_width())
		if timeline.time >= plan.length:
			toggle_play()
	watch += delta
	if watch >= WATCH_TIME:
		watch = 0.0
		# Someone or a marker is being moved with the mouse.
		if get_places() != places:
			refresh()

func get_places() -> Array:
	var result: Array = []
	for actor: JRPGScenePlan.Role in plan.actors.values() if plan else []:
		if is_instance_valid(actor.node):
			result.append(actor.node.global_transform)
	return result

## What [code]map_view.gd[/code] draws on the map: the walks and the shots.
func add_to_map(paths: Array[Dictionary], texts: Array[Dictionary]) -> void:
	if plan == null:
		return
	for actor: JRPGScenePlan.Role in plan.actors.values():
		for step in actor.steps:
			if step.kind == &"walk":
				paths.append({points = step.path, color = MapView.WAY_COLOR})
				texts.append({text = actor.name.capitalize(), point = step.path[-1] + Vector3.UP * 0.3, color = MapView.WAY_COLOR})
	var number: int = 0
	var last: Variant = null
	for block in plan.blocks:
		if JRPGLibrary.get_class_of(block.command) != &"CommandMoveCamera":
			continue
		number += 1
		var view: Transform3D = plan.get_camera(block.start + block.length).view
		var color := Color.WHITE if block.command == selected else SHOT_COLOR
		texts.append({text = "Shot %d" % number, point = view.origin, color = color})
		paths.append({points = [view.origin, view.origin - view.basis.z * 0.9], color = color})
		if last != null and block.length > 0.0:
			paths.append({points = [last, view.origin], color = Color(SHOT_COLOR, 0.4)})
		last = view.origin

# --- Shots ---
## The view of the 3D editor.
func get_editor_view() -> Transform3D:
	return EditorInterface.get_editor_viewport_3d(0).get_camera_3d().global_transform

## The chosen command, if it moves the camera.
func get_shot() -> Resource:
	return selected if JRPGLibrary.is_a(selected, &"CommandMoveCamera") else null

func _on_shot_pressed() -> void:
	var marker := JRPGScenes.make_shot_marker(map, String(event.name) + "Shot", get_editor_view())
	# The first one is a cut. The camera travels to the others.
	var has_shots := commands.any(func(command: Resource): return JRPGLibrary.is_a(command, &"CommandMoveCamera"))
	insert_wanted.emit([JRPGScenes.make_shot(marker.name, SHOT_TIME if has_shots else 0.0)], [marker])

func _on_retake_pressed() -> void:
	var shot := get_shot()
	var marker := JRPGPeople.find_marker(map, shot.get("target")) as Marker3D
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action("Retake a shot", UndoRedo.MERGE_DISABLE, event)
	if marker:
		undo_redo.add_do_property(marker, "global_transform", get_editor_view().orthonormalized())
		undo_redo.add_undo_property(marker, "global_transform", marker.global_transform)
	else:
		marker = JRPGScenes.make_shot_marker(map, String(event.name) + "Shot", get_editor_view())
		add_marker(undo_redo, marker, JRPGScenes.SHOTS)
		undo_redo.add_do_property(shot, "target", String(marker.name))
		undo_redo.add_undo_property(shot, "target", shot.get("target"))
	undo_redo.commit_action()
	refresh()

func add_marker(undo_redo: EditorUndoRedoManager, marker: Marker3D, folder: String) -> void:
	var parent := map.get_node_or_null(folder)
	if parent == null:
		parent = Node3D.new()
		parent.name = folder
		placer.add_undoable(undo_redo, map, parent, map)
	placer.add_undoable(undo_redo, parent, marker, map)

# --- Walks ---
func fill_walks() -> void:
	var popup := walk_button.get_popup()
	popup.clear()
	if JRPGLibrary.is_a(selected, &"CommandMoveCharacter"):
		popup.add_item("Go on with the chosen walk", 1000)
	for title in JRPGScenes.find_people(map, event):
		popup.add_item("%s (%s)" % [event.name, title] if title == JRPGScenePlan.THIS else title.capitalize() if title == JRPGScenePlan.PLAYER else title)

func _on_walk_chosen(id: int) -> void:
	if id != 1000:
		insert_wanted.emit([JRPGScenes.make_walk(JRPGScenes.find_people(map, event)[id], [])], [])
	start_drawing(selected)

func start_drawing(walk: Resource) -> void:
	placer.cancel()
	drawn_walk = walk
	is_drawing = true
	hint.text = DRAW_HINT
	EditorInterface.set_main_screen_editor("3D")

func stop_drawing() -> void:
	is_drawing = false
	drawn_walk = null
	if hint:
		hint.text = ""

## Returns whether the click on the 3D view was used.
func handle_input(camera: Camera3D, input: InputEvent) -> bool:
	if not is_drawing:
		return false
	if input is InputEventKey and input.pressed and input.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER] \
			or input is InputEventMouseButton and input.pressed and input.button_index == MOUSE_BUTTON_RIGHT:
		stop_drawing()
		return true
	if input is InputEventMouseButton and input.button_index == MOUSE_BUTTON_LEFT:
		var point: Variant = placer.find_ground(camera, input.position) if input.pressed else null
		if point != null:
			add_corner(point)
		return true
	return false

func add_corner(point: Vector3) -> void:
	var points: Array = drawn_walk.get("points").duplicate()
	var marker := JRPGPeople.find_near_marker(map, point)
	if marker and points and points[-1] == String(marker.name):
		return
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action("Draw a walk", UndoRedo.MERGE_DISABLE, event)
	if marker == null:
		marker = JRPGScenes.make_shot_marker(map, String(event.name) + "Walk", Transform3D(Basis.IDENTITY, point))
		add_marker(undo_redo, marker, JRPGPeople.PLACES)
	points.append(String(marker.name))
	undo_redo.add_do_property(drawn_walk, "points", Array(points, TYPE_STRING, &"", null))
	undo_redo.add_undo_property(drawn_walk, "points", drawn_walk.get("points"))
	undo_redo.commit_action()
	refresh()

# --- Commands ---
func fill_templates() -> void:
	var popup := template_button.get_popup()
	popup.clear()
	for i in JRPGScenes.TEMPLATES.size():
		popup.add_item(JRPGScenes.TEMPLATES[i].title, i)
		popup.set_item_tooltip(i, JRPGScenes.TEMPLATES[i].tooltip)

func _on_template_chosen(id: int) -> void:
	var made := JRPGScenes.make_template(JRPGScenes.TEMPLATES[id].id, map, event, get_editor_view())
	insert_wanted.emit(made.commands, made.markers)

func change(title: String, command: Resource, property: StringName, value: Variant) -> void:
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action(title, UndoRedo.MERGE_DISABLE, event)
	undo_redo.add_do_property(command, property, value)
	undo_redo.add_undo_property(command, property, command.get(property))
	undo_redo.commit_action()

func _on_together_toggled(value: bool) -> void:
	change("Change what waits", selected, &"is_wait", not value)

func _on_length_changed(command: Resource, seconds: float) -> void:
	if can_edit:
		change("Change the time", command, JRPGScenePlan.TIMES[JRPGLibrary.get_class_of(command)], seconds)

func _on_picked(command: Resource) -> void:
	picked.emit(command)
	var block := plan.find_block(command)
	if block and not is_playing:
		# The end of a shot is what was chosen for it.
		move_to(block.start + (block.length if get_shot() else 0.0))

func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		refresh()
	else:
		is_playing = false
		play_button.icon = get_theme_icon("MainPlay", "EditorIcons")
		stop_drawing()
		preview.clear()
		plan = null
