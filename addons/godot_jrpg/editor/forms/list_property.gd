## A list of things of the game, written in words: the effects of a skill, what an enemy leaves, the traits. Click one
## to change it here, or to open it when it has its own file.
@tool
extends "res://addons/godot_jrpg/editor/forms/game_property.gd"

var item_type: StringName
var is_files: bool
var add_button: Button
var rows: VBoxContainer
## What is shown, to make the rows again only when it changes.
var shown: Array = []
var buttons: Array[Button] = []
## The items whose form is open.
var opened: Array = []

func _init(_item_type: StringName = &"", _holder_type: StringName = &"") -> void:
	item_type = _item_type
	holder_type = _holder_type
	is_files = JRPGForms.is_file_class(item_type)

func _ready() -> void:
	add_button = Tools.make_button(self, "Add", "Add", _on_add_pressed)
	add_focusable(add_button)
	rows = VBoxContainer.new()
	rows.add_theme_constant_override("separation", int(2 * EditorInterface.get_editor_scale()))
	add_child(rows)
	set_bottom_editor(rows)

func get_items() -> Array:
	var value: Variant = get_value()
	return value if value is Array else []

func _update_property() -> void:
	var items := get_items()
	add_button.text = "Add" if items else "Nothing. Add"
	if shown != items or buttons.size() != items.size():
		shown = items.duplicate()
		build_rows()
	for i in items.size():
		var title := JRPGForms.get_item_title(items, i) if not is_files or items[i] == null else JRPGCatalog.get_title(items[i])
		if buttons[i].text != title:
			buttons[i].text = title
			buttons[i].tooltip_text = title

func build_rows() -> void:
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	buttons.clear()
	if item_type == &"EncounterEntry" and shown:
		Tools.make_note(rows, "How often each battle comes out, when all of them can happen. A higher weight is more often.")
	for i in shown.size():
		var item := shown[i] as Resource
		var bar := HBoxContainer.new()
		bar.add_theme_constant_override("separation", 0)
		rows.add_child(bar)
		var button := make_wide_button(bar, _on_row_pressed.bind(i))
		button.icon = JRPGCatalog.get_icon(item) if is_files \
				else get_theme_icon("GuiTreeArrowDown" if opened.has(item) else "GuiTreeArrowRight", "EditorIcons")
		button.set_drag_forwarding(get_drag_row.bind(i), can_drop_row, drop_row.bind(i))
		buttons.append(button)
		Tools.make_icon_button(bar, "MoveUp", _on_up_pressed.bind(i), "Move it up").disabled = i == 0
		Tools.make_icon_button(bar, "Remove", _on_remove_pressed.bind(i), "Remove it from the list")
		if item and opened.has(item):
			make_inner_box(rows).add_child(make_inspector(item))

func set_items(title: String, items: Array) -> void:
	set_value(title, Array(items, TYPE_OBJECT, &"Resource", JRPGLibrary.get_script_of(item_type)))

func add_item(value: Variant) -> void:
	var item: Resource = load(value) if is_files else JRPGLibrary.create_filled(value)
	if not is_files:
		opened.append(item)
	set_items("Add to the list", get_items() + [item])

# --- Signals ---
func _on_add_pressed() -> void:
	if is_files:
		Tools.Picker.open(add_button, Tools.get_file_entries(item_type), add_item)
		return
	var entries := Tools.get_class_entries(item_type)
	if entries.size() == 1:
		add_item(entries[0].value)
	else:
		Tools.Picker.open(add_button, entries, add_item)

func _on_row_pressed(index: int) -> void:
	var item := shown[index] as Resource
	if item == null:
		return
	if is_files:
		Tools.open_in_database(item.resource_path)
		return
	if opened.has(item):
		opened.erase(item)
	else:
		opened.append(item)
	build_rows()
	update_property()

func _on_up_pressed(index: int) -> void:
	move_item(index, index - 1)

func _on_remove_pressed(index: int) -> void:
	var items := get_items().duplicate()
	items.remove_at(index)
	set_items("Remove from the list", items)

func move_item(from: int, to: int) -> void:
	var items := get_items().duplicate()
	items.insert(to, items.pop_at(from))
	set_items("Move in the list", items)

# --- Dragging ---
func get_drag_row(_at: Vector2, index: int) -> Variant:
	var preview := Label.new()
	preview.text = buttons[index].text
	buttons[index].set_drag_preview(preview)
	return {godot_jrpg_row = index, list = self}

func can_drop_row(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("list") == self

func drop_row(_at: Vector2, data: Variant, index: int) -> void:
	move_item(data.godot_jrpg_row, index)
