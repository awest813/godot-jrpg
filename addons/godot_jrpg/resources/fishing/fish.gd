## A fish that the player can catch, eat, sell or give. Put it in the [member FishingSpot3D.catches] of a place with
## water, and in the [FishBook] of the game.
class_name Fish extends Item

@export_group("Fishing")
## In centimetres. The longest ones are rare.
@export_range(1, 1000) var shortest: int = 15
@export_range(1, 1000) var longest: int = 40
## How hard it pulls: 1 is easy, 5 is hard, and 10 is a legend.
@export_range(1, 10) var strength: int = 2
## Where and when it bites, for the book: "In the evening, near the pier."
@export_multiline var hint: String

func draw_size(rng: RandomNumberGenerator) -> int:
	return roundi(lerpf(shortest, longest, pow(rng.randf(), 1.8)))
