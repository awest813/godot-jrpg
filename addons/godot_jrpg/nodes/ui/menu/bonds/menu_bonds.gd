## Who the hero knows, how near they are, and what they like. See [BondLog].
class_name MenuBonds extends Control

const TITLE_COLOR := Color(1.0, 0.86, 0.45)
const DIM := Color(1, 1, 1, 0.6)
const UNKNOWN := "???"

@export var row_scene: PackedScene

@onready var title: Label = %Title
@onready var list: VBoxContainer = %List
@onready var face: TextureRect = %Face
@onready var name_label: Label = %Name
@onready var state_label: Label = %State
@onready var hearts: HeartRow = %Hearts
@onready var details: RichTextLabel = %Details

var bonds: BondLog = GameManager.bonds

static func is_available() -> bool:
	return not GameManager.bonds.get_known().is_empty()

func _ready() -> void:
	MenuManager.register_menu(self)
	title.text = tr(bonds.book.display_name)
	for bond in bonds.get_known():
		var row: Button = row_scene.instantiate()
		row.text = tr(bond.get_person())
		row.get_node("Price").text = "♥" if bonds.is_sweetheart(bond) else ""
		# Yellow is something new, as in the main menu.
		if bonds.is_ready(bond):
			row.add_theme_color_override("font_color", TITLE_COLOR)
		row.focus_entered.connect(show_bond.bind(bond))
		list.add_child(row)
	MemberMenu.close_list(list)
	if list.get_child_count():
		list.get_child(0).grab_focus()

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

## A long page moves with the buttons that change the page elsewhere.
func _unhandled_input(event: InputEvent) -> void:
	if not UI.is_locked and (event.is_action_pressed("previous") or event.is_action_pressed("next")):
		get_viewport().set_input_as_handled()
		var bar := details.get_v_scroll_bar()
		bar.value += bar.page * (0.5 if event.is_action_pressed("next") else -0.5)

func show_bond(bond: Bond) -> void:
	face.texture = bond.get_face()
	name_label.text = tr(bond.get_person())
	state_label.text = bonds.get_title(bond)
	hearts.show_bond(bond, bonds)
	details.clear()
	details.scroll_to_line(0)
	details.add_text(tr(bond.description))
	if bonds.is_ready(bond):
		add_line(tr("Has something to tell you. Sit by a fire together.") if bond.player else tr("Has something to tell you."), TITLE_COLOR)
	elif bonds.get_next_level(bond):
		add_line(tr("%d more points until the next heart") % (bonds.get_next_level(bond).points - bonds.get_points(bond)), DIM)
	for i in mini(bonds.get_level(bond), bond.levels.size()):
		if bond.levels[i].description:
			add_line("♥ " + tr(bond.levels[i].description), Color.WHITE)
		if bond.levels[i].team_skill:
			add_line("♥ %s: %s" % [tr("Team attack"), tr(bond.levels[i].team_skill.display_name)], Color.WHITE)
	if bonds.is_sweetheart(bond) and bond.romance_description:
		add_line("♥ " + tr(bond.romance_description), Color.WHITE)
	show_gifts(tr("Loves"), bond, bond.loved)
	show_gifts(tr("Likes"), bond, bond.liked)
	show_gifts(tr("Dislikes"), bond, bond.disliked)

## Each one is a question until they get it.
func show_gifts(label: String, bond: Bond, things: Array[Stuff]) -> void:
	if things.is_empty():
		return
	var known := bonds.find(bond).tastes
	details.newline()
	details.push_color(TITLE_COLOR)
	details.add_text(label + "  ")
	details.pop()
	details.add_text(", ".join(things.map(func(stuff: Stuff): return tr(stuff.display_name) if known.has(MonsterLog.get_file(stuff)) else UNKNOWN)))

func add_line(text: String, color: Color) -> void:
	details.newline()
	details.push_color(color)
	details.add_text(text)
	details.pop()
