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

func test_status_and_death() -> void:
	var poisoned: Status = load("res://addons/godot_jrpg/resources/status/poisoned.tres")
	var player := GameManager.party.players[1]
	player.status.clear()
	player.add_status(poisoned)
	player.status[0].tick = 4
	GameManager.party.players[2].current_hp = 0
	GameManager.party.players[2].die()
	save_and_reload()
	var loaded := GameManager.party.players[1]
	check_eq(loaded.status.size(), 1, "status count")
	check_eq(loaded.status[0].name, poisoned.name, "status")
	check_eq(loaded.status[0].tick, 4, "status tick")
	check(not GameManager.party.players[2].is_alive(), "the dead player is still dead")
	check_eq(GameManager.party.players[2].current_hp, 0, "HP of the dead player")

func test_party_members_and_order() -> void:
	GameManager.party.players.remove_at(3)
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
