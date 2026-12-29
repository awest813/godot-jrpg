## A part of what is being edited that has values of its own, like how an enemy thinks. Its form is below, in the same
## place, and the button changes its class.
@tool
extends "res://addons/godot_jrpg/editor/forms/game_property.gd"

var type: StringName
var is_open: bool
var bar: HBoxContainer
var fold_button: Button
var class_button: Button
var clear_button: Button
var body: VBoxContainer
var shown: Resource
var choices: Array[Dictionary] = []

func _init(_type: StringName = &"") -> void:
	type = _type
	is_open = JRPGForms.OPEN_PARTS.any(func(part: StringName): return JRPGLibrary.is_subclass(type, part))

func _ready() -> void:
	bar = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 0)
	add_child(bar)
	fold_button = Tools.make_icon_button(bar, "GuiTreeArrowRight", _on_fold_pressed, "Shows what is inside")
	class_button = make_wide_button(bar, _on_class_pressed)
	add_focusable(class_button)
	clear_button = Tools.make_icon_button(bar, "Clear", func(): set_value("Leave it empty", null), "Leave it empty")
	body = VBoxContainer.new()
	add_child(body)
	set_bottom_editor(body)

func _update_property() -> void:
	var value := get_value() as Resource
	class_button.text = get_text(value) if value else "(nothing)"
	class_button.modulate.a = 1.0 if value else 0.6
	clear_button.visible = value != null
	var has_fields := value != null and has_something_to_edit(value)
	fold_button.visible = has_fields
	fold_button.icon = get_theme_icon("GuiTreeArrowDown" if is_open else "GuiTreeArrowRight", "EditorIcons")
	var wanted := value if is_open and has_fields else null
	if wanted != shown or body.get_child_count() == 0 and wanted:
		shown = wanted
		for child in body.get_children():
			body.remove_child(child)
			child.queue_free()
		if shown:
			make_inner_box(body).add_child(make_inspector(shown))
	body.visible = shown != null

## What it says, or which class it is.
func get_text(value: Resource) -> String:
	if JRPGLibrary.get_constant(value.get_script(), "EDITOR_TEXT"):
		return JRPGLibrary.describe(value)
	return JRPGForms.get_class_title(JRPGLibrary.get_class_of(value), get_base())

## "BrainTactics" is only "Tactics" next to the name of the property.
func get_base() -> StringName:
	return type if JRPGLibrary.get_concrete_classes(type).size() > 1 else &""

func has_something_to_edit(value: Resource) -> bool:
	return value.get_property_list().any(func(entry: Dictionary):
		return entry.usage & PROPERTY_USAGE_EDITOR and is_own(entry.name))

## Whether the property is one of the class, and not of every resource.
func is_own(property: String) -> bool:
	return property != "script" and not JRPGForms.HIDDEN.has(property)

func _on_fold_pressed() -> void:
	is_open = not is_open
	update_property()

## With only one class there is nothing to choose.
func _on_class_pressed() -> void:
	choices = Tools.get_class_entries(type)
	if choices.size() == 1:
		if get_value() == null:
			choose(choices[0].value)
		else:
			_on_fold_pressed()
	else:
		Tools.Picker.open(class_button, choices, choose)

func choose(new_type: StringName) -> void:
	var old := get_value() as Resource
	if old and JRPGLibrary.get_class_of(old) == new_type:
		return
	var made := JRPGLibrary.create_filled(new_type)
	# What both have is kept, like the brain of a controller.
	if old:
		for entry in made.get_property_list():
			if is_own(entry.name) and entry.usage & PROPERTY_USAGE_STORAGE and JRPGLibrary.has_property(old, entry.name) \
					and typeof(old.get(entry.name)) == typeof(made.get(entry.name)) and old.get(entry.name) != null:
				made.set(entry.name, old.get(entry.name))
	is_open = true
	set_value("Change what it is", made)
