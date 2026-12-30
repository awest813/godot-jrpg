## Makes new maps, and everything that a new game needs to start.
@tool
class_name JRPGProjectSetup extends RefCounted

const MAP_SCENE := "res://addons/godot_jrpg/nodes/maps/map_3d.tscn"
const DEMO := "res://addons/godot_jrpg/demo/"
## A flat map of this many metres, with walls that nobody sees around it.
const MAP_SIZE := 32.0
const BIG_MAP_SIZE := 64.0
const HUGE_MAP_SIZE := 256.0
## What a new map can look like. One with a map has its scenery, its light and its sounds, without what happens in it.
const LOOKS: Array[Dictionary] = [
	{title = "Village", map = DEMO + "maps/town.tscn"},
	{title = "Country road", map = DEMO + "maps/road.tscn"},
	{title = "Ruins", map = DEMO + "maps/ruins.tscn"},
	{title = "Empty meadow", map = ""},
	{title = "Big empty meadow", map = "", size = BIG_MAP_SIZE},
	{title = "Valley with a path", map = "", size = BIG_MAP_SIZE, is_valley = true},
	{title = "Huge empty meadow", map = "", size = HUGE_MAP_SIZE, is_open = true},
	{title = "World with a coast", map = DEMO + "maps/kingdom.tscn", is_world = true},
	{title = "Lake and river", map = "", size = BIG_MAP_SIZE, is_lake = true},
	{title = "Empty ruins", map = DEMO + "maps/ruins.tscn", size = BIG_MAP_SIZE, is_empty = true},
]
const MEADOW := 3
## What a map takes from the one that it looks like.
const LOOK_PROPERTIES: PackedStringArray = ["music", "ambience", "night_ambience", "footstep", "day_look", "time_speed"]
## The nodes that are the story of a map, and not its look.
const STORY_NODES: PackedStringArray = ["Spawns", "Events", "Places"]
## The first room of the empty ruins, in metres. Its walls and floors are pieces of 4.
const ROOM_SIZE := 12
## In the valley.
const TREES := 70
const WALL_HEIGHT := 60.0
const PIECES := DEMO + "world/pieces/"
const FACES := DEMO + "characters/faces/%s.png"

## Settings with their default values, so they appear in the project settings.
static func register_settings() -> void:
	for setting: Array in [
		[ProjectOptions.STARTING_PARTY, "", PROPERTY_HINT_FILE, "*.tres"],
		[ProjectOptions.FIRST_MAP, "", PROPERTY_HINT_FILE, "*.tscn"],
		[ProjectOptions.TITLE, "", PROPERTY_HINT_NONE, ""],
		[ProjectOptions.CAST, "", PROPERTY_HINT_FILE, "*.tres"],
		[ProjectOptions.PARTY_TALKS, "", PROPERTY_HINT_FILE, "*.tres"],
		[ProjectOptions.SOUNDS, "", PROPERTY_HINT_FILE, "*.tres"],
		[ProjectOptions.BATTLE_TRANSITION, "", PROPERTY_HINT_FILE, "*.tres"],
		[ProjectOptions.ORDERS, "", PROPERTY_HINT_FILE, "*.tres"],
		[ProjectOptions.WORLD_MAP, "", PROPERTY_HINT_FILE, "*.tres"],
		[ProjectOptions.MONSTER_BOOK, "", PROPERTY_HINT_FILE, "*.tres"],
		[ProjectOptions.FISH_BOOK, "", PROPERTY_HINT_FILE, "*.tres"],
		[ProjectOptions.BONDS, "", PROPERTY_HINT_FILE, "*.tres"],
		[ProjectOptions.DIFFICULTIES, "", PROPERTY_HINT_FILE, "*.tres"],
		[ProjectOptions.START_HOUR, 9.0, PROPERTY_HINT_RANGE, "0,24,0.5"],
		[JRPGLibrary.IGNORED_FOLDERS_SETTING, JRPGLibrary.DEFAULT_IGNORED_FOLDERS, PROPERTY_HINT_NONE, ""],
	]:
		if not ProjectSettings.has_setting(setting[0]):
			ProjectSettings.set_setting(setting[0], setting[1])
		ProjectSettings.set_initial_value(setting[0], setting[1])
		ProjectSettings.set_as_basic(setting[0], true)
		ProjectSettings.add_property_info({name = setting[0], type = typeof(setting[1]), hint = setting[2], hint_string = setting[3]})

