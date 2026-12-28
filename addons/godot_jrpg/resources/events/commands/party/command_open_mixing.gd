## Opens the menu where the party mixes things, and waits until the player leaves it.
class_name CommandOpenMixing extends Command

const EDITOR_MENU := "Party/Mix ingredients"
const EDITOR_TEXT := "Mix ingredients: {title}"

@export var title: String = "Cauldron"
## Only these can be made here, once they are known. Empty is every one that the party knows.
@export var recipes: Array[Recipe] = []
@export var menu: PackedScene = preload("res://addons/godot_jrpg/nodes/ui/menu/mixing/menu_mixing.tscn")

func execute(_context: CommandContext) -> void:
	var instance := menu.instantiate() as MenuMixing
	instance.title_text = title
	instance.allowed = recipes
	await EventRunner.show_menu(instance)
