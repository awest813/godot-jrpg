## The button "Add event" above the 3D view. After choosing something, the next click puts it on the map.
@tool
extends MenuButton

const EVENTS := "res://addons/godot_jrpg/nodes/events/"

## What the next click places: scene, name, and what to do with the new node.
var pending: Dictionary = {}
## The entries of all the menus. The id of an item is its index here.
var entries: Array[Dictionary] = []

func _ready() -> void:
	text = "Add event"
	icon = get_theme_icon("Add", "EditorIcons")
	tooltip_text = "Puts people, enemies, chests and exits on the map."
	about_to_popup.connect(fill_menu)
	get_popup().id_pressed.connect(choose)

func fill_menu() -> void:
	var popup := get_popup()
	popup.clear(true)
	entries.clear()
	var people := add_submenu(popup, "Person")
	for path in JRPGLibrary.find_scenes(&"CharacterVisual3D"):
		add_entry(people, {title = get_file_title(path), scene = EVENTS + "npc_3d.tscn", visual = path, message = true})
	var fights := add_submenu(popup, "Enemy")
	for path in JRPGLibrary.find_resources(&"BattleSettings"):
		add_entry(fights, {title = get_file_title(path), scene = EVENTS + "encounter_3d.tscn", battle = path})
	var exits := add_submenu(popup, "Exit to")
	for path in JRPGLibrary.find_scenes(&"Map3D"):
		if path != EditorInterface.get_edited_scene_root().scene_file_path and not path.ends_with("/nodes/maps/map_3d.tscn"):
			add_entry(exits, {title = get_file_title(path), scene = EVENTS + "map_exit_3d.tscn", map = path})
	add_entry(popup, {title = "Chest", scene = EVENTS + "chest_3d.tscn"})
	add_entry(popup, {title = "Something to gather", scene = EVENTS + "gather_point_3d.tscn", node_name = "Herb"})
	add_entry(popup, {title = "Cauldron", scene = EVENTS + "cauldron_3d.tscn"})
	add_entry(popup, {title = "Save point", scene = EVENTS + "save_point_3d.tscn"})
	add_entry(popup, {title = "Street lamp", scene = "res://addons/godot_jrpg/nodes/time/lamp_post_3d.tscn", node_name = "Lamp", parent = "Lights"})
	add_entry(popup, {title = "Invisible event", scene = EVENTS + "character_event_3d.tscn", node_name = "Event"})
	add_entry(popup, {title = "Area of random battles", scene = EVENTS + "encounter_zone_3d.tscn", node_name = "BattleArea", is_editable = true})
	popup.add_separator()
	add_entry(popup, {title = "Fixed camera", scene = "res://addons/godot_jrpg/nodes/camera/camera_zone_3d.tscn", node_name = "CameraZone", is_editable = true})
	add_entry(popup, {title = "Place to arrive", scene = "", node_name = "Spawn", parent = "Spawns"})
	add_entry(popup, {title = "Place to walk to", scene = "", node_name = "Place", parent = "Places"})

func add_submenu(popup: PopupMenu, title: String) -> PopupMenu:
	var menu := PopupMenu.new()
	menu.id_pressed.connect(choose)
	popup.add_submenu_node_item(title, menu)
	return menu

func add_entry(menu: PopupMenu, entry: Dictionary) -> void:
	menu.add_item(entry.title, entries.size())
	entries.append(entry)

func get_file_title(path: String) -> String:
	return path.get_file().get_basename().capitalize()

func choose(id: int) -> void:
	pending = entries[id]
	text = "Click where the %s goes (Esc cancels)" % String(pending.title).to_lower()

func cancel() -> void:
	pending = {}
	text = "Add event"

## Returns whether the event was used.
func handle_input(camera: Camera3D, event: InputEvent) -> bool:
	if pending.is_empty():
		return false
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE \
			or event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		cancel()
		return true
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var point: Variant = find_ground(camera, event.position)
		if point != null:
			place(pending, point)
			cancel()
		return true
	return false

## Where the mouse touches the scenery, or the height 0 if there is none. Null if it points to the sky.
func find_ground(camera: Camera3D, at: Vector2) -> Variant:
	var from := camera.project_ray_origin(at)
	var direction := camera.project_ray_normal(at)
	var space := (EditorInterface.get_edited_scene_root() as Node3D).get_world_3d().direct_space_state
	var start := from
	# Goes through the walls, which can be invisible, until it finds a floor.
	for i in 16:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(start, from + direction * 500.0, 1))
		if hit.is_empty():
			break
		if hit.normal.y > 0.5:
			return hit.position
		start = hit.position + direction * 0.05
	return Plane(Vector3.UP).intersects_ray(from, direction)

func place(entry: Dictionary, point: Vector3) -> Node3D:
	var root := EditorInterface.get_edited_scene_root()
	var node: Node3D
	if entry.scene:
		node = (load(entry.scene) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	else:
		node = Marker3D.new()
	node.name = String(entry.get("node_name", entry.title)).to_pascal_case()
	var visual_path: String = entry.get("visual", "")
	if entry.has("battle"):
		var settings := load(entry.battle) as Resource
		node.set("settings", settings)
		visual_path = get_battle_visual(settings)
	if entry.has("map"):
		node.set("target_map", entry.map)
		var places := JRPGValidator.new().find_spawns(entry.map)
		node.set("spawn_point", places[0] if places else "")
		node.name = "To" + String(entry.title).to_pascal_case()
	if entry.has("message"):
		node.set("commands", make_greeting())

	var parent_name := String(entry.get("parent", "Events"))
	var parent := root.get_node_or_null(parent_name) as Node3D
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action("Add %s" % entry.title, UndoRedo.MERGE_DISABLE, root)
	if parent == null:
		parent = Node3D.new()
		parent.name = parent_name
		add_undoable(undo_redo, root, parent, root)
	add_undoable(undo_redo, parent, node, root)
	if visual_path:
		var visual := (load(visual_path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		visual.name = "Visual"
		add_undoable(undo_redo, node, visual, root)
	undo_redo.commit_action()
	if entry.has("is_editable"):
		root.set_editable_instance(node, true)
	node.global_position = point
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(node)
	return node

func add_undoable(undo_redo: EditorUndoRedoManager, parent: Node, child: Node, root: Node) -> void:
	undo_redo.add_do_method(parent, "add_child", child, true)
	undo_redo.add_do_property(child, "owner", root)
	undo_redo.add_do_reference(child)
	undo_redo.add_undo_method(parent, "remove_child", child)

## An enemy on the map looks like the first one of its battle.
func get_battle_visual(settings: Resource) -> String:
	for entry: Resource in settings.get("enemies"):
		var enemy := entry.get("enemy") as Resource if entry else null
		var visual := enemy.get("visual") as PackedScene if enemy else null
		if visual:
			return visual.resource_path
	return ""

func make_greeting() -> Resource:
	var message := JRPGLibrary.create(&"CommandShowMessage")
	message.set("text", "Hello!")
	var list := JRPGLibrary.create(&"CommandList")
	list.set("commands", Array([message], TYPE_OBJECT, &"Resource", load("res://addons/godot_jrpg/resources/events/commands/command.gd")))
	return list
