## Writes a conversation: a row for each line, with the face of who says it. Enter makes the next line, for who
## answers. It also edits a [CommandShowChoices]: the question and its answers.
@tool
extends VBoxContainer

## Add a question after the conversation.
signal question_wanted

const FACE_SIZE := 44.0
const NOBODY := "Nobody"
const OTHER := "Another name..."
const NO_MOOD := "Normal face"
const NO_ANIMATION := "No gesture"
const NO_EMOTE := "No emote"
## The width of the pictures in the list, in pixels.
const EMOTE_SIZE := 20
## For who has no model to ask.
const ANIMATIONS: Array[StringName] = [&"attack", &"cast", &"item", &"hit", &"defend", &"victory"]

class Row:
	var root: Control
	var face: TextureRect
	var speaker: OptionButton
	var mood: OptionButton
	var animation: OptionButton
	var emote: OptionButton
	var effects: MenuButton
	var text: TextEdit

var scroll: ScrollContainer
var list: VBoxContainer
var rows: Array[Row] = []
var answer_box: VBoxContainer
var answers: Array[LineEdit] = []
var line_button: Button
var script_button: Button
var question_button: Button
var answer_button: Button
var name_dialog: ConfirmationDialog
var name_edit: LineEdit
var naming: int = -1

## What has the lines, or the [CommandShowChoices].
var owner_object: Object
## The map event with the history of Ctrl+Z, or null for the one of the object.
var context: Object
## Who says the first line.
var default_speaker: String
var speakers: Array[Dictionary] = []
var is_filling: bool = false

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bar := HFlowContainer.new()
	add_child(bar)
	line_button = make_button(bar, "Add a line", "Add", func(): add_line(get_lines().size()), "Enter does it too. Shift+Enter is a new row in the same line.")
	script_button = make_button(bar, "Paste a script", "ActionPaste", func(): paste(DisplayServer.clipboard_get(), get_lines().size()),
			"Adds lines from a copied text, with the name of who says each one:\nLyra: The stones are warm.")
	question_button = make_button(bar, "Then ask something", "", question_wanted.emit, "Adds a question with answers after the conversation.")
	answer_button = make_button(bar, "Add an answer", "Add", _on_add_answer_pressed, "What happens with each answer is on the left, below it.")
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	answer_box = VBoxContainer.new()
	answer_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(answer_box)
	name_dialog = ConfirmationDialog.new()
	name_dialog.title = "Who says it?"
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "A name. Its face goes in Database > Speakers."
	name_edit.custom_minimum_size.x = 320 * EditorInterface.get_editor_scale()
	name_dialog.add_child(name_edit)
	name_dialog.register_text_enter(name_edit)
	name_dialog.confirmed.connect(func(): set_speaker(naming, name_edit.text.strip_edges()))
	add_child(name_dialog)

func make_button(parent: Control, text: String, icon: String, action: Callable, tooltip: String = "") -> Button:
	var button := Button.new()
	button.text = text
	button.icon = get_theme_icon(icon, "EditorIcons") if icon else null
	button.tooltip_text = tooltip
	button.pressed.connect(action)
	parent.add_child(button)
	return button

# --- What is being edited ---
func edit(_owner: Object, _context: Object = null, _default_speaker: String = "") -> void:
	if _owner == owner_object and _owner != null:
		refresh()
		return
	owner_object = _owner
	context = _context
	default_speaker = _default_speaker
	if owner_object:
		speakers = JRPGTalk.find_speakers()
	clear_rows()
	refresh()

func is_question() -> bool:
	return JRPGLibrary.is_a(owner_object, &"CommandShowChoices")

## The question is the only line of itself.
func get_lines() -> Array:
	if not is_instance_valid(owner_object):
		return []
	return [owner_object] if is_question() else owner_object.get("lines")

func get_choices() -> Array:
	return owner_object.get("choices") if is_instance_valid(owner_object) and is_question() else []

