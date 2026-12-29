## What happens in the middle of a battle: the moments on the left, and the chosen one on the right with the same
## editor of conversations that events have.
@tool
extends HSplitContainer

const TalkEditor := preload("res://addons/godot_jrpg/editor/talk/talk_editor.gd")

## Something changed, and the database has to show it.
signal changed

var settings: Resource
var add_button: MenuButton
var remove_button: Button
var list: ItemList
## What the chosen one does.
var summary: Label
var hint: Label
var details: TabContainer
var inspector: EditorInspector
var talk: TalkEditor

func _ready() -> void:
	var scale := EditorInterface.get_editor_scale()
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 200 * scale
	add_child(left)
	var bar := HBoxContainer.new()
	left.add_child(bar)
	add_button = MenuButton.new()
	add_button.flat = false
	add_button.text = "Add a moment"
	add_button.icon = get_theme_icon("Add", "EditorIcons")
	for when: JRPGMoments.When in JRPGMoments.NAMES:
		add_button.get_popup().add_item(JRPGMoments.NAMES[when], when)
	add_button.get_popup().id_pressed.connect(add_moment)
	bar.add_child(add_button)
	remove_button = Button.new()
	remove_button.icon = get_theme_icon("Remove", "EditorIcons")
	remove_button.tooltip_text = "Remove the moment"
	remove_button.pressed.connect(remove_selected)
	bar.add_child(remove_button)
	list = ItemList.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.item_selected.connect(func(_index: int): show_selected())
	left.add_child(list)
	summary = Label.new()
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(summary)

	hint = Label.new()
	hint.text = "A boss can talk, call for help or use a skill in the middle of the battle.\nEach moment happens once."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(right)
	right.add_child(hint)
	details = TabContainer.new()
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(details)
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
	return list.get_selected_items()[0] if list.is_anything_selected() else -1

func refresh() -> void:
	var moments := get_moments()
	var selected := get_selected()
	if list.item_count != moments.size():
		list.clear()
		for moment: Resource in moments:
			list.add_item("")
		if moments:
			list.select(clampi(selected, 0, moments.size() - 1))
	for i in moments.size():
		list.set_item_text(i, JRPGMoments.describe_when(moments[i]) if moments[i] else "Empty place")
	show_selected()

func show_selected() -> void:
	var index := get_selected()
	var moment: Resource = get_moments()[index] if index >= 0 else null
	remove_button.disabled = index < 0
	hint.visible = moment == null
	details.visible = moment != null
	summary.text = JRPGMoments.describe_what(moment) if moment else ""
	if inspector.get_edited_object() != moment:
		inspector.edit(moment)
	var enemy := moment.get("enemy") as Resource if moment else null
	talk.edit(moment, null, JRPGMoments.guess_speaker(enemy) if enemy else "")

# --- Changes ---
func add_moment(when: int) -> void:
	var moments := get_moments().duplicate()
	moments.append(JRPGMoments.create(settings, when as JRPGMoments.When))
	set_moments("Add a moment", moments)
	list.select(moments.size() - 1)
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

func notify_change() -> void:
	refresh()
	changed.emit()
