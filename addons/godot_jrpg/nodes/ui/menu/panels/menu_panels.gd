## Spends the skill points of a member of the party in their [SkillBoard].
class_name MenuPanels extends MemberMenu

@onready var header: Label = %Header
@onready var points_label: Label = %Points
@onready var view: SkillBoardView = %Board
@onready var title_label: Label = %Title
@onready var description_label: Label = %Description
@onready var state_label: Label = %State
@onready var stats_view: StatsView = %Stats

func _ready() -> void:
	view.panel_focused.connect(_on_panel_focused)
	view.panel_pressed.connect(_on_panel_pressed)
	super()

func refresh() -> void:
	header.text = get_header()
	show_points()
	view.show_board(player)
	view.grab_focus()

## Only the ones who have a board.
func change_member(step: int) -> void:
	var members := GameManager.party.get_members().filter(func(member: Player): return member.skill_board != null)
	if members.size() > 1:
		player = members[posmod(members.find(player) + step, members.size())]
		refresh()

func show_points() -> void:
	points_label.text = tr("Skill points: %d") % player.get_skill_points()

func show_panel(panel: SkillPanel) -> void:
	title_label.text = panel.get_title() if panel else ""
	if panel == null:
		return
	var texts: PackedStringArray = [panel.get_description()]
	if panel.skill:
		if panel.skill.mp_cost:
			texts.append("%d %s" % [panel.skill.mp_cost, tr("MP")])
	if panel.get_bonus_text() and panel.get_bonus_text() != panel.get_title():
		texts.append(panel.get_bonus_text())
	description_label.text = "\n".join(Array(texts).filter(func(text: String): return text != ""))
	state_label.modulate = Color(1.0, 0.88, 0.5)
	if player.has_panel(panel):
		state_label.text = tr("Learned")
	elif player.can_learn_panel(panel):
		state_label.text = tr("Learn for %d points") % panel.cost
	else:
		state_label.modulate = Color(0.75, 0.78, 0.88)
		state_label.text = tr("Needs %d points") % panel.cost if player.is_panel_open(panel) else tr("Not connected yet")
	stats_view.show_stats(player, preview(panel))
	# A skill needs the room for its words.
	stats_view.visible = panel.skill == null

## The player with the panel, or null if it changes nothing.
func preview(panel: SkillPanel) -> Player:
	if player.has_panel(panel):
		return null
	var copy := player.create_runtime_copy() as Player
	copy.learned_panels.append(panel.id)
	copy.refresh_traits()
	return copy

# --- Signals ---
func _on_panel_focused(panel: SkillPanel) -> void:
	show_panel(panel)

func _on_panel_pressed(panel: SkillPanel) -> void:
	if not player.learn_panel(panel):
		if not player.has_panel(panel):
			Audio.play_sfx(Audio.sounds.denied)
		return
	Audio.play_sfx(Audio.sounds.panel_learned)
	view.light_up(panel)
	show_points()
	show_panel(panel)