# --- Showing ---
func refresh() -> void:
	if not is_instance_valid(owner_object):
		owner_object = null
	var lines := get_lines()
	line_button.visible = not is_question()
	script_button.visible = not is_question()
	question_button.visible = not is_question() and not JRPGLibrary.is_a(owner_object, &"PartyTalk") and not JRPGLibrary.is_a(owner_object, &"BattleMoment")
	answer_button.visible = is_question()
	is_filling = true
	while rows.size() > lines.size():
		rows.pop_back().root.free()
	while rows.size() < lines.size():
		rows.append(make_row(rows.size()))
	list.move_child(answer_box, -1)
	for i in rows.size():
		fill_row(rows[i], lines[i])
	fill_answers()
	is_filling = false

func clear_rows() -> void:
	for row in rows:
		row.root.free()
	rows.clear()

func make_row(index: int) -> Row:
	var scale := EditorInterface.get_editor_scale()
	var row := Row.new()
	row.root = HBoxContainer.new()
	row.face = TextureRect.new()
	row.face.custom_minimum_size = Vector2.ONE * FACE_SIZE * scale
	row.face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	row.face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.root.add_child(row.face)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.root.add_child(column)
	var bar := HBoxContainer.new()
	column.add_child(bar)
	row.speaker = make_options(bar, "Who says it", _on_speaker_chosen.bind(index))
	row.mood = make_options(bar, "The face. New ones are the Moods of Database > Speakers.", _on_mood_chosen.bind(index))
	row.animation = make_options(bar, "What they do on the map while they say it", _on_animation_chosen.bind(index))
	row.emote = make_options(bar, "A bubble over their head while they say it", _on_emote_chosen.bind(index))
	row.emote.add_theme_constant_override("icon_max_width", EMOTE_SIZE)
	row.effects = MenuButton.new()
	row.effects.text = "Aa"
	row.effects.flat = false
	row.effects.tooltip_text = "What the letters do: select some words first. Without any, it is the whole line."
	for effect in JRPGTalk.EFFECTS:
		row.effects.get_popup().add_item(effect.title)
	row.effects.get_popup().index_pressed.connect(_on_effect_chosen.bind(index))
	bar.add_child(row.effects)
	row.text = TextEdit.new()
	row.text.scroll_fit_content_height = true
	row.text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	row.text.placeholder_text = "What they say"
	row.text.text_changed.connect(_on_text_changed.bind(index))
	row.text.gui_input.connect(_on_text_input.bind(index))
	column.add_child(row.text)
	if not is_question():
		for entry: Array in [["MoveUp", "Move up (Alt+Up)", move_line.bind(index, -1)], ["MoveDown", "Move down (Alt+Down)", move_line.bind(index, 1)], ["Remove", "Delete the line", remove_line.bind(index)]]:
			var button := make_button(bar, "", entry[0], entry[2], entry[1])
			button.flat = true
	list.add_child(row.root)
	return row

func make_options(parent: Control, tooltip: String, action: Callable) -> OptionButton:
	var options := OptionButton.new()
	options.tooltip_text = tooltip
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.clip_text = true
	options.item_selected.connect(action)
	parent.add_child(options)
	return options

func fill_row(row: Row, line: Object) -> void:
	row.root.visible = line != null
	if line == null:
		return
	var speaker: String = line.get("speaker")
	var names: Array = speakers.map(func(entry: Dictionary): return entry.name)
	for other: String in [default_speaker, speaker]:
		if other and not names.has(other):
			names.append(other)
	fill_options(row.speaker, [NOBODY] + names, speaker if speaker else NOBODY)
	row.speaker.add_separator()
	row.speaker.add_item(OTHER)
	var known := JRPGTalk.find_speaker(speakers, speaker)
	var mood: StringName = line.get("mood")
	var moods: Array = known.moods.keys() if known else []
	row.mood.visible = not moods.is_empty() or mood != &""
	fill_options(row.mood, [NO_MOOD] + moods, mood if mood else StringName(NO_MOOD))
	# The question has no gesture.
	var animation: Variant = line.get("animation")
	row.animation.visible = animation != null and speaker != ""
	if row.animation.visible:
		fill_options(row.animation, [NO_ANIMATION] + ANIMATIONS, animation if animation else StringName(NO_ANIMATION))
	var emote: Variant = line.get("emote")
	row.emote.visible = emote != null and speaker != ""
	if row.emote.visible:
		fill_options(row.emote, [NO_EMOTE] + JRPGTalk.get_emotes().map(func(name: StringName): return String(name).capitalize()),
				String(emote).capitalize() if emote else NO_EMOTE)
		for i in range(1, row.emote.item_count):
			row.emote.set_item_metadata(i, StringName(row.emote.get_item_text(i).to_snake_case()))
			row.emote.set_item_icon(i, JRPGTalk.get_emote_picture(row.emote.get_item_metadata(i)))
			row.emote.get_popup().set_item_icon_max_width(i, EMOTE_SIZE * 2)
	row.face.texture = JRPGTalk.get_face(speakers, speaker, mood)
	if row.text.text != line.get("text"):
		row.text.text = line.get("text")

