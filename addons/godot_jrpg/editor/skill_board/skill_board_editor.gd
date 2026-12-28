## Draws a [SkillBoard] in the Database: click an empty hexagon to make a panel, and drag a panel to move it.
@tool
extends HSplitContainer

## Something changed, and the database has to show it.
signal changed

const RADIUS := 34.0
const START_COLOR := Color(0.78, 0.55, 0.16)
const SKILL_COLOR := Color(0.2, 0.42, 0.72)
const STAT_COLOR := Color(0.17, 0.25, 0.42)
const EMPTY_COLOR := Color(0.45, 0.17, 0.2)
const NO_SKILL := "No skill"

var board: Resource
var current: Resource
var canvas: Control
var form: VBoxContainer
var summary: Label
var start_points: SpinBox
var level_points: SpinBox
var hint: Label
var title: LineEdit
var cost: SpinBox
var is_start: CheckBox
var skill: OptionButton
var skill_paths: PackedStringArray = []
var stat: OptionButton
var amount: SpinBox
var traits_label: Label
var description: TextEdit

## Where the place (0, 0) is, from the middle of the canvas.
var pan: Vector2
var zoom: float = 1.0
var hovered: Vector2i
var is_hovering: bool = false
## The mouse button is down on the current panel, and where it went down.
var is_dragging: bool = false
var is_panning: bool = false
var press_point: Vector2
var is_filling: bool = false

func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.8
	add_child(left)
	var bar := HFlowContainer.new()
	left.add_child(bar)
	start_points = add_number(bar, "Points at level 1", 999, func(value: float): change("Change the points", board, &"starting_points", int(value)))
	level_points = add_number(bar, "Each level", 99, func(value: float): change("Change the points", board, &"points_per_level", int(value)))
	canvas = Control.new()
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.custom_minimum_size = Vector2(320, 200) * EditorInterface.get_editor_scale()
	canvas.clip_contents = true
	canvas.focus_mode = Control.FOCUS_ALL
	canvas.draw.connect(_on_canvas_draw)
	canvas.gui_input.connect(_on_canvas_input)
	canvas.mouse_exited.connect(func():
		is_hovering = false
		canvas.queue_redraw())
	left.add_child(canvas)
	summary = Label.new()
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(summary)
	build_form()

func build_form() -> void:
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(right)
	hint = Label.new()
	hint.text = "Click an empty hexagon to make a panel, or a panel to change it.\n\nDrag a panel to move it. The wheel zooms, and the right button moves the view."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(hint)
	form = VBoxContainer.new()
	right.add_child(form)
	skill = OptionButton.new()
	skill.clip_text = true
	skill.item_selected.connect(func(item: int): change_panel(&"skill", load(skill_paths[item - 1]) if item > 0 else null))
	add_field("Skill", skill)
	stat = OptionButton.new()
	for stat_name in SkillPanel.STAT_NAMES:
		stat.add_item(stat_name)
	stat.item_selected.connect(func(item: int): change_panel(&"stat", item))
	stat.clip_text = true
	add_field("Adds to", stat)
	amount = SpinBox.new()
	amount.min_value = -999
	amount.max_value = 999
	amount.value_changed.connect(func(value: float): change_panel(&"amount", int(value)))
	add_field("How much", amount)
	cost = SpinBox.new()
	cost.max_value = 99
	cost.value_changed.connect(func(value: float): change_panel(&"cost", int(value)))
	add_field("Skill points", cost)
	is_start = CheckBox.new()
	is_start.text = "Open from the start"
	is_start.tooltip_text = "The others need a neighbour that is already learned."
	is_start.toggled.connect(func(value: bool): change_panel(&"is_start", value))
	form.add_child(is_start)
	title = LineEdit.new()
	title.placeholder_text = "The skill or the stat"
	title.text_changed.connect(func(text: String): change_panel(&"name", text))
	add_field("Name", title)
	description = TextEdit.new()
	description.custom_minimum_size.y = 60 * EditorInterface.get_editor_scale()
	description.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	description.placeholder_text = "The one of the skill"
	description.text_changed.connect(func(): change_panel(&"description", description.text))
	add_field("Description", description)
	var traits_row := HBoxContainer.new()
	traits_label = Label.new()
	traits_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	traits_row.add_child(traits_label)
	add_button(traits_row, "Edit", "Edit", _on_traits_pressed).tooltip_text = "Anything else that a character can have, in the inspector."
	add_field("Traits", traits_row)
	add_button(form, "Delete the panel", "Remove", delete_panel)

