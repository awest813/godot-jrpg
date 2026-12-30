## Everything about a member of the party: the body, the stats, what they wear and what they resist.
class_name MenuStatus extends MemberMenu

const TITLE_COLOR := Color(1.0, 0.86, 0.45)

@export var status_icon: PackedScene
@export var row_scene: PackedScene

@onready var header: Label = %Header
@onready var view: MonsterView = %View
@onready var status_container: HBoxContainer = %StatusContainer
@onready var hp_label: Label = %HPLabel
@onready var hp_bar: ProgressBar = %HPBar
@onready var mp_label: Label = %MPLabel
@onready var mp_bar: ProgressBar = %MPBar
@onready var xp_label: Label = %XPLabel
@onready var xp_bar: ProgressBar = %XPBar
@onready var stats_view: StatsView = %StatsView
@onready var slot_list: VBoxContainer = %Slots
@onready var details: RichTextLabel = %Details

func _ready() -> void:
	super()
	# The bars above have them.
	for stat: String in ["max_hp", "max_mp"]:
		stats_view.hide_stat(stat)

func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if not UI.is_locked and event.is_action_pressed("ui_accept"):
		view.play_gesture()

func refresh() -> void:
	header.text = get_header()
	if player.second_class:
		header.text += "   + " + tr(player.second_class.name)
	view.show_player(player)
	MenuPlayerButton.show_bar(hp_bar, hp_label, player.current_hp, player.get_max_hp())
	MenuPlayerButton.show_bar(mp_bar, mp_label, player.current_mp, player.get_max_mp())
	hp_label.modulate = MenuPlayerButton.get_hp_color(player.current_hp, player.get_max_hp())
	xp_bar.max_value = player.get_required_xp()
	xp_bar.value = player.xp
	xp_label.text = tr("%d XP") % maxi(player.get_required_xp() - player.xp, 0)
	stats_view.show_stats(player)
	set_status()
	show_equipment()
	show_details()

func set_status() -> void:
	clear(status_container)
	status_container.visible = not player.status.is_empty()
	for status in player.status:
		var icon := status_icon.instantiate() as TextureRect
		icon.texture = status.icon
		icon.tooltip_text = tr(status.name)
		status_container.add_child(icon)

func show_equipment() -> void:
	clear(slot_list)
	for slot_name in EquipmentSlots.SLOT_NAMES:
		var item: ItemEquippable = player.equip.get(slot_name).item
		var row: Button = row_scene.instantiate()
		row.focus_mode = Control.FOCUS_NONE
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.text = tr(item.display_name) if item else "---"
		row.icon = item.icon if item else null
		row.get_node("Price").text = "" if item else tr(slot_name.capitalize())
		row.modulate.a = 1.0 if item else 0.5
		slot_list.add_child(row)

func show_details() -> void:
	details.clear()
	if player.status:
		add_line(tr("Condition"), ", ".join(player.status.map(func(status: Status): return tr(status.name))))
	var bond := GameManager.bonds.find_bond(player) as Bond
	if bond and GameManager.bonds.is_known(bond):
		add_line(tr("Bond"), GameManager.bonds.get_title(bond))
	if player.skill_board:
		add_line(tr("Skill points"), str(player.get_skill_points()))
	add_line(tr("Skills"), ", ".join(player.get_skills().map(func(skill: Skill): return tr(skill.display_name))))

func add_line(label: String, text: String) -> void:
	if text == "":
		return
	if details.get_parsed_text():
		details.newline()
	details.push_color(TITLE_COLOR)
	details.add_text(label + "  ")
	details.pop()
	details.add_text(text)
