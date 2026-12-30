## The commands of the event selected on the map, or of a shared [CommandList].
##
## The tree shows the commands and their branches, and the inspector next to it edits the selected one.
## Every change goes through [method change], so all of them can be undone.
@tool
extends VBoxContainer

## Asks for the dock to be shown.
signal attention_requested
signal target_changed(target: Object)

const Tools := preload("res://addons/godot_jrpg/editor/ui/tools.gd")
const TalkEditor := preload("res://addons/godot_jrpg/editor/talk/talk_editor.gd")
const SceneView := preload("res://addons/godot_jrpg/editor/scenes/scene_view.gd")
## The first ones are the most used. The others go after them.
const MENU_GROUPS: PackedStringArray = ["Talk", "Party", "Story", "Map", "Battle", "Characters", "Camera", "Screen and sound", "Flow"]
## To start an event that does nothing yet.
const FIRST_COMMANDS: Dictionary[StringName, String] = {
	&"CommandTalk": "Conversation", &"CommandShowMessage": "Message", &"CommandGive": "Give something", &"CommandStartBattle": "Battle",
	&"CommandChangeScene": "Go to a map",
}
## The values of the trigger and of what happens after, for each class of event that has them.
const TRIGGERS: Dictionary[int, String] = {0: "With the action button", 1: "When the player touches it", 2: "By itself, at once"}
const AFTERS: Dictionary[int, String] = {0: "every time", 1: "once", 2: "once, and it goes away"}
const COMMAND_SCRIPT := "res://addons/godot_jrpg/resources/events/commands/command.gd"

## The event, and a window to go to another one of the map.
var title_button: Button
## What there is to know about these commands, in a row of its own.
var notice: HBoxContainer
var title_label: Label
var trigger_options: OptionButton
var after_options: OptionButton
## What an event without commands shows in the place of the tree.
var empty_box: VBoxContainer
var empty_label: Label
## Every event of the map, when none is selected.
var map_events: ItemList
var menu: PopupMenu
var tree: Tree
var inspector: EditorInspector
## It takes the place of the inspector for a conversation and a question.
var talk_editor: TalkEditor
var add_button: Button
var tool_box: HBoxContainer
var up_button: Button
var down_button: Button
var duplicate_button: Button
var delete_button: Button
var copy_button: Button
var paste_button: Button
var local_button: Button
var body: HSplitContainer
var scene_button: Button
var commands_box: Control
## The same commands in time, with a preview. It takes the place of the tree, which still knows what is chosen.
var scene_view: SceneView
var placer: Object

## The [MapEvent3D] or the [CommandList] being edited.
var target: Object
var clipboard: Resource
var is_filling: bool = false

func _ready() -> void:
	custom_minimum_size.y = 240 * EditorInterface.get_editor_scale()
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	build()
	EditorInterface.get_selection().selection_changed.connect(_on_selection_changed)
	EditorInterface.get_editor_undo_redo().history_changed.connect(_on_history_changed)
	# Undo and redo.
	EditorInterface.get_editor_undo_redo().version_changed.connect(_on_history_changed)
	set_target(null)

