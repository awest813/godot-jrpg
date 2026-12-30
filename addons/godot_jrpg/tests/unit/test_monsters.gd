## The book of the monsters: what the player learns about each enemy, and how it is kept.
extends TestCase

const FOLDER := "res://addons/godot_jrpg/demo/"
const SKELETON: Enemy = preload("res://addons/godot_jrpg/demo/actors/enemies/skeleton.tres")
const MAGE: Enemy = preload("res://addons/godot_jrpg/demo/actors/enemies/hollow_mage.tres")
const FIRE: Element = preload("res://addons/godot_jrpg/resources/elements/fire.tres")
const ASLEEP: Status = preload("res://addons/godot_jrpg/resources/status/asleep.tres")
const TONIC: Item = preload("res://addons/godot_jrpg/demo/items/tonic.tres")

var monsters: MonsterLog

func before_each() -> void:
	GameManager.start_new_game()
	monsters = GameManager.monsters

func after_each() -> void:
	GameManager.start_new_game()

func fight(enemies: Array[Enemy], place: String = "Here", is_won: bool = true) -> void:
	monsters.add_battle(enemies, place, is_won)

func test_battles_fill_the_pages() -> void:
	check(not monsters.is_known(SKELETON), "nobody met it")
	fight([SKELETON], "Here", false)
	check(monsters.is_known(SKELETON), "running away is enough to meet it")
	check_eq(monsters.get_beaten(SKELETON), 0, "but not to beat it")
	fight([SKELETON, SKELETON, MAGE])
	fight([SKELETON], "There")
	check_eq(monsters.get_beaten(SKELETON), 3, "each one counts")
	check_eq(monsters.find(SKELETON).places, ["Here", "There"] as Array[String], "each place once")
	check_eq(monsters.get_beaten("skeleton"), 3, "the dialogues use the name of the file")
	check_eq(monsters.get_beaten("nobody"), 0, "a name that doesn't exist")

func test_a_copy_in_a_battle_is_the_same_monster() -> void:
	var copy := SKELETON.create_runtime_copy() as Enemy
	monsters.learn_affinity(copy, FIRE, 1)
	monsters.learn_immunity(copy, ASLEEP.create_runtime_copy())
	monsters.learn_immunity(copy, ASLEEP)
	monsters.learn_loot(copy, TONIC)
	check_eq(monsters.get_affinity(SKELETON, FIRE), 1, "fire")
	check_eq(monsters.find(SKELETON).immunities.size(), 1, "a status is there once")
	check(monsters.has_found(SKELETON, TONIC), "what it left")
	check(not monsters.has_found(MAGE, TONIC), "the other one didn't")

func test_an_enemy_without_a_file_has_no_page() -> void:
	fight([Enemy.new()])
	check(monsters.entries.is_empty(), "nothing to save")

func test_the_book_has_an_order_and_a_count() -> void:
	var book := MonsterBook.new()
	book.enemies = [MAGE, SKELETON]
	fight([SKELETON, load(FOLDER + "actors/enemies/bone_king.tres")])
	check_eq(book.get_known(monsters), [SKELETON] as Array[Enemy], "one that isn't in the book is a secret")
	fight([MAGE], "Here", false)
	check_eq(book.get_known(monsters), [MAGE, SKELETON] as Array[Enemy], "in the order of the book")
	check_eq(book.get_beaten(monsters), [SKELETON] as Array[Enemy], "beaten")

func test_the_save_keeps_everything() -> void:
	fight([SKELETON, SKELETON])
	monsters.learn_affinity(SKELETON, FIRE, -1)
	monsters.learn_immunity(SKELETON, ASLEEP)
	monsters.learn_loot(SKELETON, TONIC)
	monsters.learn_stolen(SKELETON, TONIC)
	monsters.find(SKELETON).is_read = true
	var save := SaveState.new()
	save.store_monsters(monsters)
	for id: String in save.monster_data:
		check(id.begins_with("uid://"), "moving the file doesn't break the save")
	var restored := save.restore_monsters()
	var entry := restored.find(SKELETON)
	check_eq(entry.beaten, 2, "beaten")
	check_eq(entry.places, ["Here"] as Array[String], "places")
	check(entry.is_read, "it isn't new")
	check_eq(restored.get_affinity(SKELETON, FIRE), -1, "elements")
	check_eq(entry.immunities, monsters.find(SKELETON).immunities, "status")
	check(restored.has_found(SKELETON, TONIC), "loot")
	check(restored.has_stolen(SKELETON, TONIC), "what was stolen")

func test_an_older_save_has_an_empty_book() -> void:
	var save := SaveState.new()
	save.version = 13
	save.migrate()
	check_eq(save.version, SaveState.CURRENT_VERSION, "the current version")
	check(save.restore_monsters().entries.is_empty(), "empty")

func test_the_condition_counts() -> void:
	var condition := ConditionBeaten.new()
	condition.enemy = SKELETON
	condition.amount = 2
	fight([SKELETON, MAGE])
	check(not condition.is_met(), "one is missing")
	check_eq(condition.get_progress(), Vector2i(1, 2), "a quest can show it")
	fight([SKELETON])
	check(condition.is_met(), "two")
	condition.enemy = null
	check(condition.is_met(), "two different ones of the book")
	condition.amount = 3
	check(not condition.is_met(), "not three")

func test_the_engine_tells_who_left_something() -> void:
	var enemy := SKELETON.create_runtime_copy() as Enemy
	var loot := Loot.new()
	loot.item = TONIC
	loot.chance = 1.0
	enemy.loot = [loot]
	var entry := EnemySettings.new()
	entry.enemy = enemy
	var settings := BattleSettings.new()
	settings.enemies = [entry]
	var engine := BattleEngine.new(settings, GameManager.party, HeadlessPresenter.new(), 1)
	engine.give_rewards()
	var found := engine.events.filter(func(event: BattleEvent): return event.type == BattleEvent.Type.ITEM_FOUND)
	check_eq(found.size(), 1, "one thing")
	check_eq(found[0].stuff, TONIC, "the tonic")
	check_eq(found[0].other, engine.enemies[0], "from the skeleton")

func test_the_book_of_the_demo_has_everybody() -> void:
	var path := FOLDER + "battle/monster_book.tres"
	var enemies: Array = load(path).enemies
	check(JRPGLibrary.find_enemies_of_battles(path).all(func(enemy: Resource): return enemy in enemies), "every enemy of its battles")
	check(JRPGLibrary.find_enemies_of_battles("res://game/book.tres").is_empty(), "a new game doesn't get the ones of the demo")
