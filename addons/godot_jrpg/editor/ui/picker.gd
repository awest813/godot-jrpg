## A window to choose something from a long list by writing a part of its name. Everything that is chosen in the
## tools uses it: commands, events, enemies, skills, the things of the whole Database.
##
## An entry has a [code]title[/code] and a [code]value[/code], and can have a [code]group[/code], an
## [code]icon[/code], a [code]note[/code] at its right and a [code]tooltip[/code].
@tool
extends PopupPanel

var search: LineEdit
var tree: Tree
var about: Label
var entries: Array[Dictionary] = []
var action: Callable

## Opens one below [param anchor], or in the middle of the window without it. [param _action] gets the value.
static func open(anchor: Control, _entries: Array[Dictionary], _action: Callable, hint: String = "Search") -> PopupPanel:
	var picker := new()
	picker.entries = _entries
	picker.action = _action
	picker.build(hint)
	var scale := EditorInterface.get_editor_scale()
	var wanted := Vector2i(Vector2(400, clampf(110 + 27 * picker.count_rows(), 200, 460)) * scale)
	if anchor:
		anchor.add_child(picker)
		var window := anchor.get_window()
		var place := anchor.get_screen_position() + Vector2(0, anchor.size.y)
		# Above, when there is no room below.
		var limit := window.position + window.size
		if place.y + wanted.y > limit.y:
			place.y = maxf(window.position.y, anchor.get_screen_position().y - wanted.y)
		place.x = clampf(place.x, window.position.x, maxf(window.position.x, limit.x - wanted.x))
		picker.popup(Rect2i(Vector2i(place), wanted))
	else:
		EditorInterface.get_base_control().add_child(picker)
		picker.popup_centered(wanted)
	picker.search.grab_focus()
	return picker

func build(hint: String) -> void:
	var box := VBoxContainer.new()
	add_child(box)
	search = LineEdit.new()
	search.placeholder_text = hint
	search.clear_button_enabled = true
	search.right_icon = EditorInterface.get_editor_theme().get_icon("Search", "EditorIcons")
	search.text_changed.connect(func(_text: String): fill())
	search.text_submitted.connect(func(_text: String): choose())
	search.gui_input.connect(_on_search_gui_input)
	box.add_child(search)
	tree = Tree.new()
	tree.columns = 2
	tree.hide_root = true
	tree.select_mode = Tree.SELECT_ROW
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree.set_column_expand(1, true)
	tree.set_column_expand_ratio(0, 3)
	tree.set_column_expand_ratio(1, 2)
	tree.item_selected.connect(_on_item_selected)
	tree.item_mouse_selected.connect(func(_place: Vector2, button: int): if button == MOUSE_BUTTON_LEFT: choose())
	tree.item_activated.connect(choose)
	box.add_child(tree)
	about = Label.new()
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.modulate.a = 0.65
	about.max_lines_visible = 3
	about.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	about.custom_minimum_size.y = 40 * EditorInterface.get_editor_scale()
	about.visible = entries.any(func(entry: Dictionary): return entry.get("tooltip", "") != "")
	box.add_child(about)
	popup_hide.connect(queue_free)
	fill()

func count_rows() -> int:
	var groups: Dictionary = {}
	for entry in entries:
		groups[entry.get("group", "")] = true
	return entries.size() + groups.size()

## Every word has to be in the title, the group or the note.
func is_match(entry: Dictionary) -> bool:
	var text := "%s %s %s" % [entry.title, entry.get("group", ""), entry.get("note", "")]
	for word in search.text.split(" ", false):
		if not text.containsn(word):
			return false
	return true

func fill() -> void:
	tree.clear()
	var root := tree.create_item()
	var groups: Dictionary[String, TreeItem] = {"": root}
	var best: TreeItem = null
	var theme := EditorInterface.get_editor_theme()
	for entry in entries:
		if not is_match(entry):
			continue
		var group: String = entry.get("group", "")
		if not groups.has(group):
			var header := root.create_child()
			header.set_text(0, group)
			header.set_custom_font(0, theme.get_font("bold", "EditorFonts"))
			header.set_custom_color(0, theme.get_color("accent_color", "Editor"))
			header.set_selectable(0, false)
			header.set_selectable(1, false)
			groups[group] = header
		var item := groups[group].create_child()
		item.set_text(0, entry.title)
		item.set_text(1, entry.get("note", ""))
		item.set_custom_color(1, theme.get_color("disabled_font_color", "Editor"))
		item.set_text_alignment(1, HORIZONTAL_ALIGNMENT_RIGHT)
		item.set_icon(0, entry.get("icon"))
		item.set_icon_max_width(0, int(18 * EditorInterface.get_editor_scale()))
		item.set_metadata(0, entry)
		# What starts with the words is probably what is wanted.
		if best == null or entry.title.to_lower().begins_with(search.text.to_lower()) \
				and not best.get_text(0).to_lower().begins_with(search.text.to_lower()):
			best = item
	if best:
		best.select(0)
		# With its title, when it is the first one.
		if best.get_index() > 0 or best.get_parent().get_index() > 0:
			tree.scroll_to_item(best)
	else:
		about.text = "Nothing has that name."

func choose() -> void:
	var item := tree.get_selected()
	if item == null:
		return
	var value: Variant = item.get_metadata(0).value
	hide()
	action.call(value)

func _on_item_selected() -> void:
	about.text = tree.get_selected().get_metadata(0).get("tooltip", "")

## The arrows move in the list while the words are still being written.
func _on_search_gui_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.keycode not in [KEY_UP, KEY_DOWN]:
		return
	var item := tree.get_selected()
	while item:
		item = item.get_next_visible() if event.keycode == KEY_DOWN else item.get_prev_visible()
		if item and item.is_selectable(0):
			item.select(0)
			tree.scroll_to_item(item)
			break
	search.accept_event()
