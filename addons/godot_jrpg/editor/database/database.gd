## The main screen "Database": everything the game is made of, by type.
##
## It has no screen for each type. The list comes from the files of the project and the form is Godot's own
## inspector, so a class that someone adds to [constant TABS] works at once.
@tool
extends HSplitContainer

const MomentEditor := preload("res://addons/godot_jrpg/editor/database/moment_editor.gd")
const FormationEditor := preload("res://addons/godot_jrpg/editor/database/formation_editor.gd")
const SkillBoardEditor := preload("res://addons/godot_jrpg/editor/skill_board/skill_board_editor.gd")
const PartyTalkEditor := preload("res://addons/godot_jrpg/editor/talk/party_talk_editor.gd")
const TestBattle := preload("res://addons/godot_jrpg/editor/battle_test/test_battle.gd")
const TABS: Array[Dictionary] = [
	{title = "Players", type = &"Player", folder = "actors"},
	{title = "Classes", type = &"PlayerClass", folder = "actors/classes"},
	{title = "Skill boards", type = &"SkillBoard", folder = "actors/boards"},
	{title = "Parties", type = &"Party", folder = "actors"},
	{title = "Enemies", type = &"Enemy", folder = "actors/enemies"},
	{title = "Battles", type = &"BattleSettings", folder = "battle"},
	{title = "Random battles", type = &"EncounterTable", folder = "battle"},
	{title = "Party orders", type = &"PartyOrder", folder = "battle/orders"},
	{title = "Orders of the game", type = &"PartyOrderList", folder = "battle/orders"},
	{title = "Quests", type = &"Quest", folder = "quests"},
	{title = "Skills", type = &"Skill", folder = "skills"},
	{title = "Items", type = &"Item", folder = "items"},
	{title = "Equipment", type = &"ItemEquippable", folder = "items"},
	{title = "Weapon types", type = &"WeaponType", folder = "items/types"},
	{title = "Recipes", type = &"Recipe", folder = "recipes"},
	{title = "Ingredient kinds", type = &"IngredientKind", folder = "items/kinds"},
	{title = "Shops", type = &"Shop", folder = "shops"},
	{title = "Status", type = &"Status", folder = "status"},
	{title = "Elements", type = &"Element", folder = "elements"},
	{title = "Speakers", type = &"SpeakerCast", folder = "dialogues"},
	{title = "Party talks", type = &"PartyTalkList", folder = "dialogues"},
	{title = "Music", type = &"Music", folder = "audio/music"},
	{title = "Sounds", type = &"SFX", folder = "audio/sounds"},
	{title = "Sounds of the game", type = &"SystemSounds", folder = "audio"},
	{title = "Shared events", type = &"CommandList", folder = "events"},
]
## Where the new files go when there is nothing of that type yet.
const GAME_FOLDER := "res://game"

var tab_list: ItemList
var search: LineEdit
var resource_list: ItemList
var inspector: EditorInspector
var path_label: Label
var message: Label
var hint: Label
var formation: FormationEditor
var moments: MomentEditor
## The parts of a battle.
var battle_tabs: TabContainer
## It takes the place of the form of a [PartyTalkList].
var party_talks: PartyTalkEditor
## And this one of a [SkillBoard].
var skill_board: SkillBoardEditor
## What "Check the project" found. It takes the place of the form.
var problem_tree: Tree
var duplicate_button: Button
var delete_button: Button
var save_button: Button
var battle_buttons: HBoxContainer
var level_box: SpinBox

var tab: Dictionary = TABS[0]
## The files of the current tab, in the order of the list.
var paths: PackedStringArray = []
## What goes after their names.
var notes: PackedStringArray = []
var current: Resource
## What was opened here, so changes are not lost when something else is selected.
var opened: Dictionary[String, Resource] = {}
## What the files of the resources that were edited here have. See [method get_text].
var saved_texts: Dictionary[String, String] = {}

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

