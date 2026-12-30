## The main screen "Database": everything the game is made of, by type.
##
## The categories come from [JRPGCatalog] and the list from the files of the project. The form is Godot's own
## inspector, arranged by [JRPGForms], so a class that someone adds to the catalog works at once.
@tool
extends HSplitContainer

const MomentEditor := preload("res://addons/godot_jrpg/editor/database/moment_editor.gd")
const FormationEditor := preload("res://addons/godot_jrpg/editor/database/formation_editor.gd")
const SkillBoardEditor := preload("res://addons/godot_jrpg/editor/skill_board/skill_board_editor.gd")
const WorldEditor := preload("res://addons/godot_jrpg/editor/world/world_editor.gd")
const PartyTalkEditor := preload("res://addons/godot_jrpg/editor/talk/party_talk_editor.gd")
const TestBattle := preload("res://addons/godot_jrpg/editor/battle_test/test_battle.gd")
const ModelView := preload("res://addons/godot_jrpg/editor/ui/model_view.gd")
const Home := preload("res://addons/godot_jrpg/editor/database/home.gd")
const BalancePage := preload("res://addons/godot_jrpg/editor/database/balance_page.gd")
const BalanceRunner := preload("res://addons/godot_jrpg/editor/database/balance_runner.gd")
const BattleReport := preload("res://addons/godot_jrpg/editor/database/battle_report.gd")
const TablePage := preload("res://addons/godot_jrpg/editor/database/table_page.gd")
const Tools := preload("res://addons/godot_jrpg/editor/ui/tools.gd")
## Where the new files go when there is nothing of that type yet.
const GAME_FOLDER := "res://game"
## What the editor remembers of this project.
const MEMORY := "godot_jrpg"
const MAX_RECENT := 8
## What the row of the page "Balance" has in the place of a tab.
const BALANCE := {is_balance = true}
const REPORT_TAB := 3

enum MenuAction {OPEN, DUPLICATE, USERS, FILE, PATH, DELETE}

## The categories, in groups. The metadata of each one is its tab, and the first is the page to start.
var tab_tree: Tree
var search: LineEdit
var resource_list: Tree
var inspector: EditorInspector
var home: Home
## The page with all the battles.
var balance: BalancePage
var runner: BalanceRunner
## The list of a category and the form of what is chosen in it.
var pages: HSplitContainer
## A category with all its numbers side by side.
var table: TablePage
var table_button: Button
## Shows the files of the framework in the current category.
var framework_check: CheckBox
var about_label: Label
var icon_rect: TextureRect
var name_label: Label
var path_label: Label
## What is wrong with the thing being edited.
var problem_label: Label
var hint: VBoxContainer
var hint_label: Label
var hint_button: Button
var formation: FormationEditor
var moments: MomentEditor
var report: BattleReport
## The parts of a battle.
var battle_tabs: TabContainer
## The form of a battle, in the last of its tabs.
var battle_inspector: EditorInspector
## It takes the place of the form of a [PartyTalkList].
var party_talks: PartyTalkEditor
## And this one of a [SkillBoard].
var skill_board: SkillBoardEditor
## And this one of a [WorldMap].
var world_map: WorldEditor
## Who or what is being edited, next to its form.
var model_view: ModelView
var new_button: Button
var duplicate_button: Button
var delete_button: Button
var save_button: Button
var battle_buttons: HBoxContainer
var level_box: SpinBox
var menu: PopupMenu

var tabs: Array[Dictionary] = JRPGCatalog.get_tabs()
var tab: Dictionary = tabs[0]
## The files of the current tab, in the order of the list.
var paths: PackedStringArray = []
## How many files of the framework the current category doesn't show.
var hidden_count: int = 0
## A hidden file that was opened from somewhere else, so it is in the list too.
var revealed: String = ""
## What goes after their names.
var notes: PackedStringArray = []
## The file that is chosen. A map has no [member current], because its scene is edited in the 3D screen.
var chosen: String = ""
var current: Resource
## The class of each file, and the maps. They are read again only when the files change.
var classes: Dictionary[String, StringName] = {}
var maps: PackedStringArray = []
## What was opened here, so changes are not lost when something else is selected.
var opened: Dictionary[String, Resource] = {}
## What the files of the resources that were edited here have. See [method get_text].
var saved_texts: Dictionary[String, String] = {}
var is_filling: bool = false

func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_anchors_preset(Control.PRESET_FULL_RECT)
	build()
	EditorInterface.get_resource_filesystem().filesystem_changed.connect(_on_filesystem_changed)
	EditorInterface.get_editor_undo_redo().history_changed.connect(_on_history_changed)
	# Undo and redo.
	EditorInterface.get_editor_undo_redo().version_changed.connect(_on_history_changed)
	visibility_changed.connect(_on_visibility_changed)

# --- Building it ---
func build() -> void:
	var scale := EditorInterface.get_editor_scale()
	tab_tree = Tree.new()
	tab_tree.hide_root = true
	tab_tree.select_mode = Tree.SELECT_ROW
	tab_tree.columns = 2
	tab_tree.set_column_expand(1, false)
	tab_tree.set_column_custom_minimum_width(1, int(34 * scale))
	tab_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_tree.add_theme_constant_override("item_margin", int(8 * scale))
	tab_tree.item_selected.connect(_on_tab_selected)
	add_child(tab_tree)
	fill_tabs()

	var right := MarginContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(right)
	home = Home.new()
	home.database = self
	right.add_child(home)
	runner = BalanceRunner.new()
	add_child(runner, false, Node.INTERNAL_MODE_BACK)
	balance = BalancePage.new()
	balance.database = self
	balance.runner = runner
	balance.hide()
	right.add_child(balance)
	table = TablePage.new()
	table.database = self
	table.hide()
	right.add_child(table)
	pages = HSplitContainer.new()
	pages.hide()
	right.add_child(pages)
	build_list()
	build_form()
	menu = PopupMenu.new()
	menu.id_pressed.connect(_on_menu_id_pressed)
	add_child(menu)
	split_offsets = [remember("split", 0)]
	pages.split_offsets = [remember("list_split", 0)]
	dragged.connect(func(offset: int): keep("split", offset))
	pages.dragged.connect(func(offset: int): keep("list_split", offset))

