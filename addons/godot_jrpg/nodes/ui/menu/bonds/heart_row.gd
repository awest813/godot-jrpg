## Hearts in a row: the full ones are the levels of a [Bond], and the next one fills with the points.
class_name HeartRow extends Control

const FULL := Color(0.96, 0.4, 0.5)
const EMPTY := Color(0.02, 0.03, 0.1, 0.75)
const LINE := Color(1, 1, 1, 0.75)
const GOLD := Color(1.0, 0.8, 0.3)
## Its height is this part of its width.
const SHAPE := 0.9
const POINTS := 24

## The width of each one.
@export var heart_size: float = 16.0
@export var gap: float = 3.0

var count: int = 0
## The part after the point is how much of the next one is full.
var value: float = 0.0
var is_golden: bool = false

func show_bond(bond: Bond, bonds: BondLog) -> void:
	count = bond.levels.size()
	value = bonds.get_level(bond) + (0.0 if bonds.get_next_level(bond) == null else minf(bonds.get_progress(bond), 0.999))
	is_golden = bonds.is_sweetheart(bond)
	custom_minimum_size = Vector2(count * (heart_size + gap), heart_size * SHAPE)
	queue_redraw()

func _draw() -> void:
	var outline := make_heart()
	for i in count:
		var move := Transform2D(0.0, Vector2(i * (heart_size + gap), (size.y - heart_size * SHAPE) / 2.0))
		draw_colored_polygon(move * outline, EMPTY)
		var amount := clampf(value - i, 0.0, 1.0)
		if amount > 0.0:
			# It fills from below.
			var top := heart_size * SHAPE * (1.0 - amount)
			var window := PackedVector2Array([Vector2(-1, top), Vector2(heart_size + 1, top), Vector2(heart_size + 1, heart_size), Vector2(-1, heart_size)])
			for piece in Geometry2D.intersect_polygons(outline, window):
				draw_colored_polygon(move * piece, GOLD if is_golden else FULL)
		draw_polyline(move * (outline + PackedVector2Array([outline[0]])), LINE, 1.0, true)

func make_heart() -> PackedVector2Array:
	var points: PackedVector2Array = []
	for i in POINTS:
		var angle := TAU * i / POINTS
		# The curve goes from -16 to 16 and from -17 to 12.
		var x := 16.0 * pow(sin(angle), 3)
		var y := 13.0 * cos(angle) - 5.0 * cos(2.0 * angle) - 2.0 * cos(3.0 * angle) - cos(4.0 * angle)
		points.append(Vector2((x + 16.0) / 32.0 * heart_size, (12.0 - y) / 29.0 * heart_size * SHAPE))
	return points
