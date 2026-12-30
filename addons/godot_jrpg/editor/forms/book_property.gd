## The pages of a [MonsterBook]: a list with a button for the enemies that somebody forgot.
@tool
extends "res://addons/godot_jrpg/editor/forms/list_property.gd"

## The enemies of the battles. It looks for them once.
var fighters: Array[Resource] = []
var has_fighters: bool = false
var missing_button: Button

func _ready() -> void:
	super()
	var box := VBoxContainer.new()
	remove_child(rows)
	box.add_child(rows)
	missing_button = Tools.make_button(box, "", "Add", _on_missing_pressed,
			"Enemies of the battles without a page. One that is a secret can stay out")
	missing_button.clip_text = true
	add_child(box)
	set_bottom_editor(box)

func _update_property() -> void:
	super()
	if not has_fighters:
		has_fighters = true
		fighters = JRPGLibrary.find_enemies_of_battles((get_edited_object() as Resource).resource_path)
	var missing := get_missing()
	missing_button.visible = not missing.is_empty()
	missing_button.text = "Add the %d that are missing" % missing.size() if missing.size() > 1 \
			else "Add %s, who is missing" % JRPGLibrary.get_title(missing[0]) if missing else ""

func get_missing() -> Array[Resource]:
	var items := get_items()
	return fighters.filter(func(enemy: Resource): return enemy not in items)

func _on_missing_pressed() -> void:
	set_items("Add the missing monsters", get_items() + get_missing())