func fill_tabs() -> void:
	var scale := EditorInterface.get_editor_scale()
	var longest := 0.0
	var root := tab_tree.create_item()
	var first := root.create_child()
	first.set_text(0, "Home")
	first.set_icon(0, JRPGCatalog.load_icon("home"))
	first.set_metadata(0, {})
	var second := root.create_child()
	second.set_text(0, "Balance")
	second.set_tooltip_text(0, "How hard each battle is.")
	second.set_icon(0, JRPGCatalog.load_icon("balance"))
	second.set_icon_max_width(0, int(16 * scale))
	second.set_metadata(0, BALANCE)
	is_filling = true
	first.select(0)
	is_filling = false
	for group in JRPGCatalog.GROUPS:
		var header := root.create_child()
		header.set_text(0, group.title)
		header.set_custom_font(0, get_theme_font("bold", "EditorFonts"))
		header.set_custom_color(0, get_theme_color("disabled_font_color", "Editor"))
		header.set_selectable(0, false)
		header.set_selectable(1, false)
		for entry: Dictionary in group.tabs:
			var item := header.create_child()
			item.set_text(0, entry.title)
			longest = maxf(longest, get_text_width(tab_tree, entry.title))
			item.set_tooltip_text(0, entry.about)
			item.set_icon(0, JRPGCatalog.load_icon(entry.icon))
			item.set_icon_max_width(0, int(16 * scale))
			item.set_metadata(0, entry)
			item.set_custom_color(1, get_theme_color("disabled_font_color", "Editor"))
			item.set_text_alignment(1, HORIZONTAL_ALIGNMENT_RIGHT)

	# The names, their icons and margins, and the counts.
	tab_tree.custom_minimum_size.x = longest + 104 * scale

func get_text_width(tree: Tree, text: String) -> float:
	return tree.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tree.get_theme_font_size("font_size")).x

## The names take what they need, and the notes the rest. Only a long note is cut, like the enemies of a battle.
func fit_list() -> void:
	var scale := EditorInterface.get_editor_scale()
	var longest := 0.0
	var longest_note := 0.0
	for item in resource_list.get_root().get_children() if resource_list.get_root() else []:
		longest = maxf(longest, get_text_width(resource_list, item.get_text(0)))
		longest_note = maxf(longest_note, get_text_width(resource_list, item.get_text(1)))
	var room := resource_list.size.x - minf(longest_note + 28 * scale, resource_list.size.x * 0.4)
	resource_list.set_column_custom_minimum_width(0, int(minf(longest + 44 * scale, room)))

func build_list() -> void:
	var scale := EditorInterface.get_editor_scale()
	var middle := VBoxContainer.new()
	middle.custom_minimum_size.x = 250 * scale
	pages.add_child(middle)
	var tools := HBoxContainer.new()
	middle.add_child(tools)
	new_button = Tools.make_button(tools, "New", "Add", _on_new_pressed, "Ctrl+N")
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_child(space)
	duplicate_button = Tools.make_icon_button(tools, "Duplicate", _on_duplicate_pressed, "Duplicate it (Ctrl+D)")
	delete_button = Tools.make_icon_button(tools, "Remove", _on_delete_pressed, "Delete it (Delete)")
	search = LineEdit.new()
	search.clear_button_enabled = true
	search.right_icon = get_theme_icon("Search", "EditorIcons")
	search.tooltip_text = "Ctrl+F. To look in every category, use Ctrl+P."
	search.text_changed.connect(func(_text: String): fill_list())
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var search_bar := HBoxContainer.new()
	middle.add_child(search_bar)
	search_bar.add_child(search)
	table_button = Tools.make_button(search_bar, "Table", "GridContainer", open_table, "All of them side by side, to compare and change their numbers.")
	about_label = Tools.make_note(middle, "")
	resource_list = Tree.new()
	resource_list.columns = 2
	resource_list.hide_root = true
	resource_list.select_mode = Tree.SELECT_ROW
	resource_list.set_column_expand(0, false)
	resource_list.resized.connect(fit_list)
	resource_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	resource_list.hide_folding = true
	resource_list.allow_rmb_select = true
	resource_list.item_selected.connect(_on_resource_selected)
	resource_list.item_activated.connect(_on_resource_activated)
	resource_list.item_mouse_selected.connect(_on_list_clicked)
	resource_list.gui_input.connect(_on_list_gui_input)
	middle.add_child(resource_list)
	framework_check = make_framework_check(middle)

func make_framework_check(parent: Control) -> CheckBox:
	var check := CheckBox.new()
	check.tooltip_text = "The things that come with the framework, for every game. They can be chosen everywhere, also while they are hidden here."
	check.clip_text = true
	check.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	check.toggled.connect(show_framework)
	parent.add_child(check)
	return check

