## What the party talks about, in the Database: the talks on the left, and the words of the chosen one.
@tool
extends HSplitContainer

## Something changed, and the database has to show it.
signal changed

const TalkEditor := preload("res://addons/godot_jrpg/editor/talk/talk_editor.gd")
const ConditionField := preload("res://addons/godot_jrpg/editor/people/condition_field.gd")

var item_list: ItemList
var up_button: Button
var down_button: Button
var delete_button: Button
var form: VBoxContainer
var condition_field: ConditionField
var talk_editor: TalkEditor
## The [PartyTalkList].
var talk_list: Resource
var index: int = -1

func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.7
	add_child(left)
	var bar := HBoxContainer.new()
	left.add_child(bar)
	add_button(bar, "Add", "Add", add_talk, "Something new to talk about.")
	up_button = add_button(bar, "", "MoveUp", move_talk.bind(-1), "Say it before")
	down_button = add_button(bar, "", "MoveDown", move_talk.bind(1), "Say it later")
	delete_button = add_button(bar, "", "Remove", delete_talk, "Delete")
	item_list = ItemList.new()
	item_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	item_list.item_selected.connect(_on_item_selected)
	left.add_child(item_list)
	form = VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(form)
	var row := HBoxContainer.new()
	form.add_child(row)
	var label := Label.new()
	label.text = "They say it"
	row.add_child(label)
	condition_field = ConditionField.new("Always", "Only while this is true, like after something of the story. Who isn't in the party doesn't talk.")
	condition_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	condition_field.chosen.connect(func(condition: Resource): change("Change a condition", get_talk(), &"condition", condition))
	row.add_child(condition_field)
	talk_editor = TalkEditor.new()
	form.add_child(talk_editor)

func add_button(parent: Control, text: String, icon: String, action: Callable, tooltip: String) -> Button:
	var button := Button.new()
	button.text = text
	button.icon = get_theme_icon(icon, "EditorIcons")
	button.tooltip_text = tooltip
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func edit(_talk_list: Resource) -> void:
	if talk_list != _talk_list:
		talk_list = _talk_list
		index = 0
	visible = talk_list != null
	refresh()

func get_talks() -> Array:
	return talk_list.get("talks") if talk_list else []

func get_talk() -> Resource:
	return get_talks()[index] if index >= 0 and index < get_talks().size() else null

func refresh() -> void:
	var talks := get_talks()
	index = clampi(index, 0, talks.size() - 1) if talks else -1
	item_list.clear()
	for talk: Resource in talks:
		var condition: Resource = talk.get("condition") if talk else null
		var lines: Array = talk.get("lines") if talk else []
		item_list.add_item("%s%s" % ["(%s) " % JRPGLibrary.describe(condition) if condition else "",
				JRPGLibrary.describe(lines[0]) if lines and lines[0] else "(empty)"])
	if index >= 0:
		item_list.select(index)
	up_button.disabled = index <= 0
	down_button.disabled = index < 0 or index >= talks.size() - 1
	delete_button.disabled = index < 0
	form.visible = get_talk() != null
	condition_field.show_condition(get_talk().get("condition") if get_talk() else null)
	talk_editor.edit(get_talk())

# --- Changes ---
func change(title: String, object: Object, property: StringName, value: Variant) -> void:
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action(title, UndoRedo.MERGE_DISABLE, object)
	undo_redo.add_do_property(object, property, value)
	undo_redo.add_undo_property(object, property, object.get(property))
	undo_redo.commit_action()
	changed.emit()

func set_talks(title: String, talks: Array) -> void:
	change(title, talk_list, &"talks", Array(talks, TYPE_OBJECT, &"Resource", JRPGLibrary.get_script_of(&"PartyTalk")))

func add_talk() -> void:
	var talk := JRPGLibrary.create(&"PartyTalk")
	var players := JRPGLibrary.find_resources(&"Player")
	talk.set("lines", JRPGTalk.make_lines([JRPGTalk.make_line(load(players[0]).get("name") if players else "")]))
	index = get_talks().size()
	set_talks("Add a talk", get_talks() + [talk])
	talk_editor.focus_line(0)

func delete_talk() -> void:
	var talks := get_talks().duplicate()
	talks.remove_at(index)
	set_talks("Delete a talk", talks)

func move_talk(way: int) -> void:
	var talks := get_talks().duplicate()
	talks.insert(index + way, talks.pop_at(index))
	index += way
	set_talks("Move a talk", talks)

func _on_item_selected(item: int) -> void:
	index = item
	refresh()
