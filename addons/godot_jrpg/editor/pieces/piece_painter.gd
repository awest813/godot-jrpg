## Puts pieces on the map with the mouse, or takes them out. A click is one, and dragging makes a row, a floor or a wood.
## Everything until the button is released is one step for the undo.
@tool
extends RefCounted

signal changed
## Escape, or another map.
signal cancelled

const GroundFinder := preload("res://addons/godot_jrpg/editor/ui/ground_finder.gd")

## The corner of the grid can be a bit higher than where the mouse is, in metres.
const ON_GROUND := 0.6

## The one in the hand. Empty is none.
var path: String = ""
var is_erasing: bool = false
## In metres. 0 is free.
var grid: float = JRPGPieces.DEFAULT_GRID
## Each one is turned and sized differently.
var is_random: bool = false
## In radians.
var turn: float = 0.0
var size: float = 1.0

## Shows what the next click does. It has no owner, so it is never saved.
var ghost: Node3D
var box: AABB
## The pieces put or taken out since the button was pressed. A dictionary has [code]node[/code] and [code]index[/code].
var stroke: Array = []
var is_painting: bool = false
var start: Vector3
var last: Vector3
var new_container: Node3D
## The ground of the map, when the row began on it: then the rest of the row goes up and down with it.
var ground: Ground3D

func hold(_path: String) -> void:
	finish()
	is_erasing = false
	path = _path
	remake_ghost()
	changed.emit()

func hold_eraser() -> void:
	finish()
	path = ""
	is_erasing = true
	remake_ghost()
	changed.emit()

func stop() -> void:
	finish()
	path = ""
	is_erasing = false
	remake_ghost()
	changed.emit()

func is_busy() -> bool:
	return path != "" or is_erasing

func set_random(_is_random: bool) -> void:
	is_random = _is_random
	if is_random:
		choose_look()
	else:
		size = 1.0
		turn = snappedf(turn, get_turn_step())
	update_ghost()

func get_turn_step() -> float:
	return PI / 2.0 if grid > 0.0 else PI / 4.0

## A quarter of a turn on the grid, and half of that when it is free.
func turn_around(direction: int = 1) -> void:
	if is_random:
		choose_look()
	else:
		turn = fposmod(turn + direction * get_turn_step(), TAU)
	update_ghost()
	changed.emit()

func choose_look() -> void:
	turn = randf() * TAU
	size = randf_range(JRPGPieces.MIN_SIZE, JRPGPieces.MAX_SIZE)

# --- Ghost ---
func remake_ghost() -> void:
	if is_instance_valid(ghost):
		ghost.queue_free()
	ghost = null
	if path == "":
		return
	ghost = (load(path) as PackedScene).instantiate() as Node3D
	if ghost == null:
		path = ""
		return
	box = JRPGPieces.get_box(ghost)
	# The mouse must not find it.
	for body in ghost.find_children("*", "CollisionObject3D", true, false):
		body.free()
	for player in ghost.find_children("*", "AudioStreamPlayer3D", true, false):
		player.free()
	ghost.hide()

func update_ghost() -> void:
	if is_instance_valid(ghost):
		ghost.rotation.y = turn
		ghost.scale = Vector3.ONE * size

func show_ghost(point: Vector3) -> void:
	var root := EditorInterface.get_edited_scene_root()
	if ghost.get_parent() != root:
		if ghost.get_parent():
			ghost.get_parent().remove_child(ghost)
		root.add_child(ghost)
	ghost.position = point
	ghost.visible = not is_painting or is_random
	update_ghost()

# --- Mouse ---
## Returns whether the event was used. The buttons that move the camera never are.
func handle_input(camera: Camera3D, event: InputEvent) -> bool:
	if not is_busy():
		return false
	if event is InputEventKey and event.pressed:
		return handle_key(event)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			press(camera, event.position)
		else:
			finish()
		return true
	if event is InputEventMouseMotion:
		if is_painting and not event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			finish()
		move(camera, event.position)
		return is_painting
	return false

func handle_key(event: InputEventKey) -> bool:
	if event.keycode == KEY_ESCAPE:
		stop()
		cancelled.emit()
		return true
	if event.keycode == KEY_R and not event.ctrl_pressed and not is_erasing:
		turn_around(-1 if event.shift_pressed else 1)
		return true
	return false

func press(camera: Camera3D, at: Vector2) -> void:
	is_painting = true
	if is_erasing:
		erase(camera, at)
		return
	var point: Variant = find_place(camera, at)
	if point == null:
		return
	start = JRPGPieces.snap(point, grid)
	last = start
	ground = JRPGGround.find(EditorInterface.get_edited_scene_root())
	if ground:
		var place := ground.to_local(start)
		if not ground.is_inside(place) or absf(place.y - get_surface(place)) > ON_GROUND:
			ground = null
	put(start)
	show_ghost(start)