## A party with one character and a first map, which become the ones of the project. Returns the map.
static func create_game(folder: String, title: String, hero: String, visual: String = DEMO + "characters/knight.tscn", look: int = MEADOW) -> String:
	var player_class := JRPGLibrary.create_filled(&"PlayerClass", "Adventurer")
	save(player_class, folder.path_join("actors/classes"), "Adventurer")
	var board := JRPGLibrary.create_filled(&"SkillBoard", hero)
	save(board, folder.path_join("actors/boards"), hero)
	var player := JRPGLibrary.create_filled(&"Player", hero)
	player.set("player_class", player_class)
	player.set("skill_board", board)
	set_visual(player, visual)
	save(player, folder.path_join("actors"), hero)
	var party := JRPGLibrary.create_filled(&"Party")
	party.set("players", Array([player], TYPE_OBJECT, &"Resource", JRPGLibrary.get_script_of(&"Player")))
	var items: Dictionary = party.get("inventory").get("items").duplicate()
	items[load(DEMO + "items/tonic.tres")] = 3
	party.get("inventory").set("items", items)
	var party_path := save(party, folder.path_join("actors"), "party")
	var cast_path := save(JRPGLibrary.create_filled(&"SpeakerCast"), folder.path_join("dialogues"), "cast")
	var talks_path := save(JRPGLibrary.create_filled(&"PartyTalkList"), folder.path_join("dialogues"), "party talks")
	var book_path := save(JRPGLibrary.create_filled(&"MonsterBook"), folder.path_join("battle"), "monster book")
	var fish_path := save(JRPGLibrary.create_filled(&"FishBook"), folder.path_join("items"), "fish book")
	var bonds := JRPGLibrary.create_filled(&"BondBook")
	bonds.set("hero", player)
	var bonds_path := save(bonds, folder.path_join("bonds"), "bonds")
	var map_path := create_map(folder.path_join("maps"), "First map", look)
	ProjectSettings.set_setting(ProjectOptions.STARTING_PARTY, party_path)
	ProjectSettings.set_setting(ProjectOptions.FIRST_MAP, map_path)
	ProjectSettings.set_setting(ProjectOptions.TITLE, title)
	use_world_of(map_path)
	ProjectSettings.set_setting(ProjectOptions.CAST, cast_path)
	ProjectSettings.set_setting(ProjectOptions.PARTY_TALKS, talks_path)
	ProjectSettings.set_setting(ProjectOptions.MONSTER_BOOK, book_path)
	ProjectSettings.set_setting(ProjectOptions.FISH_BOOK, fish_path)
	ProjectSettings.set_setting(ProjectOptions.BONDS, bonds_path)
	ProjectSettings.set_setting("application/config/name", title)
	ProjectSettings.save()
	return map_path

## The scene of a character, with its face when there is one.
static func set_visual(actor: Resource, visual: String) -> void:
	actor.set("visual", load(visual))
	var face := FACES % visual.get_file().get_basename()
	if JRPGLibrary.has_property(actor, "face") and ResourceLoader.exists(face):
		actor.set("face", load(face))

static func save(resource: Resource, folder: String, title: String) -> String:
	DirAccess.make_dir_recursive_absolute(folder)
	var path := JRPGLibrary.get_free_path(folder, title)
	ResourceSaver.save(resource, path)
	resource.take_over_path(path)
	return path

## A map with a floor, light, a place to arrive and nothing else. It inherits [constant MAP_SCENE], and
## [param look] is one of [constant LOOKS].
static func create_map(folder: String, title: String, look: int = MEADOW) -> String:
	DirAccess.make_dir_recursive_absolute(folder)
	var path := JRPGLibrary.get_free_path(folder, title, "tscn")
	var map := inherit(MAP_SCENE, path, title.to_pascal_case().validate_node_name())
	map.set("display_name", title)
	var start := Marker3D.new()
	if LOOKS[look].map:
		copy_look(LOOKS[look].map, map, start, LOOKS[look].has("is_empty"))
		if LOOKS[look].has("is_empty"):
			add_room(map, start, LOOKS[look].size)
	else:
		add_meadow(map, start, LOOKS[look])
	var markers := Node3D.new()
	add(map, markers, "Spawns", map)
	add(markers, start, "Start", map)
	map.set("default_spawn", start)
	add(map, Node3D.new(), "Events", map)

	var scene := PackedScene.new()
	scene.pack(map)
	ResourceSaver.save(scene, path)
	map.free()
	if LOOKS[look].has("is_world"):
		create_world(folder, title, path)
	return path

