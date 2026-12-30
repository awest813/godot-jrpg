## The faces of who acts next, from top to bottom. The first one is acting now.
class_name BattleTurnList extends PanelContainer

## How many turns are shown after the current one.
const SIZE := 7

@export var row_scene: PackedScene
@export var current_row_scene: PackedScene

@onready var names: VBoxContainer = %TurnNames

## Marks the turns of [param targets], and the next one of whoever is acting.
func show_order(current: Battler, next: Array[Battler], targets: Array[Battler] = []) -> void:
	show()
	var order: Array[Battler] = [current]
	order.append_array(next)
	while names.get_child_count() < order.size():
		names.add_child((row_scene if names.get_child_count() else current_row_scene).instantiate())
	var next_turn := order.find(current, 1)
	for i in names.get_child_count():
		var row: BattleTurnRow = names.get_child(i)
		row.visible = i < order.size()
		if row.visible:
			row.show_turn(order[i], i > 0 and order[i] in targets, i == next_turn or i == 0)
