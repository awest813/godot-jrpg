## Lets the player save the game.
class_name CommandOpenSaveMenu extends Command

const EDITOR_MENU := "Map/Open the save menu"
const EDITOR_TEXT := "Open the save menu"

@export var menu: PackedScene = preload("res://addons/godot_jrpg/nodes/ui/menu/save/menu_save.tscn")

func execute(_context: CommandContext) -> void:
	await EventRunner.show_menu(menu.instantiate())
