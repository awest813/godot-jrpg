## Saves the game in a new file or over another one.
class_name MenuSave extends SaveList

func list_saves() -> void:
	super()
	var slot := add_slot()
	slot.show_new()
	slot.pressed.connect(_on_new_file_button_pressed)
	options_list.move_child(slot, 0)
	# An old file can be written over, although it can't be opened.
	for old: SaveSlot in options_list.get_children():
		old.disabled = false
	focus_first()

func choose(path: String) -> void:
	if await MenuAsk.ask("Save over this file?", ["Save", "Don't save"]) == 0:
		save(path)

func save(path: String) -> void:
	GameManager.save_game(path)
	Audio.play_sfx(Audio.sounds.save)
	list_saves()
	title_label.text = tr("The game is saved.")
	# It is the newest one now.
	if options_list.get_child_count() > 1:
		(options_list.get_child(1) as Control).grab_focus()

func _on_new_file_button_pressed() -> void:
	save("")
