## The picture of someone in a battle, or the first letter of the name when there is none.
class_name BattleFace extends Panel

const PLAYER_COLOR := Color(0.45, 0.68, 1.0)
const ENEMY_COLOR := Color(1.0, 0.45, 0.4)
const DOWN_COLOR := Color(0.55, 0.45, 0.5)

@onready var picture: TextureRect = $Picture
@onready var letter: Label = $Letter

func show_battler(battler: Battler) -> void:
	picture.texture = battler.face
	letter.visible = battler.face == null
	letter.text = battler.name.left(1)
	letter.add_theme_font_size_override("font_size", int(custom_minimum_size.y * 0.6))
	self_modulate = PLAYER_COLOR if battler is Player else ENEMY_COLOR

func set_down(value: bool) -> void:
	picture.modulate = DOWN_COLOR if value else Color.WHITE
