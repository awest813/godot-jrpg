## Draws the [SkillBoard] of a player, with a cursor that goes from hexagon to hexagon.
class_name SkillBoardView extends Control

signal panel_focused(panel: SkillPanel)
signal panel_pressed(panel: SkillPanel)

const RADIUS := 23.0
const LEARNED := Color(0.78, 0.55, 0.16)
const LEARNED_BORDER := Color(1.0, 0.88, 0.5)
const OPEN := Color(0.16, 0.27, 0.52)
const OPEN_BORDER := Color(0.62, 0.78, 1.0)
const LOCKED := Color(0.08, 0.1, 0.19)
const LOCKED_BORDER := Color(0.27, 0.33, 0.5)
const WAYS: Dictionary[StringName, Vector2] = {
	&"ui_left": Vector2.LEFT, &"ui_right": Vector2.RIGHT, &"ui_up": Vector2.UP, &"ui_down": Vector2.DOWN,
}

var player: Player
var current: SkillPanel
## Where the middle of the board is on the screen.
var offset: Vector2
## The panel that was learned a moment ago, and how much of its light is left.
var shining: SkillPanel
var shine: float = 0.0
var time: float = 0.0

func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	clip_contents = true
	resized.connect(func(): offset = get_board_offset())

func _process(delta: float) -> void:
	time += delta
	shine = move_toward(shine, 0.0, delta * 1.6)
	offset = offset.lerp(get_board_offset(), 1.0 - exp(-12.0 * delta))
	queue_redraw()

func show_board(_player: Player) -> void:
	var is_same := player == _player
	player = _player
	shine = 0.0
	if not is_same or current == null:
		current = find_first()
	offset = get_board_offset()
	panel_focused.emit(current)

## Where the player can go on, or the start.
func find_first() -> SkillPanel:
	var panels := player.skill_board.panels
	for panel in panels:
		if player.can_learn_panel(panel):
			return panel
	for panel in panels:
		if panel.is_start:
			return panel
	return panels[0] if panels else null

func get_places() -> Array[Vector2i]:
	var places: Array[Vector2i] = []
	for panel in player.skill_board.panels:
		places.append(panel.place)
	return places

## A board that fits stays in the middle. A bigger one follows the cursor up to its borders.
func get_board_offset() -> Vector2:
	if player == null or current == null:
		return size / 2.0
	var area := Rect2(HexGrid.to_point(player.skill_board.panels[0].place, RADIUS), Vector2.ZERO)
	for place in get_places():
		area = area.expand(HexGrid.to_point(place, RADIUS))
	area = area.grow(RADIUS + 5.0)
	var focus := HexGrid.to_point(current.place, RADIUS)
	var result := size / 2.0 - area.get_center()
	for axis in 2:
		if area.size[axis] > size[axis]:
			result[axis] = clampf(size[axis] / 2.0 - focus[axis], size[axis] - area.end[axis], -area.position[axis])
	return result

func light_up(panel: SkillPanel) -> void:
	shining = panel
	shine = 1.0

func focus_panel(panel: SkillPanel) -> void:
	if panel and panel != current:
		current = panel
		panel_focused.emit(panel)

# --- Drawing ---
func _draw() -> void:
	if player == null:
		return
	draw_links()
	var font := get_theme_default_font()
	for panel in player.skill_board.panels:
		draw_panel(panel, font)
	if current:
		var pulse := 0.5 + 0.5 * sin(time * 6.0)
		var corners := HexGrid.get_corners(get_center(current), RADIUS + 1.0 + pulse)
		corners.append(corners[0])
		draw_polyline(corners, Color(1, 1, 1, 1.0 if has_focus() else 0.4), 2.5, true)

func get_center(panel: SkillPanel) -> Vector2:
	return offset + HexGrid.to_point(panel.place, RADIUS)

## A light between the panels that are learned.
func draw_links() -> void:
	for panel in player.skill_board.panels:
		if player.has_panel(panel):
			for way in HexGrid.NEIGHBOURS.slice(0, 3):
				var other := player.skill_board.get_panel_at(panel.place + way)
				if other and player.has_panel(other):
					draw_line(get_center(panel), get_center(other), LEARNED_BORDER, 7.0)

func draw_panel(panel: SkillPanel, font: Font) -> void:
	var center := get_center(panel)
	var is_learned := player.has_panel(panel)
	var is_open := player.is_panel_open(panel)
	var fill := LEARNED if is_learned else OPEN if is_open else LOCKED
	var border := LEARNED_BORDER if is_learned else OPEN_BORDER if is_open else LOCKED_BORDER
	var text_color := Color.WHITE if is_learned or is_open else Color(0.6, 0.65, 0.8)
	if player.can_learn_panel(panel):
		fill = fill.lerp(OPEN_BORDER, 0.14 + 0.14 * sin(time * 3.0))
	if panel == shining and shine > 0.0:
		fill = fill.lerp(Color.WHITE, shine)
		HexPainter.draw_cell(self, center, RADIUS + (1.0 - shine) * 14.0, Color(1, 1, 1, shine * 0.3), Color(1, 1, 1, shine))
	HexPainter.draw_cell(self, center, RADIUS - 1.5, fill, border, 1.5)
	# The cost is below.
	var middle := center - Vector2(0, 0.0 if is_learned else 4.0)
	if panel.skill:
		HexPainter.draw_star(self, middle, RADIUS * 0.46, text_color)
	elif panel.amount:
		HexPainter.draw_texts(self, middle, RADIUS, font, [tr(SkillPanel.SHORT_NAMES[panel.stat]), "%+d" % panel.amount], text_color)
	else:
		HexPainter.draw_diamond(self, middle, RADIUS * 0.44, text_color)
	if not is_learned:
		var is_affordable := panel.cost <= player.get_skill_points()
		draw_string(font, center + Vector2(-RADIUS, RADIUS * 0.72), str(panel.cost), HORIZONTAL_ALIGNMENT_CENTER, RADIUS * 2.0, 9,
				Color(1.0, 0.88, 0.45) if is_affordable and is_open else Color(0.6, 0.62, 0.72))

# --- Input ---
func _gui_input(event: InputEvent) -> void:
	if player == null or current == null or UI.is_locked:
		return
	for action in WAYS:
		if event.is_action_pressed(action, true):
			accept_event()
			var next := player.skill_board.get_panel_at(HexGrid.find_next(get_places(), current.place, WAYS[action]))
			if next != current:
				Audio.play_sfx(Audio.sounds.cursor)
			focus_panel(next)
			return
	if event.is_action_pressed("ui_accept"):
		accept_event()
		panel_pressed.emit(current)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var panel := player.skill_board.get_panel_at(HexGrid.to_place(event.position - offset, RADIUS))
		if panel == current:
			panel_pressed.emit(panel)
		focus_panel(panel)