## What isn't in the list anymore is still shown.
func fill_options(options: OptionButton, titles: Array, chosen: String) -> void:
	options.clear()
	for title: String in titles:
		options.add_item(title)
		if title == chosen:
			options.select(options.item_count - 1)
	if not titles.any(func(title: String): return title == chosen):
		options.add_item(chosen)
		options.select(options.item_count - 1)

func fill_answers() -> void:
	var choices := get_choices()
	answer_box.visible = is_question()
	while answers.size() > choices.size():
		answers.pop_back().get_parent().free()
	while answers.size() < choices.size():
		var index := answers.size()
		var bar := HBoxContainer.new()
		var edit_box := LineEdit.new()
		edit_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		edit_box.placeholder_text = "An answer"
		edit_box.text_changed.connect(_on_answer_changed.bind(index))
		bar.add_child(edit_box)
		make_button(bar, "", "Edit", func(): EditorInterface.edit_resource(get_choices()[index]), "The rest in the inspector, like when this answer is there.").flat = true
		make_button(bar, "", "Remove", remove_answer.bind(index), "Delete the answer and what it does").flat = true
		answer_box.add_child(bar)
		answers.append(edit_box)
	for i in choices.size():
		if choices[i] and answers[i].text != choices[i].get("text"):
			answers[i].text = choices[i].get("text")

# --- Changes ---
func change(title: String, object: Object, property: StringName, value: Variant, merge: UndoRedo.MergeMode = UndoRedo.MERGE_DISABLE) -> void:
	if is_filling:
		return
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action(title, merge, context)
	undo_redo.add_do_property(object, property, value)
	undo_redo.add_undo_property(object, property, object.get(property))
	undo_redo.commit_action()

func set_lines(title: String, lines: Array) -> void:
	change(title, owner_object, &"lines", JRPGTalk.make_lines(lines))
	refresh()

## On a copy of the line, because a duplicated event shares it. Each line and property has its own step to undo.
func change_line(index: int, property: StringName, value: Variant) -> void:
	if is_filling or index >= get_lines().size() or get_lines()[index].get(property) == value:
		return
	var title := "Change the %s of line %d" % [property, index + 1]
	if is_question():
		change(title, owner_object, property, value, UndoRedo.MERGE_ENDS)
	else:
		var lines := get_lines().duplicate()
		lines[index] = JRPGLibrary.duplicate_resource(lines[index])
		lines[index].set(property, value)
		change(title, owner_object, &"lines", JRPGTalk.make_lines(lines), UndoRedo.MERGE_ENDS)
	refresh()

func add_line(index: int) -> void:
	if is_question() or owner_object == null:
		return
	var lines := get_lines().duplicate()
	lines.insert(index, JRPGTalk.make_line(JRPGTalk.guess_speaker(lines, index, default_speaker)))
	set_lines("Add a line", lines)
	focus_line(index)

func remove_line(index: int) -> void:
	var lines := get_lines().duplicate()
	lines.remove_at(index)
	set_lines("Delete a line", lines)

