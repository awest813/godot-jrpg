## The button "Add event" above the 3D view. After choosing something, the next click puts it on the map.
@tool
extends Button

## Something was chosen, and waits for a click.
signal chosen

const Tools := preload("res://addons/godot_jrpg/editor/ui/tools.gd")
const GroundFinder := preload("res://addons/godot_jrpg/editor/ui/ground_finder.gd")
const EVENTS := "res://addons/godot_jrpg/nodes/events/"
## In metres, from an exit to where the player appears when coming back. Out of its area.
const ARRIVAL_DISTANCE := 3.0

## What the next click places: scene, name, and what to do with the new node.
var pending: Dictionary = {}
var entries: Array[Dictionary] = []

func _ready() -> void:
	text = "Add event"
	icon = get_theme_icon("Add", "EditorIcons")
	flat = true
	tooltip_text = "Puts people, enemies, chests and exits on the map."
	pressed.connect(func(): Tools.Picker.open(self, get_entries(), choose, "What goes on the map?"))

## Everything that can be on a map, in groups.
func get_entries() -> Array[Dictionary]:
	entries = []
	for thing: Dictionary in [
		{title = "Chest", scene = EVENTS + "chest_3d.tscn", icon = "item"},
		{title = "Something to gather", scene = EVENTS + "gather_point_3d.tscn", node_name = "Herb", icon = "ingredient", tooltip = "It grows again after a while."},
		{title = "Invisible event", scene = EVENTS + "character_event_3d.tscn", node_name = "Event", icon = "event", tooltip = "A place where something happens."},
		{title = "Notice board", scene = EVENTS + "notice_board_3d.tscn", icon = "quest_board", tooltip = "Requests that the player can take. Choose its \"Board\" in the inspector."},
		{title = "Slot machine", scene = EVENTS + "slot_machine_3d.tscn", icon = "game", tooltip = "Choose its \"Game\" in the inspector."},
		{title = "Card table", scene = EVENTS + "card_table_3d.tscn", icon = "game", tooltip = "Choose its \"Game\" in the inspector."},
		{title = "Save point", scene = EVENTS + "save_point_3d.tscn", icon = "quest"},
		{title = "Campfire", scene = EVENTS + "campfire_3d.tscn", icon = "element", tooltip = "The party rests and talks around it."},
		{title = "Cauldron", scene = EVENTS + "cauldron_3d.tscn", icon = "recipe", tooltip = "To mix ingredients."},
		{title = "Anvil", scene = EVENTS + "anvil_3d.tscn", icon = "equipment", tooltip = "To forge equipment and make it better."},
		{title = "Fishing place", scene = "res://addons/godot_jrpg/nodes/fishing/fishing_spot_3d.tscn", node_name = "Fishing", icon = "fish",
				is_editable = true, tooltip = "Put it at the edge of the water, and its marker \"Water\" where the bobber falls."},
		{title = "Statue", scene = EVENTS + "statue_3d.tscn", icon = "player_class"},
		{title = "Street lamp", scene = "res://addons/godot_jrpg/nodes/time/lamp_post_3d.tscn", node_name = "Lamp", parent = "Lights", icon = "home", tooltip = "It lights up in the evening."},
	]:
		add_entry("Things", thing)
	for path in sort_files(JRPGLibrary.find_scenes(&"CharacterVisual3D")):
		add_entry("Person", {title = get_file_title(path), scene = EVENTS + "npc_3d.tscn", visual = path, message = true, icon = "player"})
	for path in sort_files(JRPGLibrary.find_resources(&"BattleSettings")):
		add_entry("Enemy", {title = get_file_title(path), scene = EVENTS + "encounter_3d.tscn", battle = path, icon = "enemy",
				note = JRPGCatalog.get_note(load(path))})
	for path in sort_files(JRPGLibrary.find_resources(&"TeamMonster")):
		if load(path).get("enemy"):
			add_entry("Monster that joins", {title = get_file_title(path), scene = EVENTS + "encounter_3d.tscn", monster = path, icon = "team_monster",
					note = JRPGCatalog.get_note(load(path)), tooltip = "The player fights it, and then can take it along for the arenas."})
	add_entry("Enemy", {title = "Area of random battles", scene = EVENTS + "encounter_zone_3d.tscn", node_name = "BattleArea", is_editable = true, icon = "encounter_table",
			tooltip = "It has its own list of battles. Without a list it is a safe place."})
	for path in sort_files(JRPGLibrary.find_scenes(&"Map3D")):
		if path != EditorInterface.get_edited_scene_root().scene_file_path and not path.ends_with("/nodes/maps/map_3d.tscn"):
			add_entry("Exit to", {title = get_file_title(path), scene = EVENTS + "map_exit_3d.tscn", map = path, icon = "map"})
	add_entry("Places and cameras", {title = "Place to arrive", scene = "", node_name = "Spawn", parent = "Spawns", icon = "map", tooltip = "Where the player appears when coming from another map."})
	add_entry("Places and cameras", {title = "Place to walk to", scene = "", node_name = "Place", parent = "Places", icon = "walk", tooltip = "For the commands that move people."})
	add_entry("Places and cameras", {title = "Fixed camera", scene = "res://addons/godot_jrpg/nodes/camera/camera_zone_3d.tscn", node_name = "CameraZone", is_editable = true, icon = "camera",
			tooltip = "The camera of the player while they are inside of this area."})
	return entries

