## How hot the pan is, and when it is ready. See [CookTiming].
class_name HeatBar extends Control

const TROUGH := Color(0.02, 0.03, 0.1, 0.85)
const GOOD := Color(0.95, 0.72, 0.3, 0.5)
const PERFECT := Color(1.0, 0.9, 0.45)
const COLD := Color(0.95, 0.6, 0.3)
const HOT := Color(0.95, 0.25, 0.15)

var timing: CookTiming

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if timing == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), TROUGH)
	draw_span(0.0, timing.heat, Color(COLD.lerp(HOT, timing.heat), 0.55), 5.0)
	draw_span(timing.target - CookTiming.GOOD_WIDTH, timing.target + CookTiming.PERFECT_WIDTH + CookTiming.GOOD_WIDTH, GOOD)
	draw_span(timing.target, timing.target + CookTiming.PERFECT_WIDTH, PERFECT)
	draw_span(timing.heat - 0.006, timing.heat + 0.006, Color.WHITE)

func draw_span(from: float, to: float, color: Color, inset: float = 0.0) -> void:
	from = clampf(from, 0.0, 1.0)
	draw_rect(Rect2(size.x * from, inset, size.x * (clampf(to, 0.0, 1.0) - from), size.y - inset * 2.0), color)
