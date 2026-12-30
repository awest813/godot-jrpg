## A game to play with tokens, like the ones of a casino in Dragon Quest. [CommandPlayGame] opens it. A new kind of game
## extends it, with its rules here and a menu that shows them.
@abstract class_name HallGame extends Resource

@export var display_name: String = "Game"

## The scene of the menu. It has a property [code]game[/code] for this.
func get_menu() -> String:
	return ""

## The least that somebody needs to play.
func get_lowest_bet() -> int:
	return 1

## The part of the tokens that come back in the long run, or -1 if it isn't known. Over 1, the player gets rich.
func get_return_rate() -> float:
	return -1.0
