## A category of the Database as a table, to compare its files and to change many numbers at once. [JRPGTables] knows
## what goes in it.
@tool
extends MarginContainer

const Tools := preload("res://addons/godot_jrpg/editor/ui/tools.gd")
## How strong the colour behind the highest number of a column is.
const TINT := 0.3

var database: Control
var title: Label
var search: LineEdit
var numbers: LineEdit
var apply_button: Button
var save_button: Button
var table: Tree
var framework_check: CheckBox
var tab: Dictionary = {}
var columns: Array[Dictionary] = []
## The column that gives the order, or -1 for the one of the list, and whether it goes the other way.
var sorted_by: int = -1
var is_reversed: bool = false
var is_filling: bool = false

func _ready() -> void:
	var scale := EditorInterface.get_editor_scale()
	for side: String in ["left", "right", "top", "bottom"]:
		add_theme_constant_override("margin_" + side, int(8 * scale))
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", int(8 * scale))
	add_child(page)
	var bar := HBoxContainer.new()
	page.add_child(bar)
	Tools.make_button(bar, "One by one", "Back", _on_back_pressed, "Back to the list and the form.")
	title = Label.new()
	title.add_theme_font_override("font", get_theme_font("title", "EditorFonts"))
	bar.add_child(title)
	search = LineEdit.new()
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.clear_button_enabled = true
	search.right_icon = get_theme_icon("Search", "EditorIcons")
	search.text_changed.connect(func(_text: String): fill())
	bar.add_child(search)
	save_button = Tools.make_button(bar, "Save", "Save", func(): database.save_all(), "Saves everything that changed in the Database (Ctrl+S).")
	table = Tree.new()
	table.hide_root = true
	table.column_titles_visible = true
	table.select_mode = Tree.SELECT_MULTI
	table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	table.item_edited.connect(_on_item_edited)
	table.item_activated.connect(_on_item_activated)
	table.column_title_clicked.connect(_on_column_title_clicked)
	table.multi_selected.connect(func(_item: TreeItem, _column: int, _is_selected: bool): show_chosen.call_deferred())
	page.add_child(table)
	framework_check = database.make_framework_check(page)
	var bottom := HBoxContainer.new()
	page.add_child(bottom)
	numbers = LineEdit.new()
	numbers.custom_minimum_size.x = 110 * scale
	numbers.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	numbers.placeholder_text = "+10%"
	numbers.tooltip_text = JRPGTables.HELP
	numbers.text_submitted.connect(func(_text: String): _on_apply_pressed())
	bottom.add_child(numbers)
	apply_button = Tools.make_button(bottom, "Change", "Edit", _on_apply_pressed, "Changes all the numbers that are chosen in the table.")
	apply_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var help := Tools.make_note(bottom, "Click a title to sort, and right-click it to choose the whole column. " + JRPGTables.HELP)
	help.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func open(_tab: Dictionary) -> void:
	if tab != _tab:
		tab = _tab
		sorted_by = -1
		search.text = ""
	title.text = tab.title
	search.placeholder_text = "Search in %s" % tab.title.to_lower()
	columns = JRPGTables.get_columns(tab.type)
	fill()

