## Buys and sells in a [Shop]. The player chooses to buy or sell, then the thing, and then how many.
class_name MenuShop extends Control

enum States {MODE, LIST, AMOUNT}

## The stats that an equipment can change, and how they are called.
const STATS: Dictionary[String, String] = {
	"max_hp": "HP", "max_mp": "MP", "attack": "Attack", "defense": "Defense", "intelligence": "Intelligence",
	"speed": "Speed", "accuracy": "Accuracy", "evasion": "Evasion", "luck": "Luck",
}

## How much each direction changes the amount.
const STEPS: Dictionary[String, int] = {"ui_left": -1, "ui_right": 1, "ui_up": 10, "ui_down": -10}

@export var shop: Shop
@export var row_scene: PackedScene

@onready var title: Label = %Title
@onready var buy_button: Button = %Buy
@onready var sell_button: Button = %Sell
@onready var money_label: Label = %Money
@onready var list: VBoxContainer = %List
@onready var description: Label = %Description
@onready var owned: Label = %Owned
@onready var members: Label = %Members
@onready var amount_bar: HBoxContainer = %AmountBar
@onready var less_button: Button = %Less
@onready var confirm_button: Button = %Confirm
@onready var more_button: Button = %More

var party: Party = GameManager.party
var state: States = States.MODE
var is_selling: bool = false
## What the rows of the list are.
var things: Array[Stuff] = []
var chosen: Stuff
var amount: int = 1

func _ready() -> void:
	MenuManager.register_menu(self)
	title.text = tr(shop.display_name)
	sell_button.visible = shop.sell_rate > 0.0
	buy_button.pressed.connect(_on_mode_pressed.bind(false))
	sell_button.pressed.connect(_on_mode_pressed.bind(true))
	buy_button.focus_entered.connect(_on_mode_focused.bind(false))
	sell_button.focus_entered.connect(_on_mode_focused.bind(true))
	confirm_button.pressed.connect(_on_confirm_pressed)
	confirm_button.gui_input.connect(_on_confirm_gui_input)
	less_button.pressed.connect(change_amount.bind(-1))
	more_button.pressed.connect(change_amount.bind(1))
	buy_button.grab_focus()

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

func handle_back() -> bool:
	match state:
		States.AMOUNT:
			go_to_list(chosen)
			return true
		States.LIST:
			go_to_mode()
			return true
	return false

# --- States ---
func go_to_mode() -> void:
	state = States.MODE
	amount_bar.hide()
	(sell_button if is_selling else buy_button).grab_focus()

## Focuses the row of [param stuff], or the first one.
func go_to_list(stuff: Stuff = null) -> void:
	if things.is_empty():
		go_to_mode()
		return
	state = States.LIST
	amount_bar.hide()
	list.get_child(maxi(things.find(stuff), 0)).grab_focus()

func go_to_amount() -> void:
	state = States.AMOUNT
	amount = 1
	amount_bar.show()
	change_amount(0)
	confirm_button.grab_focus()

# --- List ---
func fill_list() -> void:
	for row in list.get_children():
		list.remove_child(row)
		row.queue_free()
	things.clear()
	if is_selling:
		things.append_array(party.inventory.items.keys())
		things.append_array(party.inventory.equippables.keys())
	else:
		things.append_array(shop.stock.filter(func(stuff: Stuff): return stuff != null))
	for stuff in things:
		var row: Button = row_scene.instantiate()
		row.text = tr(stuff.display_name)
		row.icon = stuff.icon
		row.pressed.connect(_on_row_pressed.bind(stuff))
		row.focus_entered.connect(_on_row_focused.bind(stuff))
		list.add_child(row)
	if things:
		# The list has its own beginning and end.
		var first := list.get_child(0) as Button
		var last := list.get_child(-1) as Button
		first.focus_neighbor_top = first.get_path()
		last.focus_neighbor_bottom = last.get_path()
		for row: Button in list.get_children():
			row.focus_neighbor_left = row.get_path()
			row.focus_neighbor_right = row.get_path()
	update_rows()

