## Shows the [FishBook]: how many the player caught of each fish, and the longest one.
class_name MenuFish extends Control

const MONSTERS_MENU := "res://addons/godot_jrpg/nodes/ui/menu/monsters/menu_monsters.tscn"
const DIM := Color(1, 1, 1, 0.6)
const TITLE_COLOR := Color(1.0, 0.86, 0.45)
const UNKNOWN := "???"
## Where one that wasn't caught is only a shadow.
const SHADOW := Color(0.0, 0.0, 0.0, 0.45)

@export var row_scene: PackedScene

@onready var title: Label = %Title
@onready var count: Label = %Count
@onready var list: VBoxContainer = %List
@onready var name_label: Label = %Name
@onready var icon_rect: TextureRect = %Icon
@onready var details: RichTextLabel = %Details

var book: FishBook = GameManager.fish_book
var fish: FishLog = GameManager.fish

static func is_available() -> bool:
	return GameManager.fish_book != null and not GameManager.fish_book.get_caught(GameManager.fish).is_empty()

func _ready() -> void:
	MenuManager.register_menu(self)
	title.text = tr(book.display_name) + ("  <>" if MenuMonsters.is_available() else "")
	count.text = "%d/%d" % [book.get_caught(fish).size(), book.fish.size()]
	for i in book.fish.size():
		var kind := book.fish[i]
		var caught := fish.get_caught(kind)
		var row: Button = row_scene.instantiate()
		row.text = "%02d  %s" % [i + 1, tr(kind.display_name) if caught else UNKNOWN]
		row.modulate.a = 1.0 if caught else 0.5
		row.get_node("Price").text = tr("%d cm") % fish.get_longest(kind) if caught else ""
		row.focus_entered.connect(show_page.bind(kind))
		list.add_child(row)
	MemberMenu.close_list(list)
	(list.get_child(0) as Control).grab_focus()

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

## The other book is next to it.
func _input(event: InputEvent) -> void:
	if not UI.is_locked and MenuMonsters.is_available() and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):
		get_viewport().set_input_as_handled()
		MenuManager.switch_to(self, MONSTERS_MENU)

func show_page(kind: Fish) -> void:
	var caught := fish.get_caught(kind)
	name_label.text = tr(kind.display_name) if caught else UNKNOWN
	icon_rect.texture = kind.icon
	icon_rect.self_modulate = Color.WHITE if caught else SHADOW
	details.clear()
	if caught:
		details.add_text(tr(kind.description))
		details.newline()
		add_pair(tr("Caught"), str(caught))
		add_pair(tr("Longest"), tr("%d cm") % fish.get_longest(kind))
	if kind.hint:
		add_pair(tr("Bites"), tr(kind.hint))
	elif caught == 0:
		details.push_color(DIM)
		details.add_text(tr("Nobody knows where it is."))
		details.pop()

func add_pair(label: String, text: String) -> void:
	details.push_color(TITLE_COLOR)
	details.add_text(label + "  ")
	details.pop()
	details.add_text(text)
	details.newline()