## A scene that inherits another one, and changes with it. Godot only makes one from a file that says it.
static func inherit(base: String, path: String, title: String) -> Node:
	FileAccess.open(path, FileAccess.WRITE).store_string("[gd_scene format=3]\n\n[ext_resource type=\"PackedScene\" path=\"%s\" id=\"1\"]\n\n[node name=\"%s\" instance=ExtResource(\"1\")]\n" % [base, title])
	return (ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_MAIN)

## The [WorldMap] of a new land. Its places come from the exits: see
## [method JRPGWorld.find_new_places].
static func create_world(folder: String, title: String, map_path: String) -> String:
	var world := JRPGLibrary.create_filled(&"WorldMap", title)
	var map := (load(map_path) as PackedScene).instantiate() as Node3D
	var path := JRPGLibrary.get_free_path(folder, title + " map")
	world.set("map", map_path)
	world.set("area", JRPGWorld.get_area(map))
	world.set("picture", JRPGWorld.save_picture(JRPGWorld.draw_picture(map), JRPGWorld.get_picture_path(path)))
	map.free()
	ResourceSaver.save(world, path)
	world.take_over_path(path)
	return path

## The [WorldMap] made with a new land becomes the one of the game, if it had none.
static func use_world_of(map_path: String) -> void:
	for file in JRPGLibrary.find_files(["tres"], map_path.get_base_dir()):
		if JRPGLibrary.get_class_of_file(file) == &"WorldMap" and load(file).get("map") == map_path and ProjectOptions.get_text(ProjectOptions.WORLD_MAP) == "":
			ProjectSettings.set_setting(ProjectOptions.WORLD_MAP, file)
			ProjectSettings.save()

## Everything of the map in [param path] that is only to be seen and heard. Its cameras stay there too, because they
## are for its own story. [param only_light] leaves out what it is built of.
static func copy_look(path: String, map: Node, start: Marker3D, only_light: bool = false) -> void:
	var model := (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
	for property in LOOK_PROPERTIES:
		map.set(property, model.get(property))
	start.transform = (model.get("default_spawn") as Marker3D).transform
	for node in model.get_children():
		if not map.has_node(NodePath(node.name)) and not STORY_NODES.has(node.name) and not node is Area3D \
				and (not only_light or node is WorldEnvironment or node is DirectionalLight3D):
			var title := node.name
			model.remove_child(node)
			set_owner_of_all(node, null)
			map.add_child(node)
			node.name = title
			set_owner_of_all(node, map)
	model.free()

## What is inside of an instanced scene belongs to that scene.
static func set_owner_of_all(node: Node, owner: Node) -> void:
	node.owner = owner
	if node.scene_file_path == "":
		for child in node.get_children():
			set_owner_of_all(child, owner)

static func add_meadow(map: Node, start: Marker3D, look: Dictionary) -> void:
	var size: float = look.get("size", MAP_SIZE)
	map.set("ambience", load("res://addons/godot_jrpg/resources/audio/ambience/birds.tres"))
	var environment := WorldEnvironment.new()
	environment.environment = load(DEMO + ("world/open_land.tres" if look.has("is_open") else "world/outdoors.tres"))
	add(map, environment, "WorldEnvironment", map)
	map.set("day_look", load("res://addons/godot_jrpg/resources/time/default_day.tres"))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, 32, 0)
	sun.light_color = Color(1, 0.86, 0.66)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 32.0
	add(map, sun, "Sun", map)
	var scenery := Node3D.new()
	add(map, scenery, "Scenery", map)
	var ground := JRPGGround.create(Vector2i.ONE * int(size))
	add(scenery, ground, "Ground", map)
	add_limits(scenery, map, size, false)
	start.position.z = 6.0
	if look.has("is_valley"):
		start.position.z = size / 2.0 - 6.0
		JRPGGround.make_valley(ground, start.position)
		add_trees(map, ground, func(place: Vector3): return absf(place.x - JRPGGround.get_path_x(place.z, start.position)) > 6.0)
	if look.has("is_lake"):
		start.position.z = size / 2.0 - 6.0
		JRPGGround.make_lake(ground)
		add_trees(map, ground, func(place: Vector3): return ground.get_height(place) > ground.water_level + 0.6 \
				and JRPGGround.get_way_from_path(Vector2(place.x, place.z)) > 5.0)
		for piece in JRPGGround.LAKE_PIECES:
			add_piece(map, map.get_node(JRPGPieces.CONTAINER), "on_the_water/%s.glb" % piece[0],
					Vector3(piece[1].x, ground.water_level, piece[1].y), piece[2])

