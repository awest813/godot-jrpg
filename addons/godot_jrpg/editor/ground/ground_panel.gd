## The dock "Ground": brushes for hills, and textures to paint the ground of the map with.
@tool
extends VBoxContainer

const Tools := preload("res://addons/godot_jrpg/editor/ui/tools.gd")
const Painter := preload("res://addons/godot_jrpg/editor/ground/ground_painter.gd")
const BRUSHES: Array[Dictionary] = [
	{tool = Painter.Tool.RAISE, title = "Raise", icon = "MoveUp", note = "Hold the button to make a hill. Shift lowers.",
			tooltip = "Makes hills while the button is held."},
	{tool = Painter.Tool.LOWER, title = "Lower", icon = "MoveDown", note = "Hold the button to dig. Shift raises.",
			tooltip = "Makes valleys while the button is held."},
	{tool = Painter.Tool.SMOOTH, title = "Smooth", icon = "Curve", note = "Hold the button over rough or steep places.",
			tooltip = "Makes slopes softer, so people can walk on them."},
	{tool = Painter.Tool.FLATTEN, title = "Flatten", icon = "PlaneMesh", note = "Drag to bring the ground to the height where you start. Shift smooths.",
			tooltip = "A flat place, for a house or a road. It gets the height where you press the button."},
]
const NOTE_NOTHING := "Choose a brush or a texture, and hold the button of the mouse on the map."
const NOTE_PAINT := "%s: drag to paint. [ and ] change the size, Esc ends."
const NOTE_NO_MAP := "Open a map to shape its ground."
const NOTE_NO_GROUND := "The ground of this map is a model, or it has none. Add one that can be shaped and painted:"
const NOTE_CLIFF := "Where rock appears it is too steep to walk."
const NOTE_DRY := "All the ground is above the water: lower a part of it, or raise the level."
## In metres.
const MAX_LEVEL := 6.0

var painter: Painter
var empty: VBoxContainer
var empty_note: Label
var add_button: Button
var content: VBoxContainer
var brush_buttons: Array[Button] = []
var layer_row: HBoxContainer
var layer_buttons: Array[Button] = []
var size_slider: HSlider
var strength_slider: HSlider
var look_options: OptionButton
var note: Label
var water_box: CheckBox
var level_slider: HSlider
var level_label: Label
var water_options: OptionButton
## The looks of [member look_options].
var looks: PackedStringArray = []
## The ones of [member water_options].
var waters: PackedStringArray = []
var is_old: bool = true

func _init() -> void:
	painter = Painter.new()

func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = 190 * EditorInterface.get_editor_scale()
	build()
	painter.changed.connect(update_state)
	visibility_changed.connect(_on_visibility_changed)
	EditorInterface.get_resource_filesystem().filesystem_changed.connect(_on_filesystem_changed)
	EditorInterface.get_editor_undo_redo().history_changed.connect(update_state)
	EditorInterface.get_editor_undo_redo().version_changed.connect(update_state)
	refresh()

func _process(delta: float) -> void:
	painter.tick(delta)

