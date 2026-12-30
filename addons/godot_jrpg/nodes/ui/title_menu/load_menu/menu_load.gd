## Opens a saved game, from the title.
class_name MenuLoad extends SaveList

const FADE_TIME := 1.0

func list_saves() -> void:
	super()
	if options_list.get_child_count() == 0:
		var label := Label.new()
		label.text = tr("There are no saved games yet.")
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		options_list.add_child(label)
	focus_first()

func choose(path: String) -> void:
	if await open_game(path):
		queue_free()
	else:
		focus_first()

## Returns false, with the same screen as before, if the file can't be opened.
static func open_game(path: String) -> bool:
	UI.set_ui_lock(true)
	await Fade.fade_out(FADE_TIME).finished
	if not GameManager.load_game(path):
		await Fade.fade_in(FADE_TIME).finished
		UI.set_ui_lock(false)
		return false
	GameManager.change_game_state(GameManager.GameStates.MAP)
	UI.set_ui_lock(false)
	Fade.fade_in(FADE_TIME)
	return true
