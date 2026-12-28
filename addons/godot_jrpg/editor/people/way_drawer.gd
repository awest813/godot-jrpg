## Draws the ways of the people with clicks on the 3D view. Each click adds a marker to the map, or uses the one that
## is there.
@tool
extends RefCounted

signal changed

## What to write on the screen while drawing.
const HINT := "Click on the ground for each corner. Enter or right click ends."

var placer: Object
var person: Node3D
## The routine to draw, or -1 for the route.
var routine: int = -1
var is_drawing: bool = false

func start(_person: Node3D, _routine: int = -1) -> void:
	placer.cancel()
	person = _person
	routine = _routine
	is_drawing = true
	EditorInterface.set_main_screen_editor("3D")
	changed.emit()

func stop() -> void:
	if is_drawing:
		is_drawing = false
		changed.emit()

## Returns whether the event was used.
func handle_input(camera: Camera3D, event: InputEvent) -> bool:
	if not is_drawing:
		return false
	if not is_instance_valid(person) or not person.is_inside_tree():
		stop()
		return false
	if event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER] \
			or event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		stop()
		return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var point: Variant = placer.find_ground(camera, event.position) if event.pressed else null
		if point != null:
			add_point(point)
		return true
	return false

func add_point(point: Vector3) -> void:
	var map := JRPGPeople.get_map(person)
	var routines: Array = person.get("routines")
	if routine >= routines.size():
		stop()
		return
	var marker := JRPGPeople.find_near_marker(map, point)
	var route: Array = person.get("route").duplicate()
	var way: Array = routines[routine].get("way").duplicate() if routine >= 0 else []
	# The same corner twice in a row is a double click.
	if marker and (route and route[-1] == marker if routine < 0 else way and way[-1] == String(marker.name)):
		return
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action("Draw a way", UndoRedo.MERGE_DISABLE, person)
	if marker == null:
		marker = make_marker(map, point, get_last_point(route))
		var places := map.get_node_or_null(JRPGPeople.PLACES)
		if places == null:
			places = Node3D.new()
			places.name = JRPGPeople.PLACES
			placer.add_undoable(undo_redo, map, places, map)
		placer.add_undoable(undo_redo, places, marker, map)
	if routine < 0:
		route.append(marker)
		undo_redo.add_do_property(person, "route", Array(route, TYPE_OBJECT, &"Marker3D", null))
		undo_redo.add_undo_property(person, "route", person.get("route"))
	else:
		way.append(String(marker.name))
		undo_redo.add_do_property(person, "routines",
				JRPGPeople.with_change(routines, routine, &"way", Array(way, TYPE_STRING, &"", null)))
		undo_redo.add_undo_property(person, "routines", routines)
	undo_redo.commit_action()
	changed.emit()

func get_last_point(route: Array) -> Vector3:
	if routine < 0:
		return route[-1].global_position if route and is_instance_valid(route[-1]) else person.global_position
	return JRPGPeople.get_place(person, person.get("routines")[routine])

## It looks where they were walking to, which is how they stand if it is the last one.
func make_marker(map: Node, point: Vector3, from: Vector3) -> Marker3D:
	var marker := Marker3D.new()
	marker.name = JRPGPeople.get_free_name(map, String(person.name) + ("Route" if routine < 0 else "Way"))
	marker.position = point - (map.global_position if map is Node3D else Vector3.ZERO)
	var direction := point - from
	if Vector2(direction.x, direction.z).length() > 0.05:
		marker.rotation.y = atan2(-direction.x, -direction.z)
	return marker