func build() -> void:
	empty = VBoxContainer.new()
	add_child(empty)
	empty_note = Tools.make_note(empty, "")
	add_button = Tools.make_button(empty, "Add ground", "Add", add_ground)
	add_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	content = VBoxContainer.new()
	add_child(content)
	var bar := HBoxContainer.new()
	content.add_child(bar)
	for brush in BRUSHES:
		var button := Tools.make_button(bar, brush.title, brush.icon, choose.bind(brush.tool), brush.tooltip)
		button.toggle_mode = true
		brush_buttons.append(button)
	bar.add_child(VSeparator.new())
	size_slider = make_slider(bar, "Size", Painter.MIN_RADIUS, Painter.MAX_RADIUS, 0.5, "How big the brush is ([ and ]).")
	size_slider.value_changed.connect(func(value: float): painter.set_radius(value))
	strength_slider = make_slider(bar, "Strength", 0.05, 1.0, 0.05, "How fast the ground changes.")
	strength_slider.value_changed.connect(func(value: float): painter.strength = value)

	layer_row = HBoxContainer.new()
	content.add_child(layer_row)
	for i in JRPGGround.TEXTURES.size():
		var button := Button.new()
		button.toggle_mode = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.expand_icon = true
		button.custom_minimum_size = Vector2(96, 96) * EditorInterface.get_editor_scale()
		# The texture keeps its own colours when it is chosen.
		for state in ["icon_pressed_color", "icon_hover_color", "icon_hover_pressed_color", "icon_focus_color"]:
			button.add_theme_color_override(state, Color.WHITE)
		button.pressed.connect(choose.bind(Painter.Tool.PAINT, i))
		layer_row.add_child(button)
		layer_buttons.append(button)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layer_row.add_child(side)
	var look_row := HBoxContainer.new()
	side.add_child(look_row)
	var label := Label.new()
	label.text = "Look"
	look_row.add_child(label)
	look_options = OptionButton.new()
	look_options.tooltip_text = "The textures of this ground. What is painted stays."
	look_options.item_selected.connect(func(index: int): set_look(looks[index]))
	look_row.add_child(look_options)
	var water_row := HBoxContainer.new()
	side.add_child(water_row)
	water_box = CheckBox.new()
	water_box.text = "Water"
	water_box.tooltip_text = "Fills all the ground that is below the level: lakes, rivers, the sea. People stop where it is deep."
	water_box.toggled.connect(func(is_on: bool): change_water("Water", {has_water = is_on}))
	water_row.add_child(water_box)
	level_slider = make_slider(water_row, "Level", -MAX_LEVEL, MAX_LEVEL, 0.1, "The height of the water.")
	level_slider.value_changed.connect(func(value: float): change_water("Level of the water", {water_level = value}))
	level_label = Label.new()
	level_label.custom_minimum_size.x = 52 * EditorInterface.get_editor_scale()
	water_row.add_child(level_label)
	water_options = OptionButton.new()
	water_options.tooltip_text = "How the water looks."
	water_options.item_selected.connect(func(index: int): change_water("Look of the water", {water_material = load(waters[index])}))
	water_row.add_child(water_options)
	note = Tools.make_note(side, NOTE_NOTHING)
	Tools.make_note(side, NOTE_CLIFF)