func build_form() -> void:
	var scale := EditorInterface.get_editor_scale()
	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.add_child(form)
	var bar := HBoxContainer.new()
	form.add_child(bar)
	icon_rect = TextureRect.new()
	icon_rect.custom_minimum_size = Vector2.ONE * 30 * scale
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bar.add_child(icon_rect)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_child(titles)
	name_label = Label.new()
	name_label.add_theme_font_override("font", get_theme_font("title", "EditorFonts"))
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	titles.add_child(name_label)
	path_label = Tools.make_note(form, "")
	path_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	path_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	path_label.add_theme_font_size_override("font_size", int(11 * scale))
	path_label.mouse_filter = Control.MOUSE_FILTER_PASS
	# In a row of its own, so the name of the battle has room.
	battle_buttons = HBoxContainer.new()
	form.add_child(battle_buttons)
	var level_label := Label.new()
	level_label.text = "Party level"
	battle_buttons.add_child(level_label)
	level_box = SpinBox.new()
	level_box.min_value = 1
	level_box.max_value = 99
	level_box.tooltip_text = "The level that the party will probably have in this battle."
	level_box.value_changed.connect(_on_level_changed)
	battle_buttons.add_child(level_box)
	Tools.make_button(battle_buttons, "Play", "PlayScene", _on_test_battle_pressed.bind(false), "Fights this battle with the starting party.")
	Tools.make_button(battle_buttons, "Simulate", "Reload", _on_test_battle_pressed.bind(true),
			"Plays it many times without a screen, only attacking and playing well, at this level and near it, and shows how hard it is. The game stays closed.")
	save_button = Tools.make_button(bar, "Save", "Save", save_all, "Saves everything that changed in the Database (Ctrl+S).")
	save_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	problem_label = Label.new()
	problem_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	problem_label.add_theme_color_override("font_color", get_theme_color("warning_color", "Editor"))
	form.add_child(problem_label)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	form.add_child(body)
	inspector = make_inspector()
	inspector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(inspector)
	model_view = ModelView.new()
	model_view.custom_minimum_size = Vector2(130, 200) * scale
	model_view.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	model_view.tooltip_text = "Drag it to turn it around."
	model_view.hide()
	body.add_child(model_view)
	formation = FormationEditor.new()
	formation.changed.connect(update_state)
	battle_tabs = TabContainer.new()
	battle_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(battle_tabs)
	battle_tabs.add_child(formation)
	moments = MomentEditor.new()
	moments.changed.connect(update_state)
	battle_tabs.add_child(moments)
	battle_inspector = make_inspector()
	battle_tabs.add_child(battle_inspector)
	battle_tabs.set_tab_title(0, "Places")
	battle_tabs.set_tab_title(1, "Moments")
	report = BattleReport.new()
	report.runner = runner
	var report_scroll := ScrollContainer.new()
	report_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	report.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	report_scroll.add_child(report)
	battle_tabs.add_child(report_scroll)
	battle_tabs.set_tab_title(2, "Settings")
	battle_tabs.set_tab_title(REPORT_TAB, "How hard")
	party_talks = PartyTalkEditor.new()
	party_talks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	party_talks.changed.connect(update_state)
	body.add_child(party_talks)
	skill_board = SkillBoardEditor.new()
	skill_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skill_board.changed.connect(update_state)
	body.add_child(skill_board)
	world_map = WorldEditor.new()
	world_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	world_map.changed.connect(update_state)
	body.add_child(world_map)
	hint = VBoxContainer.new()
	hint.alignment = BoxContainer.ALIGNMENT_CENTER
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(hint)
	hint_label = Tools.make_note(hint, "")
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_button = Tools.make_button(hint, "", "", _on_hint_pressed)
	hint_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

func make_inspector() -> EditorInspector:
	var made := EditorInspector.new()
	made.size_flags_vertical = Control.SIZE_EXPAND_FILL
	made.property_edited.connect(func(_property: String): update_state())
	made.resource_selected.connect(func(resource: Resource, _path: String): EditorInterface.edit_resource(resource))
	return made

# --- Memory ---
func remember(key: String, default: Variant) -> Variant:
	return EditorInterface.get_editor_settings().get_project_metadata(MEMORY, key, default)

func keep(key: String, value: Variant) -> void:
	EditorInterface.get_editor_settings().set_project_metadata(MEMORY, key, value)

## Whether the category shows the files of the framework. Each one remembers it.
func shows_framework(entry: Dictionary) -> bool:
	return remember("shows_framework", {}).get(entry.title, false)

func show_framework(is_shown: bool) -> void:
	var shown: Dictionary = remember("shows_framework", {}).duplicate()
	shown[tab.title] = is_shown
	keep("shows_framework", shown)
	revealed = ""
	read_files()
	if table.visible:
		table.fill()
		return
	fill_list()
	if not paths.has(chosen):
		select(paths[0] if paths else "")

func is_shown(path: String, entry: Dictionary) -> bool:
	return path == revealed or not JRPGLibrary.is_from_framework(path) or shows_framework(entry)

## The files that were opened last, without the ones that were deleted.
func get_recent() -> PackedStringArray:
	return Array(remember("recent", PackedStringArray())).filter(func(path: String): return FileAccess.file_exists(path))

func add_recent(path: String) -> void:
	var recent := Array(get_recent())
	recent.erase(path)
	recent.push_front(path)
	keep("recent", PackedStringArray(recent.slice(0, MAX_RECENT)))

# --- Categories ---
## Only one of them is seen at a time.
func show_page(page: Control) -> void:
	for other: Control in [home, balance, table, pages]:
		other.visible = other == page

func open_home() -> void:
	tab_tree.get_root().get_first_child().select(0)
	show_page(home)
	home.refresh()

func open_balance() -> void:
	is_filling = true
	tab_tree.get_root().get_child(1).select(0)
	is_filling = false
	show_page(balance)
	if classes.is_empty():
		read_files()
	balance.refresh()

## How hard this battle is.
func open_report(path: String) -> void:
	open_path(path)
	battle_tabs.current_tab = REPORT_TAB