## Makes the rows again.
func fill() -> void:
	var scale := EditorInterface.get_editor_scale()
	is_filling = true
	table.clear()
	table.columns = columns.size() + 1
	table.set_column_title(0, "Name")
	table.set_column_title_alignment(0, HORIZONTAL_ALIGNMENT_LEFT)
	var entries: Array[Dictionary] = database.get_entries(search.text)
	if sorted_by >= 0:
		var values := {}
		for entry in entries:
			values[entry.path] = JRPGTables.get_value(entry.resource, columns[sorted_by])
		# The equal ones stay in the order of the list.
		var order := {}
		for i in entries.size():
			order[entries[i].path] = i
		entries.sort_custom(func(a: Dictionary, b: Dictionary):
			var pair := [values[b.path], values[a.path]] if is_reversed else [values[a.path], values[b.path]]
			if JRPGTables.is_before(pair[0], pair[1]):
				return true
			return not JRPGTables.is_before(pair[1], pair[0]) and order[a.path] < order[b.path])
	var widths: PackedFloat32Array = []
	for i in columns.size():
		var is_text: bool = columns[i].has("is_text")
		var arrow := (" ▲" if is_reversed else " ▼") if sorted_by == i else ""
		table.set_column_title(i + 1, columns[i].title + arrow)
		table.set_column_title_tooltip_text(i + 1, "%s\nClick to sort, right button to choose the column." % columns[i].about)
		table.set_column_title_alignment(i + 1, HORIZONTAL_ALIGNMENT_LEFT if is_text else HORIZONTAL_ALIGNMENT_RIGHT)
		widths.append(database.get_text_width(table, table.get_column_title(i + 1)))
	var root := table.create_item()
	var longest := 0.0
	for entry in entries:
		var item := root.create_child()
		item.set_metadata(0, entry.path)
		item.set_meta("title", entry.title + entry.get("note", ""))
		item.set_icon(0, JRPGCatalog.get_icon(entry.resource))
		item.set_icon_max_width(0, int(20 * scale))
		item.set_tooltip_text(0, entry.path + "\nDouble-click to open it.")
		longest = maxf(longest, database.get_text_width(table, item.get_meta("title")))
		for i in columns.size():
			if columns[i].has("is_text"):
				item.set_text_overrun_behavior(i + 1, TextServer.OVERRUN_TRIM_ELLIPSIS)
				continue
			if JRPGTables.get_value(entry.resource, columns[i]) is bool:
				item.set_cell_mode(i + 1, TreeItem.CELL_MODE_CHECK)
			item.set_text_alignment(i + 1, HORIZONTAL_ALIGNMENT_RIGHT)
			item.set_editable(i + 1, true)
	is_filling = false
	database.update_framework_check(framework_check)
	update_values()
	table.set_column_expand(0, false)
	table.set_column_custom_minimum_width(0, int(minf(longest + 70 * scale, 260 * scale)))
	for i in columns.size():
		var is_long: bool = columns[i].path == "effects"
		for item in root.get_children():
			widths[i] = maxf(widths[i], database.get_text_width(table, item.get_text(i + 1))) if not is_long else widths[i]
		table.set_column_custom_minimum_width(i + 1, int(widths[i] + 16 * scale) if not is_long else int(220 * scale))
		table.set_column_expand_ratio(i + 1, 4 if is_long else 1)

## Shows the values again, without losing what is chosen.
func update_values() -> void:
	if table.get_root() == null:
		return
	is_filling = true
	# By column.
	var lowest: Dictionary[int, int] = {}
	var highest: Dictionary[int, int] = {}
	var rows := table.get_root().get_children()
	for item in rows:
		for i in columns.size():
			var value: Variant = JRPGTables.get_value(get_resource(item), columns[i])
			if value is int:
				lowest[i] = mini(lowest.get(i, value), value)
				highest[i] = maxi(highest.get(i, value), value)
	var accent := get_theme_color("accent_color", "Editor")
	for item in rows:
		var resource := get_resource(item)
		item.set_text(0, item.get_meta("title") + (" (*)" if database.is_edited(resource) else ""))
		for i in columns.size():
			var value: Variant = JRPGTables.get_value(resource, columns[i])
			if value is bool:
				item.set_checked(i + 1, value)
				continue
			item.set_text(i + 1, str(value))
			if value is String:
				item.set_tooltip_text(i + 1, value)
				continue
			item.set_tooltip_text(i + 1, "%s of %s" % [columns[i].about, item.get_meta("title")])
			# A high number has more colour.
			item.set_custom_bg_color(i + 1, Color(accent, TINT * JRPGTables.get_height(value, lowest[i], highest[i])))
			if value == 0:
				item.set_custom_color(i + 1, get_theme_color("disabled_font_color", "Editor"))
			else:
				item.clear_custom_color(i + 1)
	is_filling = false
	show_chosen()

