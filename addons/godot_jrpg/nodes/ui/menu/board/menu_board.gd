## The papers of a [QuestBoard]. The player reads them, takes them, and brings here what they ask for.
class_name MenuBoard extends Control

const STATES: Dictionary[QuestBoard.State, String] = {
	QuestBoard.State.READY: "Ready!", QuestBoard.State.OPEN: "", QuestBoard.State.TAKEN: "Taken", QuestBoard.State.DONE: "Done"}
const HINTS: Dictionary[QuestBoard.State, String] = {
	QuestBoard.State.READY: "{ui_accept}: finish it   {cancel}: leave", QuestBoard.State.OPEN: "{ui_accept}: take it   {cancel}: leave",
	QuestBoard.State.TAKEN: "{cancel}: leave", QuestBoard.State.DONE: "{cancel}: leave"}
const READY_COLOR := Color(1.0, 0.86, 0.45)
const NEW_COLOR := Color(0.62, 1.0, 0.68)
## On the paper.
const INK := Color(0.2, 0.14, 0.1)
const FADED_INK := Color(0.2, 0.14, 0.1, 0.62)
const RED_INK := Color(0.62, 0.13, 0.08)

@export var row_scene: PackedScene

@onready var title: Label = %Title
@onready var money: Label = %Money
@onready var list: VBoxContainer = %List
@onready var paper: Control = %Paper
@onready var name_label: Label = %Name
@onready var details: RichTextLabel = %Details
@onready var stamp: Label = %Stamp
@onready var message: Label = %Message
@onready var hints: KeyHints = %Hints

var board: QuestBoard
var requests: Array[BoardRequest] = []
var quests: QuestLog = GameManager.quests

func _ready() -> void:
	MenuManager.register_menu(self)
	title.text = tr(board.display_name)
	quests.check()
	fill()

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

## [param chosen] stays focused, wherever it goes.
func fill(chosen: BoardRequest = null) -> void:
	money.text = "%d %s" % [GameManager.party.money, tr(GameManager.money_name)]
	requests = board.get_requests()
	MemberMenu.clear(list)
	for request in requests:
		var row: Button = row_scene.instantiate()
		var state := board.get_state(request)
		row.text = tr(request.quest.display_name)
		row.modulate.a = 0.5 if state == QuestBoard.State.DONE else 1.0
		var side: Label = row.get_node("Price")
		side.text = tr("New") if board.is_new(request) else tr(STATES[state])
		if board.is_new(request):
			side.add_theme_color_override("font_color", NEW_COLOR)
		elif state == QuestBoard.State.READY:
			side.add_theme_color_override("font_color", READY_COLOR)
		row.focus_entered.connect(show_paper.bind(request))
		row.pressed.connect(_on_request_pressed.bind(request))
		list.add_child(row)
	MemberMenu.close_list(list)
	paper.visible = not requests.is_empty()
	if requests:
		(list.get_child(maxi(requests.find(chosen), 0)) as Control).grab_focus()
	else:
		message.text = tr("Nobody needs anything now.")
		hints.pattern = HINTS[QuestBoard.State.DONE]

func show_paper(request: BoardRequest) -> void:
	var quest := request.quest
	var state := board.get_state(request)
	board.mark_seen(request)
	hints.pattern = HINTS[state]
	message.text = ""
	name_label.text = tr(quest.display_name)
	stamp.visible = state == QuestBoard.State.DONE
	details.clear()
	add_text(tr(quest.description), INK)
	if quest.giver:
		add_text("\n- " + tr(quest.giver, "dialogue"), FADED_INK)
	details.newline()
	if state in [QuestBoard.State.READY, QuestBoard.State.TAKEN]:
		add_text("\n" + quests.get_step_text(quest), RED_INK if state == QuestBoard.State.READY else INK)
	elif state == QuestBoard.State.OPEN and quest.steps:
		# What was brought already counts, so the player sees it before taking it.
		add_text("\n" + quest.steps[0].get_text(0), INK)
	var reward := quest.get_reward_text()
	if reward:
		add_text("\n" + tr("Reward: %s") % reward, INK)
	if state == QuestBoard.State.DONE and request.days_until_back > 0:
		var days := board.get_days_left(request)
		add_text("\n" + (tr("They will ask again tomorrow.") if days == 1 else tr("They will ask again in %d days.") % days), FADED_INK)
	elif request.days_until_back > 0:
		add_text("\n" + tr("They ask for it often."), FADED_INK)

func add_text(text: String, color: Color) -> void:
	details.push_color(color)
	details.add_text(text)
	details.pop()

func _on_request_pressed(request: BoardRequest) -> void:
	match board.get_state(request):
		QuestBoard.State.OPEN:
			board.take(request)
			quests.forget_news(request.quest)
			Audio.play_sfx(Audio.sounds.quest_news)
			fill(request)
			message.text = tr("You took it. It is in your quests now.") if not board.can_finish(request) else tr("You already have what they need!")
		QuestBoard.State.READY:
			await finish(request)
		_:
			Audio.play_sfx(Audio.sounds.denied)

func finish(request: BoardRequest) -> void:
	var step := quests.get_step(request.quest)
	if step.delivery and await MenuAsk.ask(tr("Hand over %s?") % step.get_delivery_text(), ["Yes", "No"]) != 0:
		return
	var is_done := board.finish(request)
	if is_done:
		# It is told here, and not again on the map.
		quests.forget_news(request.quest)
		Audio.play_jingle(Audio.sounds.quest_done)
	fill(request)
	if is_done:
		var reward := request.quest.get_reward_text()
		message.text = tr("Thank you! You got: %s.") % reward if reward else tr("Thank you!")
