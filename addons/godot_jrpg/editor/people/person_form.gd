## What the tabs "Person" and "Day" share: the person being edited, changes that can be undone, and fields.
@tool
extends HBoxContainer

var person: Node3D
var drawer: RefCounted
## The fields are being filled in, so what they emit isn't a change.
var is_filling: bool = false

func edit(_person: Node3D) -> void:
	person = _person
	refresh()

func refresh() -> void:
	if not is_instance_valid(person) or not person.is_inside_tree():
		person = null
		return
	is_filling = true
	fill()
	is_filling = false

func fill() -> void:
	pass

## Dragging a value makes many changes, and all of them are undone at once.
func change(title: String, property: StringName, value: Variant) -> void:
	if is_filling or person == null:
		return
	var old: Variant = person.get(property)
	if typeof(old) == typeof(value) and old == value:
		return
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action(title, UndoRedo.MERGE_ENDS, person)
	undo_redo.add_do_property(person, property, value)
	undo_redo.add_undo_property(person, property, old)
	undo_redo.commit_action()

func add_column(title: String, ratio: float = 1.0) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = ratio
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	if title:
		var label := Label.new()
		label.text = title
		label.add_theme_color_override("font_color", get_theme_color("accent_color", "Editor"))
		column.add_child(label)
	return column

func add_field(parent: Control, title: String, field: Control, tooltip: String = "") -> Control:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 96 * EditorInterface.get_editor_scale()
	label.tooltip_text = tooltip
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.tooltip_text = tooltip
	row.add_child(label)
	row.add_child(field)
	parent.add_child(row)
	return row

func make_number(from: float, to: float, step: float, suffix: String, action: Callable) -> SpinBox:
	var number := SpinBox.new()
	number.min_value = from
	number.max_value = to
	number.step = step
	number.suffix = suffix
	number.allow_greater = true
	number.value_changed.connect(action)
	return number

func make_options(titles: PackedStringArray, action: Callable) -> OptionButton:
	var options := OptionButton.new()
	for title in titles:
		options.add_item(title)
	options.item_selected.connect(action)
	return options

func make_button(parent: Control, text: String, icon: String, action: Callable, tooltip: String = "") -> Button:
	var button := Button.new()
	button.text = text
	button.icon = get_theme_icon(icon, "EditorIcons") if icon else null
	button.tooltip_text = tooltip
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func make_note(parent: Control) -> Label:
	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.modulate.a = 0.7
	parent.add_child(note)
	return note
