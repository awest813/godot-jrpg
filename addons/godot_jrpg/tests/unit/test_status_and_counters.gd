## What status, traits and stats do by themselves: poison, immunity, striking back, sending skills back.
extends TestCase

const T := BattleEvent.Type
const FIRE := "res://addons/godot_jrpg/demo/skills/fire.tres"
const POISONED: Status = preload("res://addons/godot_jrpg/resources/status/poisoned.tres")
const BURNING: Status = preload("res://addons/godot_jrpg/resources/status/burning.tres")

var party: Party
var engine: BattleEngine
var presenter: HeadlessPresenter
var player: Player
var enemy: Enemy

class SteadyDamage extends FormulaDamage:
	func calculate(_param: FormulaDamageParameter) -> int:
		return 10

class NoCritical extends FormulaCriticalChance:
	func calculate(_param: FormulaCriticalChanceParameter) -> float:
		return 0.0

func before_each() -> void:
	party = PARTY.create_runtime_copy()
	for member in party.players:
		member.status.clear()
		member.stats.hp.base_value = 1000
		member.fill_up()
	var settings := BattleSettings.new()
	settings.rules = load(BattleEngine.DEFAULT_RULES).duplicate(true)
	settings.rules.damage_calculator.physical_damage_formula = SteadyDamage.new()
	settings.rules.critical_chance_formula = NoCritical.new()
	settings.rules.hit_chance_formula = FormulaHitChanceAlways.new()
	var entry := EnemySettings.new()
	entry.enemy = make_enemy()
	entry.enemy.status.clear()
	entry.enemy.stats.hp.base_value = 1000
	settings.enemies.append(entry)
	presenter = HeadlessPresenter.new(BrainDumb.new(), true)
	engine = BattleEngine.new(settings, party, presenter, 1)
	player = party.players[0]
	enemy = engine.enemies[0]
	engine.current_battler = player

func do(action: BattleAction, on: Battler = enemy) -> void:
	var targets: Array[Battler] = [on]
	engine.perform(action.with_targets(targets))

func attack() -> void:
	do(BattleActionAttack.new(player))

func give(battler: Battler, entries: Array) -> void:
	battler.traits = TraitList.new()
	battler.traits.entries.assign(entries)
	battler.refresh_traits()

func find(type: BattleEvent.Type) -> Array:
	return (engine.events + presenter.events).filter(func(event: BattleEvent): return event.type == type)

func make_status(duration: int = 5) -> Status:
	var status := Status.new()
	status.name = "Test"
	status.duration_min = duration
	status.duration_max = duration
	return status

func add_effect(status: Status, chance: float = 100.0) -> EffectStatusAdd:
	var effect := EffectStatusAdd.new()
	effect.status = status
	effect.chance = chance
	return effect

func test_poison_takes_hp_each_turn_until_it_ends() -> void:
	var poison: Status = POISONED.duplicate(true)
	poison.duration_min = 3
	poison.duration_max = 3
	enemy.add_status(poison)
	for i in 5:
		enemy.begin_turn()
		engine.regenerate(enemy)
		enemy.end_turn()
	check_eq(find(T.WEAKENED).size(), 3, "times that it hurt")
	check_eq(find(T.WEAKENED)[0].status.name, "Poisoned", "what hurt")
	check_eq(enemy.current_hp, enemy.get_max_hp() - 3 * roundi(enemy.get_max_hp() * 0.1), "HP left")
	check(enemy.status.is_empty(), "it ended")

func test_every_status_that_should_hurt_does() -> void:
	for status: Status in [POISONED, BURNING]:
		enemy.status.clear()
		enemy.add_status(status)
		check(enemy.get_hp_regen() < 0, status.name)

func test_poison_can_kill_in_a_battle() -> void:
	enemy.current_hp = 5
	enemy.add_status(POISONED)
	enemy.stats.speed.base_value = 5000
	enemy.stats.accuracy.base_value = 1
	check_eq(await engine.run(), BattleEngine.Result.VICTORY, "result")
	check_eq(find(T.DIED).size(), 1, "who fell")

func test_nothing_hurts_after_the_last_blow() -> void:
	player.current_hp = 1
	player.add_status(POISONED)
	player.stats.speed.base_value = 5000
	enemy.current_hp = 1
	check_eq(await engine.run(), BattleEngine.Result.VICTORY, "result")
	check_eq(find(T.WEAKENED).size(), 0, "times that poison hurt")

func test_regeneration_heals_up_to_the_maximum() -> void:
	player.stats.hp_regen.base_value = 10
	player.stats.mp_regen.base_value = 10
	engine.regenerate(player)
	check_eq(engine.events.size(), 0, "nothing to heal")
	player.current_hp = player.get_max_hp() - 5
	player.current_mp = 0
	engine.regenerate(player)
	check_eq(find(T.HEALED)[0].amount, 5, "HP back")
	check(player.current_mp > 0, "MP back")

