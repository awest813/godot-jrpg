extends TestCase

const SIZE := Vector2i(20, 16)

func make_heights(value: float = 0.0) -> PackedFloat32Array:
	var heights: PackedFloat32Array = []
	heights.resize((SIZE.x + 1) * (SIZE.y + 1))
	heights.fill(value)
	return heights

func make_ground() -> Ground3D:
	return JRPGGround.create(SIZE)

func test_a_brush_makes_a_hill() -> void:
	var ground := make_ground()
	var heights := JRPGGround.get_all_heights(ground)
	var reach := JRPGGround.raise(heights, SIZE, Vector3(2, 0, -3), 3.0, 2.0)
	ground.heights = heights
	check_near(ground.get_height(Vector3(2, 0, -3)), 2.0, "the top")
	check_near(ground.get_height(Vector3(6, 0, -3)), 0.0, "outside of the brush")
	var side := ground.get_height(Vector3(3.5, 0, -3))
	check(side > 0.5 and side < 1.6, "the side: %s" % side)
	check(reach.has_point(Vector2i(12, 5)) and not reach.has_point(Vector2i(17, 5)), "only these change: %s" % reach)
	JRPGGround.raise(heights, SIZE, Vector3(-10, 0, 8), 4.0, 500.0)
	check_near(heights[16 * 21], JRPGGround.MAX_HEIGHT, "a corner of the map, and never too high")
	ground.free()

func test_flatten_and_smooth() -> void:
	var heights := make_heights()
	JRPGGround.raise(heights, SIZE, Vector3.ZERO, 3.0, 4.0)
	var middle := 8 * 21 + 10
	JRPGGround.smooth(heights, SIZE, Vector3.ZERO, 3.0, 1.0)
	check(heights[middle] < 4.0 and heights[middle] > 2.0, "smoother: %s" % heights[middle])
	JRPGGround.flatten(heights, SIZE, Vector3.ZERO, 4.0, 1.5, 1.0)
	check_near(heights[middle], 1.5, "flat")
	check_near(heights[middle + 1], 1.5, "also around it")

func test_paint_covers_the_other_paint() -> void:
	var picture := Image.create_empty(SIZE.x * Ground3D.DETAIL, SIZE.y * Ground3D.DETAIL, false, Image.FORMAT_RGB8)
	JRPGGround.paint(picture, Vector3.ZERO, 2.0, 1)
	check_eq(picture.get_pixel(40, 32), Color(1, 0, 0), "the first layer")
	check_eq(picture.get_pixel(60, 32), Color(0, 0, 0), "not far away")
	JRPGGround.paint(picture, Vector3.ZERO, 2.0, 3)
	check_eq(picture.get_pixel(40, 32), Color(0, 0, 1), "another one covers it")
	var ground := make_ground()
	ground.paint = Ground3D.pack_picture(picture)
	add_child(ground)
	check_eq(ground.picture.get_pixel(40, 32), Color(0, 0, 1), "the ground keeps it")
	check(ground.paint.size() < 2000, "in little room: %d" % ground.paint.size())
	JRPGGround.paint(ground.picture, Vector3.ZERO, 3.0, 0)
	check_eq(ground.picture.get_pixel(40, 32), Color(0, 0, 0), "and the first texture cleans it")
	ground.free()

func test_what_is_walked_on_is_what_is_seen() -> void:
	var ground := make_ground()
	var heights := JRPGGround.get_all_heights(ground)
	JRPGGround.raise(heights, SIZE, Vector3(1, 0, 1), 5.0, 3.0)
	JRPGGround.raise(heights, SIZE, Vector3(-6, 0, -4), 3.0, -2.0)
	ground.heights = heights
	add_child(ground)
	ground.position = Vector3(5, 1, 2)
	await get_tree().physics_frame
	await get_tree().physics_frame
	for place: Vector3 in [Vector3(1, 0, 1), Vector3(2.3, 0, 2.4), Vector3(-5.6, 0, -4.7), Vector3(3.8, 0, -0.3), Vector3(-9.5, 0, 7.5)]:
		var from := ground.to_global(place + Vector3.UP * 10.0)
		var hit := ground.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 20.0, 1))
		check(not hit.is_empty(), "there is a floor in %s" % place)
		if hit:
			check_near(hit.position.y - 1.0, ground.get_height(place), "the height in %s" % place, 0.05)
	var found: Variant = JRPGGround.find_point(ground, ground.to_global(Vector3(1, 12, 9)), Vector3(0, -9, -8).normalized())
	check(found != null and found.distance_to(Vector3(1, 3, 1)) < 0.2, "the mouse finds the top: %s" % found)
	ground.free()

