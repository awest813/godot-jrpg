class_name TitleMenu extends Control

# Buttons
@onready var continue_button: Button = %Continue
@onready var new_game_button = %NewGame
@onready var load_game_button = %LoadGame
@onready var settings_button = %Settings
@onready var exit_button = %Exit
@onready var title_label: Label = $Title

@export var settings_scene: PackedScene
@export var load_scene: PackedScene
@export var difficulty_scene: PackedScene
@export var first_map: PackedScene

var menu: Node
## Empty if there is none that can be opened.
var newest_save: String = ""

func _ready() -> void:
	GameManager.change_game_state(GameManager.GameStates.TITLE)
	Audio.play_music(Audio.sounds.title_music, 0.0)
	if ProjectOptions.get_text(ProjectOptions.TITLE):
		title_label.text = ProjectOptions.get_text(ProjectOptions.TITLE)
	if SceneFlow.is_changing:
		await SceneFlow.transition_finished
	
	newest_save = find_newest_save()
	continue_button.visible = newest_save != ""
	continue_button.pressed.connect(_on_continue_button_pressed)
	new_game_button.pressed.connect(_on_new_game_button_pressed)
	load_game_button.pressed.connect(_on_load_game_button_pressed)
	settings_button.pressed.connect(_on_settings_button_pressed)
	exit_button.pressed.connect(_on_exit_button_pressed)
	
	if settings_scene == null:
		settings_button.disabled = true
		settings_button.focus_mode = Control.FOCUS_NONE

	MenuManager.register_menu(self)
	
	(continue_button if continue_button.visible else new_game_button).grab_focus()

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

## There is nothing behind the title, so cancel does nothing here.
func handle_back() -> bool:
	return true

func find_newest_save() -> String:
	for entry in SaveState.get_all_saves():
		var save := SaveState.read(entry.path)
		if save and save.is_compatible():
			return entry.path
	return ""

## The newest saved game, without the list.
func _on_continue_button_pressed() -> void:
	MenuLoad.open_game(newest_save)

func _on_new_game_button_pressed():
	if difficulty_scene == null or DifficultyList.get_for_game().get_options().size() < 2:
		start_game(DifficultyList.get_for_game().get_default())
		return
	menu = difficulty_scene.instantiate()
	menu.chosen.connect(start_game)
	get_tree().root.add_child(menu)

func start_game(difficulty: Difficulty) -> void:
	GameManager.start_new_game()
	GameManager.difficulty = difficulty
	SceneFlow.change_scene(ProjectOptions.get_resource(ProjectOptions.FIRST_MAP, first_map) as PackedScene, 4.0)

func _on_load_game_button_pressed():
	menu = load_scene.instantiate()
	get_tree().root.add_child(menu)

func _on_settings_button_pressed():
	menu = settings_scene.instantiate()
	get_tree().root.add_child(menu)

func _on_exit_button_pressed():
	get_tree().quit()
