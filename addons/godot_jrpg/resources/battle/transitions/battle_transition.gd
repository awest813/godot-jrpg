## How the screen goes from the map to a battle. See [ScreenTransition].
class_name BattleTransition extends Resource

enum Style {
	FADE, ## Only the colour.
	SWIRL, ## The map turns like water, and the battle opens from the middle.
	RUSH, ## The view jumps forward into a light.
	SHATTER, ## The screen breaks like glass, and the battle is behind it.
	SLICES, ## Blades cut the screen, and the pieces slide away.
	PATTERN, ## The colour comes in the order of [member pattern], from white to black.
}

@export var style: Style = Style.SWIRL
## In seconds, until the map can't be seen or is in pieces.
@export_range(0.1, 5.0, 0.05) var cover_time: float = 0.9
## In seconds, until the battle is seen.
@export_range(0.1, 5.0, 0.05) var reveal_time: float = 0.6
## What is seen between the map and the battle. [constant SHATTER] and [constant SLICES] go straight to it.
@export var color: Color = Color.BLACK
## Flashes of light before it starts.
@export_range(0, 4) var flashes: int = 2
@export var pattern: Texture2D
## When it starts. Empty is the one of [member SystemSounds.encounter].
@export var sound: SFX
## When the battle is uncovered.
@export var reveal_sound: SFX
