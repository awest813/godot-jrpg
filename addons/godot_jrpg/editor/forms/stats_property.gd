## The stats of someone, or what a thing adds to them, as a table of numbers.
@tool
extends "res://addons/godot_jrpg/editor/forms/game_property.gd"

const MAIN: PackedStringArray = ["hp", "mp", "attack", "defense", "intelligence", "speed", "accuracy", "evasion", "luck"]
const OTHERS: PackedStringArray = ["hp_regen", "mp_regen", "critical", "critical_dodge", "effect_dodge", "reflection", "counter_attack"]

var more_button: Button
var box: VBoxContainer
var others: GridContainer
var numbers: Dictionary[String, SpinBox] = {}
var is_filling: bool = false

func _ready() -> void:
	more_button = Tools.make_button(self, "More stats", "GuiTreeArrowRight", _on_more_pressed, "Regeneration, criticals, reflection...")
	add_focusable(more_button)
	box = VBoxContainer.new()
	make_grid(MAIN)
	others = make_grid(OTHERS)
	others.hide()
	add_child(box)
	set_bottom_editor(box)

func make_grid(stats: PackedStringArray) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 6
	# A narrow form has two in each row instead of three, so their names can be read.
	box.resized.connect(func(): grid.columns = 6 if box.size.x > 500 * EditorInterface.get_editor_scale() else 4)
	box.add_child(grid)
	for stat in stats:
		var label := Label.new()
		label.text = JRPGForms.get_label(stat)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.tooltip_text = label.text
		label.mouse_filter = Control.MOUSE_FILTER_PASS
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(label)
		var number := SpinBox.new()
		number.min_value = -9999
		number.max_value = 9999
		number.allow_greater = true
		number.allow_lesser = true
		number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		number.value_changed.connect(_on_number_changed.bind(stat))
		grid.add_child(number)
		numbers[stat] = number
	return grid

func get_stat(stat: String) -> Resource:
	var stats := get_value() as Resource
	return stats.get(stat) as Resource if stats else null

func _update_property() -> void:
	is_filling = true
	for stat in numbers:
		var found := get_stat(stat)
		var value: int = found.get("base_value") if found else 0
		if numbers[stat].value != value:
			numbers[stat].value = value
		# A stat that nobody touched is less important than the others.
		numbers[stat].modulate.a = 1.0 if value else 0.55
		if value and OTHERS.has(stat) and not others.visible:
			_on_more_pressed()
	is_filling = false

func _on_more_pressed() -> void:
	others.visible = not others.visible
	more_button.icon = get_theme_icon("GuiTreeArrowDown" if others.visible else "GuiTreeArrowRight", "EditorIcons")

func _on_number_changed(value: float, stat: String) -> void:
	if is_filling:
		return
	if get_value() == null:
		var made := JRPGLibrary.create_stats([])
		made.get(stat).set("base_value", int(value))
		emit_changed(get_edited_property(), made)
	elif get_stat(stat) == null:
		var made: Resource = JRPGLibrary.create_stats([]).get(stat)
		made.set("base_value", int(value))
		change("Change %s" % JRPGForms.get_label(stat), get_value(), stat, made)
	else:
		change("Change %s" % JRPGForms.get_label(stat), get_stat(stat), "base_value", int(value), UndoRedo.MERGE_ENDS)
	update_property()
