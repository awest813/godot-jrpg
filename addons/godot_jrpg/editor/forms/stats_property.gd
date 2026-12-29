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
	var main := make_grid(MAIN)
	others = make_grid(OTHERS)
	box.resized.connect(func():
		fit_grid(main)
		fit_grid(others))
	others.hide()
	add_child(box)
	set_bottom_editor(box)

func make_grid(stats: PackedStringArray) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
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
		number.get_line_edit().add_theme_constant_override("minimum_character_width", 3)
		number.allow_greater = true
		number.allow_lesser = true
		number.value_changed.connect(_on_number_changed.bind(stat))
		grid.add_child(number)
		numbers[stat] = number
	return grid

## As many in each row as there is room for with their whole names.
func fit_grid(grid: GridContainer) -> void:
	var name_width := 0.0
	var number_width := 0.0
	for child in grid.get_children():
		if child is Label:
			name_width = maxf(name_width, child.get_theme_font("font").get_string_size(child.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
					child.get_theme_font_size("font_size")).x + child.get_theme_stylebox("normal").get_minimum_size().x)
		else:
			number_width = maxf(number_width, child.get_combined_minimum_size().x)
	var pair := name_width + number_width + 2 * grid.get_theme_constant("h_separation") + 4 * EditorInterface.get_editor_scale()
	grid.columns = 2 * clampi(int(box.size.x / pair), 1, 3)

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
