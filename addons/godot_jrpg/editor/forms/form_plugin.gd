## Arranges the forms of the things of the game, wherever Godot shows them: in the Database, in the dock "Event" and
## in its own inspector. The order and the names come from [JRPGForms], and some properties have a better editor.
@tool
extends EditorInspectorPlugin

const Tools := preload("res://addons/godot_jrpg/editor/ui/tools.gd")
const ListProperty := preload("res://addons/godot_jrpg/editor/forms/list_property.gd")
const PartProperty := preload("res://addons/godot_jrpg/editor/forms/part_property.gd")
const BookProperty := preload("res://addons/godot_jrpg/editor/forms/book_property.gd")
const PickProperty := preload("res://addons/godot_jrpg/editor/forms/pick_property.gd")
const StatsProperty := preload("res://addons/godot_jrpg/editor/forms/stats_property.gd")
const SectionHider := preload("res://addons/godot_jrpg/editor/forms/section_hider.gd")
const AmountsProperty := preload("res://addons/godot_jrpg/editor/forms/amounts_property.gd")

## What the layout already put in the form that is being made.
var placed: Dictionary[String, bool] = {}
## The properties of the groups that have nothing left to show, because all of it is placed or hidden.
var in_empty_group: Dictionary[String, bool] = {}
## Godot asks the plugins for its own editors too.
var is_asking: bool = false

func _can_handle(object: Object) -> bool:
	return object is Resource and JRPGForms.is_game_class(object)

func _parse_begin(object: Object) -> void:
	placed.clear()
	var entries: Dictionary[String, Dictionary] = {}
	for entry in object.get_property_list():
		if entry.usage & PROPERTY_USAGE_EDITOR:
			entries[entry.name] = entry
	# Asking Godot for an editor forgets what was added before, so all of them are made first.
	var parts: Array[Dictionary] = []
	for part: Array in JRPGForms.get_layout(object):
		var editors: Dictionary[String, EditorProperty] = {}
		for property: String in part[1]:
			var editor := make_any_editor(object, entries[property]) if entries.has(property) and not JRPGForms.is_hidden(object, property) else null
			if editor:
				editors[property] = editor
				placed[property] = true
		parts.append({title = part[0], editors = editors})
	find_empty_groups(object)
	for part in parts:
		if part.editors:
			add_custom_control(Tools.make_title(null, part.title))
		for property: String in part.editors:
			add_property_editor(property, part.editors[property], false, JRPGForms.get_label(property, JRPGLibrary.get_class_of(object)))

func find_empty_groups(object: Object) -> void:
	in_empty_group.clear()
	var group: Array[String] = []
	var is_empty := false
	for entry in object.get_property_list():
		if entry.usage & (PROPERTY_USAGE_GROUP | PROPERTY_USAGE_CATEGORY):
			if is_empty:
				for property in group:
					in_empty_group[property] = true
			group.clear()
			is_empty = entry.usage & PROPERTY_USAGE_GROUP and entry.name != ""
		elif entry.usage & PROPERTY_USAGE_EDITOR:
			group.append(entry.name)
			is_empty = is_empty and (placed.has(entry.name) or JRPGForms.is_hidden(object, entry.name))
	if is_empty:
		for property in group:
			in_empty_group[property] = true

func _parse_property(object: Object, type: Variant.Type, name: String, hint_type: PropertyHint, hint_string: String, usage_flags: int, _wide: bool) -> bool:
	if is_asking:
		return false
	if JRPGForms.is_hidden(object, name):
		if name == JRPGForms.HIDDEN[0] or in_empty_group.has(name):
			add_custom_control(SectionHider.new())
		return true
	if placed.has(name):
		if in_empty_group.has(name):
			add_custom_control(SectionHider.new())
		return true
	var made := make_any_editor(object, {name = name, type = type, hint = hint_type, hint_string = hint_string, usage = usage_flags})
	if made:
		add_property_editor(name, made, false, JRPGForms.get_label(name, JRPGLibrary.get_class_of(object)))
	return made != null

func make_any_editor(object: Object, entry: Dictionary) -> EditorProperty:
	var editor := make_editor(object, entry)
	if editor == null:
		is_asking = true
		var choices := JRPGForms.get_choices(object, entry.name)
		editor = EditorInspector.instantiate_property_editor(object, entry.type, entry.name, entry.hint, choices if choices else entry.hint_string,
				entry.usage)
		is_asking = false
	if editor:
		if entry.hint == PROPERTY_HINT_MULTILINE_TEXT:
			editor.ready.connect(shrink_text.bind(editor.get_instance_id()), CONNECT_DEFERRED)
		editor.tooltip_text = JRPGForms.get_property_about(object, entry.name)
	return editor

## Most texts of a game have one or two lines.
func shrink_text(editor_id: int) -> void:
	# The form may be another one by now.
	var editor := instance_from_id(editor_id) as EditorProperty
	for text: TextEdit in editor.find_children("*", "TextEdit", true, false) if editor else []:
		text.custom_minimum_size.y = 62 * EditorInterface.get_editor_scale()

## Null for what Godot already does well.
func make_editor(object: Object, entry: Dictionary) -> EditorProperty:
	var type := JRPGForms.get_item_class(entry.hint_string)
	if entry.type == TYPE_ARRAY and is_game_type(type):
		return BookProperty.new(type) if JRPGLibrary.is_a(object, &"MonsterBook") else ListProperty.new(type)
	if entry.type == TYPE_DICTIONARY and entry.hint_string.get_slice(";", 1).begins_with(str(TYPE_INT)):
		var key := StringName(entry.hint_string.get_slice(";", 0).get_slice(":", 1))
		return AmountsProperty.new(key) if is_game_type(key) else null
	if entry.type != TYPE_OBJECT:
		return null
	if JRPGForms.SCENES.has(entry.name) and entry.hint_string == "PackedScene":
		return PickProperty.new(JRPGForms.SCENES_OF.get(JRPGLibrary.get_class_of(object), JRPGForms.SCENES[entry.name]), true)
	if not is_game_type(type):
		return null
	var value := object.get(entry.name) as Resource
	if JRPGForms.is_file_class(type):
		return PickProperty.new(type)
	# One in a file of its own is shared, so Godot's editor shows which one it is.
	if value and not JRPGLibrary.is_local(value):
		return null
	if type == &"Stats":
		return StatsProperty.new()
	if JRPGForms.HOLDERS.has(type):
		var inside := JRPGForms.get_script_property(type, JRPGForms.HOLDERS[type])
		var item := JRPGForms.get_item_class(inside.hint_string)
		return ListProperty.new(item, type) if inside.type == TYPE_ARRAY else PickProperty.new(item, false, type)
	return PartProperty.new(type)

func is_game_type(type: StringName) -> bool:
	return JRPGLibrary.get_classes().has(type) and ClassDB.is_parent_class(JRPGLibrary.get_script_of(type).get_instance_base_type(), "Resource")
