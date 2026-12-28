## The rules of a battle, played without a screen.
extends TestCase

const HASTE: Status = preload("res://addons/godot_jrpg/resources/status/haste.tres")
const T := BattleEvent.Type

var party: Party
var presenter: HeadlessPresenter

## Always repeats the action made by [member make].
class BrainScript extends Brain:
	var make: Callable
	func get_action(request: BattleRequest) -> BattleAction:
		return make.call(request)

func before_each() -> void:
	party = PARTY.create_runtime_copy()
	for player in party.players:
		player.status.clear()
	presenter = HeadlessPresenter.new(BrainDumb.new(), true)

func make_engine(enemy_count: int = 1, rng_seed: int = 1, change: Callable = Callable()) -> BattleEngine:
	var settings := BattleSettings.new()
	for i in enemy_count:
		var enemy_settings := EnemySettings.new()
		enemy_settings.enemy = make_enemy()
		if change:
			change.call(enemy_settings.enemy)
		settings.enemies.append(enemy_settings)
	return BattleEngine.new(settings, party, presenter, rng_seed)

func use_script(make: Callable) -> void:
	var brain := BrainScript.new()
	brain.make = make
	presenter.brain = brain

func get_events(type: BattleEvent.Type) -> Array[BattleEvent]:
	return presenter.events.filter(func(event: BattleEvent): return event.type == type)

func test_victory_gives_the_rewards_once() -> void:
	var engine := make_engine(2)
	var money := party.money
	var levels := party.players.map(func(player: Player): return [player.level, player.xp])
	var venom: Item = engine.enemies[0].loot[0].item
	var had: int = party.inventory.items.get(venom, 0)
	check_eq(await engine.run(), BattleEngine.Result.VICTORY, "result")
	check_eq(party.money, money + 10, "money")
	check_eq(party.inventory.items[venom], had + 2, "loot")
	check(levels != party.players.map(func(player: Player): return [player.level, player.xp]), "XP was earned")
	check_eq(get_events(T.BATTLE_ENDED).size(), 1, "endings")
	check_eq(engine.enemies.map(func(enemy: Enemy): return enemy.name), ["Skeleton A", "Skeleton B"], "names")

func test_defeat() -> void:
	for player in party.players:
		player.current_hp = 1
	var engine := make_engine(3, 1, func(enemy: Enemy): enemy.stats.speed.base_value = 500)
	check_eq(await engine.run(), BattleEngine.Result.DEFEAT, "result")
	check(get_events(T.MONEY_EARNED).is_empty(), "no rewards")

func test_party_already_defeated_loses_without_turns() -> void:
	for player in party.players:
		player.current_hp = 0
	check_eq(await make_engine().run(), BattleEngine.Result.DEFEAT, "result")
	check(get_events(T.TURN_STARTED).is_empty(), "nobody acted")

func test_battle_that_can_not_end_is_a_draw() -> void:
	use_script(func(request: BattleRequest): return BattleActionDefend.new(request.actor))
	var engine := make_engine(1, 1, func(enemy: Enemy): enemy.stats.attack.base_value = 0)
	engine.max_turns = 50
	check_eq(await engine.run(), BattleEngine.Result.DRAW, "result")
	check_eq(engine.turn_number, 50, "turns")

func test_an_illegal_choice_is_refused() -> void:
	use_script(func(request: BattleRequest):
		return BattleActionAttack.new(request.actor).with_targets(request.allies))
	var engine := make_engine()
	engine.max_turns = 3
	await engine.run()
	expect_errors("chose something it can't do")
	check(get_events(T.DAMAGED).all(func(event: BattleEvent): return event.battler is Player and event.amount < 1000), "no ally was hit by its party")
	check(get_events(T.ACTION_STARTED).any(func(event: BattleEvent): return event.action is BattleActionDefend), "the battler defends instead")

func test_skill_costs_mp_and_needs_it() -> void:
	var skill := load("uid://kfjt3gjup8dd") as Skill
	var player := party.players[0]
	player.current_mp = skill.mp_cost
	var engine := make_engine()
	var request := engine.make_request(player)
	var action := BattleActionSkill.new(player, skill)
	action.with_targets(request.get_target_groups(action)[0])
	check(request.is_legal(action), "enough MP")
	action.perform(engine)
	check_eq(player.current_mp, 0, "MP after the skill")
	check(not request.is_legal(action), "not enough MP")
	check(request.actions.any(func(known: BattleAction): return known.is_same_as(action)), "the skill is still known")

