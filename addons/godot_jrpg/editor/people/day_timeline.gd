## The day of everybody on the map: a row for each person, from midnight to midnight.
@tool
extends Control

signal person_chosen(person: Node, index: int)
signal hour_moved(hour: float)
signal start_moved(index: int, hour: int)

const COLORS: Array[Color] = [Color(0.33, 0.62, 0.38), Color(0.8, 0.55, 0.2), Color(0.25, 0.5, 0.8)]
const INSIDE_COLOR := Color(0.35, 0.33, 0.45)
const ALWAYS_COLOR := Color(0.5, 0.5, 0.5, 0.25)

var people: Array[Node] = []
var selected: Node
var selected_index: int = -1
var hour: float = 12.0
## The routine whose start is being dragged, and the hour where it is now.
var dragged: int = -1
var dragged_hour: int = 0
var is_moving_hour: bool = false

func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	focus_mode = Control.FOCUS_CLICK
	clip_contents = true

func show_people(_people: Array[Node], _selected: Node, _index: int) -> void:
	people = _people
	selected = _selected
	selected_index = _index
	custom_minimum_size = Vector2(420, 24 + 24 * people.size()) * EditorInterface.get_editor_scale()
	queue_redraw()

# --- Measures ---
func get_row_height() -> float:
	return 24.0 * EditorInterface.get_editor_scale()

func get_names_width() -> float:
	return 110.0 * EditorInterface.get_editor_scale()

func get_x(at: float) -> float:
	return get_names_width() + (size.x - get_names_width() - 8.0) * at / JRPGPeople.HOURS

func get_hour_at(x: float) -> float:
	return clampf((x - get_names_width()) / (size.x - get_names_width() - 8.0) * JRPGPeople.HOURS, 0.0, 23.99)

func get_person_at(y: float) -> Node:
	var row := floori(y / get_row_height()) - 1
	return people[row] if row >= 0 and row < people.size() and is_instance_valid(people[row]) else null

func get_routines(person: Node) -> Array:
	var routines: Array = person.get("routines")
	if person == selected and dragged >= 0 and dragged < routines.size():
		return JRPGPeople.with_change(routines, dragged, &"from_hour", dragged_hour)
	return routines

## The routine of the selected person that starts under the mouse, or -1.
func get_start_at(at: Vector2) -> int:
	if get_person_at(at.y) == null or get_person_at(at.y) != selected:
		return -1
	var routines := get_routines(selected)
	for index in JRPGPeople.get_order(routines):
		if absf(get_x(routines[index].get("from_hour")) - at.x) < 6.0 * EditorInterface.get_editor_scale():
			return index
	return -1

# --- Drawing ---
func _draw() -> void:
	var font := get_theme_default_font()
	var font_size := roundi(get_theme_default_font_size() * 0.85)
	var height := get_row_height()
	var text_y := height * 0.5 + font_size * 0.35
	var color := get_theme_color("font_color", "Editor")
	# The night.
	for part: Array in [[0.0, 6.0], [20.0, 24.0]]:
		draw_rect(Rect2(get_x(part[0]), 0, get_x(part[1]) - get_x(part[0]), size.y), Color(0.15, 0.2, 0.5, 0.25))
	for i in range(0, JRPGPeople.HOURS + 1, 2):
		draw_line(Vector2(get_x(i), height * 0.75), Vector2(get_x(i), size.y), Color(color, 0.12))
		if i < JRPGPeople.HOURS:
			draw_string(font, Vector2(get_x(i) + 2, text_y), str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, 0.6))
	for row in people.size():
		if not is_instance_valid(people[row]):
			continue
		var person := people[row]
		var top := height * (row + 1)
		var is_selected := person == selected
		if is_selected:
			draw_rect(Rect2(0, top, size.x, height), Color(get_theme_color("accent_color", "Editor"), 0.15))
		draw_string(font, Vector2(4, top + text_y), person.name, HORIZONTAL_ALIGNMENT_LEFT, get_names_width() - 8, font_size,
				color if is_selected else Color(color, 0.7))
		var routines := get_routines(person)
		var blocks := JRPGPeople.get_blocks(routines)
		if blocks.is_empty():
			draw_block(Rect2(get_x(0), top + 2, get_x(24) - get_x(0), height - 4), ALWAYS_COLOR, "Always here", color)
		for block in blocks:
			var routine: Resource = routines[block.index]
			var rect := Rect2(get_x(block.from) + 1, top + 2, get_x(block.to) - get_x(block.from) - 2, height - 4)
			var fill: Color = INSIDE_COLOR if routine.get("is_inside") else COLORS[routine.get("movement")]
			draw_block(rect, fill if is_selected else Color(fill, 0.55), JRPGPeople.describe_routine(person, routine), color)
			if is_selected and block.index == selected_index:
				draw_rect(rect, Color.WHITE, false, 2.0)
	var x := get_x(hour)
	var line := get_theme_color("warning_color", "Editor")
	draw_line(Vector2(x, 0), Vector2(x, size.y), line, 2.0)
	draw_colored_polygon([Vector2(x - 6, 0), Vector2(x + 6, 0), Vector2(x, 8)], line)

func draw_block(rect: Rect2, fill: Color, text: String, color: Color) -> void:
	draw_rect(rect, fill)
	var font_size := roundi(get_theme_default_font_size() * 0.8)
	if rect.size.x > 24:
		draw_string(get_theme_default_font(), rect.position + Vector2(5, rect.size.y * 0.5 + font_size * 0.35), text,
				HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 8, font_size, color)

# --- Mouse ---
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			press(event.position)
		else:
			release()
		accept_event()
	elif event is InputEventMouseMotion:
		drag(event.position)

func press(at: Vector2) -> void:
	var person := get_person_at(at.y)
	if person == null:
		is_moving_hour = true
		move_hour(at.x)
		return
	var start := get_start_at(at)
	if start >= 0:
		dragged = start
		dragged_hour = selected.get("routines")[start].get("from_hour")
		person_chosen.emit(person, start)
		return
	var index := JRPGPeople.get_index_at(person.get("routines"), get_hour_at(at.x)) if at.x > get_names_width() else -1
	person_chosen.emit(person, index)

func drag(at: Vector2) -> void:
	if is_moving_hour:
		move_hour(at.x)
	elif dragged >= 0 and is_instance_valid(selected) and dragged < selected.get("routines").size():
		dragged_hour = JRPGPeople.clamp_hour(selected.get("routines"), dragged, roundi(get_hour_at(at.x)))
		queue_redraw()
	else:
		mouse_default_cursor_shape = Control.CURSOR_HSIZE if get_start_at(at) >= 0 else Control.CURSOR_ARROW

func release() -> void:
	var index := dragged
	dragged = -1
	is_moving_hour = false
	if index >= 0:
		start_moved.emit(index, dragged_hour)

func move_hour(x: float) -> void:
	hour = get_hour_at(x)
	hour_moved.emit(hour)
	queue_redraw()
