## A [WorldMap] in the Database: its picture with the places, which can be dragged, and the form of the chosen one.
@tool
extends HSplitContainer

## Something changed, and the database has to show it.
signal changed

const Tools := preload("res://addons/godot_jrpg/editor/ui/tools.gd")
const MARK := 9.0
## The mouse chooses a place from this far, in pixels, and it moves after this many.
const REACH := 16.0
const DRAG_START := 4.0
const NOTE := "Drag the places. Click the map around them to change the map itself."

var world: Resource
var current: Resource
var canvas: Control
var form: EditorInspector
var note: Label
var delete_button: Button
## Where the place being dragged is, in metres.
var dragged_to: Vector2
var is_dragging: bool = false
var press_point: Vector2

func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.4
	add_child(left)
	var bar := HFlowContainer.new()
	left.add_child(bar)
	Tools.make_button(bar, "Draw it", "Reload", draw_picture, "Makes the picture from the ground, the water and the pieces of the map, as they were saved.")
	Tools.make_button(bar, "Find places", "Search", find_places, "Adds the exits and the regions of the map that are not here yet.")
	Tools.make_button(bar, "Add place", "Add", add_place, "Somewhere that isn't an exit, like a lake.")
	delete_button = Tools.make_icon_button(bar, "Remove", delete_place, "Delete the place (Delete)")
	canvas = Control.new()
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.custom_minimum_size = Vector2(300, 300) * EditorInterface.get_editor_scale()
	canvas.focus_mode = Control.FOCUS_ALL
	canvas.clip_contents = true
	canvas.draw.connect(_on_canvas_draw)
	canvas.gui_input.connect(_on_canvas_input)
	left.add_child(canvas)
	note = Tools.make_note(left, NOTE)
	form = EditorInspector.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.size_flags_vertical = Control.SIZE_EXPAND_FILL
	form.custom_minimum_size.x = 260 * EditorInterface.get_editor_scale()
	form.property_edited.connect(func(_property: String): changed.emit())
	form.resource_selected.connect(func(resource: Resource, _path: String): EditorInterface.edit_resource(resource))
	add_child(form)

func edit(_world: Resource) -> void:
	if world != _world:
		world = _world
		select(null)
	visible = world != null
	refresh()

func refresh() -> void:
	if world == null:
		return
	if current and not (world.get("places") as Array).has(current):
		select(null)
	delete_button.disabled = current == null
	canvas.queue_redraw()

func select(place: Resource) -> void:
	current = place
	form.edit(place if place else world)
	delete_button.disabled = place == null
	canvas.queue_redraw()

# --- Drawing ---
func get_area() -> Rect2:
	var shape: Vector2 = world.get("area").size.max(Vector2.ONE)
	var fit := minf(canvas.size.x / shape.x, canvas.size.y / shape.y)
	return Rect2((canvas.size - shape * fit) / 2.0, shape * fit)

func to_canvas(point: Vector2) -> Vector2:
	var area := get_area()
	return area.position + (point - world.get("area").position) / world.get("area").size.max(Vector2.ONE) * area.size

func to_metres(point: Vector2) -> Vector2:
	var area := get_area()
	var metres: Rect2 = world.get("area")
	return (metres.position + (point - area.position) / area.size * metres.size).clamp(metres.position, metres.end)

func get_point(place: Resource) -> Vector2:
	return to_canvas(dragged_to if is_dragging and place == current else place.get("position"))