func test_item_is_consumed_and_heals() -> void:
	var potion := load("uid://xkd2u2br7fvp") as Item
	party.inventory.items = {potion: 1}
	var player := party.players[1]
	player.current_hp = 1
	var engine := make_engine()
	var action := BattleActionItem.new(party.players[0], potion, party.inventory)
	var targets: Array[Battler] = [player]
	action.with_targets(targets).perform(engine)
	check(player.current_hp > 1, "healed")
	check(party.inventory.items.is_empty(), "the potion is gone")
	check(not action.can_use(), "it can't be used again")
	check_eq(engine.events.map(func(event: BattleEvent): return event.type), [T.HEALED], "events")
	check_eq(engine.events[0].hp, player.current_hp, "HP in the event")

func test_target_groups() -> void:
	var engine := make_engine(3)
	engine.enemies[1].die()
	party.players[3].die()
	var request := engine.make_request(party.players[0])
	var action := BattleActionSkill.new(party.players[0], Skill.new())
	var target := Target.new()
	action.skill.targets = target
	var sizes := func(): return request.get_target_groups(action).map(func(group: Array): return group.size())
	for expected: Array in [
		[Target.Side.ENEMIES, Target.Scope.ONE, [1, 1]], [Target.Side.ENEMIES, Target.Scope.ALL, [2]],
		[Target.Side.ALLIES, Target.Scope.ONE, [1, 1, 1]], [Target.Side.ALLIES, Target.Scope.ALL, [3]],
		[Target.Side.BOTH, Target.Scope.ONE, [1, 1, 1, 1, 1]], [Target.Side.BOTH, Target.Scope.ALL, [2, 3]],
		[Target.Side.SELF, Target.Scope.ONE, [1]], [Target.Side.EVERYONE, Target.Scope.ONE, [5]],
	]:
		target.side = expected[0]
		target.scope = expected[1]
		check_eq(sizes.call(), expected[2], "groups for side %d and scope %d" % [expected[0], expected[1]])
	target.side = Target.Side.ALLIES
	target.scope = Target.Scope.ONE
	target.include_dead = true
	check_eq(sizes.call(), [1, 1, 1, 1], "groups with the dead")
	check_eq(engine.make_request(engine.enemies[0]).foes.size(), 4, "foes of an enemy")

func test_defend_lasts_until_the_next_turn_of_the_battler() -> void:
	var player := party.players[0]
	var engine := make_engine()
	player.begin_turn()
	BattleActionDefend.new(player).perform(engine)
	player.end_turn()
	check_eq(player.status.size(), 1, "still defending after its turn")
	engine.enemies[0].begin_turn()
	engine.enemies[0].end_turn()
	check_eq(player.status.size(), 1, "still defending after the enemy's turn")
	check_eq(player.begin_turn().size(), 1, "it ends when the next turn starts")
	check(player.status.is_empty(), "not defending")

func test_battle_status_does_not_go_back_to_the_map() -> void:
	party.players[0].add_status(HASTE)
	party.players[0].add_status(load("uid://dpg6cw7dmte3r"))
	party.players[0].status[1].end = false
	party.players[0].status[1].turns_left = -1
	await make_engine().run()
	check_eq(party.players[0].status.map(func(status: Status): return status.name), ["Poisoned"], "status after the battle")

func test_stunned_battler_loses_its_turn() -> void:
	var stun := Status.new()
	stun.name = "Stun"
	stun.action_restriction = Status.ACTION_RESTRICTIONS.CANT_ACT
	var engine := make_engine(1, 1, func(enemy: Enemy): enemy.stats.hp.base_value = 100000; enemy.current_hp = 100000)
	engine.max_turns = 5
	engine.enemies[0].add_status(stun)
	await engine.run()
	check_eq(get_events(T.TURN_SKIPPED).size(), 1, "turns lost by a 1-turn stun")
	check_eq(get_events(T.TURN_SKIPPED)[0].battler, engine.enemies[0], "who lost it")