func build() -> void:
	var bar := HBoxContainer.new()
	add_child(bar)
	title_button = Tools.make_button(bar, "", "", _on_title_pressed, "Go to another event of this map")
	title_button.add_theme_constant_override("icon_max_width", int(16 * EditorInterface.get_editor_scale()))
	trigger_options = make_options(bar, TRIGGERS, &"trigger", "What starts the commands.")
	after_options = make_options(bar, AFTERS, &"after", "What is left of the event after its commands.")
	add_button = Tools.make_button(bar, "Add command", "Add", _on_add_pressed, "Add a command after the chosen one (Insert)")
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(space)
	tool_box = HBoxContainer.new()
	bar.add_child(tool_box)
	up_button = Tools.make_icon_button(tool_box, "MoveUp", _on_move_pressed.bind(-1), "Move up (Alt+Up)")
	down_button = Tools.make_icon_button(tool_box, "MoveDown", _on_move_pressed.bind(1), "Move down (Alt+Down)")
	tool_box.add_child(VSeparator.new())
	duplicate_button = Tools.make_icon_button(tool_box, "Duplicate", _on_duplicate_pressed, "Duplicate (Ctrl+D)")
	copy_button = Tools.make_icon_button(tool_box, "ActionCopy", _on_copy_pressed, "Copy (Ctrl+C)")
	paste_button = Tools.make_icon_button(tool_box, "ActionPaste", _on_paste_pressed, "Paste (Ctrl+V)")
	delete_button = Tools.make_icon_button(tool_box, "Remove", _on_delete_pressed, "Delete (Delete)")
	tool_box.add_child(VSeparator.new())
	scene_button = Button.new()
	scene_button.text = "Scene"
	scene_button.toggle_mode = true
	scene_button.icon = get_theme_icon("Animation", "EditorIcons")
	scene_button.tooltip_text = "Shows the commands in time, with a preview of the cameras and the characters."
	scene_button.toggled.connect(func(_is_on: bool): refresh())
	tool_box.add_child(scene_button)
	notice = HBoxContainer.new()
	add_child(notice)
	title_label = Label.new()
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.mouse_filter = Control.MOUSE_FILTER_PASS
	notice.add_child(title_label)
	local_button = Tools.make_button(notice, "Change it only here", "", _on_local_pressed, "Makes a copy of the commands for this event.")
	map_events = ItemList.new()
	map_events.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_events.max_columns = 0
	map_events.same_column_width = true
	map_events.fixed_column_width = int(190 * EditorInterface.get_editor_scale())
	map_events.fixed_icon_size = Vector2i.ONE * int(18 * EditorInterface.get_editor_scale())
	map_events.item_selected.connect(func(index: int): select_event.call_deferred(map_events.get_item_metadata(index)))
	add_child(map_events)
	menu = PopupMenu.new()
	menu.id_pressed.connect(func(id: int): get_actions()[id].button.pressed.emit())
	add_child(menu)
	body = HSplitContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(body)
	tree = Tree.new()
	tree.hide_root = true
	tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree.item_selected.connect(_on_item_selected)
	tree.set_drag_forwarding(get_drag_row, can_drop_row, drop_row)
	tree.gui_input.connect(_on_tree_gui_input)
	tree.allow_rmb_select = true
	tree.item_mouse_selected.connect(_on_tree_clicked)
	tree.empty_clicked.connect(_on_tree_clicked)
	# A split has two sides: the commands, and the one that is chosen.
	var scenes_box := HBoxContainer.new()
	scenes_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scenes_box.size_flags_stretch_ratio = 1.6
	body.add_child(scenes_box)
	commands_box = scenes_box
	scenes_box.add_child(tree)
	build_empty_box(scenes_box)
	scene_view = SceneView.new()
	scene_view.placer = placer
	scene_view.size_flags_stretch_ratio = 3.0
	scene_view.hide()
	scene_view.picked.connect(select)
	scene_view.opened.connect(_on_scene_opened)
	scene_view.closed.connect(_on_scene_closed)
	scene_view.insert_wanted.connect(_on_insert_wanted)
	scene_view.order_changed.connect(_on_order_changed)
	scenes_box.add_child(scene_view)
	inspector = EditorInspector.new()
	inspector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspector.property_edited.connect(_on_property_edited)
	inspector.resource_selected.connect(func(resource: Resource, _path: String): EditorInterface.edit_resource(resource))
	body.add_child(inspector)
	talk_editor = TalkEditor.new()
	talk_editor.hide()
	talk_editor.question_wanted.connect(_on_question_wanted)
	body.add_child(talk_editor)

## What an event without commands offers.
func build_empty_box(parent: Control) -> void:
	empty_box = VBoxContainer.new()
	empty_box.alignment = BoxContainer.ALIGNMENT_CENTER
	empty_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(empty_box)
	empty_label = Tools.make_note(empty_box, "")
	empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bar := HFlowContainer.new()
	bar.alignment = FlowContainer.ALIGNMENT_CENTER
	empty_box.add_child(bar)
	for type in FIRST_COMMANDS:
		var button := Tools.make_button(bar, FIRST_COMMANDS[type], "", add_command.bind(type))
		button.icon = JRPGCatalog.get_command_icon(JRPGLibrary.create(type))
		button.add_theme_constant_override("icon_max_width", int(16 * EditorInterface.get_editor_scale()))
	Tools.make_button(bar, "Anything else...", "", _on_add_pressed)

