## The commands of a scene in time: a row for the camera, for each person, for the words... A click chooses one, its
## right side changes how long it takes, and dragging it changes the order.
@tool
extends Control

signal picked(command: Resource)
signal opened(command: Resource)
signal time_moved(time: float)
signal length_changed(command: Resource, seconds: float)
signal order_changed(command: Resource, index: int)

const COLORS: Dictionary[String, Color] = {
	JRPGScenePlan.CAMERA_LANE: Color(0.25, 0.5, 0.8), JRPGScenePlan.WORDS_LANE: Color(0.55, 0.4, 0.7),
	JRPGScenePlan.SOUND_LANE: Color(0.35, 0.55, 0.55), JRPGScenePlan.STORY_LANE: Color(0.45, 0.45, 0.45),
}
const PERSON_COLOR := Color(0.33, 0.6, 0.38)
const MIN_ZOOM := 12.0
const MAX_ZOOM := 200.0
## The seconds of a drag stop at each tenth.
const SNAP := 0.1

enum Drag {NONE, TIME, LENGTH, ORDER}

var plan: JRPGScenePlan
var selected: Resource
var time: float = 0.0
## Pixels for each second.
var zoom: float = 50.0
var drag: Drag = Drag.NONE
var dragged: Dictionary = {}
var drag_start: Vector2
var drag_length: float = 0.0
var drag_index: int = -1

func _ready() -> void:
	focus_mode = Control.FOCUS_CLICK
	clip_contents = true
	mouse_default_cursor_shape = Control.CURSOR_ARROW

func show_plan(_plan: JRPGScenePlan) -> void:
	plan = _plan
	update_size()
	queue_redraw()

func update_size() -> void:
	var lane_count := maxi(plan.lanes.size(), 1) if plan else 1
	custom_minimum_size = Vector2(get_names_width() + (plan.length + 1.5 if plan else 0.0) * zoom, get_row_height() * (lane_count + 1))

func set_time(value: float) -> void:
	time = value
	queue_redraw()

# --- Measures ---
func get_row_height() -> float:
	return 26.0 * EditorInterface.get_editor_scale()

func get_names_width() -> float:
	return 84.0 * EditorInterface.get_editor_scale()

func get_x(at: float) -> float:
	return get_names_width() + at * zoom

func get_time_at(x: float) -> float:
	return maxf((x - get_names_width()) / zoom, 0.0)

## What happens at once also needs a place to click.
func get_rect_of(block: Dictionary) -> Rect2:
	var height := get_row_height()
	return Rect2(get_x(block.start) + 1, height * (plan.lanes.find(block.lane) + 1) + 2, maxf(block.length * zoom - 2, 9.0), height - 4)

## The last one drawn is on top.
func get_block_at(at: Vector2) -> Dictionary:
	for i in range(plan.blocks.size() - 1, -1, -1):
		if get_rect_of(plan.blocks[i]).has_point(at):
			return plan.blocks[i]
	return {}

func is_on_side(block: Dictionary, at: Vector2) -> bool:
	return not block.is_empty() and JRPGScenePlan.TIMES.has(JRPGLibrary.get_class_of(block.command)) \
			and get_rect_of(block).end.x - at.x < 6.0 * EditorInterface.get_editor_scale()

# --- Drawing ---
func _draw() -> void:
	if plan == null:
		return
	var font := get_theme_default_font()
	var font_size := roundi(get_theme_default_font_size() * 0.85)
	var height := get_row_height()
	var text_y := height * 0.5 + font_size * 0.35
	var color := get_theme_color("font_color", "Editor")
	var step := 1 if zoom > 35.0 else 5
	for second in range(0, ceili(get_time_at(size.x)), step):
		draw_line(Vector2(get_x(second), height * 0.7), Vector2(get_x(second), size.y), Color(color, 0.12))
		draw_string(font, Vector2(get_x(second) + 2, text_y), "%d s" % second, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, 0.6))
	for i in plan.lanes.size():
		if i % 2 == 0:
			draw_rect(Rect2(0, height * (i + 1), size.x, height), Color(color, 0.04))
		draw_string(font, Vector2(4, height * (i + 1) + text_y), plan.lanes[i].capitalize(), HORIZONTAL_ALIGNMENT_LEFT, get_names_width() - 8, font_size, color)
	for block in plan.blocks:
		draw_block(block, font, font_size, color)
	if drag == Drag.ORDER and drag_index >= 0:
		var x := get_order_x(drag_index)
		draw_line(Vector2(x, height), Vector2(x, size.y), get_theme_color("accent_color", "Editor"), 3.0)
	var line := get_theme_color("warning_color", "Editor")
	draw_line(Vector2(get_x(time), 0), Vector2(get_x(time), size.y), line, 2.0)
	draw_colored_polygon([Vector2(get_x(time) - 6, 0), Vector2(get_x(time) + 6, 0), Vector2(get_x(time), 9)], line)

