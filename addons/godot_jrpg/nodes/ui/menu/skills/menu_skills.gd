## The skills of a member of the party. The ones that heal can be used here too.
class_name MenuSkills extends MemberMenu

enum States {LIST, MEMBER}

@export var row_scene: PackedScene
@export var member_scene: PackedScene

@onready var header: Label = %Header
@onready var points_label: Label = %Points
@onready var list: VBoxContainer = %List
@onready var description: Label = %Description
@onready var details: Label = %Details
@onready var member_list: VBoxContainer = %Members

var state: States = States.LIST
var skills: Array[Skill] = []
## What is being used.
var chosen: Skill

func handle_back() -> bool:
	if state == States.MEMBER:
		go_to_list(chosen)
		return true
	return false

func change_member(step: int) -> void:
	if state == States.LIST:
		super(step)

func refresh() -> void:
	header.text = get_header()
	description.text = ""
	details.text = ""
	skills.assign(player.get_skills())
	skills.append_array(GameManager.party.get_team_skills(player))
	fill_list()
	fill_members()
	go_to_list()

# --- States ---
## Focuses the row of [param skill], or the first one.
func go_to_list(skill: Skill = null) -> void:
	state = States.LIST
	chosen = null
	if skills.is_empty():
		description.text = tr("%s has no skills yet.") % tr(player.name)
		member_list.hide()
		return
	(list.get_child(maxi(skills.find(skill), 0)) as Control).grab_focus()

func go_to_members(skill: Skill) -> void:
	chosen = skill
	state = States.MEMBER
	(member_list.get_child(0) as Control).grab_focus()

# --- Lists ---
func fill_list() -> void:
	clear(list)
	points_label.text = "%s %d/%d" % [tr("MP"), player.current_mp, player.get_max_mp()]
	for skill in skills:
		var row: Button = row_scene.instantiate()
		row.text = tr(skill.display_name)
		row.icon = skill.icon
		row.get_node("Price").text = "%s %d%%" % [tr("Charge"), player.charge] if skill.is_strong else tr("%d MP") % skill.mp_cost
		row.modulate.a = 1.0 if can_use(skill) else 0.55
		row.pressed.connect(_on_row_pressed.bind(skill))
		row.focus_entered.connect(_on_row_focused.bind(skill))
		list.add_child(row)
	close_list(list)

func fill_members() -> void:
	clear(member_list)
	for member in GameManager.party.get_members():
		var row: Button = member_scene.instantiate()
		row.custom_minimum_size.y = 40
		row.icon = member.face
		row.pressed.connect(_on_member_pressed.bind(member))
		member_list.add_child(row)
	close_list(member_list)
	update_members()

func update_members() -> void:
	var members: Array[Player] = GameManager.party.get_members()
	for i in members.size():
		var member := members[i]
		(member_list.get_child(i) as Button).text = "%s  %s\n%s %d/%d  %s %d/%d" % [tr(member.name),
				", ".join(member.status.map(func(status: Status): return tr(status.name))),
				tr("HP"), member.current_hp, member.get_max_hp(), tr("MP"), member.current_mp, member.get_max_mp()]

# --- Use ---
## Whether it works outside of a battle.
static func is_for_menu(skill: Skill) -> bool:
	return not skill is TeamSkill and skill.used_on != Skill.USED_ON.BATTLE and not skill.is_strong and not (skill.targets and skill.targets.side == Target.Side.ENEMIES) \
			and skill.effects != null and not skill.effects.entries.is_empty()

func can_use(skill: Skill) -> bool:
	return is_for_menu(skill) and player.is_alive() and player.current_mp >= skill.mp_cost

## Who gets it without asking. Empty if the player has to choose.
func get_fixed_targets(skill: Skill) -> Array[Player]:
	if skill.targets == null or skill.targets.side == Target.Side.SELF:
		return [player]
	if skill.targets.scope == Target.Scope.ALL:
		return GameManager.party.get_members()
	return []

## Returns false, spending nothing, if it would do nothing.
func use(skill: Skill, targets: Array[Player]) -> bool:
	var helped := targets.filter(func(target: Player): return is_useful(skill, target))
	if helped.is_empty():
		deny(tr("It would do nothing now."))
		return false
	for target: Player in helped:
		skill.apply_effects(target, player)
	skill.pay_cost(player)
	Audio.play_sfx(skill.vfx.sound if skill.vfx and skill.vfx.sound else Audio.sounds.heal)
	fill_list()
	update_members()
	return true

## The player chooses where on the map, and pays when they go.
func fly(skill: Skill) -> void:
	var flight := EffectTravel.find_in(skill.effects)
	var problem := MenuMap.get_problem(flight)
	if problem:
		deny(problem)
	else:
		MenuMap.open_to_fly(flight, skill.pay_cost.bind(player))

func is_useful(skill: Skill, target: Player) -> bool:
	return skill.effects.entries.any(func(effect: Effect): return effect and effect.is_useful(target))

func deny(text: String) -> void:
	details.text = text
	Audio.play_sfx(Audio.sounds.denied)

# --- Signals ---
func _on_row_focused(skill: Skill) -> void:
	state = States.LIST
	description.text = tr(skill.description)
	details.text = "" if is_for_menu(skill) else tr("Only in battle, with %s.") % skill.get_others_text(player) if skill is TeamSkill else tr("Only in battle.")
	member_list.visible = is_for_menu(skill) and EffectTravel.find_in(skill.effects) == null

func _on_row_pressed(skill: Skill) -> void:
	if not is_for_menu(skill):
		deny(tr("Only in battle."))
	elif not player.is_alive():
		deny(tr("%s can't do anything now.") % tr(player.name))
	elif player.current_mp < skill.mp_cost:
		deny(tr("There isn't enough MP."))
	elif EffectTravel.find_in(skill.effects):
		fly(skill)
	elif get_fixed_targets(skill).is_empty():
		go_to_members(skill)
	elif use(skill, get_fixed_targets(skill)):
		go_to_list(skill)

func _on_member_pressed(member: Player) -> void:
	if chosen == null or state != States.MEMBER or not use(chosen, [member]):
		return
	# Someone else may need it too.
	if not can_use(chosen):
		go_to_list(chosen)
