## A picture on the reels of a [SlotMachine].
class_name SlotSymbol extends Resource

const EDITOR_TEXT := "{display_name}: {three} for three"

@export var display_name: String
@export var icon: Texture2D
## How often it is on each reel.
@export_range(1, 30) var count: int = 4
## What a line of three gives, for each token of the bet.
@export_range(0, 10000) var three: int = 10
## What it gives when only the first two are the same. 0 is nothing.
@export_range(0, 1000) var two: int = 0