func make_options(parent: Control, titles: Dictionary[int, String], property: StringName, tooltip: String) -> OptionButton:
	var options := OptionButton.new()
	options.tooltip_text = tooltip
	for value in titles:
		options.add_item(titles[value], value)
	options.item_selected.connect(func(index: int): change_option(property, options.get_item_id(index)))
	parent.add_child(options)
	return options

# --- What is being edited ---
func set_target(object: Object) -> void:
	target = object
	edit_command(null)
	refresh()
	# The first one is usually what they say.
	if target and tree.get_root() and tree.get_root().get_child_count():
		tree.get_root().get_child(0).select(0)
	target_changed.emit(target)

## Shows the form of a command, or nothing.
func edit_command(command: Object) -> void:
	var is_talk := JRPGLibrary.is_a(command, &"CommandTalk") or JRPGLibrary.is_a(command, &"CommandShowChoices")
	if is_talk:
		inspector.edit(null)
		talk_editor.edit(command, target, get_speaker())
	else:
		talk_editor.edit(null)
		inspector.edit(command)
	inspector.visible = not is_talk
	talk_editor.visible = is_talk
	# Words need more room.
	commands_box.size_flags_stretch_ratio = (1.4 if is_talk else 2.6) if is_scene() else 0.7 if is_talk else 1.6

## Whether the commands are seen in time.
func is_scene() -> bool:
	return scene_button.button_pressed and target is Node3D

func show_scene() -> void:
	scene_button.disabled = not target is Node3D
	var is_empty := target != null and not is_foreign() and get_commands(get_root_place()).is_empty() and not is_scene()
	empty_box.visible = is_empty
	tree.visible = not is_scene() and not is_empty
	# Without a command there is nothing to edit at the right.
	inspector.visible = inspector.visible and not is_empty
	scene_view.visible = is_scene()
	if is_scene():
		var row := get_selected()
		var place: Dictionary = row.place if row else get_root_place()
		scene_view.edit(target, get_commands(place), row.get("command"), not is_foreign(), not is_same_place(place, get_root_place()))
	else:
		scene_view.forget()

## The name of a person in the conversations, if it is them who talk.
func get_speaker() -> String:
	return String(target.name) if target is Node and JRPGLibrary.is_a(target, &"NPC3D") else ""

func get_root_list() -> Resource:
	if not is_instance_valid(target):
		return null
	return target.get("commands") if target is Node else target

## The commands that come with the scene of an instanced event belong to every map that uses it.
func is_foreign() -> bool:
	var list := get_root_list()
	if not target is Node or list == null or not list.resource_path.contains("::"):
		return false
	var root := EditorInterface.get_edited_scene_root()
	return root != null and list.resource_path.get_slice("::", 0) != root.scene_file_path

## The names of the events of this map with the same commands, because one is a copy of the other.
func get_sharers() -> PackedStringArray:
	var names: PackedStringArray = []
	var list := get_root_list()
	if target is Node and list and JRPGLibrary.is_local(list) and target.is_inside_tree():
		for node in EditorInterface.get_edited_scene_root().find_children("*", "Area3D", true, false):
			if node != target and JRPGLibrary.is_a(node, &"MapEvent3D") and node.get("commands") == list:
				names.append(node.name)
	return names

## Chests, exits, enemies... already do something without commands.
func has_own_action() -> bool:
	return target is Node and JRPGLibrary.get_class_of(target) not in [&"MapEvent3D", &"NPC3D"]

## A place in the tree: the list that is in [param owner], or the target itself without an owner.
func get_list(place: Dictionary) -> Resource:
	return place.owner.get(place.property) if place.owner else target as Resource

func get_commands(place: Dictionary) -> Array:
	var list := get_list(place)
	return (list.get("commands") as Array).duplicate() if list else []

func get_root_place() -> Dictionary:
	return {owner = target, property = "commands"} if target is Node else {owner = null, property = ""}

