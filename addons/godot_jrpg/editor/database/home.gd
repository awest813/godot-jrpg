## The first page of the Database: what the game is, how to start something new, what was edited lately and what is
## wrong in the project.
@tool
extends ScrollContainer

const Tools := preload("res://addons/godot_jrpg/editor/ui/tools.gd")
## The choices of [ProjectOptions]: the title, the class of the file, and what it is for.
const OPTIONS: Array[Array] = [
	["First map", ProjectOptions.FIRST_MAP, &"Map3D", "Where a new game starts."],
	["Starting party", ProjectOptions.STARTING_PARTY, &"Party", "Who starts it, and what they carry."],
	["World map", ProjectOptions.WORLD_MAP, &"WorldMap", "What the player opens to see where they are."],
	["Monster book", ProjectOptions.MONSTER_BOOK, &"MonsterBook", "The enemies that the player can read about."],
	["Fish book", ProjectOptions.FISH_BOOK, &"FishBook", "The fish that the player can look for."],
	["Bonds", ProjectOptions.BONDS, &"BondBook", "The friends and sweethearts of the hero."],
	["Difficulties", ProjectOptions.DIFFICULTIES, &"DifficultyList", "What the player can choose when a game starts."],
	["Speakers", ProjectOptions.CAST, &"SpeakerCast", "The faces and colours of the conversations."],
	["Party talks", ProjectOptions.PARTY_TALKS, &"PartyTalkList", "What the party says anywhere in the game."],
	["Party orders", ProjectOptions.ORDERS, &"PartyOrderList", "The orders that the player can give."],
	["Sounds", ProjectOptions.SOUNDS, &"SystemSounds", "The sounds of the menus, the maps and the battles."],
]

var database: Control
var title_edit: LineEdit
var hour_number: SpinBox
var option_buttons: Array[Button] = []
var recent_title: Label
var recent_box: VBoxContainer
var check_label: Label
var problem_tree: Tree
var is_filling: bool = false

func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(16 * EditorInterface.get_editor_scale()))
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", int(14 * EditorInterface.get_editor_scale()))
	margin.add_child(page)
	build_start(page)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", int(28 * EditorInterface.get_editor_scale()))
	page.add_child(columns)
	build_game(add_column(columns, "Your game", 1.3))
	recent_box = add_column(columns, "Go on with", 1.0)
	build_check(page)