func build() -> void:
	tab_list = ItemList.new()
	tab_list.custom_minimum_size.x = 130 * EditorInterface.get_editor_scale()
	for entry in TABS:
		tab_list.add_item(entry.title)
	tab_list.select(0)
	tab_list.item_selected.connect(_on_tab_selected)
	tab_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.add_child(tab_list)
	add_button(left, "Check the project", "StatusWarning", _on_check_pressed) \
			.tooltip_text = "Looks for mistakes in the saved maps and in the Database."
	add_button(left, "New map", "Add", _on_new_map_pressed)
	add_button(left, "New game", "Add", _on_new_game_pressed) \
			.tooltip_text = "Makes a character, a party and a first map, and starts the project with them."
	add_button(left, "Import character", "Load", _on_import_pressed) \
			.tooltip_text = "Makes a character from a 3D model with animations."
	add_child(left)

	var right := HSplitContainer.new()
	add_child(right)
	var middle := VBoxContainer.new()
	middle.custom_minimum_size.x = 260 * EditorInterface.get_editor_scale()
	right.add_child(middle)
	var tools := HBoxContainer.new()
	middle.add_child(tools)
	add_button(tools, "New", "Add", _on_new_pressed)
	duplicate_button = add_button(tools, "Duplicate", "Duplicate", _on_duplicate_pressed)
	delete_button = add_button(tools, "Delete", "Remove", _on_delete_pressed)
	search = LineEdit.new()
	search.placeholder_text = "Search"
	search.clear_button_enabled = true
	search.right_icon = get_theme_icon("Search", "EditorIcons")
	search.text_changed.connect(func(_text: String): fill_list())
	middle.add_child(search)
	resource_list = ItemList.new()
	resource_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	resource_list.fixed_icon_size = Vector2i.ONE * int(24 * EditorInterface.get_editor_scale())
	resource_list.item_selected.connect(_on_resource_selected)
	middle.add_child(resource_list)
	message = Label.new()
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.hide()
	middle.add_child(message)

	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(form)
	var bar := HBoxContainer.new()
	form.add_child(bar)
	path_label = Label.new()
	path_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	path_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bar.add_child(path_label)
	battle_buttons = HBoxContainer.new()
	bar.add_child(battle_buttons)
	var level_label := Label.new()
	level_label.text = "Party level"
	battle_buttons.add_child(level_label)
	level_box = SpinBox.new()
	level_box.min_value = 1
	level_box.max_value = 99
	battle_buttons.add_child(level_box)
	add_button(battle_buttons, "Play", "PlayScene", _on_test_battle_pressed.bind(false)) \
			.tooltip_text = "Fights this battle with the starting party."
	add_button(battle_buttons, "Simulate 200", "Reload", _on_test_battle_pressed.bind(true)) \
			.tooltip_text = "Plays it 200 times without a screen, with a party that attacks and uses skills without a plan, and shows how often it wins."
	save_button = add_button(bar, "Save", "Save", save_all)
	inspector = EditorInspector.new()
	inspector.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inspector.property_edited.connect(func(_property: String): update_state())
	inspector.resource_selected.connect(func(resource: Resource, _path: String): EditorInterface.edit_resource(resource))
	form.add_child(inspector)
	formation = FormationEditor.new()
	formation.changed.connect(update_state)
	battle_tabs = TabContainer.new()
	battle_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	battle_tabs.size_flags_stretch_ratio = 1.6
	form.add_child(battle_tabs)
	battle_tabs.add_child(formation)
	moments = MomentEditor.new()
	moments.changed.connect(update_state)
	battle_tabs.add_child(moments)
	battle_tabs.set_tab_title(0, "Places")
	battle_tabs.set_tab_title(1, "Moments")
	party_talks = PartyTalkEditor.new()
	party_talks.changed.connect(update_state)
	form.add_child(party_talks)
	skill_board = SkillBoardEditor.new()
	skill_board.changed.connect(update_state)
	form.add_child(skill_board)
	hint = Label.new()
	hint.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	form.add_child(hint)
	problem_tree = Tree.new()
	problem_tree.columns = 2
	problem_tree.hide_root = true
	problem_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	problem_tree.set_column_expand_ratio(0, 2)
	problem_tree.item_activated.connect(_on_problem_activated)
	problem_tree.hide()
	form.add_child(problem_tree)

