## The small map in the corner: when it is there, what it shows, and where its star leads.
extends TestCase

const FOLDER := "res://addons/godot_jrpg/demo/"
const TOWN := FOLDER + "maps/town.tscn"
const ROAD := FOLDER + "maps/road.tscn"
const RUINS := FOLDER + "maps/ruins.tscn"
const LAND := FOLDER + "maps/kingdom.tscn"

var map: Map3D
var corner: CornerMap

func before_each() -> void:
	GameManager.start_new_game()
	GameSettings.load_file()
	GameSettings.corner_map = CornerMap.Mode.NORTH_UP

func after_each() -> void:
	GameSettings.corner_map = CornerMap.Mode.NORTH_UP
	if map:
		map.free()
		map = null
	GameManager.start_new_game()

func open(path: String) -> void:
	map = (load(path) as PackedScene).instantiate()
	var opening := map.get_node_or_null("Events/Opening")
	if opening:
		opening.free()
	add_child(map)
	corner = map.get_node("UI/CornerMap")
	look()

func look() -> void:
	corner.wait = 0.0
	corner._process(1.0)

func make_step(path: String, place: String = "") -> QuestStep:
	var step := QuestStep.new()
	step.map = path
	step.goal = place
	return step

func get_place(path: NodePath) -> Vector2:
	return CornerMap.get_place(map.get_node(path))

func test_it_is_there_while_the_player_walks() -> void:
	open(TOWN)
	check(corner.visible and corner.modulate.a == 1.0, "on the map")
	GameManager.change_game_state(GameManager.GameStates.DIALOGUE)
	look()
	check(not corner.visible, "not in a dialogue")
	GameManager.change_game_state(GameManager.GameStates.MAP)
	look()
	check(corner.visible, "again")
	GameSettings.corner_map = CornerMap.Mode.OFF
	look()
	check(not corner.visible, "the player turned it off")

func test_a_map_can_do_without_it() -> void:
	map = (load(TOWN) as PackedScene).instantiate()
	map.shows_corner_map = false
	add_child(map)
	corner = map.get_node("UI/CornerMap")
	check(not corner.is_processing() and not corner.visible and corner.picture_camera == null, "nothing is made")

func test_it_shows_exits_and_people() -> void:
	open(TOWN)
	check(corner.exits.has(map.get_node("Events/ToRoad")), "the gate")
	check(corner.people.has(map.get_node("Events/Hunter")), "the hunter")
	check(not corner.people.has(map.get_node("Events/TamAside")), "not who isn't there yet")
	check(CornerMap.has_news(map.get_node("Events/Hunter")), "who has a quest to give")
	check_eq(corner.get_exit_kind(map.get_node("Events/ToRoad")), WorldPlace.Kind.GATE, "an exit to the land")

func test_the_picture_has_everything_but_people() -> void:
	open(TOWN)
	var camera := corner.picture_camera
	for marker in ["Spawns/Start", "Events/ToRoad", "Events/Hunter"]:
		check(camera.area.has_point(get_place(marker)), "%s is in the picture" % marker)
	check(camera.size.x <= MapCamera.LONGEST and camera.size.y <= MapCamera.LONGEST, "not too big")
	check_near(float(camera.size.x) / camera.size.y, camera.area.size.x / camera.area.size.y, "the same shape", 0.02)
	var houses := map.get_node("Scenery").find_children("*", "MeshInstance3D", true, false)
	check(houses.size() > 0 and houses.all(func(mesh: MeshInstance3D): return mesh.layers & MapCamera.LAYER), "the houses")
	for person: Node in [map.get_node("Events/Hunter"), map.player]:
		check(person.find_children("*", "MeshInstance3D", true, false).all(func(mesh: MeshInstance3D): return mesh.layers & MapCamera.LAYER == 0), "not %s" % person.name)

func test_the_land_uses_the_picture_of_the_world_map() -> void:
	open(LAND)
	check(corner.picture_camera == null, "no other picture")
	check_eq(corner.area, GameManager.world_map.area, "all the land")
	check_eq(corner.places.size(), 2, "the pier and the clearing")
	check_eq(corner.get_exit_kind(map.get_node("Events/ToTown")), WorldPlace.Kind.TOWN, "a house for the town")

func test_directions() -> void:
	open(TOWN)
	var middle := corner.size / 2.0
	var here := corner.get_middle()
	check(corner.to_corner(here + Vector2(0, -5)).y < middle.y, "the north is up")
	check(corner.to_corner(here + Vector2(5, 0)).x > middle.x, "the east is on the right")
	corner.turn = PI / 2.0
	var ahead := corner.to_corner(here + Vector2(-5, 0))
	check(ahead.y < middle.y - 1.0 and absf(ahead.x - middle.x) < 0.01, "turning, what the camera sees is up")
	check(corner.to_corner(here + Vector2(500, 0), true).distance_to(middle) < middle.x, "what is far stays at the border")

func test_the_star_leads_to_the_next_step() -> void:
	open(TOWN)
	check_eq(corner.find_goal(make_step(TOWN, "Hunter")), get_place("Events/Hunter"), "someone here")
	check_eq(corner.find_goal(make_step(TOWN, "TamAside")), null, "someone who isn't here")
	check_eq(corner.find_goal(make_step(TOWN)), null, "here, but nobody knows where")
	check_eq(corner.find_goal(make_step(ROAD)), get_place("Events/ToRoad"), "far away: the way out")
	check_eq(corner.find_goal(QuestStep.new()), null, "a step without a place")

func test_the_star_on_the_way() -> void:
	open(ROAD)
	check_eq(corner.find_goal(make_step(RUINS, "King")), get_place("Events/ToRuins"), "the next map")
	check_eq(corner.find_goal(make_step(TOWN)), get_place("Events/ToTown"), "back to the land, and from there to the town")
	map.free()
	open(LAND)
	check_eq(corner.find_goal(make_step(TOWN)), get_place("Events/ToTown"), "an exit")
	check_eq(corner.find_goal(make_step(RUINS)), GameManager.world_map.find_place(RUINS).position, "a place of the world map")

func test_an_active_quest_has_its_star() -> void:
	open(ROAD)
	check(corner.goals.is_empty(), "no quests")
	GameManager.quests.start(load(FOLDER + "quests/kings_rest.tres"))
	look()
	check_eq(corner.goals, [get_place("Events/ToRuins")] as Array[Vector2], "to the ruins")
