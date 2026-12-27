class_name BattlePlayerUI extends BattleBattlerUI

@export var status_icon: PackedScene

@onready var hp_bar: Bar = %HPBar
@onready var mp_bar: Bar = %MPBar
@onready var current_hp_label: BarLabel = %CurrentHP
@onready var current_mp_label: BarLabel = %CurrentMP
@onready var name_label: Label = $VBoxContainer/HBoxContainer/Name
@onready var status_container: HBoxContainer = %StatusContainer
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var player: Player
## The portrait shared by the whole party. It plays the hits.
var face: BattleFace

## The values shown, which are behind the real ones while an action is being played.
signal shown_hp_changed(value: int)
signal shown_mp_changed(value: int)

func setup(_player: Player, _face: BattleFace) -> void:
	player = _player
	face = _face
	focus_mode = FOCUS_NONE
	name_label.text = player.name
	hp_bar.setup(player.get_max_hp(), player.current_hp, shown_hp_changed)
	mp_bar.setup(player.get_max_mp(), player.current_mp, shown_mp_changed)
	current_hp_label.setup(player.current_hp, shown_hp_changed)
	current_mp_label.setup(player.current_mp, shown_mp_changed)
	show_status(player.status)

func update_values(event: BattleEvent) -> void:
	shown_hp_changed.emit(event.hp)
	shown_mp_changed.emit(event.mp)
	show_status(event.statuses)

func show_status(statuses: Array[Status]) -> void:
	for icon in status_container.get_children():
		status_container.remove_child(icon)
		icon.queue_free()
	for status in statuses:
		var icon := status_icon.instantiate() as TextureRect
		icon.texture = status.icon
		status_container.add_child(icon)

func set_highlighted(value: bool) -> void:
	if value == is_highlighted:
		return
	is_highlighted = value
	if value:
		animation_player.play("flash")
	else:
		animation_player.play("RESET")

func get_hit_position() -> Vector2:
	return face.get_global_rect().get_center()

func play_damage() -> void:
	face.texture = player.face
	await face.play_damage()

func play_target_flash(battler_flash: BattlerFlash) -> void:
	face.texture = player.face
	face.play_target_flash(battler_flash)
