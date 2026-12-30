## The games of a hall, without a screen.
extends TestCase

const GAMES := "res://addons/godot_jrpg/demo/games/"

func make_party(tokens: int = 0) -> Party:
	var party := Party.new()
	party.inventory = Inventory.new()
	party.tokens = tokens
	return party

func make_rng(number: int = 7) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	return rng

func cards(text: String) -> Array[int]:
	var found: Array[int] = []
	for word in text.split(" "):
		if word == "*":
			found.append(PokerHand.JOKER)
		else:
			found.append(PokerHand.make_card("23456789TJQKA".find(word[0]) + 2, "shcd".find(word[1]) as PokerHand.Suit))
	return found

# --- Poker ---
func test_hands() -> void:
	for entry: Array in [
		["2s 5h 9c Jd Ks", PokerHand.Rank.NOTHING], ["2s 2h 9c Jd Ks", PokerHand.Rank.NOTHING], ["2s 2h 9c 9d Ks", PokerHand.Rank.TWO_PAIRS],
		["2s 2h 2c 9d Ks", PokerHand.Rank.THREE], ["5s 6h 7c 8d 9s", PokerHand.Rank.STRAIGHT], ["As 2h 3c 4d 5s", PokerHand.Rank.STRAIGHT],
		["Qs Kh Ac 2d 3s", PokerHand.Rank.NOTHING], ["2s 5s 9s Js Ks", PokerHand.Rank.FLUSH], ["2s 2h 2c 9d 9s", PokerHand.Rank.FULL_HOUSE],
		["2s 2h 2c 2d 9s", PokerHand.Rank.FOUR], ["5h 6h 7h 8h 9h", PokerHand.Rank.STRAIGHT_FLUSH], ["Ts Js Qs Ks As", PokerHand.Rank.ROYAL_FLUSH],
		["* 5h 9c Jd Ks", PokerHand.Rank.NOTHING], ["* 5h 5c Jd Ks", PokerHand.Rank.THREE], ["* 5h 5c Jd Js", PokerHand.Rank.FULL_HOUSE],
		["* 5h 6c 8d 9s", PokerHand.Rank.STRAIGHT], ["* 2h 3c 4d As", PokerHand.Rank.STRAIGHT], ["* 5h 6h 8h Kh", PokerHand.Rank.FLUSH],
		["* 5h 5c 5d Ks", PokerHand.Rank.FOUR], ["* 5h 5c 5d 5s", PokerHand.Rank.FIVE], ["* Ts Js Ks As", PokerHand.Rank.ROYAL_FLUSH],
	]:
		check_eq(PokerHand.get_rank(cards(entry[0])), entry[1], entry[0])

func test_a_hand_of_poker() -> void:
	var table := PokerTable.new()
	var party := make_party(10)
	var game := PokerGame.new(table, party, make_rng())
	check(not game.deal(11) and not game.deal(0), "only what they have")
	check(game.deal(5) and not game.deal(5), "one hand at a time")
	check_eq(party.tokens, 5, "it is paid first")
	var all: Array[int] = game.cards + game.deck
	all.sort()
	check_eq(all, range(PokerHand.JOKER + 1), "each card is there once")
	game.cards = cards("2s 2h 2c 9d 9s")
	check_eq(game.change([true, true, true, true, true]), PokerHand.Rank.FULL_HOUSE, "nothing changed")
	check_eq([game.pot, party.tokens], [45, 5], "the prize waits")
	check(not game.deal(1), "until it is taken")
	check_eq([game.collect(), game.collect(), party.tokens], [45, 0, 50], "and only once")

func test_double_or_nothing() -> void:
	var table := PokerTable.new()
	table.max_doubles = 2
	var party := make_party(10)
	var game := PokerGame.new(table, party, make_rng())
	game.deal(10)
	game.cards = cards("2s 2h 9c 9d Ks")
	game.change([true, true, true, true, true])
	for result: Array in [["5h", 0, 10], ["Ah", 1, 20], ["*", 1, 40]]:
		game.start_double()
		check_eq(game.collect(), 0, "too late to take it")
		game.dealer = cards("5s")[0]
		game.cards = cards("%s 2h 3h 4h" % result[0])
		check_eq([game.choose(0), game.pot], [result[1], result[2]], result[0])
	check(not game.can_double(), "that was the last time")
	table.max_doubles = 3
	game.start_double()
	game.dealer = cards("5s")[0]
	game.cards = cards("2c 2h 3h 4h")
	check_eq([game.choose(2), game.pot, game.phase, party.tokens], [-1, 0, PokerGame.Phase.BET, 0], "everything is gone")