func test_confused_battler_attacks_its_allies() -> void:
	var confusion := Status.new()
	confusion.name = "Confusion"
	confusion.end = false
	confusion.action_restriction = Status.ACTION_RESTRICTIONS.ATTACK_ALLY
	party.players[0].add_status(confusion)
	var engine := make_engine(1, 1, func(enemy: Enemy): enemy.stats.hp.base_value = 100000; enemy.current_hp = 100000)
	engine.max_turns = 20
	await engine.run()
	var attacks := get_events(T.ACTION_STARTED).filter(func(event: BattleEvent): return event.battler == party.players[0])
	check(attacks.size() > 1, "the confused player acted")
	check(attacks.all(func(event: BattleEvent): return event.action.targets[0] is Player and event.action.targets[0] != party.players[0]), "it only attacked allies")

func test_effects_stop_when_the_target_dies() -> void:
	var engine := make_engine()
	var enemy := engine.enemies[0]
	enemy.current_hp = 1
	var fireball := load("uid://kfjt3gjup8dd") as Skill
	while enemy.is_alive():
		fireball.apply_effects(enemy, party.players[0], engine)
	check_eq(enemy.status.map(func(status: Status): return status.name), ["Dead"], "status of the dead enemy")
	check_eq(engine.events.back().type, T.DIED, "last event")

func test_a_status_is_not_added_twice() -> void:
	party.players[0].add_status(HASTE)
	party.players[0].status[0].turns_left = 1
	party.players[0].add_status(HASTE)
	check_eq(party.players[0].status.size(), 1, "status count")
	check_eq(party.players[0].status[0].turns_left, HASTE.duration_max, "it starts over")

# --- Escape ---
func escape(request: BattleRequest) -> BattleAction:
	return BattleActionEscape.new(request.actor) if request.actor is Player else BattleActionDefend.new(request.actor)

func test_escaping_ends_the_battle_without_rewards() -> void:
	use_script(escape)
	var money := party.money
	party.players[1].current_hp = 0
	var engine := make_engine(1, 1, func(enemy: Enemy): enemy.stats.speed.base_value = 1)
	engine.rules = engine.rules.duplicate()
	engine.rules.escape_chance_formula = FormulaEscapeChanceAlways.new()
	check_eq(await engine.run(), BattleEngine.Result.ESCAPED, "result")
	check_eq([party.money, get_events(T.XP_EARNED).size()], [money, 0], "nothing was earned")
	check_eq(party.players[1].current_hp, 1, "nobody is left on the ground")

func test_a_failed_escape_takes_the_turn_and_helps_the_next() -> void:
	use_script(escape)
	var engine := make_engine(1, 1, func(enemy: Enemy): enemy.stats.speed.base_value = 1)
	engine.rules = engine.rules.duplicate()
	var formula := FormulaEscapeChanceSpeed.new()
	formula.base_chance = 0.0
	formula.chance_per_attempt = 0.5
	engine.rules.escape_chance_formula = formula
	check_eq(await engine.run(), BattleEngine.Result.ESCAPED, "result")
	check(get_events(T.ESCAPE_FAILED).size() in [1, 2], "the first attempt can't work, and the third can't fail")

func test_nobody_escapes_from_a_boss() -> void:
	var settings := BattleSettings.new()
	settings.can_escape = false
	var entry := EnemySettings.new()
	entry.enemy = make_enemy()
	settings.enemies.append(entry)
	var is_escape := func(action: BattleAction): return action is BattleActionEscape
	var request := BattleEngine.new(settings, party, presenter, 1).make_request(party.players[0])
	check(not request.actions.any(is_escape), "a boss")
	check(not request.is_legal(BattleActionEscape.new(party.players[0])), "not even by asking")
	var engine := make_engine()
	check(engine.make_request(party.players[0]).actions.any(is_escape), "other battles")
	check(not engine.make_request(engine.enemies[0]).actions.any(is_escape), "but not for enemies")

func test_faster_parties_escape_more() -> void:
	var formula := FormulaEscapeChanceSpeed.new()
	var param := FormulaEscapeChanceParameter.new()
	param.players.assign(party.players)
	param.enemies = [make_enemy()]
	param.enemies[0].stats.speed.base_value = 1
	var easy := formula.calculate(param)
	param.enemies[0].stats.speed.base_value = 200
	param.enemies[0].refresh_traits()
	var hard := formula.calculate(param)
	check(hard < easy and easy <= 1.0 and hard >= 0.0, "%f and %f" % [hard, easy])
