## Chooses a [Condition] of any kind, and opens it in the inspector to fill it in.
@tool
extends HBoxContainer

## Null is no condition.
signal chosen(condition: Resource)

var nothing: String
var condition: Resource
var types: Array[StringName] = []
var menu: MenuButton
var edit_button: Button

func _init(_nothing: String = "Always", tooltip: String = "") -> void:
	nothing = _nothing
	menu = MenuButton.new()
	menu.flat = false
	menu.text = nothing
	menu.tooltip_text = tooltip
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	menu.about_to_popup.connect(fill_menu)
	menu.get_popup().id_pressed.connect(choose)
	add_child(menu)
	edit_button = Button.new()
	edit_button.tooltip_text = "Fill it in, in the inspector."
	edit_button.disabled = true
	edit_button.pressed.connect(func(): EditorInterface.edit_resource(condition))
	add_child(edit_button)

func _ready() -> void:
	edit_button.icon = get_theme_icon("Edit", "EditorIcons")

func show_condition(_condition: Resource) -> void:
	condition = _condition
	menu.text = JRPGLibrary.describe(condition) if condition else nothing
	edit_button.disabled = condition == null

func fill_menu() -> void:
	var popup := menu.get_popup()
	popup.clear()
	popup.add_item(nothing, 0)
	types = JRPGLibrary.get_concrete_classes(&"Condition")
	for i in types.size():
		popup.add_item(JRPGLibrary.humanize(String(types[i]).trim_prefix("Condition")), i + 1)

func choose(id: int) -> void:
	var made := JRPGLibrary.create(types[id - 1]) if id > 0 else null
	chosen.emit(made)
	if made:
		EditorInterface.edit_resource(made)
