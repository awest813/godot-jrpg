## Hides the section of the inspector where it is. Godot leaves the title of one whose properties are all hidden.
@tool
extends Control

func _enter_tree() -> void:
	var section := get_parent()
	while section and section.get_class() != "EditorInspectorSection":
		section = section.get_parent()
	if section:
		section.hide()
