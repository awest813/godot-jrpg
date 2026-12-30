## How near the hero is to everybody, and what it gives. Also how hard a game is.
extends TestCase

const TONIC: Item = preload("res://addons/godot_jrpg/demo/items/tonic.tres")
const SHARD: Item = preload("res://addons/godot_jrpg/demo/items/ember_shard.tres")

var book: BondBook
var friend: Bond
var other: Bond
var bonds: BondLog

func before_each() -> void:
	GameManager.start_new_game()
	friend = make_bond("friend", GameManager.starting_party.players[1])
	other = make_bond("other", null)
	other.person = "Neighbour"
	book = BondBook.new()
	book.bonds = [friend, other]
	bonds = BondLog.new(book)

func after_each() -> void:
	GameManager.start_new_game()

func make_bond(file: String, player: Player) -> Bond:
	var bond := Bond.new()
	# Only a name: nothing is saved there.
	bond.take_over_path("res://test_%s.tres" % file)
	bond.player = player
	bond.loved = [TONIC]
	bond.disliked = [SHARD]
	for points: int in [5, 10, 20]:
		var level := BondLevel.new()
		level.title = "Level %d" % points
		level.points = points
		level.traits = make_hp(points)
		bond.levels.append(level)
	return bond

func make_hp(sum: int) -> TraitList:
	var entry := TraitStat.new()
	entry.stat = load("res://addons/godot_jrpg/resources/actors/battlers/stats/main_stats/hp.tres")
	entry.sum = sum
	var list := TraitList.new()
	list.entries.append(entry)
	return list

func test_points_make_levels() -> void:
	check(not bonds.is_known(friend), "they don't know each other")
	bonds.add_points(friend, 4)
	check_eq([bonds.get_level(friend), bonds.get_title(friend)], [0, "Acquaintance"], "not yet")
	check_near(bonds.get_progress(friend), 0.8, "how much is left", 0.01)
	bonds.add_points(friend, 7)
	check_eq([bonds.get_level(friend), bonds.get_title(friend)], [2, "Level 10"], "two at once")
	bonds.add_points(friend, -99)
	check_eq([bonds.get_level(friend), bonds.get_points(friend)], [2, 10], "a level is never lost")
	bonds.add_points(friend, 99)
	check_eq([bonds.get_level(friend), bonds.get_points(friend)], [3, 20], "it ends there")

func test_a_scene_goes_first() -> void:
	friend.levels[1].scene = CommandList.new()
	bonds.add_points(friend, 50)
	check_eq([bonds.get_level(friend), bonds.get_points(friend)], [1, 10], "it waits for the scene")
	check(bonds.is_ready(friend) and bonds.has_news(), "they have something to say")
	bonds.add_points(friend, -3)
	check(not bonds.is_ready(friend), "not after that")
	bonds.add_points(friend, 3)
	bonds.raise(friend)
	check_eq(bonds.get_level(friend), 2, "after listening")
	check(not bonds.is_ready(friend), "nothing more to say")

func test_gifts() -> void:
	bonds.meet(friend)
	check(bonds.can_give(friend, 1), "the first gift")
	check_eq(bonds.give(friend, TONIC, 1), Bond.Taste.LOVES, "they love it")
	check_eq(bonds.get_points(friend), book.loved_points, "the points")
	check(not bonds.can_give(friend, 1), "one each day")
	check(bonds.can_give(friend, 2), "and another tomorrow")
	check_eq(bonds.give(friend, SHARD, 2), Bond.Taste.DISLIKES, "they don't like it")
	check_eq(bonds.get_points(friend), 5, "it takes points")
	check_eq(bonds.find(friend).tastes.size(), 2, "the player remembers")
	check(book.is_gift(TONIC) and not book.is_gift(ENEMY.loot[0].item if ENEMY.loot else null), "only what someone cares about is a gift")

func test_what_it_gives() -> void:
	var party: Party = GameManager.party
	party.players[1].added_traits.clear()
	party.players[1].refresh_traits()
	var hero_hp := party.players[0].get_max_hp()
	var hp := party.players[1].get_max_hp()
	book.hero = GameManager.starting_party.players[0]
	bonds.add_points(friend, 10)
	bonds.apply_to(party)
	check_eq(party.players[1].get_max_hp(), hp + 15, "the friend has the ones of two levels")
	check_eq(party.players[0].get_max_hp(), hero_hp, "and not the hero")
	check_eq((party.players[1].create_draft() as Player).get_max_hp(), hp + 15, "a preview has them too")
	bonds.add_points(other, 5)
	bonds.apply_to(party)
	check_eq(party.players[0].get_max_hp(), hero_hp + 5, "someone out of the party gives them to the hero")
	friend.romance_traits = make_hp(100)
	bonds.set_sweetheart(friend)
	bonds.apply_to(party)
	check_eq([party.players[0].get_max_hp(), party.players[1].get_max_hp()], [hero_hp + 105, hp + 115], "sweethearts both have it")
	bonds.set_sweetheart(friend, false)
	bonds.apply_to(party)
	check_eq(party.players[1].get_max_hp(), hp + 15, "until it ends")

