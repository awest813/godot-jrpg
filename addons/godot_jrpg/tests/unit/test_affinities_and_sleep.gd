## Weaknesses and resistances, and the status that take someone out of the fight for a while.
extends TestCase

const FIRE: Element = preload("res://addons/godot_jrpg/resources/elements/fire.tres")
const ASLEEP: Status = preload("res://addons/godot_jrpg/resources/status/asleep.tres")
const CONFUSED: Status = preload("res://addons/godot_jrpg/resources/status/confused.tres")
const PARALYSED: Status = preload("res://addons/godot_jrpg/resources/status/paralysed.tres")
const FIRE_SKILL: Skill = preload("res://addons/godot_jrpg/demo/skills/fire.tres")

var player: Player
var engine: BattleEngine

func before_each() -> void:
	player = make_player()
	player.stats.intelligence.base_value = 40
	engine = make_engine([make_enemy()])

func make_engine(foes: Array) -> BattleEngine:
	var party := Party.new()
	party.players = [player]
	party.inventory = Inventory.new()
	var settings := BattleSettings.new()
	for foe: Enemy in foes:
		var entry := EnemySettings.new()
		entry.enemy = foe
		settings.enemies.append(entry)
	var made := BattleEngine.new(settings, party, HeadlessPresenter.new(), 1)
	made.current_battler = player
	return made

func give(battler: Battler, multiplier: float) -> void:
	var list := TraitList.new()
	for script: Script in [TraitElementDamageReceived, TraitEffectElementDamageReceived]:
		var entry: Trait = script.new()
		entry.element = FIRE
		entry.multiplier = multiplier
		list.entries.append(entry)
	battler.traits = list
	battler.refresh_traits()

func cast() -> BattleEvent:
	engine.events.clear()
	engine.enemies[0].current_hp = 9999
	FIRE_SKILL.apply_effects(engine.enemies[0], player, engine)
	return engine.events.filter(func(event: BattleEvent): return event.type == BattleEvent.Type.DAMAGED)[0]

func test_a_blow_tells_what_the_element_did() -> void:
	check_eq(cast().get_affinity(), 1.0, "nothing special")
	give(engine.enemies[0], 1.5)
	check_near(cast().get_affinity(), 1.5, "a weakness", 0.02)
	give(engine.enemies[0], 0.5)
	check_near(cast().get_affinity(), 0.5, "a resistance", 0.02)
	engine.damage(engine.enemies[0], 1)
	check_eq(engine.events.back().get_affinity(), 1.0, "it isn't kept for the next blow")

func test_a_weapon_with_an_element_does_too() -> void:
	give(engine.enemies[0], 2.0)
	player.elements = [FIRE]
	var affinities := engine.rules.damage_calculator.get_affinities(player.get_attack_elements(), engine.enemies[0])
	check_near(affinities[FIRE], 2.0, "fire on the blade", 0.02)

func test_who_sleeps_does_nothing_until_a_blow() -> void:
	var foe := engine.enemies[0]
	foe.current_hp = foe.get_max_hp()
	foe.add_status(ASLEEP)
	check(foe.is_stunned(), "asleep")
	engine.damage(foe, 1)
	check(not foe.is_stunned(), "any blow wakes it up")

func test_the_confused_strike_anybody_and_the_paralysed_nobody() -> void:
	player.add_status(CONFUSED)
	check_eq(player.get_attack_restriction(), Status.ACTION_RESTRICTIONS.ATTACK_BOTH, "anybody")
	player.remove_status(CONFUSED)
	player.add_status(PARALYSED)
	check(player.is_stunned(), "it can't move")
	check(not ASLEEP.message_restore_enemy.is_empty() and PARALYSED.is_battle_only, "it ends with the battle")

func test_a_planner_lets_them_sleep() -> void:
	engine = make_engine([make_enemy(), make_enemy()])
	for foe in engine.enemies:
		foe.current_hp = foe.get_max_hp()
	engine.enemies[0].add_status(ASLEEP)
	var brain := BrainPlanner.new()
	brain.uses_mp = false
	for i in 5:
		var action := brain.get_action(engine.make_request(player))
		check(action.targets[0] != engine.enemies[0], "it leaves alone who sleeps")

func test_the_king_never_sleeps() -> void:
	var king: Enemy = load("res://addons/godot_jrpg/demo/actors/enemies/bone_king.tres").create_runtime_copy()
	for status: Status in [ASLEEP, CONFUSED, PARALYSED]:
		check(king.is_immune_to(status), status.name)
