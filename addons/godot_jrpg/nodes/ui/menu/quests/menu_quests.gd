## The log of the quests: the ones in progress, and the ones that ended.
class_name MenuQuests extends Control

@export var row_scene: PackedScene

@onready var filter_buttons: Array[Button] = [%Active, %Ended]
@onready var list: VBoxContainer = %List
@onready var details: RichTextLabel = %Details

## The place in [member filter_buttons].
var filter: int = 0
var quests: Array[Quest] = []
var log_of_game: QuestLog = GameManager.quests

func _ready() -> void:
	MenuManager.register_menu(self)
	log_of_game.check()
	for i in filter_buttons.size():
		filter_buttons[i].focus_entered.connect(show_filter.bind(i))
		filter_buttons[i].pressed.connect(go_to_list)
	show_filter(0)
	go_to_list()

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

func handle_back() -> bool:
	if get_viewport().gui_get_focus_owner() in list.get_children():
		filter_buttons[filter].grab_focus()
		return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if not UI.is_locked and (event.is_action_pressed("previous") or event.is_action_pressed("next")):
		get_viewport().set_input_as_handled()
		filter_buttons[1 - filter].grab_focus()

func go_to_list() -> void:
	if quests:
		list.get_child(0).grab_focus()
	else:
		filter_buttons[filter].grab_focus()

func show_filter(index: int) -> void:
	filter = index
	quests = log_of_game.get_quests(filter == 0)
	MemberMenu.clear(list)
	for i in filter_buttons.size():
		filter_buttons[i].modulate = Color(1.0, 0.85, 0.35) if i == filter else Color.WHITE
	for quest in quests:
		var row: Button = row_scene.instantiate()
		row.text = tr(quest.display_name)
		row.modulate.a = 0.6 if log_of_game.get_state(quest) == QuestLog.State.FAILED else 1.0
		row.get_node("Price").text = tr("Failed") if log_of_game.get_state(quest) == QuestLog.State.FAILED else tr("Story") if quest.is_main else ""
		row.focus_entered.connect(show_details.bind(quest))
		list.add_child(row)
	MemberMenu.close_list(list)
	if quests:
		show_details(quests[0])
	else:
		details.text = tr("There is nothing here.")

## The steps that were done, and the current one. What comes later is a surprise.
func show_details(quest: Quest) -> void:
	var entry := log_of_game.entries[quest]
	details.clear()
	details.add_text(tr(quest.description))
	if quest.giver:
		add_line(tr("From: %s") % tr(quest.giver, "dialogue"), Color(1, 1, 1, 0.6))
	details.newline()
	for i in quest.steps.size():
		if i < entry.step or entry.state == QuestLog.State.DONE:
			add_line("✓ " + tr(quest.steps[i].text), Color(1, 1, 1, 0.5))
		elif i == entry.step:
			add_line("> " + quest.steps[i].get_text(entry.defeated), Color(1.0, 0.86, 0.45))
	var reward := quest.get_reward_text()
	if reward:
		details.newline()
		add_line(tr("Reward: %s") % reward, Color.WHITE)

func add_line(text: String, color: Color) -> void:
	details.newline()
	details.push_color(color)
	details.add_text(text)
	details.pop()
