## The row of a player in the party panel. A click on it chooses it as a target.
class_name BattlePlayerUI extends BaseButton

const ACTIVE_COLOR := Color(1.0, 0.86, 0.45)
const DOWN_COLOR := Color(0.75, 0.4, 0.4)

@export var status_icon: PackedScene

@onready var hp_bar: Bar = %HPBar
@onready var mp_bar: Bar = %MPBar
@onready var current_hp_label: BarLabel = %CurrentHP
@onready var current_mp_label: BarLabel = %CurrentMP
@onready var name_label: Label = %Name
@onready var status_container: HBoxContainer = %StatusContainer
@onready var highlight: Panel = %Highlight

## The values shown, which are behind the real ones while an action is being played.
signal shown_hp_changed(value: int)
signal shown_mp_changed(value: int)

func setup(player: Player) -> void:
	name_label.text = player.name
	hp_bar.setup(player.get_max_hp(), player.current_hp, shown_hp_changed)
	mp_bar.setup(player.get_max_mp(), player.current_mp, shown_mp_changed)
	current_hp_label.setup(player.current_hp, shown_hp_changed)
	current_mp_label.setup(player.current_mp, shown_mp_changed)
	show_status(player.status)
	set_highlighted(false)
	set_active(false)

## Shows the HP, MP and status right after an event.
func update_values(event: BattleEvent) -> void:
	shown_hp_changed.emit(event.hp)
	shown_mp_changed.emit(event.mp)
	name_label.self_modulate = Color.WHITE if event.hp > 0 else DOWN_COLOR
	show_status(event.statuses)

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