## The current category as a table.
func open_table() -> void:
	show_page(table)
	select_tab_row()
	table.open(tab)

## [param path] is a file that has to be in the list, also when it is of the framework.
func open_tab(index: int, path: String = "") -> void:
	revealed = path
	tab = tabs[index]
	show_page(pages)
	table_button.visible = JRPGTables.has_table(tab.type)
	select_tab_row()
	new_button.text = "New %s" % tab.one
	about_label.text = tab.about
	search.placeholder_text = "Search in %s" % tab.title.to_lower()
	search.text = ""
	if classes.is_empty():
		read_files()
	fill_list()
	select(paths[0] if paths else "")

func select_tab_row() -> void:
	var item := tab_tree.get_root().get_first_child()
	while item:
		if item.get_metadata(0) == tab:
			is_filling = true
			item.select(0)
			tab_tree.scroll_to_item(item)
			is_filling = false
			return
		item = item.get_next_visible()

func get_tab_index(type: StringName) -> int:
	return tabs.find_custom(func(entry: Dictionary): return JRPGLibrary.is_subclass(type, entry.type))

## Shows the file, in the tab it belongs to.
func open_path(path: String) -> void:
	var index := get_tab_index(JRPGLibrary.get_class_of_scene(path) if path.get_extension() == "tscn" else JRPGLibrary.get_class_of_file(path))
	if index >= 0:
		open_tab(index, path)
		select(path)
		add_recent(path)
	elif ResourceLoader.exists(path) and path.get_extension() == "tres":
		EditorInterface.edit_resource(load(path))
	else:
		EditorInterface.select_file(path)

## Reads which files there are, and counts them.
func read_files() -> void:
	classes = JRPGLibrary.get_file_classes()
	maps = PackedStringArray(Array(JRPGLibrary.find_scenes(&"Map3D")).filter(func(path: String): return not path.begins_with("res://addons/godot_jrpg/nodes/")))
	var counts: Dictionary[int, int] = {}
	for path in classes:
		var index := get_tab_index(classes[path])
		if index >= 0 and is_shown(path, tabs[index]):
			counts[index] = counts.get(index, 0) + 1
	var item := tab_tree.get_root().get_first_child()
	while item:
		if item.get_metadata(0) and item.get_metadata(0) != BALANCE:
			var entry: Dictionary = item.get_metadata(0)
			var count: int = maps.size() if entry.has("is_scene") else counts.get(tabs.find(entry), 0)
			item.set_text(1, str(count) if count else "")
		item = item.get_next_visible()

func get_paths() -> PackedStringArray:
	hidden_count = 0
	if tab.has("is_scene"):
		return maps
	var found := classes.keys().filter(func(path: String): return JRPGLibrary.is_subclass(classes[path], tab.type) and (classes[path] == tab.type or not tab.has("is_exact")))
	var shown := found.filter(func(path: String): return is_shown(path, tab))
	hidden_count = found.size() - shown.size()
	return PackedStringArray(shown)

func update_framework_check(check: CheckBox) -> void:
	var is_on := shows_framework(tab) and not tab.has("is_scene")
	check.visible = is_on or hidden_count > 0
	check.set_pressed_no_signal(is_on)
	check.text = "Show the framework's" + (" (%d)" % hidden_count if hidden_count else "")

# --- List ---
## What the current category has with this text in its name, in order.
func get_entries(text: String) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for path in get_paths():
		var resource := get_resource(path) if not tab.has("is_scene") else null
		var title := JRPGCatalog.get_title(resource) if resource else path.get_file().get_basename().capitalize()
		if text == "" or title.containsn(text) or path.get_file().containsn(text):
			entries.append({path = path, title = title, resource = resource})
	# Things with the same name are told apart by their folders.
	var titles := entries.map(func(entry: Dictionary): return entry.title)
	for entry in entries:
		if titles.count(entry.title) > 1:
			entry.note = " - " + entry.path.get_base_dir().get_base_dir().get_file()
	entries.sort_custom(func(a: Dictionary, b: Dictionary): return JRPGLibrary.is_before(a.path, a.title, b.path, b.title))
	return entries

func fill_list() -> void:
	var entries := get_entries(search.text)
	var has_own := entries.any(func(entry: Dictionary): return not is_framework(entry.path))
	paths.clear()
	notes.clear()
	is_filling = true
	resource_list.clear()
	var root := resource_list.create_item()
	for entry in entries:
		paths.append(entry.path)
		notes.append(entry.get("note", ""))
		var item := root.create_child()
		item.set_text(0, entry.title + notes[-1])
		var icon := JRPGCatalog.get_icon(entry.resource) if entry.resource else null
		item.set_icon(0, icon if icon else JRPGCatalog.load_icon(tab.icon))
		item.set_icon_max_width(0, int(20 * EditorInterface.get_editor_scale()))
		item.set_tooltip_text(0, entry.path)
		if has_own and is_framework(entry.path):
			item.set_custom_color(0, Color(get_theme_color("font_color", "Tree"), 0.6))
		item.set_custom_color(1, get_theme_color("disabled_font_color", "Editor"))
		item.set_text_alignment(1, HORIZONTAL_ALIGNMENT_RIGHT)
	select_row(chosen)
	is_filling = false
	update_framework_check(framework_check)
	update_state()

func select_row(path: String) -> void:
	var index := paths.find(path)
	if index >= 0:
		var item := resource_list.get_root().get_child(index)
		item.select(0)
		resource_list.scroll_to_item(item)
	else:
		resource_list.deselect_all()

func get_resource(path: String) -> Resource:
	if not opened.has(path):
		opened[path] = ResourceLoader.load(path)
	return opened[path]