func sort_files(files: Array) -> Array:
	var sorted := files.duplicate()
	sorted.sort_custom(func(a: String, b: String): return JRPGLibrary.is_before(a, get_file_title(a), b, get_file_title(b)))
	return sorted

func add_entry(group: String, entry: Dictionary) -> void:
	entry.group = group
	entry.icon = JRPGCatalog.load_icon(entry.icon)
	entry.value = entries.size()
	entries.append(entry)

func get_file_title(path: String) -> String:
	return path.get_file().get_basename().capitalize()

func choose(id: int) -> void:
	chosen.emit()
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

func find_ground(camera: Camera3D, at: Vector2) -> Variant:
	return GroundFinder.find(camera, at)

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
	if entry.has("monster"):
		var monster := load(entry.monster) as Resource
		var settings := JRPGPeople.make_monster_battle(monster)
		node.set("settings", settings)
		node.set("comes_back", false)
		node.set("trample", Encounter3D.Trample.NEVER)
		node.set("commands", JRPGPeople.make_list([JRPGPeople.make(&"CommandRecruitMonster", {monster = monster})]))
		visual_path = get_battle_visual(settings)
	if entry.has("map"):
		node.set("target_map", entry.map)
		node.name = "To" + String(entry.title).to_pascal_case()
	if entry.has("message"):
		node.set("commands", JRPGPeople.make_list([JRPGPeople.make_message("Hello!")]))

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
	if entry.has("map"):
		add_arrival(undo_redo, root, MapExit3D.get_arrival_name(entry.map), point)
	undo_redo.commit_action()
	if entry.has("is_editable"):
		root.set_editable_instance(node, true)
	node.global_position = point
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(node)
	return node

## Next to a new exit, a place to come back from there, looking away from it.
func add_arrival(undo_redo: EditorUndoRedoManager, root: Node, title: String, exit: Vector3) -> void:
	var spawns := root.get_node_or_null("Spawns") as Node3D
	var start := root.get("default_spawn") as Marker3D
	if spawns == null or spawns.has_node(title):
		return
	var way := (start.global_position if start else Vector3.ZERO) - exit
	way.y = 0.0
	way = way.normalized() if way.length() > 0.5 else Vector3.BACK
	var marker := Marker3D.new()
	marker.name = title
	marker.position = exit + way * ARRIVAL_DISTANCE
	marker.rotation.y = atan2(-way.x, -way.z)
	add_undoable(undo_redo, spawns, marker, root)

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
