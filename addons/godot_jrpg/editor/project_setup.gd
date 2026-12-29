## Makes new maps, and everything that a new game needs to start.
@tool
class_name JRPGProjectSetup extends RefCounted

const MAP_SCENE := "res://addons/godot_jrpg/nodes/maps/map_3d.tscn"
const DEMO := "res://addons/godot_jrpg/demo/"
## A flat map of this many metres, with walls that nobody sees around it.
const MAP_SIZE := 30.0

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
		[ProjectOptions.START_HOUR, 9.0, PROPERTY_HINT_RANGE, "0,24,0.5"],
		[JRPGLibrary.IGNORED_FOLDERS_SETTING, JRPGLibrary.DEFAULT_IGNORED_FOLDERS, PROPERTY_HINT_NONE, ""],
	]:
		if not ProjectSettings.has_setting(setting[0]):
			ProjectSettings.set_setting(setting[0], setting[1])
		ProjectSettings.set_initial_value(setting[0], setting[1])
		ProjectSettings.set_as_basic(setting[0], true)
		ProjectSettings.add_property_info({name = setting[0], type = typeof(setting[1]), hint = setting[2], hint_string = setting[3]})

## A party with one character and a first map, which become the ones of the project. Returns the map.
static func create_game(folder: String, title: String, hero: String) -> String:
	var player_class := JRPGLibrary.create_filled(&"PlayerClass", "Adventurer")
	save(player_class, folder.path_join("actors/classes"), "Adventurer")
	var board := JRPGLibrary.create_filled(&"SkillBoard", hero)
	save(board, folder.path_join("actors/boards"), hero)
	var player := JRPGLibrary.create_filled(&"Player", hero)
	player.set("player_class", player_class)
	player.set("skill_board", board)
	player.set("visual", load(DEMO + "characters/knight.tscn"))
	player.set("face", load(DEMO + "characters/faces/knight.png"))
	save(player, folder.path_join("actors"), hero)
	var party := JRPGLibrary.create_filled(&"Party")
	party.set("players", Array([player], TYPE_OBJECT, &"Resource", JRPGLibrary.get_script_of(&"Player")))
	var party_path := save(party, folder.path_join("actors"), "party")
	var cast_path := save(JRPGLibrary.create_filled(&"SpeakerCast"), folder.path_join("dialogues"), "cast")
	var talks_path := save(JRPGLibrary.create_filled(&"PartyTalkList"), folder.path_join("dialogues"), "party talks")
	var map_path := create_map(folder.path_join("maps"), "First map")
	ProjectSettings.set_setting(ProjectOptions.STARTING_PARTY, party_path)
	ProjectSettings.set_setting(ProjectOptions.FIRST_MAP, map_path)
	ProjectSettings.set_setting(ProjectOptions.TITLE, title)
	ProjectSettings.set_setting(ProjectOptions.CAST, cast_path)
	ProjectSettings.set_setting(ProjectOptions.PARTY_TALKS, talks_path)
	ProjectSettings.set_setting("application/config/name", title)
	ProjectSettings.save()
	return map_path

static func save(resource: Resource, folder: String, title: String) -> String:
	DirAccess.make_dir_recursive_absolute(folder)
	var path := JRPGLibrary.get_free_path(folder, title)
	ResourceSaver.save(resource, path)
	resource.take_over_path(path)
	return path

## A map with a floor, light, a place to arrive and nothing else. It inherits [constant MAP_SCENE].
static func create_map(folder: String, title: String) -> String:
	var map := (load(MAP_SCENE) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_MAIN_INHERITED)
	map.name = title.to_pascal_case().validate_node_name()
	map.set("display_name", title)
	map.set("ambience", load("res://addons/godot_jrpg/resources/audio/ambience/birds.tres"))
	var environment := WorldEnvironment.new()
	environment.environment = load(DEMO + "world/outdoors.tres")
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
	add_floor(scenery, map)
	var markers := Node3D.new()
	add(map, markers, "Spawns", map)
	var start := Marker3D.new()
	start.position.z = 6.0
	add(markers, start, "Start", map)
	map.set("default_spawn", start)
	add(map, Node3D.new(), "Events", map)

	DirAccess.make_dir_recursive_absolute(folder)
	var path := JRPGLibrary.get_free_path(folder, title, "tscn")
	var scene := PackedScene.new()
	scene.pack(map)
	ResourceSaver.save(scene, path)
	map.free()
	return path

static func add_floor(scenery: Node3D, map: Node) -> void:
	var ground := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE * MAP_SIZE
	# The light is calculated in the vertices.
	mesh.subdivide_width = int(MAP_SIZE) - 1
	mesh.subdivide_depth = int(MAP_SIZE) - 1
	mesh.material = load("res://addons/godot_jrpg/resources/materials/ground.tres")
	ground.mesh = mesh
	add(scenery, ground, "Ground", map)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add(scenery, body, "Collision", map)
	var half := MAP_SIZE / 2.0
	for wall: Array in [
		["Floor", Vector3(MAP_SIZE, 1, MAP_SIZE), Vector3(0, -0.5, 0)],
		["North", Vector3(MAP_SIZE, 6, 1), Vector3(0, 3, -half - 0.5)],
		["South", Vector3(MAP_SIZE, 6, 1), Vector3(0, 3, half + 0.5)],
		["West", Vector3(1, 6, MAP_SIZE), Vector3(-half - 0.5, 3, 0)],
		["East", Vector3(1, 6, MAP_SIZE), Vector3(half + 0.5, 3, 0)],
	]:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = wall[1]
		shape.position = wall[2]
		add(body, shape, wall[0], map)

static func add(parent: Node, child: Node, title: String, map: Node) -> void:
	child.name = title
	parent.add_child(child)
	child.owner = map
