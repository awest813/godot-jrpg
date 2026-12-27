class_name CommandOpenSaveMenu extends Command

const EDITOR_MENU := "Map/Open the save menu"
const EDITOR_TEXT := "Open the save menu"

@export var menu: PackedScene = preload("res://addons/godot_jrpg/nodes/ui/menu/save/menu_save.tscn")

func execute(_context: CommandContext) -> void:
	GameManager.change_game_state(GameManager.GameStates.MENU)
	var instance := menu.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(instance)
	await instance.tree_exited
	# Closing a menu lets the player walk, but the event goes on.
	GameManager.change_game_state(GameManager.GameStates.MAP_ACT)
