## Enemies that choose by the situation, and players who change places.
extends TestCase

const T := BattleEvent.Type
const MEND := "res://addons/godot_jrpg/demo/skills/mend.tres"
const SLOW := "res://addons/godot_jrpg/demo/skills/slow.tres"

var party: Party
var engine: BattleEngine

func before_each() -> void:
	party = PARTY.create_runtime_copy()
	for player in party.players:
		player.status.clear()
	var settings := BattleSettings.new()
	for i in 2:
		var entry := EnemySettings.new()
		entry.enemy = make_enemy()
		entry.enemy.stats.mp.base_value = 100
		entry.enemy.skills = [load(MEND), load(SLOW)]
		settings.enemies.append(entry)
	engine = BattleEngine.new(settings, party, HeadlessPresenter.new(BrainDumb.new(), true), 1)

func make_tactic(skill_path: String = "", values: Dictionary = {}) -> Tactic:
	var tactic := Tactic.new()
	if skill_path:
		tactic.kind = Tactic.Kind.SKILL
		tactic.skill = load(skill_path)
	for property: String in values:
		tactic.set(property, values[property])
	return tactic

func act(tactic: Tactic) -> BattleAction:
	return tactic.get_action(engine.make_request(engine.enemies[0]))

func test_turns_are_not_wasted() -> void:
	var mend := make_tactic(MEND, {target = Tactic.Choice.LEAST_HP})
	check_eq(act(mend), null, "everyone is well")
	engine.enemies[1].current_hp /= 2
	check_eq(act(mend).targets, [engine.enemies[1]], "the one who is hurt")
	mend.target_hp_to = 0.25
	check_eq(act(mend), null, "but not enough")
	var slow := make_tactic(SLOW)
	for player in party.players.slice(1):
		player.add_status(load(SLOW).effects.entries[0].status)
	check_eq(act(slow).targets, [party.players[0]], "the only one who isn't slow")

func test_targets() -> void:
	party.players[1].current_hp = 1
	check_eq(act(make_tactic("", {target = Tactic.Choice.LEAST_HP})).targets, [party.players[1]], "the weakest")
	check(act(make_tactic("", {target = Tactic.Choice.MOST_HP})).targets != [party.players[1]], "the strongest")
	var order := engine.scheduler.preview(20).filter(func(battler: Battler): return battler is Player)
	check_eq(act(make_tactic("", {target = Tactic.Choice.NEXT_TO_ACT})).targets, [order[0]], "the next one")

func test_moments() -> void:
	var enemy := engine.enemies[0]
	check_eq(act(make_tactic("", {own_hp_to = 0.5})), null, "not hurt yet")
	enemy.current_hp /= 3
	check(act(make_tactic("", {own_hp_to = 0.5})) != null, "hurt")
	check_eq(act(make_tactic("", {own_hp_from = 0.5})), null, "too hurt")
	var attack := make_tactic("", {first_turn = 2, every = 2})
	var pattern := []
	for i in 5:
		pattern.append(act(attack) != null)
		engine.history.get_or_add(enemy, []).append(BattleActionAttack.new(enemy))
	check_eq(pattern, [false, true, false, true, false], "every two turns, from the second")
	check_eq(act(make_tactic("", {max_uses = 5})), null, "used up")

func test_the_brain_prefers_what_is_urgent() -> void:
	var brain := BrainTactics.new()
	brain.tactics = [make_tactic("", {weight = 100}), make_tactic(MEND, {is_urgent = true, weight = 1})]
	var request := engine.make_request(engine.enemies[0])
	check(brain.get_action(request) is BattleActionAttack, "nobody needs help")
	engine.enemies[1].current_hp = 1
	check(brain.get_action(request) is BattleActionSkill, "somebody does")
	brain.tactics = []
	check(brain.get_action(request) is BattleActionAttack, "without tactics it attacks")

func test_weights() -> void:
	var brain := BrainTactics.new()
	brain.tactics = [make_tactic("", {weight = 3}), make_tactic("", {kind = Tactic.Kind.DEFEND, weight = 1})]
	var request := engine.make_request(engine.enemies[0])
	var attacks: int = 0
	for i in 400:
		attacks += int(brain.get_action(request) is BattleActionAttack)
	check(attacks > 260 and attacks < 340, "three of each four: %d" % attacks)

# --- Changing places ---
class BrainSwap extends BrainDumb:
	var swaps: int = 0
	func get_action(request: BattleRequest) -> BattleAction:
		for action in request.get_legal_actions():
			if action is BattleActionSwap:
				swaps += 1
				return action
		return super(request)

func start_with_reserve() -> Player:
	var waiting: Player = party.players.pop_back()
	party.reserve = [waiting]
	var settings := BattleSettings.new()
	var entry := EnemySettings.new()
	entry.enemy = make_enemy()
	entry.enemy.stats.speed.base_value = 1
	settings.enemies = [entry]
	engine = BattleEngine.new(settings, party, HeadlessPresenter.new(BrainSwap.new(), true), 1)
	return waiting

func test_the_new_one_acts_in_the_same_turn() -> void:
	var waiting := start_with_reserve()
	await engine.take_turn()
	var types: Array = engine.presenter.events.map(func(event: BattleEvent): return event.type)
	var start: int = types.find(T.SWAPPED)
	check(start > 0 and types.find(T.ACTION_STARTED) > start, "first the change, then the action")
	var swap: BattleEvent = engine.presenter.events[start]
	check_eq([swap.battler, engine.players.has(waiting), engine.players.has(swap.other)], [waiting, true, false], "places")
	check_eq(types.count(T.SWAPPED), 1, "once per turn")
	check_eq(types.count(T.TURN_STARTED), 1, "one turn")
	check(engine.scheduler.counters.has(waiting) and not engine.scheduler.counters.has(swap.other), "who waits has no turns")

func test_everyone_who_fought_gets_the_xp() -> void:
	start_with_reserve()
	var names := party.players.map(func(player: Player): return player.name)
	engine.enemies[0].xp = 4
	for player in party.get_members():
		player.xp = 0
	check_eq(await engine.run(), BattleEngine.Result.VICTORY, "result")
	check(engine.presenter.brain.swaps > 0 and engine.fought.size() == party.get_members().size(), "everyone fought")
	for player in party.get_members():
		check_eq(player.xp, 4, player.name)
	check_eq(party.players.map(func(player: Player): return player.name), names, "the party is as before")

func test_nobody_to_swap_with() -> void:
	check(not engine.make_request(party.players[0]).actions.any(func(action: BattleAction): return action is BattleActionSwap), "without a reserve")
	var waiting := start_with_reserve()
	waiting.die()
	check(not engine.make_request(party.players[0]).actions.any(func(action: BattleAction): return action is BattleActionSwap), "they can't stand")
	check(not engine.make_request(engine.enemies[0]).actions.any(func(action: BattleAction): return action is BattleActionSwap), "enemies")