func add_field(text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 80 * EditorInterface.get_editor_scale()
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	form.add_child(row)

func add_number(parent: Control, text: String, max_value: int, action: Callable) -> SpinBox:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = text
	row.add_child(label)
	var box := SpinBox.new()
	box.max_value = max_value
	box.value_changed.connect(action)
	row.add_child(box)
	return box

func add_button(parent: Control, text: String, icon: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.icon = get_theme_icon(icon, "EditorIcons")
	button.pressed.connect(action)
	parent.add_child(button)
	return button

# --- Showing ---
func edit(_board: Resource) -> void:
	if board != _board:
		board = _board
		current = null
		center.call_deferred()
		if board:
			fill_skills()
	visible = board != null
	refresh()

## Everything in the middle.
func center() -> void:
	var area := Rect2()
	for panel: Resource in JRPGBoards.get_panels(board):
		var point := HexGrid.to_point(panel.get("place"), 1.0)
		area = area.expand(point) if area.has_area() or panel != JRPGBoards.get_panels(board)[0] else Rect2(point, Vector2.ZERO)
	var room := canvas.size / (area.size + Vector2.ONE * 4.0) / (RADIUS * EditorInterface.get_editor_scale())
	zoom = clampf(minf(room.x, room.y), 0.4, 1.0)
	pan = -area.get_center() * get_radius()
	canvas.queue_redraw()

func fill_skills() -> void:
	skill_paths = JRPGLibrary.find_resources(&"Skill")
	var titles: Dictionary[String, String] = {}
	for path in skill_paths:
		titles[path] = JRPGLibrary.get_title(load(path))
	var sorted := Array(skill_paths)
	sorted.sort_custom(func(a: String, b: String): return titles[a].naturalnocasecmp_to(titles[b]) < 0)
	skill_paths = PackedStringArray(sorted)
	skill.clear()
	skill.add_item(NO_SKILL)
	for path in skill_paths:
		skill.add_item(titles[path])

func refresh() -> void:
	if board == null:
		return
	if not JRPGBoards.get_panels(board).has(current):
		current = null
	is_filling = true
	start_points.value = board.get("starting_points")
	level_points.value = board.get("points_per_level")
	form.visible = current != null
	hint.visible = current == null
	if current:
		fill_form()
	is_filling = false
	var panels := JRPGBoards.get_panels(board)
	var level := JRPGBoards.get_full_level(board)
	summary.text = "%d panels cost %d points" % [panels.size(), JRPGBoards.get_total_cost(board)]
	summary.text += ": a character has them all at level %d." % level if level else ", and no level gives points."
	canvas.queue_redraw()

func fill_form() -> void:
	var panel_skill: Resource = current.get("skill")
	skill.select(skill_paths.find(panel_skill.resource_path) + 1 if panel_skill else 0)
	stat.select(current.get("stat"))
	amount.value = current.get("amount")
	cost.value = current.get("cost")
	is_start.button_pressed = current.get("is_start")
	if title.text != current.get("name"):
		title.text = current.get("name")
	if description.text != current.get("description"):
		description.text = current.get("description")
	var traits: Resource = current.get("traits")
	traits_label.text = str((traits.get("entries") as Array).size()) if traits else "None"

func select(panel: Resource) -> void:
	current = panel
	refresh()

# --- Drawing ---
func get_radius() -> float:
	return RADIUS * zoom * EditorInterface.get_editor_scale()

func to_canvas(place: Vector2i) -> Vector2:
	return canvas.size / 2.0 + pan + HexGrid.to_point(place, get_radius())

func to_place(point: Vector2) -> Vector2i:
	return HexGrid.to_place(point - canvas.size / 2.0 - pan, get_radius())

func _on_canvas_draw() -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color(0.07, 0.09, 0.16))
	if board == null:
		return
	var radius := get_radius()
	var font := get_theme_default_font()
	var panels := JRPGBoards.get_panels(board)
	var used := {}
	for panel: Resource in panels:
		used[panel.get("place")] = true
	# Where the next one can go.
	var free := {}
	for place: Vector2i in used:
		for way in HexGrid.NEIGHBOURS:
			if not used.has(place + way):
				free[place + way] = true
	if panels.is_empty():
		free[Vector2i.ZERO] = true
	for place: Vector2i in free:
		HexPainter.draw_cell(canvas, to_canvas(place), radius - 2.0, Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.12))
	var lost := JRPGBoards.find_unreachable(board)
	for panel: Resource in panels:
		var color := START_COLOR if panel.get("is_start") else SKILL_COLOR if panel.get("skill") else STAT_COLOR
		if not JRPGBoards.does_something(panel) or lost.has(panel):
			color = EMPTY_COLOR
		var point := to_canvas(panel.get("place"))
		HexPainter.draw_cell(canvas, point, radius - 2.0, color, Color.WHITE if panel == current else color.lightened(0.35), 3.0 if panel == current else 1.0)
		HexPainter.draw_texts(canvas, point - Vector2(0, radius * 0.16), radius * 0.92, font, get_texts(panel), Color.WHITE)
		HexPainter.draw_texts(canvas, point + Vector2(0, radius * 0.62), radius * 0.8, font, [str(panel.get("cost"))], Color(1.0, 0.88, 0.45))
	if is_hovering and not used.has(hovered):
		HexPainter.draw_cell(canvas, to_canvas(hovered), radius - 2.0, Color(1, 1, 1, 0.12), Color.WHITE)
		if not is_dragging:
			HexPainter.draw_texts(canvas, to_canvas(hovered), radius * 1.4, font, ["+"], Color.WHITE)

