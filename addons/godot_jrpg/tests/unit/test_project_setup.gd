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

func test_a_new_map_can_look_like_the_ones_of_the_demo() -> void:
	for i in JRPGProjectSetup.LOOKS.size():
		var look := JRPGProjectSetup.LOOKS[i]
		var path := JRPGProjectSetup.create_map(FOLDER, "Test look", i)
		check(FileAccess.get_file_as_string(path).contains(JRPGProjectSetup.MAP_SCENE), "%s inherits the map of the addon" % look.title)
		var map := (load(path) as PackedScene).instantiate() as Map3D
		add_child(map)
		check_eq(map.display_name, "Test look", "%s has its own name" % look.title)
		check_eq(map.get_node("Events").get_child_count(), 0, "%s has no story" % look.title)
		check(map.has_node("Scenery") and map.has_node("Sun") and map.day_look != null or look.title.containsn("ruins"), "%s has light" % look.title)
		check(look.map == "" or map.music != null, "%s has music" % look.title)
		for j in 40:
			await get_tree().physics_frame
		check(absf(map.player.position.y) < 0.3 and map.player.is_on_floor(), "the player stands on %s" % look.title)
		map.free()
		DirAccess.remove_absolute(path)

func test_a_character_has_the_face_of_its_look() -> void:
	var player := JRPGLibrary.create_filled(&"Player", "Test")
	JRPGProjectSetup.set_visual(player, JRPGProjectSetup.DEMO + "characters/mage.tscn")
	check(player.visual.resource_path.ends_with("mage.tscn") and player.face.resource_path.ends_with("mage.png"), "both")
	var enemy := JRPGLibrary.create_filled(&"Enemy", "Test")
	JRPGProjectSetup.set_visual(enemy, JRPGProjectSetup.DEMO + "characters/skeleton_minion.tscn")
	check(enemy.visual != null, "an enemy has no face")

func test_the_files_of_the_game_go_first() -> void:
	check(JRPGLibrary.is_before("res://game/z.tres", "Z", "res://addons/godot_jrpg/demo/a.tres", "A"), "the ones of the game")
	check(not JRPGLibrary.is_before("res://addons/godot_jrpg/demo/a.tres", "A", "res://game/z.tres", "Z"), "and then the demo")
	check(JRPGLibrary.is_before("res://game/b.tres", "Item 2", "res://game/a.tres", "Item 10"), "by their names")

func test_what_the_framework_brings() -> void:
	for path: String in ["resources/skills/heal.tres", "resources/status/dead.tres", "demo/stuff/equippable/weapons/weapon.tres"]:
		check(JRPGLibrary.is_from_framework("res://addons/godot_jrpg/" + path), path)
	for path: String in ["res://game/skills/heal.tres", "res://addons/godot_jrpg/demo/skills/fire.tres"]:
		check(not JRPGLibrary.is_from_framework(path), path)

func test_a_new_enemy_is_an_easy_fight() -> void:
	var player: Player = JRPGLibrary.create_filled(&"Player", "Test")
	player.player_class = JRPGLibrary.create_filled(&"PlayerClass", "Test")
	player.refresh_traits()
	player.fill_up()
	var party: Party = JRPGLibrary.create_filled(&"Party")
	party.players = [player] as Array[Player]
	var settings: BattleSettings = JRPGLibrary.create_filled(&"BattleSettings")
	for i in 2:
		var entry := EnemySettings.new()
		entry.enemy = JRPGLibrary.create_filled(&"Enemy", "Test")
		settings.enemies.append(entry)
	var result: Dictionary = await load("res://addons/godot_jrpg/editor/battle_test/test_battle.gd").simulate(settings, party, 50, PartyOrderList.get_for_game().orders[0].brain)
	check(result.wins >= 49, "won %d of 50" % result.wins)
	check(result.hp > 0.3, "with %d%% of the HP" % roundi(result.hp * 100.0))
