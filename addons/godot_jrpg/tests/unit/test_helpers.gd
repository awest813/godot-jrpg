## The monsters that the party calls in the middle of a battle.
extends TestCase

const T := BattleEvent.Type

## Calls the monsters as soon as it can, and defends the rest of the time.
class BrainCall extends Brain:
	func get_action(request: BattleRequest) -> BattleAction:
		for action in request.get_legal_actions():
			if action is BattleActionCallTeam:
				return action
		var own: Array[Battler] = [request.actor]
		return BattleActionDefend.new(request.actor).with_targets(own)

var party: Party
var engine: BattleEngine

func start(helper_count: int, enemy_hp: int = 100000, enemy_attack: int = 1) -> void:
	party = PARTY.create_runtime_copy()
	for player in party.players:
		player.status.clear()
	var settings := BattleSettings.new()
	settings.enemies = [EnemySettings.new()]
	settings.enemies[0].enemy = make_enemy()
	var stats := settings.enemies[0].enemy.stats
	stats.hp.base_value = enemy_hp
	stats.attack.base_value = enemy_attack
	engine = BattleEngine.new(settings, party, HeadlessPresenter.new(BrainCall.new(), true), 1)
	for i in helper_count:
		var monster := TeamMonster.new()
		monster.display_name = "Helper %d" % i
		monster.enemy = make_enemy()
		engine.helpers.append(monster.create_fighter(1))

func get_events(type: BattleEvent.Type) -> Array:
	return engine.presenter.events.filter(func(event: BattleEvent): return event.type == type)

func take_turns(count: int) -> void:
	for i in count:
		await engine.take_turn()

func test_they_stay_for_some_turns() -> void:
	start(3)
	await take_turns(30)
	var changes := get_events(T.SIDE_CHANGED)
	check_eq(changes.size(), 2, "they come and go, once")
	check_eq([changes[0].amount, changes[0].left, changes[1].amount, changes[1].arrived], [6, party.players, 0, party.players], "for two turns each")
	var turns := get_events(T.TURN_STARTED).filter(func(event: BattleEvent): return event.battler is Player and event.battler in changes[0].arrived)
	check_eq(turns.size(), 6, "their turns")
	check_eq(engine.players, party.players, "the party is there again")
	check(engine.fought.all(func(player: Player): return player in party.players), "they get no XP")

func test_only_they_fight_meanwhile() -> void:
	start(2)
	while engine.hosts.is_empty():
		await engine.take_turn()
	var request := engine.make_request(engine.players[0])
	check_eq(request.allies.size(), 2, "the party isn't there")
	check(request.actions.all(func(action: BattleAction): return action is BattleActionAttack or action is BattleActionDefend \
			or action is BattleActionFocus or action is BattleActionSkill), "no things, no escape, and nobody to swap with")
	check_eq(engine.make_request(engine.enemies[0]).foes.map(func(foe: Battler): return foe.name), ["Helper 0", "Helper 1"], "the enemy only sees them")

func test_the_turn_list_knows_when_they_leave() -> void:
	start(1)
	while engine.hosts.is_empty():
		await engine.take_turn()
	var order := engine.scheduler.preview(12)
	var last: int = order.rfind(engine.players[0])
	check_eq(order.count(engine.players[0]), 2, "two turns")
	check(order.slice(last + 1).any(func(battler: Battler): return battler in party.players), "and then the party")

func test_the_party_comes_back_when_they_fall() -> void:
	start(2)
	while engine.hosts.is_empty():
		await engine.take_turn()
	for helper in engine.players.duplicate():
		helper.current_hp = 0
		engine.kill(helper)
	engine.check_result()
	check_eq([engine.result, engine.players], [BattleEngine.Result.NONE, party.players], "the battle isn't lost")

func test_the_party_wins_with_them() -> void:
	start(3, 1)
	engine.enemies[0].xp = 5
	party.players[1].xp = 0
	party.players[0].current_hp = 0
	party.players[0].die()
	check_eq(await engine.run(), BattleEngine.Result.VICTORY, "won")
	check_eq(engine.players, party.players, "the party celebrates")
	check_eq([party.players[1].xp, party.players[0].current_hp], [5, 1], "the XP, and who had fallen before gets up")
	var types: Array = engine.presenter.events.map(func(event: BattleEvent): return event.type)
	check(types.rfind(T.SIDE_CHANGED) < types.find(T.BATTLE_ENDED), "first they come back")

func test_the_party_rests_meanwhile() -> void:
	start(1)
	var hp := party.players[0].get_max_hp()
	party.players[0].current_hp = 1
	party.players[1].current_hp = 0
	party.players[1].die()
	while engine.hosts.is_empty():
		await engine.take_turn()
	engine.call_party_back()
	check_eq([party.players[0].current_hp, party.players[1].is_alive()], [1 + roundi(hp * engine.rules.helper_rest), false], "only who stands")

func test_nobody_to_call() -> void:
	start(0)
	check(not engine.make_request(party.players[0]).actions.any(func(action: BattleAction): return action is BattleActionCallTeam), "without monsters")
	start(1)
	check(not engine.make_request(engine.enemies[0]).actions.any(func(action: BattleAction): return action is BattleActionCallTeam), "enemies")
