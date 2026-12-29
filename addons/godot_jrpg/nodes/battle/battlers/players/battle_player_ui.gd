## The row of a player in the party panel. A click on it chooses it as a target.
class_name BattlePlayerUI extends BaseButton

const ACTIVE_COLOR := Color(1.0, 0.86, 0.45)
const CHARGING_COLOR := Color(0.8, 0.55, 0.3)
const DOWN_COLOR := Color(0.75, 0.4, 0.4)

@export var status_icon: PackedScene

@onready var hp_bar: Bar = %HPBar
@onready var mp_bar: Bar = %MPBar
@onready var current_hp_label: BarLabel = %CurrentHP
@onready var current_mp_label: BarLabel = %CurrentMP
@onready var charge_bar: Bar = %ChargeBar
@onready var focus_label: Label = %Focus
@onready var order_label: Label = %Order
@onready var name_label: Label = %Name
@onready var status_container: HBoxContainer = %StatusContainer
@onready var highlight: Panel = %Highlight

## The values shown, which are behind the real ones while an action is being played.
signal shown_hp_changed(value: int)
signal shown_mp_changed(value: int)
signal shown_charge_changed(value: int)

func setup(player: Player) -> void:
	name_label.text = player.name
	hp_bar.setup(player.get_max_hp(), player.current_hp, shown_hp_changed)
	mp_bar.setup(player.get_max_mp(), player.current_mp, shown_mp_changed)
	current_hp_label.setup(player.current_hp, shown_hp_changed)
	current_mp_label.setup(player.current_mp, shown_mp_changed)
	charge_bar.setup(Battler.MAX_CHARGE, player.charge, shown_charge_changed)
	charge_bar.visible = player.has_strong_move()
	show_charge(player.charge)
	show_focus(player.focus)
	show_status(player.status)
	show_order(player.order)
	set_highlighted(false)
	set_active(false)

## Shows the HP, MP and status right after an event.
func update_values(event: BattleEvent) -> void:
	shown_hp_changed.emit(event.hp)
	shown_mp_changed.emit(event.mp)
	name_label.self_modulate = Color.WHITE if event.hp > 0 else DOWN_COLOR
	shown_charge_changed.emit(event.charge)
	show_charge(event.charge)
	show_focus(event.focus)
	show_status(event.statuses)

func show_charge(charge: int) -> void:
	charge_bar.self_modulate = ACTIVE_COLOR if charge == Battler.MAX_CHARGE else CHARGING_COLOR

func show_focus(focus: int) -> void:
	focus_label.text = "+%d" % focus if focus > 0 else ""

## Only of the ones who choose alone.
func show_order(order: PartyOrder) -> void:
	order_label.text = tr(order.display_name) if order else ""

func show_status(statuses: Array[Status]) -> void:
	for icon in status_container.get_children():
		status_container.remove_child(icon)
		icon.queue_free()
	for status in statuses:
		var icon := status_icon.instantiate() as TextureRect
		icon.texture = status.icon
		status_container.add_child(icon)

## Marks the player whose turn it is.
func set_active(value: bool) -> void:
	name_label.modulate = ACTIVE_COLOR if value else Color.WHITE

func set_highlighted(value: bool) -> void:
	highlight.visible = value
