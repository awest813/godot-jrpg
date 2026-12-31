## A skill, an item or someone who waits, with what it costs.
class_name BattleActionButton extends UIButton

const FACE_SIZE := 28.0
const FONT_SIZES := Vector2i(14, 20)
## The icon and the margins around the name.
const AROUND := 62.0
const TEAM_ICON := preload("res://addons/godot_jrpg/assets/sprites/ui/menu/party.png")
const COST_COLOR := Color(0.6, 0.78, 1.0)

@export var face_scene: PackedScene

@onready var cost_label: Label = %Cost
@onready var faces: HBoxContainer = %Faces

func show_action(action: BattleAction, is_ready: bool) -> void:
	set(&"text", tr(action.get_label()))
	set(&"icon", action.member.face if action is BattleActionSwap else TEAM_ICON if action is BattleActionCallTeam else action.get_data().icon)
	disabled = not action.can_use()
	if action is BattleActionTeam:
		for member: Battler in action.get_others():
			add_face(member)
	elif action is BattleActionCallTeam:
		for helper: Battler in action.helpers:
			add_face(helper)
	cost_label.text = get_cost(action)
	cost_label.modulate = COST_COLOR if action is BattleActionSkill and not action.skill.is_strong else Color.WHITE
	if is_ready:
		cost_label.modulate = BattleActionMenu.READY_COLOR
		add_theme_color_override("font_color", BattleActionMenu.READY_COLOR)
		add_theme_color_override("font_focus_color", BattleActionMenu.READY_COLOR)
	cost_label.modulate.a = 0.45 if disabled else 1.0
	if not resized.is_connected(fit_name):
		resized.connect(fit_name)
	fit_name()

## A long name gets smaller instead of going under the cost.
func fit_name() -> void:
	var font := get_theme_font(&"font")
	var cost_size := font.get_string_size(cost_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, cost_label.get_theme_font_size(&"font_size")).x
	var space := size.x - AROUND - maxf(cost_size, faces.get_combined_minimum_size().x)
	var font_size := FONT_SIZES.y
	while font_size > FONT_SIZES.x and font.get_string_size(get(&"text"), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > space:
		font_size -= 1
	add_theme_font_size_override(&"font_size", font_size)

## Who helps.
func add_face(battler: Battler) -> void:
	var face := face_scene.instantiate() as BattleFace
	face.custom_minimum_size = Vector2(FACE_SIZE, FACE_SIZE)
	faces.add_child(face)
	face.show_battler(battler)
	face.modulate.a = 0.6 if disabled else 1.0

func get_cost(action: BattleAction) -> String:
	if action is BattleActionTeam or action is BattleActionCallTeam:
		# The faces are there, and the message says what is missing.
		return ""
	if action is BattleActionSkill:
		if action.skill.is_strong:
			return tr("Ready") if action.can_use() else "%d%%" % action.actor.charge
		return tr("%d MP") % action.skill.mp_cost
	if action is BattleActionSwap:
		return "%s %d/%d" % [tr("HP"), action.member.current_hp, action.member.get_max_hp()]
	return "x%d" % action.inventory.items[action.item]