func test_things_go_up_with_the_ground() -> void:
	var map := Node3D.new()
	var ground := make_ground()
	map.add_child(ground)
	var pieces := Node3D.new()
	map.add_child(pieces)
	var table := Node3D.new()
	pieces.add_child(table)
	var cup := Node3D.new()
	cup.position = Vector3(0, 0.8, 0)
	pieces.add_child(cup)
	var far := Node3D.new()
	far.position = Vector3(8, 0, 0)
	pieces.add_child(far)
	add_child(map)
	check_eq(JRPGGround.find(map), ground, "the ground of the map")
	var standing := JRPGGround.find_standing(map, ground)
	var heights := JRPGGround.get_all_heights(ground)
	JRPGGround.raise(heights, SIZE, Vector3.ZERO, 3.0, 1.0)
	ground.heights = heights
	JRPGGround.move_standing(standing, ground)
	check_near(table.position.y, 1.0, "the table")
	check_near(cup.position.y, 1.8, "and what is on it")
	check_near(far.position.y, 0.0, "but not what is far")
	map.free()

func test_the_looks_have_their_textures() -> void:
	var looks := JRPGGround.find_looks()
	check(looks.size() >= 4 and looks.has(JRPGGround.DEFAULT_LOOK), "looks: %s" % looks)
	for look in looks:
		for layer in JRPGGround.get_layers(load(look)):
			check(layer.texture != null and layer.title != "", "%s has all its textures" % look)

func test_walking_through_the_valley() -> void:
	GameManager.start_new_game()
	var look := JRPGProjectSetup.LOOKS.find_custom(func(entry: Dictionary): return entry.has("is_valley"))
	var path := JRPGProjectSetup.create_map("user://tests/ground", "Test valley", look)
	var map := (load(path) as PackedScene).instantiate() as Map3D
	add_child(map)
	var ground := JRPGGround.find(map)
	var player := map.player
	player.global_position = Vector3(-14, ground.get_height(Vector3(-14, 0, 0)) + 0.1, 0)
	await get_tree().physics_frame
	var lowest := INF
	var highest := -INF
	var worst := 0.0
	Input.action_press("up")
	for i in 240:
		await get_tree().physics_frame
		var height := ground.get_height(player.global_position)
		lowest = minf(lowest, height)
		highest = maxf(highest, height)
		worst = maxf(worst, absf(player.global_position.y - height))
	Input.action_release("up")
	check(highest - lowest > 0.4, "over hills: %.2f to %.2f" % [lowest, highest])
	check(worst < 0.25, "the feet stay on the ground: %.2f" % worst)
	check(player.global_position.z < -6.0, "nothing stops the player: %s" % player.global_position)
	map.free()
	DirAccess.remove_absolute(path)
	GameManager.start_new_game()

## Rock is drawn from [code]cliff_end[/code] on.
func test_rock_is_too_steep_to_walk() -> void:
	GameManager.start_new_game()
	var end: float = load(JRPGGround.DEFAULT_LOOK).get_shader_parameter("cliff_end")
	for slope: float in [0.7, 1.25]:
		var is_rock := 1.0 - 1.0 / sqrt(1.0 + slope * slope) > end
		var map := (load(JRPGProjectSetup.MAP_SCENE) as PackedScene).instantiate() as Map3D
		var ground := make_ground()
		var heights := JRPGGround.get_all_heights(ground)
		for i in heights.size():
			heights[i] = clampf(6 - i / (SIZE.x + 1), 0, 3) * slope
		ground.heights = heights
		map.add_child(ground)
		add_child(map)
		map.player.global_position = Vector3(0, 0.05, 2)
		await get_tree().physics_frame
		Input.action_press("up")
		for i in 100:
			await get_tree().physics_frame
		Input.action_release("up")
		var height := map.player.global_position.y
		check(height < 0.5 if is_rock else height > slope * 2.0, "a slope of %s, %s: %.2f" % [slope, "rock" if is_rock else "no rock", height])
		check_eq(is_rock, slope > 1.0, "the rock of a slope of %s" % slope)
		map.free()
	GameManager.start_new_game()
