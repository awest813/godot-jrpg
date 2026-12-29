## Tells the party how to fight. See [PartyOrder].
class_name MenuOrders extends Control

@onready var list: OrderList = %List
@onready var help: Label = %Help

func _ready() -> void:
	MenuManager.register_menu(self)
	list.described.connect(_on_described)
	list.open(GameManager.party.get_members())

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

func _on_described(text: String) -> void:
	help.text = text
