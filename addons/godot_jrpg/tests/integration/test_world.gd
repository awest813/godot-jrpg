## The land of the demo: its regions, its enemies, its map and travelling.
extends TestCase

const FOLDER := "res://addons/godot_jrpg/demo/"
const LAND := FOLDER + "maps/kingdom.tscn"
const TOWN := FOLDER + "maps/town.tscn"
const RUINS := FOLDER + "maps/ruins.tscn"

var director: Director
var map: Map3D
var world: WorldMap

func before_each() -> void:
	director = (load("res://addons/godot_jrpg/nodes/director/director.tscn") as PackedScene).instantiate()
	director.splash_screen = load(LAND)
	GameManager.start_new_game()
	add_child(director)
	await wait_until(func(): return director.current_scene is Map3D and not SceneFlow.is_changing)
	map = director.current_scene
	world = GameManager.world_map

func after_each() -> void:
	director.queue_free()
	await director.tree_exited
	GameManager.start_new_game()

func wait_until(condition: Callable, seconds: float = 10.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call():
		if Time.get_ticks_msec() > end:
			return false
		await get_tree().create_timer(0.02).timeout
	return true

func go_to(x: float, z: float) -> void:
	map.player.global_position = Vector3(x, Ground3D.find_for(map).get_height(Vector3(x, 0, z)) + 0.1, z)
	for i in 4:
		await get_tree().physics_frame

func change_to(path: String) -> void:
	var before := map.get_instance_id()
	SceneFlow.change_scene(load(path))
	await wait_until(func(): return director.current_scene is Map3D and director.current_scene.get_instance_id() != before and not SceneFlow.is_changing)
	map = director.current_scene

func open_map() -> MenuMap:
	var event := InputEventAction.new()
	event.action = "map"
	event.pressed = true
	map._unhandled_input(event)
	return MenuManager.stack.back() as MenuMap if MenuManager.stack else null

func find(title: String) -> WorldPlace:
	return world.places.filter(func(place: WorldPlace): return place.display_name == title)[0]

# --- The land ---
func test_the_regions_have_their_own_enemies() -> void:
	await go_to(-20, 28)
	check_eq(map.random_encounters.get_table(), map.encounters, "the downs")
	await go_to(74, 13)
	check_eq(map.random_encounters.get_table(), load(FOLDER + "battle/wood.tres"), "the wood")
	check_eq(map.region, "Whisper Wood", "its name is known")
	await go_to(24, -62)
	check_eq(map.random_encounters.get_table(), load(FOLDER + "battle/heights.tres"), "the heights")
	await go_to(-80, 30)
	check_eq(map.random_encounters.get_table(), null, "nobody walks on the shore")

func test_a_region_is_asked_for_any_point() -> void:
	check_eq(map.random_encounters.get_table_at(Vector3(82, 0, 14)), load(FOLDER + "battle/wood.tres"), "in the circle")
	check_eq(map.random_encounters.get_table_at(Vector3(82 - 39, 0, 14)), map.encounters, "out of it")
	check_eq(map.random_encounters.get_table_at(Vector3(-30, 0, 60)), null, "in the town")

func test_the_name_of_a_region_appears() -> void:
	map.name_tween.kill()
	await go_to(74, 13)
	check_eq(map.name_label.text, "Whisper Wood", "in the middle of the screen")
	await go_to(40, 27)
	check_eq(map.region, "", "nowhere in particular")

func test_enemies_walk_around_the_player() -> void:
	await go_to(0, -25)
	map.roaming.rng.seed = 3
	for i in 80:
		map.roaming._physics_process(RoamingEnemies.INTERVAL)
	var foes := map.roaming.foes
	check_eq(foes.size(), map.encounters.visible_count, "as many as the list says")
	var ground := Ground3D.find_for(map)
	for foe in foes:
		var distance := foe.global_position.distance_to(map.player.global_position)
		check(distance > RoamingEnemies.NEAR - 1.0 and distance < RoamingEnemies.FAR + 1.0, "not too near and not too far: %.1f" % distance)
		check_near(ground.get_height(foe.global_position), foe.global_position.y, "on the ground", 0.15)
		check(not ground.is_deep_at(foe.global_position), "dry")
		check_eq(map.random_encounters.get_table_at(foe.global_position), map.encounters, "in the same region")
		check(foe.visual != null, "they can be seen")
	await go_to(-80, 30)
	map.roaming._physics_process(RoamingEnemies.INTERVAL)
	check(map.roaming.foes.is_empty(), "they are forgotten far away")

func test_a_beaten_enemy_disappears() -> void:
	await go_to(0, -25)
	var foe := map.roaming.add_foe(map.encounters, Vector3(6, 0, -25))
	foe.finish(false)
	map.roaming._physics_process(RoamingEnemies.INTERVAL)
	check(map.roaming.foes.is_empty() or map.roaming.foes[0] != foe, "it is gone")
	check(not GameManager.get_switch(foe.get_self_switch()), "the save doesn't remember it")

func test_visible_enemies_are_not_random_battles_too() -> void:
	await go_to(0, -25)
	map.random_encounters.goal = 0.01
	map.random_encounters._on_player_walked(50.0)
	check_eq(map.random_encounters.danger, 0.0, "nothing hidden")

# --- Drawing ---
func test_the_wood_is_drawn_in_groups() -> void:
	var batches := map.get_node("PieceBatches") as PieceBatches
	var trees := map.get_node("Pieces").get_children().filter(func(piece: Node): return piece.scene_file_path.ends_with("/tree.glb"))
	check(trees.size() > 50, "there are many trees")
	var tree := trees[0] as Node3D
	await get_tree().process_frame
	check(tree.find_children("*", "MeshInstance3D", true, false).is_empty(), "the tree itself draws nothing")
	check(not tree.find_children("*", "StaticBody3D", true, false).is_empty(), "but nobody walks through it")
	var bark: Mesh = null
	var fresh := (load(tree.scene_file_path) as PackedScene).instantiate()
	bark = (fresh.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	fresh.free()
	var count := 0
	for batch: MultiMeshInstance3D in batches.get_children():
		if batch.multimesh.mesh == bark:
			count += batch.multimesh.instance_count
	check_eq(count, trees.size(), "all of them are drawn")

func test_what_the_fog_hides_is_not_drawn() -> void:
	var batches := map.get_node("PieceBatches") as PieceBatches
	check_eq(batches.view_distance, 170.0, "the end of the fog")
	check(Ground3D.find_for(map).chunks.values()[0].visibility_range_end > 170.0, "the ground too")
	var before := batches.small[0].visibility_range_end
	batches.set_detail(0.5)
	check(batches.small[0].visibility_range_end < before, "the grass is seen from nearer with less quality")

# --- The map of the menu ---
func test_the_map_shows_the_party_and_the_quest() -> void:
	GameManager.quests.start(load(FOLDER + "quests/kings_rest.tres"))
	var menu := open_map()
	check(menu != null, "it opens")
	if menu == null: return
	check_eq(GameManager.game_state, GameManager.GameStates.MENU, "the game waits")
	check(menu.view.party_place.distance_to(world.to_picture(Vector2(-30, 38))) < 0.01, "where the player is")
	check(menu.view.quests.has(find("The Old Road")), "a star on the next step")
	check(not menu.places.has(find("Whisper Wood")), "a region is only a name")
	menu.show_place(find("The Old Road"))
	# Drawing it must not fail either.
	for i in 3:
		await get_tree().process_frame
	check(menu.details.get_parsed_text().contains("haven't been there"), "not visited yet")
	menu.queue_free()
	await menu.tree_exited
	check_eq(GameManager.game_state, GameManager.GameStates.MAP, "and closes")

func test_travelling_to_a_place_that_was_visited() -> void:
	var town := find("Brackenford")
	check(not world.can_travel_to(town, map), "nobody was there")
	await change_to(TOWN)
	check(town.is_visited(), "now the party was")
	check(not world.can_travel_to(town, map), "but they are in it")
	await change_to(LAND)
	await go_to(74, 13)
	var menu := open_map()
	if not check_menu(menu): return
	menu._on_place_pressed(town)
	check(not SceneFlow.is_changing and menu.asked == town, "it asks first")
	menu._on_place_pressed(town)
	var before := map.get_instance_id()
	check(await wait_until(func(): return director.current_scene is Map3D and director.current_scene.get_instance_id() != before and not SceneFlow.is_changing), "the party goes")
	map = director.current_scene
	check(map.player.global_position.distance_to((map.find_child("FromTown") as Marker3D).global_position) < 1.0, "in front of the gate")
	check(MenuManager.stack.is_empty() and GameManager.game_state == GameManager.GameStates.MAP, "and can walk")

func check_menu(menu: MenuMap) -> bool:
	check(menu != null, "the map opens")
	return menu != null

func test_nobody_leaves_a_dungeon_that_way() -> void:
	GameManager.set_switch(WorldPlace.get_visit_switch(TOWN))
	await change_to(RUINS)
	check(not world.can_travel_to(find("Brackenford"), map), "the ruins forbid it")
	var menu := open_map()
	if not check_menu(menu): return
	check(menu.view.party_place.distance_to(world.to_picture(find("The King's Rest").position)) < 0.001, "the party is shown on the place")
	menu.queue_free()
	await menu.tree_exited

func test_a_secret_place_and_a_condition() -> void:
	var place := WorldPlace.new()
	place.map = TOWN
	place.is_secret = true
	check(not place.is_known(), "nobody knows it")
	GameManager.set_switch(WorldPlace.get_visit_switch(TOWN))
	check(place.is_known(), "after a visit")
	var condition := ConditionSwitch.new()
	condition.switch_name = "test_place"
	place.condition = condition
	check(not place.is_known(), "the condition counts too")
	place.condition = null
	place.inner_maps = [RUINS]
	check(place.has_map(RUINS), "a map inside of it")

# --- Flying ---
func fly_to(menu: MenuMap, place: WorldPlace) -> void:
	var before := map.get_instance_id()
	menu._on_place_pressed(place)
	check(menu.asked == place, "it asks first")
	menu._on_place_pressed(place)
	check(await wait_until(func(): return director.current_scene is Map3D and director.current_scene.get_instance_id() != before and not SceneFlow.is_changing), "the party flies")
	map = director.current_scene

func test_a_spell_out_of_the_ruins() -> void:
	var town := find("Brackenford")
	GameManager.set_switch(WorldPlace.get_visit_switch(TOWN))
	await change_to(RUINS)
	var mage: Player = GameManager.party.get_members().filter(func(member: Player): return member.name == "Lyra")[0]
	var spell: Skill = load(FOLDER + "skills/homeward.tres")
	mage.skills.append(spell)
	GameManager.change_game_state(GameManager.GameStates.MENU)
	var menu: MenuSkills = load("res://addons/godot_jrpg/nodes/ui/menu/skills/menu_skills.tscn").instantiate()
	menu.player = mage
	get_tree().root.add_child(menu)
	mage.current_mp = spell.mp_cost - 1
	menu._on_row_pressed(spell)
	check_eq(MenuManager.stack.back(), menu, "without enough MP nothing opens")
	mage.current_mp = spell.mp_cost + 1
	menu._on_row_pressed(spell)
	var land := MenuManager.stack.back() as MenuMap
	if not check_menu(land): return
	check(land.can_go_to(town) and not land.can_go_to(find("The King's Rest")) and not land.can_go_to(find("The Old Road")), "only where they were")
	check_eq(mage.current_mp, spell.mp_cost + 1, "looking is free")
	await fly_to(land, town)
	check_eq(mage.current_mp, 1, "it was paid once")
	check(map.player.global_position.distance_to((map.find_child("FromTown") as Marker3D).global_position) < 1.0, "in front of the gate")
	check(map.player.is_visible_in_tree() and not map.scene_camera.is_active, "the player can be seen, by their own camera")
	check(MenuManager.stack.is_empty() and GameManager.game_state == GameManager.GameStates.MAP, "and can walk")

func test_a_feather_on_a_horse() -> void:
	var feather: Item = load(FOLDER + "items/swallow_feather.tres")
	var inventory := GameManager.party.inventory
	inventory.add_item(feather, 2)
	GameManager.change_game_state(GameManager.GameStates.MENU)
	var menu: MenuItems = load("res://addons/godot_jrpg/nodes/ui/menu/items/menu_items.tscn").instantiate()
	get_tree().root.add_child(menu)
	menu._on_row_pressed(feather)
	check_eq(MenuManager.stack.back(), menu, "there is nowhere to go yet")
	check(menu.details.text != "", "and it says so")
	GameManager.set_switch(WorldPlace.get_visit_switch(TOWN))
	menu._on_row_pressed(feather)
	var land := MenuManager.stack.back() as MenuMap
	if not check_menu(land): return
	land.queue_free()
	await land.tree_exited
	check_eq(inventory.get_amount(feather), 2, "going back costs nothing")
	GameManager.party.mount = load(FOLDER + "mounts/clover.tres")
	GameManager.party.is_riding = true
	map.player.riding.start_on_map(true)
	menu._on_row_pressed(feather)
	await fly_to(MenuManager.stack.back(), find("Brackenford"))
	check_eq(inventory.get_amount(feather), 1, "one was used")
	check(not map.player.riding.is_on(), "the horse doesn't fly")

func test_where_nobody_can_fly_from() -> void:
	var flight := EffectTravel.new()
	var town := find("Brackenford")
	GameManager.set_switch(WorldPlace.get_visit_switch(TOWN))
	check(world.can_fly_to(town, map, flight), "from outside")
	map.allows_travel = false
	check(world.can_fly_to(town, map, flight), "from inside")
	flight.works_inside = false
	check(not world.can_fly_to(town, map, flight), "this one only works outside")
	flight.works_inside = true
	map.allows_flight = false
	check(not world.can_fly_to(town, map, flight) and MenuMap.get_problem(flight) != "", "something keeps them")
