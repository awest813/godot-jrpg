## Opens a shop and waits until the player leaves it.
class_name CommandOpenShop extends Command

const EDITOR_MENU := "Party/Open a shop"
const EDITOR_TEXT := "Shop: {shop}"
const EDITOR_REQUIRED: PackedStringArray = ["shop"]

@export var shop: Shop
@export var menu: PackedScene = preload("res://addons/godot_jrpg/nodes/ui/menu/shop/menu_shop.tscn")

func execute(_context: CommandContext) -> void:
	var instance := menu.instantiate() as MenuShop
	instance.shop = shop
	await EventRunner.show_menu(instance)
