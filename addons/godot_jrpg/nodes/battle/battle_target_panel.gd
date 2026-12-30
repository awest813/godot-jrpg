## Who is being chosen as a target: the status, what the player knows, and the HP of a friend.
class_name BattleTargetPanel extends PanelContainer

const GOOD_COLOR := Color(1.0, 0.8, 0.35)
const BAD_COLOR := Color(0.65, 0.78, 0.95)

@export var status_icon: PackedScene

@onready var name_label: Label = %TargetName
@onready var hp_label: Label = %TargetHP
@onready var status_container: HBoxContainer = %TargetStatus
@onready var note_label: Label = %TargetNote

func show_one(target: Battler, note: String, is_good: bool) -> void:
	name_label.text = target.name
	hp_label.visible = target is Player
	if target is Player:
		hp_label.text = "%s %d/%d" % [tr("HP"), target.current_hp, target.get_max_hp()]
		hp_label.modulate = MenuPlayerButton.get_hp_color(target.current_hp, target.get_max_hp())
	MemberMenu.clear(status_container)
	for status in target.status:
		var icon := status_icon.instantiate() as TextureRect
		icon.texture = status.icon
		status_container.add_child(icon)
	note_label.text = note
	note_label.visible = note != ""
	note_label.modulate = GOOD_COLOR if is_good else BAD_COLOR
	show()

func show_many(text: String) -> void:
	name_label.text = text
	hp_label.hide()
	note_label.hide()
	MemberMenu.clear(status_container)
	show()
