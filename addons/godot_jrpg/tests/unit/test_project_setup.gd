extends TestCase

const FOLDER := "user://tests/new_game"

func test_new_map_can_be_played() -> void:
	var path := JRPGProjectSetup.create_map(FOLDER, "Test meadow")
	var map := (load(path) as PackedScene).instantiate() as Map3D
	check(map != null, "it is a map")
	add_child(map)
	var player := map.player
	check(player.position.distance_to(Vector3(0, 0, 6)) < 0.5, "the player is in the place to arrive")
	for i in 30:
		await get_tree().physics_frame
	check(absf(player.position.y) < 0.2, "and stands on the floor")
	map.free()
	DirAccess.remove_absolute(path)

func test_options_change_the_game() -> void:
	var party := JRPGLibrary.create_filled(&"Party")
	check_eq(ProjectOptions.get_resource("godot_jrpg/game/nothing", party), party, "an empty option uses the default")
