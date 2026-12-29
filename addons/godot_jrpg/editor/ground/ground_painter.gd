## Shapes and paints the ground of the map with the mouse. It works while the button is held, and everything until it is
## released is one step for the undo.
@tool
extends RefCounted

signal changed
signal cancelled

enum Tool { NONE, RAISE, LOWER, SMOOTH, FLATTEN, PAINT }

const MIN_RADIUS := 1.0
const MAX_RADIUS := 12.0
## With all the strength, in metres per second.
const RAISE_SPEED := 8.0
## With all the strength, how much of the way in a second.
const EVEN_SPEED := 14.0
const RING_POINTS := 48
const RING_COLOR := Color(1.0, 0.85, 0.3)
## In metres, so the grass doesn't hide it.
const RING_HEIGHT := 0.06

var tool: Tool = Tool.NONE
## See [constant JRPGGround.TEXTURES].
var layer: int = 1
var radius: float = 3.0
var strength: float = 0.4

var ground: Ground3D
var is_painting: bool = false
## Shift changes raising and lowering, and makes the others smooth.
var is_shifted: bool = false
## Where the mouse is, in the space of the ground, or null.
var point: Variant = null
var last: Vector3
## Where the ground is brought to by [constant FLATTEN]: the height where the button was pressed.
var level: float
var ring: MeshInstance3D

# Before the button was pressed.
var old_heights: PackedFloat32Array
var old_paint: PackedByteArray
var standing: Array[Dictionary] = []

func hold(_tool: Tool, _layer: int = 1) -> void:
	finish()
	tool = _tool
	layer = _layer
	ground = JRPGGround.find(EditorInterface.get_edited_scene_root())
	if ground == null:
		tool = Tool.NONE
	hide_ring()
	changed.emit()

func stop() -> void:
	finish()
	tool = Tool.NONE
	ground = null
	hide_ring()
	changed.emit()

func is_busy() -> bool:
	return tool != Tool.NONE

func set_radius(_radius: float) -> void:
	radius = clampf(_radius, MIN_RADIUS, MAX_RADIUS)
	show_ring()

func get_tool() -> Tool:
	if is_shifted and tool == Tool.RAISE:
		return Tool.LOWER
	if is_shifted and tool == Tool.LOWER:
		return Tool.RAISE
	return Tool.SMOOTH if is_shifted and tool == Tool.FLATTEN else tool

# --- Mouse ---
## Returns whether the event was used. The buttons that move the camera never are.
func handle_input(camera: Camera3D, event: InputEvent) -> bool:
	if not is_busy() or not is_instance_valid(ground) or not ground.is_inside_tree():
		return false
	if event is InputEventWithModifiers:
		is_shifted = event.shift_pressed
	if event is InputEventKey and event.pressed:
		return handle_key(event)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			point_at(camera, event.position)
			press()
		else:
			finish()
		return true
	if event is InputEventMouseMotion:
		if is_painting and not event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			finish()
		point_at(camera, event.position)
		return is_painting
	return false

func handle_key(event: InputEventKey) -> bool:
	match event.keycode:
		KEY_ESCAPE:
			stop()
			cancelled.emit()
			return true
		KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
			set_radius(radius + (0.5 if event.keycode == KEY_BRACKETRIGHT else -0.5))
			changed.emit()
			return true
	return false

func point_at(camera: Camera3D, at: Vector2) -> void:
	point = JRPGGround.find_point(ground, camera.project_ray_origin(at), camera.project_ray_normal(at))
	show_ring()

# --- Brush ---
func press() -> void:
	if point == null:
		return
	is_painting = true
	last = point
	level = point.y
	old_heights = ground.heights
	old_paint = ground.paint
	if tool != Tool.PAINT:
		# The undo keeps the old ones, so the brush needs others.
		ground.heights = JRPGGround.get_all_heights(ground)
		standing = JRPGGround.find_standing(EditorInterface.get_edited_scene_root(), ground)
	tick(1.0 / 60.0)

## The brush works each frame while the button is held, also when the mouse is still.
func tick(delta: float) -> void:
	if not is_painting or point == null or not is_instance_valid(ground):
		return
	# A fast mouse jumps over some places.
	var steps := maxi(1, ceili(last.distance_to(point) / (radius * 0.3)))
	for i in steps:
		use_brush(last.lerp(point, (i + 1.0) / steps), minf(delta, 0.05) / steps)
	last = point
	if tool == Tool.PAINT:
		ground.show_picture()
	else:
		JRPGGround.move_standing(standing, ground)
	show_ring()

func use_brush(at: Vector3, delta: float) -> void:
	var heights := ground.heights
	var reach := Rect2i()
	match get_tool():
		Tool.RAISE:
			reach = JRPGGround.raise(heights, ground.size, at, radius, RAISE_SPEED * strength * delta)
		Tool.LOWER:
			reach = JRPGGround.raise(heights, ground.size, at, radius, -RAISE_SPEED * strength * delta)
		Tool.SMOOTH:
			reach = JRPGGround.smooth(heights, ground.size, at, radius, minf(EVEN_SPEED * strength * delta * 2.0, 1.0))
		Tool.FLATTEN:
			reach = JRPGGround.flatten(heights, ground.size, at, radius, level, minf(EVEN_SPEED * strength * delta, 1.0))
		Tool.PAINT:
			JRPGGround.paint(ground.picture, at, radius, layer)
	if reach.has_area():
		ground.update_meshes(reach)

## Tells the undo what was already done.
func finish() -> void:
	if not is_painting:
		return
	is_painting = false
	var root := EditorInterface.get_edited_scene_root()
	if root == null or not is_instance_valid(ground) or not root.is_ancestor_of(ground):
		return
	var undo_redo := EditorInterface.get_editor_undo_redo()
	if tool == Tool.PAINT:
		undo_redo.create_action("Paint the ground", UndoRedo.MERGE_DISABLE, root)
		undo_redo.add_do_property(ground, "paint", Ground3D.pack_picture(ground.picture))
		undo_redo.add_undo_property(ground, "paint", old_paint)
	else:
		JRPGGround.round_heights(ground.heights)
		JRPGGround.move_standing(standing, ground)
		undo_redo.create_action("Shape the ground", UndoRedo.MERGE_DISABLE, root)
		undo_redo.add_do_property(ground, "heights", ground.heights)
		undo_redo.add_undo_property(ground, "heights", old_heights)
		for entry in standing:
			if not entry.node.position.is_equal_approx(entry.position):
				undo_redo.add_do_property(entry.node, "position", entry.node.position)
				undo_redo.add_undo_property(entry.node, "position", entry.position)
	undo_redo.commit_action()
	standing.clear()

# --- Ring ---
func hide_ring() -> void:
	point = null
	if is_instance_valid(ring):
		ring.queue_free()
	ring = null

## The border of the brush, on the ground. It has no owner, so it is never saved.
func show_ring() -> void:
	if point == null or not is_instance_valid(ground):
		if is_instance_valid(ring):
			ring.hide()
		return
	if not is_instance_valid(ring):
		ring = MeshInstance3D.new()
		ring.mesh = ImmediateMesh.new()
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = RING_COLOR
		material.no_depth_test = true
		material.disable_fog = true
		ring.material_override = material
		ground.add_child(ring)
	ring.show()
	var mesh := ring.mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in RING_POINTS + 1:
		var place: Vector3 = point + Vector3(radius, 0, 0).rotated(Vector3.UP, TAU * i / RING_POINTS)
		mesh.surface_add_vertex(Vector3(place.x, ground.get_height(place) + RING_HEIGHT, place.z))
	mesh.surface_end()