func _on_canvas_draw() -> void:
	if world == null:
		return
	var area := get_area()
	var scale := EditorInterface.get_editor_scale()
	var font := get_theme_default_font()
	canvas.draw_rect(area, Color(0.07, 0.09, 0.16))
	if world.get("picture"):
		canvas.draw_texture_rect(world.get("picture"), area, false)
	else:
		WorldMapPainter.draw_text(canvas, font, "Choose its map, and draw it", area.get_center(), int(14 * scale), Color.WHITE)
	for place: Resource in world.get("places"):
		if place == null:
			continue
		var point := get_point(place)
		var is_region: bool = place.get("kind") == WorldPlace.Kind.REGION
		if place == current:
			canvas.draw_circle(point, MARK * 1.8 * scale, Color(1.0, 0.86, 0.45, 0.45), true, -1.0, true)
		WorldMapPainter.draw_mark(canvas, place.get("kind"), point, MARK * scale)
		WorldMapPainter.draw_text(canvas, font, place.get("display_name"), point + (Vector2.ZERO if is_region else Vector2(0, MARK * 2.6 * scale)), int(13 * scale), Color.WHITE)

# --- Mouse and keys ---
func _on_canvas_input(event: InputEvent) -> void:
	if world == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		canvas.accept_event()
		if event.pressed:
			canvas.grab_focus()
			press_point = event.position
			select(find_at(event.position))
		elif is_dragging:
			is_dragging = false
			change("Move a place", current, &"position", dragged_to)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and current:
		if is_dragging or event.position.distance_to(press_point) > DRAG_START:
			is_dragging = true
			dragged_to = to_metres(event.position).round()
			canvas.queue_redraw()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_DELETE and current:
		canvas.accept_event()
		delete_place()

func find_at(point: Vector2) -> Resource:
	var nearest: Resource = null
	for place: Resource in world.get("places"):
		var distance := get_point(place).distance_to(point) if place else INF
		if distance < REACH * EditorInterface.get_editor_scale() and (nearest == null or distance < get_point(nearest).distance_to(point)):
			nearest = place
	return nearest

# --- Changes ---
func change(text: String, object: Object, property: StringName, value: Variant) -> void:
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action(text, UndoRedo.MERGE_DISABLE, object)
	undo_redo.add_do_property(object, property, value)
	undo_redo.add_undo_property(object, property, object.get(property))
	undo_redo.commit_action()
	refresh()
	changed.emit()

func set_places(text: String, places: Array) -> void:
	change(text, world, &"places", JRPGWorld.to_places(places))

func add_place() -> void:
	var place := JRPGWorld.make_place("New place", world.get("area").get_center(), WorldPlace.Kind.POINT)
	set_places("Add a place", Array(world.get("places")) + [place])
	select(place)

func delete_place() -> void:
	set_places("Delete a place", Array(world.get("places")).filter(func(place: Resource): return place != current))

## The map that was chosen, or null after telling what is missing.
func open_map() -> Node3D:
	var path := ResourceUID.ensure_path(world.get("map"))
	if path == "" or not ResourceLoader.exists(path):
		note.text = "First choose its map, in the form."
		select(null)
		return null
	return (ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate()

func find_places() -> void:
	var map := open_map()
	if map == null:
		return
	var found := JRPGWorld.find_new_places(world, map)
	map.free()
	note.text = "Nothing new." if found.is_empty() else "Added: %s." % ", ".join(found.map(func(place: Resource): return place.get("display_name")))
	if found:
		set_places("Find places", Array(world.get("places")) + found)

func draw_picture() -> void:
	var map := open_map()
	if map == null:
		return
	var image := JRPGWorld.draw_picture(map)
	var area := JRPGWorld.get_area(map)
	map.free()
	if image == null:
		note.text = "This map has no ground from the panel \"Ground\", so there is nothing to draw. You can choose any image as its picture."
		return
	note.text = NOTE
	var picture := JRPGWorld.save_picture(image, JRPGWorld.get_picture_path(world.resource_path))
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action("Draw the world map", UndoRedo.MERGE_DISABLE, world)
	for change_made: Array in [[&"picture", picture], [&"area", area]]:
		undo_redo.add_do_property(world, change_made[0], change_made[1])
		undo_redo.add_undo_property(world, change_made[0], world.get(change_made[0]))
	undo_redo.commit_action()
	refresh()
	changed.emit()
