## Asks how hard the new game will be. See [DifficultyList].
class_name MenuDifficulty extends Control

signal chosen(difficulty: Difficulty)

@export var row_scene: PackedScene

@onready var list: VBoxContainer = %List
@onready var description: Label = %Description

func _ready() -> void:
	MenuManager.register_menu(self)
	var options := DifficultyList.get_for_game()
	for difficulty in options.get_options():
		var button: Button = row_scene.instantiate()
		button.text = tr(difficulty.display_name)
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.get_node("Price").hide()
		button.focus_entered.connect(func(): description.text = tr(difficulty.description))
		button.pressed.connect(choose.bind(difficulty))
		list.add_child(button)
	MemberMenu.close_list(list)
	list.get_child(maxi(options.get_options().find(options.get_default()), 0)).grab_focus()

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

func choose(difficulty: Difficulty) -> void:
	chosen.emit(difficulty)
	queue_free()