func test_immunity_stops_a_status() -> void:
	var immunity := TraitStatusCancel.new()
	immunity.status = POISONED
	give(enemy, [immunity])
	var effect := add_effect(POISONED)
	check(not effect.is_useful(enemy), "a tactic doesn't try")
	effect.apply(enemy, player, engine)
	check(enemy.status.is_empty(), "no poison")
	check_eq(find(T.RESISTED).size(), 1, "it is shown")
	add_effect(BURNING).apply(enemy, player, engine)
	check_eq(enemy.status.size(), 1, "another status")

func test_chance_of_a_status() -> void:
	var status := make_status()
	for i in 200:
		enemy.status.clear()
		add_effect(status, 25.0).apply(enemy, player, engine)
	check(find(T.STATUS_ADDED).size() in range(30, 71), "a quarter of the times: %d" % find(T.STATUS_ADDED).size())
	check_eq(find(T.STATUS_ADDED).size() + find(T.RESISTED).size(), 200, "each try is shown")

func test_a_status_that_kills() -> void:
	add_effect(enemy.dead_status).apply(enemy, player, engine)
	check(not enemy.is_alive() and enemy.current_hp == 0, "it died")
	check_eq(find(T.DIED).size(), 1, "it is shown")

func test_getting_up() -> void:
	player.current_hp = 0
	player.die()
	var heal := EffectHeal.new()
	heal.apply(player, null, engine)
	check_eq(player.current_hp, 0, "a cure isn't enough")
	var cure := EffectStatusCure.new()
	cure.status = player.dead_status
	cure.apply(player, null, engine)
	check(player.is_alive() and player.current_hp == 1, "alive with some HP")
	check_eq(find(T.STATUS_REMOVED)[0].hp, 1, "HP on the screen")

func test_a_hard_blow_wakes_up() -> void:
	var sleep := make_status()
	sleep.is_ended_by_damage = true
	sleep.damage_percentage = 5.0
	enemy.add_status(sleep)
	engine.damage(enemy, enemy.get_max_hp() / 100)
	check_eq(enemy.status.size(), 1, "a light blow")
	engine.damage(enemy, enemy.get_max_hp() / 10)
	check_eq(enemy.status.size(), 0, "a hard blow")

func test_a_status_ends_by_walking_and_the_save_keeps_it() -> void:
	player.add_status(POISONED)
	player.walk(POISONED.steps - 10)
	check_eq(player.status.size(), 1, "not yet")
	GameManager.party = party
	var copy := SaveState.new()
	var data: Dictionary = copy.store_player(player)
	var restored := copy.restore_player(data, party)
	check_eq(restored.status[0].steps_left, 10, "steps left after loading")
	restored.walk(10)
	check_eq(restored.status.size(), 0, "it ended")

func test_counter_attack() -> void:
	enemy.stats.counter_attack.base_value = 100
	player.stats.counter_attack.base_value = 100
	attack()
	check_eq(find(T.COUNTERED).size(), 1, "only the one who was attacked strikes back")
	check_eq(player.current_hp, player.get_max_hp() - 10, "HP of the attacker")
	engine.events.clear()
	var stun := make_status()
	stun.action_restriction = Status.ACTION_RESTRICTIONS.CANT_ACT
	enemy.add_status(stun)
	attack()
	check_eq(find(T.COUNTERED).size(), 0, "a stunned one doesn't")

func test_a_counter_is_not_stronger_after_focusing() -> void:
	enemy.stats.counter_attack.base_value = 100
	player.focus = 1
	attack()
	check_eq(find(T.DAMAGED).map(func(event: BattleEvent): return event.amount), [17, 10], "damages")

func test_reflection() -> void:
	enemy.stats.reflection.base_value = 100
	player.current_mp = player.get_max_mp()
	do(BattleActionSkill.new(player, load(FIRE)))
	check_eq(find(T.REFLECTED).size(), 1, "it went back")
	check_eq(enemy.current_hp, enemy.get_max_hp(), "HP of the target")
	check(player.current_hp < player.get_max_hp(), "it hurt who did it")

func test_extra_attacks() -> void:
	var twice := TraitAdditionalAttack.new()
	twice.extra_attacks_number = 1
	give(player, [twice])
	attack()
	check_eq(find(T.DAMAGED).size(), 2, "blows")
	enemy.current_hp = 5
	engine.events.clear()
	attack()
	check_eq(find(T.DIED).size(), 1, "it dies once")
	check_eq(find(T.DAMAGED).size(), 1, "and gets no more blows")

func test_element_of_the_attack_and_immunity() -> void:
	var element := Element.new()
	element.name = "Test"
	var strike := TraitElementOfAttack.new()
	strike.element = element
	give(player, [strike])
	var armor := TraitElementDamageReceived.new()
	armor.element = element
	armor.multiplier = 0.0
	give(enemy, [armor])
	attack()
	check_eq(find(T.DAMAGED)[0].amount, 0, "damage")

func test_half_filled_traits_do_not_break_a_battle() -> void:
	give(player, [null, TraitStat.new(), TraitStatusCancel.new(), TraitElementOfAttack.new(), TraitStatusChanceAttack.new(),
			TraitElementDamageDealt.new()])
	attack()
	check_eq(find(T.DAMAGED).size(), 1, "it attacked")