func add_button(parent: Control, text: String, icon: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.icon = get_theme_icon(icon, "EditorIcons")
	button.pressed.connect(action)
	parent.add_child(button)
	return button

# --- List ---
func open_tab(index: int) -> void:
	tab = TABS[index]
	tab_list.select(index)
	search.text = ""
	fill_list()
	select(paths[0] if paths else "")

## Shows the file, in the tab it belongs to.
func open_path(path: String) -> void:
	var type := JRPGLibrary.get_class_of_file(path)
	for i in TABS.size():
		if JRPGLibrary.is_subclass(type, TABS[i].type):
			open_tab(i)
			select(path)
			return
	# It has no tab.
	if ResourceLoader.exists(path):
		EditorInterface.edit_resource(load(path))
	else:
		EditorInterface.select_file(path)

func fill_list() -> void:
	var entries: Array[Dictionary] = []
	for path in JRPGLibrary.find_resources(tab.type):
		var resource := get_resource(path)
		var title := JRPGLibrary.get_title(resource) if resource else path.get_file()
		if search.text == "" or title.containsn(search.text) or path.get_file().containsn(search.text):
			entries.append({path = path, title = title, icon = JRPGLibrary.get_icon(resource)})
	# Things with the same name are told apart by their folders.
	var titles := entries.map(func(entry: Dictionary): return entry.title)
	for entry in entries:
		if titles.count(entry.title) > 1:
			entry.note = " - " + entry.path.get_base_dir().get_base_dir().get_file()
	entries.sort_custom(func(a: Dictionary, b: Dictionary): return a.title.naturalnocasecmp_to(b.title) < 0)
	paths.clear()
	notes.clear()
	resource_list.clear()
	for entry in entries:
		paths.append(entry.path)
		notes.append(entry.get("note", ""))
		resource_list.add_item(entry.title, entry.icon if entry.icon else get_theme_icon("ResourcePreloader", "EditorIcons"))
		resource_list.set_item_tooltip(-1, entry.path)
	if current:
		resource_list.deselect_all()
		if paths.has(current.resource_path):
			resource_list.select(paths.find(current.resource_path))
	update_state()

func get_resource(path: String) -> Resource:
	if not opened.has(path):
		opened[path] = ResourceLoader.load(path)
	return opened[path]

func select(path: String) -> void:
	problem_tree.hide()
	current = get_resource(path) if path else null
	if current and not saved_texts.has(path):
		# Not from the cache: something else in the editor could have changed that one.
		saved_texts[path] = get_text(ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE))
	inspector.edit(current)
	if paths.has(path):
		resource_list.select(paths.find(path))
		resource_list.ensure_current_is_visible()
	update_state()

## Refreshes everything that depends on the values being edited.
func update_state() -> void:
	var has_talks := not problem_tree.visible and JRPGLibrary.is_a(current, &"PartyTalkList")
	party_talks.edit(current if has_talks else null)
	var has_board := not problem_tree.visible and JRPGLibrary.is_a(current, &"SkillBoard")
	skill_board.edit(current if has_board else null)
	inspector.visible = current != null and not problem_tree.visible and not has_talks and not has_board
	hint.visible = current == null and not problem_tree.visible
	hint.text = "Choose something on the left, or make a new one." if paths else "There are no %s yet." % tab.title.to_lower()
	if not problem_tree.visible:
		path_label.text = current.resource_path if current else ""
	duplicate_button.disabled = current == null
	delete_button.disabled = current == null
	battle_buttons.visible = not problem_tree.visible and JRPGLibrary.is_a(current, &"BattleSettings")
	battle_tabs.visible = battle_buttons.visible
	formation.edit(current if battle_buttons.visible else null)
	moments.edit(current if battle_buttons.visible else null)
	for i in paths.size():
		var resource := get_resource(paths[i])
		if resource:
			resource_list.set_item_text(i, JRPGLibrary.get_title(resource) + notes[i] + (" (*)" if is_edited(resource) else ""))
	save_button.disabled = get_edited().is_empty()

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
	opened[path] = resource
	saved_texts[path] = get_text(resource)
	show_message("")
	EditorInterface.get_resource_filesystem().scan()
	search.text = ""
	fill_list()
	select(path)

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
	return path.begins_with("res://addons/")

func create_new(type: StringName, title: String, folder: String) -> void:
	add(JRPGLibrary.create_filled(type, title), JRPGLibrary.get_free_path(folder, title))

func duplicate_current() -> void:
	var copy := JRPGLibrary.duplicate_resource(current)
	var property := JRPGLibrary.get_title_property(copy)
	var title := JRPGLibrary.get_title(current)
	if property:
		title += " copy"
		copy.set(property, title)
	add(copy, JRPGLibrary.get_free_path(get_new_folder(), title))