func get_resource(item: TreeItem) -> Resource:
	return database.get_resource(item.get_metadata(0))

## The cells with numbers that are chosen: the item and the column of [member columns].
func get_chosen() -> Array[Dictionary]:
	var chosen: Array[Dictionary] = []
	for item in table.get_root().get_children() if table.get_root() else []:
		for i in columns.size():
			if item.is_selected(i + 1) and item.is_editable(i + 1) and item.get_cell_mode(i + 1) == TreeItem.CELL_MODE_STRING:
				chosen.append({item = item, column = i})
	return chosen

func show_chosen() -> void:
	var count := get_chosen().size()
	apply_button.disabled = count == 0
	apply_button.text = "Change" if count < 2 else "Change %d" % count
	var edited: int = database.get_edited().size()
	save_button.disabled = edited == 0
	save_button.text = "Save" if edited < 2 else "Save %d" % edited

## Writes the same in all the cells, in one step that can be undone.
func change(cells: Array[Dictionary], text: String) -> void:
	var changes: Array[Dictionary] = []
	for cell in cells:
		var resource := get_resource(cell.item)
		var column := columns[cell.column]
		var old: int = JRPGTables.get_value(resource, column)
		var value: Variant = JRPGTables.calculate(old, text, column)
		if value == null:
			database.show_message("Can't read \"%s\". %s" % [text, JRPGTables.HELP])
			break
		if value != old:
			changes.append(JRPGTables.get_change(resource, column, value).merged({resource = resource}))
	commit(changes)

func commit(changes: Array[Dictionary]) -> void:
	if changes.is_empty():
		update_values()
		return
	for entry in changes:
		database.read_saved_text(entry.resource.resource_path)
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action("Change %d value%s" % [changes.size(), "" if changes.size() == 1 else "s"], UndoRedo.MERGE_DISABLE, changes[0].resource)
	for entry in changes:
		undo_redo.add_do_property(entry.object, entry.property, entry.value)
		undo_redo.add_undo_property(entry.object, entry.property, entry.object.get(entry.property))
	undo_redo.commit_action()
	update_values()

# --- Signals ---
func _on_back_pressed() -> void:
	database.open_tab(database.tabs.find(tab))

func _on_apply_pressed() -> void:
	if numbers.text and not get_chosen().is_empty():
		change(get_chosen(), numbers.text)

func _on_item_edited() -> void:
	if is_filling:
		return
	var item := table.get_edited()
	var index := table.get_edited_column() - 1
	if item.get_cell_mode(index + 1) == TreeItem.CELL_MODE_CHECK:
		var resource := get_resource(item)
		commit([JRPGTables.get_change(resource, columns[index], item.is_checked(index + 1)).merged({resource = resource})])
	else:
		change([{item = item, column = index}], item.get_text(index + 1))

func _on_item_activated() -> void:
	var item := table.get_selected()
	if item and (table.get_selected_column() == 0 or not item.is_editable(table.get_selected_column())):
		database.open_path.call_deferred(item.get_metadata(0))

func _on_column_title_clicked(index: int, button: int) -> void:
	if button == MOUSE_BUTTON_RIGHT:
		if index > 0:
			table.deselect_all()
			for item in table.get_root().get_children():
				item.select(index)
			numbers.grab_focus()
		return
	if button != MOUSE_BUTTON_LEFT:
		return
	# The third click on a column gives back the order of the list.
	if index == 0 or index - 1 == sorted_by and is_reversed:
		sorted_by = -1
		is_reversed = false
	else:
		is_reversed = index - 1 == sorted_by
		sorted_by = index - 1
	fill()