func select(path: String) -> void:
	chosen = path
	current = get_resource(path) if path and path.get_extension() == "tres" else null
	if current:
		read_saved_text(path)
	var is_battle := JRPGLibrary.is_a(current, &"BattleSettings")
	inspector.edit(current if not is_battle else null)
	battle_inspector.edit(current if is_battle else null)
	is_filling = true
	select_row(path)
	is_filling = false
	update_state()

## What the file has, to know later whether the resource changed.
func read_saved_text(path: String) -> void:
	if not saved_texts.has(path):
		# Not from the cache: something else in the editor could have changed that one.
		saved_texts[path] = get_text(ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE))

## Refreshes everything that depends on the values being edited.
func update_state() -> void:
	var has_talks := JRPGLibrary.is_a(current, &"PartyTalkList")
	party_talks.edit(current if has_talks else null)
	var has_board := JRPGLibrary.is_a(current, &"SkillBoard")
	skill_board.edit(current if has_board else null)
	var has_world := JRPGLibrary.is_a(current, &"WorldMap")
	world_map.edit(current if has_world else null)
	var is_battle := JRPGLibrary.is_a(current, &"BattleSettings")
	battle_buttons.visible = is_battle
	battle_tabs.visible = is_battle
	formation.edit(current if is_battle else null)
	moments.edit(current if is_battle else null)
	report.edit(current if is_battle else null)
	if is_battle:
		level_box.set_value_no_signal(current.get("expected_level"))
	inspector.visible = current != null and not is_battle and not has_talks and not has_board and not has_world
	show_model()
	show_header()
	show_hint()
	duplicate_button.disabled = current == null
	delete_button.disabled = chosen == ""
	var root := resource_list.get_root()
	for i in paths.size():
		var resource := get_resource(paths[i]) if not tab.has("is_scene") else null
		if resource:
			var item := root.get_child(i)
			item.set_text(0, JRPGCatalog.get_title(resource) + notes[i] + (" (*)" if is_edited(resource) else ""))
			item.set_text(1, JRPGCatalog.get_note(resource))
			item.set_tooltip_text(1, item.get_text(1))
	fit_list()
	var edited := get_edited().size()
	save_button.disabled = edited == 0
	save_button.text = "Save" if edited < 2 else "Save %d" % edited

func show_header() -> void:
	name_label.text = "" if chosen == "" else JRPGCatalog.get_title(current) + (" (*)" if is_edited(current) else "") if current else chosen.get_file().get_basename().capitalize()
	icon_rect.texture = JRPGCatalog.get_icon(current) if current else JRPGCatalog.load_icon(tab.icon)
	path_label.text = chosen + ("  -  it belongs to the addon, and an update replaces it" if chosen and is_framework(chosen) else "")
	path_label.tooltip_text = chosen
	var problems: Array[String] = []
	if current:
		var validator := JRPGValidator.new()
		validator.check_resource(current)
		for problem in validator.problems:
			problems.append(problem.text)
	problem_label.text = "\n".join(problems.slice(0, 3)) + ("\nand %d more" % (problems.size() - 3) if problems.size() > 3 else "")
	problem_label.visible = not problems.is_empty()

## Someone, or what they hold.
func show_model() -> void:
	var scene: PackedScene = null
	for property: String in ["visual", "model"]:
		if current and current.get(property) is PackedScene:
			scene = current.get(property)
	model_view.visible = scene != null and inspector.visible
	model_view.show_model(scene.resource_path if model_view.visible else "")

func show_hint() -> void:
	hint.visible = current == null
	if chosen:
		hint_label.text = "The people, the enemies and the chests of a map are edited in the 3D screen."
		hint_button.text = "Open the map"
	elif paths:
		hint_label.text = "Choose something from the list."
	else:
		var nothing := "Nothing has that name." if search.text else "Your game has none of its own yet."
		if hidden_count:
			nothing += "\nThe framework brings %s, which you can use already. The box below the list shows them." % JRPGCatalog.count(range(hidden_count), "file")
		hint_label.text = "%s\n\n%s" % [tab.about, nothing]
		hint_button.text = "New %s" % tab.one
	hint_button.visible = chosen != "" or paths.is_empty() and search.text == ""

## A window with every map and every file of the Database.
func find_anything() -> void:
	read_files()
	var entries: Array[Dictionary] = []
	for i in tabs.size():
		var found := maps if tabs[i].has("is_scene") else PackedStringArray(classes.keys().filter(func(path: String): return get_tab_index(classes[path]) == i))
		var own: Array[Dictionary] = []
		for path in found:
			var resource := get_resource(path) if path.get_extension() == "tres" else null
			own.append({title = JRPGCatalog.get_title(resource) if resource else path.get_file().get_basename().capitalize(), value = path,
					group = tabs[i].title, icon = JRPGCatalog.get_icon(resource) if resource else JRPGCatalog.load_icon(tabs[i].icon),
					note = JRPGCatalog.get_note(resource) if resource else "", tooltip = path})
		Tools.sort(own)
		entries.append_array(own)
	Tools.Picker.open(null, entries, open_path, "Search in the whole game")

# --- Files ---
## Whether the resource, or a part of it, is different from its file.
func is_edited(resource: Resource) -> bool:
	return saved_texts.has(resource.resource_path) and get_text(resource) != saved_texts[resource.resource_path]

## Everything that the file of the resource would have, to compare it.
func get_text(value: Variant, seen: Array[Resource] = []) -> String:
	if value is Resource:
		if not is_own_part(value) and not seen.is_empty():
			return value.resource_path
		if seen.has(value):
			return "#%d" % seen.find(value)
		seen.append(value)
		var text := ""
		for property in value.get_property_list():
			if property.usage & PROPERTY_USAGE_STORAGE and property.name != "resource_path":
				text += "%s=%s;" % [property.name, get_text(value.get(property.name), seen)]
		return "{%s}" % text
	if value is Array:
		return "[%s]" % ",".join(value.map(func(item: Variant): return get_text(item, seen)))
	if value is Dictionary:
		return "<%s>" % ",".join(value.keys().map(func(key: Variant): return get_text(key, seen) + ":" + get_text(value[key], seen)))
	return var_to_str(value)

