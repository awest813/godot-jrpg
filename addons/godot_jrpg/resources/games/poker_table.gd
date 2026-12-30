## Poker against nobody: five cards, change the bad ones once, and the hand pays. Then the player can risk it, to double it.
class_name PokerTable extends HallGame

const DEFAULT_BETS: PackedInt32Array = [1, 5, 10]
const DEFAULT_PRIZES: Dictionary[PokerHand.Rank, int] = {
	PokerHand.Rank.TWO_PAIRS: 1, PokerHand.Rank.THREE: 2, PokerHand.Rank.STRAIGHT: 5, PokerHand.Rank.FLUSH: 7, PokerHand.Rank.FULL_HOUSE: 9,
	PokerHand.Rank.FOUR: 20, PokerHand.Rank.STRAIGHT_FLUSH: 60, PokerHand.Rank.FIVE: 150, PokerHand.Rank.ROYAL_FLUSH: 500,
}

## What the player can bet, in tokens.
@export var bets: PackedInt32Array = DEFAULT_BETS
## What each hand gives, for each token of the bet. The normal ones give back about 95% to a careful player.
@export var prizes: Dictionary[PokerHand.Rank, int] = DEFAULT_PRIZES
## How many times in a row a prize can be doubled. 0 is never.
@export_range(0, 20) var max_doubles: int = 6

func get_menu() -> String:
	return "res://addons/godot_jrpg/nodes/ui/menu/games/menu_poker.tscn"

func get_lowest_bet() -> int:
	return Array(bets).min() if bets else 1

func get_prize(rank: PokerHand.Rank, bet: int) -> int:
	return prizes.get(rank, 0) * bet
