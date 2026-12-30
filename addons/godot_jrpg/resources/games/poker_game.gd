## The rules of a hand at a [PokerTable], without a screen. What is won waits in [member pot] until [method collect].
class_name PokerGame extends RefCounted

enum Phase {BET, CHANGE, WON, DOUBLE}
const HAND := 5
## The cards to choose from when the player risks the prize.
const DOUBLE_CARDS := 4

var table: PokerTable
var party: Party
var rng: RandomNumberGenerator
var phase: Phase = Phase.BET
var deck: Array[int] = []
var cards: Array[int] = []
var rank: PokerHand.Rank = PokerHand.Rank.NOTHING
var bet: int = 0
var pot: int = 0
var doubles: int = 0
## The one that has to be beaten.
var dealer: int = 0

func _init(_table: PokerTable, _party: Party, _rng: RandomNumberGenerator) -> void:
	table = _table
	party = _party
	rng = _rng

## Pays and gives five cards. Returns false if there aren't enough tokens.
func deal(_bet: int) -> bool:
	if phase != Phase.BET or _bet < 1 or party.tokens < _bet:
		return false
	bet = _bet
	party.add_tokens(-bet)
	shuffle()
	cards = take(HAND)
	rank = PokerHand.get_rank(cards)
	pot = 0
	doubles = 0
	phase = Phase.CHANGE
	return true

## Changes the cards that aren't kept, and says what the hand is.
func change(kept: Array[bool]) -> PokerHand.Rank:
	if phase == Phase.CHANGE:
		for i in HAND:
			if not kept[i]:
				cards[i] = deck.pop_back()
		rank = PokerHand.get_rank(cards)
		pot = table.get_prize(rank, bet)
		phase = Phase.WON if pot > 0 else Phase.BET
	return rank

func can_double() -> bool:
	return phase == Phase.WON and doubles < table.max_doubles

## The dealer shows a card, and the player has to find a higher one.
func start_double() -> void:
	if can_double():
		shuffle()
		dealer = deck.pop_back()
		cards = take(DOUBLE_CARDS)
		phase = Phase.DOUBLE

## Returns 1 for a higher card, 0 for the same, and nothing changes, and -1 when everything is lost.
func choose(place: int) -> int:
	var result := signi(PokerHand.get_value(cards[place]) - PokerHand.get_value(dealer))
	if phase != Phase.DOUBLE:
		return result
	phase = Phase.WON
	if result > 0:
		pot *= 2
		doubles += 1
	elif result < 0:
		pot = 0
		phase = Phase.BET
	return result

## Returns how many tokens it was. It is safe to call it at any time.
func collect() -> int:
	var found := pot if phase == Phase.WON else 0
	if found:
		party.add_tokens(found)
		pot = 0
		phase = Phase.BET
	return found

func shuffle() -> void:
	deck.clear()
	for card in PokerHand.JOKER + 1:
		deck.append(card)
	for i in range(deck.size() - 1, 0, -1):
		var other := rng.randi_range(0, i)
		var kept := deck[i]
		deck[i] = deck[other]
		deck[other] = kept

func take(count: int) -> Array[int]:
	var found: Array[int] = []
	for i in count:
		found.append(deck.pop_back())
	return found
