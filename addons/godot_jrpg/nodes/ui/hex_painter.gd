## Draws hexagons and what is inside them, for the game and the editor. See [HexGrid].
@tool
class_name HexPainter extends RefCounted

static func draw_cell(canvas: CanvasItem, center: Vector2, radius: float, fill: Color, border: Color, width: float = 1.0) -> void:
	var corners := HexGrid.get_corners(center, radius)
	canvas.draw_colored_polygon(corners, fill)
	corners.append(corners[0])
	canvas.draw_polyline(corners, border, width, true)

## Rows of short texts around the centre.
static func draw_texts(canvas: CanvasItem, center: Vector2, radius: float, font: Font, texts: PackedStringArray, color: Color) -> void:
	var size := maxi(roundi(radius * 0.48), 6)
	var height := size * 1.05
	var y := center.y - height * texts.size() / 2.0 + size * 0.86
	for text in texts:
		canvas.draw_string(font, Vector2(center.x - radius, y), text, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, size, color)
		y += height

## A star, for the panels that teach a skill.
static func draw_star(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	var points: PackedVector2Array = []
	for i in 10:
		points.append(center + Vector2.UP.rotated(TAU / 10.0 * i) * radius * (1.0 if i % 2 == 0 else 0.45))
	canvas.draw_colored_polygon(points, color)

## A diamond, for the panels that do something else.
static func draw_diamond(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	canvas.draw_colored_polygon([center + Vector2(0, -radius), center + Vector2(radius * 0.7, 0), center + Vector2(0, radius), center + Vector2(-radius * 0.7, 0)], color)
