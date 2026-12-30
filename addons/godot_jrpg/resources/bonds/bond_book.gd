## All the bonds of a game, and how they grow. See [ProjectOptions] for the one of the game, and [BondLog] for how
## near everybody is.
class_name BondBook extends Resource

@export var display_name: String = "Bonds"
## Whose friends they are. Empty is the first member of the party that starts the game.
@export var hero: Player
@export var bonds: Array[Bond] = []

@export_group("Points")
## For everybody who won a battle together with the hero.
@export_range(0, 99) var battle_points: int = 1
@export_range(0, 99) var loved_points: int = 8
@export_range(0, 99) var liked_points: int = 4
## For a gift that they don't mind.
@export_range(0, 99) var other_points: int = 1
@export_range(-99, 0) var disliked_points: int = -3
## For being caught with a hand in their pockets.
@export_range(-99, 0) var caught_points: int = -6

@export_group("Rules")
## In a day of the game, for each person.
@export_range(1, 9) var gifts_per_day: int = 1
## The hero can be with more than one at the same time.
@export var allows_many: bool = false

func get_gift_points(taste: Bond.Taste) -> int:
	match taste:
		Bond.Taste.LOVES:
			return loved_points
		Bond.Taste.LIKES:
			return liked_points
		Bond.Taste.DISLIKES:
			return disliked_points
	return other_points

## What someone has an opinion about. The rest of the inventory is never offered, so nothing important is given away.
func is_gift(stuff: Stuff) -> bool:
	return bonds.any(func(bond: Bond): return bond and bond.get_taste(stuff) != Bond.Taste.DOESN_T_MIND)
