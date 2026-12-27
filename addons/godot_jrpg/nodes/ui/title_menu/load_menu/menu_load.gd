class_name MenuLoad extends Control

@onready var options_list = %OptionsList

@export var old_file_button: PackedScene = preload("uid://crap7j7473tk8")

func _ready() -> void:
	MenuManager.register_menu(self)
	list_saves()

func _exit_tree():
	MenuManager.unregister_menu(self)

func list_saves() -> void:
	for child in options_list.get_children():
		child.queue_free()

	var saves = SaveState.get_all_saves()

	if saves.is_empty():
		create_label("No saved games found.")
		return

	for i in range(saves.size()):
		var instance = old_file_button.instantiate()
		options_list.add_child(instance)

		var btn = instance if instance is Button else instance.find_child("*Button*", true, false)
		var date_str = format_save_date(saves[i]["time"])

		var btn_res = SaveState.read(saves[i]["path"])
		var scene_name = btn_res.current_scene_path.get_file().get_basename() if btn_res and btn_res.current_scene_path != "" else "---"

		btn.text = "Load %s [%s] - %s" % [str(i + 1), date_str, scene_name]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.disabled = btn_res == null or not btn_res.is_compatible()
		btn.pressed.connect(func(): _on_load_selected(saves[i]["path"]))

	focus_first_save()

## Focus the newest save that can be loaded.
func focus_first_save() -> void:
	for button: Button in options_list.find_children("*", "Button", true, false):
		if not button.disabled and not button.is_queued_for_deletion():
			button.grab_focus()
			return

func format_save_date(t: Dictionary) -> String:
	return "%02d/%02d/%04d %02d:%02d" % [t.day, t.month, t.year, t.hour, t.minute]

func create_label(text: String) -> void:
	var lbl = Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	options_list.add_child(lbl)

func _on_load_selected(path: String) -> void:
	UI.set_ui_lock(true)
	await Fade.fade_out(4.0).finished
	if not GameManager.load_game(path):
		await Fade.fade_in(1.0).finished
		UI.set_ui_lock(false)
		focus_first_save()
		return
	GameManager.change_game_state(GameManager.GameStates.MAP)
	UI.set_ui_lock(false)
	Fade.fade_in(4.0)
	queue_free()
