extends TestCase

const PATH := "user://tests/save.tres"

func before_each() -> void:
	GameManager.start_new_game()

func after_each() -> void:
	GameManager.start_new_game()
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)

## Writes the party to disk, starts over, and reads it back.
func save_and_reload() -> void:
	var save := SaveState.new()
	save.store_party(GameManager.party)
	save.store_switches(GameManager.switches)
	save.write_save(PATH)
	GameManager.start_new_game()
	var loaded := SafeResourceLoader.load(PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveState
	check(loaded != null, "the save file loads")
	if loaded:
		GameManager.party = loaded.restore_party(GameManager.starting_party)
		GameManager.switches = loaded.restore_switches(GameManager.starting_switches)

func test_money_and_inventory() -> void:
	var potion: Item = load("uid://xkd2u2br7fvp")
	var axe: Weapon = load("uid://3k7jlv4t21k8")
	GameManager.party.money = 98765
	GameManager.party.inventory.items.clear()
	GameManager.party.inventory.equippables.clear()
	GameManager.party.inventory.add_item(potion, 7)
	GameManager.party.inventory.add_item(axe, 2)
	save_and_reload()
	check_eq(GameManager.party.money, 98765, "money")
	check_eq(GameManager.party.inventory.items, {potion: 7} as Dictionary[Item, int], "items")
	check_eq(GameManager.party.inventory.equippables, {axe: 2} as Dictionary[ItemEquippable, int], "equipment")

func test_player_progress() -> void:
	var player := GameManager.party.players[0]
	player.add_xp(5000)
	var buff := EffectStatModifier.new()
	buff.value_add = 3
	buff.apply(player)
	player.current_hp = 123
	player.current_mp = 45
	var expected := [player.level, player.xp, player.current_hp, player.current_mp, player.get_max_hp(), player.get_attack()]
	check(player.level > 1, "the player levelled up")
	save_and_reload()
	var loaded := GameManager.party.players[0]
	check(loaded != player, "the player was rebuilt")
	check_eq([loaded.level, loaded.xp, loaded.current_hp, loaded.current_mp, loaded.get_max_hp(), loaded.get_attack()], expected, "progress")

func test_equipment_and_empty_slots() -> void:
	var player := GameManager.party.players[1]
	var axe: Weapon = load("uid://3k7jlv4t21k8")
	player.change_equipment(player.equip.weapon, axe)
	player.change_equipment(player.equip.shield, null)
	save_and_reload()
	check_eq(GameManager.party.players[1].equip.weapon.item, axe, "weapon")
	check_eq(GameManager.party.players[1].equip.shield.item, null, "shield")

func test_classes() -> void:
	var player := GameManager.party.players[0]
	var warden := player.player_class
	var mage := GameManager.party.players[2].player_class
	var scout: PlayerClass = load("res://addons/godot_jrpg/demo/actors/classes/scout.tres")
	for each: PlayerClass in [mage, scout]:
		player.unlock_class(each)
	player.add_class_points(7)
	player.change_class(mage, GameManager.party.inventory)
	player.change_second_class(warden)
	player.add_class_points(3)
	var skills := player.get_skills()
	save_and_reload()
	var loaded := GameManager.party.players[0]
	check_eq([loaded.player_class, loaded.second_class], [mage, warden], "classes")
	check_eq(loaded.class_points, {warden: 7, mage: 3} as Dictionary[PlayerClass, int], "class points")
	check_eq(loaded.get_classes().size(), 3, "classes to choose from")
	check_eq(loaded.get_skills(), skills, "skills")

func test_skill_board() -> void:
	var player := GameManager.party.players[0]
	player.raise_to_level(6)
	player.bonus_skill_points = 4
	for i in 3:
		check(player.learn_panel(player.skill_board.panels[i]), "learned")
	var expected := [player.get_skill_points(), player.get_max_hp(), player.learned_panels]
	save_and_reload()
	var loaded := GameManager.party.players[0]
	check_eq([loaded.get_skill_points(), loaded.get_max_hp(), loaded.learned_panels], expected, "points and panels")

func test_status_and_death() -> void:
	var poisoned: Status = load("res://addons/godot_jrpg/resources/status/poisoned.tres")
	var player := GameManager.party.players[1]
	player.status.clear()
	player.add_status(poisoned)
	player.status[0].turns_left = 2
	GameManager.party.players[2].current_hp = 0
	GameManager.party.players[2].die()
	save_and_reload()
	var loaded := GameManager.party.players[1]
	check_eq(loaded.status.size(), 1, "status count")
	check_eq(loaded.status[0].name, poisoned.name, "status")
	check_eq(loaded.status[0].turns_left, 2, "turns left of the status")
	check(not GameManager.party.players[2].is_alive(), "the dead player is still dead")
	check_eq(GameManager.party.players[2].current_hp, 0, "HP of the dead player")

func test_party_members_and_order() -> void:
	GameManager.party.players.remove_at(2)
	GameManager.party.players.reverse()
	var expected := GameManager.party.players.map(func(player: Player): return player.name)
	save_and_reload()
	check_eq(GameManager.party.players.map(func(player: Player): return player.name), expected, "members")

func test_learned_skills() -> void:
	var skill: Skill = load("uid://b01d8f23047ri")
	var player := GameManager.party.players[0]
	player.skills.clear()
	player.skills.append(skill)
	player.grimoire.skills.clear()
	player.grimoire.add_skill(skill)
	save_and_reload()
	check_eq(GameManager.party.players[0].skills, [skill] as Array[Skill], "skills")
	check_eq(GameManager.party.players[0].grimoire.skills, [skill] as Array[Skill], "grimoire")

func test_switches() -> void:
	var switch := Switch.new()
	switch.value = true
	GameManager.switches["door_open"] = switch
	save_and_reload()
	check(GameManager.switches.has("door_open") and GameManager.switches["door_open"].value, "the switch is on")

func test_playing_does_not_change_the_starting_party() -> void:
	var player := GameManager.party.players[0]
	var before := [PARTY.money, PARTY.players[0].level, PARTY.players[0].current_hp, PARTY.players[0].status.size(),
			PARTY.players[0].equip.weapon.item, PARTY.inventory.items.duplicate(), PARTY.players[1].equip.weapon.item]
	GameManager.party.add_money(500)
	player.add_xp(5000)
	player.current_hp = 1
	player.add_status(load("res://addons/godot_jrpg/resources/status/poisoned.tres"))
	for member in GameManager.party.players:
		member.change_equipment(member.equip.weapon, Weapon.new())
	GameManager.party.inventory.items.clear()
	check_eq([PARTY.money, PARTY.players[0].level, PARTY.players[0].current_hp, PARTY.players[0].status.size(),
			PARTY.players[0].equip.weapon.item, PARTY.inventory.items, PARTY.players[1].equip.weapon.item], before, "starting party")
	GameManager.start_new_game()
	check_eq(GameManager.party.players[0].level, 1, "level in a new game")

func test_save_can_not_load_files_from_outside_the_project() -> void:
	var outside := "user://tests/outside.tres"
	DirAccess.make_dir_recursive_absolute("user://tests")
	ResourceSaver.save(Weapon.new(), outside)
	var save := SaveState.new()
	var loaded: Array = []
	for id in [outside, ProjectSettings.globalize_path(outside), "res://../outside.tres", "user://tests/outside.tres::1"]:
		loaded.append(save.load_id(id))
	DirAccess.remove_absolute(outside)
	expect_errors("does not exist")
	check_eq(loaded, [null, null, null, null], "loaded resources")

func test_broken_save_changes_nothing() -> void:
	var party := GameManager.party
	var state := GameManager.game_state
	for damage: Callable in [
		func(save: SaveState): save.current_scene_path = "res://missing.tscn",
		func(save: SaveState): save.current_scene_path = "user://outside.tscn",
		func(save: SaveState): save.party_data.erase("players"),
		func(save: SaveState): save.party_data.players[0].erase("equip"),
		func(save: SaveState): save.party_data.players = [],
		func(save: SaveState): save.version = 0,
		func(save: SaveState): save.version = SaveState.CURRENT_VERSION + 1,
	]:
		var save := SaveState.new()
		save.store_party(party)
		save.current_scene_path = "res://addons/godot_jrpg/demo/maps/town.tscn"
		damage.call(save)
		save.write_save(PATH)
		check(not GameManager.load_game(PATH), "a broken save is refused")
		check(GameManager.party == party and GameManager.game_state == state, "nothing changed")
	expect_errors("Error loading save file")

func test_save_from_version_1_is_migrated() -> void:
	var save := SaveState.new()
	save.store_party(GameManager.party)
	save.current_scene_path = "res://addons/godot_jrpg/demo/maps/town.tscn"
	# Version 1 counted the turns that passed. Poisoned lasts 5 at most.
	var poisoned := save.get_id(load("res://addons/godot_jrpg/resources/status/poisoned.tres"))
	var dead := save.get_id(load("res://addons/godot_jrpg/resources/status/dead.tres"))
	save.party_data.players[0].status = [[poisoned, 2], [poisoned, 9], [dead, 0]]
	save.version = 1
	save.write_save(PATH)
	var loaded := SaveState.read(PATH)
	check_eq(loaded.version, SaveState.CURRENT_VERSION, "version")
	check(loaded.is_compatible(), "it can be loaded")
	var party := loaded.restore_party(GameManager.starting_party)
	check_eq(party.players[0].status.map(func(status: Status): return status.turns_left), [3, 1, -1], "turns left")

func test_the_horse_is_saved() -> void:
	var mount: Mount = load("res://addons/godot_jrpg/demo/mounts/clover.tres")
	for given: Mount in [mount, null]:
		GameManager.party.mount = given
		var save := SaveState.new()
		save.store_party(GameManager.party)
		check_eq(save.restore_party(GameManager.starting_party).mount, given, "the horse")
	var old := SaveState.new()
	old.store_party(GameManager.party)
	old.current_scene_path = "res://addons/godot_jrpg/demo/maps/road.tscn"
	old.party_data.erase("mount")
	old.version = 12
	old.migrate()
	check(old.is_compatible() and old.party_data.mount == "", "older saves have none")

func test_player_without_all_equipment_slots() -> void:
	var definition := PARTY.players[0].create_runtime_copy() as Player
	definition.equip = EquipmentSlots.new()
	var bare := definition.create_runtime_copy() as Player
	var naked := Player.new()
	naked.stats = definition.stats.duplicate(true)
	var axe: Weapon = load("uid://3k7jlv4t21k8")
	for player in [bare, naked]:
		player.change_equipment(WeaponSlot.new(), axe)
		check_eq(player.equip.weapon.item, axe, "weapon")
		check(SaveState.new().store_player(player).equip.shield.is_empty(), "empty slots can be saved")
