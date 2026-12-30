## A part of the thing on the anvil: its bar has to end in the green. See [ForgeWork].
class_name ForgePart extends Button

const SIZE := Vector2(180, 52)
const MARGIN := 10.0
const TROUGH := Color(0.02, 0.03, 0.1, 0.85)
const GREEN := Color(0.35, 0.8, 0.4, 0.75)
const NEAR := Color(0.35, 0.8, 0.4, 0.22)
const MIDDLE := Color(1.0, 0.95, 0.6)
const HOT := Color(1.0, 0.55, 0.2)
const COLD := Color(0.55, 0.58, 0.72)
const NEXT := Color(1, 1, 1, 0.35)

var work: ForgeWork
var part: int
## What the bar shows, which follows the one of the work.
var shown: float = 0.0
## Where the next blow would take it, or nothing.
var reach: Vector2 = Vector2.ZERO
## Shines after a blow.
var flash: float = 0.0

func _init(_work: ForgeWork = null, _part: int = 0) -> void:
	work = _work
	part = _part
	custom_minimum_size = SIZE
	clip_text = true

func show_blow() -> void:
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "shown", work.bars[part], 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	flash = 1.0
	tween.tween_property(self, "flash", 0.0, 0.35)

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var bar := Rect2(MARGIN, size.y / 2.0 - 8.0, size.x - MARGIN * 2.0, 16.0)
	draw_rect(bar, TROUGH)
	var goal := work.goals[part]
	draw_span(bar, goal - ForgeWork.NEAR_REACH, goal + ForgeWork.NEAR_REACH, NEAR)
	draw_span(bar, goal - ForgeWork.GOOD_REACH, goal + ForgeWork.GOOD_REACH, GREEN)
	draw_span(bar, 0.0, shown, COLD.lerp(HOT, work.heat).lerp(Color.WHITE, flash), 4.0)
	if reach != Vector2.ZERO:
		draw_span(bar, shown + reach.x, shown + reach.y, NEXT, 2.0)
	draw_span(bar, goal - 0.4, goal + 0.4, MIDDLE)

func draw_span(bar: Rect2, from: float, to: float, color: Color, inset: float = 0.0) -> void:
	from = clampf(from, 0.0, ForgeWork.LENGTH) / ForgeWork.LENGTH
	to = clampf(to, 0.0, ForgeWork.LENGTH) / ForgeWork.LENGTH
	draw_rect(Rect2(bar.position.x + bar.size.x * from, bar.position.y + inset, bar.size.x * (to - from), bar.size.y - inset * 2.0), color)