## A room of stone with a way out, to go on from there. The floor that nobody sees goes on outside of it.
static func add_room(map: Node, start: Marker3D, size: float) -> void:
	var scenery := Node3D.new()
	add(map, scenery, "Scenery", map)
	add_limits(scenery, map, size)
	var container := Node3D.new()
	add(map, container, JRPGPieces.CONTAINER, map)
	var half := ROOM_SIZE / 2.0
	for i in 3:
		var along := (i - 1) * 4.0
		for j in 3:
			add_piece(map, container, "paths_and_floors/stone_floor.glb", Vector3(along, 0, (j - 1) * 4.0))
		add_piece(map, container, "walls_and_fences/stone_doorway.glb" if i == 1 else "walls_and_fences/stone_wall.glb", Vector3(along, 0, -half))
		add_piece(map, container, "walls_and_fences/stone_wall.glb", Vector3(along, 0, half))
		add_piece(map, container, "walls_and_fences/stone_wall.glb", Vector3(-half, 0, along), 90.0)
		add_piece(map, container, "walls_and_fences/stone_wall.glb", Vector3(half, 0, along), 90.0)
	for side in [-1, 1]:
		add_piece(map, container, "ruins/brazier.tscn", Vector3(side * 4.0, 0, -4.5))
	start.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, 3))

static func add_piece(map: Node, container: Node, path: String, position: Vector3, degrees: float = 0.0) -> void:
	var piece := (load(PIECES + path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	piece.position = position
	piece.rotation_degrees.y = degrees
	container.add_child(piece, true)
	piece.name = path.get_file().get_basename().to_pascal_case()
	piece.owner = map

## A wood where [param is_free] says, always the same.
static func add_trees(map: Node, ground: Ground3D, is_free: Callable) -> void:
	var container := Node3D.new()
	add(map, container, JRPGPieces.CONTAINER, map)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var places: Array[Vector3] = []
	var half := ground.size / 2.0 - Vector2.ONE * 2.0
	for i in TREES * 6:
		var place := Vector3(rng.randf_range(-half.x, half.x), 0, rng.randf_range(-half.y, half.y))
		if places.size() < TREES and is_free.call(place) \
				and places.all(func(other: Vector3): return other.distance_to(place) > 3.0):
			places.append(place)
			add_piece(map, container, "nature/tree.glb", place + Vector3.UP * ground.get_height(place), rng.randf() * 360.0)

## Walls around the map and, if it has no ground, a floor to walk on. Nobody sees them.
static func add_limits(scenery: Node3D, map: Node, size: float, has_floor: bool = true) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add(scenery, body, "Collision", map)
	var half := size / 2.0
	for wall: Array in [
		["Floor", Vector3(size, 1, size), Vector3(0, -0.5, 0)],
		["North", Vector3(size, WALL_HEIGHT, 1), Vector3(0, 0, -half - 0.5)],
		["South", Vector3(size, WALL_HEIGHT, 1), Vector3(0, 0, half + 0.5)],
		["West", Vector3(1, WALL_HEIGHT, size), Vector3(-half - 0.5, 0, 0)],
		["East", Vector3(1, WALL_HEIGHT, size), Vector3(half + 0.5, 0, 0)],
	]:
		if wall[0] == "Floor" and not has_floor:
			continue
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = wall[1]
		shape.position = wall[2]
		add(body, shape, wall[0], map)

static func add(parent: Node, child: Node, title: String, map: Node) -> void:
	child.name = title
	parent.add_child(child)
	child.owner = map
