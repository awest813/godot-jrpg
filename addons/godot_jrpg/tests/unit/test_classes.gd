## Classes, what they teach, and what they let a player wear.
extends TestCase

func make_class(points: Array, skills: Array) -> PlayerClass:
	var result := PlayerClass.new()
	for i in points.size():
		var level := ClassLevel.new()
		level.points = points[i]
		level.skills.append(skills[i])
		result.levels.append(level)
	return result

func make_skill(title: String) -> Skill:
	var skill := Skill.new()
	skill.display_name = title
	return skill

func test_previews_count_the_levels() -> void:
	var player := make_player()
	player.raise_to_level(12)
	player.fill_up()
	player.add_status(load("res://addons/godot_jrpg/resources/status/haste.tres"))
	var copy := player.create_runtime_copy() as Player
	for stat in StatsView.STATS:
		check_eq(copy.call("get_" + stat), player.call("get_" + stat), stat)
	check_eq([copy.current_hp, copy.current_mp], [player.current_hp, player.current_mp], "HP and MP")
	var preview := player.preview_equipment(player.equip.accessory, player.equip.accessory.item)
	check_eq(StatsView.compare(player, preview), "", "the same accessory")

func test_class_points_teach_skills() -> void:
	var skills := [make_skill("One"), make_skill("Two")]
	var player := make_player()
	player.player_class = make_class([3, 5], skills)
	player.player_class.mastery_traits = make_stat_trait(player.stats.attack, 9)
	var attack := player.get_attack()
	check(not player.add_class_points(2), "not yet")
	check(player.add_class_points(2), "the first level")
	check(player.get_skills().has(skills[0]) and not player.get_skills().has(skills[1]), "the first skill")
	check(not player.has_mastered(player.player_class), "there is another level")
	check(player.add_class_points(100), "the last level")
	check_eq(player.class_points[player.player_class], 8, "points don't go on")
	check(player.has_mastered(player.player_class), "mastered")
	check_eq(player.get_attack(), attack + 9, "the reward")
	check(not player.add_class_points(5), "there is nothing else to learn")
	player.unlock_class(make_class([], []))
	player.change_class(player.classes.back(), Inventory.new())
	check(not player.get_skills().has(skills[0]), "another class has other skills")
	check_eq(player.get_attack(), attack + 9, "the reward stays")

func test_second_class_gives_its_skills() -> void:
	var skill := make_skill("One")
	var player := make_player()
	var first := player.player_class
	var second := make_class([1], [skill])
	check(not player.change_second_class(second), "it has to be unlocked")
	check(player.unlock_class(second), "unlocked")
	check(not player.unlock_class(second), "only once")
	check(player.change_second_class(second), "second class")
	player.class_points[second] = 1
	check(player.get_skills().has(skill), "it gives the skills")
	check(player.change_class(second, Inventory.new()), "class")
	check_eq([player.player_class, player.second_class], [second, first], "they change places")
	check(not player.change_second_class(second), "never the same twice")
	player.change_second_class(null)
	check(player.get_classes().has(first), "the old one is not lost")

func test_the_class_decides_the_stats() -> void:
	var player := make_player()
	var strong := PlayerClass.new()
	strong.attack_growth = FormulaStatGrowthLinear.new()
	strong.attack_growth.per_level = 7.0
	player.unlock_class(strong)
	player.raise_to_level(5)
	var old := player.get_attack()
	player.change_class(strong, Inventory.new())
	check_eq(player.stats.attack.level_growth_value, 28, "growth of the new class")
	player.change_class(player.classes[0], Inventory.new())
	check_eq(player.get_attack(), old, "and back")

func test_the_class_decides_the_equipment() -> void:
	var inventory := Inventory.new()
	var player := make_player()
	var axe := Weapon.new()
	axe.weapon_type = WeaponType.new()
	var shield := Shield.new()
	for item: ItemEquippable in [axe, shield]:
		inventory.add_item(item)
		check(player.wear(item, inventory), "it can wear it")
	check(inventory.equippables.is_empty(), "both left the inventory")
	var picky := PlayerClass.new()
	picky.weapon_types.append(WeaponType.new())
	picky.closed_slots = 1 << EquipmentSlots.SLOT_NAMES.find("shield")
	player.unlock_class(picky)
	player.change_class(picky, inventory)
	check_eq([player.equip.weapon.item, player.equip.shield.item], [null, null], "it can't have them")
	check_eq(inventory.equippables.size(), 2, "they are in the inventory")
	check(not player.wear(axe, inventory), "nor put them on again")
	var pass_trait := TraitCanUseEquip.new()
	pass_trait.equip = axe
	player.traits = TraitList.new()
	player.traits.entries.append(pass_trait)
	player.refresh_traits()
	check(player.wear(axe, inventory), "a trait lets it")

func test_two_handed_weapons_and_shields() -> void:
	var inventory := Inventory.new()
	var player := make_player()
	var shield := Shield.new()
	var great := Weapon.new()
	great.is_two_handed = true
	inventory.add_item(shield)
	inventory.add_item(great)
	player.wear(shield, inventory)
	player.wear(great, inventory)
	check_eq([player.equip.weapon.item, player.equip.shield.item], [great, null], "the shield goes away")
	player.wear(shield, inventory)
	check_eq([player.equip.weapon.item, player.equip.shield.item], [null, shield], "the weapon goes away")
	check_eq(inventory.equippables, {great: 1} as Dictionary[ItemEquippable, int], "nothing is lost")

