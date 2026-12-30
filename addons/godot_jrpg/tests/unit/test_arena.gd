## The ranks of an arena, without a screen.
extends TestCase

var arena: Arena
var party: Party

func before_each() -> void:
	GameManager.start_new_game()
	party = GameManager.party
	arena = load("res://addons/godot_jrpg/demo/arena/the_pit.tres")

func after_each() -> void:
	GameManager.start_new_game()

func test_ranks_open_one_after_the_other() -> void:
	check_eq(arena.ranks.map(arena.get_state), [Arena.State.OPEN, Arena.State.CLOSED, Arena.State.CLOSED], "at first")
	party.money = 1000
	check(not arena.enter(arena.ranks[1], party) and party.money == 1000, "a closed one costs nothing")
	arena.win(arena.ranks[0], party)
	check_eq(arena.ranks.map(arena.get_state), [Arena.State.WON, Arena.State.OPEN, Arena.State.CLOSED], "after the first")
	check(GameManager.get_switch("arena/the_pit/1"), "others can ask for it")

func test_a_condition_closes_a_rank() -> void:
	var rank := ArenaRank.new()
	var condition := ConditionSwitch.new()
	condition.switch_name = "test_arena_is_open"
	rank.condition = condition
	var own := Arena.new()
	own.ranks = [rank]
	check_eq(own.get_state(rank), Arena.State.CLOSED, "not yet")
	GameManager.set_switch("test_arena_is_open")
	check_eq(own.get_state(rank), Arena.State.OPEN, "now")
	check(not own.can_enter(rank, party), "without battles there is nothing to win")

func test_the_fee() -> void:
	var rank := arena.ranks[0]
	party.money = rank.fee - 1
	check(not arena.enter(rank, party) and party.money == rank.fee - 1, "too poor")
	party.money = rank.fee + 5
	check(arena.enter(rank, party) and party.money == 5, "paid")

func test_the_prize_is_given_once() -> void:
	var rank := arena.ranks[2]
	party.money = 0
	party.tokens = 0
	check_eq(Array(arena.win(rank, party)), ["The Grudge", Shop.name_tokens(300)], "the first time")
	check_eq(Array(arena.win(rank, party)), [Shop.name_tokens(120)], "and again")
	check_eq([party.tokens, party.inventory.equippables.get(rank.prize, 0)], [420, 1], "one axe")

func test_the_rest_between_two_rounds() -> void:
	var player := party.players[0]
	player.current_hp = 1
	player.current_mp = 0
	arena.rest(arena.ranks[0], party)
	check_eq(player.current_hp, 1 + ceili(player.get_max_hp() * arena.ranks[0].rest), "a part of the HP")
	check_eq(player.current_mp, ceili(player.get_max_mp() * arena.ranks[0].rest), "and of the MP")
	for i in 5:
		arena.rest(arena.ranks[0], party)
	check_eq([player.current_hp, player.current_mp], [player.get_max_hp(), player.get_max_mp()], "never too much")

func test_enemies_that_nobody_met_are_a_secret() -> void:
	var rank := arena.ranks[0]
	check_eq(rank.get_enemy_text(0), "Skeleton x2, Bone Thief", "what is announced")
	check_eq(rank.get_enemy_text(0, true), "???", "before")
	GameManager.monsters.meet(load("res://addons/godot_jrpg/demo/actors/enemies/skeleton.tres"))
	check_eq(rank.get_enemy_text(0, true), "Skeleton x2, ???", "after one of them")

func test_the_check_finds_a_broken_arena() -> void:
	var broken := Arena.new()
	check(find_problems(broken).any(func(text: String): return "no ranks" in text), "no ranks")
	var rank := ArenaRank.new()
	broken.ranks = [rank]
	var found := find_problems(broken)
	check(found.any(func(text: String): return "no battles" in text) and found.any(func(text: String): return "gives nothing" in text), "an empty rank: %s" % [found])
	rank.battles = [BattleSettings.new()]
	check(find_problems(broken).any(func(text: String): return "run away" in text), "an escape")

func find_problems(resource: Resource) -> Array:
	var validator := JRPGValidator.new()
	validator.check_arena(resource)
	return validator.problems.map(func(problem: Variant): return str(problem.message if problem is Object else problem.values()))