func get_texts(panel: Resource) -> PackedStringArray:
	if panel.get("name") == "" and panel.get("skill") == null and panel.get("amount"):
		return [SkillPanel.SHORT_NAMES[panel.get("stat")], "%+d" % panel.get("amount")]
	var words := JRPGBoards.get_title(panel).split(" ", false)
	return words.slice(0, 2) if words else PackedStringArray(["?"])

# --- Mouse and keys ---
func _on_canvas_input(event: InputEvent) -> void:
	if board == null:
		return
	if event is InputEventMouseMotion:
		is_hovering = true
		if is_panning:
			pan += event.relative
		hovered = to_place(event.position)
		canvas.queue_redraw()
	elif event is InputEventMouseButton:
		handle_button(event)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_DELETE and current:
		canvas.accept_event()
		delete_panel()

func handle_button(event: InputEventMouseButton) -> void:
	var place := to_place(event.position)
	if event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		is_panning = event.pressed
	elif event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			var before := (event.position - canvas.size / 2.0 - pan) / zoom
			zoom = clampf(zoom * (1.1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.1), 0.3, 2.0)
			pan = event.position - canvas.size / 2.0 - before * zoom
			canvas.queue_redraw()
	elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		canvas.grab_focus()
		var panel := JRPGBoards.find_at(board, place)
		if panel:
			press_point = event.position
			is_dragging = true
			select(panel)
		else:
			add_panel(place)
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if is_dragging and event.position.distance_to(press_point) > 4.0 and JRPGBoards.find_at(board, place) == null:
			change_panel(&"place", place)
		is_dragging = false
	canvas.accept_event()

# --- Changes ---
func change(text: String, object: Object, property: StringName, value: Variant, merge: UndoRedo.MergeMode = UndoRedo.MERGE_DISABLE) -> void:
	if is_filling or object == null or object.get(property) == value:
		return
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action(text, merge, object)
	undo_redo.add_do_property(object, property, value)
	undo_redo.add_undo_property(object, property, object.get(property))
	undo_redo.commit_action()
	refresh()
	changed.emit()

func change_panel(property: StringName, value: Variant) -> void:
	if current:
		change("Change the %s of panel %d" % [property, current.get("id")], current, property, value, UndoRedo.MERGE_ENDS)

func add_panel(place: Vector2i) -> void:
	var panel := JRPGBoards.make_panel(board, place)
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action("Add a panel", UndoRedo.MERGE_DISABLE, board)
	undo_redo.add_do_property(board, &"panels", JRPGBoards.to_panels(board.get("panels") + [panel]))
	undo_redo.add_undo_property(board, &"panels", board.get("panels"))
	undo_redo.add_do_property(board, &"last_id", panel.get("id"))
	undo_redo.add_undo_property(board, &"last_id", board.get("last_id"))
	undo_redo.commit_action()
	select(panel)
	changed.emit()

func delete_panel() -> void:
	var panels: Array = board.get("panels").duplicate()
	panels.erase(current)
	change("Delete a panel", board, &"panels", panels)

func _on_traits_pressed() -> void:
	if current.get("traits") == null:
		change_panel(&"traits", JRPGLibrary.create(&"TraitList"))
	EditorInterface.edit_resource(current.get("traits"))