func draw_block(block: Dictionary, font: Font, font_size: int, color: Color) -> void:
	var rect := get_rect_of(block)
	if drag == Drag.LENGTH and dragged.command == block.command:
		rect.size.x = maxf(drag_length * zoom - 2, 9.0)
	var fill: Color = COLORS.get(block.lane, PERSON_COLOR)
	draw_rect(rect, fill)
	# The next one starts with it, so it has an open side.
	if not block.command.get("is_wait"):
		draw_rect(Rect2(rect.position, Vector2(4, rect.size.y)), Color(1, 1, 1, 0.7))
	if block.is_open:
		draw_rect(Rect2(rect.end - Vector2(4, rect.size.y), Vector2(4, rect.size.y)), Color(0, 0, 0, 0.35))
	if rect.size.x > 26:
		draw_string(font, rect.position + Vector2(7, rect.size.y * 0.5 + font_size * 0.35), JRPGLibrary.describe(block.command).replace("\n", " "),
				HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 12, font_size, color)
	if block.command == selected:
		draw_rect(rect, Color.WHITE, false, 2.0)

## The line where a dragged command would go.
func get_order_x(index: int) -> float:
	for block in plan.blocks:
		if block.index >= index:
			return get_x(block.start)
	return get_x(plan.length)

func _get_tooltip(at: Vector2) -> String:
	var block := get_block_at(at) if plan else {}
	if block.is_empty():
		return ""
	var text := JRPGLibrary.describe(block.command)
	if block.is_open:
		text += "\nIt ends when the player goes on."
	if not block.command.get("is_wait"):
		text += "\nThe next one starts at the same time."
	return text

# --- Mouse ---
func _gui_input(event: InputEvent) -> void:
	if plan == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.double_click:
			var block := get_block_at(event.position)
			if block:
				opened.emit(block.command)
		elif event.pressed:
			press(event.position)
		else:
			release()
		accept_event()
	elif event is InputEventMouseButton and event.pressed and event.ctrl_pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		set_zoom(zoom * (1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2))
		accept_event()
	elif event is InputEventMouseMotion:
		move(event.position)

func set_zoom(value: float) -> void:
	zoom = clampf(value, MIN_ZOOM, MAX_ZOOM)
	update_size()
	queue_redraw()

func press(at: Vector2) -> void:
	var block := get_block_at(at)
	if block.is_empty():
		drag = Drag.TIME
		move_time(at.x)
		return
	dragged = block
	drag_start = at
	drag_index = -1
	drag_length = block.length
	drag = Drag.LENGTH if is_on_side(block, at) else Drag.ORDER
	picked.emit(block.command)

func move(at: Vector2) -> void:
	match drag:
		Drag.TIME:
			move_time(at.x)
		Drag.LENGTH:
			drag_length = maxf(snappedf(get_time_at(at.x) - dragged.start, SNAP), 0.0)
		Drag.ORDER:
			if drag_index >= 0 or absf(at.x - drag_start.x) > 8.0:
				drag_index = JRPGScenes.get_index_at(plan.blocks, get_time_at(at.x))
		_:
			mouse_default_cursor_shape = Control.CURSOR_HSIZE if is_on_side(get_block_at(at), at) else Control.CURSOR_ARROW
	queue_redraw()

func release() -> void:
	var was := drag
	drag = Drag.NONE
	if was == Drag.LENGTH and not is_equal_approx(drag_length, dragged.length):
		length_changed.emit(dragged.command, drag_length)
	elif was == Drag.ORDER and drag_index >= 0 and drag_index != dragged.index and drag_index != dragged.index + 1:
		order_changed.emit(dragged.command, drag_index)
	queue_redraw()

func move_time(x: float) -> void:
	set_time(minf(get_time_at(x), plan.length))
	time_moved.emit(time)