func make_slider(parent: Control, title: String, low: float, high: float, step: float, tooltip: String) -> HSlider:
	var label := Label.new()
	label.text = title
	parent.add_child(label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.custom_minimum_size.x = 100 * EditorInterface.get_editor_scale()
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.tooltip_text = tooltip
	parent.add_child(slider)
	return slider

# --- State ---
func get_ground() -> Ground3D:
	return JRPGGround.find(EditorInterface.get_edited_scene_root())

## Looks for the looks again.
func refresh() -> void:
	is_old = true
	if not is_node_ready() or not is_visible_in_tree():
		return
	is_old = false
	looks = JRPGGround.find_looks()
	look_options.clear()
	for look in looks:
		look_options.add_item(JRPGGround.get_title(look))
	waters = JRPGGround.find_looks(JRPGGround.WATER_FOLDER)
	water_options.clear()
	for water in waters:
		water_options.add_item(JRPGGround.get_title(water))
	update_state()

func update_state() -> void:
	if not is_node_ready() or not is_visible_in_tree() or painter.is_painting:
		return
	var root := EditorInterface.get_edited_scene_root()
	var is_map := JRPGLibrary.is_a(root, &"Map3D")
	var ground := get_ground() if is_map else null
	empty.visible = ground == null
	content.visible = ground != null
	add_button.visible = is_map
	empty_note.text = NOTE_NO_GROUND if is_map else NOTE_NO_MAP
	if ground == null:
		return
	var layers := JRPGGround.get_layers(ground.material)
	for i in layer_buttons.size():
		layer_buttons[i].text = layers[i].title
		layer_buttons[i].icon = layers[i].texture
		layer_buttons[i].disabled = layers[i].texture == null
		layer_buttons[i].set_pressed_no_signal(painter.tool == Painter.Tool.PAINT and painter.layer == i)
	look_options.select(looks.find(ground.material.resource_path) if ground.material else -1)
	water_box.set_pressed_no_signal(ground.has_water)
	level_slider.set_value_no_signal(ground.water_level)
	level_slider.editable = ground.has_water
	level_label.text = "%.1f m" % ground.water_level
	water_options.disabled = not ground.has_water
	water_options.select(waters.find(ground.water_material.resource_path) if ground.water_material else -1)
	size_slider.set_value_no_signal(painter.radius)
	strength_slider.set_value_no_signal(painter.strength)
	note.text = NOTE_DRY if ground.has_water and not JRPGGround.has_wet_ground(ground) else NOTE_NOTHING
	for i in BRUSHES.size():
		var is_held: bool = painter.tool == BRUSHES[i].tool
		brush_buttons[i].set_pressed_no_signal(is_held)
		if is_held:
			note.text = BRUSHES[i].note
	if painter.tool == Painter.Tool.PAINT:
		note.text = NOTE_PAINT % layers[painter.layer].title

## The same one again lets it go.
func choose(tool: Painter.Tool, layer: int = 1) -> void:
	if painter.tool == tool and (tool != Painter.Tool.PAINT or painter.layer == layer):
		painter.stop()
	else:
		painter.hold(tool, layer)

# --- Changes ---
func set_look(path: String) -> void:
	var ground := get_ground()
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action("Look of the ground", UndoRedo.MERGE_DISABLE, ground)
	undo_redo.add_do_property(ground, "material", load(path))
	undo_redo.add_undo_property(ground, "material", ground.material)
	undo_redo.commit_action()

## What floats goes up and down with it.
func change_water(title: String, values: Dictionary) -> void:
	var ground := get_ground()
	var root := EditorInterface.get_edited_scene_root()
	var floating := JRPGGround.find_standing(root, ground).filter(func(entry: Dictionary): return entry.floats)
	if values.get("has_water", false) and ground.water_material == null:
		values.water_material = load(JRPGGround.DEFAULT_WATER)
	var undo_redo := EditorInterface.get_editor_undo_redo()
	# Moving the slider is one step.
	undo_redo.create_action(title, UndoRedo.MERGE_ENDS if values.has("water_level") else UndoRedo.MERGE_DISABLE, root)
	for property: String in values:
		undo_redo.add_undo_property(ground, property, ground.get(property))
		undo_redo.add_do_property(ground, property, values[property])
		ground.set(property, values[property])
	for entry in floating:
		undo_redo.add_undo_property(entry.node, "position", entry.position)
	JRPGGround.move_standing(floating, ground)
	for entry in floating:
		undo_redo.add_do_property(entry.node, "position", entry.node.position)
	# It was already done.
	undo_redo.commit_action(false)
	update_state()

## It takes the place of the flat ground of a new map. Any other scenery stays, and the ground is just below it.
func add_ground() -> void:
	var root := EditorInterface.get_edited_scene_root()
	var flat := JRPGGround.find_flat(root)
	var ground: Ground3D
	if flat:
		ground = JRPGGround.create(Vector2i(((flat[0] as MeshInstance3D).mesh as PlaneMesh).size))
	else:
		ground = JRPGGround.create()
		ground.position.y = -JRPGGround.BELOW
	var parent := root.get_node_or_null(JRPGGround.SCENERY)
	# What is inside of an instanced scene can't be changed.
	if parent == null or parent.scene_file_path:
		parent = root
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action("Add ground", UndoRedo.MERGE_DISABLE, root)
	for node in flat:
		undo_redo.add_do_method(node.get_parent(), "remove_child", node)
	undo_redo.add_do_method(parent, "add_child", ground, true)
	undo_redo.add_do_property(ground, "owner", root)
	undo_redo.add_do_reference(ground)
	undo_redo.add_undo_method(parent, "remove_child", ground)
	for node in flat:
		undo_redo.add_undo_method(node.get_parent(), "add_child", node, true)
		undo_redo.add_undo_property(node, "owner", root)
		undo_redo.add_undo_reference(node)
	undo_redo.commit_action()

# --- Signals ---
func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		painter.stop()
	elif is_old:
		refresh()
	else:
		update_state()

func _on_filesystem_changed() -> void:
	refresh()
