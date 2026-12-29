## The dock "Pieces": pictures of everything that a map can be built with. Choose one, and click or drag on the map.
@tool
extends VBoxContainer

const Tools := preload("res://addons/godot_jrpg/editor/ui/tools.gd")
const Painter := preload("res://addons/godot_jrpg/editor/pieces/piece_painter.gd")
const Pictures := preload("res://addons/godot_jrpg/editor/pieces/piece_pictures.gd")
const ALL := "All"
const GRID_CHOICES: Dictionary[float, String] = {0.0: "Free", 0.25: "25 cm", 0.5: "50 cm", 1.0: "1 m", 2.0: "2 m"}
const NOTE_NOTHING := "Choose a piece, and click on the map."
const NOTE_PIECE := "%s: click to put one, drag for many. R turns it, Esc lets it go."
const NOTE_ERASER := "Click or drag over the pieces to take out. Esc ends."
const NOTE_NO_MAP := "Open a map to build it."

var painter: Painter
var pictures: Pictures
var tabs: TabBar
var search: LineEdit
var list: ItemList
var note: Label
var grid_options: OptionButton
var random_box: CheckBox
var turn_button: Button
var erase_button: Button

var pieces: Array[Dictionary] = []
var groups: PackedStringArray = []
## The one of the last piece. The next one of the same group keeps the choices of the person.
var last_group: String = ""
var is_old: bool = true

func _init() -> void:
	painter = Painter.new()

func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = 270 * EditorInterface.get_editor_scale()
	build()
	painter.changed.connect(update_state)
	visibility_changed.connect(_on_visibility_changed)
	var files := EditorInterface.get_resource_filesystem()
	files.filesystem_changed.connect(_on_filesystem_changed)
	files.resources_reimported.connect(_on_resources_reimported)
	update_state()

func build() -> void:
	pictures = Pictures.new()
	pictures.picture_taken.connect(_on_picture_taken)
	add_child(pictures)
	var top := HBoxContainer.new()
	add_child(top)
	tabs = TabBar.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.clip_tabs = true
	tabs.tab_changed.connect(func(_tab: int): fill())
	top.add_child(tabs)
	search = LineEdit.new()
	search.placeholder_text = "Search in the pieces"
	search.clear_button_enabled = true
	search.custom_minimum_size.x = 190 * EditorInterface.get_editor_scale()
	search.text_changed.connect(func(_text: String): fill())
	top.add_child(search)

	var bar := HBoxContainer.new()
	add_child(bar)
	erase_button = Tools.make_button(bar, "Erase", "Eraser", _on_erase_pressed, "Takes out the pieces that you click or drag over.")
	erase_button.toggle_mode = true
	turn_button = Tools.make_button(bar, "Turn", "RotateRight", func(): painter.turn_around(), "Turns the piece (R, and Shift+R the other way).")
	var label := Label.new()
	label.text = "Grid"
	bar.add_child(label)
	grid_options = OptionButton.new()
	grid_options.tooltip_text = "Pieces on the grid meet each other. Walls and floors need 1 m."
	for grid: float in GRID_CHOICES:
		grid_options.add_item(GRID_CHOICES[grid])
		grid_options.set_item_metadata(-1, grid)
	grid_options.item_selected.connect(func(index: int): painter.grid = grid_options.get_item_metadata(index))
	bar.add_child(grid_options)
	random_box = CheckBox.new()
	random_box.text = "Different each time"
	random_box.tooltip_text = "Each piece is turned and sized a bit differently, like the trees of a wood."
	random_box.toggled.connect(func(is_on: bool): painter.set_random(is_on))
	bar.add_child(random_box)
	note = Label.new()
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	note.modulate.a = 0.75
	bar.add_child(note)

	list = ItemList.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.max_columns = 0
	list.same_column_width = true
	list.icon_mode = ItemList.ICON_MODE_TOP
	list.fixed_icon_size = Vector2i.ONE * int(60 * EditorInterface.get_editor_scale())
	list.fixed_column_width = int(126 * EditorInterface.get_editor_scale())
	list.max_text_lines = 2
	list.item_selected.connect(func(index: int): choose(list.get_item_metadata(index)))
	add_child(list)

# --- List ---
func refresh() -> void:
	is_old = false
	pieces = JRPGPieces.find_pieces()
	var chosen := get_shown_group()
	groups = JRPGPieces.get_groups(pieces)
	tabs.set_block_signals(true)
	tabs.clear_tabs()
	tabs.add_tab(ALL)
	for group in groups:
		tabs.add_tab(JRPGPieces.get_group_title(group))
	tabs.current_tab = groups.find(chosen) + 1
	tabs.set_block_signals(false)
	fill()

## Empty is all of them.
func get_shown_group() -> String:
	return groups[tabs.current_tab - 1] if tabs.current_tab > 0 and tabs.current_tab <= groups.size() else ""

func fill() -> void:
	list.clear()
	var group := get_shown_group()
	for piece in pieces:
		var is_wanted: bool = search.text.is_empty() or ("%s %s" % [piece.title, JRPGPieces.get_group_title(piece.group)]).containsn(search.text)
		# Searching looks in all the groups.
		if not is_wanted or group != "" and search.text.is_empty() and piece.group != group:
			continue
		var index := list.add_item(piece.title, pictures.get_picture(piece.path))
		list.set_item_metadata(index, piece.path)
		list.set_item_tooltip(index, piece.path)
		if piece.path == painter.path:
			list.select(index)

func choose(path: String) -> void:
	# A second click lets it go.
	if path == painter.path:
		painter.stop()
		return
	var group := JRPGPieces.get_group(path)
	if group != last_group:
		last_group = group
		painter.grid = JRPGPieces.get_grid(group)
		painter.turn = 0.0
		painter.set_random(JRPGPieces.is_natural(group))
	painter.hold(path)

func update_state() -> void:
	var is_map := JRPGLibrary.is_a(EditorInterface.get_edited_scene_root(), &"Map3D")
	erase_button.disabled = not is_map
	erase_button.set_pressed_no_signal(painter.is_erasing)
	turn_button.disabled = painter.path == ""
	random_box.set_pressed_no_signal(painter.is_random)
	for i in grid_options.item_count:
		if is_equal_approx(grid_options.get_item_metadata(i), painter.grid):
			grid_options.select(i)
	if not is_map:
		note.text = NOTE_NO_MAP
	elif painter.is_erasing:
		note.text = NOTE_ERASER
	else:
		note.text = NOTE_PIECE % painter.path.get_file().get_basename().capitalize() if painter.path else NOTE_NOTHING
	for i in list.item_count:
		if list.get_item_metadata(i) == painter.path:
			list.select(i)
		else:
			list.deselect(i)

# --- Signals ---
func _on_erase_pressed() -> void:
	if painter.is_erasing:
		painter.stop()
	else:
		painter.hold_eraser()

func _on_picture_taken(path: String, picture: Texture2D) -> void:
	for i in list.item_count:
		if list.get_item_metadata(i) == path:
			list.set_item_icon(i, picture)

func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		painter.stop()
	elif is_old:
		refresh()

func _on_filesystem_changed() -> void:
	is_old = true
	if is_visible_in_tree():
		refresh()

func _on_resources_reimported(paths: PackedStringArray) -> void:
	pictures.forget(paths)
