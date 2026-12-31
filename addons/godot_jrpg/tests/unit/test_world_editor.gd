## Drawing the map of the world and finding its places, in the editor.
extends TestCase

const FOLDER := "user://tests/world"
const LAND := "res://addons/godot_jrpg/demo/maps/kingdom.tscn"

## A file that an earlier run left would give the new ones another name.
func before_each() -> void:
	for file in DirAccess.get_files_at(FOLDER) if DirAccess.dir_exists_absolute(FOLDER) else PackedStringArray():
		DirAccess.remove_absolute(FOLDER.path_join(file))

func make_map() -> Node3D:
	var map := Node3D.new()
	var ground := JRPGGround.create(Vector2i(32, 32))
	var heights := JRPGGround.get_all_heights(ground)
	for z in 33:
		for x in 33:
			heights[z * 33 + x] = -3.0 if x < 10 else 1.0
	ground.heights = heights
	ground.has_water = true
	map.add_child(ground)
	return map

func test_the_picture_shows_water_and_land() -> void:
	var map := make_map()
	var image := JRPGWorld.draw_picture(map)
	check_eq(image.get_size(), Vector2i(64, 64), "two pixels in a metre")
	var water := image.get_pixel(4, 32)
	var land := image.get_pixel(50, 32)
	check(water.b > water.r, "the water is blue")
	check(land.g > land.b, "the land is green")
	check_eq(JRPGWorld.get_area(map), Rect2(-16, -16, 32, 32), "all the ground")
	map.free()

func test_a_map_without_ground_has_no_picture() -> void:
	var map := Node3D.new()
	check(JRPGWorld.draw_picture(map) == null, "nothing to draw")
	map.free()

func test_the_picture_is_saved_and_read_again() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var image := Image.create_empty(8, 8, false, Image.FORMAT_RGB8)
	image.fill(Color.RED)
	var path := FOLDER + "/picture.res"
	JRPGWorld.save_picture(image, path)
	var again := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Texture2D
	check_eq(again.get_size(), Vector2(8, 8), "the same size")
	check(again.get_image().get_pixel(3, 3).is_equal_approx(Color.RED), "the same colours")

func test_it_finds_the_exits_and_the_regions() -> void:
	var map := (load(LAND) as PackedScene).instantiate() as Node3D
	var world := WorldMap.new()
	var found := JRPGWorld.find_new_places(world, map)
	var names := found.map(func(place: Resource): return place.get("display_name"))
	check("Brackenford" in names and "The Old Road" in names, "the names of the maps: %s" % [names])
	check("Whisper Wood" in names, "the regions with a name")
	check_eq(found.size(), 5, "and nothing else")
	var wood := found[names.find("Whisper Wood")]
	check_eq(wood.get("kind"), WorldPlace.Kind.REGION, "a region")
	check_eq(wood.get("position"), Vector2(82, 14), "in its place")
	world.places.assign(found)
	check(JRPGWorld.find_new_places(world, map).is_empty(), "only once")
	map.free()

func test_a_new_land_has_its_world_map() -> void:
	var look := JRPGProjectSetup.LOOKS.find_custom(func(entry: Dictionary): return entry.has("is_world"))
	var before := ProjectOptions.get_text(ProjectOptions.WORLD_MAP)
	var path := JRPGProjectSetup.create_map(FOLDER, "Far land", look)
	var world := load(FOLDER + "/far_land_map.tres") as WorldMap
	check(world != null, "the file is there")
	if world == null: return
	check_eq(world.map, path, "it shows the new map")
	check_eq(world.area.size, Vector2(256, 256), "all of it")
	check(world.picture != null and world.picture.get_width() == 512, "with its picture")
	check_eq(ProjectOptions.get_text(ProjectOptions.WORLD_MAP), before, "a file alone doesn't change the project")

func test_the_check_finds_a_place_without_arrival() -> void:
	var world := WorldMap.new()
	world.map = LAND
	world.picture = PlaceholderTexture2D.new()
	var place := WorldPlace.new()
	place.display_name = "Lost Town"
	place.map = "res://addons/godot_jrpg/demo/maps/ruins.tscn"
	world.places = [place]
	var validator := JRPGValidator.new()
	validator.check_resource(world)
	check(validator.problems.any(func(problem: Dictionary): return problem.text.contains("FromRuins")), "nobody could arrive")
	place.can_travel_here = false
	validator = JRPGValidator.new()
	validator.check_resource(world)
	check(validator.problems.is_empty(), "fine when nobody travels there")