# --- Changes ---
## Sets the commands of some places in one step that can be undone.
func change(title: String, changes: Array[Dictionary], markers: Array = []) -> void:
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action(title, UndoRedo.MERGE_DISABLE, target)
	for marker: Marker3D in markers:
		scene_view.add_marker(undo_redo, marker, JRPGScenes.SHOTS)
	for entry in changes:
		var commands := Array(entry.commands, TYPE_OBJECT, &"Resource", load(COMMAND_SCRIPT))
		var list := get_list(entry.place)
		if list:
			undo_redo.add_do_property(list, "commands", commands)
			undo_redo.add_undo_property(list, "commands", list.get("commands"))
		else:
			list = JRPGLibrary.create(&"CommandList")
			list.set("commands", commands)
			undo_redo.add_do_property(entry.place.owner, entry.place.property, list)
			undo_redo.add_undo_property(entry.place.owner, entry.place.property, null)
	undo_redo.commit_action()
	refresh()

func insert(place: Dictionary, index: int, command: Resource) -> void:
	var commands := get_commands(place)
	commands.insert(clampi(index, 0, commands.size()), command)
	change("Add a command", [{place = place, commands = commands}])
	select(command)

## After everything else.
func append(commands: Array) -> void:
	var place := get_root_place()
	if is_foreign():
		_on_local_pressed()
	change("Add commands", [{place = place, commands = get_commands(place) + commands}])
	select(commands[-1])

func remove(place: Dictionary, index: int) -> void:
	var commands := get_commands(place)
	commands.remove_at(index)
	edit_command(null)
	change("Delete a command", [{place = place, commands = commands}])
	if commands:
		select(commands[mini(index, commands.size() - 1)])

func move(from: Dictionary, index: int, to: Dictionary, to_index: int) -> void:
	var source := get_commands(from)
	var command: Resource = source[index]
	if is_same_place(from, to):
		source.remove_at(index)
		source.insert(clampi(to_index - 1 if to_index > index else to_index, 0, source.size()), command)
		change("Move a command", [{place = from, commands = source}])
	else:
		source.remove_at(index)
		var goal := get_commands(to)
		goal.insert(clampi(to_index, 0, goal.size()), command)
		change("Move a command", [{place = from, commands = source}, {place = to, commands = goal}])
	select(command)

func is_same_place(a: Dictionary, b: Dictionary) -> bool:
	return a.owner == b.owner and a.property == b.property

## Makes a command that is ready to be filled in.
func make_command(type: StringName) -> Resource:
	var command := JRPGLibrary.create(type)
	if type == &"CommandIf":
		command.set("condition", JRPGLibrary.create(&"ConditionSwitch"))
	elif type == &"CommandTalk":
		command.set("lines", JRPGTalk.make_lines([JRPGTalk.make_line(get_speaker())]))
	elif type == &"CommandShowChoices":
		command.set("speaker", get_speaker())
		var choices: Array = []
		for text: String in ["Yes", "No"]:
			var choice := JRPGLibrary.create(&"Choice")
			choice.set("text", text)
			choices.append(choice)
		command.set("choices", Array(choices, TYPE_OBJECT, &"Resource", JRPGLibrary.get_script_of(&"Choice")))
	return command

func change_option(property: StringName, value: int) -> void:
	if is_filling:
		return
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action("Change when it happens", UndoRedo.MERGE_DISABLE, target)
	undo_redo.add_do_property(target, property, value)
	undo_redo.add_undo_property(target, property, target.get(property))
	undo_redo.commit_action()

# --- The events of the map ---
func get_map_events() -> Array[Node]:
	var root := EditorInterface.get_edited_scene_root()
	if not JRPGLibrary.is_a(root, &"Map3D"):
		return []
	return root.find_children("*", "Area3D", true, false).filter(func(node: Node): return JRPGLibrary.is_a(node, &"MapEvent3D"))

func select_event(event: Node) -> void:
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(event)

func _on_title_pressed() -> void:
	var entries: Array[Dictionary] = []
	for event in get_map_events():
		entries.append({title = String(event.name), value = event, icon = JRPGCatalog.get_event_icon(event),
				note = JRPGForms.to_sentence(JRPGLibrary.humanize(String(JRPGLibrary.get_class_of(event)).trim_suffix("3D")))})
	Tools.sort(entries)
	Tools.Picker.open(title_button, entries, select_event, "Search in the events of the map")

