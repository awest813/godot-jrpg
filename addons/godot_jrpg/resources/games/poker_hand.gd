## What five cards are worth. A card is a number: four of each rank, from the twos to the aces, and then the joker, which
## is any card.
class_name PokerHand extends RefCounted

enum Rank {NOTHING, TWO_PAIRS, THREE, STRAIGHT, FLUSH, FULL_HOUSE, FOUR, STRAIGHT_FLUSH, FIVE, ROYAL_FLUSH}
enum Suit {SPADES, HEARTS, CLUBS, DIAMONDS}

const JOKER := 52
const ACE := 14
const NAMES: Dictionary[Rank, String] = {
	Rank.NOTHING: "Nothing", Rank.TWO_PAIRS: "Two pairs", Rank.THREE: "Three of a kind", Rank.STRAIGHT: "Straight", Rank.FLUSH: "Flush",
	Rank.FULL_HOUSE: "Full house", Rank.FOUR: "Four of a kind", Rank.STRAIGHT_FLUSH: "Straight flush", Rank.FIVE: "Five of a kind",
	Rank.ROYAL_FLUSH: "Royal flush",
}

static func make_card(value: int, suit: Suit) -> int:
	return (value - 2) * 4 + suit

## From 2 to 14, the ace. The joker is over all of them.
static func get_value(card: int) -> int:
	return ACE + 1 if card == JOKER else card / 4 + 2

static func get_suit(card: int) -> Suit:
	return (card % 4) as Suit

static func get_rank(cards: Array[int]) -> Rank:
	var values: Array[int] = []
	var suits: Array[int] = []
	var counts: Array[int] = []
	for card in cards:
		if card == JOKER:
			continue
		var suit := get_suit(card)
		if not suits.has(suit):
			suits.append(suit)
		var place := values.find(get_value(card))
		if place < 0:
			values.append(get_value(card))
			counts.append(1)
		else:
			counts[place] += 1
	counts.sort()
	counts.reverse()
	counts[0] += cards.count(JOKER)
	var straight := find_straight(values) if counts[0] <= 1 + cards.count(JOKER) else 0
	var is_flush := suits.size() == 1
	if counts[0] >= 5:
		return Rank.FIVE
	if is_flush and straight:
		return Rank.ROYAL_FLUSH if straight == ACE else Rank.STRAIGHT_FLUSH
	if counts[0] == 4:
		return Rank.FOUR
	if counts[0] == 3 and counts[1] == 2:
		return Rank.FULL_HOUSE
	if is_flush:
		return Rank.FLUSH
	if straight:
		return Rank.STRAIGHT
	if counts[0] == 3:
		return Rank.THREE
	return Rank.TWO_PAIRS if counts[0] == 2 and counts[1] == 2 else Rank.NOTHING

## The highest card of the best one, or 0. The ace is also a one. The joker fills a hole.
static func find_straight(values: Array[int]) -> int:
	for top in range(ACE, 4, -1):
		if values.all(func(value: int): return (value > top - 5 and value <= top) or (value == ACE and top == 5)):
			return top
	return 0
