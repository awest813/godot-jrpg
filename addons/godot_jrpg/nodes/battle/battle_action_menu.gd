## The list of skills or items.
class_name BattleActionMenu extends PanelContainer

signal action_chosen(action: BattleAction)
signal action_focused(action: BattleAction)

@export var action_button: PackedScene

@onready var grid: GridContainer = %ActionsGrid

func open(actions: Array[BattleAction]) -> void:
	for button in grid.get_children():
		grid.remove_child(button)
		button.queue_free()
	for action in actions:
		var button := action_button.instantiate() as Button
		button.text = get_text(action)
		button.icon = action.member.face if action is BattleActionSwap else action.get_data().icon
		button.disabled = not action.can_use()
		button.pressed.connect(action_chosen.emit.bind(action))
		button.focus_entered.connect(action_focused.emit.bind(action))
		grid.add_child(button)
	if grid.get_child_count() > 0:
		grid.get_child(0).grab_focus()

func get_text(action: BattleAction) -> String:
	if action is BattleActionSkill:
		return "%s (%d MP)" % [tr(action.get_label()), action.skill.mp_cost]
	if action is BattleActionSwap:
		return tr("%s   HP %d/%d") % [action.get_label(), action.member.current_hp, action.member.get_max_hp()]
	return "%s x%d" % [tr(action.get_label()), action.inventory.items[action.item]]
