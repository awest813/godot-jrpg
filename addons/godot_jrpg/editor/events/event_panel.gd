## The dock "Event". A person has three tabs: the commands, who they are, and their day. The other events only have
## the commands.
@tool
extends TabContainer

## Asks for the dock to be shown.
signal attention_requested

const EventEditor := preload("res://addons/godot_jrpg/editor/events/event_editor.gd")
const PersonEditor := preload("res://addons/godot_jrpg/editor/people/person_editor.gd")
const DayEditor := preload("res://addons/godot_jrpg/editor/people/day_editor.gd")
const WayDrawer := preload("res://addons/godot_jrpg/editor/people/way_drawer.gd")
const MapView := preload("res://addons/godot_jrpg/editor/people/map_view.gd")
## How often the drawing on the map follows what is moved with the mouse, in seconds.
const VIEW_TIME := 0.1

var event_editor: EventEditor
var person_editor: PersonEditor
var day_editor: DayEditor
var drawer: WayDrawer
var view: MapView
var person: Node3D

func setup(placer: Object) -> void:
	drawer = WayDrawer.new()
	drawer.placer = placer

func _ready() -> void:
	custom_minimum_size.y = 290 * EditorInterface.get_editor_scale()
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	event_editor = EventEditor.new()
	event_editor.name = "Commands"
	event_editor.placer = drawer.placer
	add_child(event_editor)
	person_editor = PersonEditor.new()
	person_editor.name = "Person"
	person_editor.drawer = drawer
	add_child(person_editor)
	day_editor = DayEditor.new()
	day_editor.name = "Day"
	day_editor.drawer = drawer
	add_child(day_editor)
	set_tab_icon(0, JRPGCatalog.load_icon("event"))
	set_tab_icon(1, JRPGCatalog.load_icon("player"))
	set_tab_icon(2, get_theme_icon("Time", "EditorIcons"))
	for i in get_tab_count():
		set_tab_icon_max_width(i, int(16 * EditorInterface.get_editor_scale()))
	event_editor.attention_requested.connect(attention_requested.emit)
	person_editor.job_given.connect(_on_job_given)
	day_editor.hour_moved.connect(update_view)
	event_editor.target_changed.connect(_on_target_changed)
	drawer.changed.connect(refresh)
	tab_changed.connect(_on_tab_changed)
	EditorInterface.get_editor_undo_redo().history_changed.connect(refresh)
	EditorInterface.get_editor_undo_redo().version_changed.connect(refresh)
	var timer := Timer.new()
	timer.wait_time = VIEW_TIME
	timer.autostart = true
	timer.timeout.connect(update_view)
	add_child(timer, false, Node.INTERNAL_MODE_BACK)
	_on_target_changed(null)

func _exit_tree() -> void:
	remove_view()

func refresh() -> void:
	# Someone who was deleted.
	if tabs_visible and (not is_instance_valid(person) or not person.is_inside_tree()):
		event_editor.set_target(null)
		return
	person_editor.refresh()
	day_editor.refresh()
	update_view()

func _on_target_changed(target: Object) -> void:
	var is_person := target is Node3D and JRPGLibrary.is_a(target, &"NPC3D")
	tabs_visible = is_person
	if not is_person:
		current_tab = 0
	if drawer.is_drawing and drawer.person != target:
		drawer.stop()
	person = target if is_person else null
	person_editor.edit(person)
	day_editor.edit(person)
	update_view()

func _on_tab_changed(_tab: int) -> void:
	drawer.stop()
	refresh()

func _on_job_given(commands: Array) -> void:
	current_tab = 0
	event_editor.append(commands)

## Returns whether a click on the 3D view was used.
func handle_input(camera: Camera3D, event: InputEvent) -> bool:
	return drawer.handle_input(camera, event) or event_editor.scene_view.handle_input(camera, event)

# --- On the map ---
func remove_view() -> void:
	if is_instance_valid(view):
		view.queue_free()
	view = null

func update_view() -> void:
	if tabs_visible and not is_instance_valid(person):
		refresh()
		return
	var is_scene: bool = event_editor.scene_view != null and event_editor.scene_view.plan != null and event_editor.scene_view.is_visible_in_tree()
	if not is_visible_in_tree() or not is_scene and (not is_instance_valid(person) or not person.is_inside_tree()):
		remove_view()
		return
	var root := EditorInterface.get_edited_scene_root()
	if not is_instance_valid(view) or view.get_parent() != root:
		remove_view()
		view = MapView.new()
		# Without an owner it is not saved, and the scene tree doesn't show it.
		root.add_child(view, false, Node.INTERNAL_MODE_BACK)
	view.global_transform = Transform3D.IDENTITY
	var paths: Array[Dictionary] = []
	var texts: Array[Dictionary] = []
	if is_scene:
		event_editor.scene_view.add_to_map(paths, texts)
	elif get_current_tab_control() == day_editor:
		add_day(paths, texts)
	else:
		add_movement(person.get("movement"), person.global_position, paths, texts)
	view.show_all(paths, texts)

func add_movement(movement: int, place: Vector3, paths: Array[Dictionary], texts: Array[Dictionary]) -> void:
	if movement == JRPGPeople.WANDER:
		paths.append({points = MapView.make_circle(place, person.get("distance")), color = MapView.WANDER_COLOR})
	elif movement == JRPGPeople.ROUTE or drawer.is_drawing and drawer.routine < 0:
		var route := JRPGPeople.get_route(person)
		for i in route.size():
			texts.append({text = str(i + 1), point = route[i] + Vector3.UP * 0.3, color = MapView.ROUTE_COLOR})
		if route.size() > 1:
			paths.append({points = route + [route[0]], color = MapView.ROUTE_COLOR})

## The way to the chosen part of the day, and everybody at the hour of the line.
func add_day(paths: Array[Dictionary], texts: Array[Dictionary]) -> void:
	var routines: Array = person.get("routines")
	var order := JRPGPeople.get_order(routines)
	var chosen := order.find(day_editor.index)
	if chosen >= 0:
		var routine: Resource = routines[order[chosen]]
		var way := JRPGPeople.get_way(person, routine)
		if way.is_empty():
			way.append(person.global_position)
		paths.append({points = [JRPGPeople.get_place(person, routines[order[chosen - 1]])] + way, color = MapView.WAY_COLOR})
		if not routine.get("is_inside"):
			add_movement(routine.get("movement"), way[-1], paths, texts)
	for other: Node3D in JRPGPeople.find_all(JRPGPeople.get_map(person)):
		var index := JRPGPeople.get_index_at(other.get("routines"), day_editor.timeline.hour)
		var now: Resource = other.get("routines")[index] if index >= 0 else null
		texts.append({
			text = "%s%s" % [other.name, "\n(inside)" if now and now.get("is_inside") else ""],
			point = JRPGPeople.get_place(other, now) + Vector3.UP * 1.9,
			color = Color.WHITE if other == person else Color(0.75, 0.75, 0.75),
		})
