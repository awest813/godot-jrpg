## Changes what a member of the party wears: first the slot, then something of the inventory for it.
class_name MenuEquip extends MemberMenu

enum States {SLOT, ITEM}

@export var row_scene: PackedScene

@onready var header: Label = %Header
@onready var slot_list: VBoxContainer = %Slots
@onready var best_button: Button = %Best
@onready var clear_button: Button = %Clear
@onready var item_scroll: ScrollContainer = %ItemScroll
@onready var item_list: VBoxContainer = %Items
@onready var stats_view: StatsView = %Stats
@onready var description: Label = %Description

var state: States = States.SLOT
## Which slot was chosen last.
var slot_index: int = 0
## What the rows of the list are. Null takes off what is in the slot.
var items: Array[ItemEquippable] = []

func _ready() -> void:
	best_button.pressed.connect(_on_best_pressed)
	clear_button.pressed.connect(_on_clear_pressed)
	for button: Button in [best_button, clear_button]:
		button.focus_entered.connect(_on_command_focused)
	super()

func handle_back() -> bool:
	if state == States.SLOT:
		return false
	go_to_slots()
	return true

func refresh() -> void:
	header.text = get_header()
	fill_slots()
	go_to_slots()

func get_inventory() -> Inventory:
	return GameManager.party.inventory

func get_slot() -> EquipmentSlot:
	return player.equip.get_slots()[slot_index]

# --- Slots ---
func fill_slots() -> void:
	clear(slot_list)
	var slots := player.equip.get_slots()
	for i in slots.size():
		var item: ItemEquippable = slots[i].item
		var row: Button = row_scene.instantiate()
		row.text = tr(item.display_name) if item else "---"
		row.icon = item.icon if item else null
		row.get_node("Price").text = "" if item else tr(EquipmentSlots.SLOT_NAMES[i].capitalize())
		row.get_node("Price").modulate.a = 0.6
		row.pressed.connect(_on_slot_pressed.bind(i))
		row.focus_entered.connect(_on_slot_focused.bind(i))
		slot_list.add_child(row)
	var rows := slot_list.get_children()
	for i in rows.size():
		rows[i].focus_neighbor_right = rows[i].get_path()
		rows[i].focus_neighbor_left = rows[i].get_path()

func go_to_slots() -> void:
	state = States.SLOT
	slot_list.get_child(slot_index).grab_focus()

# --- Items ---
func fill_items() -> void:
	clear(item_list)
	items.clear()
	if get_slot().item:
		items.append(null)
	for item in get_inventory().get_equippables_for(EquipmentSlots.SLOT_NAMES[slot_index]):
		items.append(item)
	for item in items:
		var row: Button = row_scene.instantiate()
		row.text = tr(item.display_name) if item else tr("Take off")
		row.icon = item.icon if item else null
		row.get_node("Price").text = "x%d" % get_inventory().get_amount(item) if item else ""
		row.modulate.a = 1.0 if item == null or player.can_equip(item) else 0.45
		row.pressed.connect(_on_item_pressed.bind(item))
		row.focus_entered.connect(_on_item_focused.bind(item))
		item_list.add_child(row)
	close_list(item_list)

func show_description(item: ItemEquippable) -> void:
	description.text = ""
	if item:
		var details := StatsView.describe(item)
		description.text = tr(item.description) + ("  (%s)" % details if details else "")

# --- Signals ---
func _on_slot_focused(index: int) -> void:
	state = States.SLOT
	slot_index = index
	fill_items()
	stats_view.show_stats(player)
	show_description(get_slot().item)

func _on_slot_pressed(index: int) -> void:
	slot_index = index
	if items:
		state = States.ITEM
		item_list.get_child(0).grab_focus()
	else:
		description.text = tr("There is nothing here.")

func _on_item_focused(item: ItemEquippable) -> void:
	state = States.ITEM
	show_description(item)
	if item and not player.can_equip(item):
		stats_view.show_stats(player)
	else:
		stats_view.show_stats(player, player.preview_equipment(get_slot(), item))

func _on_item_pressed(item: ItemEquippable) -> void:
	if item == null:
		player.take_off(get_slot(), get_inventory())
	elif not player.wear(item, get_inventory()):
		description.text = tr("%s can't use this.") % tr(player.name)
		Audio.play_sfx(Audio.sounds.denied)
		return
	Audio.play_sfx(Audio.sounds.equip)
	refresh()

func _on_command_focused() -> void:
	state = States.SLOT
	clear(item_list)
	stats_view.show_stats(player)
	description.text = ""

func _on_best_pressed() -> void:
	player.wear_best(get_inventory())
	Audio.play_sfx(Audio.sounds.equip)
	refresh()

func _on_clear_pressed() -> void:
	for slot in player.equip.get_slots():
		player.take_off(slot, get_inventory())
	Audio.play_sfx(Audio.sounds.equip)
	refresh()
