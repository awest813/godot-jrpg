## A question over the menu that is open. [method ask] shows it and returns the place of the answer, or -1 after going back.
class_name MenuAsk extends Control

signal answered(index: int)

const SCENE := "res://addons/godot_jrpg/nodes/ui/menu/ask/menu_ask.tscn"

@export var row_scene: PackedScene

@onready var question_label: Label = %Question
@onready var list: VBoxContainer = %List

var question: String = ""
var answers: PackedStringArray = []
## The one that is chosen at first.
var first: int = 0

## Use it with [code]await[/code]. The texts are translated here.
static func ask(_question: String, _answers: PackedStringArray, _first: int = 0) -> int:
	var menu := (load(SCENE) as PackedScene).instantiate() as MenuAsk
	menu.question = _question
	menu.answers = _answers
	menu.first = _first
	(Engine.get_main_loop() as SceneTree).root.add_child(menu)
	return await menu.answered

func _ready() -> void:
	MenuManager.register_menu(self)
	question_label.text = tr(question)
	for i in answers.size():
		var row: Button = row_scene.instantiate()
		row.text = tr(answers[i])
		row.alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.get_node("Price").hide()
		row.pressed.connect(close.bind(i))
		list.add_child(row)
	MemberMenu.close_list(list)
	list.get_child(first).grab_focus()

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

func handle_back() -> bool:
	close(-1)
	return true

## The menu below is back when the answer arrives.
func close(index: int) -> void:
	tree_exited.connect(answered.emit.bind(index), CONNECT_ONE_SHOT)
	queue_free()