func move_line(index: int, way: int) -> void:
	var lines := get_lines().duplicate()
	if is_question() or index + way < 0 or index + way >= lines.size():
		return
	lines.insert(index + way, lines.pop_at(index))
	set_lines("Move a line", lines)
	focus_line(index + way)

func paste(script: String, index: int) -> void:
	var added := JRPGTalk.read_script(script)
	if added.is_empty():
		return
	var lines := get_lines().duplicate()
	for i in added.size():
		lines.insert(index + i, added[i])
	set_lines("Paste a script", lines)

func focus_line(index: int) -> void:
	rows[index].text.grab_focus()
	# The size of the new row is known later.
	scroll.ensure_control_visible.call_deferred(rows[index].root)

func set_speaker(index: int, speaker: String) -> void:
	change_line(index, &"speaker", speaker)
	refresh()

func remove_answer(index: int) -> void:
	var choices := get_choices().duplicate()
	choices.remove_at(index)
	change("Delete an answer", owner_object, &"choices", choices)
	refresh()

# --- Signals ---
func _on_speaker_chosen(item: int, index: int) -> void:
	var chosen := rows[index].speaker.get_item_text(item)
	if chosen == OTHER:
		naming = index
		refresh()
		name_edit.text = ""
		name_dialog.popup_centered()
		name_edit.grab_focus()
		return
	set_speaker(index, "" if item == 0 else chosen)

func _on_mood_chosen(item: int, index: int) -> void:
	change_line(index, &"mood", &"" if item == 0 else StringName(rows[index].mood.get_item_text(item)))

func _on_animation_chosen(item: int, index: int) -> void:
	change_line(index, &"animation", &"" if item == 0 else StringName(rows[index].animation.get_item_text(item)))

func _on_emote_chosen(item: int, index: int) -> void:
	change_line(index, &"emote", &"" if item == 0 else rows[index].emote.get_item_metadata(item))

func _on_effect_chosen(item: int, index: int) -> void:
	var edit_box := rows[index].text
	var from := get_letter(edit_box, edit_box.get_selection_from_line(), edit_box.get_selection_from_column()) if edit_box.has_selection() else 0
	var to := get_letter(edit_box, edit_box.get_selection_to_line(), edit_box.get_selection_to_column()) if edit_box.has_selection() else 0
	if not edit_box.has_selection() and not JRPGTalk.EFFECTS[item].has("end"):
		to = get_letter(edit_box, edit_box.get_caret_line(), edit_box.get_caret_column())
	change_line(index, &"text", JRPGTalk.add_effect(edit_box.text, JRPGTalk.EFFECTS[item], from, to))
	edit_box.grab_focus()

func get_letter(edit_box: TextEdit, row: int, column: int) -> int:
	var letters := column
	for i in row:
		letters += edit_box.get_line(i).length() + 1
	return letters

func _on_text_changed(index: int) -> void:
	change_line(index, &"text", rows[index].text.text)

func _on_text_input(event: InputEvent, index: int) -> void:
	if not event is InputEventKey or not event.pressed or is_question():
		return
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER] and not event.shift_pressed:
		rows[index].text.accept_event()
		add_line(index + 1)
	elif event.alt_pressed and event.keycode in [KEY_UP, KEY_DOWN]:
		rows[index].text.accept_event()
		move_line(index, -1 if event.keycode == KEY_UP else 1)
	elif event.is_command_or_control_pressed() and event.keycode == KEY_V and JRPGTalk.read_script(DisplayServer.clipboard_get()).size() > 1:
		rows[index].text.accept_event()
		paste(DisplayServer.clipboard_get(), index + 1)

func _on_answer_changed(text: String, index: int) -> void:
	change("Change the answer %d" % (index + 1), get_choices()[index], &"text", text, UndoRedo.MERGE_ENDS)

func _on_add_answer_pressed() -> void:
	var choice := JRPGLibrary.create(&"Choice")
	choice.set("text", "")
	change("Add an answer", owner_object, &"choices",
			Array(get_choices() + [choice], TYPE_OBJECT, &"Resource", JRPGLibrary.get_script_of(&"Choice")))
	refresh()
	answers[-1].grab_focus()