func move(camera: Camera3D, at: Vector2) -> void:
	if is_erasing:
		if is_painting:
			erase(camera, at)
		return
	# A row stays at the height where it began, and doesn't climb on itself.
	var point: Variant = find_place(camera, at) if not is_painting or grid <= 0.0 \
			else Plane(Vector3.UP, start.y).intersects_ray(camera.project_ray_origin(at), camera.project_ray_normal(at))
	if point == null:
		return
	if not is_painting:
		show_ghost(JRPGPieces.snap(point, grid))
		return
	var step := JRPGPieces.get_step(box, grid)
	if grid > 0.0:
		for place in JRPGPieces.get_places(start, last, point, turn, step):
			put(place)
		last = point
	else:
		show_ghost(point)
		# A fast mouse jumps over some places.
		var count := maxi(1, ceili(last.distance_to(point) / (step.x * 0.5)))
		for i in count:
			var place := last.lerp(point, (i + 1.0) / count)
			if stroke.all(func(entry: Dictionary): return entry.node.position.distance_to(place) >= step.x * size):
				put(place)
		last = point

func find_place(camera: Camera3D, at: Vector2) -> Variant:
	var ignored: Array[RID] = []
	var container := get_container()
	if container:
		var made := stroke.map(func(entry: Dictionary): return entry.node)
		for piece in container.get_children():
			if piece is Node3D and (made.has(piece) or not JRPGPieces.can_hold(JRPGPieces.get_box(piece))):
				for body: CollisionObject3D in piece.find_children("*", "CollisionObject3D", true, false):
					ignored.append(body.get_rid())
	var point: Variant = GroundFinder.find(camera, at, ignored)
	var water := JRPGGround.find(EditorInterface.get_edited_scene_root())
	if point == null or water == null or not water.has_water or not JRPGPieces.is_on_water(path):
		return point
	var level := water.to_global(Vector3.UP * water.water_level).y
	if point.y >= level or not water.is_inside(water.to_local(point)):
		return point
	return Plane(Vector3.UP, level).intersects_ray(camera.project_ray_origin(at), camera.project_ray_normal(at))

func get_surface(point: Vector3) -> float:
	return JRPGGround.get_surface(ground, point, JRPGPieces.is_on_water(path))

# --- Changes ---
func get_container() -> Node3D:
	return EditorInterface.get_edited_scene_root().get_node_or_null(JRPGPieces.CONTAINER) as Node3D

func put(point: Vector3) -> void:
	if ground:
		point.y = ground.to_global(Vector3.UP * get_surface(ground.to_local(point))).y
	var root := EditorInterface.get_edited_scene_root()
	var container := get_container()
	if container == null:
		container = Node3D.new()
		container.name = JRPGPieces.CONTAINER
		root.add_child(container)
		container.owner = root
		new_container = container
	var place := Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), point)
	if JRPGPieces.is_taken(container, path, place):
		return
	var piece := (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	piece.name = path.get_file().get_basename().to_pascal_case()
	piece.transform = place
	container.add_child(piece, true)
	piece.owner = root
	stroke.append({node = piece, index = piece.get_index()})
	if is_random:
		choose_look()
		update_ghost()

func erase(camera: Camera3D, at: Vector2) -> void:
	var container := get_container()
	if container == null:
		return
	var piece := JRPGPieces.find_piece(container, camera.project_ray_origin(at), camera.project_ray_normal(at))
	if piece:
		EditorInterface.get_selection().remove_node(piece)
		stroke.append({node = piece, index = piece.get_index()})
		container.remove_child(piece)

## Tells the undo what was already done.
func finish() -> void:
	is_painting = false
	var root := EditorInterface.get_edited_scene_root()
	if stroke.is_empty() or root == null:
		stroke.clear()
		new_container = null
		return
	var undo_redo := EditorInterface.get_editor_undo_redo()
	var container := get_container()
	# Another scene was opened in the middle.
	if container == null or not is_erasing and stroke[0].node.get_parent() != container:
		stroke.clear()
		new_container = null
		return
	var title: String = stroke[0].node.scene_file_path.get_file().get_basename().capitalize()
	undo_redo.create_action(("Erase %s" if is_erasing else "Put %s") % (title if stroke.size() == 1 else "%d pieces" % stroke.size()),
			UndoRedo.MERGE_DISABLE, root, is_erasing)
	if new_container:
		undo_redo.add_do_method(root, "add_child", new_container)
		undo_redo.add_do_property(new_container, "owner", root)
		undo_redo.add_do_reference(new_container)
	for entry: Dictionary in stroke:
		if is_erasing:
			undo_redo.add_do_method(container, "remove_child", entry.node)
			# They come back from the last one to the first, and each action from its end.
			undo_redo.add_undo_property(entry.node, "owner", root)
			undo_redo.add_undo_method(container, "move_child", entry.node, entry.index)
			undo_redo.add_undo_method(container, "add_child", entry.node, true)
			undo_redo.add_undo_reference(entry.node)
		else:
			undo_redo.add_do_method(container, "add_child", entry.node, true)
			undo_redo.add_do_property(entry.node, "owner", root)
			undo_redo.add_do_reference(entry.node)
			undo_redo.add_undo_method(container, "remove_child", entry.node)
	if new_container:
		undo_redo.add_undo_method(root, "remove_child", new_container)
	undo_redo.commit_action(false)
	stroke.clear()
	new_container = null
