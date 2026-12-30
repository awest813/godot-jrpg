## The colour of the windows, which the player chooses. It turns the blues of the [Theme] of the game, so a game with another
## theme can use it too: what isn't blue there stays as it is.
class_name WindowColors extends RefCounted

const NAMES: Array[String] = ["Normal", "Forest", "Wine", "Violet", "Night"]
## How far the colours turn, and how strong they stay.
const SHIFTS: Array[float] = [0.0, -0.24, 0.34, 0.13, 0.0]
const STRENGTHS: Array[float] = [1.0, 0.75, 0.75, 0.9, 0.25]
## What is blue, from 0 to 1.
const BLUES := Vector2(0.5, 0.75)

## Each colour of the theme before the first change.
static var originals: Dictionary[StyleBoxFlat, PackedColorArray] = {}

static func apply(index: int) -> void:
	index = clampi(index, 0, NAMES.size() - 1)
	var theme := ThemeDB.get_project_theme()
	if theme == null or index == 0 and originals.is_empty():
		return
	for type in theme.get_stylebox_type_list():
		for name in theme.get_stylebox_list(type):
			var box := theme.get_stylebox(name, type) as StyleBoxFlat
			# The bars mean something with their colours.
			if box == null or type.ends_with("Bar"):
				continue
			if not originals.has(box):
				originals[box] = [box.bg_color, box.border_color]
			box.bg_color = turn(originals[box][0], index)
			box.border_color = turn(originals[box][1], index)

static func turn(color: Color, index: int) -> Color:
	if index == 0 or color.h < BLUES.x or color.h > BLUES.y:
		return color
	return Color.from_hsv(fposmod(color.h + SHIFTS[index], 1.0), color.s * STRENGTHS[index], color.v, color.a)
