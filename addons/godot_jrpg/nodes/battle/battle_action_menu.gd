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
		var button := action_button.instantiate() as Button
		button.text = get_text(action)
		button.icon = action.member.face if action is BattleActionSwap else action.get_data().icon
		button.disabled = not action.can_use()
		if is_strong(action) and action.can_use():
			button.add_theme_color_override("font_color", READY_COLOR)
			button.add_theme_color_override("font_focus_color", READY_COLOR)
		button.pressed.connect(action_chosen.emit.bind(action))
		button.focus_entered.connect(action_focused.emit.bind(action))
		grid.add_child(button)
	if grid.get_child_count() > 0:
		var index := actions.find(chosen)
		if index < 0:
			index = actions.find_custom(func(action: BattleAction): return action.can_use())
		grid.get_child(maxi(index, 0)).grab_focus()

func is_strong(action: BattleAction) -> bool:
	return action is BattleActionSkill and action.skill.is_strong

func get_text(action: BattleAction) -> String:
	if is_strong(action):
		return "%s (%s)" % [tr(action.get_label()), tr("Ready") if action.can_use() else "%d%%" % action.actor.charge]
	if action is BattleActionSkill:
		return "%s (%d MP)" % [tr(action.get_label()), action.skill.mp_cost]
	if action is BattleActionSwap:
		return tr("%s   HP %d/%d") % [action.get_label(), action.member.current_hp, action.member.get_max_hp()]
	return "%s x%d" % [tr(action.get_label()), action.inventory.items[action.item]]