func add_column(parent: Control, title: String, ratio: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = ratio
	parent.add_child(column)
	Tools.make_title(column, title)
	return column

func build_start(page: Control) -> void:
	var bar := HFlowContainer.new()
	bar.add_theme_constant_override("h_separation", int(8 * EditorInterface.get_editor_scale()))
	page.add_child(bar)
	Tools.make_button(bar, "Play the game", "Play", EditorInterface.play_main_scene, "Starts it from the title, like F5.")
	Tools.make_button(bar, "New game", "Add", database._on_new_game_pressed,
			"Makes a character, a party and a first map, and starts the project with them.")
	Tools.make_button(bar, "New map", "Add", database._on_new_map_pressed, "A floor with light, ready to put people on it.")
	Tools.make_button(bar, "Import character", "Load", database._on_import_pressed, "Makes a character from a 3D model with animations.")
	Tools.make_button(bar, "Find anything", "Search", database.find_anything, "Every map and every file of the Database (Ctrl+P).")

func build_game(column: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	column.add_child(grid)
	title_edit = LineEdit.new()
	title_edit.placeholder_text = "The name of the game"
	title_edit.text_submitted.connect(func(_text: String): save_title())
	title_edit.focus_exited.connect(save_title)
	add_field(grid, "Title", title_edit, "What the title screen says.")
	for option in OPTIONS:
		var bar := HBoxContainer.new()
		bar.add_theme_constant_override("separation", 0)
		var button := Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.clip_text = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_constant_override("icon_max_width", int(18 * EditorInterface.get_editor_scale()))
		button.pressed.connect(_on_option_pressed.bind(option, button))
		bar.add_child(button)
		option_buttons.append(button)
		Tools.make_icon_button(bar, "ExternalLink", _on_option_opened.bind(option), "Open it")
		add_field(grid, option[0], bar, option[3])
	hour_number = SpinBox.new()
	hour_number.max_value = 24
	hour_number.step = 0.5
	hour_number.suffix = "h"
	hour_number.value_changed.connect(func(value: float): save_option(ProjectOptions.START_HOUR, value))
	add_field(grid, "Starts at", hour_number, "The time of the day in a new game.")

func add_field(grid: Control, title: String, field: Control, tooltip: String) -> void:
	var label := Label.new()
	label.text = title
	label.tooltip_text = tooltip
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.add_child(label)
	field.tooltip_text = tooltip
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(field)

func build_check(page: Control) -> void:
	var bar := HBoxContainer.new()
	page.add_child(bar)
	Tools.make_title(bar, "Problems")
	check_label = Label.new()
	check_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(check_label)
	Tools.make_button(bar, "Check the project", "StatusWarning", database.check_project, "Looks for mistakes in the saved maps and in the Database.")
	problem_tree = Tree.new()
	problem_tree.columns = 2
	problem_tree.hide_root = true
	problem_tree.custom_minimum_size.y = 180 * EditorInterface.get_editor_scale()
	problem_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	problem_tree.set_column_expand_ratio(0, 2)
	problem_tree.item_activated.connect(func(): database.go_to_problem(problem_tree.get_selected().get_metadata(0)))
	page.add_child(problem_tree)
	check_label.text = "Not checked yet."
	problem_tree.hide()

# --- What it shows ---
func refresh() -> void:
	is_filling = true
	if not title_edit.has_focus():
		title_edit.text = ProjectOptions.get_text(ProjectOptions.TITLE)
	hour_number.value = ProjectOptions.get_number(ProjectOptions.START_HOUR, 9.0)
	for i in OPTIONS.size():
		var path := ProjectOptions.get_text(OPTIONS[i][1])
		option_buttons[i].text = get_name_of(path) if path else "(the one of the demo)"
		option_buttons[i].icon = JRPGCatalog.get_type_icon(OPTIONS[i][2])
		option_buttons[i].modulate.a = 1.0 if path else 0.6
		option_buttons[i].get_parent().get_child(1).visible = path != ""
	fill_recent()
	is_filling = false

func fill_recent() -> void:
	for child in recent_box.get_children().slice(1):
		recent_box.remove_child(child)
		child.queue_free()
	var paths: PackedStringArray = database.get_recent()
	for path in paths:
		var button := Tools.make_button(recent_box, get_name_of(path), "", database.open_path.bind(path), path)
		button.flat = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.icon = JRPGCatalog.load_icon("map") if path.get_extension() == "tscn" else JRPGCatalog.get_type_icon(JRPGLibrary.get_class_of_file(path))
		button.add_theme_constant_override("icon_max_width", int(18 * EditorInterface.get_editor_scale()))
	if paths.is_empty():
		Tools.make_note(recent_box, "What you open will be here. The categories on the left have everything that the game is made of.")

func get_name_of(path: String) -> String:
	path = ResourceUID.ensure_path(path)
	if path.get_extension() != "tres" or not ResourceLoader.exists(path):
		return path.get_file().get_basename().capitalize()
	return JRPGCatalog.get_title(load(path))

func show_problems(problems: Array[Dictionary]) -> void:
	problem_tree.clear()
	var root := problem_tree.create_item()
	for problem in problems:
		var item := root.create_child()
		var is_error: bool = problem.severity == JRPGValidator.Severity.ERROR
		item.set_icon(0, get_theme_icon("StatusError" if is_error else "StatusWarning", "EditorIcons"))
		item.set_text(0, problem.text)
		item.set_text(1, problem.path.get_file() + (" / " + problem.node if problem.node else ""))
		item.set_tooltip_text(0, problem.text)
		item.set_metadata(0, problem)
	problem_tree.visible = not problems.is_empty()
	check_label.text = "Everything looks right." if problems.is_empty() else "%d found. Double-click one to go there." % problems.size()
	var color := "success_color" if problems.is_empty() else "warning_color"
	check_label.add_theme_color_override("font_color", get_theme_color(color, "Editor"))

# --- Changes ---
func save_option(option: String, value: Variant) -> void:
	if is_filling or ProjectSettings.get_setting(option) == value:
		return
	ProjectSettings.set_setting(option, value)
	ProjectSettings.save()

func save_title() -> void:
	save_option(ProjectOptions.TITLE, title_edit.text.strip_edges())

func _on_option_pressed(option: Array, button: Button) -> void:
	var entries: Array[Dictionary] = [{title = "(the one of the demo)", value = ""}]
	entries.append_array(Tools.get_scene_entries(option[2]) if option[2] == &"Map3D" else Tools.get_file_entries(option[2]))
	Tools.Picker.open(button, entries, func(path: String):
		save_option(option[1], path)
		refresh())

func _on_option_opened(option: Array) -> void:
	database.open_path(ResourceUID.ensure_path(ProjectOptions.get_text(option[1])))
