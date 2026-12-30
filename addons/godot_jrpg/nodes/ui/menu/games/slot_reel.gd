## A reel of a [MenuSlots]. It shows three symbols, and turns until [method stop] says where.
class_name SlotReel extends Control

signal stopped

## In symbols each second.
const SPEED := 22.0
const STOP_TIME := 0.42
## It still turns this many symbols before it stops.
const LAST_TURN := 5
const PAPER := Color(0.97, 0.94, 0.86)
const LINE := Color(0.72, 0.62, 0.5)
const SHADE := Color(0.1, 0.05, 0.12)

var symbols: Array[SlotSymbol] = []
var strip: PackedInt32Array = []
## The place of the strip in the top row.
var place: float = 0.0
var is_turning: bool = false
var tween: Tween

func _ready() -> void:
	clip_contents = true
	set_process(false)

func start() -> void:
	is_turning = true
	set_process(true)

func stop(at: int) -> void:
	if not is_turning:
		return
	is_turning = false
	set_process(false)
	var goal := float(at)
	while goal > place - LAST_TURN:
		goal -= strip.size()
	while goal + strip.size() <= place - LAST_TURN:
		goal += strip.size()
	# From here it is near the end, so the last turn takes always the same.
	place = goal + LAST_TURN + fposmod(place - goal, 1.0)
	tween = create_tween()
	tween.tween_method(show_place, place, goal, STOP_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func():
		show_place(at)
		stopped.emit())

func _process(delta: float) -> void:
	show_place(fposmod(place - SPEED * delta, strip.size()))

func show_place(value: float) -> void:
	place = value
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	if strip.is_empty():
		return
	var cell := size.y / SlotMachine.ROWS
	var first := floori(place)
	for row in range(0, SlotMachine.ROWS + 1):
		var y := (row - (place - first)) * cell
		draw_line(Vector2(0, y), Vector2(size.x, y), LINE, 1.0)
		var symbol := symbols[strip[posmod(first + row, strip.size())]]
		if symbol.icon:
			var side := minf(cell, size.x) - 8.0
			draw_texture_rect(symbol.icon, Rect2(Vector2((size.x - side) / 2.0, y + (cell - side) / 2.0), Vector2.ONE * side), false)
	# It is round: darker at the top and at the bottom.
	for i in 10:
		var height := size.y * 0.02
		var color := Color(SHADE, 0.5 * pow(1.0 - i / 10.0, 1.5))
		draw_rect(Rect2(0, i * height, size.x, height), color)
		draw_rect(Rect2(0, size.y - (i + 1) * height, size.x, height), color)
