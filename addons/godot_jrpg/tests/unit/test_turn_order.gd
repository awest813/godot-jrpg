## The CTB turn order and its preview.
extends TestCase

const HASTE: Status = preload("res://addons/godot_jrpg/resources/status/haste.tres")
const SLOW: Status = preload("res://addons/godot_jrpg/resources/status/slow.tres")
const RULES: BattleRules = preload("res://addons/godot_jrpg/resources/battle/rules/default_battle_rules.tres")

var players: Array[Player] = []
var battlers: Array[Battler] = []
var scheduler: CTBScheduler

func before_each() -> void:
	for player in PARTY.players:
		players.append(player.create_runtime_copy())
		players.back().status.clear()
		unequip(players.back())

func start(speeds: Array[int]) -> void:
	battlers.assign(players.slice(0, speeds.size()))
	for i in speeds.size():
		set_speed(battlers[i], speeds[i])
	scheduler = CTBScheduler.new(battlers, RULES)

func set_speed(battler: Battler, speed: int) -> void:
	battler.stats.speed.base_value = speed

func names(order: Array[Battler]) -> Array:
	return order.map(func(battler: Battler): return battlers.find(battler))

## Everybody does a normal attack for some turns.
func play_turns(count: int) -> Array[Battler]:
	var order: Array[Battler] = []
	for i in count:
		order.append(scheduler.advance())
		order.back().begin_turn()
		scheduler.refresh()
		order.back().end_turn()
		scheduler.end_turn(RULES.default_rank)
	return order

func count_turns(order: Array[Battler], battler: Battler) -> int:
	return order.count(battler)

func test_faster_battlers_act_more_often() -> void:
	start([40, 15])
	var order := play_turns(60)
	check_eq(order[0], battlers[0], "first to act")
	check_eq(count_turns(order, battlers[0]), 40, "turns of a battler with twice the speed, offset included")

func test_ties_follow_speed_and_then_the_party_order() -> void:
	start([10, 10, 10])
	check_eq(names(play_turns(6)), [0, 1, 2, 0, 1, 2], "same speed")
	start([10, 20])
	scheduler.counters[battlers[0]] = 100
	scheduler.counters[battlers[1]] = 100
	check_eq(scheduler.advance(), battlers[1], "the fastest acts first when the counters are the same")

func test_a_light_action_comes_back_sooner() -> void:
	start([10, 10])
	scheduler.advance()
	scheduler.end_turn(1)
	scheduler.advance()
	scheduler.end_turn(6)
	check_eq(names(play_turns(3)), [0, 0, 1], "after a rank 1 and a rank 6 action")

func test_haste_and_slow() -> void:
	start([10, 10])
	var endless := HASTE.duplicate() as Status
	endless.end = false
	battlers[0].add_status(endless)
	scheduler.refresh()
	check_eq(count_turns(play_turns(30), battlers[0]), 20, "turns with haste")
	start([10, 10])
	battlers[0].remove_status(HASTE)
	endless = SLOW.duplicate()
	endless.end = false
	battlers[0].add_status(endless)
	scheduler.refresh()
	check_eq(count_turns(play_turns(30), battlers[0]), 10, "turns with slow")

func test_haste_moves_the_turn_that_is_already_waiting() -> void:
	start([10, 12])
	var before := scheduler.counters[battlers[0]]
	battlers[0].add_status(HASTE)
	scheduler.refresh()
	check_eq(scheduler.counters[battlers[0]], before / 2, "time left")
	check_eq(scheduler.advance(), battlers[0], "next to act")

func test_delay_pushes_the_turn_back() -> void:
	start([12, 10])
	scheduler.push_back(battlers[0], 2.0)
	check_eq(scheduler.advance(), battlers[1], "next to act")
	scheduler.push_back(battlers[0], -100.0)
	check_eq(scheduler.counters[battlers[0]], 0, "a turn can't go to the past")

func test_the_dead_have_no_turns_and_the_revived_wait() -> void:
	start([30, 10])
	battlers[0].die()
	scheduler.refresh()
	check_eq(names(play_turns(3)), [1, 1, 1], "only the living act")
	battlers[0].status.clear()
	scheduler.refresh()
	check(scheduler.counters[battlers[0]] > 0, "the revived battler waits")
	check(play_turns(3).has(battlers[0]), "and then acts")

func test_preview_changes_nothing() -> void:
	start([10, 13, 11])
	battlers[1].add_status(HASTE)
	battlers[2].stats.speed.add_modifier(StatModifier.new(&"buff", 2.0, 0, 3))
	scheduler.refresh()
	scheduler.advance()
	var turns := battlers[1].status[0].turns_left
	var counters := scheduler.counters.duplicate()
	var action := make_skill_action(HASTE, battlers[0])
	scheduler.preview(20, action, action.targets)
	check_eq(scheduler.counters, counters, "counters")
	check_eq(battlers[1].status[0].turns_left, turns, "turns left of the status")
	check_eq(battlers[2].stats.speed.modifiers[0].duration, 3, "turns left of the buff")
	check(battlers[0].status.is_empty(), "the previewed status was not added")

func test_preview_is_what_happens_even_when_haste_and_buffs_end() -> void:
	start([10, 13, 11, 12])
	battlers[0].add_status(HASTE)
	battlers[1].add_status(SLOW)
	battlers[2].stats.speed.add_modifier(StatModifier.new(&"buff", 3.0, 0, 2))
	scheduler.refresh()
	for i in 6:
		var expected := scheduler.preview(25)
		check_eq(names(play_turns(25)), names(expected), "turns after round %d" % i)
		battlers[i % 4].add_status(HASTE if i % 2 else SLOW)
		scheduler.refresh()

func test_preview_knows_leveled_up_speed() -> void:
	start([10, 10])
	battlers[0].stats.speed.level_growth_value = 40
	battlers[0].add_status(HASTE)
	scheduler.refresh()
	var expected := scheduler.preview(20)
	check_eq(names(play_turns(20)), names(expected), "turns")

func make_skill_action(status: Status, target: Battler) -> BattleAction:
	var effect := EffectStatusAdd.new()
	effect.status = status
	return make_effect_action(effect, target)

func make_effect_action(effect: Effect, target: Battler, rank: int = 3) -> BattleAction:
	var skill := Skill.new()
	skill.rank = rank
	skill.effects = EffectList.new()
	skill.effects.entries = [effect]
	skill.targets = Target.new()
	var targets: Array[Battler] = [target]
	return BattleActionSkill.new(battlers[0], skill).with_targets(targets)

func test_preview_shows_what_an_action_would_do() -> void:
	start([13, 12, 11])
	scheduler.advance()
	check_eq(names(scheduler.preview(3)), [1, 2, 0], "after a normal action")
	var delay := EffectTurnDelay.new()
	delay.ranks = 3.0
	var action := make_effect_action(delay, battlers[1])
	check_eq(names(scheduler.preview(3, action, action.targets)), [2, 0, 1], "after delaying the second")
	action = make_effect_action(EffectHeal.new(), battlers[1], 6)
	check_eq(names(scheduler.preview(3, action, action.targets)), [1, 2, 1], "after a heavy action")
	action = make_skill_action(HASTE, battlers[2])
	check_eq(names(scheduler.preview(3, action, action.targets)), [1, 2, 2], "after haste on the last")

func test_the_first_turns_of_a_surprise() -> void:
	start([40, 5, 30, 20])
	scheduler.give_first_turns([battlers[1], battlers[3]])
	check_eq(names(play_turns(4)), [3, 1, 0, 2], "both act once before anyone else, in their own order")
