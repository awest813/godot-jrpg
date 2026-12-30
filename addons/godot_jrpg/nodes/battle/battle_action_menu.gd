## The list of skills or items.
class_name BattleActionMenu extends PanelContainer

signal action_chosen(action: BattleAction)
signal action_focused(action: BattleAction)

## A strong move that can be done now.
const READY_COLOR := Color(1.0, 0.86, 0.45)

@export var action_button: PackedScene

@onready var grid: GridContainer = %ActionsGrid

## [param chosen] gets the cursor, or the first one that can be used.
func open(actions: Array[BattleAction], chosen: BattleAction = null) -> void:
	for button in grid.get_children():
		grid.remove_child(button)
		button.queue_free()
	for action in actions:
		var button := action_button.instantiate() as BattleActionButton
		button.pressed.connect(action_chosen.emit.bind(action))
		button.focus_entered.connect(action_focused.emit.bind(action))
		grid.add_child(button)
		button.show_action(action, is_strong(action) and action.can_use())
	if grid.get_child_count() > 0:
		var index := actions.find(chosen)
		if index < 0:
			index = actions.find_custom(func(action: BattleAction): return action.can_use())
		grid.get_child(maxi(index, 0)).grab_focus()

func is_strong(action: BattleAction) -> bool:
	return action is BattleActionSkill and action.skill.is_strong
