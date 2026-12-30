## How the hero and someone else get closer: talking, fighting together, and with gifts. The points are in the
## [BondLog], and [BondBook] has all the bonds of the game.
class_name Bond extends Resource

enum Taste {DISLIKES = -1, DOESN_T_MIND = 0, LIKES = 1, LOVES = 2}

## A member of the party. Empty is someone who isn't in it: then write the [member person].
@export var player: Player
## Who it is, like in the [SpeakerCast].
@export var person: String
## What the hero thinks of them.
@export_multiline var description: String
## In order. Before the first one they only know each other.
@export var levels: Array[BondLevel] = []
## What they say when the player spends time with them.
@export_multiline var greeting: String = "Do you have a moment?"

@export_group("Gifts")
@export var loved: Array[Stuff] = []
@export var liked: Array[Stuff] = []
@export var disliked: Array[Stuff] = []
@export_multiline var loved_text: String = "For me? How did you know?"
@export_multiline var liked_text: String = "Oh, that's kind of you!"
@export_multiline var other_text: String = "Thank you."
@export_multiline var disliked_text: String = "Oh. You... shouldn't have."

@export_group("Romance")
## Only for adults.
@export var can_romance: bool = false
## The level that the bond needs before the hero can say it.
@export_range(1, 20) var romance_level: int = 3
## What they say to each other. They are together after it.
@export var romance_scene: CommandList
## Both have it while they are together.
@export var romance_traits: TraitList
@export_multiline var romance_description: String

@export_group("Going out")
## Where the two can go together. See [Outing].
@export var outings: Array[Outing] = []
## Their body, for someone who isn't in the party.
@export var visual: PackedScene

func get_visual() -> PackedScene:
	return player.visual if player else visual

func get_person() -> String:
	return player.name if player else person

func get_face() -> Texture2D:
	if player and player.face:
		return player.face
	var speaker: Speaker = GameManager.cast.find(get_person()) if GameManager.cast else null
	return speaker.face if speaker else null

func get_taste(stuff: Stuff) -> Taste:
	if loved.has(stuff):
		return Taste.LOVES
	if liked.has(stuff):
		return Taste.LIKES
	return Taste.DISLIKES if disliked.has(stuff) else Taste.DOESN_T_MIND

func get_reply(taste: Taste) -> String:
	match taste:
		Taste.LOVES:
			return loved_text
		Taste.LIKES:
			return liked_text
		Taste.DISLIKES:
			return disliked_text
	return other_text