func delete_current() -> void:
	var path := current.resource_path
	var error := OS.move_to_trash(ProjectSettings.globalize_path(path))
	if error != OK:
		show_message("Can't delete %s: %s" % [path, error_string(error)])
		return
	opened.erase(path)
	saved_texts.erase(path)
	current = null
	EditorInterface.get_resource_filesystem().scan()
	fill_list()
	select(paths[0] if paths else "")
	show_message("%s is in the trash of your computer." % path.get_file())

func show_message(text: String) -> void:
	message.text = text
	message.visible = text != ""

# --- Buttons ---
func _on_tab_selected(index: int) -> void:
	open_tab(index)

func _on_resource_selected(index: int) -> void:
	select(paths[index])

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
	var types := JRPGLibrary.get_concrete_classes(tab.type)
	var fields := {"Name": "", "Folder": get_new_folder()}
	var choice: OptionButton = null
	if types.size() > 1:
		choice = OptionButton.new()
		for type in types:
			choice.add_item(JRPGLibrary.humanize(type))
		fields["Type"] = choice
	ask("New: %s" % tab.title, fields, func(title: String, folder: String):
		create_new(types[choice.selected] if choice else types[0], title if title else "New", folder))

func _on_new_map_pressed() -> void:
	ask("New map", {"Name": "New map", "Folder": GAME_FOLDER.path_join("maps")}, func(title: String, folder: String):
		open_scene(JRPGProjectSetup.create_map(folder, title)))

func _on_new_game_pressed() -> void:
	ask("New game", {"Title": "My game", "First character": "Hero", "Folder": GAME_FOLDER},
			func(title: String, hero: String, folder: String): open_scene(JRPGProjectSetup.create_game(folder, title, hero)))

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
	EditorInterface.open_scene_from_path(path)
	EditorInterface.set_main_screen_editor("3D")

func _on_check_pressed() -> void:
	# The check reads the files.
	save_all()
	show_problems(JRPGValidator.new().check_project())

func show_problems(problems: Array[Dictionary]) -> void:
	problem_tree.clear()
	problem_tree.show()
	var root := problem_tree.create_item()
	for problem in problems:
		var item := root.create_child()
		var is_error: bool = problem.severity == JRPGValidator.Severity.ERROR
		item.set_icon(0, get_theme_icon("StatusError" if is_error else "StatusWarning", "EditorIcons"))
		item.set_text(0, problem.text)
		item.set_text(1, problem.path.get_file() + (" / " + problem.node if problem.node else ""))
		item.set_tooltip_text(0, problem.text)
		item.set_metadata(0, problem)
	update_state()
	path_label.text = "Everything looks right." if problems.is_empty() else "Problems: %d. Double-click one to go there." % problems.size()

func _on_problem_activated() -> void:
	var problem: Dictionary = problem_tree.get_selected().get_metadata(0)
	if problem.path.get_extension() != "tscn":
		open_path(problem.path)
		return
	EditorInterface.open_scene_from_path(problem.path)
	EditorInterface.set_main_screen_editor("3D")
	var root := EditorInterface.get_edited_scene_root()
	if problem.node and root and root.scene_file_path == problem.path and root.has_node(problem.node):
		EditorInterface.get_selection().clear()
		EditorInterface.get_selection().add_node(root.get_node(problem.node))

func _on_duplicate_pressed() -> void:
	duplicate_current()

func _on_delete_pressed() -> void:
	var users := JRPGLibrary.find_users(current.resource_path)
	var dialog := ConfirmationDialog.new()
	dialog.title = "Delete %s?" % JRPGLibrary.get_title(current)
	dialog.ok_button_text = "Delete anyway" if users else "Delete"
	dialog.dialog_text = "%s goes to the trash." % current.resource_path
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
	TestBattle.write_request(current.resource_path, int(level_box.value), is_simulation)
	EditorInterface.play_custom_scene(TestBattle.SCENE)

# --- Editor ---
func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		fill_list()
		if current == null and paths:
			select(paths[0])

func _on_filesystem_changed() -> void:
	for path: String in opened.keys():
		if not FileAccess.file_exists(path):
			opened.erase(path)
			saved_texts.erase(path)
			if current and current.resource_path == path:
				select("")
	if is_visible_in_tree():
		fill_list()

func _on_history_changed() -> void:
	if is_visible_in_tree():
		update_state()
