## The ranks of an [Arena], each one with its poster. It closes when the player chooses one, and [CommandOpenArena] does the rest.
class_name MenuArena extends Control

signal rank_chosen(rank: ArenaRank)

const STATES: Dictionary[Arena.State, String] = {Arena.State.OPEN: "", Arena.State.WON: "Won", Arena.State.CLOSED: "Closed"}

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
	MemberMenu.close_list(list)
	if first:
		first.grab_focus()

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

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
		message.text = tr("It isn't open yet.") if arena.get_state(rank) == Arena.State.CLOSED else tr("You can't pay for it.")
		return
	if await MenuAsk.ask(tr("%d battles in a row. Ready?") % rank.battles.size(), ["Yes", "No"]) != 0:
		return
	rank_chosen.emit(rank)
	queue_free()
