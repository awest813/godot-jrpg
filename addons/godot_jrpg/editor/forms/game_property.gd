## What the editors of the properties of the game share. The value can be in a holder, like the traits of a
## [TraitList]: then the holder is made when it is needed, and nobody has to know about it.
@tool
extends EditorProperty

const Tools := preload("res://addons/godot_jrpg/editor/ui/tools.gd")

## The class of the holder, or empty when the property has the value itself.
var holder_type: StringName

func _enter_tree() -> void:
	# A part can be undone without changing the property itself.
	EditorInterface.get_editor_undo_redo().version_changed.connect(_on_version_changed)

func _exit_tree() -> void:
	EditorInterface.get_editor_undo_redo().version_changed.disconnect(_on_version_changed)

func _on_version_changed() -> void:
	if is_instance_valid(get_edited_object()):
		update_property()

func get_holder() -> Resource:
	return get_edited_object().get(get_edited_property()) as Resource if holder_type else null

func get_value() -> Variant:
	if holder_type == &"":
		return get_edited_object().get(get_edited_property())
	return get_holder().get(JRPGForms.HOLDERS[holder_type]) if get_holder() else null

func set_value(title: String, value: Variant) -> void:
	if holder_type == &"":
		emit_changed(get_edited_property(), value)
	elif get_holder() == null:
		var holder := JRPGLibrary.create(holder_type)
		holder.set(JRPGForms.HOLDERS[holder_type], value)
		emit_changed(get_edited_property(), holder)
	else:
		change(title, get_holder(), JRPGForms.HOLDERS[holder_type], value)
	update_property()

## Changes a part of what is being edited, in one step that can be undone.
func change(title: String, object: Resource, property: String, value: Variant, merge: UndoRedo.MergeMode = UndoRedo.MERGE_DISABLE) -> void:
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action(title, merge, get_edited_object())
	undo_redo.add_do_property(object, property, value)
	undo_redo.add_undo_property(object, property, object.get(property))
	undo_redo.commit_action()

## The form of a part, inside of this one.
func make_inspector(object: Resource) -> EditorInspector:
	var inspector := EditorInspector.new()
	inspector.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inspector.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inspector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspector.property_edited.connect(func(_property: String): update_property())
	inspector.resource_selected.connect(func(resource: Resource, _path: String): EditorInterface.edit_resource(resource))
	inspector.edit(object)
	return inspector

## A box with a margin on its left, so what is inside of something else looks like it.
func make_inner_box(parent: Control) -> VBoxContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(EditorInterface.get_editor_theme().get_color("accent_color", "Editor"), 0.05)
	style.border_color = Color(EditorInterface.get_editor_theme().get_color("accent_color", "Editor"), 0.4)
	style.border_width_left = int(2 * EditorInterface.get_editor_scale())
	style.set_content_margin_all(4 * EditorInterface.get_editor_scale())
	style.content_margin_left = 8 * EditorInterface.get_editor_scale()
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	panel.add_child(box)
	parent.add_child(panel)
	return box

func make_wide_button(parent: Control, action: Callable) -> Button:
	var button := Button.new()
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_constant_override("icon_max_width", int(18 * EditorInterface.get_editor_scale()))
	button.pressed.connect(action)
	parent.add_child(button)
	return button