func test_poker_does_not_make_anybody_rich() -> void:
	var table: PokerTable = load(GAMES + "poker.tres")
	var party := make_party(1000000)
	var game := PokerGame.new(table, party, make_rng(3))
	var hands := 12000
	for i in hands:
		game.deal(1)
		game.change(keep(game.cards))
		game.collect()
	var rate := 1.0 + (party.tokens - 1000000) / float(hands)
	print("[Poker] Gives back %.3f" % rate)
	check(rate > 0.8 and rate < 1.05, "a careful player gets %.2f back" % rate)

## Like somebody who knows the game a little: what repeats, four of a suit, and the joker.
func keep(hand: Array[int]) -> Array[bool]:
	var found: Array[bool] = []
	var is_done := PokerHand.get_rank(hand) >= PokerHand.Rank.STRAIGHT
	for card in hand:
		var same := hand.filter(func(other: int): return PokerHand.get_value(other) == PokerHand.get_value(card)).size()
		var suit := hand.filter(func(other: int): return other == PokerHand.JOKER or PokerHand.get_suit(other) == PokerHand.get_suit(card)).size()
		found.append(is_done or card == PokerHand.JOKER or same > 1 or suit >= 4)
	return found

# --- Slot machines ---
func test_slots_pay_what_they_say() -> void:
	for file: String in ["lucky_acorns", "kings_ransom"]:
		var machine: SlotMachine = load(GAMES + file + ".tres")
		var rate := machine.get_return_rate()
		check(rate > 0.9 and rate < 1.0, "%s gives %.3f back" % [file, rate])
		check(is_equal_approx(rate, JRPGValidator.get_slot_rate(machine.symbols)), "the editor knows it")
		var rng := make_rng()
		var won := 0
		var spins := 30000
		for i in spins:
			won += machine.spin(rng, 5).prize
		var real := won / float(spins * machine.get_price(5))
		check(absf(real - rate) < 0.12, "%s really gave %.3f" % [file, real])

func test_the_lines_of_a_machine() -> void:
	var machine: SlotMachine = load(GAMES + "kings_ransom.tres")
	check_eq(machine.make_reel(1), machine.make_reel(1), "a reel is always the same")
	check(machine.make_reel(0) != machine.make_reel(1), "but not like the others")
	check_eq([machine.get_prize([0, 0, 0]), machine.get_prize([0, 0, 1]), machine.get_prize([1, 1, 0]), machine.get_prize([1, 0, 0])], [50, 10, 0, 0], "three, two, and nothing")
	check(machine.is_jackpot(1500) and not machine.is_jackpot(500), "the jackpot")
	check_eq(SlotMachine.LINES.map(func(line: Array): return "%d%d%d" % line), ["111", "000", "222", "012", "210"], "the rows of the lines")
	var rng := make_rng()
	for i in 200:
		var spin := machine.spin(rng, 1)
		check(spin.lines.is_empty() or spin.lines == [0], "only the line that was paid")

# --- Tokens ---
func test_the_counter() -> void:
	var counter: PrizeCounter = load("res://addons/godot_jrpg/demo/shops/lucky_hare.tres")
	var party := GameManager.party.create_runtime_copy()
	party.money = 77
	party.tokens = 850
	var die: ItemEquippable = load("res://addons/godot_jrpg/demo/items/loaded_die.tres")
	var feather: Item = load("res://addons/godot_jrpg/demo/items/swallow_feather.tres")
	check_eq(counter.get_max_buy(party, die), 1, "there is only one, whatever they have")
	check(counter.buy(party, die) and not counter.buy(party, die), "so not twice")
	check_eq([party.tokens, party.money], [450, 77], "paid with tokens")
	party.inventory.remove_item(die)
	check_eq(counter.get_max_buy(party, die), 1, "it is there again without it")
	party.players[0].change_equipment(party.players[0].equip.get_slot_for(die), die)
	check(counter.is_taken(party, die), "somebody wears it")
	check(counter.buy(party, feather, 3), "the others are not the only ones")
	check(not counter.can_sell(feather) and not counter.sell(party, feather), "they buy nothing")

func test_tokens_are_saved() -> void:
	GameManager.party.add_tokens(123)
	var state := SaveState.new()
	state.store_party(GameManager.party)
	check_eq(state.restore_party(GameManager.starting_party).tokens, 123, "the save has them")
	state.current_scene_path = "res://addons/godot_jrpg/demo/maps/hall.tscn"
	state.party_data.erase("tokens")
	state.version = 19
	state.migrate()
	check(state.is_compatible() and state.party_data.tokens == 0, "older saves have none")
	check_eq(GameManager.party.create_runtime_copy().tokens, 123, "a copy has them")
	GameManager.party.add_tokens(-500)
	check_eq(GameManager.party.tokens, 0, "never less than nothing")