func fill_map_events() -> void:
	map_events.clear()
	for event in get_map_events():
		map_events.add_item(event.name, JRPGCatalog.get_event_icon(event))
		map_events.set_item_metadata(-1, event)

func show_title() -> void:
	var is_event := target is Node
	title_button.visible = target != null
	title_button.disabled = not is_event
	if target:
		title_button.text = String(target.name) if is_event else "Scene of %s" % JRPGCatalog.get_title(load(target.resource_path.get_slice("::", 0))) \
				if target.resource_path.contains("::") else JRPGLibrary.get_title(target)
		title_button.icon = JRPGCatalog.get_event_icon(target)
	is_filling = true
	trigger_options.visible = is_event
	after_options.visible = is_event
	if is_event:
		trigger_options.select(trigger_options.get_item_index(target.get("trigger")))
		after_options.select(after_options.get_item_index(target.get("after")))
	is_filling = false

# --- Tree ---
func refresh() -> void:
	if not is_instance_valid(target):
		target = null
	var selected: Object = null
	if tree.get_selected():
		selected = tree.get_selected().get_metadata(0).command
	tree.clear()
	var foreign := is_foreign()
	body.visible = target != null
	var sharers := get_sharers() if not foreign else PackedStringArray()
	local_button.visible = foreign or not sharers.is_empty()
	show_title()
	map_events.visible = target == null
	add_button.visible = target != null
	tool_box.visible = target != null
	if target == null:
		fill_map_events()
		title_label.text = "Choose an event, here or on the map, to edit what it does." if map_events.item_count \
				else "This map has no events yet. \"Add event\", above the 3D view, puts the first one." if JRPGLibrary.is_a(EditorInterface.get_edited_scene_root(), &"Map3D") \
				else "Open a map to edit its events."
	if target:
		title_label.text = "These commands come from %s" % get_root_list().resource_path.get_file().get_slice("::", 0) if foreign \
				else "%s has the same commands, and changes with this one" % ", ".join(sharers) if sharers else ""
		var root := tree.create_item()
		root.set_metadata(0, {place = get_root_place(), index = -1, command = null})
		add_rows(root, get_root_place())
		empty_label.text = "What it does is in the inspector. It can also run commands:" if has_own_action() else "Nothing happens yet. Start with:"
	title_label.tooltip_text = title_label.text
	notice.visible = title_label.text != ""
	if selected and find_row(selected):
		select(selected)
		talk_editor.refresh()
	elif selected:
		# It was undone, and could be freed.
		edit_command(null)
	update_buttons()
	show_scene()

func add_rows(parent: TreeItem, place: Dictionary) -> void:
	var commands := get_commands(place)
	for i in commands.size():
		var command: Resource = commands[i]
		var item := parent.create_child()
		item.set_text(0, JRPGLibrary.describe(command))
		item.set_icon(0, JRPGCatalog.get_command_icon(command))
		item.set_icon_max_width(0, int(16 * EditorInterface.get_editor_scale()))
		item.set_tooltip_text(0, String(JRPGLibrary.get_class_of(command)))
		item.set_metadata(0, {place = place, index = i, command = command})
		if JRPGLibrary.get_class_of(command) == &"CommandComment":
			item.set_custom_color(0, get_theme_color("disabled_font_color", "Editor"))
		for branch in JRPGLibrary.get_branches(command):
			var header := item.create_child()
			header.set_text(0, branch.title + ":")
			header.set_custom_color(0, get_theme_color("accent_color", "Editor"))
			var branch_place := {owner = branch.owner, property = branch.property}
			header.set_metadata(0, {place = branch_place, index = -1, command = null})
			add_rows(header, branch_place)

func find_row(command: Object, from: TreeItem = tree.get_root()) -> TreeItem:
	if from == null or from.get_metadata(0).command == command:
		return from
	for child in from.get_children():
		var found := find_row(command, child)
		if found:
			return found
	return null

func select(command: Object) -> void:
	var item := find_row(command) if command else null
	if item and item != tree.get_root():
		item.select(0)
		tree.scroll_to_item(item)