func is_own_part(resource: Resource) -> bool:
	return JRPGLibrary.is_local(resource) and not resource is Script

func get_edited() -> Array[Resource]:
	var edited: Array[Resource] = []
	for path in opened:
		if opened[path] and is_edited(opened[path]):
			edited.append(opened[path])
	return edited

func save_all() -> void:
	for resource in get_edited():
		save(resource)
	update_state()
	if table.visible:
		table.update_values()

func save(resource: Resource) -> void:
	var error := ResourceSaver.save(resource)
	if error != OK:
		show_message("Can't save %s: %s" % [resource.resource_path, error_string(error)])
		return
	saved_texts[resource.resource_path] = get_text(resource)
	EditorInterface.get_resource_filesystem().update_file(resource.resource_path)

## Writes a new file and opens it.
func add(resource: Resource, path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var error := ResourceSaver.save(resource, path)
	if error != OK:
		show_message("Can't save %s: %s" % [path, error_string(error)])
		return
	resource.take_over_path(path)
	JRPGLibrary.name_parts(resource)
	opened[path] = resource
	saved_texts[path] = get_text(resource)
	EditorInterface.get_resource_filesystem().scan()
	search.text = ""
	revealed = path
	read_files()
	fill_list()
	select(path)
	add_recent(path)

## Next to the others of its type that don't belong to the addon, or in the folder of the game.
func get_new_folder() -> String:
	if current and paths.has(current.resource_path) and not is_framework(current.resource_path):
		return current.resource_path.get_base_dir()
	for path in paths:
		if not is_framework(path):
			return path.get_base_dir()
	return GAME_FOLDER.path_join(tab.folder)

## What an update of the addon would replace, the demo included.
func is_framework(path: String) -> bool:
	return JRPGLibrary.is_from_addon(path)

func create_new(type: StringName, title: String, folder: String, visual: String = "") -> void:
	var resource := JRPGLibrary.create_filled(type, title)
	if visual:
		JRPGProjectSetup.set_visual(resource, visual)
	add(resource, JRPGLibrary.get_free_path(folder, title))

func duplicate_current() -> void:
	var copy := JRPGLibrary.duplicate_resource(current)
	var property := JRPGLibrary.get_title_property(copy)
	var title := JRPGLibrary.get_title(current)
	if property:
		title += " copy"
		copy.set(property, title)
	add(copy, JRPGLibrary.get_free_path(get_new_folder(), title))

func delete_current() -> void:
	var path := chosen
	var error := OS.move_to_trash(ProjectSettings.globalize_path(path))
	if error != OK:
		show_message("Can't delete %s: %s" % [path, error_string(error)])
		return
	select("")
	opened.erase(path)
	saved_texts.erase(path)
	EditorInterface.get_resource_filesystem().scan()
	read_files()
	fill_list()
	select(paths[0] if paths else "")
	show_message("%s is in the trash of your computer." % path.get_file())

func show_message(text: String) -> void:
	EditorInterface.get_editor_toaster().push_toast(text, EditorToaster.SEVERITY_WARNING if text.begins_with("Can't") else EditorToaster.SEVERITY_INFO)

# --- Buttons ---
func _on_tab_selected() -> void:
	if is_filling:
		return
	var entry: Dictionary = tab_tree.get_selected().get_metadata(0)
	if entry.is_empty():
		open_home()
	elif entry == BALANCE:
		open_balance()
	else:
		var is_table := table.visible and JRPGTables.has_table(entry.type)
		open_tab(tabs.find(entry))
		if is_table:
			open_table()

func _on_resource_selected() -> void:
	if not is_filling:
		select(paths[resource_list.get_selected().get_index()])
		add_recent(chosen)

func _on_resource_activated() -> void:
	if tab.has("is_scene"):
		open_map(chosen)

func _on_hint_pressed() -> void:
	if chosen:
		open_map(chosen)
	else:
		_on_new_pressed()

func open_map(path: String) -> void:
	EditorInterface.open_scene_from_path(path)
	EditorInterface.set_main_screen_editor("3D")

func _on_list_clicked(_place: Vector2, button: int) -> void:
	if button != MOUSE_BUTTON_RIGHT:
		return
	menu.clear()
	menu.add_icon_item(get_theme_icon("ExternalLink", "EditorIcons"), "Open", MenuAction.OPEN)
	if current:
		menu.add_icon_item(get_theme_icon("Duplicate", "EditorIcons"), "Duplicate", MenuAction.DUPLICATE)
	menu.add_separator()
	menu.add_icon_item(get_theme_icon("Search", "EditorIcons"), "Where is it used?", MenuAction.USERS)
	menu.add_icon_item(get_theme_icon("Folder", "EditorIcons"), "Show the file", MenuAction.FILE)
	menu.add_icon_item(get_theme_icon("ActionCopy", "EditorIcons"), "Copy the path", MenuAction.PATH)
	menu.add_separator()
	menu.add_icon_item(get_theme_icon("Remove", "EditorIcons"), "Delete", MenuAction.DELETE)
	menu.popup(Rect2i(DisplayServer.mouse_get_position(), Vector2i.ZERO))

func _on_menu_id_pressed(id: int) -> void:
	match id:
		MenuAction.OPEN:
			if tab.has("is_scene"):
				open_map(chosen)
			else:
				EditorInterface.edit_resource(current)
		MenuAction.DUPLICATE: duplicate_current()
		MenuAction.USERS: show_users()
		MenuAction.FILE: EditorInterface.select_file(chosen)
		MenuAction.PATH: DisplayServer.clipboard_set(chosen)
		MenuAction.DELETE: _on_delete_pressed()

## The files that use the chosen one, to go to one of them.
func show_users() -> void:
	var entries: Array[Dictionary] = []
	for path in JRPGLibrary.find_users(chosen):
		var index := get_tab_index(JRPGLibrary.get_class_of_scene(path) if path.get_extension() == "tscn" else JRPGLibrary.get_class_of_file(path))
		entries.append({title = path.get_file().get_basename().capitalize(), value = path, tooltip = path,
				group = tabs[index].title if index >= 0 else "Others", icon = JRPGCatalog.load_icon(tabs[index].icon if index >= 0 else "event")})
	if entries:
		Tools.Picker.open(null, entries, open_path, "Who uses it")
	else:
		show_message("Nothing uses %s." % name_label.text)

func _on_list_gui_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	var is_control: bool = event.is_command_or_control_pressed()
	if event.keycode == KEY_DELETE and chosen:
		_on_delete_pressed()
	elif is_control and event.keycode == KEY_D and current:
		duplicate_current()
	else:
		return
	resource_list.accept_event()

func _shortcut_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo or not event.is_command_or_control_pressed() \
			or event.shift_pressed or event.alt_pressed:
		return
	if event.keycode == KEY_P:
		find_anything()
	elif event.keycode == KEY_F and (pages.visible or table.visible):
		var line := search if pages.visible else table.search
		line.grab_focus()
		line.select_all()
	elif event.keycode == KEY_N and pages.visible:
		_on_new_pressed()
	else:
		return
	get_viewport().set_input_as_handled()

## A window with a field for each entry of [param fields], from its title to its value or its [Control].
## [param action] gets the texts.
func ask(title: String, fields: Dictionary, action: Callable) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = title
	var form := GridContainer.new()
	form.columns = 2
	var edits: Array[LineEdit] = []
	for field: String in fields:
		var label := Label.new()
		label.text = field
		form.add_child(label)
		if fields[field] is Control:
			form.add_child(fields[field])
			continue
		var edit := LineEdit.new()
		edit.text = fields[field]
		edit.custom_minimum_size.x = 340 * EditorInterface.get_editor_scale()
		dialog.register_text_enter(edit)
		form.add_child(edit)
		edits.append(edit)
	dialog.add_child(form)
	dialog.confirmed.connect(func():
		action.callv(edits.map(func(edit: LineEdit): return edit.text.strip_edges()))
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	EditorInterface.popup_dialog_centered(dialog)
	edits[0].grab_focus()
	edits[0].select_all()

func _on_new_pressed() -> void:
	if tab.has("is_scene"):
		_on_new_map_pressed()
		return
	var types := JRPGLibrary.get_concrete_classes(tab.type)
	var fields := {"Name": "", "Folder": get_new_folder()}
	var choice: OptionButton = null
	if types.size() > 1:
		choice = OptionButton.new()
		for type in types:
			choice.add_item(JRPGLibrary.humanize(type))
		fields["Type"] = choice
	var look: OptionButton = null
	if JRPGLibrary.is_subclass(tab.type, &"Battler"):
		look = make_look_choice("skeleton_minion" if tab.type == &"Enemy" else "knight")
		fields["Looks like"] = look
	ask("New %s" % tab.one, fields, func(title: String, folder: String):
		create_new(types[choice.selected] if choice else types[0], title if title else "New", folder,
				look.get_selected_metadata() if look else ""))

func make_look_choice(model: String) -> OptionButton:
	return Tools.make_choice(Tools.get_scene_entries(&"CharacterVisual3D"), JRPGProjectSetup.DEMO + "characters/%s.tscn" % model)

func make_map_choice(look: int) -> OptionButton:
	var choice := OptionButton.new()
	for entry in JRPGProjectSetup.LOOKS:
		choice.add_item(entry.title)
	choice.select(look)
	return choice

func _on_new_map_pressed() -> void:
	var look := make_map_choice(JRPGProjectSetup.MEADOW)
	ask("New map", {"Name": "New map", "Folder": GAME_FOLDER.path_join("maps"), "Looks like": look}, func(title: String, folder: String):
		var path := JRPGProjectSetup.create_map(folder, title, look.selected)
		JRPGProjectSetup.use_world_of(path)
		open_scene(path))

func _on_new_game_pressed() -> void:
	var visual := make_look_choice("knight")
	var look := make_map_choice(0)
	ask("New game", {"Title": "My game", "First character": "Hero", "Looks like": visual, "First map": look, "Folder": GAME_FOLDER},
			func(title: String, hero: String, folder: String):
				open_scene(JRPGProjectSetup.create_game(folder, title, hero, visual.get_selected_metadata(), look.selected)))

func _on_import_pressed() -> void:
	var dialog := EditorFileDialog.new()
	dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	for extension: String in ["glb", "gltf", "fbx", "blend"]:
		dialog.add_filter("*." + extension, "3D models")
	dialog.file_selected.connect(func(path: String):
		dialog.queue_free()
		ask_character.call_deferred(path))
	dialog.canceled.connect(dialog.queue_free)
	EditorInterface.popup_dialog_centered(dialog, Vector2i(900, 600))

## Asks how to import a model, with everything already guessed.
func ask_character(model_path: String) -> void:
	var model := (load(model_path) as PackedScene).instantiate() as Node3D
	var animations := JRPGCharacterImport.get_animations(model)
	var names := JRPGCharacterImport.guess_names(animations)
	var height := SpinBox.new()
	height.step = 0.05
	height.suffix = "m"
	height.value = clampf(JRPGCharacterImport.get_height(model), 0.5, 20.0)
	model.free()
	var backwards := CheckBox.new()
	backwards.text = "The model looks backwards"
	var fields := {"Name": model_path.get_file().get_basename().capitalize(), "Folder": GAME_FOLDER.path_join("characters"),
			"Height": height, "": backwards}
	var choices: Dictionary[StringName, OptionButton] = {}
	for standard in JRPGCharacterImport.WORDS:
		var choice := OptionButton.new()
		choice.add_item("(none)")
		for animation in animations:
			choice.add_item(animation)
			if names.get(standard) == StringName(animation):
				choice.select(choice.item_count - 1)
		choices[standard] = choice
		fields["Animation: %s" % standard] = choice
	ask("Import character", fields, func(title: String, folder: String):
		var chosen: Dictionary[StringName, StringName] = {}
		for standard in choices:
			if choices[standard].selected > 0:
				chosen[standard] = choices[standard].text
		open_scene(JRPGCharacterImport.import(model_path, folder, title, height.value, chosen, backwards.button_pressed)))

func open_scene(path: String) -> void:
	# The editor can't open a scene that it doesn't know yet.
	var files := EditorInterface.get_resource_filesystem()
	files.scan()
	while files.is_scanning():
		await files.filesystem_changed
	if JRPGLibrary.get_class_of_scene(path) == &"Map3D":
		add_recent(path)
	EditorInterface.open_scene_from_path(path)
	EditorInterface.set_main_screen_editor("3D")

func check_project() -> void:
	# The check reads the files.
	save_all()
	open_home()
	home.show_problems(JRPGValidator.new().check_project())

func go_to_problem(problem: Dictionary) -> void:
	if problem.path.get_extension() != "tscn":
		open_path(problem.path)
		return
	open_map(problem.path)
	var root := EditorInterface.get_edited_scene_root()
	if problem.node and root and root.scene_file_path == problem.path and root.has_node(problem.node):
		EditorInterface.get_selection().clear()
		EditorInterface.get_selection().add_node(root.get_node(problem.node))

func _on_duplicate_pressed() -> void:
	duplicate_current()

func _on_delete_pressed() -> void:
	var users := JRPGLibrary.find_users(chosen)
	var dialog := ConfirmationDialog.new()
	dialog.title = "Delete %s?" % (JRPGLibrary.get_title(current) if current else chosen.get_file())
	dialog.ok_button_text = "Delete anyway" if users else "Delete"
	dialog.dialog_text = "%s goes to the trash." % chosen
	if users:
		dialog.dialog_text = "%d files use it and would break:\n\n%s\n\nChange them first, or delete it anyway." \
				% [users.size(), "\n".join(users.slice(0, 12)) + ("\n..." if users.size() > 12 else "")]
	dialog.confirmed.connect(func():
		delete_current()
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	EditorInterface.popup_dialog_centered(dialog)

func _on_test_battle_pressed(is_simulation: bool) -> void:
	# The battle reads the files, not what is here.
	save_all()
	if is_simulation:
		battle_tabs.current_tab = REPORT_TAB
		try_battles([current.resource_path], true)
		return
	TestBattle.write_request(current.resource_path, int(level_box.value))
	EditorInterface.play_custom_scene(TestBattle.SCENE)

## Plays the battles in the background. [param is_wide] tries other levels too.
func try_battles(battles: PackedStringArray, is_wide: bool) -> void:
	var requests: Array = []
	for path in battles:
		requests.append(JRPGBalance.make_request(get_resource(path), get_resource(path).get("expected_level")))
	try_requests(requests, is_wide)

## [param requests] are of [method JRPGBalance.make_request].
func try_requests(requests: Array, is_wide: bool) -> void:
	if runner.is_running():
		show_message("Can't start yet: other battles are being tried.")
		return
	# They read the files, not what is here.
	save_all()
	var possible := requests.filter(func(request: Dictionary): return JRPGBalance.get_problem(get_resource(request.path)) == "")
	var team_skills := classes.keys().filter(func(path: String): return JRPGLibrary.is_subclass(classes[path], &"TeamSkill"))
	runner.start(possible, is_wide, PackedStringArray(team_skills))

## [param battle] can be a list of random battles too.
func set_expected_level(battle: Resource, level: int) -> void:
	if battle == null or battle.get("expected_level") == level:
		return
	read_saved_text(battle.resource_path)
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action("Change the level of the party", UndoRedo.MERGE_ENDS, battle)
	undo_redo.add_do_property(battle, "expected_level", level)
	undo_redo.add_undo_property(battle, "expected_level", battle.get("expected_level"))
	undo_redo.commit_action()

func _on_level_changed(value: float) -> void:
	set_expected_level(current, int(value))

# --- Editor ---
func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		return
	read_files()
	if home.visible:
		home.refresh()
	elif balance.visible:
		balance.refresh()
	elif table.visible:
		table.fill()
	else:
		fill_list()

func _on_filesystem_changed() -> void:
	for path: String in opened.keys():
		if not FileAccess.file_exists(path):
			if chosen == path:
				select("")
			opened.erase(path)
			saved_texts.erase(path)
	classes.clear()
	if is_visible_in_tree():
		_on_visibility_changed()

func _on_history_changed() -> void:
	for object: Object in [current, EditorInterface.get_inspector().get_edited_object()]:
		if object is Resource:
			JRPGLibrary.name_parts(object)
	if not is_visible_in_tree() or home.visible:
		return
	if balance.visible:
		balance.refresh.call_deferred()
	elif table.visible:
		table.update_values()
	else:
		update_state()
