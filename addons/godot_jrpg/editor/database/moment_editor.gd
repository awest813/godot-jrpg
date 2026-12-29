## What happens in the middle of a battle: the moments above, each one with when it happens and what it does, and the
## chosen one below, with the same editor of conversations that events have.
@tool
extends VSplitContainer

const Tools := preload("res://addons/godot_jrpg/editor/ui/tools.gd")
const TalkEditor := preload("res://addons/godot_jrpg/editor/talk/talk_editor.gd")

## Something changed, and the database has to show it.
signal changed

var settings: Resource
var add_button: MenuButton
var remove_button: Button
var list: Tree
var hint: Label
var details: TabContainer
var inspector: EditorInspector
## What the form asks for depends on when the moment happens.
var shown_when: int = -1
var talk: TalkEditor

func _ready() -> void:
	var scale := EditorInterface.get_editor_scale()
	var top := VBoxContainer.new()
	add_child(top)
	var bar := HBoxContainer.new()
	top.add_child(bar)
	add_button = MenuButton.new()
	add_button.flat = false
	add_button.text = "Add a moment"
	add_button.icon = get_theme_icon("Add", "EditorIcons")
	for when: JRPGMoments.When in JRPGMoments.NAMES:
		add_button.get_popup().add_item(JRPGMoments.NAMES[when], when)
	add_button.get_popup().id_pressed.connect(add_moment)
	bar.add_child(add_button)
	remove_button = Tools.make_button(bar, "Remove", "Remove", remove_selected, "Remove the chosen moment (Delete)")
	list = Tree.new()
	list.custom_minimum_size.y = 120 * scale
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.columns = 2
	list.hide_root = true
	list.select_mode = Tree.SELECT_ROW
	list.item_selected.connect(show_selected)
	list.gui_input.connect(_on_list_gui_input)
	top.add_child(list)

	var bottom := VBoxContainer.new()
	bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(bottom)
	hint = Tools.make_note(bottom, "A boss can talk, call for help or use a skill in the middle of the battle.\nEach moment happens once.")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details = TabContainer.new()
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bottom.add_child(details)
	inspector = EditorInspector.new()
	inspector.property_edited.connect(func(_property: String): notify_change())
	inspector.resource_selected.connect(func(resource: Resource, _path: String): EditorInterface.edit_resource(resource))
	details.add_child(inspector)
	talk = TalkEditor.new()
	details.add_child(talk)
	details.set_tab_title(0, "When and what")
	details.set_tab_title(1, "Lines")

func edit(_settings: Resource) -> void:
	if settings != _settings:
		list.clear()
	settings = _settings
	refresh()

func get_moments() -> Array:
	return settings.get("moments") if settings else []

func get_selected() -> int:
	return list.get_selected().get_index() if list.get_selected() else -1

func refresh() -> void:
	var moments := get_moments()
	var selected := get_selected()
	var root := list.get_root() if list.get_root() else list.create_item()
	if root.get_child_count() != moments.size():
		list.clear()
		root = list.create_item()
		for i in moments.size():
			root.create_child().set_custom_color(1, get_theme_color("disabled_font_color", "Editor"))
		if moments:
			root.get_child(clampi(selected, 0, moments.size() - 1)).select(0)
	for i in moments.size():
		var item := root.get_child(i)
		item.set_text(0, JRPGMoments.describe_when(moments[i]) if moments[i] else "Empty place")
		item.set_text(1, JRPGMoments.describe_what(moments[i]) if moments[i] else "")
		for column in 2:
			item.set_tooltip_text(column, item.get_text(column))
	show_selected()

func show_selected() -> void:
	var index := get_selected()
	var moment: Resource = get_moments()[index] if index >= 0 and index < get_moments().size() else null
	remove_button.disabled = index < 0
	hint.visible = moment == null
	details.visible = moment != null
	var when: int = moment.get("when") if moment else -1
	if inspector.get_edited_object() == moment and shown_when != when:
		moment.notify_property_list_changed()
	inspector.edit(moment)
	shown_when = when
	var enemy := moment.get("enemy") as Resource if moment else null
	talk.edit(moment, null, JRPGMoments.guess_speaker(enemy) if enemy else "")
	var line_count: int = moment.get("lines").size() if moment else 0
	details.set_tab_title(1, "Lines (%d)" % line_count if line_count else "Lines")

# --- Changes ---
func add_moment(when: int) -> void:
	var moments := get_moments().duplicate()
	moments.append(JRPGMoments.create(settings, when as JRPGMoments.When))
	set_moments("Add a moment", moments)
	list.get_root().get_child(-1).select(0)
	show_selected()

func remove_selected() -> void:
	var moments := get_moments().duplicate()
	moments.remove_at(get_selected())
	set_moments("Remove a moment", moments)

func set_moments(title: String, moments: Array) -> void:
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action(title, UndoRedo.MERGE_DISABLE, settings)
	undo_redo.add_do_property(settings, "moments", moments)
	undo_redo.add_undo_property(settings, "moments", get_moments())
	undo_redo.commit_action()
	notify_change()

func _on_list_gui_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_DELETE and get_selected() >= 0:
		remove_selected()
		list.accept_event()

func notify_change() -> void:
	refresh()
	changed.emit()
