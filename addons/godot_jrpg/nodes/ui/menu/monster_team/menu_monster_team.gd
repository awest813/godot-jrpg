## The monsters that joined the player. Pressing one puts it in the team that fights in the arenas, or takes it out.
## See [MonsterTeam].
class_name MenuMonsterTeam extends Control

@export var row_scene: PackedScene

@onready var count: Label = %Count
@onready var list: VBoxContainer = %List
@onready var view: MonsterView = %View
@onready var name_label: Label = %Name
@onready var details: RichTextLabel = %Details
@onready var message: Label = %Message
@onready var hints: KeyHints = %Hints

var team: MonsterTeam = GameManager.monster_team
var rows: Dictionary[TeamMonster, Button] = {}

func _ready() -> void:
	MenuManager.register_menu(self)
	for monster in team.members:
		var row: Button = row_scene.instantiate()
		row.text = tr(monster.get_title())
		row.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.focus_entered.connect(show_monster.bind(monster))
		row.pressed.connect(_on_row_pressed.bind(monster))
		list.add_child(row)
		rows[monster] = row
	MemberMenu.close_list(list)
	update_rows()
	if rows:
		(list.get_child(0) as Control).grab_focus()
	else:
		view.show_body(null)
		name_label.text = ""
		details.add_text(tr("No monster has joined you yet."))
		hints.pattern = "{cancel}: back"

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

## The number is the place in the team.
func update_rows() -> void:
	count.text = "%d/%d" % [team.fighters.size(), MonsterTeam.SIZE]
	for monster in rows:
		var place := team.fighters.find(monster) + 1
		(rows[monster].get_node("Price") as Label).text = str(place) if place > 0 else ""
		if place > 0:
			rows[monster].add_theme_color_override("font_color", MenuMonsters.TITLE_COLOR)
		else:
			rows[monster].remove_theme_color_override("font_color")

func show_monster(monster: TeamMonster) -> void:
	message.text = ""
	show_hints(monster)
	view.show_body(monster.enemy.visual)
	name_label.text = tr(monster.get_title())
	var level := team.get_level(monster)
	var fighter := monster.create_fighter(level)
	details.clear()
	details.scroll_to_line(0)
	if monster.description:
		details.add_text(tr(monster.description))
		details.newline()
	add_line(tr("Kind"), tr(monster.enemy.name))
	add_line(tr("Level"), str(level))
	var left := team.get_wins_left(monster)
	details.push_color(MenuMonsters.DIM)
	details.add_text("  " + (tr("the highest") if left == 0 else tr("next in 1 victory") if left == 1 else tr("next in %d victories") % left))
	details.pop()
	details.newline()
	var stats := fighter.stats
	details.push_table(2)
	for column in 2:
		details.set_table_column_expand(column, true, 5 + column)
	for pair: Array in [[stats.hp, fighter.get_max_hp()], [stats.mp, fighter.get_max_mp()], [stats.attack, fighter.get_attack()],
			[stats.defense, fighter.get_defense()], [stats.speed, fighter.get_speed()], [stats.intelligence, fighter.get_intelligence()]]:
		details.push_cell()
		details.set_cell_padding(MenuMonsters.CELL_PADDING)
		add_pair(tr(pair[0].display_name), str(pair[1]))
		details.pop()
	details.pop()
	var skills := fighter.get_skills()
	if skills:
		add_line(tr("Skills"), ", ".join(skills.map(func(skill: Skill): return tr(skill.display_name))))

func show_hints(monster: TeamMonster) -> void:
	hints.pattern = "{ui_accept}: take out   {cancel}: back" if team.fighters.has(monster) else "{ui_accept}: put in the team   {cancel}: back"

func add_line(label: String, text: String) -> void:
	details.newline()
	add_pair(label, text)

func add_pair(label: String, text: String) -> void:
	details.push_color(MenuMonsters.TITLE_COLOR)
	details.add_text(label + "  ")
	details.pop()
	details.add_text(text)

func _on_row_pressed(monster: TeamMonster) -> void:
	if not team.toggle(monster):
		Audio.play_sfx(Audio.sounds.denied)
		message.text = tr("The team is full. Take somebody out first.")
		return
	message.text = ""
	update_rows()
	show_hints(monster)
	if team.fighters.has(monster):
		view.play_gesture()
