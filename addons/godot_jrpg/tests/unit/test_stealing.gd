## Stealing in battles: what is taken, what is left, and what an enemy takes from the party.
extends TestCase

const TONIC: Item = preload("res://addons/godot_jrpg/demo/items/tonic.tres")
const KEY: Item = preload("res://addons/godot_jrpg/demo/items/crypt_key.tres")
const SHARD: Item = preload("res://addons/godot_jrpg/demo/items/ember_shard.tres")
const ASLEEP: Status = preload("res://addons/godot_jrpg/resources/status/asleep.tres")
const T := BattleEvent.Type

var engine: BattleEngine
var thief: Player
var enemy: Enemy

func before_each() -> void:
	var settings := BattleSettings.new()
	var entry := EnemySettings.new()
	entry.enemy = ENEMY.duplicate()
	entry.enemy.stealable = [make_loot(TONIC, 1.0), make_loot(SHARD, 0.0)] as Array[Loot]
	settings.enemies = [entry]
	var party := PARTY.create_runtime_copy()
	party.inventory = Inventory.new()
	engine = BattleEngine.new(settings, party, HeadlessPresenter.new(), 1)
	thief = engine.players[0]
	enemy = engine.enemies[0]

func make_loot(item: Stuff, chance: float) -> Loot:
	var loot := Loot.new()
	loot.item = item
	loot.chance = chance
	return loot

func give_trait(battler: Battler, entry: Trait) -> void:
	battler.traits = TraitList.new()
	battler.traits.entries.append(entry)
	battler.refresh_traits()

func test_each_thing_is_stolen_once() -> void:
	engine.steal(thief, enemy)
	check_eq(engine.party.inventory.get_amount(TONIC), 1, "the party has it")
	var event := engine.events[-1]
	check(event.type == T.STOLEN and event.stuff == TONIC and event.other == thief and event.battler == enemy, "the event tells it")
	check_eq(event.amount, 1, "one thing is left")
	engine.steal(thief, enemy, 5.0)
	check_eq(engine.events[-1].type, T.STEAL_FAILED, "what has no chance is never stolen")
	check_eq(engine.party.inventory.get_amount(TONIC), 1, "it had only one")

func test_the_rarest_goes_first() -> void:
	enemy.fill_pockets([make_loot(TONIC, 1.0), make_loot(SHARD, 0.9)])
	engine.steal(thief, enemy, 5.0)
	check_eq(engine.events[-1].stuff, SHARD, "the rarest")

func test_there_is_nothing_left() -> void:
	enemy.pockets.clear()
	engine.steal(thief, enemy)
	check(engine.events[-1].type == T.STEAL_FAILED and engine.events[-1].amount == 0, "it has nothing")
	check(not EffectSteal.new().is_useful(enemy), "and nobody tries again")

func count_steals(tries: int = 400) -> int:
	var count := 0
	for i in tries:
		enemy.fill_pockets([make_loot(TONIC, 0.3)])
		engine.steal(thief, enemy)
		count += 1 if engine.events[-1].type == T.STOLEN else 0
	return count

func test_gloves_and_sleep_make_it_easier() -> void:
	var normal := count_steals()
	var gloves := TraitStealRate.new()
	gloves.multiplier = 2.0
	give_trait(thief, gloves)
	var with_gloves := count_steals()
	give_trait(thief, TraitDamageDealt.new())
	enemy.put_status(ASLEEP.create_runtime_copy())
	var asleep := count_steals()
	check_near(normal / 400.0, 0.3, "the chance of the thing", 0.07)
	check_near(with_gloves / 400.0, 0.6, "twice with the gloves", 0.07)
	check_near(asleep / 400.0, 0.6, "twice from one who sleeps", 0.07)

func test_an_enemy_gives_back_what_it_took() -> void:
	engine.party.inventory.add_item(KEY)
	engine.steal(enemy, thief, 5.0)
	check_eq(engine.events[-1].type, T.STEAL_FAILED, "nobody takes a key of the story")
	engine.party.inventory.add_item(TONIC, 2)
	engine.steal(enemy, thief, 5.0)
	check_eq(engine.events[-1].type, T.STOLEN, "it takes a tonic")
	check_eq(engine.party.inventory.get_amount(TONIC), 1, "one is left")
	engine.kill(enemy)
	check_eq(engine.events[-1].type, T.GIVEN_BACK, "the party gets it back")
	check_eq(engine.party.inventory.get_amount(TONIC), 2, "all of them")

func test_a_blow_can_steal_too() -> void:
	var mug: Skill = load("res://addons/godot_jrpg/demo/skills/mug.tres")
	mug.apply_effects(enemy, thief, engine)
	var types := engine.events.map(func(event: BattleEvent): return event.type)
	check(types.has(T.STOLEN), "it steals")
	check(types.has(T.DAMAGED) or types.has(T.MISSED), "and strikes")

func test_the_party_has_a_thief() -> void:
	var party := PARTY.create_runtime_copy()
	for member in party.get_members():
		member.player_class = null
		member.refresh_traits()
	check_eq(party.find_thief(), null, "nobody")
	var lock := Lock.new()
	check_eq(lock.get_way(party), Lock.Way.NONE, "the lock stays closed")
	var hands := TraitThievery.new()
	give_trait(party.players[1], hands)
	check_eq(party.find_thief(), party.players[1], "someone")
	check_eq(lock.get_way(party), Lock.Way.PICK, "they pick it")
	lock.level = 2
	check_eq(lock.get_way(party), Lock.Way.NONE, "a harder one")
	lock.key = KEY
	party.inventory.add_item(KEY)
	check_eq(lock.get_way(party), Lock.Way.KEY, "the key always works")
	lock.key = null
	lock.level = 0
	check_eq(lock.get_way(party), Lock.Way.NONE, "without a level only a key opens it")
