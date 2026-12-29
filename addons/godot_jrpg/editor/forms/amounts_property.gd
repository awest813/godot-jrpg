## Things and how many of each one: what a party carries, or the reward of a quest.
@tool
extends "res://addons/godot_jrpg/editor/forms/game_property.gd"

var type: StringName
var add_button: Button
var rows: VBoxContainer
var shown: Array = []
var numbers: Array[SpinBox] = []
var is_filling: bool = false

func _init(_type: StringName = &"") -> void:
	type = _type

func _ready() -> void:
	add_button = Tools.make_button(self, "Add", "Add", _on_add_pressed)
	add_focusable(add_button)
	rows = VBoxContainer.new()
	add_child(rows)
	set_bottom_editor(rows)

func get_amounts() -> Dictionary:
	var value: Variant = get_value()
	return value if value is Dictionary else {}

func _update_property() -> void:
	var amounts := get_amounts()
	add_button.text = "Add" if amounts else "Nothing. Add"
	if shown != amounts.keys():
		shown = amounts.keys()
		build_rows()
	is_filling = true
	for i in shown.size():
		numbers[i].value = amounts[shown[i]]
	is_filling = false

func build_rows() -> void:
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	numbers.clear()
	for thing: Resource in shown:
		var bar := HBoxContainer.new()
		rows.add_child(bar)
		var button := make_wide_button(bar, func(): if thing: Tools.open_in_database(thing.resource_path))
		button.text = JRPGCatalog.get_title(thing) if thing else "(empty)"
		button.icon = JRPGCatalog.get_icon(thing)
		var number := SpinBox.new()
		number.min_value = 1
		number.max_value = 999
		number.value_changed.connect(_on_number_changed.bind(thing))
		bar.add_child(number)
		numbers.append(number)
		Tools.make_icon_button(bar, "Remove", _on_remove_pressed.bind(thing), "Remove it")

func change_amounts(changer: Callable) -> void:
	var amounts := get_amounts().duplicate()
	changer.call(amounts)
	set_value("Change the amounts", amounts)

func _on_add_pressed() -> void:
	Tools.Picker.open(add_button, Tools.get_file_entries(type), func(path: String):
		change_amounts(func(amounts: Dictionary): amounts[load(path)] = amounts.get(load(path), 0) + 1))

func _on_number_changed(value: float, thing: Resource) -> void:
	if not is_filling:
		change_amounts(func(amounts: Dictionary): amounts[thing] = int(value))

func _on_remove_pressed(thing: Resource) -> void:
	change_amounts(func(amounts: Dictionary): amounts.erase(thing))
