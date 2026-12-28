## Changes the class of a member of the party, and the second class, which only gives its skills.
class_name MenuClass extends MemberMenu

enum States {PLACE, CLASS}

@export var row_scene: PackedScene

@onready var header: Label = %Header
@onready var main_button: Button = %Main
@onready var second_button: Button = %Second
@onready var class_list: VBoxContainer = %Classes
@onready var description: Label = %Description
@onready var levels_label: RichTextLabel = %Levels
@onready var stats_view: StatsView = %Stats

var state: States = States.PLACE
## Whether the second class is being chosen.
var is_second: bool = false
## What the rows of the list are. Null is no second class.
var choices: Array[PlayerClass] = []

func _ready() -> void:
	for i in 2:
		var button: Button = [main_button, second_button][i]
		button.pressed.connect(_on_place_pressed.bind(i == 1))
		button.focus_entered.connect(_on_place_focused.bind(i == 1))
	super()

func handle_back() -> bool:
	if state == States.PLACE:
		return false
	go_to_places()
	return true

func refresh() -> void:
	header.text = get_header()
	main_button.text = tr(player.player_class.name) if player.player_class else "---"
	second_button.text = tr(player.second_class.name) if player.second_class else "---"
	go_to_places()

func go_to_places() -> void:
	state = States.PLACE
	(second_button if is_second else main_button).grab_focus()

func fill_classes() -> void:
	clear(class_list)
	choices.clear()
	if is_second and player.second_class:
		choices.append(null)
	for each in player.get_classes():
		if not is_second or each != player.player_class:
			choices.append(each)
	for each in choices:
		var row: Button = row_scene.instantiate()
		row.text = tr(each.name) if each else tr("None")
		if each:
			row.get_node("Price").text = get_level_text(each)
		if each == (player.second_class if is_second else player.player_class):
			row.modulate = Color(1.0, 0.85, 0.35)
		row.pressed.connect(_on_class_pressed.bind(each))
		row.focus_entered.connect(_on_class_focused.bind(each))
		class_list.add_child(row)
	close_list(class_list)

func get_level_text(of: PlayerClass) -> String:
	if of.levels.is_empty():
		return ""
	return tr("Mastered") if player.has_mastered(of) else "%s %d/%d" % [tr("Lv."), player.get_class_level(of), of.levels.size()]

## What the class teaches. What the player already learned is bright.
func show_class(of: PlayerClass) -> void:
	description.text = tr(of.description) if of else ""
	levels_label.text = ""
	if of == null:
		return
	var points: int = player.class_points.get(of, 0)
	var known := player.get_class_level(of)
	if of.grimoire:
		add_level(tr("Start"), of.grimoire.skills, "", true)
	for i in of.levels.size():
		var progress := "" if i != known else "  %d/%d" % [points - of.get_points_for(i), of.levels[i].points]
		add_level("%s %d" % [tr("Lv."), i + 1], of.levels[i].skills, progress, i < known)

func add_level(title: String, skills: Array[Skill], progress: String, is_known: bool) -> void:
	var names := ", ".join(skills.map(func(skill: Skill): return tr(skill.display_name)))
	levels_label.push_color(Color.WHITE if is_known else Color(1.0, 1.0, 1.0, 0.5))
	levels_label.add_text("%s  %s%s\n" % [title, names, progress])
	levels_label.pop()

func preview(of: PlayerClass) -> Player:
	var copy := player.create_runtime_copy() as Player
	copy.change_class(of, Inventory.new())
	return copy

# --- Signals ---
func _on_place_focused(second: bool) -> void:
	state = States.PLACE
	is_second = second
	fill_classes()
	show_class(player.second_class if second else player.player_class)
	stats_view.show_stats(player)

func _on_place_pressed(second: bool) -> void:
	is_second = second
	if choices:
		state = States.CLASS
		var current := choices.find(player.second_class if second else player.player_class)
		class_list.get_child(maxi(current, 0)).grab_focus()
	else:
		description.text = tr("%s knows no other class yet.") % tr(player.name)

func _on_class_focused(of: PlayerClass) -> void:
	state = States.CLASS
	show_class(of)
	stats_view.show_stats(player, null if is_second else preview(of))

func _on_class_pressed(of: PlayerClass) -> void:
	if is_second:
		player.change_second_class(of)
	else:
		player.change_class(of, GameManager.party.inventory)
	refresh()