func test_romance() -> void:
	friend.can_romance = true
	other.can_romance = true
	friend.romance_level = 1
	other.romance_level = 1
	bonds.meet(friend)
	check(not bonds.can_confess(friend), "too soon")
	bonds.add_points(friend, 5)
	bonds.add_points(other, 5)
	check(bonds.can_confess(friend), "now")
	bonds.set_sweetheart(friend)
	check(not bonds.can_confess(other), "the hero is with someone")
	book.allows_many = true
	check(bonds.can_confess(other), "unless the game allows it")

func test_a_battle_together() -> void:
	var party: Party = GameManager.party
	book.hero = GameManager.starting_party.players[0]
	bonds.add_battle([party.players[1]] as Array[Player])
	check_eq(bonds.get_points(friend), 0, "without the hero")
	bonds.add_battle([party.players[0], party.players[1]] as Array[Player])
	check_eq(bonds.get_points(friend), 1, "together")

func test_names_and_conditions() -> void:
	check_eq(GameManager.bonds.find_bond("lyra").get_person(), "Lyra", "by its file")
	check_eq(GameManager.bonds.find_bond("Neighbour").resource_path.get_file(), "neighbour.tres", "by the person")
	var condition := ConditionBond.new()
	condition.bond = GameManager.bonds.find_bond("neighbour")
	condition.level = 0
	check(not condition.is_met(), "they never met")
	GameManager.bonds.meet(condition.bond)
	check(condition.is_met(), "they did")
	condition.needs_romance = true
	check(not condition.is_met(), "but they aren't together")

func test_saves() -> void:
	var log_of_game: BondLog = GameManager.bonds
	var party: Party = GameManager.party
	log_of_game.raise("lyra")
	log_of_game.give(log_of_game.find_bond("lyra"), load("res://addons/godot_jrpg/demo/items/wildflowers.tres"), 3)
	log_of_game.set_sweetheart("lyra")
	log_of_game.apply_to(party)
	var lyra := party.players[2]
	lyra.fill_up()
	var save := SaveState.new()
	save.store_party(party)
	save.store_bonds(log_of_game)
	var restored := save.restore_bonds(GameManager.bond_book)
	check_eq([restored.get_level("lyra"), restored.get_points("lyra")], [1, 14], "level and points")
	check(restored.is_sweetheart("lyra") and not restored.can_give(restored.find_bond("lyra"), 3), "together, with the gift of today")
	check_eq(restored.find("lyra").tastes, log_of_game.find("lyra").tastes, "what she likes")
	check_eq(save.restore_party(GameManager.starting_party, restored).players[2].current_mp, lyra.current_mp, "the MP that the bond gives")
	var old := SaveState.new()
	old.store_party(party)
	old.monster_data = {"a": {}}
	old.version = 14
	old.migrate()
	check_eq(old.version, SaveState.CURRENT_VERSION, "an older save")
	check_eq(old.monster_data["a"].stolen, [], "nothing was stolen")
	check(old.restore_bonds(GameManager.bond_book).get_known().is_empty(), "nobody is closer")

func test_difficulties() -> void:
	var list := DifficultyList.get_for_game()
	var hard: Difficulty = list.difficulties[2]
	check_eq(list.get_default().display_name, "Normal", "the first choice")
	check_eq(list.get_easier(hard), list.normal, "one step down")
	check_eq(list.get_easier(list.difficulties[0]), null, "nothing is easier")
	var settings := BattleSettings.new()
	var entry := EnemySettings.new()
	entry.enemy = make_enemy()
	entry.enemy.stats.attack = Stat.new()
	entry.enemy.stats.attack.id = Stat.ID.ATTACK
	entry.enemy.stats.attack.base_value = 80
	settings.enemies = [entry]
	var engines: Array = list.difficulties.map(func(difficulty: Difficulty):
		return BattleEngine.new(settings, PARTY.create_runtime_copy(), HeadlessPresenter.new(), 1, difficulty))
	var hp: Array = engines.map(func(engine: BattleEngine): return engine.enemies[0].current_hp)
	check(hp[0] < hp[1] and hp[1] < hp[2], "HP: %s" % [hp])
	check_eq(hp[1], BattleEngine.new(settings, PARTY.create_runtime_copy(), HeadlessPresenter.new(), 1).enemies[0].current_hp, "normal changes nothing")
	var harm: Array = engines.map(func(engine: BattleEngine):
		return engine.rules.damage_calculator.estimate_physical_damage(engine.enemies[0], engine.players[0]))
	check(harm[0] < harm[2], "blows: %s" % [harm])
	var earned: Array = engines.map(func(engine: BattleEngine):
		engine.give_rewards()
		return engine.events.filter(func(event: BattleEvent): return event.type == BattleEvent.Type.XP_EARNED).map(func(event: BattleEvent): return event.amount))
	check(not earned[1].is_empty() and earned[0][0] > earned[1][0], "XP: %s" % [earned])
