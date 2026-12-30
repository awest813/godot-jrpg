## A member of the party in the main menu: the face, the level, the HP and the MP.
class_name MenuPlayerButton extends UIButton

const WAITING_COLOR := Color(1, 1, 1, 0.6)
const LOW_COLOR := Color(1.0, 0.6, 0.35)
const DOWN_COLOR := Color(1.0, 0.4, 0.4)
## Below this part of the HP, the number changes its colour.
const LOW_HP := 0.3
const STATUS_SIZE := Vector2(14, 14)

@export var menu_signals: MenuSignals

@onready var face: TextureRect = %Face
@onready var name_label: Label = %Name
@onready var level_label: Label = %Level
@onready var class_label: Label = %Class
@onready var status_container: HBoxContainer = %Status
@onready var hp_label: Label = %HPLabel
@onready var hp_bar: ProgressBar = %HPBar
@onready var mp_label: Label = %MPLabel
@onready var mp_bar: ProgressBar = %MPBar

var player: Player
## In the reserve.
var is_waiting: bool = false

func _ready() -> void:
	super()
	refresh()

func refresh() -> void:
	face.texture = player.face
	name_label.text = tr(player.name)
	level_label.text = "%s %d" % [tr("Lv."), player.level]
	class_label.text = tr("Waiting") if is_waiting else tr(player.player_class.name) if player.player_class else ""
	($Row as Control).modulate = WAITING_COLOR if is_waiting else Color.WHITE
	show_bar(hp_bar, hp_label, player.current_hp, player.get_max_hp())
	show_bar(mp_bar, mp_label, player.current_mp, player.get_max_mp())
	hp_label.modulate = get_hp_color(player.current_hp, player.get_max_hp())
	show_status(status_container, player)

static func show_bar(bar: ProgressBar, label: Label, value: int, maximum: int) -> void:
	bar.max_value = maximum
	bar.value = value
	label.text = "%d/%d" % [value, maximum]

static func get_hp_color(value: int, maximum: int) -> Color:
	return DOWN_COLOR if value <= 0 else LOW_COLOR if value < maximum * LOW_HP else Color.WHITE

static func show_status(container: Control, battler: Battler) -> void:
	MemberMenu.clear(container)
	for status in battler.status:
		var icon := TextureRect.new()
		icon.texture = status.icon
		icon.custom_minimum_size = STATUS_SIZE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		container.add_child(icon)

func _on_button_up() -> void:
	super()
	menu_signals.menu_player_selected.emit(player)