## The selected row, or an empty dictionary.
func get_selected() -> Dictionary:
	return tree.get_selected().get_metadata(0) if tree.get_selected() else {}

func update_buttons() -> void:
	var row := get_selected()
	var is_command: bool = not row.is_empty() and row.index >= 0 and not is_foreign()
	var can_add := target != null and not is_foreign()
	add_button.disabled = not can_add
	paste_button.disabled = not can_add or clipboard == null
	delete_button.disabled = not is_command
	duplicate_button.disabled = not is_command or row.command == null
	up_button.disabled = not is_command or row.index == 0
	down_button.disabled = not is_command or row.index >= get_commands(row.place).size() - 1
	# Copying changes nothing, so it also works with the commands of another scene.
	copy_button.disabled = row.is_empty() or row.command == null

## After the selected command, at the end of the selected branch, or at the end of everything.
func get_insert_point() -> Dictionary:
	var row := get_selected()
	if row.is_empty():
		row = {place = get_root_place(), index = -1}
	return {place = row.place, index = row.index + 1 if row.index >= 0 else get_commands(row.place).size()}

# --- Menu ---
## Every command, in the groups of [constant MENU_GROUPS].
func get_command_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for type in JRPGLibrary.get_concrete_classes(&"Command"):
		var script := JRPGLibrary.get_script_of(type)
		var path: Variant = JRPGLibrary.get_constant(script, "EDITOR_MENU")
		# An empty one is for a command that the game runs by itself.
		if path is String and path == "":
			continue
		if path == null:
			path = "Other/" + JRPGLibrary.humanize(String(type).trim_prefix("Command"))
		var group: String = path.get_slice("/", 0)
		var order := MENU_GROUPS.find(group)
		entries.append({title = path.get_slice("/", 1), group = group, value = type, tooltip = JRPGCatalog.get_about(script),
				icon = JRPGCatalog.load_icon(JRPGCatalog.COMMAND_ICONS.get(group, "event")), order = order if order >= 0 else MENU_GROUPS.size()})
	entries.sort_custom(func(a: Dictionary, b: Dictionary): return a.order < b.order if a.order != b.order else a.title < b.title)
	return entries

func add_command(type: StringName) -> void:
	var point := get_insert_point()
	insert(point.place, point.index, make_command(type))

func _on_add_pressed() -> void:
	Tools.Picker.open(add_button, get_command_entries(), add_command, "What happens? Write a part of it")

## What can be done with the chosen command, for the menu of the right button.
func get_actions() -> Array[Dictionary]:
	return [
		{title = "Add after it...", button = add_button}, {title = "Duplicate", button = duplicate_button},
		{title = "Copy", button = copy_button}, {title = "Paste after it", button = paste_button},
		{title = "Move up", button = up_button}, {title = "Move down", button = down_button}, {title = "Delete", button = delete_button},
	]

func _on_tree_clicked(_place: Vector2, mouse_button: int) -> void:
	if mouse_button != MOUSE_BUTTON_RIGHT:
		return
	menu.clear()
	var actions := get_actions()
	for i in actions.size():
		menu.add_icon_item(actions[i].button.icon, actions[i].title, i)
		menu.set_item_disabled(i, actions[i].button.disabled)
	menu.popup(Rect2i(DisplayServer.mouse_get_position(), Vector2i.ZERO))

# --- Dragging ---
func get_drag_row(_position: Vector2) -> Variant:
	var row := get_selected()
	if row.is_empty() or row.index < 0 or is_foreign():
		return null
	var preview := Label.new()
	preview.text = tree.get_selected().get_text(0)
	tree.set_drag_preview(preview)
	tree.drop_mode_flags = Tree.DROP_MODE_INBETWEEN | Tree.DROP_MODE_ON_ITEM
	return {godot_jrpg_command = row}

func can_drop_row(at: Vector2, data: Variant) -> bool:
	if not data is Dictionary or not data.has("godot_jrpg_command"):
		return false
	# Not inside itself.
	var item := tree.get_item_at_position(at)
	while item:
		if item.get_metadata(0).command == data.godot_jrpg_command.command:
			return false
		item = item.get_parent()
	return true

