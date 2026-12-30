## A skill, an item or someone who waits, with what it costs.
class_name BattleActionButton extends UIButton

const COST_COLOR := Color(0.6, 0.78, 1.0)

@onready var cost_label: Label = %Cost

func show_action(action: BattleAction, is_ready: bool) -> void:
	set(&"text", tr(action.get_label()))
	set(&"icon", action.member.face if action is BattleActionSwap else action.get_data().icon)
	disabled = not action.can_use()
	cost_label.text = get_cost(action)
	cost_label.modulate = COST_COLOR if action is BattleActionSkill and not action.skill.is_strong else Color.WHITE
	if is_ready:
		cost_label.modulate = BattleActionMenu.READY_COLOR
		add_theme_color_override("font_color", BattleActionMenu.READY_COLOR)
		add_theme_color_override("font_focus_color", BattleActionMenu.READY_COLOR)
	cost_label.modulate.a = 0.45 if disabled else 1.0

func get_cost(action: BattleAction) -> String:
	if action is BattleActionSkill:
		if action.skill.is_strong:
			return tr("Ready") if action.can_use() else "%d%%" % action.actor.charge
		return tr("%d MP") % action.skill.mp_cost
	if action is BattleActionSwap:
		return "%s %d/%d" % [tr("HP"), action.member.current_hp, action.member.get_max_hp()]
	return "x%d" % action.inventory.items[action.item]
