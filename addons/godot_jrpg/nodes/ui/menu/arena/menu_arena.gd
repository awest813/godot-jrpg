## The ranks of an [Arena], each one with its poster. It closes when the player chooses one, and [CommandOpenArena] does the rest.
class_name MenuArena extends Control

signal rank_chosen(rank: ArenaRank)

const STATES: Dictionary[Arena.State, String] = {Arena.State.OPEN: "", Arena.State.WON: "Won", Arena.State.CLOSED: "Closed"}

const TEAM_MENU := "res://addons/godot_jrpg/nodes/ui/menu/monster_team/menu_monster_team.tscn"

@export var row_scene: PackedScene

@onready var title: Label = %Title
@onready var money: Label = %Money
@onready var list: VBoxContainer = %List
@onready var name_label: Label = %Name
@onready var details: RichTextLabel = %Details
@onready var stamp: Label = %Stamp
@onready var message: Label = %Message
@onready var hints: KeyHints = %Hints

var arena: Arena
var party: Party = GameManager.party
## Where the player chooses the monsters that fight, if this is their arena.
var team_row: Button

func _ready() -> void:
	MenuManager.register_menu(self)
	title.text = tr(arena.display_name)
	money.text = "%d %s" % [party.money, tr(GameManager.money_name)]
	stamp.text = tr("WON")
	var first: Control = null
	for rank in arena.ranks:
		var state := arena.get_state(rank)
		var row: Button = row_scene.instantiate()
		row.text = tr(rank.display_name)
		row.modulate.a = 0.5 if state == Arena.State.CLOSED else 1.0
		(row.get_node("Price") as Label).text = tr(STATES[state])
		row.focus_entered.connect(show_rank.bind(rank))
		row.pressed.connect(_on_rank_pressed.bind(rank))
		list.add_child(row)
		# The next one to win.
		if first == null or state == Arena.State.OPEN:
			first = row
	if arena.is_for_monsters():
		add_team_row()
	MemberMenu.close_list(list)
	if first:
		first.grab_focus()

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

func add_team_row() -> void:
	team_row = row_scene.instantiate()
	team_row.text = tr("Your team")
	team_row.focus_entered.connect(show_team)
	team_row.pressed.connect(_on_team_pressed)
	list.add_child(team_row)
	count_team()

func count_team() -> void:
	(team_row.get_node("Price") as Label).text = "%d/%d" % [GameManager.monster_team.fighters.size(), MonsterTeam.SIZE]

func show_team() -> void:
	message.text = ""
	hints.pattern = "{ui_accept}: choose   {cancel}: leave"
	name_label.text = tr("Your team")
	stamp.hide()
	details.clear()
	var team: MonsterTeam = GameManager.monster_team
	for monster in team.fighters:
		add_text(tr("%s, level %d") % [tr(monster.get_title()), team.get_level(monster)] + "\n", MenuBoard.INK)
	if team.fighters.is_empty():
		add_text(tr("Nobody. Your monsters fight here, not you.") + "\n", MenuBoard.RED_INK)
	var waiting := team.get_count() - team.fighters.size()
	if waiting > 0:
		add_text("\n" + tr("Waiting: %d") % waiting, MenuBoard.INK)

func show_rank(rank: ArenaRank) -> void:
	var state := arena.get_state(rank)
	message.text = ""
	hints.pattern = "{cancel}: leave" if state == Arena.State.CLOSED else "{ui_accept}: fight   {cancel}: leave"
	name_label.text = tr(rank.display_name)
	stamp.visible = state == Arena.State.WON
	details.clear()
	if rank.description:
		add_text(tr(rank.description) + "\n", MenuBoard.INK)
	if state == Arena.State.CLOSED:
		var before := arena.get_before(rank)
		var is_next := before != null and arena.get_state(before) != Arena.State.WON
		add_text("\n" + (tr("First you have to win: %s.") % tr(before.display_name) if is_next else tr("It isn't open yet.")), MenuBoard.RED_INK)
		return
	for i in rank.battles.size():
		add_text("\n%d. %s" % [i + 1, rank.get_enemy_text(i, true)], MenuBoard.INK)
	details.newline()
	if rank.fee > 0:
		add_text("\n" + tr("To enter: %d %s") % [rank.fee, tr(GameManager.money_name)], MenuBoard.INK if party.money >= rank.fee else MenuBoard.RED_INK)
	var is_first := state != Arena.State.WON
	var prizes := rank.get_prize_texts(is_first)
	if prizes:
		add_text("\n" + tr("Prize: "), MenuBoard.INK)
		if is_first and rank.prize and rank.prize.icon:
			details.add_image(rank.prize.icon, 18, 18)
			add_text(" ", MenuBoard.INK)
		add_text(", ".join(prizes), MenuBoard.INK)

func add_text(text: String, color: Color) -> void:
	details.push_color(color)
	details.add_text(text)
	details.pop()

func _on_rank_pressed(rank: ArenaRank) -> void:
	if not arena.can_enter(rank, party):
		Audio.play_sfx(Audio.sounds.denied)
		message.text = tr("It isn't open yet.") if arena.get_state(rank) == Arena.State.CLOSED else tr("You need a monster in your team.") if not arena.has_fighters() \
				else tr("You can't pay for it.")
		return
	if await MenuAsk.ask(tr("%d battles in a row. Ready?") % rank.battles.size(), ["Yes", "No"]) != 0:
		return
	rank_chosen.emit(rank)
	queue_free()

func _on_team_pressed() -> void:
	var menu := (load(TEAM_MENU) as PackedScene).instantiate() as MenuMonsterTeam
	get_tree().root.add_child(menu)
	await menu.tree_exited
	if is_inside_tree():
		count_team()
		show_team()