func test_wear_best() -> void:
	var player := make_player()
	var inventory := Inventory.new()
	var weapons: Array[Weapon] = []
	for bonus in [2, 9, 5]:
		var weapon := Weapon.new()
		weapon.traits = make_stat_trait(player.stats.attack, bonus)
		weapons.append(weapon)
		inventory.add_item(weapon)
	player.wear(weapons[2], inventory)
	player.wear_best(inventory)
	check_eq(player.equip.weapon.item, weapons[1], "the strongest")
	check_eq(inventory.equippables.size(), 2, "the others are in the inventory")

func test_traits_of_equipment_give_and_take_skills() -> void:
	var player := make_player()
	var fire := make_skill("Fire")
	var gift := TraitCanUseSkill.new()
	gift.skill = fire
	var wand := Weapon.new()
	wand.traits = TraitList.new()
	wand.traits.entries.append(gift)
	player.change_equipment(player.equip.weapon, wand)
	check(player.get_skills().has(fire), "the wand gives it")
	var ban := TraitCanNotUseSkill.new()
	ban.skill = fire
	wand.traits.entries.append(ban)
	player.refresh_traits()
	check(not player.get_skills().has(fire), "a ban wins")

func test_weapon_element_and_status() -> void:
	var fire: Element = load("res://addons/godot_jrpg/resources/elements/fire.tres")
	var poison: Status = load("res://addons/godot_jrpg/resources/status/poisoned.tres")
	var player := make_player()
	var enemy := make_enemy()
	var party := Party.new()
	party.players.append(player)
	party.inventory = Inventory.new()
	var weapon := Weapon.new()
	weapon.elements.append(fire)
	var chance := TraitStatusChanceAttack.new()
	chance.status = poison
	chance.chance = 100
	weapon.traits = TraitList.new()
	weapon.traits.entries.append(chance)
	player.change_equipment(player.equip.weapon, weapon)
	check_eq(player.get_attack_elements(), [fire] as Array[Element], "element")
	var weakness := TraitElementDamageReceived.new()
	weakness.element = fire
	weakness.multiplier = 3.0
	var settings := BattleSettings.new()
	var entry := EnemySettings.new()
	entry.enemy = enemy
	settings.enemies.append(entry)
	var engine := BattleEngine.new(settings, party, HeadlessPresenter.new(), 1)
	var target: Enemy = engine.enemies[0]
	target.stats.hp.base_value = 9999
	target.current_hp = 9999
	target.traits = TraitList.new()
	var plain := engine.rules.damage_calculator.get_elemental_damage(player, target, 100)
	target.traits.entries.append(weakness)
	target.refresh_traits()
	check_eq(engine.rules.damage_calculator.get_elemental_damage(player, target, 100), plain * 3, "damage of the element")
	for i in 10:
		engine.attack(player, target)
	check(target.status.any(func(status: Status): return status.name == poison.name), "a hit poisons")

func test_battles_give_class_points() -> void:
	var party := PARTY.create_runtime_copy()
	party.max_active = 1
	party.reserve.append(party.players.pop_back())
	var settings: BattleSettings = load("res://addons/godot_jrpg/tests/data/battle_settings.tres")
	var engine := BattleEngine.new(settings, party, HeadlessPresenter.new(), 1)
	engine.fought.assign(party.players)
	for enemy in engine.enemies:
		enemy.class_points = 4
	var skill := make_skill("New")
	party.players[0].player_class = make_class([4], [skill])
	engine.give_rewards()
	check_eq(party.players[0].class_points[party.players[0].player_class], 4, "points")
	var event := engine.events.filter(func(each: BattleEvent): return each.type == BattleEvent.Type.CLASS_LEVELED_UP)
	check_eq(event.size(), 1, "the battle says it")
	check_eq(event[0].skills, [skill] as Array[Skill], "and what was learned")

func test_inventory_order() -> void:
	var inventory := Inventory.new()
	var names: Array = []
	for data: Array in [["Bomb", Item.USED_ON.BATTLE], ["Tonic", Item.USED_ON.BOTH], ["Antidote", Item.USED_ON.BOTH]]:
		var item := Item.new()
		item.display_name = data[0]
		item.used_on = data[1]
		inventory.add_item(item, 3)
	inventory.sort()
	for item in inventory.items:
		names.append(item.display_name)
	check_eq(names, ["Antidote", "Tonic", "Bomb"], "order")
	check(inventory.items.values().all(func(amount: int): return amount == 3), "amounts")

func test_commands_change_classes() -> void:
	GameManager.start_new_game()
	var party := GameManager.party
	var mage: PlayerClass = load("res://addons/godot_jrpg/demo/actors/classes/mage.tres")
	var knight: Player = load("res://addons/godot_jrpg/demo/actors/knight.tres")
	var unlock := CommandUnlockClass.new()
	unlock.player_class = mage
	unlock.execute(null)
	check(party.get_members().all(func(player: Player): return player.get_classes().has(mage)), "everybody knows it")
	var change := CommandChangeClass.new()
	change.player = knight
	change.player_class = mage
	change.execute(null)
	check_eq(party.find_member(knight).player_class, mage, "class")
	check(party.inventory.equippables.size() > 0, "the shield is in the inventory")
	GameManager.start_new_game()
	check_eq(GameManager.party.players[0].get_classes().size(), 1, "a new game starts over")
