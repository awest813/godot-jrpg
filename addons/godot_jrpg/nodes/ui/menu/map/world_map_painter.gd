## Draws the marks of a [WorldMap], for the menu of the game and for the editor.
@tool
class_name WorldMapPainter extends RefCounted

const INK := Color(0.16, 0.1, 0.06)
const COLORS: Dictionary[int, Color] = {
	WorldPlace.Kind.TOWN: Color(0.95, 0.62, 0.3), WorldPlace.Kind.DUNGEON: Color(0.72, 0.6, 0.9),
	WorldPlace.Kind.CAMP: Color(1.0, 0.8, 0.35), WorldPlace.Kind.GATE: Color(0.86, 0.84, 0.76),
	WorldPlace.Kind.POINT: Color(0.62, 0.86, 0.95), WorldPlace.Kind.REGION: Color(1, 1, 1),
}
## The outlines, in a square from -1 to 1.
const SHAPES: Dictionary[int, Array] = {
	# A house.
	WorldPlace.Kind.TOWN: [Vector2(-0.8, 0.9), Vector2(-0.8, -0.1), Vector2(-1.1, -0.1), Vector2(0, -1.1), Vector2(1.1, -0.1), Vector2(0.8, -0.1), Vector2(0.8, 0.9)],
	# A tower.
	WorldPlace.Kind.DUNGEON: [Vector2(-0.8, 0.95), Vector2(-0.8, -1), Vector2(-0.35, -1), Vector2(-0.35, -0.6), Vector2(0.35, -0.6), Vector2(0.35, -1), Vector2(0.8, -1), Vector2(0.8, 0.95)],
	# A tent.
	WorldPlace.Kind.CAMP: [Vector2(-1.1, 0.85), Vector2(0, -0.95), Vector2(1.1, 0.85)],
	# An arch.
	WorldPlace.Kind.GATE: [Vector2(-1, 0.9), Vector2(-1, -0.9), Vector2(1, -0.9), Vector2(1, 0.9), Vector2(0.45, 0.9), Vector2(0.45, -0.3), Vector2(-0.45, -0.3), Vector2(-0.45, 0.9)],
	# A diamond.
	WorldPlace.Kind.POINT: [Vector2(0, -0.95), Vector2(0.75, 0), Vector2(0, 0.95), Vector2(-0.75, 0)],
}

static func draw_mark(canvas: CanvasItem, kind: int, at: Vector2, radius: float, brightness: float = 1.0) -> void:
	if not SHAPES.has(kind):
		return
	var points := Transform2D(0.0, Vector2.ONE * radius, 0.0, at) * PackedVector2Array(SHAPES[kind])
	var color: Color = COLORS[kind]
	canvas.draw_colored_polygon(points, Color(color.r * brightness, color.g * brightness, color.b * brightness))
	points.append(points[0])
	canvas.draw_polyline(points, INK, maxf(radius * 0.2, 1.0), true)

static func draw_text(canvas: CanvasItem, font: Font, text: String, at: Vector2, size: int, color: Color, outline: int = 4) -> void:
	var from := at - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0, 0.0)
	canvas.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(INK, color.a))
	canvas.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

## Where the party is. [param angle] is where they look: 0 is down, like the rotation of a character.
static func draw_arrow(canvas: CanvasItem, at: Vector2, angle: float, radius: float) -> void:
	var points := Transform2D(-angle, Vector2.ONE * radius, 0.0, at) * PackedVector2Array([Vector2(0, 1.2), Vector2(-0.85, -0.9), Vector2(0, -0.45), Vector2(0.85, -0.9)])
	canvas.draw_colored_polygon(points, Color(1.0, 0.35, 0.25))
	points.append(points[0])
	canvas.draw_polyline(points, Color.WHITE, 1.5, true)

static func draw_star(canvas: CanvasItem, at: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(at + Vector2.UP.rotated(TAU * i / 10.0) * radius * (1.0 if i % 2 == 0 else 0.45))
	canvas.draw_colored_polygon(points, Color(1.0, 0.86, 0.3))
	points.append(points[0])
	canvas.draw_polyline(points, INK, 1.0, true)
