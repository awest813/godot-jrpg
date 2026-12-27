## The names of who acts next, from top to bottom.
class_name BattleTurnList extends PanelContainer

## How many turns are shown after the current one.
const SIZE := 7
const PLAYER_COLOR := Color(0.65, 0.85, 1.0)
const ENEMY_COLOR := Color(1.0, 0.7, 0.65)

@onready var names: VBoxContainer = %TurnNames

func show_order(current: Battler, next: Array[Battler]) -> void:
	show()
	var order: Array[Battler] = [current]
	order.append_array(next)
	while names.get_child_count() < order.size():
		var label := Label.new()
		label.add_theme_font_size_override("font_size", 18)
		names.add_child(label)
	for i in names.get_child_count():
		var label: Label = names.get_child(i)
		label.visible = i < order.size()
		if label.visible:
			label.text = ("> " if i == 0 else "  ") + order[i].name
			label.modulate = PLAYER_COLOR if order[i] is Player else ENEMY_COLOR