func drop_row(at: Vector2, data: Variant) -> void:
	var from: Dictionary = data.godot_jrpg_command
	var item := tree.get_item_at_position(at)
	if item == null:
		var root := get_root_place()
		move(from.place, from.index, root, get_commands(root).size())
		return
	var row: Dictionary = item.get_metadata(0)
	if row.index < 0:
		move(from.place, from.index, row.place, 0)
	else:
		move(from.place, from.index, row.place, row.index if tree.get_drop_section_at_position(at) < 0 else row.index + 1)

## The button that a key presses in the tree, or null.
func get_shortcut_button(event: InputEventKey) -> Button:
	if event.is_command_or_control_pressed():
		match event.keycode:
			KEY_C: return copy_button
			KEY_V: return paste_button
			KEY_D: return duplicate_button
	elif event.alt_pressed:
		match event.keycode:
			KEY_UP: return up_button
			KEY_DOWN: return down_button
	elif event.keycode == KEY_INSERT:
		return add_button
	elif event.keycode == KEY_DELETE:
		return delete_button
	return null

# --- Signals ---
func _on_selection_changed() -> void:
	var nodes := EditorInterface.get_selection().get_selected_nodes()
	if nodes.size() == 1 and JRPGLibrary.is_a(nodes[0], &"MapEvent3D"):
		set_target(nodes[0])
		attention_requested.emit()
	elif not is_instance_valid(target) or target is Node:
		set_target(null)

func _on_history_changed() -> void:
	refresh()

func _on_item_selected() -> void:
	edit_command(get_selected().command if not is_foreign() else null)
	update_buttons()
	show_scene()

func _on_property_edited(_property: String) -> void:
	if target is Node:
		EditorInterface.mark_scene_as_unsaved()
	refresh()

## The first branch of a command that has them.
func _on_scene_opened(command: Resource) -> void:
	var item := find_row(command)
	if item and item.get_child_count():
		item.get_first_child().select(0)

func _on_scene_closed() -> void:
	var item := tree.get_selected()
	while item and item.get_metadata(0).index >= 0:
		item = item.get_parent()
	if item and item != tree.get_root():
		item.get_parent().select(0)

## After the chosen command, with the markers that they need, in one step.
func _on_insert_wanted(commands: Array, markers: Array) -> void:
	var point := get_insert_point()
	var list := get_commands(point.place)
	for i in commands.size():
		list.insert(point.index + i, commands[i])
	change("Add to the scene", [{place = point.place, commands = list}], markers)
	select(commands[-1])

func _on_order_changed(command: Resource, index: int) -> void:
	if not is_foreign():
		var row: Dictionary = find_row(command).get_metadata(0)
		move(row.place, row.index, row.place, index)

func _on_question_wanted() -> void:
	var row := get_selected()
	insert(row.place, row.index + 1, make_command(&"CommandShowChoices"))

func _on_tree_gui_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	var button := get_shortcut_button(event)
	if button and not button.disabled:
		button.pressed.emit()
		tree.accept_event()

func _on_move_pressed(way: int) -> void:
	var row := get_selected()
	var index: int = row.index + way
	if index >= 0 and index < get_commands(row.place).size():
		move(row.place, row.index, row.place, index if way < 0 else index + 1)

func _on_duplicate_pressed() -> void:
	var row := get_selected()
	insert(row.place, row.index + 1, JRPGLibrary.duplicate_resource(row.command))

func _on_copy_pressed() -> void:
	clipboard = JRPGLibrary.duplicate_resource(get_selected().command)
	update_buttons()

func _on_paste_pressed() -> void:
	var point := get_insert_point()
	insert(point.place, point.index, JRPGLibrary.duplicate_resource(clipboard))

func _on_delete_pressed() -> void:
	var row := get_selected()
	remove(row.place, row.index)

func _on_local_pressed() -> void:
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action("Change the commands only here", UndoRedo.MERGE_DISABLE, target)
	for property: String in ["commands", "condition", "news"]:
		var resource := target.get(property) as Resource
		if resource and JRPGLibrary.is_local(resource):
			undo_redo.add_do_property(target, property, JRPGLibrary.duplicate_resource(resource))
			undo_redo.add_undo_property(target, property, resource)
	undo_redo.commit_action()
	refresh()