## The prices, and which things can't be bought or sold now.
func update_rows() -> void:
	money_label.text = "%d %s" % [party.money, tr(GameManager.money_name)]
	for i in things.size():
		var stuff := things[i]
		var row := list.get_child(i)
		var price: Label = row.get_node("Price")
		if is_selling:
			price.text = str(shop.get_sell_price(stuff)) if shop.can_sell(stuff) else "---"
			row.text = "%s x%d" % [tr(stuff.display_name), party.inventory.get_amount(stuff)]
		else:
			price.text = str(shop.get_buy_price(stuff))
		row.modulate.a = 1.0 if get_max_amount(stuff) > 0 else 0.45

func get_max_amount(stuff: Stuff) -> int:
	return shop.get_max_sell(party, stuff) if is_selling else shop.get_max_buy(party, stuff)

# --- Details ---
func show_details(stuff: Stuff) -> void:
	description.text = tr(stuff.description)
	owned.text = tr("You have: %d") % party.inventory.get_amount(stuff)
	var lines: PackedStringArray = []
	if stuff is ItemEquippable:
		for player in party.get_members():
			lines.append("%s: %s" % [tr(player.name), compare(player, stuff)])
	members.text = "\n".join(lines)

func clear_details() -> void:
	description.text = tr("There is nothing here.") if things.is_empty() else ""
	owned.text = ""
	members.text = ""

## What changes for a player who wears it.
func compare(player: Player, item: ItemEquippable) -> String:
	if player.equip.get_slot_for(item).item == item:
		return tr("wears it")
	var preview := player.create_runtime_copy() as Player
	preview.change_equipment(preview.equip.get_slot_for(item), item)
	var changes: PackedStringArray = []
	for stat in STATS:
		var difference: int = preview.call("get_" + stat) - player.call("get_" + stat)
		if difference:
			changes.append("%s %+d" % [tr(STATS[stat]), difference])
	return ", ".join(changes) if changes else tr("no change")

# --- Amount ---
func change_amount(change: int) -> void:
	amount = clampi(amount + change, 1, get_max_amount(chosen))
	var price := shop.get_sell_price(chosen) if is_selling else shop.get_buy_price(chosen)
	confirm_button.text = "%s %d: %d %s" % [tr("Sell") if is_selling else tr("Buy"), amount, price * amount, tr(GameManager.money_name)]

# --- Signals ---
func _on_mode_focused(sells: bool) -> void:
	state = States.MODE
	amount_bar.hide()
	is_selling = sells
	fill_list()
	clear_details()

func _on_mode_pressed(sells: bool) -> void:
	is_selling = sells
	go_to_list()

func _on_row_focused(stuff: Stuff) -> void:
	state = States.LIST
	amount_bar.hide()
	show_details(stuff)

func _on_row_pressed(stuff: Stuff) -> void:
	chosen = stuff
	state = States.LIST
	amount_bar.hide()
	if get_max_amount(stuff) > 0:
		go_to_amount()
	elif is_selling:
		description.text = tr("Nobody here wants this.")
	elif party.inventory.get_amount(stuff) >= Shop.MAX_AMOUNT:
		description.text = tr("You can't carry more.")
	else:
		description.text = tr("You don't have enough %s.") % tr(GameManager.money_name)

func _on_confirm_pressed() -> void:
	if is_selling:
		shop.sell(party, chosen, amount)
		var index := things.find(chosen)
		fill_list()
		if things.is_empty():
			clear_details()
		go_to_list(chosen if things.has(chosen) else things[mini(index, things.size() - 1)] if things else null)
	else:
		shop.buy(party, chosen, amount)
		update_rows()
		go_to_list(chosen)

## The four directions change the amount: one by one, or ten by ten.
func _on_confirm_gui_input(event: InputEvent) -> void:
	for action: String in STEPS:
		if event.is_action_pressed(action, true):
			change_amount(STEPS[action])
			confirm_button.accept_event()
			return
