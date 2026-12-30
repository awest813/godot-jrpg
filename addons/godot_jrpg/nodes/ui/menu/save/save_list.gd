## A menu with the saved games, from the newest to the oldest. See [MenuSave] and [MenuLoad].
@abstract class_name SaveList extends Control

@export var slot_scene: PackedScene

@onready var options_list: VBoxContainer = %OptionsList
@onready var title_label: Label = %Title

func _ready() -> void:
	MenuManager.register_menu(self)
	list_saves()

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

## What a press on a saved game does.
@abstract func choose(path: String) -> void

func list_saves() -> void:
	MemberMenu.clear(options_list)
	var saves := SaveState.get_all_saves()
	for i in saves.size():
		var slot := add_slot()
		slot.show_save(i + 1, saves[i])
		slot.pressed.connect(choose.bind(slot.path))

func add_slot() -> SaveSlot:
	var slot := slot_scene.instantiate() as SaveSlot
	options_list.add_child(slot)
	return slot

## The first one that can be used.
func focus_first() -> void:
	MemberMenu.close_list(options_list)
	for slot: Control in options_list.get_children():
		if slot is SaveSlot and not slot.disabled:
			slot.grab_focus()
			return
