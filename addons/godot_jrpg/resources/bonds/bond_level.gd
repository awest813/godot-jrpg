## A step of a [Bond]: how near they are, and what it gives.
class_name BondLevel extends Resource

const EDITOR_TEXT := "{title} ({points} points)"

## How the player reads it: "Friend".
@export var title: String
## All the points it needs, counted from the start.
@export_range(1, 999) var points: int = 20
## What happens when they get there. With one, the bond waits until the player spends time with them, and without one
## it grows at once. See [CommandSpendTime].
@export var scene: CommandList
@export_group("What it gives")
## Stays with the member of the party, or with the hero if the bond is with someone who isn't in it.
@export var traits: TraitList
## Something that they do together in a battle from now on.
@export var team_skill: TeamSkill
## What it gives, in words: "Lyra's spells hurt more."
@export_multiline var description: String
